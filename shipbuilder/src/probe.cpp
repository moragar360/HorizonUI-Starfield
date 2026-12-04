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
//    window hook installed. It never calls Scaleform and never opens a file itself.
// Logging: counts, ids and tokens only. No key names, typed characters, file contents or
//    pill names are logged.
// Inputs: SFSE load, SpaceshipEditorMenu open and close events, the game window's messages,
//    and what the movie hands over (log, STATE, HOT and SET lines; file requests; the
//    ready ping). The module index is read once per visit. On 1.16.244 the handler form
//    arrays are empty, so that read logs the empty arrays and the movie then asks for the
//    makers of the form ids in the part list. The cache is freed on close. It never writes a form.
// Outputs: the movie calls listed at DriveMovie, the user ini, the builder's pill and scheme
//    files, and the log. Dependencies: CommonLibSF (SFSE), Win32, and the hsb_*.h headers.
// Author: Moragar. Last modified: 2026-12-03.

#include "hsb_guard.h"
#include "hsb_arrange.h"
#include "hsb_files.h"
#include "hsb_index.h"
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

#include <array>
#include <atomic>
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <deque>
#include <exception>
#include <mutex>
#include <string>
#include <unordered_map>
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
std::atomic<bool> g_wantHook{ false };
std::atomic<bool> g_removeSettled{ false };
std::atomic<bool> g_hooked{ false };
std::atomic<std::uintptr_t> g_prev{ 0 };
std::atomic<HWND> g_hwnd{ nullptr };
std::atomic<bool> g_hudTried{ false };
std::atomic<bool> g_sinkReady{ false };
std::atomic<int> g_winOp{ 0 };
std::atomic<bool> g_resetForms{ false };
std::atomic<bool> g_inDrive{ false };
std::atomic<std::uint32_t> g_movieTid{ 0 };
std::atomic<bool> g_drivePosted{ false };
std::atomic<bool> g_crossLogged{ false };
std::atomic<bool> g_indexPending{ false };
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
std::mutex g_indexMu;
std::string g_index;
// Maker names for the form ids the part list already showed. Empty means the module was
// read and had no manufacturer keyword. Cleared with the index on close.
std::unordered_map<std::uint32_t, std::string> g_makerCache;
// One keyword dump per visit, so the next open shows which read found them.
std::atomic<int> g_kwProbed{ 0 };
// One component dump per visit. Probe=0 does not write it. Cleared with the index.
std::atomic<int> g_compProbed{ 0 };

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

constexpr const char* kHudText =
	"Horizon Ship Builder probe: this line is only a test. Nothing was changed.";

void Enqueue(std::string line)
{
	if (line.empty()) return;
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
	g_logReady.store(true);
	Fact("boot", "HorizonShipBuilder " HSB_FILE_VERSION_STR);
	FlushLog();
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
		if (flags == 0) return false;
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
		const hsb::PointerCall call = hsb::PointerEdge(false, false, true, hsb::HotContains(hot, sx, sy), false);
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
		// attaches, and build the index once even when the callback never attaches.
		if (g_menuOpen.load() && !g_callbackNoted.load()) TryInstallCallback();
		TryIndex();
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
		TryIndex();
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
		TryIndex();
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
	TryIndex();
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
		if (menu->menuObj.Invoke("hsbProbeStage", &result)) {
			const std::string got = InvokeString(result);
			if (!got.empty()) stage = got;
		}
	}
	char buf[220];
	snprintf(buf, sizeof(buf), "client=%dx%d %s", cw, ch, stage.c_str());
	Fact("map", buf);
}

