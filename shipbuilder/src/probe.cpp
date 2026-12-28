// Purpose: SFSE plugin for Horizon Ship Builder 0.2 (SpaceshipEditorMenu).
//    It feeds the pointer, wheel and keys to the builder movie, swallows presses over the
//    rectangles the movie publishes, merges the movie's settings into the user ini, runs the
//    movie's pill and color scheme file requests in the builder's own folders, and keeps a
//    counts-only log. It never changes the ship or a save: ship actions are game events the
//    movie sends through the game's own data manager.
// Why the plugin feeds input: in-game logs (p5) showed the window procedure saw every click
//    over Horizon panels while Scaleform raised no mouse event for them, so no Horizon
//    control could be clicked. The movie now hit-tests the fed pointer itself.
// Threads: the window procedure runs on the window thread. Scaleform calls run only when
//    the movie calls hsbDll, when the callback is installed on that same thread, or when a
//    coalesced drive message is delivered there. There is no per-frame movie poll. The
//    permanent task is a BSJobs worker that flushes the log, writes files and keeps the
//    window hook installed. It never calls Scaleform. The tick itself opens no file.
//    Once, on that worker, it reads the maker list and the plugin class letters, then
//    builds the finished index string. The window thread and the movie only receive
//    that string.
// Logging: counts, ids and tokens only. No key names, typed characters, file contents or
//    pill names are logged.
// Inputs: SFSE load, SpaceshipEditorMenu open and close events, the game window's messages,
//    and what the movie hands over (log, STATE, HOT and SET lines; file requests; the
//    ready ping). The module index is read once per visit. On 1.16.244 the handler form
//    arrays are empty, so that read logs the empty arrays and the movie then asks for the
//    makers of the form ids in the part list. The cache is freed on close. It never writes a form.
// Outputs: the movie calls listed at DriveMovie, the user ini, the builder's pill and scheme
//    files, and the log. Dependencies: CommonLibSF (SFSE), Win32, and the hsb_*.h headers.
// Author: Moragar. Last modified: 2026-12-28.

#include "hsb_classfile.h"
#include "hsb_guard.h"
#include "hsb_arrange.h"
#include "hsb_files.h"
#include "hsb_index.h"
#include "hsb_makers.h"
#include "hsb_partcache.h"
#include "hsb_freeadd.h"
#include "hsb_input.h"
#include "hsb_profile.h"
#include "hsb_settings.h"
#include "hsb_version.h"
#include "hsb_win32_files.h"

#define WIN32_LEAN_AND_MEAN
#include <Windows.h>
#include <windowsx.h>
#include <objbase.h>
#include <shlobj.h>

#include <algorithm>
#include <array>
#include <atomic>
#include <cstddef>
#include <cstdint>
#include <cstring>
#include <cstdio>
#include <deque>
#include <exception>
#include <mutex>
#include <string>
#include <unordered_map>
#include <unordered_set>
#include <utility>
#include <vector>

void (*g_shutdownUnhook)() = nullptr;

namespace probe_impl {

using hsb::w32::EnsureDirsFor;
using hsb::w32::FileExists;
using hsb::w32::NarrowPath;
using hsb::w32::ReadCapped;
using hsb::w32::WidenAscii;
using hsb::w32::Win32ProfileDisk;
using hsb::w32::WriteNew;
using hsb::w32::WriteReplace;

std::mutex g_qMu;
std::deque<std::string> g_queue;
std::wstring g_logPath;
std::atomic<bool> g_logReady{ false };
std::atomic<bool> g_menuOpen{ false };
// True while a menu other than the editor is open on top of it. Set from the
// menu open/close event, never from a timer or a frame check.
std::atomic<bool> g_overlayOpen{ false };
std::mutex g_overlayMu;
std::unordered_set<std::string> g_overlayMenus;
std::atomic<bool> g_wantHook{ false };
std::atomic<bool> g_removeSettled{ false };
std::atomic<bool> g_hooked{ false };
std::atomic<std::uintptr_t> g_prev{ 0 };
std::atomic<HWND> g_hwnd{ nullptr };
std::atomic<bool> g_sinkReady{ false };
std::atomic<int> g_winOp{ 0 };
std::atomic<bool> g_resetForms{ false };
std::atomic<bool> g_inDrive{ false };
std::atomic<std::uint32_t> g_movieTid{ 0 };
std::atomic<bool> g_drivePosted{ false };
std::atomic<bool> g_crossLogged{ false };
std::atomic<bool> g_indexPending{ false };
// Set on the job thread when the maker cache, or a queued maker ask, is ready
// for the movie to ask again. The next drive calls hsbMakers once and clears it.
std::atomic<bool> g_makersPending{ false };
std::atomic<bool> g_indexBuilt{ false };
std::atomic<bool> g_callbackNoted{ false };
std::atomic<unsigned> g_cbLogged{ 0 };
// Set after the job has read the player ini once this process, so the index sample
// sees Probe before it logs. The open event itself is too early for that read.
std::atomic<bool> g_settingsRead{ false };
// One native file write at a time (NativeWrite), and one job tick at a time.
std::atomic<bool> g_inNativeWrite{ false };
std::atomic<bool> g_inJobTick{ false };
// Set when a feed or the movie asked for a synchronous log write (FeedWantsSync,
// SYNC lines). OnMovieCall writes the log once those lines are in.
std::atomic<bool> g_syncAfter{ false };
std::mutex g_flushMu;
std::atomic<bool> g_mapped{ false };
std::atomic<bool> g_probeDebug{ false };
std::atomic<int> g_movieGen{ 0 };
std::atomic<int> g_saveResult{ -1 };
std::atomic<bool> g_applyPending{ false };
std::atomic<bool> g_writeIni{ false };
std::atomic<bool> g_needApply{ false };
std::atomic<bool> g_debugSent{ false };
std::atomic<unsigned> g_invokeMiss{ 0 };
// One bit per movie method whose call ended in a native fault this visit (InvokeText).
std::atomic<unsigned> g_invokeFault{ 0 };
std::mutex g_indexMu;
std::string g_index;
// Maker answers filled on the job thread after the index build. The movie
// callback only reads this map. Cleared with the index on close.
struct MakerAnswer {
	std::string maker;
	std::string type;
	std::string subtype;
	std::string category;
	char cls = 0;
};
std::mutex g_makerCacheMu;
std::unordered_map<std::uint32_t, MakerAnswer> g_makerCache;
std::atomic<bool> g_makerCacheReady{ false };
// Form ids the index walk saw, including parts with no maker. The published
// index string drops those parts, so the maker cache keeps the ids separately.
std::vector<std::uint32_t> g_makerWantIds;
// Form ids the movie asked for that were not in the cache yet. The movie
// thread only queues them. The job thread resolves them.
std::vector<std::uint32_t> g_makerAskIds;
constexpr std::size_t kMakerAskQueueCap = 4096;
// The shipped maker list plus the optional user file. Loaded once on the job
// thread. The movie thread only looks up. 0 until that read has finished.
std::mutex g_makerFileMu;
hsb::MakerTable g_makerTable;
// The shipped list before the user file is applied, so Reset can restore it.
hsb::MakerTable g_makerBase;
// The user override alone, so a save rewrites that file and not the shipped list.
hsb::MakerTable g_makerUser;
std::wstring g_makerUserPath;
std::atomic<int> g_makerFileState{ 0 };
// Runtime form id to class letter, filled once from the loaded plugin files.
// 0 until that read finishes. The map is not written after the flag is set.
std::mutex g_classFileMu;
std::unordered_map<std::uint32_t, char> g_classByForm;
std::atomic<int> g_classFileState{ 0 };
// Set when SFSE reports that game data, including the full compiled plugin list,
// has loaded. EnsureClassFiles does not latch before this flag.
std::atomic<bool> g_classDataReady{ false };
// A player assignment is written once, on the job thread, after a short quiet period.
std::atomic<bool> g_makerUserDirty{ false };
std::atomic<std::uint64_t> g_makerUserDue{ 0 };
std::atomic<std::uint64_t> g_makerUserGen{ 0 };
// Learned tabs and custom categories. Loaded once with the maker files.
// The movie thread only reads or queues a replace. The job thread writes
// categories_user.txt. makers.json is never opened for this.
std::wstring g_catPath;
std::string g_catText;
std::atomic<bool> g_catDirty{ false };
std::atomic<std::uint64_t> g_catDue{ 0 };
std::atomic<std::uint64_t> g_catGen{ 0 };
// The saved part lists (parts_cache.txt), loaded once with the maker files. The movie
// thread reads them and queues one tab at a time; the job thread writes the file.
std::wstring g_partPath;
hsb::PartCache g_partCache;
std::atomic<bool> g_partDirty{ false };
std::atomic<std::uint64_t> g_partDue{ 0 };
std::atomic<std::uint64_t> g_partGen{ 0 };
// The row check runs on the job tick, a slice per tick, once per visit. The movie gets
// the saved lists only after this visit's check finished (g_partReady == g_partVisit).
std::atomic<std::uint64_t> g_partVisit{ 0 };
std::atomic<std::uint64_t> g_partReady{ 0 };
// Under g_makerFileMu: where the check stopped, the visit it belongs to, and its drops.
hsb::PartCheckCursor g_partCursor;
std::uint64_t g_partCheckVisit = 0;
int g_partCheckDropped = 0;
// One keyword dump per visit, so the next open shows which read found them.
std::atomic<int> g_kwProbed{ 0 };
// Modules whose keywords were read this visit, and how many of them had any. Once
// enough reads came back empty the read is skipped for the rest of the visit
// (hsb::KeywordReadWorth).
std::atomic<int> g_kwTried{ 0 };
std::atomic<int> g_kwWith{ 0 };
// Forms whose keyword read faulted this visit. They are answered without their
// keywords and not read again until the builder closes.
hsb::FaultedForms g_kwFaulted;

// The movie generation that speaks protocol 0.2 (hsbFeed, hsbFiles, STATE, HOT, SET).
constexpr int kMovieGen = 2;

// Input shared between the movie thread (writes STATE and HOT) and the window thread.
std::mutex g_inMu;
hsb::InputState g_in;
hsb::HotArea g_hot;

// Tokens for hsbFeed. The window thread pushes. The movie thread drains when it is driven.
constexpr std::size_t kFeedCap = 256;
std::mutex g_feedMu;
std::deque<std::string> g_feed;

// Close summary counters (counts only).
std::atomic<unsigned> g_cPresses{ 0 };
std::atomic<unsigned> g_cEaten{ 0 };
std::atomic<unsigned> g_cWheels{ 0 };
std::atomic<unsigned> g_cKeys{ 0 };
std::atomic<unsigned> g_cChars{ 0 };
std::atomic<unsigned> g_cDropped{ 0 };
std::atomic<unsigned> g_cRaw{ 0 };
std::atomic<unsigned> g_cRawEaten{ 0 };

// Window thread only.
hsb::PressLedger g_keysEaten;
hsb::PressLedger g_buttonsEaten;
// Raw input ledgers, window thread only: each raw key and button follows its press. Other
// threads ask for the open reset through g_rawResetGen; the window thread applies it.
std::array<hsb::RawHeld, 256> g_rawKeys{};
unsigned g_rawButtons = 0;
unsigned g_rawSeenGen = 0;
std::atomic<unsigned> g_rawResetGen{ 0 };
int g_wheelRest = 0;
bool g_eatChar = false;

// Settings from SET and ARRANGE lines, merged into the user ini by the job thread.
std::mutex g_iniMu;
std::string g_apply;
std::vector<hsb::Setting> g_updates;
unsigned g_setRejected = 0;
std::wstring g_iniPath;
std::wstring g_docsRoot;
std::wstring g_docsBuilder;
std::wstring g_gameBuilder;

// File requests from hsbTakeFiles and the replies for hsbFiles.
constexpr std::size_t kFileQueueCap = 64;
constexpr int kFileJobsPerTick = 8;
std::mutex g_fileMu;
std::deque<std::string> g_fileReq;
std::deque<std::string> g_fileRep;

int g_formCount = 0;
bool g_formCapped = false;
UINT g_pingMsg = 0;
UINT g_driveMsg = 0;
constexpr int kWinInstall = 1;
constexpr int kWinRemove = 2;
constexpr int kWinConfirm = 3;
constexpr const wchar_t* kPrevProp = L"HorizonShipBuilder.PrevWndProc";
std::atomic<std::uint32_t> g_pingHits{ 0 };
std::atomic<std::uint32_t> g_pingSerial{ 0 };
std::atomic<std::uint32_t> g_pingPosted{ 0 };
std::atomic<std::uint32_t> g_pingSeen{ 0 };
std::atomic<std::uintptr_t> g_msgHook{ 0 };

void Enqueue(std::string line)
{
	if (line.empty()) return;
	// Probe=0 drops the line. Before the ini read, the line waits in memory so a
	// later Probe=1 can still write the boot lines. Neither path opens the file.
	if (g_settingsRead.load() && !g_probeDebug.load()) return;
	std::lock_guard lock(g_qMu);
	if (g_queue.size() >= 1024) return;
	g_queue.push_back(std::move(line));
}

void Fact(std::string_view id, std::string_view text)
{
	Enqueue(hsb::FactLine(id, text));
}

void WriteBatch(const std::deque<std::string>& batch)
{
	if (!g_logReady.load() || g_logPath.empty() || batch.empty()) return;
	if (!hsb::ProbeMayAppend(NarrowPath(g_logPath))) return;
	FILE* file = nullptr;
	if (_wfopen_s(&file, g_logPath.c_str(), L"ab") != 0 || !file) return;
	for (const auto& line : batch) {
		fwrite(line.data(), 1, line.size(), file);
		fwrite("\n", 1, 1, file);
	}
	fclose(file);
}

// Purpose: append every queued line to the probe log now. Callers: the job tick, NativeWrite
//    and the movie thread's sync points (Enter, a pill-name commit). Never throws: a failure
//    keeps the lines that were not written out of the log rather than ending the game.
//    g_flushMu keeps two callers' batches in order.
void FlushLog() noexcept
{
	// Default Probe=0: no open, no append, no flush of HorizonShipBuilder_probe.log.
	if (!hsb::ProbeLogWrites(g_settingsRead.load(), g_probeDebug.load())) return;
	try {
		std::lock_guard flush(g_flushMu);
		std::deque<std::string> batch;
		{
			std::lock_guard lock(g_qMu);
			batch.swap(g_queue);
		}
		WriteBatch(batch);
	} catch (...) {
	}
}

// Purpose: log a caught native fault without letting the logging itself throw.
void NoteFault(const char* where, const char* what) noexcept
{
	try {
		Fact("fault", std::string(where) + " " + (what ? std::string(what).substr(0, 120) : std::string("unknown")));
	} catch (...) {
	}
}

void PrepareLog()
{
	PWSTR docs = nullptr;
	if (FAILED(SHGetKnownFolderPath(FOLDERID_Documents, 0, nullptr, &docs)) || !docs) {
		REX::INFO("HorizonShipBuilder: Documents folder unavailable");
		return;
	}
	std::wstring path = docs;
	CoTaskMemFree(docs);
	path += L"\\My Games\\Starfield\\SFSE\\Logs\\HorizonShipBuilder_probe.log";
	if (!hsb::ProbeMayAppend(NarrowPath(path))) {
		REX::INFO("HorizonShipBuilder: log path rejected");
		return;
	}
	g_logPath = std::move(path);
	// The file stays closed until the player ini says Probe=1.
	Fact("boot", "HorizonShipBuilder " HSB_FILE_VERSION_STR);
}

void LogCursor(const char* when)
{
	CURSORINFO info{};
	info.cbSize = sizeof(info);
	const BOOL ok = GetCursorInfo(&info);
	char buf[160];
	snprintf(buf, sizeof(buf), "%s cursorQuery=%d flags=0x%X showing=%d",
		when, ok ? 1 : 0, ok ? info.flags : 0u,
		ok && (info.flags & CURSOR_SHOWING) ? 1 : 0);
	Fact("F16", buf);
}

// ---- builder input (protocol 0.2) ----------------------------------------------------------

unsigned MouseButton(UINT msg)
{
	switch (msg) {
	case WM_LBUTTONDOWN:
	case WM_LBUTTONDBLCLK:
	case WM_LBUTTONUP: return 1;
	case WM_RBUTTONDOWN:
	case WM_RBUTTONDBLCLK:
	case WM_RBUTTONUP: return 2;
	case WM_MBUTTONDOWN:
	case WM_MBUTTONDBLCLK:
	case WM_MBUTTONUP: return 3;
	default: return 0;
	}
}

bool IsButtonRelease(UINT msg)
{
	return msg == WM_LBUTTONUP || msg == WM_RBUTTONUP || msg == WM_MBUTTONUP;
}

void ToStage(HWND hwnd, int cx, int cy, const hsb::InputState& in, int& sx, int& sy)
{
	RECT rc{};
	int cw = 1;
	int ch = 1;
	if (GetClientRect(hwnd, &rc)) {
		cw = rc.right - rc.left;
		ch = rc.bottom - rc.top;
	}
	hsb::ClientToStage(cx, cy, cw, ch, in.view, sx, sy);
}

// Purpose: wake the window thread once so it can deliver queued input, file replies
//    and settings. One posted message covers every change until it runs. Nothing is
//    posted before the movie has called in, and this is not a frame poll.
void AskDrive()
{
	if (g_movieTid.load() == 0) return;
	HWND hwnd = g_hwnd.load();
	if (!hwnd || g_driveMsg == 0) return;
	if (g_drivePosted.exchange(true)) return;
	if (!PostMessageW(hwnd, g_driveMsg, 0, 0)) g_drivePosted.store(false);
}

// Consecutive moves collapse into the newest one, so a fast mouse never fills the queue.
void Feed(std::string token, bool move)
{
	bool changed = false;
	{
		std::lock_guard lock(g_feedMu);
		if (move && !g_feed.empty() && g_feed.back().rfind("M M ", 0) == 0) {
			g_feed.back() = std::move(token);
			changed = true;
		} else if (g_feed.size() >= kFeedCap) {
			g_cDropped.fetch_add(1);
		} else {
			g_feed.push_back(std::move(token));
			changed = true;
		}
	}
	if (changed) AskDrive();
}

std::string TakeFeed()
{
	std::deque<std::string> batch;
	{
		std::lock_guard lock(g_feedMu);
		batch.swap(g_feed);
	}
	std::string out;
	for (const auto& token : batch) {
		out += token;
		out += '\n';
	}
	return out;
}

void ResetInput()
{
	{
		std::lock_guard lock(g_inMu);
		g_in = hsb::InputState{};
		g_hot = hsb::HotArea{};
	}
	{
		std::lock_guard lock(g_feedMu);
		g_feed.clear();
	}
	g_cPresses.store(0);
	g_cEaten.store(0);
	g_cWheels.store(0);
	g_cKeys.store(0);
	g_cChars.store(0);
	g_cDropped.store(0);
	g_cRaw.store(0);
	g_cRawEaten.store(0);
	// The raw ledgers belong to the window thread: it applies this reset on its next message.
	g_rawResetGen.fetch_add(1);
}

std::string CountsNow()
{
	hsb::InputCounts c;
	c.presses = g_cPresses.load();
	c.eaten = g_cEaten.load();
	c.wheels = g_cWheels.load();
	c.keys = g_cKeys.load();
	c.chars = g_cChars.load();
	c.dropped = g_cDropped.load();
	c.raw = g_cRaw.load();
	c.rawEaten = g_cRawEaten.load();
	return hsb::CountsLine(c);
}

// The character a key types on the active layout without Shift, uppercase; 0 for none or a
// dead key. Hotkeys compare against this, the same way the movie names them.
int KeyChar(unsigned vk)
{
	const UINT mapped = MapVirtualKeyW(vk, MAPVK_VK_TO_CHAR);
	if (mapped == 0 || (mapped & 0x80000000u) != 0) return 0;
	unsigned c = mapped & 0xFFFFu;
	if (c >= 'a' && c <= 'z') c = c - 'a' + 'A';
	return c < 128 ? static_cast<int>(c) : 0;
}

// Text fields get characters from the key press itself, so typing works whether or not the
// game's message loop translates keys. Flag 4 leaves the keyboard's dead-key state alone.
void FeedTypedChars(unsigned vk, LPARAM lp, const hsb::InputState& in)
{
	BYTE state[256] = {};
	if (!GetKeyboardState(state)) return;
	wchar_t buf[4] = {};
	const UINT scan = static_cast<UINT>((lp >> 16) & 0xFF);
	const int n = ToUnicodeEx(vk, scan, state, buf, 4, 4, GetKeyboardLayout(0));
	for (int i = 0; i < n && i < 4; ++i) {
		const unsigned code = static_cast<unsigned>(buf[i]);
		if (!hsb::CharForText(code, in)) continue;
		Feed("C " + std::to_string(code), false);
		g_cChars.fetch_add(1);
	}
}

// Purpose: the raw key ledger at an open or when focus returns (hsb_input.h RawLedgerOpen):
//    the ledger is rebuilt from the keys down now (they stay the game's); every other entry,
//    including one left from the last visit, is cleared. Window thread only.
void RawLedgerRefresh()
{
	bool down[256] = {};
	hsb::RawPollDown(down, [](unsigned vk) { return (GetAsyncKeyState(static_cast<int>(vk)) & 0x8000) != 0; });
	hsb::RawLedgerOpen(g_rawKeys.data(), g_rawKeys.size(), down);
	g_rawButtons = 0;
}

// Purpose: keep the raw key ledger while Horizon handles no input (hsb_input.h RawKeySeen).
//    Mouse and HID records are skipped after the header read, so this stays cheap.
void RawKeyOutside(LPARAM lp)
{
	RAWINPUTHEADER head{};
	UINT size = sizeof(head);
	if (GetRawInputData(reinterpret_cast<HRAWINPUT>(lp), RID_HEADER, &head, &size, sizeof(RAWINPUTHEADER)) == static_cast<UINT>(-1)) return;
	if (head.dwType != RIM_TYPEKEYBOARD) return;
	RAWINPUT raw{};
	size = sizeof(raw);
	if (GetRawInputData(reinterpret_cast<HRAWINPUT>(lp), RID_INPUT, &raw, &size, sizeof(RAWINPUTHEADER)) == static_cast<UINT>(-1)) return;
	const unsigned vk = static_cast<unsigned>(raw.data.keyboard.VKey);
	if (vk == 0 || vk >= 0xFF) return;
	hsb::RawKeySeen((raw.data.keyboard.Flags & RI_KEY_BREAK) != 0, g_rawKeys[vk]);
}

// Purpose: the raw input rules (hsb_input.h RawKeyEdge, RawMouseEdge) for one WM_INPUT.
// Inputs: the message's lParam, the movie's last STATE and HOT. Outputs: true when the game
//    must not see the record. Reading a record does not use it up: a record we pass is read
//    again by the game. HID and unreadable records always pass.
void NoteFreeAddMove();

bool RawInputEaten(HWND hwnd, LPARAM lp, const hsb::InputState& in, const hsb::HotArea& hot)
{
	RAWINPUT raw{};
	UINT size = sizeof(raw);
	if (GetRawInputData(reinterpret_cast<HRAWINPUT>(lp), RID_INPUT, &raw, &size, sizeof(RAWINPUTHEADER)) == static_cast<UINT>(-1)) return false;
	if (raw.header.dwType == RIM_TYPEKEYBOARD) {
		const unsigned vk = static_cast<unsigned>(raw.data.keyboard.VKey);
		if (vk == 0 || vk >= 0xFF) return false;
		const bool release = (raw.data.keyboard.Flags & RI_KEY_BREAK) != 0;
		bool eats = false;
		if (!release && g_rawKeys[vk] == hsb::RawHeld::none && !hsb::RawKeyPasses(vk)) {
			const bool ctrl = (GetKeyState(VK_CONTROL) & 0x8000) != 0;
			const bool shift = (GetKeyState(VK_SHIFT) & 0x8000) != 0;
			const bool alt = (GetKeyState(VK_MENU) & 0x8000) != 0;
			eats = hsb::KeyPress(vk, KeyChar(vk), ctrl, alt, shift, false, in).eat;
		}
		return hsb::RawKeyEdge(release, g_rawKeys[vk], eats);
	}
	if (raw.header.dwType == RIM_TYPEMOUSE) {
		const unsigned flags = static_cast<unsigned>(raw.data.mouse.usButtonFlags);
		// Motion only. Always pass it: the 618e845 log ate 5517 of 7851 raw packets
		// (rawEaten), froze Scaleform's cursor, and a Settings click then landed
		// outside HsbSettings. Button records follow RawMouseEdge, which keeps a
		// press over a Horizon rectangle from the game. Wheel records stay modal.
		if (flags == 0) {
			// Raw motion is the player moving. It always reaches the game. The
			// Free Add gate uses it only to stop ignoring the recenter snap.
			NoteFreeAddMove();
			return false;
		}
		POINT pt{};
		int sx = -1;
		int sy = -1;
		if (GetCursorPos(&pt) && ScreenToClient(hwnd, &pt)) ToStage(hwnd, pt.x, pt.y, in, sx, sy);
		const bool modal = in.capture || in.text || in.arrange;
		const hsb::RawMouseCall call = hsb::RawMouseEdge(flags, modal, hsb::HotContains(hot, sx, sy), g_rawButtons);
		g_rawButtons = call.held;
		return call.eat;
	}
	return false;
}

// Purpose: apply the 0.2 input rules (hsb_input.h) to one window message.
// Inputs: the message, the movie's last STATE and HOT. Outputs: true when the game must not
//    see the message. Dependencies: Feed (tokens for the movie), the press ledgers.
bool HandleBuilderInput(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp)
{
	// A menu on top of the editor, ShipCrewMenu included, owns the mouse and the
	// keys. Passing the message through leaves the published hangar rectangles
	// unused until that menu closes. No poll: the menu event sets the flag.
	if (g_overlayOpen.load()) return false;
	hsb::InputState in;
	hsb::HotArea hot;
	{
		std::lock_guard lock(g_inMu);
		in = g_in;
		hot = g_hot;
	}
	switch (msg) {
	case WM_INPUT: {
		g_cRaw.fetch_add(1);
		const bool eat = RawInputEaten(hwnd, lp, in, hot);
		if (eat) g_cRawEaten.fetch_add(1);
		return eat;
	}
	case WM_MOUSEMOVE: {
		int sx = 0;
		int sy = 0;
		ToStage(hwnd, GET_X_LPARAM(lp), GET_Y_LPARAM(lp), in, sx, sy);
		// Feed Horizon, then let the game see the move. Swallowing it here would keep
		// Scaleform from updating mouseX/mouseY, because this hook runs before the game.
		if (hsb::MoveEdge().feed) Feed("M M " + std::to_string(sx) + " " + std::to_string(sy), true);
		return false;
	}
	case WM_LBUTTONDOWN:
	case WM_LBUTTONDBLCLK:
	case WM_LBUTTONUP:
	case WM_RBUTTONDOWN:
	case WM_RBUTTONDBLCLK:
	case WM_RBUTTONUP:
	case WM_MBUTTONDOWN:
	case WM_MBUTTONDBLCLK:
	case WM_MBUTTONUP: {
		const unsigned button = MouseButton(msg);
		const bool release = IsButtonRelease(msg);
		int sx = 0;
		int sy = 0;
		ToStage(hwnd, GET_X_LPARAM(lp), GET_Y_LPARAM(lp), in, sx, sy);
		const hsb::PointerCall call = hsb::PointerEdge(!release, release, false, hsb::HotContains(hot, sx, sy), g_buttonsEaten.Held(button));
		g_buttonsEaten.Set(button, !release && call.eat);
		if (!release) {
			g_cPresses.fetch_add(1);
			if (call.eat) g_cEaten.fetch_add(1);
		}
		// Horizon controls answer the left button only; the others are only kept from the game.
		if (button == 1 && call.feed) {
			Feed(std::string(release ? "M U " : "M D ") + std::to_string(sx) + " " + std::to_string(sy) + (call.eat ? " 1" : " 0"), false);
		}
		return call.eat;
	}
	case WM_MOUSEWHEEL: {
		POINT pt{ GET_X_LPARAM(lp), GET_Y_LPARAM(lp) };
		ScreenToClient(hwnd, &pt);
		int sx = 0;
		int sy = 0;
		ToStage(hwnd, pt.x, pt.y, in, sx, sy);
		// Over the hangar page's cards the wheel is the game's (hsb::WheelInside).
		const hsb::PointerCall call = hsb::PointerEdge(false, false, true, hsb::WheelInside(in, hot, sx, sy), false);
		const int steps = hsb::WheelSteps(GET_WHEEL_DELTA_WPARAM(wp), g_wheelRest);
		g_cWheels.fetch_add(1);
		if (call.feed && steps != 0) {
			Feed("W " + std::to_string(steps) + " " + std::to_string(sx) + " " + std::to_string(sy) + (call.eat ? " 1" : " 0"), false);
		}
		return call.eat;
	}
	case WM_KEYDOWN:
	case WM_SYSKEYDOWN: {
		const unsigned vk = static_cast<unsigned>(wp) & 0xFFu;
		const bool repeat = (lp & 0x40000000) != 0;
		const bool ctrl = (GetKeyState(VK_CONTROL) & 0x8000) != 0;
		const bool shift = (GetKeyState(VK_SHIFT) & 0x8000) != 0;
		const bool alt = msg == WM_SYSKEYDOWN || (GetKeyState(VK_MENU) & 0x8000) != 0;
		const hsb::KeyCall call = hsb::KeyPress(vk, KeyChar(vk), ctrl, alt, shift, repeat, in);
		if (!repeat) g_keysEaten.Set(vk, call.eat);
		// The auto-repeats of a press Horizon took stay Horizon's until the release, even after
		// that press closed the last popup: the game sees both halves of a key press or neither.
		const bool eat = call.eat || (repeat && g_keysEaten.Held(vk));
		if (call.token[0] != '\0') Feed(std::string("K ") + call.token, false);
		// A translated WM_CHAR follows its key press before the next press, so it goes with
		// the press: the game never gets a character for a key it did not see.
		g_eatChar = eat;
		if (eat) {
			g_cKeys.fetch_add(1);
			if (in.text && call.eat) FeedTypedChars(vk, lp, in);
		}
		return eat;
	}
	case WM_KEYUP:
	case WM_SYSKEYUP: {
		const unsigned vk = static_cast<unsigned>(wp) & 0xFFu;
		const bool held = g_keysEaten.Held(vk);
		g_keysEaten.Set(vk, false);
		return held;
	}
	case WM_CHAR:
	case WM_DEADCHAR: {
		const bool eat = g_eatChar || in.capture || in.text || in.arrange;
		g_eatChar = false;
		return eat;
	}
	default:
		return false;
	}
}

void DriveFromInput();
void TryInstallCallback();
void TryIndex();
void FillMakerCache(void);
void FillAskedMakers(void);
void RememberMakerId(std::uint32_t id);
void QueueMakerAsk(std::uint32_t id);
void PokeMakers(void);

LRESULT CALLBACK ProbeWnd(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp)
{
	auto chain = reinterpret_cast<WNDPROC>(g_prev.load());
	if (!hsb::ChainIsLive(chain)) {
		chain = reinterpret_cast<WNDPROC>(GetPropW(hwnd, kPrevProp));
		if (hsb::ChainIsLive(chain)) g_prev.store(reinterpret_cast<std::uintptr_t>(chain));
	}
	if (g_pingMsg != 0 && msg == g_pingMsg) {
		g_pingHits.fetch_add(1);
		g_pingSeen.store(static_cast<std::uint32_t>(wp));
		// The hook's existing ping, not a frame poll. Retry the callback only until it
		// attaches. The index is built on the job tick, not on this thread.
		if (g_menuOpen.load() && !g_callbackNoted.load()) TryInstallCallback();
	}
	if (g_driveMsg != 0 && msg == g_driveMsg) DriveFromInput();
	const unsigned rawGen = g_rawResetGen.load();
	if (rawGen != g_rawSeenGen) {
		g_rawSeenGen = rawGen;
		RawLedgerRefresh();
	}
	// Focus loss: no raw release is left to eat and no stale entry decides a later press.
	if ((msg == WM_ACTIVATEAPP && wp == FALSE) || msg == WM_KILLFOCUS || (msg == WM_ACTIVATE && LOWORD(wp) == WA_INACTIVE)) {
		hsb::RawLedgerFocusLost(g_rawKeys.data(), g_rawKeys.size());
		g_rawButtons = 0;
	} else if ((msg == WM_ACTIVATEAPP && wp != FALSE) || msg == WM_SETFOCUS) {
		RawLedgerRefresh();
	}
	if (g_menuOpen.load() && g_movieGen.load() == kMovieGen) {
		// A raw record kept from the game still goes to DefWindowProc, which frees it.
		if (HandleBuilderInput(hwnd, msg, wp, lp)) return msg == WM_INPUT ? DefWindowProcW(hwnd, msg, wp, lp) : 0;
	} else if (msg == WM_INPUT) {
		// Before the handshake and while closed the game gets every record; the ledger notes
		// which keys it saw go down (MF-1: a key held through the open must keep its release).
		RawKeyOutside(lp);
	} else if (msg == WM_KEYDOWN || msg == WM_LBUTTONDOWN || msg == WM_RBUTTONDOWN || msg == WM_MBUTTONDOWN) {
		g_keysEaten.Clear();
		g_buttonsEaten.Clear();
		g_eatChar = false;
		hsb::RawLedgerOpen(g_rawKeys.data(), g_rawKeys.size(), nullptr);
		g_rawButtons = 0;
	}
	if (!chain) return DefWindowProcW(hwnd, msg, wp, lp);
	return CallWindowProcW(chain, hwnd, msg, wp, lp);
}

BOOL CALLBACK FindGameWindow(HWND hwnd, LPARAM lp)
{
	auto* out = reinterpret_cast<HWND*>(lp);
	DWORD pid = 0;
	GetWindowThreadProcessId(hwnd, &pid);
	if (pid != GetCurrentProcessId() || !IsWindowVisible(hwnd)) return TRUE;
	if (GetWindow(hwnd, GW_OWNER) != nullptr) return TRUE;
	*out = hwnd;
	return FALSE;
}

HWND GameWindow()
{
	HWND hwnd = nullptr;
	EnumWindows(FindGameWindow, reinterpret_cast<LPARAM>(&hwnd));
	return hwnd;
}

void InstallOnWindowThread(HWND hwnd)
{
	if (!hwnd) return;
	if (GetWindowThreadProcessId(hwnd, nullptr) != GetCurrentThreadId()) {
		Fact("F37", "install skipped off the window thread");
		return;
	}
	if (g_hooked.load() && g_hwnd.load() == hwnd &&
		hsb::ChainIsLive(reinterpret_cast<void*>(g_prev.load()))) {
		Fact("F37", "hook already in the chain");
		if (!g_callbackNoted.load()) TryInstallCallback();
		return;
	}
	auto* current = reinterpret_cast<WNDPROC>(GetWindowLongPtrW(hwnd, GWLP_WNDPROC));
	if (current == ProbeWnd) {
		auto prev = g_prev.load();
		if (!hsb::ChainIsLive(reinterpret_cast<void*>(prev)))
			prev = reinterpret_cast<std::uintptr_t>(GetPropW(hwnd, kPrevProp));
		if (!hsb::ChainIsLive(reinterpret_cast<void*>(prev))) {
			Fact("F37", "probe procedure already installed with an empty chain");
			return;
		}
		SetPropW(hwnd, kPrevProp, reinterpret_cast<HANDLE>(prev));
		g_prev.store(prev);
		g_hwnd.store(hwnd);
		g_hooked.store(true);
		Fact("F37", "probe procedure already installed");
		if (!g_callbackNoted.load()) TryInstallCallback();
		return;
	}
	auto* prev = reinterpret_cast<WNDPROC>(SetWindowLongPtrW(hwnd, GWLP_WNDPROC, reinterpret_cast<LONG_PTR>(ProbeWnd)));
	auto* now = reinterpret_cast<WNDPROC>(GetWindowLongPtrW(hwnd, GWLP_WNDPROC));
	if (now != ProbeWnd || !hsb::ChainIsLive(prev)) {
		Fact("F37", "hook installed=0");
		return;
	}
	SetPropW(hwnd, kPrevProp, reinterpret_cast<HANDLE>(prev));
	g_prev.store(reinterpret_cast<std::uintptr_t>(prev));
	g_hwnd.store(hwnd);
	g_hooked.store(true);
	char buf[160];
	snprintf(buf, sizeof(buf), "hook installed=1 hwnd=%p previous=%p coreModule=%d",
		static_cast<void*>(hwnd), static_cast<void*>(prev),
		GetModuleHandleA("HorizonUI.dll") ? 1 : 0);
	Fact("F37", buf);
	if (!g_callbackNoted.load()) TryInstallCallback();
}

void RemoveOnWindowThread(HWND hwnd)
{
	if (!hwnd) return;
	if (GetWindowThreadProcessId(hwnd, nullptr) != GetCurrentThreadId()) {
		Fact("F37", "remove skipped off the window thread");
		return;
	}
	auto* current = reinterpret_cast<WNDPROC>(GetWindowLongPtrW(hwnd, GWLP_WNDPROC));
	const auto chain = reinterpret_cast<WNDPROC>(g_prev.load());
	if (!hsb::ChainIsLive(chain)) {
		Fact("F37", "probe procedure already installed with an empty chain");
		return;
	}
	if (!hsb::ShouldRestoreWndProc(current, reinterpret_cast<void*>(ProbeWnd))) {
		g_removeSettled.store(true);
		Fact("F37", "left a newer window procedure in place; probe stays next and stops logging");
		return;
	}
	auto* swapped = reinterpret_cast<WNDPROC>(SetWindowLongPtrW(hwnd, GWLP_WNDPROC, reinterpret_cast<LONG_PTR>(chain)));
	if (swapped != ProbeWnd) {
		SetWindowLongPtrW(hwnd, GWLP_WNDPROC, reinterpret_cast<LONG_PTR>(swapped));
		Fact("F37", "left a newer window procedure in place; probe stays next and stops logging");
		return;
	}
	RemovePropW(hwnd, kPrevProp);
	g_hooked.store(false);
	g_hwnd.store(nullptr);
	g_prev.store(0);
	Fact("F37", "restored the previous window procedure");
}

void ConfirmOrReinstall(HWND hwnd)
{
	if (!hwnd) return;
	if (GetWindowThreadProcessId(hwnd, nullptr) != GetCurrentThreadId()) return;
	auto* current = reinterpret_cast<WNDPROC>(GetWindowLongPtrW(hwnd, GWLP_WNDPROC));
	if (current == ProbeWnd) return;
	const auto before = g_pingHits.load();
	if (current) CallWindowProcW(current, hwnd, g_pingMsg, 0, 0);
	if (g_pingHits.load() != before) return;
	g_hooked.store(false);
	Fact("F37", "hook missing after a newer restore; will reinstall");
	InstallOnWindowThread(hwnd);
}

void UnhookIfTop()
{
	HWND hwnd = g_hwnd.load();
	const auto chain = reinterpret_cast<WNDPROC>(g_prev.load());
	if (!hwnd || !chain) return;
	auto* current = reinterpret_cast<WNDPROC>(GetWindowLongPtrW(hwnd, GWLP_WNDPROC));
	if (!hsb::ShouldRestoreWndProc(current, reinterpret_cast<void*>(ProbeWnd))) return;
	SetWindowLongPtrW(hwnd, GWLP_WNDPROC, reinterpret_cast<LONG_PTR>(chain));
	g_hooked.store(false);
	g_hwnd.store(nullptr);
	g_prev.store(0);
}

struct ArmShutdown
{
	ArmShutdown() { g_shutdownUnhook = &UnhookIfTop; }
};

ArmShutdown g_armShutdown;

void DispatchWindowOp(int op, HWND hwnd)
{
	if (op == kWinInstall) InstallOnWindowThread(hwnd);
	else if (op == kWinRemove) RemoveOnWindowThread(hwnd);
	else if (op == kWinConfirm) ConfirmOrReinstall(hwnd);
}

LRESULT CALLBACK GetMsgThunk(int code, WPARAM wp, LPARAM lp)
{
	if (code >= 0 && g_winOp.load() != 0) {
		const int op = g_winOp.exchange(0);
		HWND hwnd = g_hwnd.load();
		if (!hwnd) hwnd = GameWindow();
		DispatchWindowOp(op, hwnd);
		const auto hook = reinterpret_cast<HHOOK>(g_msgHook.exchange(0));
		if (hook) UnhookWindowsHookEx(hook);
	}
	(void)wp;
	(void)lp;
	return CallNextHookEx(nullptr, code, wp, lp);
}

void RunOnWindowThread(HWND hwnd, int op)
{
	if (!hwnd || op == 0) return;
	const DWORD tid = GetWindowThreadProcessId(hwnd, nullptr);
	if (tid == 0) return;
	if (tid == GetCurrentThreadId()) {
		DispatchWindowOp(op, hwnd);
		return;
	}
	int idle = 0;
	if (!g_winOp.compare_exchange_strong(idle, op)) return;
	g_hwnd.store(hwnd);
	HHOOK hook = SetWindowsHookExW(WH_GETMESSAGE, GetMsgThunk, nullptr, tid);
	if (!hook) {
		g_winOp.store(0);
		Fact("F37", "window-thread hook could not be scheduled");
		return;
	}
	g_msgHook.store(reinterpret_cast<std::uintptr_t>(hook));
	if (!PostMessageW(hwnd, WM_NULL, 0, 0)) {
		UnhookWindowsHookEx(hook);
		g_msgHook.store(0);
		g_winOp.store(0);
		Fact("F37", "window-thread request was not posted");
	}
}

std::string InvokeString(RE::Scaleform::GFx::Value& result)
{
	if (result.IsString() && result.GetString()) return result.GetString();
	return {};
}

struct FormRead
{
	RE::TESForm* form;
	const char* editor;
	unsigned type;
	int fault;
};

FormRead ReadForm(std::uint32_t formId)
{
	FormRead out{};
	__try {
		out.form = RE::TESForm::LookupByID(static_cast<RE::TESFormID>(formId));
		if (out.form) {
			out.editor = out.form->GetFormEditorID();
			out.type = static_cast<unsigned>(out.form->GetFormType());
		}
	} __except (EXCEPTION_EXECUTE_HANDLER) {
		out.fault = 1;
	}
	return out;
}

// Purpose: the runtime form id of one plugin's local record.
// Inputs: the plugin file name and the local id (load-order byte cleared).
// Outputs: the id LookupByID accepts, or 0 when that plugin is not loaded.
//    Full, medium, and light plugins use the compile index the game assigned.
// Dependencies: TESDataHandler::compiledFileCollection. Read only.
// Author: Moragar. Last modified: 2026-12-28.
int PluginNameMatch(const char* left, const char* right)
{
	if (!left || !right) return 0;
	while (*left && *right) {
		char a = *left;
		char b = *right;
		if (a >= 'A' && a <= 'Z') a = static_cast<char>(a - 'A' + 'a');
		if (b >= 'A' && b <= 'Z') b = static_cast<char>(b - 'A' + 'a');
		if (a != b) return 0;
		++left;
		++right;
	}
	return *left == '\0' && *right == '\0' ? 1 : 0;
}

std::uint32_t RuntimeFormId(const char* plugin, std::uint32_t localId)
{
	if (!plugin || !plugin[0] || localId == 0) return 0;
	auto* data = RE::TESDataHandler::GetSingleton();
	if (!data) return 0;
	std::uint32_t found = 0;
	__try {
		RE::BSTArray<RE::TESFile*>* groups[3] = {
			&data->compiledFileCollection.files,
			&data->compiledFileCollection.mediumFiles,
			&data->compiledFileCollection.smallFiles,
		};
		for (int g = 0; g < 3 && !found; ++g) {
			const auto n = groups[g]->size();
			for (std::uint32_t i = 0; i < n && !found; ++i) {
				RE::TESFile* file = (*groups[g])[i];
				if (!file || !PluginNameMatch(file->fileName, plugin)) continue;
				const auto flags = static_cast<std::uint32_t>(file->fileFlags.get());
				if ((flags & static_cast<std::uint32_t>(RE::TESFile::Flags::kSmall)) != 0)
					found = 0xFE000000u | (static_cast<std::uint32_t>(file->fileIndex.smallIndex) << 12) | (localId & 0xFFFu);
				else if ((flags & static_cast<std::uint32_t>(RE::TESFile::Flags::kMedium)) != 0)
					found = 0xFD000000u | (static_cast<std::uint32_t>(file->fileIndex.mediumIndex) << 16) | (localId & 0xFFFFu);
				else
					found = (static_cast<std::uint32_t>(file->fileIndex.fullIndex) << 24) | (localId & 0x00FFFFFFu);
			}
		}
	} __except (EXCEPTION_EXECUTE_HANDLER) {
		return 0;
	}
	return found;
}

// Purpose: copy the compiled plugin names for the class-file scan.
// Inputs: a caller-owned slot array. Outputs: the copied count, or -1 on a fault.
//    skipped counts plugins whose file name cannot be opened. Full, medium and
//    small compiled lists are all walked. No C++ object with a destructor lives
//    in this function, so the __try matches RuntimeFormId.
// Author: Moragar. Last modified: 2026-12-28.
struct ClassPluginSlot
{
	char name[260];
	std::uint8_t order;
};

int CopyCompiledPlugins(ClassPluginSlot* slots, int cap, int* skipped)
{
	if (!slots || cap <= 0 || !skipped) return -1;
	*skipped = 0;
	auto* data = RE::TESDataHandler::GetSingleton();
	if (!data) return -1;
	int count = 0;
	__try {
		RE::BSTArray<RE::TESFile*>* groups[3] = {
			&data->compiledFileCollection.files,
			&data->compiledFileCollection.mediumFiles,
			&data->compiledFileCollection.smallFiles,
		};
		for (int g = 0; g < 3; ++g) {
			const auto n = groups[g]->size();
			for (std::uint32_t i = 0; i < n; ++i) {
				RE::TESFile* file = (*groups[g])[i];
				if (!file) {
					++*skipped;
					continue;
				}
				char name[260];
				std::memcpy(name, file->fileName, 260);
				name[259] = '\0';
				if (!hsb::ClassFileNameOk(name)) {
					++*skipped;
					continue;
				}
				if (count >= cap) {
					++*skipped;
					continue;
				}
				std::memcpy(slots[count].name, name, 260);
				slots[count].order = file->compileIndex;
				++count;
			}
		}
	} __except (EXCEPTION_EXECUTE_HANDLER) {
		return -1;
	}
	return count;
}

// Later values for the same key replace earlier ones; the first position is kept.
void QueueSetting(const hsb::Setting& s)
{
	std::lock_guard lock(g_iniMu);
	for (auto& row : g_updates) {
		if (hsb::EqualsFold(row.section, s.section) && hsb::EqualsFold(row.key, s.key)) {
			row = s;
			return;
		}
	}
	if (g_updates.size() < hsb::kMaxSettingUpdates) g_updates.push_back(s);
}

// Purpose: act on one line from hsbTakeLines.
// Inputs: the raw line (protocol lines are parsed before any log trimming) and its log-safe copy.
// Outputs: input state, swallow rectangles, queued settings, or one log fact.
// Dependencies: hsb_input.h (STATE, HOT), hsb_settings.h (SET, ARRANGE whitelist).
void NoteMovieLine(const std::string& raw, const std::string& clean)
{
	std::string syncTag;
	if (hsb::SyncLine(clean, syncTag)) {
		Fact("sync", syncTag);
		g_syncAfter.store(true);
		return;
	}
	if (raw.rfind("STATE ", 0) == 0) {
		std::lock_guard lock(g_inMu);
		g_in = hsb::ParseState(raw, g_in);
		return;
	}
	if (raw.rfind("HOT ", 0) == 0) {
		hsb::HotArea area = hsb::ParseHot(std::string_view(raw).substr(4));
		std::lock_guard lock(g_inMu);
		g_hot = std::move(area);
		return;
	}
	if (raw.rfind("SET ", 0) == 0 || raw.rfind("ARRANGE ", 0) == 0) {
		const bool set = raw[0] == 'S';
		const std::string_view body = std::string_view(raw).substr(set ? 4 : 8);
		if (body == "END") {
			g_writeIni.store(true);
			return;
		}
		if (!set && (body == "open" || body == "saved" || body == "cancel")) {
			Fact("movie", clean);
			return;
		}
		hsb::Setting s;
		if (set ? hsb::ParseSetBody(body, s) : hsb::ParseArrangeBody(body, s)) {
			QueueSetting(s);
		} else {
			std::lock_guard lock(g_iniMu);
			++g_setRejected;
		}
		return;
	}
	std::uint32_t formId = 0;
	if (hsb::ParseFormLine(clean, formId)) {
		const int slot = hsb::NextFormSlot(g_formCount);
		if (slot < 0) {
			if (!g_formCapped) {
				g_formCapped = true;
				Fact("F2a", "form lookup cap reached");
			}
			return;
		}
		g_formCount = slot;
		const FormRead read = ReadForm(formId);
		const char* editor = read.editor;
		char buf[320];
		snprintf(buf, sizeof(buf),
			"id=%08X found=%d type=%u editor=%s maker=not-exposed class=not-exposed size=not-exposed fault=%d",
			formId, read.form ? 1 : 0, read.type,
			editor && editor[0] ? editor : "(empty)", read.fault);
		Fact("F2a", buf);
		return;
	}
	if (clean.rfind("PARTS ", 0) == 0) {
		g_formCount = 0;
		g_formCapped = false;
	}
	Fact("movie", clean);
}

// Purpose: call one method of the movie that takes a number or nothing, or hands a value
//    back (hsbSetDebug, hsbSaved, hsbTakeLines, hsbProbeStage, hsbWake), and keep a native
//    fault inside the game's Scaleform code from ending the game, as GuardedInvoke does
//    for the text methods. No call into the movie is made without one of the two guards.
// Inputs: the open menu, the method's name, where to put the returned value (nullptr:
//    none wanted), one argument (nullptr: the method takes none). Menu and name are set.
// Outputs: 1 when the method ran, 0 when the movie has no such method or the call failed,
//    -1 when the call ended in a native fault.
// Dependencies: none. No C++ object to unwind in the __try function, as in GuardedInvoke.
// Known limit: a last guard, not a repair (see GuardedInvoke).
// Author: Moragar. Last modified: 2026-12-11.
int GuardedCall(RE::IMenu* menu, const char* name, RE::Scaleform::GFx::Value* result, const RE::Scaleform::GFx::Value* arg)
{
	__try {
		return menu->menuObj.Invoke(name, result, arg, arg ? 1u : 0u) ? 1 : 0;
	} __except (EXCEPTION_EXECUTE_HANDLER) {
		return -1;
	}
}

// Purpose: GuardedCall plus the log line for a fault.
// Inputs: as GuardedCall, and the method's bit in g_invokeFault.
// Outputs: GuardedCall's result. A native fault is logged once per visit and method as
//    "invoke fault <name>", and the log is written out at once, as InvokeText does. A
//    missing method is the caller's to report (some of these are optional).
// Dependencies: GuardedCall, Fact, FlushLog.
// Author: Moragar. Last modified: 2026-12-11.
int CallMovie(RE::IMenu* menu, const char* name, unsigned faultBit, RE::Scaleform::GFx::Value* result, const RE::Scaleform::GFx::Value* arg)
{
	const int ran = GuardedCall(menu, name, result, arg);
	if (ran < 0 && (g_invokeFault.fetch_or(faultBit) & faultBit) == 0) {
		Fact("movie", std::string("invoke fault ") + name);
		FlushLog();
	}
	return ran;
}

void NoteWindowMap(RE::IMenu* menu)
{
	HWND hwnd = g_hwnd.load();
	if (!hwnd) hwnd = GameWindow();
	RECT rc{};
	int cw = 0;
	int ch = 0;
	if (hwnd && GetClientRect(hwnd, &rc)) {
		cw = rc.right - rc.left;
		ch = rc.bottom - rc.top;
	}
	std::string stage = "stage=unknown";
	if (menu && menu->menuObj.IsObject()) {
		RE::Scaleform::GFx::Value result;
		if (CallMovie(menu, "hsbProbeStage", 256u, &result, nullptr) > 0) {
			const std::string got = InvokeString(result);
			if (!got.empty()) stage = got;
		}
	}
	char buf[220];
	snprintf(buf, sizeof(buf), "client=%dx%d %s", cw, ch, stage.c_str());
	Fact("map", buf);
}

// Purpose: call one method of the movie with one argument, and keep a native fault inside
//    the game's Scaleform code (an access violation while the movie runs the call) from
//    ending the game.
// Inputs: the open menu, the method's name, one argument. All three are set.
// Outputs: 1 when the method ran, 0 when the movie has no such method or the call failed,
//    -1 when the call ended in a native fault.
// Dependencies: none. Split from InvokeText so the __try function has no C++ object to
//    unwind, as CallInstall is.
// Known limit: this is a last guard, not a repair. The fault ended the movie's call half
//    way, so the builder's screen may be wrong until it is closed and opened again.
// Author: Moragar. Last modified: 2026-12-10.
int GuardedInvoke(RE::IMenu* menu, const char* name, const RE::Scaleform::GFx::Value* arg)
{
	__try {
		return menu->menuObj.Invoke(name, nullptr, arg, 1) ? 1 : 0;
	} __except (EXCEPTION_EXECUTE_HANDLER) {
		return -1;
	}
}

// Purpose: hand one text to a method of the movie (hsbIndex, hsbApply, hsbFeed, hsbFiles).
// Inputs: the open menu, the method's name, that method's bit, the text (empty: no call).
// Outputs: the call made. A splice that lacks a method fails the drive that uses it, so
//    each method's failure is logged once per visit (missBit is its bit in g_invokeMiss).
//    A native fault inside the call is logged once per visit and method as "invoke fault
//    <name>" (g_invokeFault), and the log is written out at once: after a fault the game
//    may not reach the job tick that writes it. The line carries the method's name only,
//    never the text.
// Dependencies: GuardedInvoke, Fact, FlushLog.
// Author: Moragar. Last modified: 2026-12-10.
void InvokeText(RE::IMenu* menu, const char* name, unsigned missBit, const std::string& text)
{
	if (!menu || text.empty()) return;
	RE::Scaleform::GFx::Value arg;
	arg = text.c_str();
	const int ran = GuardedInvoke(menu, name, &arg);
	if (ran > 0) return;
	if (ran < 0) {
		if ((g_invokeFault.fetch_or(missBit) & missBit) == 0) {
			Fact("movie", std::string("invoke fault ") + name);
			FlushLog();
		}
		return;
	}
	if ((g_invokeMiss.fetch_or(missBit) & missBit) == 0) Fact("movie", std::string("invoke failed ") + name);
}

std::string TakeReplies()
{
	std::deque<std::string> batch;
	{
		std::lock_guard lock(g_fileMu);
		batch.swap(g_fileRep);
	}
	std::string out;
	for (const auto& line : batch) {
		if (!out.empty()) out += '\n';
		out += line;
	}
	return out;
}

// Purpose: read the lines the movie queued during this drive, including the capture
//    state a popup open just changed. Inputs: the open menu. Outputs: NoteMovieLine
//    for each line (STATE, HOT, settings, log). Dependencies: hsbTakeLines, through
//    the guarded call (CallMovie). A missing method is logged once per visit. An
//    empty return is normal.
void PullMovieLines(RE::IMenu* menu)
{
	if (!menu || !menu->menuObj.IsObject()) return;
	RE::Scaleform::GFx::Value result;
	const int ran = CallMovie(menu, "hsbTakeLines", 32u, &result, nullptr);
	if (ran <= 0) {
		if (ran == 0 && (g_invokeMiss.fetch_or(32u) & 32u) == 0) Fact("movie", "invoke failed hsbTakeLines");
		return;
	}
	const std::string body = InvokeString(result);
	std::size_t at = 0;
	while (at < body.size()) {
		const auto next = body.find('\n', at);
		std::string raw = body.substr(at, next == std::string::npos ? std::string::npos : next - at);
		at = next == std::string::npos ? body.size() : next + 1;
		if (!raw.empty() && raw.back() == '\r') raw.pop_back();
		const std::string clean = hsb::SanitizeFact(raw);
		if (!clean.empty()) NoteMovieLine(raw, clean);
	}
}

// Purpose: hand the movie what the plugin collected since the last drive.
// Inputs: the open menu. Outputs: hsbIndex (once per visit), hsbMakers (once when
//    the maker cache or a queued fill is ready), hsbApply (settings),
//    hsbSetDebug, hsbFeed (input tokens), hsbSaved (ini write result), hsbFiles (file replies).
//    Runs on the thread that asked for the drive. A nested call, from the movie calling
//    back into hsbDll while one of these invokes is running, does nothing.
void DriveMovie(RE::IMenu* menu)
{
	if (!menu) return;
	if (g_inDrive.exchange(true)) return;
	struct Clear
	{
		~Clear() { g_inDrive.store(false); }
	} clear;
	if (g_indexPending.exchange(false)) {
		std::string blob;
		{
			std::lock_guard lock(g_indexMu);
			blob = g_index;
		}
		InvokeText(menu, "hsbIndex", 8u, blob);
	}
	if (g_makersPending.exchange(false)) {
		// One notice per finished cache or queued fill. The movie asks again only
		// while makersLate is set, and lateMakers clears that flag before it asks.
		const int ran = CallMovie(menu, "hsbMakers", 512u, nullptr, nullptr);
		if (ran == 0 && (g_invokeMiss.fetch_or(512u) & 512u) == 0) Fact("movie", "invoke failed hsbMakers");
	}
	if (g_applyPending.exchange(false)) {
		std::string blob;
		{
			std::lock_guard lock(g_iniMu);
			blob = g_apply;
		}
		InvokeText(menu, "hsbApply", 1u, blob);
	}
	if (g_probeDebug.load() && !g_debugSent.exchange(true)) {
		RE::Scaleform::GFx::Value arg;
		arg = 1.0;
		CallMovie(menu, "hsbSetDebug", 64u, nullptr, &arg);
	}
	const std::string feed = TakeFeed();
	bool textActive = false;
	{
		std::lock_guard lock(g_inMu);
		textActive = g_in.text;
	}
	if (hsb::FeedWantsSync(feed, textActive)) {
		FlushLog();
		g_syncAfter.store(true);
	}
	InvokeText(menu, "hsbFeed", 2u, feed);
	const int saved = g_saveResult.exchange(-1);
	if (saved >= 0) {
		RE::Scaleform::GFx::Value arg;
		arg = static_cast<double>(saved);
		CallMovie(menu, "hsbSaved", 128u, nullptr, &arg);
	}
	InvokeText(menu, "hsbFiles", 4u, TakeReplies());
	// A click handled above can open a popup. The nested hsbDll that would publish the new
	// capture is ignored while this drive is running, so read the lines once more now.
	// The next message then swallows the whole screen and feeds the popup. Not a frame poll.
	PullMovieLines(menu);
}

// Requests beyond the queue cap fail at once, so the movie never waits on a lost request.
void QueueFileRequests(const std::string& blob)
{
	std::size_t at = 0;
	unsigned refused = 0;
	while (at < blob.size()) {
		const auto next = blob.find('\n', at);
		std::string line = blob.substr(at, next == std::string::npos ? std::string::npos : next - at);
		at = next == std::string::npos ? blob.size() : next + 1;
		if (line.empty()) continue;
		std::lock_guard lock(g_fileMu);
		if (g_fileReq.size() < kFileQueueCap) {
			g_fileReq.push_back(std::move(line));
			continue;
		}
		hsb::FileRequest r;
		if (hsb::ParseFileRequest(line, r)) g_fileRep.push_back(hsb::FileReply(r.id, false, ""));
		++refused;
	}
	if (refused > 0) Fact("files", "queue full refused=" + std::to_string(refused));
}

void DropIndex()
{
	std::lock_guard lock(g_indexMu);
	g_index.clear();
	g_index.shrink_to_fit();
	g_indexPending.store(false);
	{
		std::lock_guard cache(g_makerCacheMu);
		g_makerCache.clear();
		g_makerWantIds.clear();
		g_makerAskIds.clear();
	}
	g_makerCacheReady.store(false);
	g_makersPending.store(false);
	g_kwProbed.store(0);
	g_kwTried.store(0);
	g_kwWith.store(0);
	g_kwFaulted.Clear();
}

// Purpose: tell the movie this visit has no recipe index, so it can walk the
//    category menu once instead. Inputs: none. Outputs: g_index "F" and the
//    pending flag, delivered as hsbIndex on the next drive. Nothing while the
//    builder is closed. Dependencies: g_indexMu. Does not open a file.
// Author: Moragar. Last modified: 2026-12-06.
void MarkIndexFailed()
{
	if (!g_menuOpen.load()) return;
	{
		std::lock_guard lock(g_indexMu);
		g_index = "F";
	}
	g_indexPending.store(true);
}

void ClearIndex()
{
	DropIndex();
	g_indexBuilt.store(false);
	g_movieTid.store(0);
	g_crossLogged.store(false);
	g_callbackNoted.store(false);
	g_cbLogged.store(0);
	g_drivePosted.store(false);
}

std::string CopyEditor(const char* text)
{
	if (!text || !text[0]) return {};
	std::string out;
	out.reserve(64);
	for (std::size_t i = 0; text[i] != '\0' && i < 128; ++i) out.push_back(text[i]);
	return out;
}

// Keyword editor ids sit in BGSKeyword::formEditorID, the field HasKeywordString
// compares. A ship part is a BGSGenericBaseForm. Its editor id follows the
// navmesh base. The header comment repeats that base's offset on the field, so
// the asserts below are the offset this code uses. A constructible object and a
// form list have no editor-id member, so those strings stay empty. Confirm one
// category keyword and one ship part in game 1.16.244 before relying on grouping.
static_assert(sizeof(RE::TESForm) == 0x38);
static_assert(offsetof(RE::BGSKeyword, formEditorID) == 0x38);
static_assert(sizeof(RE::TESBoundObject) == 0xE8);
static_assert(sizeof(RE::BGSNavmeshableObject) == 0x8);
static_assert(sizeof(RE::BGSEditorID) == 0x10);
static_assert(offsetof(RE::BGSGenericBaseForm, formEditorID) == sizeof(RE::TESBoundObject) + sizeof(RE::BGSNavmeshableObject));
static_assert(offsetof(RE::BGSGenericBaseForm, formEditorID) == 0xF0);

// via, when set: v the virtual returned text, m the embedded editor-id field did, - neither.
// Keyword evidence: BGSKeyword::formEditorID is the field HasKeywordString compares
// (CommonLibSF BGSKeywordForm.cpp). Its offset is the first member after TESForm.
// Ship-part evidence: BGSGenericBaseForm declares that field and asserts the object
// size. The field follows the navmesh base. The header comment repeats the base
// offset, so that comment is not used. No public plugin was found that reads a
// ship-part editor id on 1.16.244; the Probe=1 sample line is the in-game proof.
std::string EditorIdOf(RE::TESForm* form, char* via)
{
	if (via) *via = '-';
	if (!form) return {};
	if (auto copied = CopyEditor(form->GetFormEditorID()); !copied.empty()) {
		if (via) *via = 'v';
		return copied;
	}
	const char* member = nullptr;
	if (form->GetFormType() == RE::FormType::kKYWD) {
		if (auto* keyword = form->As<RE::BGSKeyword>()) member = keyword->formEditorID.c_str();
	} else if (form->GetFormType() == RE::FormType::kGBFM) {
		if (auto* part = form->As<RE::BGSGenericBaseForm>()) member = part->formEditorID.c_str();
	}
	auto copied = CopyEditor(member);
	if (!copied.empty() && via) *via = 'm';
	return copied;
}

struct IndexResult
{
	int cats;
	int dropped;
	int parts;
	int makers;
	int scanCap;
	int partsCap;
	int childCap;
	int nested;
	int sampleKwSeen;
	int sampleKw;
	char sampleKwVia;
	int samplePartSeen;
	int samplePart;
	char samplePartVia;
	int sampleWaitMaker;
	char sampleMaker[48];
	int unknown;
	int kwCopied;
	int kwIds;
	int cobjCopied;
	int gbfmCopied;
	int benchVia;
	int compHits;
	int compFault;
	int classA;
	int classB;
	int classC;
	int classM;
	int noClass;
	char why[16];
};

void CopySampleMaker(char* dest, std::size_t cap, std::string_view maker)
{
	if (!dest || cap == 0) return;
	std::size_t n = 0;
	for (char ch : maker) {
		if (n + 1 >= cap) break;
		if (ch < 32 || ch == 127) continue;
		dest[n++] = ch;
	}
	dest[n] = '\0';
}

// Copies constructible-object pointers while the form-array read lock is held.
// Unlock is in __finally so an access violation cannot leave that lock taken.
// No object with a destructor lives across that boundary.
struct RecipeCopy
{
	std::uint32_t count;
	int capped;
};

constexpr std::uint32_t kCobjScanCap = 32768;

RecipeCopy CopyConstructibleForms(RE::TESForm** dest, std::uint32_t cap)
{
	RecipeCopy out{};
	if (!dest || cap == 0) return out;
	auto* data = RE::TESDataHandler::GetSingleton();
	if (!data) return out;
	auto& slot = data->formArrays[static_cast<std::size_t>(RE::FormType::kCOBJ)];
	slot.lock.LockRead();
	__try {
		const auto n = slot.formArray.size();
		out.capped = n > cap ? 1 : 0;
		const std::uint32_t limit = out.capped ? cap : static_cast<std::uint32_t>(n);
		for (std::uint32_t i = 0; i < limit; ++i) {
			RE::TESForm* form = slot.formArray[i].get();
			if (form != nullptr && out.count < cap) dest[out.count++] = form;
		}
	} __finally {
		slot.lock.UnlockRead();
	}
	return out;
}

// Purpose: the number of forms in one handler array, capped, without copying pointers.
// Inputs: the form type and the cap. Outputs: the capped count, and whether the array
//    was longer than the cap. On 1.16.244 every type returns 0; a zero size is not a fault.
// Dependencies: TESDataHandler::formArrays. Read only. The lock is released on every path.
std::uint32_t TypedFormCount(RE::FormType type, int* capped, std::uint32_t cap)
{
	if (capped) *capped = 0;
	auto* data = RE::TESDataHandler::GetSingleton();
	if (!data || cap == 0) return 0;
	auto& slot = data->formArrays[static_cast<std::size_t>(type)];
	slot.lock.LockRead();
	std::uint32_t n = 0;
	__try {
		const auto size = slot.formArray.size();
		if (size > cap) {
			if (capped) *capped = 1;
			n = cap;
		} else {
			n = static_cast<std::uint32_t>(size);
		}
	} __finally {
		slot.lock.UnlockRead();
	}
	return n;
}

void SetWhy(IndexResult* result, const char* why)
{
	if (!result || !why) return;
	snprintf(result->why, sizeof(result->why), "%s", why);
}

// Copies one form array's pointers while its read lock is held. Unlock is in
// __finally so an access violation cannot leave that lock taken.
RecipeCopy CopyTypedForms(RE::FormType type, RE::TESForm** dest, std::uint32_t cap)
{
	RecipeCopy out{};
	if (!dest || cap == 0) return out;
	auto* data = RE::TESDataHandler::GetSingleton();
	if (!data) return out;
	auto& slot = data->formArrays[static_cast<std::size_t>(type)];
	slot.lock.LockRead();
	__try {
		const auto n = slot.formArray.size();
		out.capped = n > cap ? 1 : 0;
		const std::uint32_t limit = out.capped ? cap : static_cast<std::uint32_t>(n);
		for (std::uint32_t i = 0; i < limit; ++i) {
			RE::TESForm* form = slot.formArray[i].get();
			if (form != nullptr && out.count < cap) dest[out.count++] = form;
		}
	} __finally {
		slot.lock.UnlockRead();
	}
	return out;
}

// The first keyword examined is the Probe sample, so a missed list still says
// whether editor ids can be read. A match returns that form.
RE::TESForm* FindEditor(RE::TESForm* const* forms, std::uint32_t count, const char* want, IndexResult* sampleKeyword)
{
	if (!forms || !want) return nullptr;
	for (std::uint32_t i = 0; i < count; ++i) {
		auto* form = forms[i];
		if (!form) continue;
		char via = '-';
		auto editor = EditorIdOf(form, &via);
		if (sampleKeyword && sampleKeyword->sampleKwSeen == 0 && form->GetFormType() == RE::FormType::kKYWD) {
			sampleKeyword->sampleKwSeen = 1;
			sampleKeyword->sampleKw = editor.empty() ? 0 : 1;
			sampleKeyword->sampleKwVia = via;
		}
		if (!editor.empty() && editor == want) return form;
	}
	return nullptr;
}

// A manufacturer keyword is the same id the card logo shows, including a mod
// keyword such as DM_KYWD_ShipModuleManufacturerAntares.
bool IsManufacturerId(std::string_view editor)
{
	return editor.find("ShipModuleManufacturer") != std::string_view::npos;
}

// Starfield.esm WorkbenchShipBuildingKeyword. The ship-module record notes publish this
// id (0x0029C480). On 1.16.244 the handler form arrays are empty, so an editor-id scan
// never sees this keyword. LookupByID still confirms it, and the editor id must say this name.
constexpr std::uint32_t kShipBenchFormId = 0x0029C480;

// The component registry key. BGSKeywordForm::GetFormComponentType returns this string.
// A generic base form does not inherit BGSKeywordForm; its keywords live in that registry.
constexpr const char* kKeywordComponent = "BGSKeywordForm_Component";

bool SameText(const char* left, const char* right)
{
	if (!left || !right) return false;
	while (*left && *left == *right) {
		++left;
		++right;
	}
	return *left == *right;
}

// A vtable slot is executable code in the game. A data pointer is not.
bool LooksLikeCode(std::uintptr_t address)
{
	if (address < 0x10000) return false;
	MEMORY_BASIC_INFORMATION info{};
	if (VirtualQuery(reinterpret_cast<void*>(address), &info, sizeof(info)) != sizeof(info)) return false;
	if (info.State != MEM_COMMIT) return false;
	const DWORD executable = PAGE_EXECUTE | PAGE_EXECUTE_READ | PAGE_EXECUTE_READWRITE | PAGE_EXECUTE_WRITECOPY;
	return (info.Protect & executable) != 0;
}

// Purpose: the engine's own component-type string, not a temporary we built.
// Inputs: none. Outputs: the static "BGSKeywordForm_Component" string, or null.
//    VTABLE[0] is the component vtable. Its slot 1 is GetFormComponentType, and
//    that getter does not read its object, so a null receiver is enough.
//    VTABLE[1] slot 1 is IKeywordFormBase::HasKeyword and is not called.
//    A local BSFixedString can miss the registry when the lookup compares the
//    string object itself. Dependencies: the BGSKeywordForm vtable. Read only.
const RE::BSFixedString* EngineKeywordKey()
{
	static const RE::BSFixedString* held = nullptr;
	static int tried = 0;
	if (tried) return held;
	tried = 1;
	const auto address = RE::BGSKeywordForm::VTABLE[0].address();
	if (!address) return nullptr;
	using getter_t = const RE::BSFixedString& (*)(const void*);
	auto* slots = reinterpret_cast<getter_t*>(address);
	__try {
		const auto& name = slots[1](nullptr);
		const char* text = name.c_str();
		if (text && SameText(text, kKeywordComponent)) held = &name;
	} __except (EXCEPTION_EXECUTE_HANDLER) {
		held = nullptr;
	}
	return held;
}

// Purpose: find the keyword component for one form.
// Inputs: the form and the registry key. Outputs: the component, or null.
// Dependencies: FormComponentLookup::GetForForm (CommonLibSF id 47393). Read only.
RE::BGSKeywordForm* LookupKeywordComponent(const RE::TESForm* form, const RE::BSFixedString* key)
{
	using func_t = void (*)(const RE::TESForm*, void**, std::uint32_t, const RE::BSFixedString*);
	REL::Relocation<func_t> func{ RE::ID::FormComponentLookup::GetForForm };
	void* out[2]{};
	func(form, out, 6, key);
	return static_cast<RE::BGSKeywordForm*>(out[0]);
}

// Purpose: copy keyword pointers out of one component.
// Inputs: a component and a pointer buffer. Outputs: how many keyword forms were
//    copied, 0 when the array is empty, or -1 when the read faults or a pointer
//    is not a keyword. A ship module has a handful of keywords; more than 64 is
//    not trusted. Dependencies: none. Read only.
int CopyKeywordPointers(RE::BGSKeywordForm* component, RE::BGSKeyword** dest, int cap)
{
	if (!component || !dest || cap <= 0) return 0;
	int count = 0;
	__try {
		const auto n = component->keywords.size();
		if (n == 0) return 0;
		if (n > 64) return -1;
		const int limit = n > static_cast<std::uint32_t>(cap) ? cap : static_cast<int>(n);
		for (int i = 0; i < limit; ++i) {
			auto* keyword = component->keywords[static_cast<std::uint32_t>(i)];
			if (!keyword) continue;
			if (keyword->GetFormType() != RE::FormType::kKYWD) return -1;
			dest[count++] = keyword;
		}
	} __except (EXCEPTION_EXECUTE_HANDLER) {
		return -1;
	}
	return count;
}

// Purpose: accept an object only when its component type is the keyword component.
// Inputs: a candidate pointer. Outputs: copied keywords, 0 when it is some other
//    object, or -1 on a fault. A pointer at the IKeywordFormBase subobject has
//    VTABLE[1], whose slot 1 is HasKeyword, so that pointer is stepped back to
//    the component and only VTABLE[0] slot 1 is called. Dependencies:
//    CopyKeywordPointers. Read only.
int AcceptKeywordComponent(void* component, RE::BGSKeyword** dest, int cap)
{
	if (!component || !dest || cap <= 0) return 0;
	const auto primary = RE::BGSKeywordForm::VTABLE[0].address();
	const auto second = RE::BGSKeywordForm::VTABLE[1].address();
	__try {
		using getter_t = const RE::BSFixedString& (*)(const void*);
		auto* slots = *reinterpret_cast<getter_t**>(component);
		auto vt = reinterpret_cast<std::uintptr_t>(slots);
		if (vt == second) {
			component = static_cast<unsigned char*>(component) - sizeof(void*);
			slots = *reinterpret_cast<getter_t**>(component);
			vt = reinterpret_cast<std::uintptr_t>(slots);
		}
		if (vt != primary) return 0;
		if (!slots || !LooksLikeCode(reinterpret_cast<std::uintptr_t>(slots[1]))) return 0;
		const auto& name = slots[1](component);
		const char* text = name.c_str();
		if (!text || !SameText(text, kKeywordComponent)) return 0;
	} __except (EXCEPTION_EXECUTE_HANDLER) {
		return -1;
	}
	return CopyKeywordPointers(static_cast<RE::BGSKeywordForm*>(component), dest, cap);
}

bool PointerExecutable(void* object)
{
	if (!object) return false;
	std::uintptr_t slot = 0;
	__try {
		slot = *reinterpret_cast<std::uintptr_t*>(object);
	} __except (EXCEPTION_EXECUTE_HANDLER) {
		return false;
	}
	return LooksLikeCode(slot);
}

// Purpose: find a keyword component stored on the object when the registry misses.
// Inputs: an object and how many bytes of it to walk. Outputs: copied keywords, or 0.
//    Each aligned pointer is used only when it has an executable vtable and its
//    component type names BGSKeywordForm_Component. A short pointer array on the
//    object is walked the same way. Dependencies: AcceptKeywordComponent. Read only.
int ScanObjectKeywords(const void* object, int bytes, RE::BGSKeyword** dest, int cap)
{
	if (!object || bytes < 0x40 || !dest || cap <= 0) return 0;
	auto* raw = reinterpret_cast<const unsigned char*>(object);
	for (int off = 0x38; off + static_cast<int>(sizeof(void*)) <= bytes; off += 8) {
		void* slot = nullptr;
		__try {
			slot = *reinterpret_cast<void* const*>(raw + off);
		} __except (EXCEPTION_EXECUTE_HANDLER) {
			continue;
		}
		if (PointerExecutable(slot)) {
			const int direct = AcceptKeywordComponent(slot, dest, cap);
			if (direct > 0) return direct;
		}
		struct RawArray
		{
			std::uint32_t count;
			std::uint32_t capacity;
			void** data;
		};
		RawArray array{};
		__try {
			array = *reinterpret_cast<const RawArray*>(raw + off);
		} __except (EXCEPTION_EXECUTE_HANDLER) {
			continue;
		}
		if (array.count < 1 || array.count > 16 || array.capacity < array.count || array.capacity > 32 || !array.data) continue;
		for (std::uint32_t i = 0; i < array.count; ++i) {
			void* item = nullptr;
			__try {
				item = array.data[i];
			} __except (EXCEPTION_EXECUTE_HANDLER) {
				break;
			}
			if (!PointerExecutable(item)) continue;
			const int nested = AcceptKeywordComponent(item, dest, cap);
			if (nested > 0) return nested;
		}
	}
	return 0;
}

// The template is a separate form. Its keyword component is not the module's
// unless the module itself has none. A bad offset stays a null.
RE::TESForm* TemplateOf(RE::TESForm* form)
{
	if (!form || form->GetFormType() != RE::FormType::kGBFM) return nullptr;
	auto* part = form->As<RE::BGSGenericBaseForm>();
	if (!part) return nullptr;
	RE::TESForm* tmpl = nullptr;
	__try {
		tmpl = part->genericBaseFormTemplate;
	} __except (EXCEPTION_EXECUTE_HANDLER) {
		return nullptr;
	}
	if (!tmpl || tmpl->GetFormType() != RE::FormType::kGBFT) return nullptr;
	return tmpl;
}

// path: 0 none, 1 the component registry, 2 a pointer on the module, 3 its template.
// ptr: the registry returned an object. count: keywords copied, or -1 on a fault.
struct ModuleKeywords
{
	int path;
	int ptr;
	int count;
	// CopyKeywordPointers already refuses a list longer than 64. Vanilla ship
	// modules carry at most 7 keywords; the wider copy keeps a later class
	// keyword from being dropped when a mod adds more than 8.
	RE::BGSKeyword* kw[64];
};

// Purpose: the keywords on one module.
// Inputs: the form and a local registry key used when the engine key is missing.
// Outputs: ModuleKeywords. A generic base form does not inherit BGSKeywordForm,
//    so As<BGSKeywordForm> is not a possible cast. The registry is tried first.
//    When it returns no keywords, the module and then its template are walked.
// Dependencies: LookupKeywordComponent, ScanObjectKeywords. Read only.
ModuleKeywords ReadModuleKeywords(RE::TESForm* form, const RE::BSFixedString* localKey)
{
	ModuleKeywords out{};
	if (!form || form->GetFormType() != RE::FormType::kGBFM) return out;
	const auto* engine = EngineKeywordKey();
	const auto* key = engine ? engine : localKey;
	RE::BGSKeywordForm* component = nullptr;
	if (key && RE::ID::FormComponentLookup::GetForForm.offset() != 0) {
		__try {
			component = LookupKeywordComponent(form, key);
		} __except (EXCEPTION_EXECUTE_HANDLER) {
			component = nullptr;
		}
	}
	if (component) {
		out.ptr = 1;
		const int copied = CopyKeywordPointers(component, out.kw, 64);
		if (copied > 0) {
			out.path = 1;
			out.count = copied;
			return out;
		}
		if (copied < 0) out.count = -1;
	}
	const int scanned = ScanObjectKeywords(form, static_cast<int>(sizeof(RE::BGSGenericBaseForm)), out.kw, 64);
	if (scanned > 0) {
		out.path = 2;
		out.ptr = 1;
		out.count = scanned;
		return out;
	}
	if (auto* tmpl = TemplateOf(form)) {
		// The module's own registry entry can be empty while the template still
		// holds the keyword component. Ask the same verified lookup on the template
		// before the pointer scan. path 4 is that template registry read.
		RE::BGSKeywordForm* onTemplateForm = nullptr;
		if (key && RE::ID::FormComponentLookup::GetForForm.offset() != 0) {
			__try {
				onTemplateForm = LookupKeywordComponent(tmpl, key);
			} __except (EXCEPTION_EXECUTE_HANDLER) {
				onTemplateForm = nullptr;
			}
		}
		if (onTemplateForm) {
			out.ptr = 1;
			const int copied = CopyKeywordPointers(onTemplateForm, out.kw, 64);
			if (copied > 0) {
				out.path = 4;
				out.count = copied;
				return out;
			}
			if (copied < 0) out.count = -1;
		}
		const int onTemplate = ScanObjectKeywords(tmpl, static_cast<int>(sizeof(RE::BGSGenericBaseFormTemplate)), out.kw, 64);
		if (onTemplate > 0) {
			out.path = 3;
			out.ptr = 1;
			out.count = onTemplate;
			return out;
		}
	}
	return out;
}

// Purpose: the maker named by keywords already read from one module.
// Inputs: up to eight keyword forms. A ShipModuleManufacturer editor id is the
//    logo keyword and wins. An editor id containing _Mfr_ is the other mark, the
//    same token a category keyword uses when a mod splits a tab by maker.
// Outputs: the display name, or empty. A category form list is not read here.
//    That list names tabs, not parts, and parts that share a tab have no _Mfr_ mark.
// Dependencies: EditorIdOf and MakerOf. Read only.
std::string MakerFromKeywords(const ModuleKeywords& read)
{
	if (read.count <= 0) return {};
	std::string marked;
	for (int i = 0; i < read.count && i < 64; ++i) {
		if (!read.kw[i]) continue;
		const auto editor = EditorIdOf(read.kw[i], nullptr);
		if (editor.empty()) continue;
		if (IsManufacturerId(editor)) {
			auto maker = hsb::MakerOf(editor);
			if (!maker.empty()) return maker;
		}
		if (marked.empty() && editor.find("_Mfr_") != std::string_view::npos) {
			marked = hsb::MakerOf(editor);
		}
	}
	return marked;
}

std::string MakerFromModule(RE::TESForm* form, const RE::BSFixedString* key, IndexResult* result)
{
	const auto read = ReadModuleKeywords(form, key);
	if (read.count < 0) {
		if (result) ++result->compFault;
		return {};
	}
	if (read.count > 0 && result) ++result->compHits;
	return MakerFromKeywords(read);
}

// Purpose: the reactor class on one module, from the same keyword read as the maker.
// Inputs: the module form. Outputs: A, B, C or M when exactly one ShipModuleClass
//    keyword is present; 0 when none is, or when two class keywords disagree.
//    A missing keyword is not "no class". Cockpits and habs simply have none.
// Dependencies: ReadModuleKeywords, EditorIdOf, hsb::ClassLetter. Read only.
//    Called once per module while the index is built, never per frame.
// Author: Moragar. Last modified: 2026-12-28.
char FileClassOf(std::uint32_t formId)
{
	if (!formId || g_classFileState.load() == 0) return 0;
	std::lock_guard lock(g_classFileMu);
	const auto found = g_classByForm.find(formId);
	if (found == g_classByForm.end()) return 0;
	return found->second;
}

char ClassFromModule(RE::TESForm* form, const RE::BSFixedString* key)
{
	// The plugin-file read is the class source that works on 1.16.244.
	// The keyword component lookup stays as the fallback when the file had no row.
	if (form) {
		const char cached = FileClassOf(form->GetFormID());
		if (cached == 'A' || cached == 'B' || cached == 'C' || cached == 'M') return cached;
	}
	const auto read = ReadModuleKeywords(form, key);
	if (read.count <= 0) return 0;
	// Starfield.esm publishes these four keyword records. Mods reference the same
	// records, so a form-id match works when the editor id is missing. The editor
	// id is the fallback, and it must still be exactly ShipModuleClassA/B/C/M.
	struct ClassKeyword
	{
		std::uint32_t localId;
		const char* editor;
		char letter;
		RE::TESForm* form;
	};
	static ClassKeyword kClassKeywords[] = {
		{ 0x0026FE57, "ShipModuleClassA", 'A', nullptr },
		{ 0x0026FE56, "ShipModuleClassB", 'B', nullptr },
		{ 0x0026FE55, "ShipModuleClassC", 'C', nullptr },
		{ 0x0026FE54, "ShipModuleClassM", 'M', nullptr },
	};
	static int resolved = 0;
	if (!resolved) {
		resolved = 1;
		for (auto& want : kClassKeywords) {
			const auto runtime = RuntimeFormId("Starfield.esm", want.localId);
			const FormRead hit = ReadForm(runtime ? runtime : want.localId);
			if (hit.fault || !hit.form || hit.form->GetFormType() != RE::FormType::kKYWD) continue;
			if (EditorIdOf(hit.form, nullptr) != want.editor) continue;
			want.form = hit.form;
		}
	}
	char found = 0;
	for (int i = 0; i < read.count && i < 64; ++i) {
		if (!read.kw[i]) continue;
		char letter = 0;
		for (const auto& want : kClassKeywords) {
			if (want.form && read.kw[i] == want.form) {
				letter = want.letter;
				break;
			}
		}
		if (!letter) letter = hsb::ClassLetter(EditorIdOf(read.kw[i], nullptr));
		if (!letter) continue;
		if (found && found != letter) return 0;
		found = letter;
	}
	return found;
}

// Purpose: copy category keywords from the recipe list, including one nested list.
// Inputs: the list, the depth (0 is the list itself), and the index result for the
//    nested flag. Outputs: categories appended until the cap. A keyword already
//    copied is skipped. This only reads. It does not add a form or edit the list.
// Dependencies: EditorIdOf, CategoryLabel. Called from BuildShipIndex, which is
//    inside the existing fault handler.
void AppendCategoryKeywords(RE::BGSListForm* list, std::vector<hsb::IndexCategory>& cats, int depth, IndexResult* result)
{
	if (!list || depth > 1) return;
	const auto listed = list->arrayOfForms.size();
	for (std::uint32_t i = 0; i < listed && cats.size() < hsb::kIndexCatCap; ++i) {
		auto* form = list->arrayOfForms[i];
		if (!form) continue;
		if (form->GetFormType() == RE::FormType::kFLST) {
			if (result) result->nested = 1;
			if (auto* child = form->As<RE::BGSListForm>())
				AppendCategoryKeywords(child, cats, depth + 1, result);
			continue;
		}
		if (form->GetFormType() != RE::FormType::kKYWD) continue;
		const auto id = form->GetFormID();
		bool seen = false;
		for (const auto& have : cats) {
			if (have.formId == id) {
				seen = true;
				break;
			}
		}
		if (seen) continue;
		auto editor = EditorIdOf(form, nullptr);
		if (editor.empty()) continue;
		// The list holds every keyword a mod might file a module under, including
		// station pieces and "Base [Maker]" splits. The menu only tabs the player
		// categories. A manufacturer split is not a tile; its bracket is the maker.
		if (!hsb::ShowOnGrid(editor)) {
			if (result) ++result->dropped;
			continue;
		}
		auto name = hsb::CategoryLabel(editor);
		if (name.empty()) continue;
		bool dup = false;
		for (const auto& have : cats) {
			if (hsb::EqFold(have.name, name)) {
				dup = true;
				break;
			}
		}
		if (dup) {
			if (result) ++result->dropped;
			continue;
		}
		hsb::IndexCategory cat;
		cat.formId = id;
		cat.name = std::move(name);
		cat.editorId = std::move(editor);
		cat.count = 0;
		cats.push_back(std::move(cat));
	}
}

// Purpose: build the read-only module index once per visit.
// Inputs: the game's loaded forms. The ship bench keyword is read by its published
//    form id, not by scanning editor ids. Each module's manufacturer is the
//    ShipModuleManufacturer keyword on that module's own keyword component, then
//    a recipe-filter keyword whose editor id names one, then the created object's
//    editor id. A part with none of those is counted and left unnamed; the movie
//    files it under Other. This runs once per open on the job tick, after the
//    plugin class files are read. Class letters come from that file cache only.
// Outputs: a cached payload in g_index, and counts in result. False when no part
//    can be named. why is "arrays" when the keyword, recipe and module arrays are
//    all empty: that layout is stale on 1.16.244, and the part list then asks for
//    makers by the form ids it already has. The counts say what was seen.
// Dependencies: CommonLibSF. This function only reads. It never adds a keyword
//    and never changes a form list, so another mod's categories pass through.
bool BuildShipIndex(IndexResult* result)
{
	result->cats = 0;
	result->dropped = 0;
	result->parts = 0;
	result->makers = 0;
	result->scanCap = 0;
	result->partsCap = 0;
	result->childCap = 0;
	result->nested = 0;
	result->sampleKwSeen = 0;
	result->sampleKw = 0;
	result->sampleKwVia = '-';
	result->samplePartSeen = 0;
	result->samplePart = 0;
	result->samplePartVia = '-';
	result->sampleWaitMaker = 0;
	result->sampleMaker[0] = '\0';
	result->unknown = 0;
	result->kwCopied = 0;
	result->kwIds = 0;
	result->cobjCopied = 0;
	result->gbfmCopied = 0;
	result->benchVia = 0;
	result->compHits = 0;
	result->compFault = 0;
	result->why[0] = '\0';
	if (RE::ID::TESDataHandler::Singleton.offset() == 0) {
		SetWhy(result, "data");
		return false;
	}
	auto* data = RE::TESDataHandler::GetSingleton();
	if (!data) {
		SetWhy(result, "data");
		return false;
	}

	constexpr std::uint32_t kKeywordScanCap = 65536;
	constexpr std::uint32_t kListScanCap = 32768;
	std::vector<RE::TESForm*> keywords(kKeywordScanCap);
	std::vector<RE::TESForm*> lists(kListScanCap);
	const RecipeCopy keywordCopy = CopyTypedForms(RE::FormType::kKYWD, keywords.data(), kKeywordScanCap);
	const RecipeCopy listCopy = CopyTypedForms(RE::FormType::kFLST, lists.data(), kListScanCap);
	keywords.resize(keywordCopy.count);
	lists.resize(listCopy.count);
	result->kwCopied = static_cast<int>(keywordCopy.count);
	const std::uint32_t idSample = keywordCopy.count < 256 ? keywordCopy.count : 256;
	for (std::uint32_t i = 0; i < idSample; ++i) {
		if (!EditorIdOf(keywords[i], nullptr).empty()) ++result->kwIds;
	}
	// The published form id is the bench. An editor id that names a different keyword
	// is not used. An empty editor id is not proof either, so the module keywords below
	// still name parts when this lookup cannot confirm the bench.
	RE::TESForm* benchForm = nullptr;
	const FormRead benchRead = ReadForm(kShipBenchFormId);
	if (!benchRead.fault && benchRead.form && benchRead.type == static_cast<unsigned>(RE::FormType::kKYWD)) {
		char via = '-';
		const auto editor = EditorIdOf(benchRead.form, &via);
		result->sampleKwSeen = 1;
		result->sampleKw = editor.empty() ? 0 : 1;
		result->sampleKwVia = via;
		if (editor == hsb::kWorkbenchEditorId) {
			benchForm = benchRead.form;
			result->benchVia = 1;
		}
	}
	if (!benchForm) {
		benchForm = FindEditor(keywords.data(), keywordCopy.count, hsb::kWorkbenchEditorId, result);
		if (benchForm) result->benchVia = 2;
	}
	auto* bench = benchForm ? benchForm->As<RE::BGSKeyword>() : nullptr;
	const bool filterBench = bench != nullptr;
	const auto benchId = bench ? bench->GetFormID() : 0;
	auto* listForm = FindEditor(lists.data(), listCopy.count, hsb::kRecipeListEditorId, nullptr);
	if (!listForm) {
		// The typed form arrays are empty on this game, so the scan above misses
		// the list. The published id is the record the menu builds its tabs from.
		const FormRead listRead = ReadForm(hsb::kRecipeListFormId);
		if (!listRead.fault && listRead.form && listRead.form->GetFormType() == RE::FormType::kFLST)
			listForm = listRead.form;
	}
	auto* list = listForm ? listForm->As<RE::BGSListForm>() : nullptr;

	std::vector<hsb::IndexCategory> cats;
	if (list) AppendCategoryKeywords(list, cats, 0, result);

	std::vector<RE::TESForm*> recipes(kCobjScanCap);
	const RecipeCopy copied = CopyConstructibleForms(recipes.data(), kCobjScanCap);
	recipes.resize(copied.count);
	result->scanCap = copied.capped;
	result->cobjCopied = static_cast<int>(copied.count);

	std::vector<hsb::IndexPart> parts;
	std::unordered_map<std::uint32_t, std::size_t> partAt;
	std::vector<std::string> makers;
	auto addPart = [&](std::uint32_t formId, const std::string& maker, std::uint32_t categoryId, bool overwrite) {
		if (formId == 0) return;
		// An empty maker stays out of the published index, but the maker cache
		// still has to answer that form id. Remember it for the job-thread fill.
		if (maker.empty()) {
			RememberMakerId(formId);
			return;
		}
		const auto found = partAt.find(formId);
		if (found != partAt.end()) {
			if (overwrite) parts[found->second].maker = maker;
			return;
		}
		if (parts.size() >= hsb::kIndexPartCap) {
			result->partsCap = 1;
			return;
		}
		partAt.emplace(formId, parts.size());
		parts.push_back(hsb::IndexPart{ formId, maker, categoryId });
		bool seen = false;
		for (const auto& have : makers) {
			if (have == maker) {
				seen = true;
				break;
			}
		}
		if (!seen && makers.size() < 64) makers.push_back(maker);
	};
	// The class letter rides on a part the maker pass already stored. A module
	// with no maker is not in the index, so it stays unchecked in the movie.
	auto setClass = [&](std::uint32_t formId, char cls) {
		if (formId == 0 || (cls != 'A' && cls != 'B' && cls != 'C' && cls != 'M')) return;
		const auto found = partAt.find(formId);
		if (found == partAt.end()) return;
		parts[found->second].cls = cls;
	};

	struct ChildPart
	{
		std::uint32_t formId;
		std::string editor;
		std::string maker;
		char cls = 0;
	};
	for (auto* form : recipes) {
		if (!form || form->GetFormType() != RE::FormType::kCOBJ) continue;
		auto* recipe = form->As<RE::BGSConstructibleObject>();
		if (!recipe) continue;
		const bool onBench = filterBench && recipe->benchKeyword && recipe->benchKeyword->GetFormID() == benchId;
		int slot = -1;
		for (auto* keyword : recipe->recipeFilters) {
			if (!keyword) continue;
			const auto id = keyword->GetFormID();
			for (int i = 0; i < static_cast<int>(cats.size()); ++i) {
				if (cats[i].formId == id) {
					slot = i;
					break;
				}
			}
			if (slot >= 0) break;
		}
		const auto recipeEditor = EditorIdOf(form, nullptr);
		const std::string categoryEditor = slot >= 0 ? cats[slot].editorId : std::string();
		RE::TESForm* created = recipe->createdObject;
		std::string createdEditor;
		std::string maker;
		std::vector<ChildPart> children;
		if (created) {
			char via = '-';
			createdEditor = EditorIdOf(created, &via);
			// The first ship part, including one whose editor id is empty.
			// A form list is not the part; its first generic-base child is.
			if (result->samplePartSeen == 0 && created->GetFormType() == RE::FormType::kGBFM && (onBench || !maker.empty())) {
				result->samplePartSeen = 1;
				result->samplePart = createdEditor.empty() ? 0 : 1;
				result->samplePartVia = via;
				result->sampleWaitMaker = 1;
			}
			// Vanilla ship recipes expand one level (a part, or a list of parts).
			// A list whose child is another list is noted and not expanded.
			// Other workbenches also create form lists, so those are read only when this
			// recipe is on the ship bench, or when the bench itself could not be confirmed.
			if (created->GetFormType() == RE::FormType::kFLST && (onBench || !filterBench)) {
				if (auto* variants = created->As<RE::BGSListForm>()) {
					const auto n = variants->arrayOfForms.size();
					if (n > 64) result->childCap = 1;
					for (std::uint32_t i = 0; i < n && children.size() < 64; ++i) {
						auto* child = variants->arrayOfForms[i];
						if (!child) continue;
						if (child->GetFormType() == RE::FormType::kFLST) result->nested = 1;
						char childVia = '-';
						auto childEditor = EditorIdOf(child, &childVia);
						std::string childMaker;
						const char childCls = FileClassOf(child->GetFormID());
						if (result->samplePartSeen == 0 && child->GetFormType() == RE::FormType::kGBFM && (onBench || !childMaker.empty())) {
							result->samplePartSeen = 1;
							result->samplePart = childEditor.empty() ? 0 : 1;
							result->samplePartVia = childVia;
							result->sampleWaitMaker = 1;
						}
						if (maker.empty() && !childMaker.empty()) maker = childMaker;
						children.push_back(ChildPart{ child->GetFormID(), std::move(childEditor), std::move(childMaker), childCls });
					}
				}
			}
		}
		// The module's own keyword is the manufacturer. A recipe-filter keyword whose editor id names
		// a maker is the next signal, including an _Mfr_ token on a category keyword. The category
		// form list only names tabs, so it is not a list of parts. A click does not fill a name the scan missed.
		if (maker.empty()) {
			for (auto* keyword : recipe->recipeFilters) {
				if (!keyword) continue;
				const auto editor = EditorIdOf(keyword, nullptr);
				if (!IsManufacturerId(editor)) continue;
				maker = hsb::MakerOf(editor);
				if (!maker.empty()) break;
			}
		}
		// Without a confirmed bench, only a manufacturer keyword makes this a ship module.
		// Name tokens are not enough: other workbenches reuse words such as Nova.
		if (!onBench && maker.empty()) continue;
		if (maker.empty()) maker = hsb::MakerFromEditors({ createdEditor, recipeEditor, categoryEditor });
		if (maker.empty()) {
			for (const auto& child : children) {
				maker = hsb::MakerOf(child.editor);
				if (!maker.empty()) break;
			}
		}
		if (maker.empty()) {
			for (auto* keyword : recipe->recipeFilters) {
				if (!keyword) continue;
				maker = hsb::MakerOf(EditorIdOf(keyword, nullptr));
				if (!maker.empty()) break;
			}
		}
		if (result->sampleWaitMaker == 1) {
			CopySampleMaker(result->sampleMaker, sizeof(result->sampleMaker), maker);
			result->sampleWaitMaker = 0;
		}
		if (maker.empty()) {
			int unnamed = 0;
			if (created && created->GetFormType() == RE::FormType::kGBFM) unnamed = 1;
			else if (!children.empty()) {
				for (const auto& child : children) {
					if (child.maker.empty() && hsb::MakerOf(child.editor).empty()) ++unnamed;
				}
			} else if (created) unnamed = 1;
			else unnamed = 1;
			result->unknown += unnamed;
		}
		if (slot >= 0 && cats[slot].count < 1000000) ++cats[slot].count;
		const auto categoryId = slot >= 0 ? cats[slot].formId : 0;
		addPart(form->GetFormID(), maker, categoryId, false);
		if (created) {
			addPart(created->GetFormID(), maker, categoryId, true);
			setClass(created->GetFormID(), FileClassOf(created->GetFormID()));
		}
		for (const auto& child : children) {
			auto childMaker = child.maker;
			if (childMaker.empty()) childMaker = hsb::MakerOf(child.editor);
			if (childMaker.empty()) childMaker = maker;
			addPart(child.formId, childMaker, categoryId, true);
			setClass(child.formId, child.cls);
		}
	}

	// The type-65 array is the direct module list. On 1.16.244 its size is 0, the same
	// stale slot as the keyword and recipe arrays, so this walk does not run. A later
	// game whose array is filled still names those modules here.
	const auto gbfmCount = TypedFormCount(RE::FormType::kGBFM, nullptr, kCobjScanCap);
	result->gbfmCopied = static_cast<int>(gbfmCount);
	if (gbfmCount > 0) {
		std::vector<RE::TESForm*> modules(gbfmCount);
		const RecipeCopy moduleCopy = CopyTypedForms(RE::FormType::kGBFM, modules.data(), gbfmCount);
		modules.resize(moduleCopy.count);
		result->gbfmCopied = static_cast<int>(moduleCopy.count);
		for (auto* form : modules) {
			if (!form || form->GetFormType() != RE::FormType::kGBFM) continue;
			const auto maker = hsb::MakerOf(EditorIdOf(form, nullptr));
			if (maker.empty()) {
				++result->unknown;
				RememberMakerId(form->GetFormID());
				continue;
			}
			addPart(form->GetFormID(), maker, 0, true);
			setClass(form->GetFormID(), FileClassOf(form->GetFormID()));
		}
	}

	// On 1.16.244 the constructible and module arrays are empty, so the recipe
	// walk stores no parts. The maker list already names those parts by plugin
	// and local id. Resolve each one once here and take its class from the
	// plugin file cache. This runs once per open, not per frame.
	if (g_makerFileState.load() != 0) {
		std::vector<std::pair<std::string, hsb::MakerRecord>> listed;
		{
			std::lock_guard lock(g_makerFileMu);
			listed.reserve(g_makerTable.byForm.size());
			for (const auto& item : g_makerTable.byForm) listed.push_back(item);
		}
		for (const auto& item : listed) {
			const auto bar = item.first.find('|');
			if (bar == std::string::npos || bar + 1 >= item.first.size()) continue;
			const std::string plugin = item.first.substr(0, bar);
			std::uint32_t local = 0;
			for (std::size_t c = bar + 1; c < item.first.size(); ++c) {
				const char ch = item.first[c];
				local <<= 4;
				if (ch >= '0' && ch <= '9') local |= static_cast<std::uint32_t>(ch - '0');
				else if (ch >= 'A' && ch <= 'F') local |= static_cast<std::uint32_t>(ch - 'A' + 10);
				else if (ch >= 'a' && ch <= 'f') local |= static_cast<std::uint32_t>(ch - 'a' + 10);
				else { local = 0; break; }
			}
			const auto runtime = RuntimeFormId(plugin.c_str(), local);
			if (!runtime) continue;
			const FormRead hit = ReadForm(runtime);
			if (hit.fault || !hit.form || hit.form->GetFormType() != RE::FormType::kGBFM) continue;
			auto maker = hsb::LabelOf(item.second);
			if (maker.empty()) {
				RememberMakerId(runtime);
				continue;
			}
			addPart(runtime, maker, 0, false);
			setClass(runtime, FileClassOf(runtime));
		}
	}

	result->classA = result->classB = result->classC = result->classM = result->noClass = 0;
	for (const auto& part : parts) {
		if (part.cls == 'A') ++result->classA;
		else if (part.cls == 'B') ++result->classB;
		else if (part.cls == 'C') ++result->classC;
		else if (part.cls == 'M') ++result->classM;
		else ++result->noClass;
	}

	// A zero recipe count is not a reason to drop a tile. On this game the
	// constructible array is empty, so every count stays 0. Station keywords,
	// not-player keywords and manufacturer splits were already left out.
	const std::string payload = hsb::FormatIndex(cats, parts);
	if (payload.empty()) {
		// A zero count is an empty array, not a filter that rejected every recipe.
		// The part list names modules from their own keywords when all three are empty.
		if (result->kwCopied == 0 && result->cobjCopied == 0 && result->gbfmCopied == 0)
			SetWhy(result, "arrays");
		else
			SetWhy(result, filterBench ? "empty" : "bench");
		return false;
	}
	{
		std::lock_guard lock(g_indexMu);
		g_index = payload;
	}
	result->cats = static_cast<int>(cats.size());
	result->parts = static_cast<int>(parts.size());
	result->makers = static_cast<int>(makers.size());
	return true;
}

int CallBuildIndex(IndexResult* result)
{
	__try {
		return BuildShipIndex(result) ? 1 : 0;
	} __except (EXCEPTION_EXECUTE_HANDLER) {
		return -1;
	}
}

// One Probe=1 line per open. It names whether the first category keyword and the
// first ship part returned an editor id, which read produced it, and that part's maker.
// It does not log the editor id itself. Probe=0 writes nothing here.
void LogIndexSample(const IndexResult& result)
{
	if (!g_probeDebug.load()) return;
	char buf[160];
	snprintf(buf, sizeof(buf), "sample kw=%d kwVia=%c part=%d partVia=%c maker=%s",
		result.sampleKw, result.sampleKwVia ? result.sampleKwVia : '-',
		result.samplePart, result.samplePartVia ? result.samplePartVia : '-',
		result.sampleMaker[0] ? result.sampleMaker : "-");
	Fact("index", buf);
}

// Purpose: build the module index once per open, after the player ini has been read.
//    Called from the job tick only. Returning first leaves the once-per-open flag
//    clear, so a later tick still builds after settings, makers and class files.
//    Inputs: none. Outputs: the finished index string, the cats line and, when
//    Probe=1, the sample line. A failed read also sets the flag, so a visit does
//    not walk the forms again. When the string is ready, one drive message delivers
//    it to the movie. Dependencies: BuildShipIndex, g_settingsRead, g_menuOpen.
void EnsureIndex()
{
	if (!g_settingsRead.load()) return;
	// The maker list is what names parts when the form arrays are empty. Wait
	// until that one read has finished, then build the index once.
	if (g_makerFileState.load() == 0) return;
	// The class letters come from the plugin files. Wait until that one read
	// has finished, or the index would publish parts with no class.
	if (g_classFileState.load() == 0) return;
	if (g_indexBuilt.exchange(true)) return;
	if (!g_menuOpen.load()) {
		g_indexBuilt.store(false);
		return;
	}
	try {
		IndexResult result{};
		const int code = CallBuildIndex(&result);
		if (code != 1 || !g_menuOpen.load()) {
			DropIndex();
			MarkIndexFailed();
			char why[160];
			if (code < 0) snprintf(why, sizeof(why), "fault");
			else snprintf(why, sizeof(why), "unavailable reason=%s kw=%d kwId=%d cobj=%d bench=%d comp=%d fault=%d gbfm=%d",
				result.why[0] ? result.why : "unknown", result.kwCopied, result.kwIds, result.cobjCopied,
				result.benchVia, result.compHits, result.compFault, result.gbfmCopied);
			Fact("index", why);
			if (code >= 0) LogIndexSample(result);
			// Deliver the failed index before the maker cache. The cache fill
			// must not hold the movie on the job thread.
			if (g_indexPending.load()) AskDrive();
			FillMakerCache();
			return;
		}
		g_indexPending.store(true);
		char buf[280];
		snprintf(buf, sizeof(buf), "cats=%d dropped=%d parts=%d makers=%d unknown=%d scanCap=%d partsCap=%d childCap=%d nested=%d bench=%d kw=%d kwId=%d cobj=%d comp=%d fault=%d gbfm=%d",
		result.cats, result.dropped, result.parts, result.makers, result.unknown, result.scanCap, result.partsCap, result.childCap, result.nested,
			result.benchVia, result.kwCopied, result.kwIds, result.cobjCopied, result.compHits, result.compFault, result.gbfmCopied);
		Fact("index", buf);
		char klass[160];
		snprintf(klass, sizeof(klass), "index parts=%d classA=%d classB=%d classC=%d classM=%d noClass=%d",
			result.parts, result.classA, result.classB, result.classC, result.classM, result.noClass);
		Fact("index", klass);
		LogIndexSample(result);
		// The movie can take the index now. It asks for makers again if the
		// cache is not ready yet. Filling the cache first delayed that delivery.
		AskDrive();
		FillMakerCache();
	} catch (const std::exception& err) {
		DropIndex();
		MarkIndexFailed();
		NoteFault("index", err.what());
		if (g_indexPending.load()) AskDrive();
		FillMakerCache();
	} catch (...) {
		DropIndex();
		MarkIndexFailed();
		NoteFault("index", nullptr);
		if (g_indexPending.load()) AskDrive();
		FillMakerCache();
	}
}

void DriveFromMovie()
{
	auto* ui = RE::UI::GetSingleton();
	if (!ui || !ui->IsMenuOpen(hsb::kMenuName)) return;
	auto menu = ui->GetMenu(hsb::kMenuName);
	if (!menu) return;
	if (!g_mapped.exchange(true)) NoteWindowMap(menu.get());
	DriveMovie(menu.get());
}

// Purpose: the movie's hsbDll callback. lines and files are taken from the
//    arguments. ready and drive then hand back settings, input and file replies.
// Inputs: kind (lines, files, ready, drive) and the movie's text. Outputs: the
//    log, the file queue, and DriveMovie's calls. A ready or drive body that
//    starts with 0.2 is the only movie that gets fed input.
void OnMovieCall(const std::string& kind, const std::string& body)
{
	if (kind == "lines") {
		std::size_t at = 0;
		while (at < body.size()) {
			const auto next = body.find('\n', at);
			std::string raw = body.substr(at, next == std::string::npos ? std::string::npos : next - at);
			at = next == std::string::npos ? body.size() : next + 1;
			if (!raw.empty() && raw.back() == '\r') raw.pop_back();
			const std::string clean = hsb::SanitizeFact(raw);
			if (!clean.empty()) NoteMovieLine(raw, clean);
		}
		if (g_syncAfter.exchange(false)) FlushLog();
		return;
	}
	if (kind == "files") {
		QueueFileRequests(body);
		return;
	}
	if (kind != "ready" && kind != "drive") return;
	if (g_movieGen.load() != kMovieGen) {
		const bool invoked = kind == "ready" || kind == "drive";
		const std::string& ping = body;
		if (invoked && ping.rfind("0.2", 0) == 0) g_movieGen.store(kMovieGen);
		if (g_movieGen.load() == kMovieGen)
			Fact("F19", std::string("invoke=1 ping=") + hsb::SanitizeFact(ping));
	}
	DriveFromMovie();
}

void CopyProbeId(char* dest, int cap, RE::BGSKeyword* keyword)
{
	if (!dest || cap <= 0) return;
	dest[0] = '\0';
	if (!keyword) return;
	CopySampleMaker(dest, static_cast<std::size_t>(cap), EditorIdOf(keyword, nullptr));
	if (!dest[0]) CopySampleMaker(dest, static_cast<std::size_t>(cap), "-");
}

// The plugin file that defined the form. Empty when the game has none.
// The name is the file's own, not a path, and it is only used as a map key.
// Split from OwningPlugin so the __try function has no C++ object to unwind.
int CopyOwningPlugin(RE::TESForm* form, char* dest, int cap)
{
	if (!form || !dest || cap <= 1) return 0;
	dest[0] = '\0';
	__try {
		const RE::TESFile* file = form->GetDescriptionOwnerFile();
		if (!file) file = form->GetRevertFile();
		if (!file || file->fileName[0] == '\0') return 0;
		int n = 0;
		while (n < cap - 1 && file->fileName[n] != '\0') {
			dest[n] = file->fileName[n];
			++n;
		}
		dest[n] = '\0';
		return n > 0 ? 1 : 0;
	} __except (EXCEPTION_EXECUTE_HANDLER) {
		dest[0] = '\0';
		return 0;
	}
}

std::string OwningPlugin(RE::TESForm* form)
{
	char copied[260] = {};
	if (!CopyOwningPlugin(form, copied, static_cast<int>(sizeof(copied)))) return {};
	std::string name;
	for (int i = 0; i < 259 && copied[i] != '\0'; ++i) {
		const unsigned char ch = static_cast<unsigned char>(copied[i]);
		if (ch < 0x20 || ch >= 0x80) return {};
		name.push_back(static_cast<char>(ch));
	}
	return name;
}

// Purpose: the maker list's answer for one part.
// Inputs: the form id, the form's owner file ("" or nullptr when the game gave
//    none), the cleaned part name, and whether the game could read the form.
// Outputs: found is false when the list has not been read yet or does not name
//    the part. The owner file's row comes first (the player's assignments are
//    stored under it), then the row of the plugin that defines the form, so a
//    shipped part another plugin overrides keeps its shipped maker and type.
//    The type, tag and category travel with the maker.
// Dependencies: hsb::FindPartMaker, g_makerFileMu. Does not open a file.
// Author: Moragar. Last modified: 2026-12-08.
hsb::MakerHit MakerFromTable(std::uint32_t formId, const char* plugin, std::string_view name, bool formRead)
{
	if (g_makerFileState.load() == 0) return {};
	std::lock_guard lock(g_makerFileMu);
	const std::string_view pluginName = plugin ? std::string_view(plugin) : std::string_view();
	return hsb::FindPartMaker(g_makerTable, pluginName, formId, name, formRead);
}

// Purpose: resolve one form on the job thread and store the maker answer.
// Inputs: runtime form id and the cleaned name, either of which may be empty.
// Outputs: one cache row. ReadForm and ReadModuleKeywords run here, never from
//    the movie callback. Class comes only from FileClassOf. The keyword scan
//    stays for a missing maker, and only while KeywordReadWorth still allows it.
// Dependencies: MakerFromTable, ReadForm, ReadModuleKeywords, FileClassOf.
// Author: Moragar. Last modified: 2026-12-28.
MakerAnswer ResolveOneMaker(std::uint32_t id, std::string_view name, RE::BSFixedString& keywordKey)
{
	MakerAnswer out;
	const FormRead read = id != 0 ? ReadForm(id) : FormRead{};
	if (id == 0 || read.fault) {
		const hsb::MakerHit hit = MakerFromTable(id, nullptr, name, false);
		if (hit.found) {
			out.maker = hit.label;
			out.type = hit.type;
			out.subtype = hit.subtype;
			out.category = hit.category;
		}
	} else {
		const std::string plugin = OwningPlugin(read.form);
		const bool keyed = !plugin.empty() && hsb::maker_detail::PlainPlugin(plugin);
		const hsb::MakerHit hit = MakerFromTable(id, keyed ? plugin.c_str() : nullptr, name, read.form != nullptr);
		if (hit.found) {
			out.maker = hit.label;
			out.type = hit.type;
			out.subtype = hit.subtype;
			out.category = hit.category;
		}
		if (out.maker.empty() && read.form && !g_kwFaulted.Has(id) && hsb::KeywordReadWorth(g_kwTried.load(), g_kwWith.load())) {
			ModuleKeywords keywords = ReadModuleKeywords(read.form, &keywordKey);
			g_kwTried.fetch_add(1);
			if (keywords.count < 0) {
				g_kwFaulted.Add(id);
			} else {
				if (keywords.count > 0) g_kwWith.fetch_add(1);
				out.maker = MakerFromKeywords(keywords);
				if (g_kwProbed.exchange(1) == 0) {
					char first[48] = {};
					char second[48] = {};
					char third[48] = {};
					CopyProbeId(first, sizeof(first), keywords.count > 0 ? keywords.kw[0] : nullptr);
					CopyProbeId(second, sizeof(second), keywords.count > 1 ? keywords.kw[1] : nullptr);
					CopyProbeId(third, sizeof(third), keywords.count > 2 ? keywords.kw[2] : nullptr);
					char probe[220];
					snprintf(probe, sizeof(probe), "kwprobe path=%d ptr=%d n=%d a=%s b=%s c=%s",
						keywords.path, keywords.ptr, keywords.count,
						first[0] ? first : "-", second[0] ? second : "-", third[0] ? third : "-");
					Fact("index", probe);
				}
			}
		}
	}
	// Class is the plugin-file letter. The module keyword scan is not used
	// here: on this game it returns nothing and held the index for every
	// part with no class.
	if (id != 0) {
		const char letter = FileClassOf(id);
		if (letter == 'A' || letter == 'B' || letter == 'C' || letter == 'M') out.cls = letter;
	}
	return out;
}

// Purpose: remember a form id the index walk saw, including a part with no maker.
// Inputs: runtime form id. Outputs: g_makerWantIds, capped with the index.
//    Job thread only writes during the index build. No form read.
void RememberMakerId(std::uint32_t id)
{
	if (id == 0) return;
	std::lock_guard cache(g_makerCacheMu);
	if (g_makerWantIds.size() >= hsb::kIndexPartCap) return;
	g_makerWantIds.push_back(id);
}

// Purpose: queue a form id the movie asked for and the cache does not have.
// Inputs: runtime form id. Outputs: g_makerAskIds. The movie thread calls this
//    and does not read a form. The job thread resolves the queue.
void QueueMakerAsk(std::uint32_t id)
{
	if (id == 0) return;
	std::lock_guard cache(g_makerCacheMu);
	if (g_makerAskIds.size() >= kMakerAskQueueCap) return;
	for (const auto have : g_makerAskIds) {
		if (have == id) return;
	}
	g_makerAskIds.push_back(id);
}

// Purpose: fill the maker cache once per open, on the job thread.
// Inputs: the finished index string and the maker table. Outputs: g_makerCache
//    and g_makerCacheReady. The movie callback does not call this.
// Dependencies: ResolveOneMaker. No file is opened here.
// Author: Moragar. Last modified: 2026-12-28.
void FillMakerCache()
{
	if (!g_menuOpen.load() || g_makerFileState.load() == 0) return;
	std::vector<std::uint32_t> ids;
	{
		std::lock_guard cache(g_makerCacheMu);
		ids = g_makerWantIds;
		ids.insert(ids.end(), g_makerAskIds.begin(), g_makerAskIds.end());
		g_makerAskIds.clear();
	}
	{
		std::lock_guard lock(g_indexMu);
		std::size_t at = 0;
		while (at < g_index.size()) {
			const auto end = g_index.find('\n', at);
			const std::string_view line(g_index.data() + at, (end == std::string::npos ? g_index.size() : end) - at);
			if (line.size() > 2 && line[0] == 'P' && line[1] == '\t') {
				std::uint32_t id = 0;
				for (std::size_t c = 2; c < line.size() && line[c] >= '0' && line[c] <= '9'; ++c) {
					id = id * 10u + static_cast<std::uint32_t>(line[c] - '0');
				}
				if (id != 0) ids.push_back(id);
			}
			if (end == std::string::npos) break;
			at = end + 1;
		}
	}
	{
		std::lock_guard lock(g_makerFileMu);
		for (const auto& item : g_makerTable.byForm) {
			const auto bar = item.first.find('|');
			if (bar == std::string::npos || bar + 1 >= item.first.size()) continue;
			const std::string plugin = item.first.substr(0, bar);
			std::uint32_t local = 0;
			bool hex = true;
			for (std::size_t c = bar + 1; c < item.first.size(); ++c) {
				const char ch = item.first[c];
				local <<= 4;
				if (ch >= '0' && ch <= '9') local |= static_cast<std::uint32_t>(ch - '0');
				else if (ch >= 'A' && ch <= 'F') local |= static_cast<std::uint32_t>(ch - 'A' + 10);
				else if (ch >= 'a' && ch <= 'f') local |= static_cast<std::uint32_t>(ch - 'a' + 10);
				else { hex = false; break; }
			}
			if (!hex) continue;
			const auto runtime = RuntimeFormId(plugin.c_str(), local);
			if (runtime) ids.push_back(runtime);
		}
	}
	RE::BSFixedString keywordKey(kKeywordComponent);
	std::unordered_map<std::uint32_t, MakerAnswer> built;
	built.reserve(ids.size());
	for (const auto id : ids) {
		if (!g_menuOpen.load()) return;
		if (built.find(id) != built.end()) continue;
		built.emplace(id, ResolveOneMaker(id, {}, keywordKey));
	}
	{
		std::lock_guard cache(g_makerCacheMu);
		g_makerCache.swap(built);
	}
	g_makerCacheReady.store(true);
	Fact("index", "maker cache ready");
	// Asks that arrived while the cache was filling are resolved here, still
	// on the job thread, so the movie's next makers call can hit the cache.
	FillAskedMakers();
	// The index may already have reached the movie, and that ask can have
	// landed while this fill was still running. Poke once so the movie asks
	// again without waiting for another module card.
	PokeMakers();
}

// Purpose: tell the movie the maker cache has something new to ask for.
// Inputs: none. Outputs: g_makersPending and one drive. The movie thread
//    receives hsbMakers on that drive. This is not a poll and opens no file.
void PokeMakers()
{
	if (!g_menuOpen.load()) return;
	g_makersPending.store(true);
	AskDrive();
}

// Purpose: resolve maker asks the movie queued because the cache had no row.
// Inputs: g_makerAskIds. Outputs: those ids added to g_makerCache.
//    Runs on the job thread only. ReadForm stays off the movie thread.
// Dependencies: ResolveOneMaker, g_makerCacheReady.
void FillAskedMakers()
{
	if (!g_menuOpen.load() || !g_makerCacheReady.load() || g_makerFileState.load() == 0) return;
	std::vector<std::uint32_t> ids;
	{
		std::lock_guard cache(g_makerCacheMu);
		ids.swap(g_makerAskIds);
	}
	if (ids.empty()) return;
	RE::BSFixedString keywordKey(kKeywordComponent);
	for (const auto id : ids) {
		if (!g_menuOpen.load()) return;
		{
			std::lock_guard cache(g_makerCacheMu);
			if (g_makerCache.find(id) != g_makerCache.end()) continue;
		}
		MakerAnswer answer = ResolveOneMaker(id, {}, keywordKey);
		std::lock_guard cache(g_makerCacheMu);
		g_makerCache.emplace(id, std::move(answer));
	}
	// The movie may be holding makersLate from the ask that queued these ids.
	PokeMakers();
}

// Purpose: name the modules whose form ids the part list already has.
// Inputs: one part per line, "key" or "key<tab>name" (hsb::ParseMakerAsks), at most
//    512 lines and 65536 characters.
// Outputs: one answer line per asked part already in the job-thread cache.
//    Before that cache is ready the reply is empty and the ids are queued.
//    After it is ready, a missing id is queued and left out of the reply, and
//    the cached ids in the same batch are still answered. The movie asks again
//    for the ids that were left out.
//    This function does not call ReadForm or ReadModuleKeywords.
// Dependencies: g_makerCache, MakerFromTable for a name with no cached form.
//    Read only. No file. This does not call DriveMovie.
// Author: Moragar. Last modified: 2026-12-28.
std::string ResolveMakers(const std::string& body)
{
	if (!g_menuOpen.load()) return {};
	constexpr std::size_t kMakerAskCap = 512;
	constexpr std::size_t kMakerBodyCap = 65536;
	const std::size_t limit = body.size() < kMakerBodyCap ? body.size() : kMakerBodyCap;
	const std::vector<hsb::MakerAsk> asked = hsb::ParseMakerAsks(std::string_view(body).substr(0, limit), kMakerAskCap);
	if (asked.empty()) return {};
	if (g_makerFileState.load() == 0) {
		Fact("index", "makers asked before the maker files were read");
		return {};
	}
	// The cache is built on the job thread. An answer before it is ready would
	// stick for the visit, so the movie is told to ask again.
	if (!g_makerCacheReady.load()) {
		// Queue the ids so the job-thread fill can answer them. An empty reply
		// makes the movie ask again. This thread does not read a form.
		for (const hsb::MakerAsk& part : asked) QueueMakerAsk(part.id);
		Fact("index", "makers asked before the maker cache was ready");
		return {};
	}
	std::string reply;
	reply.reserve(asked.size() * 24);
	int found = 0;
	int named = 0;
	int comp = 0;
	int fault = 0;
	int cachedCount = 0;
	bool queued = false;
	char sample[48] = {};
	for (const hsb::MakerAsk& part : asked) {
		if (!g_menuOpen.load()) break;
		const auto id = part.id;
		std::string maker;
		std::string partType;
		std::string partSubtype;
		std::string partCategory;
		char letter = 0;
		bool cached = false;
		if (id != 0) {
			std::lock_guard cache(g_makerCacheMu);
			const auto hit = g_makerCache.find(id);
			if (hit != g_makerCache.end()) {
				maker = hit->second.maker;
				partType = hit->second.type;
				partSubtype = hit->second.subtype;
				partCategory = hit->second.category;
				letter = hit->second.cls;
				cached = true;
				++cachedCount;
				++found;
			}
		}
		if (id != 0 && !cached) {
			// Answer the ids already in the cache. Queue only this miss, and
			// leave it out of the reply so the movie asks again after the fill.
			QueueMakerAsk(id);
			queued = true;
			continue;
		}
		if (!cached) {
			// No form read on this thread. The exact name can still match the list.
			const hsb::MakerHit hit = MakerFromTable(id, nullptr, part.name, false);
			if (hit.found) {
				maker = hit.label;
				partType = hit.type;
				partSubtype = hit.subtype;
				partCategory = hit.category;
			}
			if (id != 0) letter = FileClassOf(id);
		}
		if (!maker.empty()) {
			++named;
			if (sample[0] == '\0') CopySampleMaker(sample, sizeof(sample), maker);
		}
		auto appendField = [&](const std::string& field) {
			for (const char ch : field) {
				if (ch == '\t' || ch == '\n' || ch == '\r') continue;
				reply.push_back(ch);
			}
		};
		reply.append(part.key);
		reply.push_back('\t');
		appendField(maker);
		reply.push_back('\t');
		appendField(partType);
		reply.push_back('\t');
		appendField(partSubtype);
		reply.push_back('\t');
		appendField(partCategory);
		reply.push_back('\t');
		if (letter == 'A' || letter == 'B' || letter == 'C' || letter == 'M') reply.push_back(letter);
		reply.push_back('\n');
	}
	if (queued) Fact("index", "makers asked for ids the cache does not have yet");
	char buf[180];
	snprintf(buf, sizeof(buf), "makers ids=%d found=%d named=%d comp=%d fault=%d cached=%d sample=%s",
		static_cast<int>(asked.size()), found, named, comp, fault, cachedCount, sample[0] ? sample : "-");
	Fact("index", buf);
	return reply;
}

// Purpose: remember a batch of player assignments in the maker maps.
// Inputs: one part per line, "key<tab>maker<tab>type<tab>subtype<tab>category<tab>name<tab>flags"
//    (hsb::ParseAssignLine). flags contains M, T, S, or C for each field this line
//    sets, or R for a reset. At most 512 lines.
// Outputs: "ok" and the key of every line that was stored, or "fail <word>" naming
//    why nothing was (hsb::AssignFail). The file is not opened.
//    A part is stored under its plugin file and local form id. When that key cannot
//    be made (the key field is not a form id, the game has no form for it, or the
//    form's file name is missing or cannot be stored), the part is stored under its
//    exact name instead (hsb::StoreNameKey), and the maker request finds it by that
//    name again (ResolveMakers). Only a part with neither is refused.
//    One dirty flag covers the whole batch, so a bulk apply is one later write.
//    Each call queues one log line with the outcome and counts (no part name, no file
//    name); the job tick writes it, so this adds no file work to the movie's thread.
// Dependencies: OwningPlugin and the maker tables. The plugin name comes from the
//    form, not from the movie. A path is never accepted as a plugin name.
// Author: Moragar. Last modified: 2026-12-10.
std::string StoreAssignments(const std::string& body)
{
	// One place for every refusal: the reason goes to the movie and to the log.
	auto refuse = [](hsb::AssignFail why, std::size_t lines, std::size_t noForm, std::size_t badPlugin, const std::string& detail) {
		Fact("assign", "not stored why=" + std::string(hsb::AssignFailWord(why)) + " lines=" + std::to_string(lines) +
			" noform=" + std::to_string(noForm) + " badplugin=" + std::to_string(badPlugin) + detail);
		return hsb::AssignFailReply(why);
	};
	if (!g_menuOpen.load()) return refuse(hsb::AssignFail::Closed, 0, 0, 0, {});
	if (g_makerFileState.load() == 0) return refuse(hsb::AssignFail::Files, 0, 0, 0, {});
	constexpr std::size_t kAssignCap = 512;
	constexpr std::size_t kAssignBodyCap = 256 * 1024;
	const std::string_view text = std::string_view(body).substr(0, body.size() < kAssignBodyCap ? body.size() : kAssignBodyCap);
	std::vector<hsb::UserEdit> edits;
	// How many lines each check turned away, for the log line of a batch with no
	// usable line: it tells which check failed without naming a part.
	std::size_t faults[5] = {};
	std::size_t at = 0;
	while (at < text.size() && edits.size() < kAssignCap) {
		auto end = text.find('\n', at);
		if (end == std::string_view::npos) end = text.size();
		const std::string_view line = text.substr(at, end - at);
		at = end + 1;
		if (line.empty() || line == "\r") continue;
		hsb::UserEdit edit;
		const hsb::AssignLineFault fault = hsb::ParseAssignLine(line, edit);
		if (fault != hsb::AssignLineFault::None) {
			++faults[static_cast<std::size_t>(fault)];
			continue;
		}
		edits.push_back(std::move(edit));
	}
	if (edits.empty()) {
		return refuse(hsb::AssignFail::Line, 0, 0, 0,
			" short=" + std::to_string(faults[static_cast<std::size_t>(hsb::AssignLineFault::Fields)]) +
			" nokey=" + std::to_string(faults[static_cast<std::size_t>(hsb::AssignLineFault::Key)]) +
			" noflag=" + std::to_string(faults[static_cast<std::size_t>(hsb::AssignLineFault::Flags)]) +
			" nomaker=" + std::to_string(faults[static_cast<std::size_t>(hsb::AssignLineFault::Maker)]));
	}
	struct Ready
	{
		hsb::UserEdit edit;
		// Empty: no plugin and form id to store under, so the name is the key.
		std::string plugin;
		bool formRead = false;
	};
	std::vector<Ready> ready;
	std::size_t noForm = 0;
	std::size_t badPlugin = 0;
	for (const hsb::UserEdit& edit : edits) {
		std::string plugin;
		bool formRead = false;
		if (edit.id != 0) {
			const FormRead read = ReadForm(edit.id);
			if (read.fault || !read.form) {
				++noForm;
			} else {
				formRead = true;
				plugin = OwningPlugin(read.form);
				if (plugin.empty() || !hsb::maker_detail::PlainPlugin(plugin)) {
					++badPlugin;
					plugin.clear();
				}
			}
		}
		// Without a plugin and form id the exact name is the key; a part with no
		// name either cannot be stored.
		if (plugin.empty() && edit.name.empty()) continue;
		ready.push_back(Ready{ edit, std::move(plugin), formRead });
	}
	if (ready.empty()) return refuse(badPlugin > 0 ? hsb::AssignFail::Plugin : hsb::AssignFail::Form, edits.size(), noForm, badPlugin, {});
	std::string reply = "ok";
	int stored = 0;
	int byName = 0;
	// What the list shows after a reset, as fields of the answer line.
	auto appendShown = [&reply](const hsb::MakerHit& shown) {
		for (const std::string* field : { &shown.label, &shown.type, &shown.subtype, &shown.category }) {
			reply.push_back('\t');
			for (const char ch : *field) {
				if (ch == '\t' || ch == '\n' || ch == '\r') continue;
				reply.push_back(ch);
			}
		}
	};
	// A row of the user file needs a maker. A part with none is stored under the
	// placeholder, which every reader takes as "no maker" (hsb::IsNoMaker).
	auto fillMaker = [](hsb::MakerRecord& row, const hsb::UserEdit& edit) {
		if (!row.maker.empty()) return;
		if (edit.setMaker) row.maker = edit.maker;
		else if (!hsb::IsNoMaker(edit.maker)) row.maker = edit.maker;
		else row.maker = std::string(hsb::kNoMakerLabel);
	};
	{
		std::lock_guard lock(g_makerFileMu);
		for (const Ready& item : ready) {
			if (item.plugin.empty()) {
				// Stored under the exact name: every part of that name with no form
				// key of its own shares the row.
				if (item.edit.reset) {
					hsb::ClearNameKey(g_makerUser, g_makerTable, g_makerBase, item.edit.name);
					reply.push_back('\n');
					reply += item.edit.key;
					appendShown(hsb::FindPartMaker(g_makerTable, {}, item.edit.id, item.edit.name, item.formRead));
					++stored;
					++byName;
					continue;
				}
				hsb::MakerRecord named = hsb::NameKeyStart(g_makerTable, item.edit.id, item.edit.name, item.formRead);
				fillMaker(named, item.edit);
				hsb::ApplyUserEdit(named, item.edit);
				if (named.maker.size() > hsb::kMakerLabelCap) continue;
				if (!hsb::StoreNameKey(g_makerUser, g_makerTable, item.edit.name, std::move(named))) continue;
				reply.push_back('\n');
				reply += item.edit.key;
				++stored;
				++byName;
				continue;
			}
			const std::string key = hsb::FormKey(item.plugin, hsb::LocalFormId(item.edit.id));
			hsb::MakerRecord row;
			const auto merged = g_makerTable.byForm.find(key);
			if (merged != g_makerTable.byForm.end()) {
				row = merged->second;
			} else {
				// The owner file has no row yet. The row of the plugin that defines the
				// form is the start, so an edit of one field keeps the shipped maker,
				// type and tag of a part another plugin overrides.
				const hsb::MakerRecord* defined = hsb::FindDefinedRecord(g_makerTable, item.edit.id, item.edit.name, true);
				if (defined) row = *defined;
			}
			const auto user = g_makerUser.byForm.find(key);
			if (user != g_makerUser.byForm.end()) row = user->second;
			row.localId = hsb::LocalFormId(item.edit.id);
			row.hasLocal = true;
			row.nameKey = false;
			if (item.edit.reset) {
				hsb::ClearUserOverride(g_makerUser, g_makerTable, g_makerBase, key, item.edit.name);
				// What the list shows now: the shipped row of this key, or the row of
				// the plugin that defines the form when another plugin overrides it.
				reply.push_back('\n');
				reply += item.edit.key;
				appendShown(hsb::FindPartMaker(g_makerTable, item.plugin, item.edit.id, item.edit.name, true));
				++stored;
				continue;
			}
			fillMaker(row, item.edit);
			hsb::ApplyUserEdit(row, item.edit);
			if (row.maker.empty() || row.maker.size() > hsb::kMakerLabelCap) continue;
			g_makerTable.byForm[key] = row;
			g_makerUser.byForm[key] = row;
			// The name entry follows, unless a row saved under that name owns it.
			hsb::KeepFormName(g_makerTable, row);
			hsb::KeepFormName(g_makerUser, row);
			reply.push_back('\n');
			reply += item.edit.key;
			++stored;
		}
	}
	if (stored == 0) return refuse(hsb::AssignFail::Store, edits.size(), noForm, badPlugin, {});
	g_makerUserGen.fetch_add(1);
	g_makerUserDue.store(GetTickCount64() + 400);
	g_makerUserDirty.store(true);
	Fact("assign", "stored=" + std::to_string(stored) + " lines=" + std::to_string(edits.size()) + " noform=" + std::to_string(noForm) +
		" badplugin=" + std::to_string(badPlugin) + " byname=" + std::to_string(byName));
	return reply;
}

// Purpose: write makers_user.json once the assignments have sat for a moment.
// Inputs: the dirty flag and the user table. Outputs: the user file, replaced
//    by a flushed temporary file. A failed write leaves the previous file in place
//    and keeps the dirty flag. This never writes makers.json and never deletes
//    the user file. Dependencies: WriteReplace. Called from the job tick only.
void FlushMakerUser()
{
	if (!g_makerUserDirty.load()) return;
	const auto due = g_makerUserDue.load();
	if (due != 0 && GetTickCount64() < due) return;
	const auto gen = g_makerUserGen.load();
	std::string text;
	std::wstring path;
	int count = 0;
	{
		std::lock_guard lock(g_makerFileMu);
		if (g_makerUserPath.empty()) {
			if (g_makerUserGen.load() == gen) g_makerUserDirty.store(false);
			return;
		}
		// An empty table is written too, so Reset of the last part does not
		// leave the old override on disk. The shipped file is not touched.
		text = hsb::WriteMakerText(g_makerUser);
		path = g_makerUserPath;
		count = static_cast<int>(g_makerUser.byForm.size());
	}
	if (text.empty()) return;
	hsb::w32::EnsureDirsFor(path);
	if (!WriteReplace(path, text)) {
		g_makerUserDirty.store(true);
		g_makerUserDue.store(GetTickCount64() + 2000);
		Fact("index", "makers user write failed");
		return;
	}
	if (g_makerUserGen.load() == gen) g_makerUserDirty.store(false);
	Fact("index", "makers user wrote n=" + std::to_string(count));
}

// Purpose: the player's own maker names already in memory.
// Inputs: none. Outputs: "" while the maker files are not read (the movie asks
//    again later), "-" when there are none, else one name per line.
// Dependencies: g_makerFileMu. Does not open a file.
// Author: Moragar. Last modified: 2026-12-07.
std::string MakerListText()
{
	if (!g_menuOpen.load() || g_makerFileState.load() == 0) return {};
	std::lock_guard lock(g_makerFileMu);
	if (g_makerUser.makers.empty()) return "-";
	std::string out;
	for (const std::string& name : g_makerUser.makers) {
		if (!out.empty()) out.push_back('\n');
		out += name;
	}
	return out;
}

// Purpose: store the player's maker list, and a rename, in the user table.
// Inputs: ParseMakerListText lines. Outputs: "ok" and the stored count, or
//    "fail". A rename moves every part stored with the old name, in the user
//    table and the merged one. A name left out of the list is gone from it;
//    parts keep the maker text they were saved with. No file is opened: the
//    job tick writes makers_user.json (FlushMakerUser).
// Dependencies: hsb::ParseMakerListText, hsb::RenameMakerRows.
// Author: Moragar. Last modified: 2026-12-07.
std::string StoreMakerList(const std::string& body)
{
	if (!g_menuOpen.load() || g_makerFileState.load() == 0) return "fail";
	hsb::MakerListEdit edit = hsb::ParseMakerListText(body);
	if (!edit.ok) return "fail";
	int moved = 0;
	std::size_t count = 0;
	{
		std::lock_guard lock(g_makerFileMu);
		if (g_makerUserPath.empty()) return "fail";
		if (!edit.renameFrom.empty()) {
			moved += hsb::RenameMakerRows(g_makerUser, edit.renameFrom, edit.renameTo);
			hsb::RenameMakerRows(g_makerTable, edit.renameFrom, edit.renameTo);
		}
		g_makerUser.makers = std::move(edit.names);
		count = g_makerUser.makers.size();
	}
	g_makerUserGen.fetch_add(1);
	g_makerUserDue.store(GetTickCount64() + 400);
	g_makerUserDirty.store(true);
	Fact("index", "makers list n=" + std::to_string(count) + " moved=" + std::to_string(moved));
	return "ok\n" + std::to_string(count);
}

// Purpose: the learned tab list and custom categories already in memory.
// Inputs: none. Outputs: "-" when the file has been read and is empty, the
//    canonical text when it has lines, or "" when the read has not finished.
//    The movie treats "" as "ask again" and does not start a second walk.
// Dependencies: g_makerFileMu. Does not open a file.
std::string CatsText()
{
	if (!g_menuOpen.load() || g_makerFileState.load() == 0) return {};
	std::lock_guard lock(g_makerFileMu);
	if (g_catText.empty()) return "-";
	return g_catText;
}

// Purpose: queue a replace of the category cache. The write waits for a
//    short quiet period on the job thread.
// Inputs: the whole file text from the movie. Outputs: "ok" or "fail".
//    A bad line is refused. The shipped maker file is not touched.
// Dependencies: AcceptCategoryText. Does not open a file.
std::string QueueCats(const std::string& body)
{
	if (!g_menuOpen.load() || g_makerFileState.load() == 0) return "fail";
	std::string clean;
	if (!hsb::AcceptCategoryText(body, clean)) return "fail";
	{
		std::lock_guard lock(g_makerFileMu);
		if (g_catPath.empty()) return "fail";
		// A nested weapon-group walk is shorter than the ring already stored.
		// Keep that ring. The write still waits for the job tick.
		g_catText = hsb::PreferCategoryCache(g_catText, clean);
	}
	g_catGen.fetch_add(1);
	g_catDue.store(GetTickCount64() + 400);
	g_catDirty.store(true);
	return "ok";
}

// Purpose: write categories_user.txt once the movie has stopped sending it.
// Inputs: the dirty flag and the text already checked. Outputs: that file,
//    replaced by a flushed temporary file. A failed write leaves the previous
//    file and keeps the dirty flag. This never writes makers.json.
// Dependencies: WriteReplace. Called from the job tick only.
void FlushCats()
{
	if (!g_catDirty.load()) return;
	const auto due = g_catDue.load();
	if (due != 0 && GetTickCount64() < due) return;
	const auto gen = g_catGen.load();
	std::string text;
	std::wstring path;
	{
		std::lock_guard lock(g_makerFileMu);
		if (g_catPath.empty()) {
			if (g_catGen.load() == gen) g_catDirty.store(false);
			return;
		}
		text = g_catText;
		path = g_catPath;
	}
	if (!text.empty() && text.back() != '\n') text.push_back('\n');
	hsb::w32::EnsureDirsFor(path);
	if (!WriteReplace(path, text)) {
		g_catDirty.store(true);
		g_catDue.store(GetTickCount64() + 2000);
		Fact("index", "categories user write failed");
		return;
	}
	if (g_catGen.load() == gen) g_catDirty.store(false);
	int lines = 0;
	for (char ch : text) {
		if (ch == '\n') ++lines;
	}
	Fact("index", "categories user wrote n=" + std::to_string(lines));
}

// Purpose: check the saved rows against the loaded game, a slice per job tick, once per
//    visit. A row with no plugin name, a form that is gone, or a form that now belongs
//    to another plugin is dropped, and the file is queued for a rewrite. The movie's
//    ask (PartCacheText) reads no form; it waits for this check to finish.
// Inputs: the visit counter and the table. Outputs: g_partReady set when done.
// Dependencies: ReadForm, OwningPlugin, hsb::CheckPartRows, g_makerFileMu. Called from
//    the job tick only; at most kPartChecksPerTick lookups per tick, no file opened.
// Author: Moragar. Last modified: 2026-12-07.
void CheckPartCache()
{
	if (!g_menuOpen.load() || g_makerFileState.load() == 0) return;
	const auto visit = g_partVisit.load();
	if (g_partReady.load() == visit) return;
	int dropped = 0;
	int total = 0;
	bool done = false;
	{
		std::lock_guard lock(g_makerFileMu);
		if (g_partCheckVisit != visit) {
			g_partCheckVisit = visit;
			g_partCursor = {};
			g_partCheckDropped = 0;
		}
		done = hsb::CheckPartRows(g_partCache, g_partCursor, hsb::kPartChecksPerTick, [](std::uint32_t formId, const std::string& plugin) {
			const FormRead read = ReadForm(formId);
			if (read.fault || !read.form) return false;
			return OwningPlugin(read.form) == plugin;
		}, dropped);
		g_partCheckDropped += dropped;
		total = g_partCheckDropped;
	}
	if (dropped > 0) {
		g_partGen.fetch_add(1);
		g_partDue.store(GetTickCount64() + 400);
		g_partDirty.store(true);
	}
	if (done) {
		g_partReady.store(visit);
		Fact("index", "parts cache checked dropped=" + std::to_string(total));
	}
}

// Purpose: the saved part lists for the movie, from rows the job tick already checked.
// Inputs: none. Outputs: "" while the files are not read or this visit's check is still
//    running (the movie asks again on its next part list, pick or Find), "-" when nothing
//    is saved, else PartCacheReplyText lines. No form is read and no file is opened, so
//    a click or the Find pause never pays for a lookup per row.
// Dependencies: hsb::PartCacheReplyText, g_makerFileMu.
// Author: Moragar. Last modified: 2026-12-07.
std::string PartCacheText()
{
	if (!g_menuOpen.load() || g_makerFileState.load() == 0) return {};
	if (g_partReady.load() != g_partVisit.load()) return {};
	std::string out;
	{
		std::lock_guard lock(g_makerFileMu);
		out = hsb::PartCacheReplyText(g_partCache);
	}
	Fact("index", "parts cache read bytes=" + std::to_string(out.size()));
	return out.empty() ? std::string("-") : out;
}

// Purpose: whether a form id is a ship module, before the movie places it by id.
// Inputs: the decimal form id. Outputs: "module" for a generic base form (the ship
//    module type), "other" for another form, "none" when it is not loaded. One lookup.
// Dependencies: hsb::ParsePartFormId, ReadForm. Author: Moragar. Last modified: 2026-12-07.
std::string PartKindText(const std::string& text)
{
	if (!g_menuOpen.load()) return "none";
	const std::uint32_t formId = hsb::ParsePartFormId(text);
	if (formId == 0) return "none";
	const FormRead read = ReadForm(formId);
	if (read.fault || !read.form) return "none";
	return read.type == static_cast<unsigned>(RE::FormType::kGBFM) ? "module" : "other";
}

// Purpose: store one tab's part list from the movie. The plugin name of each row
//    comes from its form, so the next visit can tell a moved load order.
// Inputs: ParsePartSaveText lines. Outputs: "ok", "same" when nothing changed, or
//    "fail". No file is opened: the job tick writes parts_cache.txt (FlushPartCache).
// Dependencies: hsb::ParsePartSaveText, hsb::StorePartTab, ReadForm, OwningPlugin.
// Author: Moragar. Last modified: 2026-12-07.
std::string QueuePartTab(const std::string& body)
{
	if (!g_menuOpen.load() || g_makerFileState.load() == 0) return "fail";
	hsb::PartSave save = hsb::ParsePartSaveText(body);
	if (!save.ok) return "fail";
	std::vector<hsb::CachedPart> kept;
	kept.reserve(save.block.parts.size());
	for (auto& part : save.block.parts) {
		const FormRead read = ReadForm(part.formId);
		if (read.fault || !read.form) continue;
		part.plugin = hsb::CleanPartField(OwningPlugin(read.form));
		// A row with no plugin name cannot be checked on the next visit.
		if (part.plugin.empty()) continue;
		kept.push_back(std::move(part));
	}
	save.block.parts = std::move(kept);
	bool changed = false;
	{
		std::lock_guard lock(g_makerFileMu);
		if (g_partPath.empty()) return "fail";
		changed = hsb::StorePartTab(g_partCache, std::move(save.block));
		// A changed tab moves to the end, so a check still running starts over.
		if (changed && g_partReady.load() != g_partVisit.load()) g_partCheckVisit = 0;
	}
	if (!changed) return "same";
	g_partGen.fetch_add(1);
	g_partDue.store(GetTickCount64() + 400);
	g_partDirty.store(true);
	return "ok";
}

// Purpose: write parts_cache.txt once the movie has stopped sending tabs.
// Inputs: the dirty flag and the table. Outputs: that file, replaced by a flushed
//    temporary file. A failed write keeps the previous file and the dirty flag.
// Dependencies: WriteReplace. Called from the job tick only.
// Author: Moragar. Last modified: 2026-12-07.
void FlushPartCache()
{
	if (!g_partDirty.load()) return;
	const auto due = g_partDue.load();
	if (due != 0 && GetTickCount64() < due) return;
	const auto gen = g_partGen.load();
	std::string text;
	std::wstring path;
	{
		std::lock_guard lock(g_makerFileMu);
		if (g_partPath.empty()) {
			if (g_partGen.load() == gen) g_partDirty.store(false);
			return;
		}
		// Whole tabs, least recently shown first, are left out to stay under 4 MB, so the
		// next visit reads the same table this one keeps.
		const std::size_t fit = hsb::FitPartCache(g_partCache);
		if (fit > 0) {
			Fact("index", "parts cache over cap tabs_left_out=" + std::to_string(fit));
			if (g_partReady.load() != g_partVisit.load()) g_partCheckVisit = 0;
		}
		text = hsb::WritePartCacheText(g_partCache);
		path = g_partPath;
	}
	hsb::w32::EnsureDirsFor(path);
	if (!WriteReplace(path, text)) {
		g_partDirty.store(true);
		g_partDue.store(GetTickCount64() + 2000);
		Fact("index", "parts cache write failed");
		return;
	}
	if (g_partGen.load() == gen) g_partDirty.store(false);
	Fact("index", "parts cache wrote bytes=" + std::to_string(text.size()));
}

// Purpose: the shipped and user maker rows, for Find across categories.
// Inputs: the table already loaded for this visit. Outputs: one line per part
//    that has a name and a game tab, "name<tab>tab<tab>maker", at most 2048 lines.
//    A control character is dropped. This does not open a file and does not read
//    a form. The movie asks once, then filters in memory.
// Dependencies: g_makerTable under g_makerFileMu.
std::string MakerCatalog()
{
	if (!g_menuOpen.load() || g_makerFileState.load() == 0) return {};
	std::lock_guard lock(g_makerFileMu);
	std::string out;
	out.reserve(64 * 1024);
	int lines = 0;
	for (const auto& item : g_makerTable.byForm) {
		if (lines >= 2048) break;
		const auto& row = item.second;
		if (row.partName.empty() || row.tab.empty()) continue;
		auto clean = [](std::string_view text) {
			std::string value;
			value.reserve(text.size());
			for (unsigned char ch : text) {
				if (ch < 0x20 || ch == 0x7F) continue;
				value.push_back(static_cast<char>(ch));
				if (value.size() >= hsb::kMakerNameCap) break;
			}
			return value;
		};
		const auto name = clean(row.partName);
		const auto tab = clean(row.tab);
		const auto maker = clean(row.maker);
		if (name.empty() || tab.empty()) continue;
		if (!out.empty()) out.push_back('\n');
		out += name;
		out.push_back('\t');
		out += tab;
		out.push_back('\t');
		out += maker;
		++lines;
	}
	return out;
}

class MovieCall : public RE::Scaleform::GFx::FunctionHandler
{
public:
	void Call(const Params& params) override
	{
		if (g_movieTid.load() == 0) g_movieTid.store(GetCurrentThreadId());
		try {
			std::string kind;
			std::string text;
			if (params.argCount > 0 && params.args && params.args[0].IsString() && params.args[0].GetString())
				kind = params.args[0].GetString();
			if (params.argCount > 1 && params.args && params.args[1].IsString() && params.args[1].GetString())
				text = params.args[1].GetString();
			// The part list needs the maker lines back in this call. ready, drive, lines
			// and files keep the old path, which feeds the movie and does not set a return.
			if (kind == "catalog") {
				static std::string heldCatalog;
				heldCatalog = MakerCatalog();
				if (params.ret) *params.ret = heldCatalog.c_str();
				return;
			}
			if (kind == "makers") {
				static std::string held;
				held = ResolveMakers(text);
				if (params.ret) *params.ret = held.c_str();
				return;
			}
			if (kind == "assign") {
				static std::string heldAssign;
				heldAssign = StoreAssignments(text);
				if (params.ret) *params.ret = heldAssign.c_str();
				return;
			}
			if (kind == "cats") {
				static std::string heldCats;
				heldCats = CatsText();
				if (params.ret) *params.ret = heldCats.c_str();
				return;
			}
			if (kind == "catsave") {
				static std::string heldCatSave;
				heldCatSave = QueueCats(text);
				if (params.ret) *params.ret = heldCatSave.c_str();
				return;
			}
			if (kind == "partcache") {
				static std::string heldPartCache;
				heldPartCache = PartCacheText();
				if (params.ret) *params.ret = heldPartCache.c_str();
				return;
			}
			if (kind == "partkind") {
				static std::string heldPartKind;
				heldPartKind = PartKindText(text);
				if (params.ret) *params.ret = heldPartKind.c_str();
				return;
			}
			if (kind == "partsave") {
				static std::string heldPartSave;
				heldPartSave = QueuePartTab(text);
				if (params.ret) *params.ret = heldPartSave.c_str();
				return;
			}
			if (kind == "makerlist") {
				static std::string heldMakerList;
				heldMakerList = MakerListText();
				if (params.ret) *params.ret = heldMakerList.c_str();
				return;
			}
			if (kind == "makersave") {
				static std::string heldMakerSave;
				heldMakerSave = StoreMakerList(text);
				if (params.ret) *params.ret = heldMakerSave.c_str();
				return;
			}
			OnMovieCall(kind, text);
		} catch (const std::exception& err) {
			NoteFault("movie", err.what());
		} catch (...) {
			NoteFault("movie", nullptr);
		}
	}
};

RE::Scaleform::GFx::FunctionHandler* MovieHandler()
{
	static MovieCall* handler = nullptr;
	if (!handler) {
		handler = new MovieCall();
		handler->AddRef();
	}
	return handler;
}

// Purpose: put hsbDll on the menu's code object, the only object that accepts a new
//    function. The document class is not dynamic (the decompiled class has no dynamic
//    keyword), so SetMember on menuObj returns false and the movie's call never arrives.
//    SpaceshipEditorMenu does not declare BGSCodeObj, and the game does not assign one.
//    The splice creates it in the document constructor, after super(), the way FaderMenu
//    creates the object its native calls use. That runs while the movie is created, so
//    the first look on open finds it. A plain Object accepts the new function.
// Inputs: the open menu. Outputs: 1 installed, 2..7 not ready or refused, as noted below.
//    The function value is a local. SetMember copies it onto the code object before the
//    local is destroyed. The handler is reference-counted for the process.
// Dependencies: MovieHandler, and the BGSCodeObj the spliced constructor creates.
int InstallDllCallback(RE::IMenu* menu)
{
	if (!menu || !menu->uiMovie) return 2;
	if (!menu->uiMovie->asMovieRoot) return 3;
	auto* root = menu->uiMovie->asMovieRoot.get();
	if (!root) return 3;
	if (!menu->menuObj.IsObject()) return 4;
	RE::Scaleform::GFx::Value code;
	if (!menu->menuObj.GetMember("BGSCodeObj", &code) || !code.IsObject()) return 5;
	RE::Scaleform::GFx::Value fn;
	root->CreateFunction(&fn, MovieHandler(), nullptr);
	const auto type = fn.GetType();
	if (type == RE::Scaleform::GFx::Value::ValueType::kUndefined || type == RE::Scaleform::GFx::Value::ValueType::kNull) return 6;
	// The copy on the code object outlives this local.
	if (!code.SetMember("hsbDll", fn)) return 7;
	return 1;
}

int CallInstall(RE::IMenu* menu)
{
	__try {
		return InstallDllCallback(menu);
	} __except (EXCEPTION_EXECUTE_HANDLER) {
		return -1;
	}
}

void NoteCallback(unsigned bit, const char* text)
{
	if ((g_cbLogged.fetch_or(bit) & bit) != 0) return;
	Fact("movie", text);
}

void WakeMovie(RE::IMenu* menu)
{
	if (!menu || !menu->menuObj.IsObject()) return;
	const int ran = CallMovie(menu, "hsbWake", 16u, nullptr, nullptr);
	if (ran == 0 && (g_invokeMiss.fetch_or(16u) & 16u) == 0) Fact("movie", "invoke failed hsbWake");
}

void TryInstallCallback()
{
	if (g_callbackNoted.load()) return;
	auto* ui = RE::UI::GetSingleton();
	if (!ui) return;
	auto menu = ui->GetMenu(hsb::kMenuName);
	if (!menu) {
		NoteCallback(1u, "callback wait no-menu");
		return;
	}
	const int ok = CallInstall(menu.get());
	if (ok < 0) {
		NoteCallback(128u, "callback fault");
		return;
	}
	if (ok == 2) { NoteCallback(2u, "callback wait no-movie"); return; }
	if (ok == 3) { NoteCallback(4u, "callback wait no-root"); return; }
	if (ok == 4) { NoteCallback(8u, "callback wait no-object"); return; }
	if (ok == 5) { NoteCallback(16u, "callback wait no-code"); return; }
	if (ok == 6) { NoteCallback(32u, "callback wait no-fn"); return; }
	if (ok != 1) {
		NoteCallback(64u, "callback wait set");
		return;
	}
	if (!g_callbackNoted.exchange(true)) Fact("movie", "callback installed");
	WakeMovie(menu.get());
}

// Purpose: build the finished index string once per open on the job tick.
// Inputs: none. Outputs: EnsureIndex's log lines, or nothing until the job has read the
//    player ini, the maker list and the plugin class files, and the builder is open.
//    A later tick tries again. After a successful or failed read, g_indexBuilt stops
//    further reads for this visit. The window thread and the movie callback do not
//    call this. This is not a frame poll.
// Dependencies: EnsureIndex, g_settingsRead, g_menuOpen.
void TryIndex()
{
	if (!g_menuOpen.load() || g_indexBuilt.load() || !g_settingsRead.load()) return;
	EnsureIndex();
}

void DriveFromInput()
{
	g_drivePosted.store(false);
	const auto tid = g_movieTid.load();
	if (tid == 0 || !g_menuOpen.load()) return;
	if (tid != GetCurrentThreadId()) {
		if (!g_crossLogged.exchange(true)) Fact("drive", "thread match=0");
		return;
	}
	if (!g_crossLogged.exchange(true)) Fact("drive", "thread match=1");
	try {
		DriveFromMovie();
	} catch (const std::exception& err) {
		NoteFault("drive", err.what());
	} catch (...) {
		NoteFault("drive", nullptr);
	}
}

class MenuSink : public RE::BSTEventSink<RE::MenuOpenCloseEvent>
{
public:
	// Purpose: track SpaceshipEditorMenu opening and closing. Inputs: the menu event.
	// Outputs: on open, a fresh visit: input, file queues and the module index reset, and
	//    the settings rebuilt on the next job tick (g_needApply). On close, the visit's input
	//    counts are logged and the index is freed. Other sinks always see the event.
	// Dependencies: ResetInput, ClearIndex, CountsNow, g_fileMu.
	RE::BSEventNotifyControl ProcessEvent(const RE::MenuOpenCloseEvent& event, RE::BSTEventSource<RE::MenuOpenCloseEvent>*) override
	{
		if (event.menuName != hsb::kMenuName && g_menuOpen.load()) {
			// Any menu that opens while the editor is open covers it. ShipCrewMenu
			// is the case from Ship Services. The event is the only signal.
			const std::string other = event.menuName.c_str() ? event.menuName.c_str() : "";
			{
				std::lock_guard lock(g_overlayMu);
				if (event.opening) g_overlayMenus.insert(other);
				else g_overlayMenus.erase(other);
				g_overlayOpen.store(!g_overlayMenus.empty());
			}
			Fact("F19", event.opening ? "overlay opened" : "overlay closed");
		}
		if (event.menuName == hsb::kMenuName) {
			{
				std::lock_guard lock(g_overlayMu);
				g_overlayMenus.clear();
				g_overlayOpen.store(false);
			}
			if (!event.opening && g_movieGen.load() == kMovieGen) Fact("input", CountsNow());
			// A new visit checks the saved part rows again, on the job tick.
			if (event.opening) g_partVisit.fetch_add(1);
			g_menuOpen.store(event.opening);
			if (!event.opening) g_makerUserDue.store(0);
			g_wantHook.store(event.opening);
			g_movieGen.store(0);
			if (event.opening) {
				ResetInput();
				{
					std::lock_guard lock(g_fileMu);
					g_fileReq.clear();
					g_fileRep.clear();
				}
				ClearIndex();
				g_resetForms.store(true);
				g_removeSettled.store(false);
				g_mapped.store(false);
				g_debugSent.store(false);
				g_invokeMiss.store(0);
				g_invokeFault.store(0);
				g_needApply.store(true);
				Fact("F19", "builder opened");
				Fact("F37", GetModuleHandleA("HorizonUI.dll") ? "HorizonUI.dll is loaded" : "HorizonUI.dll is not loaded");
				LogCursor("open");
				TryInstallCallback();
			} else {
				Fact("F19", "builder closed");
				ClearIndex();
			}
			Fact("F19", event.opening ? "closeEvent opening=1" : "closeEvent opening=0");
		}
		return RE::BSEventNotifyControl::kContinue;
	}
};

MenuSink g_sink;

void EnsureSink()
{
	if (g_sinkReady.load()) return;
	auto* ui = RE::UI::GetSingleton();
	if (!ui) return;
	ui->GetEventSource<RE::MenuOpenCloseEvent>()->RegisterSink(&g_sink);
	g_sinkReady.store(true);
}

void OnMenuMovie(RE::IMenu* menu)
{
	if (!menu) return;
	EnsureSink();
	const char* raw = menu->menuName.c_str();
	const std::string name = raw ? raw : "";
	if (name.find("Ship") == std::string::npos && name.find("Space") == std::string::npos &&
		name.find("Hangar") == std::string::npos) {
		return;
	}
	Fact("F19", "movie created " + name);
	if (menu->menuName == hsb::kMenuName) TryInstallCallback();
}

void PostProbePing(HWND hwnd)
{
	if (!hwnd || g_pingMsg == 0 || g_pingPosted.load() != 0) return;
	const auto serial = g_pingSerial.fetch_add(1) + 1;
	if (PostMessageW(hwnd, g_pingMsg, static_cast<WPARAM>(serial), 0))
		g_pingPosted.store(serial);
	else
		RunOnWindowThread(hwnd, kWinConfirm);
}

// The HUD's own folder, built the way the HUD builds it (src/main.cpp IniPath): the game
// executable's folder plus Data\Interface\HorizonUI\. Empty when the path is not known.
std::wstring HudIniDir()
{
	wchar_t exe[MAX_PATH] = {};
	const DWORD n = GetModuleFileNameW(nullptr, exe, MAX_PATH);
	if (n == 0 || n >= MAX_PATH) return {};
	std::wstring dir(exe, n);
	const auto slash = dir.find_last_of(L"\\/");
	if (slash == std::wstring::npos) return {};
	dir.resize(slash);
	return dir + L"\\Data\\Interface\\HorizonUI\\";
}

bool CoreIniMayRead(const std::wstring& path)
{
	return hsb::HudIniMayRead(NarrowPath(path), NarrowPath(HudIniDir()));
}

// The largest ini (ours or the HUD's) the plugin reads in full.
constexpr std::size_t kUserIniCap = 200000;

std::string ReadTextFile(const std::wstring& path, bool iniUser)
{
	const std::string narrow = NarrowPath(path);
	if (iniUser) {
		if (!hsb::IniMayWrite(narrow)) return {};
	} else if (!CoreIniMayRead(path)) {
		return {};
	}
	std::string out;
	if (!ReadCapped(path, kUserIniCap, out)) return {};
	return out;
}

// The folders a share file can live in. Packs installed by a mod manager are in the game's
// Data folder; packs and exports in Documents\My Games\Starfield\Data are checked first.
std::vector<std::wstring> ShareDirs(std::string_view kind, std::string_view folder)
{
	std::vector<std::wstring> dirs;
	const std::wstring tail = WidenAscii(hsb::KindFolder(kind)) + L"\\" + WidenAscii(folder) + L"\\";
	if (!g_docsBuilder.empty()) dirs.push_back(g_docsBuilder + tail);
	if (folder == "packs" && !g_gameBuilder.empty()) dirs.push_back(g_gameBuilder + tail);
	return dirs;
}

std::string NarrowName(const wchar_t* name)
{
	std::string out;
	for (const wchar_t* p = name; *p; ++p) {
		if (*p <= 0 || *p >= 128) return {};
		out.push_back(static_cast<char>(*p));
	}
	return out;
}

// Purpose: list the pill or scheme files the movie may read. Inputs: the kind (PILLS or
//    SCHEMES). Outputs: one hsb::ListRow per file, user files before packs and Documents
//    before the game's Data folder, at most kMaxListFiles. Names that are not plain ASCII or
//    not safe, files over kMaxShareBytes and case-insensitive duplicates are skipped.
// Dependencies: ShareDirs, hsb::SafeShareName.
std::string ListShares(std::string_view kind)
{
	std::vector<std::string> rows;
	std::vector<std::string> seen;
	for (const char* folder : { "user", "packs" }) {
		for (const auto& dir : ShareDirs(kind, folder)) {
			WIN32_FIND_DATAW found{};
			const std::wstring pattern = dir + L"*" + WidenAscii(hsb::KindExtension(kind));
			HANDLE find = FindFirstFileW(pattern.c_str(), &found);
			if (find == INVALID_HANDLE_VALUE) continue;
			do {
				if ((found.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) != 0) continue;
				const std::string name = NarrowName(found.cFileName);
				if (!hsb::SafeShareName(name, kind)) continue;
				const unsigned long long bytes = (static_cast<unsigned long long>(found.nFileSizeHigh) << 32) | found.nFileSizeLow;
				if (bytes > hsb::kMaxShareBytes) continue;
				const std::string key = std::string(folder) + "/" + name;
				bool dup = false;
				for (const auto& s : seen) dup = dup || hsb::EqualsFold(s, key);
				if (dup) continue;
				seen.push_back(key);
				rows.push_back(hsb::ListRow(folder, name, bytes));
			} while (rows.size() < hsb::kMaxListFiles && FindNextFileW(find, &found));
			FindClose(find);
			if (rows.size() >= hsb::kMaxListFiles) break;
		}
	}
	std::string out;
	for (const auto& row : rows) {
		if (!out.empty()) out += '\n';
		out += row;
	}
	return out;
}

// Job thread only.
hsb::ProfileState g_profileState;

// Purpose: run one file request from the movie.
// Inputs: one request line (see hsb_files.h). Outputs: the reply line for hsbFiles; a line
//    that does not parse still gets a failure reply when it starts with a request id.
// Rules: hsb::CheckRequest decides what may happen; hsb::BuilderFileMayTouch gates every path
//    before it is opened. Nothing is deleted. The profile follows hsb_profile.h on the
//    Documents shipbuilder folder: a read says why it failed ("missing", "damaged" or
//    "unreadable") so the movie never saves over a profile it could not use; a write first
//    backs up the old profile, read whole, to ShipBuilderPills.bak, unless it is blank or the
//    visit started without a loaded profile (that visit keeps the backup as it was); a
//    damaged profile is renamed to ShipBuilderPills.bad.json, never over an earlier one, and
//    when that fails, writes are refused for the rest of the visit. A share file with a NUL
//    byte is refused, as no reply may carry one. A share write makes a new file and never
//    replaces one: a name already taken fails with "exists" (hsb::kShareExists).
//    SCHEMES STATE replaces only .HorizonSchemeState.ini (pins and deleted scheme names).
// Logging: kind, verb and result only.
// Purpose: the reply for a request whose run threw: a failure the movie reads as "not saved",
//    or nothing when the request has no id. Never throws.
std::string FaultReply(const std::string& line) noexcept
{
	try {
		const std::string id = hsb::RequestId(line);
		return id.empty() ? std::string() : hsb::FileReply(id, false, "fault");
	} catch (...) {
		return std::string();
	}
}

// Purpose: hold the single native-write slot for one ini merge or file write, with the log
//    flushed before the write and again after its outcome line, so a crash inside a write
//    leaves every line up to it on disk. Inputs: what the write is (for the refusal note) and
//    whether this call writes at all. Outputs: ok() false when another write holds the slot.
class NativeWrite
{
public:
	NativeWrite(const char* what, bool active) :
		active_(active), ok_(!active || !g_inNativeWrite.exchange(true))
	{
		if (!active_) return;
		if (ok_) FlushLog();
		else Fact("write", std::string("reentry refused ") + what);
	}
	// FlushLog never throws, so the slot is always released here, also while a throw from
	// the write unwinds through this object.
	~NativeWrite() noexcept
	{
		if (!active_ || !ok_) return;
		FlushLog();
		g_inNativeWrite.store(false);
	}
	NativeWrite(const NativeWrite&) = delete;
	NativeWrite& operator=(const NativeWrite&) = delete;
	bool ok() const { return ok_; }

private:
	bool active_;
	bool ok_;
};

void EnsureDocs();

// Purpose: read the scheme pin and deletion list.
// Inputs: the Documents schemes\user folder. The file name is hsb::kSchemeStateName,
//    not a name from the movie. Outputs: the file text (empty when there is no file
//    yet) and true on success. A missing file is success. A path that fails the gate
//    is refused. Dependencies: ShareDirs, BuilderFileMayTouch, ReadCapped.
//    Called from the file job, not from a frame.
// Author: Moragar. Last modified: 2026-12-14.
bool ReadSchemeState(std::string& payload, std::string& fail)
{
	payload.clear();
	fail.clear();
	const auto dirs = ShareDirs("SCHEMES", "user");
	if (dirs.empty()) {
		fail = "waiting";
		return false;
	}
	const std::wstring path = dirs.front() + WidenAscii(hsb::kSchemeStateName);
	if (!hsb::BuilderFileMayTouch(NarrowPath(path), false)) {
		fail = "refused";
		return false;
	}
	if (!FileExists(path)) return true;
	if (!ReadCapped(path, hsb::kMaxShareBytes, payload) || hsb::HasNul(payload)) {
		payload.clear();
		fail = "unreadable";
		return false;
	}
	return true;
}

// Purpose: replace the scheme pin and deletion list. Scheme files are not replaced.
// Inputs: the new body. Outputs: true when the flushed .tmp rename replaced the state
//    file. An unprintable body or a path outside the user schemes folder is refused.
// Dependencies: WriteReplace, BuilderFileMayTouch. The caller holds the write slot.
// Author: Moragar. Last modified: 2026-12-14.
bool WriteSchemeState(const std::string& body, std::string& fail)
{
	fail.clear();
	if (!hsb::BodyPrintable(body) || body.size() > hsb::kMaxShareBytes) {
		fail = "unprintable";
		return false;
	}
	const auto dirs = ShareDirs("SCHEMES", "user");
	if (dirs.empty()) {
		fail = "waiting";
		return false;
	}
	const std::wstring path = dirs.front() + WidenAscii(hsb::kSchemeStateName);
	if (!hsb::BuilderFileMayTouch(NarrowPath(path), true)) {
		fail = "refused";
		return false;
	}
	EnsureDirsFor(path);
	if (!WriteReplace(path, body)) {
		fail = "failed";
		return false;
	}
	return true;
}

std::string RunFileRequest(const std::string& line)
{
	try {
		hsb::FileRequest r;
		if (!hsb::ParseFileRequest(line, r)) {
			Fact("files", "request unreadable");
			const std::string id = hsb::RequestId(line);
			return id.empty() ? std::string() : hsb::FileReply(id, false, "");
		}
		const hsb::FileVerb verb = hsb::CheckRequest(r);
		const bool writes = verb == hsb::FileVerb::kProfileWrite || verb == hsb::FileVerb::kProfileBad || verb == hsb::FileVerb::kWrite || verb == hsb::FileVerb::kSchemeStateWrite;
		NativeWrite guard("file", writes);
		if (!guard.ok()) return hsb::FileReply(r.id, false, "busy");
		bool ok = false;
		std::string payload;
		std::string failReason;
		// Name the Documents folder before the disk object copies it. An empty folder
		// must not become a relative path that the profile rules treat as unreadable.
		EnsureDocs();
		Win32ProfileDisk disk(g_docsBuilder);
		switch (verb) {
		case hsb::FileVerb::kProfileRead: {
			// The movie asks at creation, before the menu open fills the Documents folder.
			// An unknown folder is not a missing file and is not an unreadable file: do not
			// open anything, do not hold writes, and let the movie ask again.
			if (g_docsBuilder.empty()) {
				failReason = "waiting";
				Fact("files", "PROFILE READ waiting");
				break;
			}
			hsb::ProfileResult result = hsb::ProfileRead(disk, g_profileState);
			ok = result.ok;
			if (ok) payload = std::move(result.payload);
			else failReason = std::move(result.payload);
			break;
		}
		case hsb::FileVerb::kProfileWrite: {
			const std::string body = hsb::UnescapeText(r.body);
			if (!hsb::BodyPrintable(body)) {
				failReason = "unprintable";
				break;
			}
			hsb::ProfileResult result = hsb::ProfileWrite(disk, g_profileState, body);
			ok = result.ok;
			failReason = std::move(result.payload);
			break;
		}
		case hsb::FileVerb::kProfileBad: {
			hsb::ProfileResult result = hsb::ProfileSetAside(disk, g_profileState);
			ok = result.ok;
			failReason = std::move(result.payload);
			break;
		}
		case hsb::FileVerb::kList:
			payload = ListShares(r.kind);
			ok = true;
			break;
		case hsb::FileVerb::kRead:
			for (const auto& dir : ShareDirs(r.kind, r.args[0])) {
				const std::wstring path = dir + WidenAscii(r.args[1]);
				if (!hsb::BuilderFileMayTouch(NarrowPath(path), false) || !FileExists(path)) continue;
				ok = ReadCapped(path, hsb::kMaxShareBytes, payload) && !hsb::HasNul(payload);
				break;
			}
			break;
		case hsb::FileVerb::kWrite: {
			const std::string body = hsb::UnescapeText(r.body);
			const auto dirs = ShareDirs(r.kind, "user");
			if (dirs.empty() || body.size() > hsb::kMaxShareBytes) break;
			if (!hsb::BodyPrintable(body)) {
				failReason = "unprintable";
				break;
			}
			const std::wstring path = dirs.front() + WidenAscii(r.args[1]);
			if (!hsb::BuilderFileMayTouch(NarrowPath(path), true)) break;
			EnsureDirsFor(path);
			const hsb::MoveResult wrote = WriteNew(path, body);
			ok = wrote == hsb::MoveResult::kOk;
			if (ok) payload = r.args[1];
			else if (wrote == hsb::MoveResult::kExists) failReason = std::string(hsb::kShareExists);
			break;
		}
		case hsb::FileVerb::kSchemeStateRead:
			ok = ReadSchemeState(payload, failReason);
			break;
		case hsb::FileVerb::kSchemeStateWrite: {
			const std::string body = hsb::UnescapeText(r.body);
			ok = WriteSchemeState(body, failReason);
			break;
		}
		case hsb::FileVerb::kBad:
			break;
		}
		if (!ok) payload = failReason;
		Fact("files", r.kind.substr(0, 8) + " " + r.verb.substr(0, 8) + (verb == hsb::FileVerb::kBad ? " refused" : (ok ? " ok" : " failed")) +
			(failReason.empty() ? std::string() : " " + failReason));
		return hsb::FileReply(r.id, ok, payload);
	} catch (const std::exception& err) {
		NoteFault("files", err.what());
	} catch (...) {
		NoteFault("files", nullptr);
	}
	return FaultReply(line);
}

// Purpose: run up to kFileJobsPerTick queued file requests on the job thread.
// Inputs: g_fileReq (QueueFileRequests). Outputs: reply lines in g_fileRep, which DriveMovie
//    hands to the movie through hsbFiles. Dependencies: RunFileRequest; g_fileMu guards both
//    queues. A reply asks the window thread to deliver it. This function does not call Scaleform.
void RunFileJobs()
{
	bool queued = false;
	for (int i = 0; i < kFileJobsPerTick; ++i) {
		std::string line;
		{
			std::lock_guard lock(g_fileMu);
			if (g_fileReq.empty()) break;
			line = std::move(g_fileReq.front());
			g_fileReq.pop_front();
		}
		std::string reply = RunFileRequest(line);
		if (reply.empty()) continue;
		std::lock_guard lock(g_fileMu);
		g_fileRep.push_back(std::move(reply));
		queued = true;
	}
	if (queued) AskDrive();
}

std::wstring GameDataBuilderDir()
{
	wchar_t exe[MAX_PATH] = {};
	const DWORD n = GetModuleFileNameW(nullptr, exe, MAX_PATH);
	if (n == 0 || n >= MAX_PATH) return {};
	std::wstring dir(exe, n);
	const auto slash = dir.find_last_of(L"\\/");
	if (slash == std::wstring::npos) return {};
	dir.resize(slash);
	return dir + L"\\Data\\Interface\\HorizonUI\\shipbuilder\\";
}

bool AnyFile(const std::wstring& pattern)
{
	WIN32_FIND_DATAW found{};
	HANDLE find = FindFirstFileW(pattern.c_str(), &found);
	if (find == INVALID_HANDLE_VALUE) return false;
	FindClose(find);
	return true;
}

// StarUI Ship Builder files on disk while Horizon runs: the movie shows the mock 11 notice.
// A loaded StarUI module is a conflict, and the movie stands down (mock 10). Both are name
// checks; StarUI's full file list is not verified, so README_P0.md lists them as unknowns.
bool StarUiFilesPresent(const std::wstring& docsRoot)
{
	wchar_t exe[MAX_PATH] = {};
	const DWORD n = GetModuleFileNameW(nullptr, exe, MAX_PATH);
	if (n == 0 || n >= MAX_PATH) return false;
	std::wstring game(exe, n);
	const auto slash = game.find_last_of(L"\\/");
	if (slash == std::wstring::npos) return false;
	game.resize(slash);
	const std::wstring docsData = docsRoot + L"\\My Games\\Starfield\\Data";
	for (const std::wstring& data : { game + L"\\Data", docsData }) {
		if (AnyFile(data + L"\\SFSE\\Plugins\\StarUI*") || AnyFile(data + L"\\Interface\\StarUI*") || AnyFile(data + L"\\StarUI*Ship*"))
			return true;
	}
	return false;
}

// Purpose: resolve the Documents shipbuilder folder once, before any profile file is named.
// Inputs: the Documents known folder. Outputs: g_docsBuilder, and the ini path when it
//    is not set yet. A failed lookup leaves the folder empty. It does not create, read,
//    delete or replace any file.
// Dependencies: SHGetKnownFolderPath. Called from the job tick and from BuildApply.
void EnsureDocs()
{
	if (!g_docsBuilder.empty()) return;
	PWSTR docs = nullptr;
	if (FAILED(SHGetKnownFolderPath(FOLDERID_Documents, 0, nullptr, &docs)) || !docs) return;
	std::wstring root = docs;
	CoTaskMemFree(docs);
	g_docsRoot = root;
	g_docsBuilder = root + L"\\My Games\\Starfield\\Data\\Interface\\HorizonUI\\shipbuilder\\";
	if (g_gameBuilder.empty()) g_gameBuilder = GameDataBuilderDir();
	if (g_iniPath.empty()) g_iniPath = g_docsBuilder + L"HorizonShipBuilder.user.ini";
}

// Purpose: build the hsbApply text from the user ini and the HUD's accent.
// Inputs: HorizonShipBuilder.user.ini (whitelisted values only); the HUD's HorizonUI.user.ini
//    and HorizonUI.default.ini from the HUD's own folder (read only, for "follow the HUD"),
//    layered the way the HUD layers them.
// Outputs: g_apply, one key=value per line, and g_applyPending for the movie thread.
// Dependencies: hsb_settings.h (whitelist, LayerHudAccent, HudIniMayRead). EnsureDocs
//    names the folder first. This function does not delete a profile.
void BuildApply()
{
	EnsureDocs();
	if (g_docsBuilder.empty() || g_iniPath.empty()) return;
	const std::string ini = ReadTextFile(g_iniPath, true);
	const std::wstring hudDir = HudIniDir();
	const bool hudUserFound = !hudDir.empty() && FileExists(hudDir + L"HorizonUI.user.ini");
	const bool hudDefaultFound = !hudDir.empty() && FileExists(hudDir + L"HorizonUI.default.ini");
	const std::string coreUser = hudUserFound ? ReadTextFile(hudDir + L"HorizonUI.user.ini", false) : std::string();
	const std::string coreDefault = hudDefaultFound ? ReadTextFile(hudDir + L"HorizonUI.default.ini", false) : std::string();
	const bool coreFound = hudUserFound || hudDefaultFound;
	const hsb::HudAccent hud = hsb::LayerHudAccent(coreUser, coreDefault);
	const std::string coreHex = hud.hex;
	const int coreAccent = coreFound ? hsb::ResolveAccent(hud.color, coreHex, false, 0, "") : -1;
	const std::string hex = hsb::SettingOr(ini, "Style", "AccentHex", "");
	const bool probe = hsb::SettingOr(ini, "Debug", "Probe", "0") == "1";
	g_probeDebug.store(probe);
	if (probe && !g_logPath.empty()) {
		g_logReady.store(true);
	} else {
		g_logReady.store(false);
		std::lock_guard lock(g_qMu);
		g_queue.clear();
	}
	// FontStrip is off unless the player ini or the installed default ini says 1.
	// The private test package writes FontStrip=1 into that installed default.
	// A public package leaves FontStrip=0, so the strip stays off.
	const std::wstring shippedPath = g_gameBuilder + L"HorizonShipBuilder.default.ini";
	std::string shipped;
	if (!g_gameBuilder.empty() && FileExists(shippedPath)) ReadCapped(shippedPath, kUserIniCap, shipped);
	const std::string fontStrip = hsb::SettingOr(ini, "Debug", "FontStrip", hsb::SettingOr(shipped, "Debug", "FontStrip", "0"));
	const bool conflict = GetModuleHandleA("StarUIShipBuilder.dll") != nullptr;
	std::string blob;
	blob += "accent=" + hsb::SettingOr(ini, "Style", "AccentColor", std::to_string(hsb::kAccentDefault)) + "\n";
	blob += "hex=" + (hex.empty() ? std::string("-") : hex) + "\n";
	blob += std::string("core=") + (coreFound ? "1" : "0") + "\n";
	blob += "coreaccent=" + std::to_string(coreAccent) + "\n";
	blob += "corehex=" + (coreAccent == 13 && !coreHex.empty() ? coreHex : std::string("-")) + "\n";
	blob += std::string("probe=") + (probe ? "1" : "0") + "\n";
	blob += std::string("fontstrip=") + (fontStrip == "1" ? "1" : "0") + "\n";
	// The probe's panel is hidden unless the player turned it on (Settings, DEBUG).
	blob += std::string("probeui=") + (hsb::SettingOr(ini, "Debug", "ProbeOverlay", "0") == "1" ? "1" : "0") + "\n";
	blob += "margin=" + hsb::SettingOr(ini, "Layout", "ScreenMargin", std::to_string(hsb::kMarginDefault)) + "\n";
	blob += std::string("conflict=") + (conflict ? "1" : "0") + "\n";
	blob += std::string("starfiles=") + (!conflict && StarUiFilesPresent(g_docsRoot) ? "1" : "0") + "\n";
	blob += std::string("keys=") + (hsb::SettingOr(ini, "Keys", "Arrange", "L") == "0" ? "0" : "1") + "\n";
	blob += "opacity=" + hsb::SettingOr(ini, "Style", "CardOpacity", "1.00") + "\n";
	blob += "compact=" + hsb::SettingOr(ini, "Style", "Compact", "0") + "\n";
	// Match Horizon's face when that menu is installed. The movie checks the
	// face once on open and again when the player changes the setting.
	blob += "matchfont=" + hsb::SettingOr(ini, "Style", "MatchHorizonFont", "1") + "\n";
	blob += "font=" + hsb::SettingOr(ini, "Style", "Font", "Exo2") + "\n";
	// A leftover HorizonUI.user.ini is not Horizon UI. The font match uses the
	// loaded module only, so a standalone install keeps Ship Builder's own Font.
	const bool horizonDll = GetModuleHandleA("HorizonUI.dll") != nullptr;
	blob += std::string("horizon=") + (horizonDll ? "1" : "0") + "\n";
	blob += "horizonface=" + (horizonDll ? hsb::HorizonMappedFace(coreUser, coreDefault) : std::string("-")) + "\n";
	blob += "scale=" + hsb::SettingOr(ini, "Layout", "UiScale", "1.00") + "\n";
	blob += "density=" + hsb::SettingOr(ini, "Layout", "Density", "compact") + "\n";
	blob += "bymaker=" + hsb::SettingOr(ini, "Layout", "GroupByMaker", hsb::SettingOr(shipped, "Layout", "GroupByMaker", "both")) + "\n";
	blob += "remember=" + hsb::SettingOr(ini, "Layout", "RememberLayout", "1") + "\n";
	blob += "partmenu=" + hsb::SettingOr(ini, "Layout", "PartMenu", hsb::kPartMenuDefault) + "\n";
	blob += "browserw=" + hsb::SettingOr(ini, "Layout", "BrowserWidth", "0") + "\n";
	blob += "browserh=" + hsb::SettingOr(ini, "Layout", "BrowserHeight", "0") + "\n";
	// 1 draws the hangar page (the first Ship Services screen) in the Horizon style, 0 leaves
	// it to the game. Read from the player file, then the installed default, then the
	// built-in default. The movie never writes it.
	blob += "hangar=" + hsb::SettingOr(ini, "Layout", "HangarRestyle", hsb::SettingOr(shipped, "Layout", "HangarRestyle", hsb::kHangarRestyleDefault)) + "\n";
	blob += "notice=" + hsb::SettingOr(ini, "Notices", "ShowConflictNotice", "1") + "\n";
	blob += "keyhide=" + hsb::SettingOr(ini, "Keys", "HideAll", "H") + "\n";
	blob += "keyfind=" + hsb::SettingOr(ini, "Keys", "Find", "/") + "\n";
	blob += "keyassign=" + hsb::SettingOr(ini, "Keys", "Assign", hsb::kAssignKeyDefault) + "\n";
	{
		// A hand-written value goes through the whitelist before the movie sees it.
		hsb::Setting pad;
		const bool padOk = hsb::CheckSetting("Keys", "AssignPad", hsb::SettingOr(ini, "Keys", "AssignPad", hsb::kAssignPadDefault), pad);
		blob += std::string("padassign=") + (padOk ? pad.value : std::string(hsb::kAssignPadDefault)) + "\n";
	}
	for (const auto& s : hsb::SectionSettings(ini, "Panels")) blob += "panel." + s.key + "=" + s.value + "\n";
	for (const auto& s : hsb::SectionSettings(ini, "Columns")) blob += "col." + s.key + "=" + s.value + "\n";
	for (const auto& s : hsb::SectionSettings(ini, "Categories")) blob += "catpin." + s.key + "=" + s.value + "\n";
	const char* panels[] = { "Power", "Module", "Credits", "Browser", "Stats", "Hints", "Cluster" };
	for (const char* name : panels) {
		for (const char* axis : { "X", "Y" }) {
			const std::string key = std::string(name) + axis;
			blob += key + "=" + hsb::SettingOr(ini, "Arrange", key, "-1") + "\n";
		}
	}
	blob += "ArrangeBarX=" + hsb::SettingOr(ini, "Arrange", "ArrangeBarX", "0") + "\n";
	blob += "ArrangeBarY=" + hsb::SettingOr(ini, "Arrange", "ArrangeBarY", "0") + "\n";
	{
		std::lock_guard lock(g_iniMu);
		g_apply = blob;
	}
	g_applyPending.store(true);
	AskDrive();
}

// Settings that could not be written go back in the queue for the next SET END.
void RequeueUpdates(const std::vector<hsb::Setting>& failed)
{
	std::lock_guard lock(g_iniMu);
	hsb::RequeueSettings(g_updates, failed);
}

// Purpose: after a throw in WriteIniNow, requeue its batch and report "not saved". Never throws.
void IniFaultCleanup(std::vector<hsb::Setting>& updates) noexcept
{
	try {
		if (!updates.empty()) RequeueUpdates(updates);
	} catch (...) {
	}
	g_saveResult.store(0);
}

// Purpose: merge the queued settings into HorizonShipBuilder.user.ini (on the job thread,
//    after the movie's SET END). Inputs: g_updates and the file on disk. Outputs: the merged
//    file, g_saveResult (1 saved, 0 not saved) for the movie, and one log fact.
// Rules: an existing file that cannot be read in full is never merged as if it were empty
//    (hsb::UserReadAllowsWrite); a skipped or failed write puts the batch back in the queue.
// Dependencies: hsb_settings.h (whitelist, merge, requeue), ReadCapped, WriteReplace,
//    NativeWrite (one write at a time; a refused merge waits for the next tick).
void WriteIniNow()
{
	// The movie hears the result on the next drive, including every early return.
	struct DriveAfter
	{
		~DriveAfter() { AskDrive(); }
	} driveAfter;
	// Declared outside the try, so a throw after the swap puts the batch back in the queue.
	std::vector<hsb::Setting> updates;
	try {
		NativeWrite guard("ini", true);
		if (!guard.ok()) {
			g_writeIni.store(true);
			return;
		}
		if (g_iniPath.empty()) BuildApply();
		if (!hsb::IniMayWrite(NarrowPath(g_iniPath))) {
			g_saveResult.store(0);
			return;
		}
		unsigned rejected = 0;
		{
			std::lock_guard lock(g_iniMu);
			updates.swap(g_updates);
			rejected = g_setRejected;
			g_setRejected = 0;
		}
		if (rejected > 0) Fact("ini", "settings refused n=" + std::to_string(rejected));
		if (updates.empty()) {
			g_saveResult.store(1);
			return;
		}
		EnsureDirsFor(g_iniPath);
		std::string existing;
		const bool exists = FileExists(g_iniPath);
		const bool readOk = exists && ReadCapped(g_iniPath, kUserIniCap, existing);
		if (!hsb::UserReadAllowsWrite(exists, readOk)) {
			RequeueUpdates(updates);
			g_saveResult.store(0);
			Fact("ini", "user file unreadable; write skipped n=" + std::to_string(updates.size()));
			return;
		}
		const std::string merged = hsb::MergeSettings(existing, updates);
		if (!WriteReplace(g_iniPath, merged)) {
			RequeueUpdates(updates);
			g_saveResult.store(0);
			Fact("ini", "user file write failed n=" + std::to_string(updates.size()));
			return;
		}
		g_saveResult.store(1);
		Fact("ini", "user file merged n=" + std::to_string(updates.size()));
	} catch (const std::exception& err) {
		NoteFault("ini", err.what());
		IniFaultCleanup(updates);
	} catch (...) {
		NoteFault("ini", nullptr);
		IniFaultCleanup(updates);
	}
}

// Purpose: read makers.json and the optional makers_user.json once. The user file
//    wins and is never written here. A missing file is an empty list, not a failure.
// Inputs: the game exe path. Outputs: g_makerTable, and one log line of the counts.
// Dependencies: ReadCapped. No form reads. Called from the job tick, not the movie.
int ReadMakerFile(const std::wstring& path, hsb::MakerTable& table, int& failed)
{
	if (!FileExists(path)) return 0;
	std::string text;
	if (!ReadCapped(path, hsb::kMakerFileCap, text)) {
		failed = 1;
		return 0;
	}
	const hsb::MakerMerge merged = hsb::MergeMakerText(text, table);
	if (!merged.parsed) {
		failed = 1;
		return 0;
	}
	return merged.kept;
}

void EnsureMakerFiles()
{
	if (g_makerFileState.load() != 0) return;
	wchar_t exe[MAX_PATH] = {};
	const DWORD n = GetModuleFileNameW(nullptr, exe, MAX_PATH);
	if (n == 0 || n >= MAX_PATH) return;
	std::wstring dir(exe, n);
	const auto slash = dir.find_last_of(L"\\/");
	if (slash == std::wstring::npos) return;
	dir.resize(slash);
	dir += L"\\Data\\SFSE\\Plugins\\HorizonShipBuilder\\";
	hsb::MakerTable table;
	hsb::MakerTable userOnly;
	int failed = 0;
	const int shipped = ReadMakerFile(dir + L"makers.json", table, failed);
	const int user = ReadMakerFile(dir + L"makers_user.json", userOnly, failed);
	hsb::MakerTable shippedOnly = table;
	for (auto& item : userOnly.byForm) {
		const auto it = table.byForm.find(item.first);
		if (it == table.byForm.end()) {
			hsb::MakerRecord row;
			hsb::OverlayRecord(row, item.second, false);
			table.byForm.emplace(item.first, std::move(row));
		} else {
			hsb::OverlayRecord(it->second, item.second, true);
		}
	}
	for (auto& item : userOnly.byName) {
		const auto it = table.byName.find(item.first);
		if (it == table.byName.end()) {
			hsb::MakerRecord row;
			hsb::OverlayRecord(row, item.second, false);
			table.byName.emplace(item.first, std::move(row));
		} else {
			hsb::OverlayRecord(it->second, item.second, true);
		}
	}
	{
		std::lock_guard lock(g_makerFileMu);
		g_makerUserPath = dir + L"makers_user.json";
		g_catPath = dir + L"categories_user.txt";
		std::string catRaw;
		if (FileExists(g_catPath)) ReadCapped(g_catPath, hsb::kCategoryTextCap, catRaw);
		std::string catClean;
		if (!hsb::AcceptCategoryText(catRaw, catClean)) catClean.clear();
		g_catText = std::move(catClean);
		g_partPath = dir + L"parts_cache.txt";
		std::string partRaw;
		if (FileExists(g_partPath)) ReadCapped(g_partPath, hsb::kPartCacheTextCap, partRaw);
		g_partCache = hsb::ParsePartCacheText(partRaw);
		g_makerBase = std::move(shippedOnly);
		g_makerUser = std::move(userOnly);
		g_makerTable = std::move(table);
	}
	g_makerFileState.store(1);
	Fact("index", "makers file shipped=" + std::to_string(shipped) + " user=" + std::to_string(user) + " failed=" + std::to_string(failed));
}

// Purpose: the folder that holds Starfield.esm and the other plugins.
// Inputs: none. Outputs: the game Data path, or empty when the exe path is missing.
std::wstring GameDataDir()
{
	wchar_t exe[MAX_PATH] = {};
	const DWORD n = GetModuleFileNameW(nullptr, exe, MAX_PATH);
	if (n == 0 || n >= MAX_PATH) return {};
	std::wstring dir(exe, n);
	const auto slash = dir.find_last_of(L"\\/");
	if (slash == std::wstring::npos) return {};
	dir.resize(slash);
	dir += L"\\Data\\";
	return dir;
}

// Purpose: read class keywords from every loaded plugin, once.
// Inputs: the compiled plugin list, after SFSE reports data load. Outputs:
//    g_classByForm and one counts line. A plugin name with a path separator is
//    counted as failed. Later plugins replace an earlier class for the same
//    runtime form. The early compiled list can hold only the masters, so this
//    does not latch until the full list is loaded. Dependencies: ReadPluginClasses,
//    RuntimeFormId, CopyCompiledPlugins. Runs on the job tick, never per frame.
// Author: Moragar. Last modified: 2026-12-28.
void EnsureClassFiles()
{
	if (g_classFileState.load() != 0) return;
	if (!g_classDataReady.load()) return;
	const auto root = GameDataDir();
	if (root.empty()) return;
	struct Loaded
	{
		std::uint8_t order;
		std::string name;
	};
	constexpr int kClassPluginCap = 512;
	std::vector<ClassPluginSlot> slots(static_cast<std::size_t>(kClassPluginCap));
	int skipped = 0;
	const int copied = CopyCompiledPlugins(slots.data(), kClassPluginCap, &skipped);
	if (copied < 0) return;
	std::vector<Loaded> loaded;
	loaded.reserve(static_cast<std::size_t>(copied));
	for (int i = 0; i < copied; ++i)
		loaded.push_back(Loaded{ slots[static_cast<std::size_t>(i)].order, slots[static_cast<std::size_t>(i)].name });
	// No compiled plugin yet. Leave the flag clear so the next tick tries again.
	if (loaded.empty()) return;
	std::stable_sort(loaded.begin(), loaded.end(), [](const Loaded& a, const Loaded& b) {
		return a.order < b.order;
	});
	std::unordered_map<std::uint32_t, char> built;
	int files = 0;
	int failed = skipped;
	for (const auto& file : loaded) {
		std::wstring path = root + WidenAscii(file.name);
		std::vector<hsb::ClassFileHit> hits;
		if (!hsb::ReadPluginClasses(path, file.name, hits)) {
			++failed;
			continue;
		}
		++files;
		for (const auto& hit : hits) {
			const auto runtime = RuntimeFormId(hit.owner.c_str(), hit.localId);
			if (!runtime) continue;
			if (hit.letter == 'A' || hit.letter == 'B' || hit.letter == 'C' || hit.letter == 'M')
				built[runtime] = hit.letter;
			else
				built.erase(runtime);
		}
	}
	int classA = 0, classB = 0, classC = 0, classM = 0;
	for (const auto& item : built) {
		if (item.second == 'A') ++classA;
		else if (item.second == 'B') ++classB;
		else if (item.second == 'C') ++classC;
		else if (item.second == 'M') ++classM;
	}
	{
		std::lock_guard lock(g_classFileMu);
		g_classByForm.swap(built);
	}
	g_classFileState.store(1);
	char buf[160];
	snprintf(buf, sizeof(buf), "classfile files=%d failed=%d parts=%d classA=%d classB=%d classC=%d classM=%d",
		files, failed, classA + classB + classC + classM, classA, classB, classC, classM);
	Fact("index", buf);
}

// Purpose: the permanent SFSE task, run on a BSJobs worker every tick. It flushes the log,
//    rebuilds the settings when a visit starts, merges a pending ini save and runs file jobs.
//    While the builder is open it keeps the window hook installed: a posted ping that never
//    reaches the hook makes the window thread confirm or reinstall it. After close it removes
//    the hook. Inputs: the flags the menu sink and the movie callback set. Outputs: none.
// Dependencies: FlushLog, EnsureMakerFiles, CheckPartCache, BuildApply, WriteIniNow,
//    RunFileJobs, RunOnWindowThread, TryIndex. The tick makes no Scaleform call and opens no
//    file itself (the logic test checks its body). EnsureMakerFiles does the one maker-list
//    read. EnsureClassFiles reads the plugin class letters. TryIndex builds the finished
//    index string once per open. A tick that starts while another still runs returns at once.
// JOBTICK-BEGIN
void JobTick()
{
	if (g_inJobTick.exchange(true)) return;
	struct Leave
	{
		~Leave() { g_inJobTick.store(false); }
	} leave;
	// A throw must not leave the SFSE task (that ends the game); it is logged and the next tick
	// runs as usual.
	try {
		FlushLog();
		EnsureDocs();
		EnsureMakerFiles();
		EnsureClassFiles();
		FlushMakerUser();
		FlushCats();
		CheckPartCache();
		FlushPartCache();
		if (g_needApply.exchange(false)) {
			BuildApply();
			// The window thread may now log the index sample. A failed documents lookup
			// leaves Probe off and still unblocks the one index read.
			g_settingsRead.store(true);
			if (!g_probeDebug.load()) {
				std::lock_guard lock(g_qMu);
				g_queue.clear();
			} else {
				FlushLog();
			}
		}
		if (g_writeIni.exchange(false)) WriteIniNow();
		RunFileJobs();
		// The finished index is built here, after settings, makers and class files.
		// The window thread and the movie callback only receive that string.
		TryIndex();
		// Maker ids the movie asked for after the cache was ready are resolved
		// here, on the same job tick. This is not a new poll.
		FillAskedMakers();
		HWND hwnd = g_hooked.load() ? g_hwnd.load() : nullptr;
		if (!hwnd) hwnd = GameWindow();
		const auto now = GetTickCount64();
		static std::uint64_t lastHook = 0;
		if (g_wantHook.load()) {
			if (!g_hooked.load()) {
				if (hsb::ProbePollDue(now, lastHook)) {
					lastHook = now;
					RunOnWindowThread(hwnd, kWinInstall);
				}
			} else if (hsb::ProbePollDue(now, lastHook)) {
				lastHook = now;
				const auto posted = g_pingPosted.load();
				if (posted != 0) {
					const bool reached = g_pingSeen.load() == posted;
					g_pingPosted.store(0);
					if (hsb::HookWasRipped(true, reached))
						RunOnWindowThread(hwnd, kWinConfirm);
				}
				if (g_hooked.load() && g_pingPosted.load() == 0)
					PostProbePing(hwnd);
			}
		} else if (g_hooked.load() && !g_removeSettled.load()) {
			RunOnWindowThread(hwnd, kWinRemove);
		}
	} catch (const std::exception& err) {
		NoteFault("tick", err.what());
	} catch (...) {
		NoteFault("tick", nullptr);
	}
}
// JOBTICK-END

// Free Add snap gate. Installed once. Select and follow run on the game thread;
// raw motion only clears the gate. No timer and no frame poll.
hsb::FreeAddGate g_freeAdd;
std::atomic<std::uintptr_t> g_freeView{ 0 };
void* g_selectOrig = nullptr;
void* g_followOrig = nullptr;
bool g_freeHooked = false;

bool ReadViewBytes(std::uintptr_t view, std::uint8_t* out, std::size_t n)
{
	if (!view || !out) return false;
	__try {
		std::memcpy(out, reinterpret_cast<const void*>(view), n);
		return true;
	} __except (EXCEPTION_EXECUTE_HANDLER) {
		return false;
	}
}

// Purpose: read the view Add select uses. rdx is editor**. Null rdx or a null
//    editor yields 0. Outputs: editor+0x3E10.
std::uintptr_t ViewFromSelectArg(void* editorSlot)
{
	if (!editorSlot) return 0;
	std::uintptr_t editor = 0;
	if (!ReadViewBytes(reinterpret_cast<std::uintptr_t>(editorSlot), reinterpret_cast<std::uint8_t*>(&editor), sizeof(editor)))
		return 0;
	return hsb::ViewFromSelect(editorSlot, editor);
}

bool ReadAttach(std::uintptr_t view, int* attach)
{
	if (!view || !attach) return false;
	std::uint8_t bytes[4]{};
	if (!ReadViewBytes(view + hsb::kViewAttach, bytes, sizeof(bytes))) return false;
	*attach = hsb::ReadI32(bytes, sizeof(bytes), 0);
	return true;
}

void ClearSnapIfIgnored(std::uintptr_t view)
{
	if (!view || !g_freeAdd.IgnoreSnap()) return;
	__try {
		*reinterpret_cast<std::uint8_t*>(view + hsb::kViewSnap) = 0;
	} __except (EXCEPTION_EXECUTE_HANDLER) {
	}
}

void NoteFreeAddMove()
{
	g_freeAdd.OnPlayerMove();
}

// Purpose: run Add select, then arm the Free Add gate only when select returned
//    true and the attach target is still -1. rcx is the Add state, rdx is
//    editor**, r8 and r9b are forwarded unchanged. There are no stack arguments.
//    Outputs: the game's own bool in al.
bool SelectHook(void* addState, void* editorSlot, void* arg8, bool arg9)
{
	const auto view = ViewFromSelectArg(editorSlot);
	const bool placed = reinterpret_cast<bool (*)(void*, void*, void*, bool)>(g_selectOrig)(addState, editorSlot, arg8, arg9);
	int attach = 0;
	if (!view || !ReadAttach(view, &attach)) return placed;
	if (!hsb::FreeAddSelectArms(placed, attach)) {
		if (placed) g_freeAdd.OnSelectEnd(attach);
		return placed;
	}
	g_freeView.store(view);
	g_freeAdd.OnSelectEnd(attach);
	ClearSnapIfIgnored(view);
	return placed;
}

// Purpose: run follow, then while the Free Add gate is armed clear the snap byte
//    again. rcx is the view (editor+0x3E10). There are no other arguments. The
//    first player raw-motion ends the gate.
void FollowHook(void* view)
{
	reinterpret_cast<void (*)(void*)>(g_followOrig)(view);
	if (!g_freeAdd.IgnoreSnap()) return;
	auto at = reinterpret_cast<std::uintptr_t>(view);
	if (!at) at = g_freeView.load();
	ClearSnapIfIgnored(at);
}

bool WriteJump(std::uintptr_t at, void* to, std::size_t stolen)
{
	if (stolen < 14) return false;
	std::uint8_t jump[14] = { 0xFF, 0x25, 0, 0, 0, 0 };
	const auto dest = reinterpret_cast<std::uintptr_t>(to);
	std::memcpy(jump + 6, &dest, 8);
	DWORD old = 0;
	if (!VirtualProtect(reinterpret_cast<void*>(at), stolen, PAGE_EXECUTE_READWRITE, &old)) return false;
	std::memcpy(reinterpret_cast<void*>(at), jump, sizeof(jump));
	// Follow steals 20 bytes. The six bytes after the jump are not executed from
	// this entry, and nopping them keeps a stray decode off the old compare.
	for (std::size_t i = sizeof(jump); i < stolen; ++i)
		reinterpret_cast<std::uint8_t*>(at)[i] = 0x90;
	VirtualProtect(reinterpret_cast<void*>(at), stolen, old, &old);
	FlushInstructionCache(GetCurrentProcess(), reinterpret_cast<void*>(at), stolen);
	return true;
}

void* MakeTrampoline(std::uintptr_t at, const std::uint8_t* stolen, std::size_t n)
{
	auto& tramp = REL::GetTrampoline();
	if (tramp.free_size() < n + 14) return nullptr;
	auto* mem = static_cast<std::uint8_t*>(tramp.allocate(n + 14));
	std::memcpy(mem, stolen, n);
	std::uint8_t jump[14] = { 0xFF, 0x25, 0, 0, 0, 0 };
	const auto back = at + n;
	std::memcpy(jump + 6, &back, 8);
	std::memcpy(mem + n, jump, sizeof(jump));
	return mem;
}

bool RestoreFn(std::uintptr_t at, const std::uint8_t* stolen, std::size_t n)
{
	if (!stolen || n == 0) return false;
	DWORD old = 0;
	if (!VirtualProtect(reinterpret_cast<void*>(at), n, PAGE_EXECUTE_READWRITE, &old)) return false;
	std::memcpy(reinterpret_cast<void*>(at), stolen, n);
	VirtualProtect(reinterpret_cast<void*>(at), n, old, &old);
	FlushInstructionCache(GetCurrentProcess(), reinterpret_cast<void*>(at), n);
	return true;
}

bool HookFn(std::uintptr_t at, void* hook, void** orig, std::uint8_t* stolen, std::size_t* stolenN, std::size_t steal)
{
	if (!stolen || !stolenN || steal < 14 || steal > 32) return false;
	*stolenN = 0;
	if (!ReadViewBytes(at, stolen, steal)) return false;
	*orig = MakeTrampoline(at, stolen, steal);
	if (!*orig) return false;
	if (!WriteJump(at, hook, steal)) return false;
	*stolenN = steal;
	return true;
}

// Purpose: install the Free Add select and follow hooks once, and only on
//    Starfield 1.16.244 when the select recenter call matches the findings.
//    A mismatch leaves the game untouched. Inputs: none. Outputs: hooks or a log line.
void InstallFreeAddHooks()
{
	if (g_freeHooked) return;
	g_freeHooked = true;
	const auto exe = REX::FModule::GetLoadedModule(std::string_view("Starfield.exe"));
	const auto ver = exe.GetFileVersion();
	if (ver[0] != 1 || ver[1] != 16 || ver[2] != 244) {
		Fact("freeadd", "hook skipped, game version is not 1.16.244");
		return;
	}
	const auto base = exe.GetBaseAddress();
	std::uint8_t call[5]{};
	std::uint8_t selectBytes[hsb::kSelectSteal]{};
	std::uint8_t followBytes[hsb::kFollowSteal]{};
	if (!base || !ReadViewBytes(base + hsb::kSelectRecenterCall, call, sizeof(call)) ||
		!hsb::BytesEqual(call, hsb::kRecenterCallBytes, sizeof(call)) ||
		!hsb::CallTargets(call, sizeof(call), 0, hsb::kRecenterRva - hsb::kSelectRecenterCall)) {
		// The verified call is E8 DE D6 09 02, call 0x1425561B0.
		Fact("freeadd", "hook skipped, recenter call site did not match");
		return;
	}
	if (!ReadViewBytes(base + hsb::kSelectRva, selectBytes, sizeof(selectBytes)) ||
		!hsb::BytesEqual(selectBytes, hsb::kSelectPrologue, sizeof(selectBytes)) ||
		hsb::StealLen(selectBytes, sizeof(selectBytes)) != hsb::kSelectSteal ||
		!ReadViewBytes(base + hsb::kFollowRva, followBytes, sizeof(followBytes)) ||
		!hsb::BytesEqual(followBytes, hsb::kFollowPrologue, sizeof(followBytes)) ||
		hsb::StealLen(followBytes, sizeof(followBytes)) != hsb::kFollowSteal) {
		Fact("freeadd", "hook skipped, prologue bytes did not match 1.16.244");
		return;
	}
	std::uint8_t selectStolen[32]{};
	std::size_t selectN = 0;
	std::uint8_t followStolen[32]{};
	std::size_t followN = 0;
	if (!HookFn(base + hsb::kSelectRva, reinterpret_cast<void*>(&SelectHook), &g_selectOrig, selectStolen, &selectN, hsb::kSelectSteal) ||
		!HookFn(base + hsb::kFollowRva, reinterpret_cast<void*>(&FollowHook), &g_followOrig, followStolen, &followN, hsb::kFollowSteal)) {
		// A select hook without the follow hook would clear the snap once and then
		// let the next follow raise it again. Put select back if follow did not install.
		if (selectN) RestoreFn(base + hsb::kSelectRva, selectStolen, selectN);
		if (followN) RestoreFn(base + hsb::kFollowRva, followStolen, followN);
		g_selectOrig = nullptr;
		g_followOrig = nullptr;
		Fact("freeadd", "hook skipped, prologue was not a straight steal");
		return;
	}
	Fact("freeadd", "select and follow hooks installed");
}

// Purpose: note when the full compiled plugin list is loaded.
// Inputs: one SFSE message. Outputs: g_classDataReady on post-data-load.
//    kPostLoad is too early: the compiled list can still hold only the masters.
void OnSfseMessage(SFSE::MessagingInterface::Message* message)
{
	if (!message) return;
	if (message->type == SFSE::MessagingInterface::kPostDataLoad ||
		message->type == SFSE::MessagingInterface::kPostPostDataLoad)
		g_classDataReady.store(true);
}

bool Boot()
{
	g_pingMsg = RegisterWindowMessageW(L"HorizonShipBuilder.ProbePing");
	g_driveMsg = RegisterWindowMessageW(L"HorizonShipBuilder.Drive");
	PrepareLog();
	REX::INFO("HorizonShipBuilder {}", HSB_FILE_VERSION_STR);
	EnsureSink();
	if (!g_sinkReady.load()) Fact("F19", "UI singleton missing at load; sink retries on movie create");
	if (auto* messages = SFSE::GetMessagingInterface()) {
		if (!messages->RegisterListener(OnSfseMessage)) {
			Fact("boot", "class scan listener missing");
			g_classDataReady.store(true);
		}
	} else {
		Fact("boot", "no messaging interface");
		g_classDataReady.store(true);
	}
	if (auto* menus = SFSE::GetMenuInterface()) menus->Register(&OnMenuMovie);
	if (auto* tasks = SFSE::GetTaskInterface()) {
		tasks->AddPermanentTask([] { JobTick(); });
		Fact("boot", "job flush armed");
	} else {
		Fact("boot", "no task interface");
	}
	InstallFreeAddHooks();
	FlushLog();
	return true;
}

}  // namespace probe_impl

extern "C" BOOL WINAPI DllMain(HINSTANCE, DWORD reason, LPVOID)
{
	if (reason == DLL_PROCESS_DETACH && g_shutdownUnhook) g_shutdownUnhook();
	return TRUE;
}

SFSE_PLUGIN_LOAD(const SFSE::LoadInterface* a_sfse)
{
	SFSE::Init(a_sfse, { .trampoline = true, .trampolineSize = 1 << 10 });
	return probe_impl::Boot();
}