// A splice that lacks a method fails the drive that uses it, so each method's failure is logged
// once per visit (missBit is that method's bit in g_invokeMiss).
void InvokeText(RE::IMenu* menu, const char* name, unsigned missBit, const std::string& text)
{
	if (!menu || text.empty()) return;
	RE::Scaleform::GFx::Value arg;
	arg = text.c_str();
	if (menu->menuObj.Invoke(name, nullptr, &arg, 1)) return;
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
//    for each line (STATE, HOT, settings, log). Dependencies: hsbTakeLines. A missing
//    method is logged once per visit. An empty return is normal.
void PullMovieLines(RE::IMenu* menu)
{
	if (!menu || !menu->menuObj.IsObject()) return;
	RE::Scaleform::GFx::Value result;
	if (!menu->menuObj.Invoke("hsbTakeLines", &result)) {
		if ((g_invokeMiss.fetch_or(32u) & 32u) == 0) Fact("movie", "invoke failed hsbTakeLines");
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
// Inputs: the open menu. Outputs: hsbIndex (once per visit), hsbApply (settings),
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
		menu->menuObj.Invoke("hsbSetDebug", nullptr, &arg, 1);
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
		menu->menuObj.Invoke("hsbSaved", nullptr, &arg, 1);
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

RE::BSTEventSource<RE::ShowHUDMessageEvent>* HudSource(int* fault)
{
	__try {
		return RE::ShowHUDMessageEvent::GetEventSource();
	} __except (EXCEPTION_EXECUTE_HANDLER) {
		*fault = 1;
		return nullptr;
	}
}

int HudNotify(RE::BSTEventSource<RE::ShowHUDMessageEvent>* source, RE::ShowHUDMessageEvent* event)
{
	__try {
		source->Notify(*event);
		return 1;
	} __except (EXCEPTION_EXECUTE_HANDLER) {
		return -1;
	}
}

void TryHudOnce(const char* which)
{
	bool expected = false;
	if (!g_hudTried.compare_exchange_strong(expected, true)) return;
	Fact("F31", std::string("begin one HUD notify on ") + which);
	int fault = 0;
	auto* source = HudSource(&fault);
	if (fault || !source) {
		Fact("F31", fault ? "GetEventSource faulted" : "GetEventSource returned null");
		return;
	}
	RE::ShowHUDMessageEvent event{};
	event.text = kHudText;
	event.sound = "";
	event.canThrottle = false;
	event.isWarning = false;
	const int notified = HudNotify(source, &event);
	char buf[96];
	snprintf(buf, sizeof(buf), "notify=%d textChars=%d thread=%s",
		notified, static_cast<int>(std::char_traits<char>::length(kHudText)), which);
	Fact("F31", buf);
}

void DropIndex()
{
	std::lock_guard lock(g_indexMu);
	g_index.clear();
	g_index.shrink_to_fit();
	g_indexPending.store(false);
	g_makerCache.clear();
	g_kwProbed.store(0);
	g_compProbed.store(0);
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
// The template header comment puts this array at 0x40. That repeats a stale base.
// TESForm is 0x38 and BGSEditorID is 0x10, so the compiled member is 0x48.
static_assert(offsetof(RE::BGSGenericBaseFormTemplate, components) == 0x48);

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

// Purpose: the component registry lookup this tree demonstrates.
// Inputs: the form and that component's own type string. Outputs: the component
//    object, or null. The only caller in CommonLibSF is the quality-upgrade
//    lookup, and it passes 6 with the component's own string. Nothing in the
//    headers shows a different slot number, so 6 stays. A copied string can miss
//    a registry that compares the string object, so callers pass the game's string.
// Dependencies: FormComponentLookup::GetForForm (CommonLibSF id 47393). Read only.
void* LookupComponent(const RE::TESForm* form, const RE::BSFixedString* key)
{
	if (!form || !key || RE::ID::FormComponentLookup::GetForForm.offset() == 0) return nullptr;
	using func_t = void (*)(const RE::TESForm*, void**, std::uint32_t, const RE::BSFixedString*);
	REL::Relocation<func_t> func{ RE::ID::FormComponentLookup::GetForForm };
	void* out[2]{};
	func(form, out, 6, key);
	return out[0];
}

// Purpose: find the keyword component for one form.
// Inputs: the form and the registry key. Outputs: the component, or null.
// Dependencies: LookupComponent. Read only.
RE::BGSKeywordForm* LookupKeywordComponent(const RE::TESForm* form, const RE::BSFixedString* key)
{
	return static_cast<RE::BGSKeywordForm*>(LookupComponent(form, key));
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

// path: 0 none, 1 the component registry, 2 a pointer on the module, 3 its template
// object, 4 the type string stored on the template, 5 the recipe's filter keywords.
// ptr: a keyword component object was returned. count: keywords copied, or -1 on a fault.
struct ModuleKeywords
{
	int path;
	int ptr;
	int count;
	RE::BGSKeyword* kw[8];
};

// Purpose: look up the keyword component with the type string the template stores.
// Inputs: the form that owns the component, and its generic-base template. The
//    template's components array is BSTArray<BSFixedString>, the game's list of
//    component type names. GetForForm is passed the array element itself, with
//    the same 6 the quality-upgrade lookup uses. Outputs: copied keywords, 0 when
//    the list has no keyword name or the lookup returns nothing, or -1 on a fault.
//    A fault is not treated as a named miss by the caller. Dependencies:
//    LookupKeywordComponent. Read only.
int KeywordsFromTemplateList(RE::TESForm* owner, RE::BGSGenericBaseFormTemplate* tmpl, RE::BGSKeyword** dest, int cap)
{
	if (!owner || !tmpl || !dest || cap <= 0) return 0;
	int copied = 0;
	__try {
		const auto n = tmpl->components.size();
		if (n == 0 || n > 32 || tmpl->components.data() == nullptr) return 0;
		for (std::uint32_t i = 0; i < n; ++i) {
			const RE::BSFixedString* key = &tmpl->components[i];
			const char* text = key->c_str();
			if (!text || !SameText(text, kKeywordComponent)) continue;
			auto* component = LookupKeywordComponent(owner, key);
			if (!component) continue;
			copied = CopyKeywordPointers(component, dest, cap);
			if (copied > 0) return copied;
		}
	} __except (EXCEPTION_EXECUTE_HANDLER) {
		return -1;
	}
	return copied;
}

// Purpose: copy recipe-filter keywords off a constructible object.
// Inputs: the recipe and a pointer buffer. Outputs: how many keyword forms were
//    copied, 0 when the list is empty, or -1 when the read faults or a pointer
//    is not a keyword. More than 64 is not trusted. These are the category
//    filters the recipe stores; a manufacturer keyword is kept only when its
//    editor id says so. Dependencies: none. Read only.
int CopyRecipeFilters(RE::BGSConstructibleObject* recipe, RE::BGSKeyword** dest, int cap)
{
	if (!recipe || !dest || cap <= 0) return 0;
	int copied = 0;
	__try {
		const auto n = recipe->recipeFilters.size();
		if (n == 0) return 0;
		if (n > 64) return -1;
		const int limit = n > static_cast<std::size_t>(cap) ? cap : static_cast<int>(n);
		for (int i = 0; i < limit; ++i) {
			auto* keyword = recipe->recipeFilters[static_cast<std::size_t>(i)];
			if (!keyword) continue;
			if (keyword->GetFormType() != RE::FormType::kKYWD) return -1;
			dest[copied++] = keyword;
		}
	} __except (EXCEPTION_EXECUTE_HANDLER) {
		return -1;
	}
	return copied;
}

// Purpose: the keywords on one generic base form.
// Inputs: the form and a local registry key used when the engine key is missing.
// Outputs: ModuleKeywords. A generic base form does not inherit BGSKeywordForm,
//    so As<BGSKeywordForm> is not a possible cast. The registry is tried first,
//    then the type string stored on the template, then a pointer walk.
// Dependencies: LookupKeywordComponent, KeywordsFromTemplateList, ScanObjectKeywords.
//    Read only.
ModuleKeywords ReadGenericKeywords(RE::TESForm* form, const RE::BSFixedString* localKey)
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
		const int copied = CopyKeywordPointers(component, out.kw, 8);
		if (copied > 0) {
			out.path = 1;
			out.count = copied;
			return out;
		}
		if (copied < 0) out.count = -1;
	}
	if (auto* tmpl = TemplateOf(form)) {
		auto* listed = static_cast<RE::BGSGenericBaseFormTemplate*>(tmpl);
		const int onModule = KeywordsFromTemplateList(form, listed, out.kw, 8);
		if (onModule > 0) {
			out.path = 4;
			out.ptr = 1;
			out.count = onModule;
			return out;
		}
		const int onTemplate = KeywordsFromTemplateList(tmpl, listed, out.kw, 8);
		if (onTemplate > 0) {
			out.path = 4;
			out.ptr = 1;
			out.count = onTemplate;
			return out;
		}
		const int scannedTemplate = ScanObjectKeywords(tmpl, static_cast<int>(sizeof(RE::BGSGenericBaseFormTemplate)), out.kw, 8);
		if (scannedTemplate > 0) {
			out.path = 3;
			out.ptr = 1;
			out.count = scannedTemplate;
			return out;
		}
	}
	const int scanned = ScanObjectKeywords(form, static_cast<int>(sizeof(RE::BGSGenericBaseForm)), out.kw, 8);
	if (scanned > 0) {
		out.path = 2;
		out.ptr = 1;
		out.count = scanned;
		return out;
	}
	return out;
}

// Purpose: the keywords for one part-list form.
// Inputs: the form and a local registry key. A constructible object is not skipped:
//    its created object is the module, and its recipe filters are keywords. A
//    generic base form is read directly. Any other type has no keyword list here.
// Outputs: ModuleKeywords. Dependencies: ReadGenericKeywords, CopyRecipeFilters.
//    Read only.
ModuleKeywords ReadModuleKeywords(RE::TESForm* form, const RE::BSFixedString* localKey)
{
	ModuleKeywords out{};
	if (!form) return out;
	if (form->GetFormType() == RE::FormType::kCOBJ) {
		auto* recipe = form->As<RE::BGSConstructibleObject>();
		if (!recipe) return out;
		RE::TESForm* created = nullptr;
		__try {
			created = recipe->createdObject;
		} __except (EXCEPTION_EXECUTE_HANDLER) {
			created = nullptr;
		}
		if (created && created != form && created->GetFormType() == RE::FormType::kGBFM) {
			out = ReadGenericKeywords(created, localKey);
			if (out.count > 0) return out;
		}
		const int filters = CopyRecipeFilters(recipe, out.kw, 8);
		if (filters > 0) {
			out.path = 5;
			out.ptr = 1;
			out.count = filters;
		}
		return out;
	}
	return ReadGenericKeywords(form, localKey);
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
	for (int i = 0; i < read.count && i < 8; ++i) {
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

// Purpose: build the read-only module index once per visit.
// Inputs: the game's loaded forms. The ship bench keyword is read by its published
//    form id, not by scanning editor ids. Each module's manufacturer is the
//    ShipModuleManufacturer keyword on that module's own keyword component, then
//    a recipe-filter keyword whose editor id names one, then the created object's
//    editor id. A part with none of those is counted and left unnamed; the movie
//    files it under Other. Form reads stay on the game thread. The job thread
//    does not touch forms.
// Outputs: a cached payload in g_index, and counts in result. False when no part
//    can be named. why is "arrays" when the keyword, recipe and module arrays are
//    all empty: that layout is stale on 1.16.244, and the part list then asks for
//    makers by the form ids it already has. The counts say what was seen.
// Dependencies: CommonLibSF. This function only reads. It never adds a keyword
//    and never changes a form list, so another mod's categories pass through.
bool BuildShipIndex(IndexResult* result)
{
	result->cats = 0;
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
	auto* list = listForm ? listForm->As<RE::BGSListForm>() : nullptr;

	std::vector<hsb::IndexCategory> cats;
	if (list) {
		const auto listed = list->arrayOfForms.size();
		cats.reserve(listed < hsb::kIndexCatCap ? listed : hsb::kIndexCatCap);
		for (std::uint32_t i = 0; i < listed && cats.size() < hsb::kIndexCatCap; ++i) {
			auto* form = list->arrayOfForms[i];
			if (!form || form->GetFormType() != RE::FormType::kKYWD) continue;
			char via = '-';
			auto editor = EditorIdOf(form, &via);
			if (editor.empty()) continue;
			hsb::IndexCategory cat;
			cat.formId = form->GetFormID();
			cat.editorId = std::move(editor);
			cat.name = hsb::CategoryLabel(cat.editorId);
			cat.count = 0;
			cats.push_back(std::move(cat));
		}
	}

	std::vector<RE::TESForm*> recipes(kCobjScanCap);
	const RecipeCopy copied = CopyConstructibleForms(recipes.data(), kCobjScanCap);
	recipes.resize(copied.count);
	result->scanCap = copied.capped;
	result->cobjCopied = static_cast<int>(copied.count);

	std::vector<hsb::IndexPart> parts;
	std::unordered_map<std::uint32_t, std::size_t> partAt;
	std::vector<std::string> makers;
	auto addPart = [&](std::uint32_t formId, const std::string& maker, std::uint32_t categoryId, bool overwrite) {
		if (formId == 0 || maker.empty()) return;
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

	RE::BSFixedString keywordKey(kKeywordComponent);
	struct ChildPart
	{
		std::uint32_t formId;
		std::string editor;
		std::string maker;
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
		std::string maker = created ? MakerFromModule(created, &keywordKey, result) : std::string();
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
						auto childMaker = MakerFromModule(child, &keywordKey, result);
						if (result->samplePartSeen == 0 && child->GetFormType() == RE::FormType::kGBFM && (onBench || !childMaker.empty())) {
							result->samplePartSeen = 1;
							result->samplePart = childEditor.empty() ? 0 : 1;
							result->samplePartVia = childVia;
							result->sampleWaitMaker = 1;
						}
						if (maker.empty() && !childMaker.empty()) maker = childMaker;
						children.push_back(ChildPart{ child->GetFormID(), std::move(childEditor), std::move(childMaker) });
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
		if (created) addPart(created->GetFormID(), maker, categoryId, true);
		for (const auto& child : children) {
			auto childMaker = child.maker;
			if (childMaker.empty()) childMaker = hsb::MakerOf(child.editor);
			if (childMaker.empty()) childMaker = maker;
			addPart(child.formId, childMaker, categoryId, true);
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
			const auto maker = MakerFromModule(form, &keywordKey, result);
			if (maker.empty()) {
				++result->unknown;
				continue;
			}
			addPart(form->GetFormID(), maker, 0, true);
		}
	}

	std::vector<hsb::IndexCategory> kept;
	kept.reserve(cats.size());
	for (auto& cat : cats) {
		if (cat.count > 0) kept.push_back(std::move(cat));
	}
	const std::string payload = hsb::FormatIndex(kept, parts);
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
	result->cats = static_cast<int>(kept.size());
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
//    The movie's ready call can arrive on the first open, before the job tick loads
//    Probe. Returning first leaves the once-per-open flag clear, so the existing ping
//    still logs the sample with that setting. Inputs: none. Outputs: the cats line and,
//    when Probe=1, the sample line. A failed read also sets the flag, so a visit does
//    not walk the forms again. Dependencies: BuildShipIndex, g_settingsRead, g_menuOpen.
void EnsureIndex()
{
	if (!g_settingsRead.load()) return;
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
			char why[160];
			if (code < 0) snprintf(why, sizeof(why), "fault");
			else snprintf(why, sizeof(why), "unavailable reason=%s kw=%d kwId=%d cobj=%d bench=%d comp=%d fault=%d gbfm=%d",
				result.why[0] ? result.why : "unknown", result.kwCopied, result.kwIds, result.cobjCopied,
				result.benchVia, result.compHits, result.compFault, result.gbfmCopied);
			Fact("index", why);
			if (code >= 0) LogIndexSample(result);
			return;
		}
		g_indexPending.store(true);
		char buf[280];
		snprintf(buf, sizeof(buf), "cats=%d parts=%d makers=%d unknown=%d scanCap=%d partsCap=%d childCap=%d nested=%d bench=%d kw=%d kwId=%d cobj=%d comp=%d fault=%d gbfm=%d",
			result.cats, result.parts, result.makers, result.unknown, result.scanCap, result.partsCap, result.childCap, result.nested,
			result.benchVia, result.kwCopied, result.kwIds, result.cobjCopied, result.compHits, result.compFault, result.gbfmCopied);
		Fact("index", buf);
		LogIndexSample(result);
	} catch (const std::exception& err) {
		DropIndex();
		NoteFault("index", err.what());
	} catch (...) {
		DropIndex();
		NoteFault("index", nullptr);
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
	if (g_movieGen.load() == kMovieGen) EnsureIndex();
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

// A short printable copy. The source is read by the caller inside __try.
void CopyVisible(char* dest, int cap, const char* src)
{
	if (!dest || cap <= 0) return;
	int n = 0;
	if (src) {
		for (; src[n] && n + 1 < cap && n < 40; ++n) {
			const unsigned char c = static_cast<unsigned char>(src[n]);
			if (c < 32 || c > 126) break;
			dest[n] = static_cast<char>(c);
		}
	}
	dest[n] = '\0';
}

// RTTI name from an x64 complete-object locator, or empty when the locator is absent.
// The vtable RVA is the address relative to the game image. Read only.
void NoteRtti(void* obj, char* name, int nameCap, unsigned* rva)
{
	if (name && nameCap > 0) name[0] = '\0';
	if (rva) *rva = 0;
	if (!obj) return;
	__try {
		const auto vt = *reinterpret_cast<std::uintptr_t*>(obj);
		const auto base = reinterpret_cast<std::uintptr_t>(GetModuleHandleW(nullptr));
		if (rva && vt > base && vt - base < 0x8000000u) *rva = static_cast<unsigned>(vt - base);
		if (!name || nameCap <= 0 || !LooksLikeCode(vt)) return;
		const auto col = *reinterpret_cast<std::uintptr_t*>(vt - sizeof(void*));
		if (!col) return;
		const auto signature = *reinterpret_cast<const std::uint32_t*>(col);
		if (signature != 1) return;
		const auto tdRva = *reinterpret_cast<const std::uint32_t*>(col + 12);
		const char* raw = reinterpret_cast<const char*>(base + tdRva + 0x10);
		if (raw[0] == '.' && raw[1] == '?' && raw[2] == 'A' && raw[3] == 'V') raw += 4;
		int n = 0;
		for (; raw[n] && raw[n] != '@' && n + 1 < nameCap && n < 31; ++n) {
			const unsigned char c = static_cast<unsigned char>(raw[n]);
			if (c < 32 || c > 126) break;
			name[n] = static_cast<char>(c);
		}
		name[n] = '\0';
	} __except (EXCEPTION_EXECUTE_HANDLER) {
		if (name && nameCap > 0) name[0] = '\0';
	}
}

struct ProbeKw
{
	unsigned id;
	char editor[40];
};

struct ProbeComp
{
	unsigned rva;
	int present;
	int kwCount;
	char rtti[32];
	char typeName[40];
	ProbeKw kw[3];
};

struct ProbeForm
{
	unsigned id;
	unsigned type;
	unsigned templateId;
	unsigned createdId;
	unsigned createdType;
	unsigned omodId;
	int comps;
	int path;
	int ptr;
	int n;
	int fault;
	int shown;
	ProbeComp comp[8];
	ProbeComp inlineComp;
	int filterCount;
	ProbeKw filters[3];
};

constexpr int kProbeSamples = 3;
constexpr int kProbeComps = 8;

void NoteKeywordBits(RE::BGSKeyword* const* keywords, int count, ProbeKw* dest, int cap)
{
	if (!dest || cap <= 0) return;
	const int limit = count < cap ? count : cap;
	for (int i = 0; i < limit; ++i) {
		dest[i].id = 0;
		dest[i].editor[0] = '\0';
		if (!keywords || !keywords[i]) continue;
		__try {
			dest[i].id = keywords[i]->GetFormID();
			const char* text = keywords[i]->GetFormEditorID();
			if (!text || !text[0]) text = keywords[i]->formEditorID.c_str();
			CopyVisible(dest[i].editor, static_cast<int>(sizeof(dest[i].editor)), text);
		} __except (EXCEPTION_EXECUTE_HANDLER) {
			dest[i].editor[0] = '\0';
		}
	}
}

// One component object: vtable RVA, RTTI name, component-type string, and the
// first keywords when the object is a keyword form. A fault leaves the slot empty.
void NoteComponentObject(void* obj, ProbeComp* bit)
{
	if (!obj || !bit) return;
	bit->present = 1;
	NoteRtti(obj, bit->rtti, static_cast<int>(sizeof(bit->rtti)), &bit->rva);
	__try {
		using getter_t = const RE::BSFixedString& (*)(const void*);
		auto* slots = *reinterpret_cast<getter_t**>(obj);
		if (slots && LooksLikeCode(reinterpret_cast<std::uintptr_t>(slots[1]))) {
			const char* text = slots[1](obj).c_str();
			CopyVisible(bit->typeName, static_cast<int>(sizeof(bit->typeName)), text);
		}
		const auto primary = RE::BGSKeywordForm::VTABLE[0].address();
		const auto vt = *reinterpret_cast<std::uintptr_t*>(obj);
		if (vt == primary || SameText(bit->typeName, kKeywordComponent)) {
			RE::BGSKeyword* keywords[3]{};
			bit->kwCount = CopyKeywordPointers(static_cast<RE::BGSKeywordForm*>(obj), keywords, 3);
			if (bit->kwCount > 0) NoteKeywordBits(keywords, bit->kwCount < 3 ? bit->kwCount : 3, bit->kw, 3);
		}
	} __except (EXCEPTION_EXECUTE_HANDLER) {
		bit->kwCount = -1;
	}
}

// The template's component-name array, then one registry lookup per name.
// comps is the array size, -1 when that read faults, and -2 when this form
// type has no such array. At most 8 names are described.
void ListTemplateComponents(RE::TESForm* owner, RE::BGSGenericBaseFormTemplate* tmpl, ProbeForm* bit)
{
	if (!owner || !tmpl || !bit) return;
	const auto n = tmpl->components.size();
	if (n > 32 || (n > 0 && tmpl->components.data() == nullptr)) {
		bit->comps = -1;
		bit->fault = 1;
		return;
	}
	bit->comps = static_cast<int>(n);
	const int limit = n > static_cast<std::uint32_t>(kProbeComps) ? kProbeComps : static_cast<int>(n);
	bit->shown = limit;
	for (int i = 0; i < limit; ++i) {
		const RE::BSFixedString* key = &tmpl->components[static_cast<std::uint32_t>(i)];
		CopyVisible(bit->comp[i].typeName, static_cast<int>(sizeof(bit->comp[i].typeName)), key->c_str());
		void* obj = LookupComponent(owner, key);
		if (obj) NoteComponentObject(obj, &bit->comp[i]);
	}
}

// The inline mod-template component on a bound object, and one object mod when
// a pointer in its item list has the object-mod vtable. Read only.
void NoteInlineTemplate(RE::TESForm* form, ProbeForm* bit)
{
	if (!form || !bit || form->GetFormType() != RE::FormType::kGBFM) return;
	auto* bound = static_cast<RE::TESBoundObject*>(form);
	__try {
	NoteComponentObject(&bound->templateItems, &bit->inlineComp);
	const auto want = RE::BGSMod::Attachment::Mod::VTABLE[0].address();
	if (!want) return;
	const auto n = bound->templateItems.items.size();
	if (n == 0 || n > 16 || bound->templateItems.items.data() == nullptr) return;
	for (std::uint32_t i = 0; i < n && bit->omodId == 0; ++i) {
		auto* item = bound->templateItems.items[i];
		if (!item) continue;
		auto* raw = reinterpret_cast<unsigned char*>(item);
		for (int off = 0; off + static_cast<int>(sizeof(void*)) <= 0x40; off += 8) {
			void* pointed = *reinterpret_cast<void**>(raw + off);
			if (!pointed) continue;
			const auto vt = *reinterpret_cast<std::uintptr_t*>(pointed);
			if (vt != want) continue;
			auto* mod = static_cast<RE::TESForm*>(pointed);
			if (mod->GetFormType() != RE::FormType::kOMOD) continue;
			bit->omodId = mod->GetFormID();
			break;
		}
	}
	} __except (EXCEPTION_EXECUTE_HANDLER) {
	}
}

void FillProbeForm(RE::TESForm* form, ProbeForm* bit)
{
	if (!form || !bit) return;
	__try {
		bit->id = form->GetFormID();
		bit->type = static_cast<unsigned>(form->GetFormType());
		if (bit->type == static_cast<unsigned>(RE::FormType::kGBFM)) {
			auto* part = form->As<RE::BGSGenericBaseForm>();
			auto* tmpl = part ? part->genericBaseFormTemplate : nullptr;
			if (tmpl && tmpl->GetFormType() == RE::FormType::kGBFT) {
				bit->templateId = tmpl->GetFormID();
				ListTemplateComponents(form, static_cast<RE::BGSGenericBaseFormTemplate*>(tmpl), bit);
			} else {
				bit->comps = -2;
			}
			NoteInlineTemplate(form, bit);
		} else if (bit->type == static_cast<unsigned>(RE::FormType::kGBFT)) {
			ListTemplateComponents(form, static_cast<RE::BGSGenericBaseFormTemplate*>(form), bit);
		} else if (bit->type == static_cast<unsigned>(RE::FormType::kCOBJ)) {
			auto* recipe = form->As<RE::BGSConstructibleObject>();
			if (recipe) {
				auto* created = recipe->createdObject;
				if (created) {
					bit->createdId = created->GetFormID();
					bit->createdType = static_cast<unsigned>(created->GetFormType());
				}
				RE::BGSKeyword* filters[3]{};
				bit->filterCount = CopyRecipeFilters(recipe, filters, 3);
				if (bit->filterCount > 0) NoteKeywordBits(filters, bit->filterCount < 3 ? bit->filterCount : 3, bit->filters, 3);
			}
			bit->comps = -2;
		} else {
			bit->comps = -2;
		}
	} __except (EXCEPTION_EXECUTE_HANDLER) {
		bit->fault = 1;
		if (bit->comps == 0) bit->comps = -1;
	}
}

void AppendKw(char* dest, int cap, const ProbeKw& kw)
{
	char piece[64];
	snprintf(piece, sizeof(piece), "%08X:%s", kw.id, kw.editor[0] ? kw.editor : "-");
	const int have = static_cast<int>(std::char_traits<char>::length(dest));
	if (have + 1 >= cap) return;
	if (have > 0) {
		dest[have] = ',';
		dest[have + 1] = '\0';
	}
	const int at = static_cast<int>(std::char_traits<char>::length(dest));
	snprintf(dest + at, static_cast<std::size_t>(cap - at), "%s", piece);
}

void EmitProbeForm(const char* via, const ProbeForm& bit, const ModuleKeywords& read)
{
	char first[48] = {};
	char second[48] = {};
	char third[48] = {};
	CopyProbeId(first, sizeof(first), read.count > 0 ? read.kw[0] : nullptr);
	CopyProbeId(second, sizeof(second), read.count > 1 ? read.kw[1] : nullptr);
	CopyProbeId(third, sizeof(third), read.count > 2 ? read.kw[2] : nullptr);
	char line[480];
	snprintf(line, sizeof(line),
		"compdump id=%u via=%s type=%u slot=6 comps=%d path=%d ptr=%d n=%d fault=%d tmpl=%u created=%u createdType=%u omod=%u a=%s b=%s c=%s",
		bit.id, via ? via : "form", bit.type, bit.comps, read.path, read.ptr, read.count, bit.fault,
		bit.templateId, bit.createdId, bit.createdType, bit.omodId,
		first[0] ? first : "-", second[0] ? second : "-", third[0] ? third : "-");
	Fact("index", line);
	for (int i = 0; i < bit.shown && i < kProbeComps; ++i) {
		const ProbeComp& comp = bit.comp[i];
		char kws[160] = {};
		if (comp.kwCount > 0) {
			const int limit = comp.kwCount < 3 ? comp.kwCount : 3;
			for (int k = 0; k < limit; ++k) AppendKw(kws, static_cast<int>(sizeof(kws)), comp.kw[k]);
		}
		snprintf(line, sizeof(line),
			"compdump id=%u via=%s i=%d name=%s rva=%X rtti=%s present=%d kw=%d kws=%s",
			bit.id, via ? via : "form", i, comp.typeName[0] ? comp.typeName : "-", comp.rva,
			comp.rtti[0] ? comp.rtti : "-", comp.present, comp.kwCount, kws[0] ? kws : "-");
		Fact("index", line);
	}
	if (bit.inlineComp.present) {
		snprintf(line, sizeof(line),
			"compdump id=%u via=%s i=inline name=%s rva=%X rtti=%s present=1 kw=%d",
			bit.id, via ? via : "form", bit.inlineComp.typeName[0] ? bit.inlineComp.typeName : "-",
			bit.inlineComp.rva, bit.inlineComp.rtti[0] ? bit.inlineComp.rtti : "-", bit.inlineComp.kwCount);
		Fact("index", line);
	}
	if (bit.filterCount != 0) {
		char kws[160] = {};
		if (bit.filterCount > 0) {
			const int limit = bit.filterCount < 3 ? bit.filterCount : 3;
			for (int k = 0; k < limit; ++k) AppendKw(kws, static_cast<int>(sizeof(kws)), bit.filters[k]);
		}
		snprintf(line, sizeof(line), "compdump id=%u via=%s filters=%d kws=%s",
			bit.id, via ? via : "form", bit.filterCount, kws[0] ? kws : "-");
		Fact("index", line);
	}
}

// Purpose: one Probe=1 dump of the first part list, at most three forms.
// Inputs: the ids the list already asked for. Outputs: compdump lines. Each form
//    logs its type, the template component-name count, and each name's registry
//    result (vtable RVA or RTTI, the component-type string, and the first keywords).
//    The template, the recipe's created object, and one object mod are dumped the
//    same way when the form reaches them. Probe=0 returns before any read.
//    Dependencies: FillProbeForm and ReadModuleKeywords. Read only. Once per visit.
void ProbeListedForms(const std::vector<std::uint32_t>& ids, const RE::BSFixedString* key)
{
	if (!g_probeDebug.load()) return;
	if (g_compProbed.exchange(1) != 0) return;
	const int samples = static_cast<int>(ids.size()) < kProbeSamples ? static_cast<int>(ids.size()) : kProbeSamples;
	for (int i = 0; i < samples; ++i) {
		const FormRead read = ReadForm(ids[static_cast<std::size_t>(i)]);
		ProbeForm bit{};
		bit.id = ids[static_cast<std::size_t>(i)];
		bit.comps = -2;
		if (read.fault || !read.form) {
			bit.fault = 1;
			ModuleKeywords none{};
			EmitProbeForm("form", bit, none);
			continue;
		}
		FillProbeForm(read.form, &bit);
		const ModuleKeywords keywords = ReadModuleKeywords(read.form, key);
		EmitProbeForm("form", bit, keywords);
		if (bit.templateId != 0) {
			const FormRead tmpl = ReadForm(bit.templateId);
			if (tmpl.form) {
				ProbeForm child{};
				FillProbeForm(tmpl.form, &child);
				EmitProbeForm("template", child, ReadModuleKeywords(tmpl.form, key));
			}
		}
		if (bit.createdId != 0) {
			const FormRead created = ReadForm(bit.createdId);
			if (created.form) {
				ProbeForm child{};
				FillProbeForm(created.form, &child);
				const ModuleKeywords createdRead = ReadModuleKeywords(created.form, key);
				EmitProbeForm("created", child, createdRead);
				if (child.templateId != 0) {
					const FormRead tmpl = ReadForm(child.templateId);
					if (tmpl.form) {
						ProbeForm grand{};
						FillProbeForm(tmpl.form, &grand);
						EmitProbeForm("template", grand, ReadModuleKeywords(tmpl.form, key));
					}
				}
			}
		}
		if (bit.omodId != 0) {
			const FormRead omod = ReadForm(bit.omodId);
			if (omod.form) {
				ProbeForm child{};
				FillProbeForm(omod.form, &child);
				EmitProbeForm("omod", child, ReadModuleKeywords(omod.form, key));
			}
		}
	}
}

// Purpose: name the modules whose form ids the part list already has.
// Inputs: decimal form ids, one per line, from the movie. At most 512 ids, and
//    only digits. Every list arrival calls this, including a later tab and a
//    list that grew to include variant rows. Outputs: "id<tab>maker" lines for
//    modules that have a ShipModuleManufacturer keyword. A module with none is
//    omitted and the movie files it under Other.
// Dependencies: LookupByID and ReadModuleKeywords. Read only. No file. This
//    does not call DriveMovie. The cache lasts one visit. Each call logs its
//    counts. The first module of a visit also logs how many keywords it has
//    and the first editor ids, so the read can be checked in game.
std::string ResolveMakers(const std::string& body)
{
	if (!g_menuOpen.load()) return {};
	constexpr std::size_t kMakerAskCap = 512;
	constexpr std::size_t kMakerBodyCap = 8192;
	const std::size_t limit = body.size() < kMakerBodyCap ? body.size() : kMakerBodyCap;
	std::vector<std::uint32_t> ids;
	ids.reserve(64);
	std::size_t at = 0;
	while (at < limit && ids.size() < kMakerAskCap) {
		while (at < limit && (body[at] == '\n' || body[at] == '\r' || body[at] == ' ')) ++at;
		if (at >= limit) break;
		if (body[at] < '0' || body[at] > '9') break;
		std::uint32_t id = 0;
		bool overflow = false;
		while (at < limit && body[at] >= '0' && body[at] <= '9') {
			const auto digit = static_cast<std::uint32_t>(body[at] - '0');
			if (id > (0xFFFFFFFFu - digit) / 10u) overflow = true;
			else id = id * 10u + digit;
			++at;
		}
		if (!overflow && id != 0) ids.push_back(id);
		while (at < limit && body[at] != '\n') ++at;
		if (at < limit && body[at] == '\n') ++at;
	}
	if (ids.empty()) return {};

	RE::BSFixedString keywordKey(kKeywordComponent);
	ProbeListedForms(ids, &keywordKey);
	std::string reply;
	reply.reserve(ids.size() * 24);
	int found = 0;
	int named = 0;
	int comp = 0;
	int fault = 0;
	int cachedCount = 0;
	char sample[48] = {};
	for (const auto id : ids) {
		if (!g_menuOpen.load()) break;
		std::string maker;
		bool cached = false;
		{
			std::lock_guard lock(g_indexMu);
			const auto have = g_makerCache.find(id);
			if (have != g_makerCache.end()) {
				maker = have->second;
				cached = true;
				++cachedCount;
			}
		}
		if (!cached) {
			const FormRead read = ReadForm(id);
			if (read.fault) {
				++fault;
				continue;
			}
			ModuleKeywords keywords{};
			if (read.form) {
				++found;
				keywords = ReadModuleKeywords(read.form, &keywordKey);
				if (keywords.count < 0) {
					++fault;
					continue;
				}
				if (keywords.count > 0) ++comp;
				maker = MakerFromKeywords(keywords);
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
			// A fault was not cached, so the next list can try that form again.
			// An empty name is cached: the keywords were read and none named a maker.
			std::lock_guard lock(g_indexMu);
			if (g_makerCache.size() < hsb::kIndexPartCap) g_makerCache.emplace(id, maker);
		}
		if (maker.empty()) continue;
		++named;
		if (sample[0] == '\0') CopySampleMaker(sample, sizeof(sample), maker);
		char idText[16];
		snprintf(idText, sizeof(idText), "%u", id);
		reply.append(idText);
		reply.push_back('\t');
		for (const char ch : maker) {
			if (ch == '\t' || ch == '\n' || ch == '\r') continue;
			reply.push_back(ch);
		}
		reply.push_back('\n');
	}
	char buf[180];
	snprintf(buf, sizeof(buf), "makers ids=%d found=%d named=%d comp=%d fault=%d cached=%d sample=%s",
		static_cast<int>(ids.size()), found, named, comp, fault, cachedCount, sample[0] ? sample : "-");
	Fact("index", buf);
	return reply;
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
			if (kind == "makers") {
				static std::string held;
				held = ResolveMakers(text);
				if (params.ret) *params.ret = held.c_str();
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
	if (menu->menuObj.Invoke("hsbWake", nullptr, nullptr, 0)) return;
	if ((g_invokeMiss.fetch_or(16u) & 16u) == 0) Fact("movie", "invoke failed hsbWake");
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

// Purpose: read the module index once per open even when hsbDll never attaches, so one
//    visit still logs the category counts and, with Probe=1, the editor-id sample.
// Inputs: none. Outputs: EnsureIndex's log lines, or nothing until the job has read the
//    player ini (the sample line needs that Probe flag) and the builder is open.
//    A later ping tries again. After a successful or failed read, g_indexBuilt stops
//    further reads for this visit. This is not a frame poll.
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
	//    counts are logged, the index is freed, and the debug HUD line posts when Probe=1.
	//    Other sinks always see the event.
	// Dependencies: ResetInput, ClearIndex, CountsNow, TryHudOnce, g_fileMu.
	RE::BSEventNotifyControl ProcessEvent(const RE::MenuOpenCloseEvent& event, RE::BSTEventSource<RE::MenuOpenCloseEvent>*) override
	{
		if (event.menuName == hsb::kMenuName) {
			if (!event.opening && g_movieGen.load() == kMovieGen) Fact("input", CountsNow());
			g_menuOpen.store(event.opening);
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
				g_needApply.store(true);
				Fact("F19", "builder opened");
				Fact("F37", GetModuleHandleA("HorizonUI.dll") ? "HorizonUI.dll is loaded" : "HorizonUI.dll is not loaded");
				LogCursor("open");
				TryInstallCallback();
				TryIndex();
			} else {
				Fact("F19", "builder closed");
				ClearIndex();
				if (g_probeDebug.load()) TryHudOnce("menu-close");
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
		const bool writes = verb == hsb::FileVerb::kProfileWrite || verb == hsb::FileVerb::kProfileBad || verb == hsb::FileVerb::kWrite;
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
	blob += "margin=" + hsb::SettingOr(ini, "Layout", "ScreenMargin", std::to_string(hsb::kMarginDefault)) + "\n";
	blob += std::string("conflict=") + (conflict ? "1" : "0") + "\n";
	blob += std::string("starfiles=") + (!conflict && StarUiFilesPresent(g_docsRoot) ? "1" : "0") + "\n";
	blob += std::string("keys=") + (hsb::SettingOr(ini, "Keys", "Arrange", "L") == "0" ? "0" : "1") + "\n";
	blob += "opacity=" + hsb::SettingOr(ini, "Style", "CardOpacity", "1.00") + "\n";
	blob += "scale=" + hsb::SettingOr(ini, "Layout", "UiScale", "1.00") + "\n";
	blob += "density=" + hsb::SettingOr(ini, "Layout", "Density", "compact") + "\n";
	blob += "bymaker=" + hsb::SettingOr(ini, "Layout", "GroupByMaker", "0") + "\n";
	blob += "remember=" + hsb::SettingOr(ini, "Layout", "RememberLayout", "1") + "\n";
	blob += "notice=" + hsb::SettingOr(ini, "Notices", "ShowConflictNotice", "1") + "\n";
	blob += "keyhide=" + hsb::SettingOr(ini, "Keys", "HideAll", "H") + "\n";
	blob += "keyfind=" + hsb::SettingOr(ini, "Keys", "Find", "/") + "\n";
	for (const auto& s : hsb::SectionSettings(ini, "Panels")) blob += "panel." + s.key + "=" + s.value + "\n";
	for (const auto& s : hsb::SectionSettings(ini, "Columns")) blob += "col." + s.key + "=" + s.value + "\n";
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

// Purpose: the permanent SFSE task, run on a BSJobs worker every tick. It flushes the log,
//    rebuilds the settings when a visit starts, merges a pending ini save and runs file jobs.
//    While the builder is open it keeps the window hook installed: a posted ping that never
//    reaches the hook makes the window thread confirm or reinstall it. After close it removes
//    the hook. Inputs: the flags the menu sink and the movie callback set. Outputs: none.
// Dependencies: FlushLog, BuildApply, WriteIniNow, RunFileJobs, RunOnWindowThread. The tick
//    makes no Scaleform call and opens no file itself (the logic test checks its body), and
//    a tick that starts while another still runs returns at once.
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
		if (g_needApply.exchange(false)) {
			BuildApply();
			// The window thread may now log the index sample. A failed documents lookup
			// leaves Probe off and still unblocks the one index read.
			g_settingsRead.store(true);
		}
		if (g_writeIni.exchange(false)) WriteIniNow();
		RunFileJobs();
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

bool Boot()
{
	g_pingMsg = RegisterWindowMessageW(L"HorizonShipBuilder.ProbePing");
	g_driveMsg = RegisterWindowMessageW(L"HorizonShipBuilder.Drive");
	PrepareLog();
	REX::INFO("HorizonShipBuilder {}", HSB_FILE_VERSION_STR);
	EnsureSink();
	if (!g_sinkReady.load()) Fact("F19", "UI singleton missing at load; sink retries on movie create");
	if (auto* menus = SFSE::GetMenuInterface()) menus->Register(&OnMenuMovie);
	if (auto* tasks = SFSE::GetTaskInterface()) {
		tasks->AddPermanentTask([] { JobTick(); });
		Fact("boot", "job flush armed");
	} else {
		Fact("boot", "no task interface");
	}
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
	SFSE::Init(a_sfse);
	return probe_impl::Boot();
}
