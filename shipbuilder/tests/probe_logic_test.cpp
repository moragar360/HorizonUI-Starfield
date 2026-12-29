// Purpose: host checks for Horizon Ship Builder 0.2 without the game. Part one runs the
//    plugin's pure rules (input, files, settings, log guard, face proof, number twins). Part two
//    pins the movie, the plugin, the splice notes, the README and the package to each other, so
//    a change on one side that the other side does not follow fails here.
// Inputs: the repo tree (HSB_REPO_ROOT, else this file's location).
// Outputs: one FAIL line per broken check; exit code 0 only when every check passes.
// Dependencies: shipbuilder/src headers; std::filesystem (this test only).
// Author: Moragar. Last modified: 2026-12-20.

#include "hsb_arrange.h"
#include "hsb_classfile.h"
#include "hsb_card.h"
#include "hsb_face.h"
#include "hsb_files.h"
#include "hsb_guard.h"
#include "hsb_index.h"
#include "hsb_makers.h"
#include "hsb_partcache.h"
#include "hsb_freeadd.h"
#include "hsb_input.h"
#include "hsb_profile.h"
#include "hsb_settings.h"
#include "hsb_version.h"

#include <array>
#include <algorithm>
#include <cctype>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <limits>
#include <map>
#include <set>
#include <sstream>
#include <string>
#include <vector>

namespace fs = std::filesystem;

static int g_fails = 0;
static int g_checks = 0;

static void Expect(bool ok, const std::string& text)
{
	++g_checks;
	if (ok) return;
	std::cerr << "FAIL: " << text << "\n";
	++g_fails;
}

// Path checks are string checks. The prefix is the process temp directory, so the fixture
// is not a real profile path.
static std::string DocsTail(char sep)
{
	std::string out = fs::temp_directory_path().string();
	if (out.empty() || (out.back() != '/' && out.back() != '\\')) out.push_back(sep);
	out += "My Games";
	out.push_back(sep);
	out += "Starfield";
	out.push_back(sep);
	return out;
}

static std::size_t CountOf(const std::string& text, const std::string& needle)
{
	std::size_t n = 0;
	for (std::size_t at = text.find(needle); at != std::string::npos; at = text.find(needle, at + needle.size())) ++n;
	return n;
}

static bool Has(const std::string& text, const std::string& needle)
{
	return text.find(needle) != std::string::npos;
}

// Text with every space, tab and line break removed, for a line whose spacing is the
// decompiler's or the editor's to choose.
static std::string Squeeze(const std::string& text)
{
	std::string out;
	out.reserve(text.size());
	for (const char c : text) {
		if (c != ' ' && c != '\t' && c != '\r' && c != '\n') out.push_back(c);
	}
	return out;
}

// One movie function, through its closing brace at member indent.
static std::string FunctionBody(const std::string& source, const std::string& name, const std::string& access = "private")
{
	const std::string head = access + " function " + name + "(";
	const std::size_t at = source.find(head);
	if (at == std::string::npos) return {};
	const std::string close = "\n      }\n";
	const std::size_t end = source.find(close, at + head.size());
	return source.substr(at, end == std::string::npos ? std::string::npos : end + close.size() - at);
}

// One plugin function, from its head through the first closing brace at column 0.
static std::string CppBody(const std::string& source, const std::string& head)
{
	const std::size_t at = source.find(head);
	if (at == std::string::npos) return {};
	const std::size_t end = source.find("\n}\n", at);
	return source.substr(at, end == std::string::npos ? std::string::npos : end + 3 - at);
}

// True when a body writes no bold or italic flag in any form (dot or bracket), which the
// label recipe must never do (a flag on a mapped face reads back as the fallback font).
static bool NoFlagWrites(const std::string& body)
{
	for(const char* bad : {".bold =", ".bold=", ".italic =", ".italic=", "[\"bold\"]", "[\"italic\"]", "['bold']", "['italic']"})
	{
		if(body.find(bad) != std::string::npos) { return false; }
	}
	return true;
}

// True when a label body never forces a black or empty color onto a format (v4: the labels
// drew black when the color reached the format only through the constructor).
static bool NoBlackInk(const std::string& body)
{
	for(const char* bad : {"color = 0;", "color = 0x0;", "color = 0x000000", "color = null", "color:uint = 0;", "color:uint = 0x000000;", "[\"color\"]", "['color']", "delete this.inks"})
	{
		if(body.find(bad) != std::string::npos) { return false; }
	}
	return true;
}

static bool InOrder(const std::string& text, const std::vector<std::string>& parts)
{
	std::size_t at = 0;
	for (const std::string& part : parts) {
		const std::size_t hit = text.find(part, at);
		if (hit == std::string::npos) return false;
		at = hit + part.size();
	}
	return true;
}

static std::string ReadFile(const fs::path& path)
{
	std::ifstream in(path, std::ios::binary);
	std::string loaded{ std::istreambuf_iterator<char>(in), std::istreambuf_iterator<char>() };
	// Pins are written with LF. A Windows checkout may store CR LF. Drop CR so a
	// pin matches the source either way. A loop avoids the C remove name.
	std::string kept;
	kept.reserve(loaded.size());
	for (char ch : loaded) {
		if (ch != '\r') kept.push_back(ch);
	}
	return kept;
}

static bool HasNul(const std::string& text)
{
	return text.find('\0') != std::string::npos;
}

// ---- log guard -------------------------------------------------------------------------

static void CheckGuard()
{
	const std::string docs = DocsTail('\\');
	const std::string docsSlash = DocsTail('/');
	Expect(hsb::ProbeMayAppend(docs + "SFSE\\Logs\\" + hsb::kProbeFile), "documents log is allowed");
	Expect(hsb::ProbeMayAppend(docsSlash + "SFSE/Logs/" + hsb::kProbeFile), "forward-slash log is allowed");
	Expect(!hsb::ProbeMayAppend(std::string("D:\\Steam\\steamapps\\common\\Starfield\\Data\\") + hsb::kProbeFile), "game data is refused");
	Expect(!hsb::ProbeMayAppend(docs + "Saves\\" + hsb::kProbeFile), "saves are refused");
	Expect(!hsb::ProbeMayAppend(docs + "SFSE\\Logs\\other.log"), "other names are refused");
	Expect(!hsb::ProbeMayAppend(docs + "SFSE\\Logs\\..\\" + hsb::kProbeFile), "dot-dot is refused");

	Expect(hsb::ShouldRestoreWndProc(reinterpret_cast<void*>(1), reinterpret_cast<void*>(1)), "restore when we still own the hook");
	Expect(!hsb::ShouldRestoreWndProc(reinterpret_cast<void*>(2), reinterpret_cast<void*>(1)), "leave a newer procedure");
	Expect(!hsb::ShouldRestoreWndProc(nullptr, reinterpret_cast<void*>(1)), "do not restore a null procedure");

	std::uint32_t id = 0;
	Expect(hsb::ParseFormLine("FORM 00000014", id) && id == 0x14u, "form line parses");
	Expect(hsb::ParseFormLine("FORM 0000abcd", id) && id == 0xABCDu, "form hex folds");
	Expect(!hsb::ParseFormLine("FORM 000000014", id), "nine digits are refused");
	Expect(!hsb::ParseFormLine("FORM note", id), "words are not form ids");
	Expect(hsb::NextFormSlot(0) == 1 && hsb::NextFormSlot(39) == 40 && hsb::NextFormSlot(40) == -1, "form lookups are capped at 40");
	Expect(hsb::ProbePollDue(1000, 0) && !hsb::ProbePollDue(100, 100), "first poll is due, the same stamp is not");
	Expect(hsb::ProbePollDue(1000, 1000 - hsb::kProbePollMs) && !hsb::ProbePollDue(1000, 999), "polls wait the modest interval");
	Expect(hsb::HookWasRipped(true, false) && !hsb::HookWasRipped(true, true) && !hsb::HookWasRipped(false, false), "a missed ping clears the hook");
	Expect(hsb::ChainIsLive(reinterpret_cast<const void*>(1)) && !hsb::ChainIsLive(nullptr), "an empty chain is not live");
	const std::string dirty = hsb::FactLine("F16", "line\r\nnext");
	Expect(!Has(dirty, "\n") && !Has(dirty, "\r"), "facts stay on one line");
	Expect(hsb::kMenuName == std::string("SpaceshipEditorMenu"), "menu name");
	Expect(hsb::kCrewMenuName == std::string("ShipCrewMenu"), "crew menu name");
	Expect(hsb::IsOverlayMenu("ShipCrewMenu") && !hsb::IsOverlayMenu("CursorMenu") && !hsb::IsOverlayMenu("HUDMenu") && !hsb::IsOverlayMenu("DialogueMenu"),
		"only ShipCrewMenu is an overlay; CursorMenu and the other helper menus are not");
	{
		hsb::OverlayWatch watch;
		hsb::HotArea cards = hsb::ParseHot("100,100,300,200");
		hsb::NoteOverlayEvent(watch, "SpaceshipEditorMenu", true);
		hsb::NoteOverlayEvent(watch, "CursorMenu", true);
		hsb::NoteOverlayEvent(watch, "SomeUnknownMenu", true);
		Expect(!watch.Open() && hsb::PressEaten(watch.Open(), cards, 150, 150),
			"CursorMenu and an unknown menu opening after the editor leave Ship Builder presses eaten");
		const hsb::OverlayNote crewOn = hsb::NoteOverlayEvent(watch, "ShipCrewMenu", true);
		Expect(watch.Open() && crewOn.log && crewOn.opening && crewOn.count == 1 && !hsb::PressEaten(watch.Open(), cards, 150, 150),
			"ShipCrewMenu opening sets the overlay flag and the hangar press is not eaten");
		const hsb::OverlayNote crewOff = hsb::NoteOverlayEvent(watch, "ShipCrewMenu", false);
		Expect(!watch.Open() && crewOff.log && !crewOff.opening && crewOff.count == 0 && hsb::PressEaten(watch.Open(), cards, 150, 150),
			"ShipCrewMenu closing clears the overlay flag and the hangar press is eaten again");
		// The in-game order: editor open, the cursor query, closeEvent opening=1, then the helper menu.
		hsb::OverlayWatch logged;
		hsb::NoteOverlayEvent(logged, "SpaceshipEditorMenu", true);
		hsb::NoteOverlayEvent(logged, "CursorMenu", true);
		Expect(!logged.Open() && hsb::PressEaten(logged.Open(), cards, 150, 150),
			"the logged open sequence leaves Ship Builder input working");
	}

	const std::string iniPath = docs + "Data\\Interface\\HorizonUI\\shipbuilder\\HorizonShipBuilder.user.ini";
	Expect(hsb::IniMayWrite(iniPath), "the user ini path is allowed");
	Expect(!hsb::IniMayWrite(std::string("D:\\Steam\\steamapps\\common\\Starfield\\Data\\Interface\\HorizonUI\\shipbuilder\\") + "HorizonShipBuilder.user.ini"),
		"the game folder ini is refused");
	Expect(!hsb::IniMayWrite(docs + "Data\\Interface\\HorizonUI\\shipbuilder\\other.ini"), "another ini name is refused");
}

// ---- face proof and text size twins -----------------------------------------------------

static void CheckFace()
{
	const hsb::FaceMeasure boxes{96, 96, 24};
	const hsb::FaceMeasure grotesk{152, 43, 24};
	const hsb::FaceMeasure none{};
	Expect(!hsb::FaceProven(boxes, none), "box glyphs with one advance are not a face");
	Expect(hsb::FaceProven(grotesk, boxes), "proportional letters prove a face");
	Expect(!hsb::FaceProven(grotesk, grotesk), "a face that measures like a missing name is not proven");
	Expect(!hsb::FaceProven(none, boxes), "an empty measure is not proven");
	Expect(!hsb::FaceProven({std::numeric_limits<float>::quiet_NaN(), 43, 24}, boxes), "a bad measure is not proven");
	Expect(!hsb::FaceProven({152, 43, 3}, boxes), "a field with no height is not proven");
	Expect(!hsb::FaceProven({60, 40, 24}, boxes), "a narrow W is not proven");

	hsb::FaceCandidate order[7] = {
		{boxes, hsb::FaceKind::Embed, true, 1, 0},
		{grotesk, hsb::FaceKind::Embed, true, 1, 0},
		{{148, 40, 24}, hsb::FaceKind::Embed, true, 0, 0},
		{{}, hsb::FaceKind::Native, false, 0, 0},
		{grotesk, hsb::FaceKind::Device, true, 0, 0},
		{grotesk, hsb::FaceKind::Device, true, 0, 0},
		{grotesk, hsb::FaceKind::Device, true, 0, 0},
	};
	Expect(hsb::PickFace(order, 7, boxes, boxes) == 0, "hasGlyphs picks an embedded face even when W and i share an advance");
	order[0].glyphs = 0;
	order[1].glyphs = 0;
	Expect(hsb::PickFace(order, 7, boxes, boxes) == 4, "device text is tried only after embedded faces lack the probe glyphs");
	order[3] = {boxes, hsb::FaceKind::Native, true, 0, 1};
	Expect(hsb::PickFace(order, 7, boxes, boxes) == 4, "a native face with missing glyphs is refused even when it has ink");
	order[3].glyphs = -1;
	Expect(hsb::PickFace(order, 7, boxes, boxes) == 3, "an unlisted native face with real ink is kept");
	order[3].draw = 0;
	Expect(hsb::PickFace(order, 7, boxes, boxes) == 4, "an unlisted native face with no ink is skipped");
	order[3].draw = -1;
	Expect(hsb::PickFace(order, 7, boxes, boxes) == 4, "a zero-size native field is not ink");
	order[3].draw = -2;
	Expect(hsb::PickFace(order, 7, boxes, boxes) == 4, "a native sample that throws is not ink");
	order[3].glyphs = 1;
	order[3].draw = 0;
	Expect(hsb::PickFace(order, 7, boxes, boxes) == 3, "a native face that covers the probe is kept without ink");
	order[3].draw = -2;
	Expect(hsb::PickFace(order, 7, boxes, boxes) == 3, "a native face that covers the probe is kept when the sample throws");
	order[3].glyphs = 0;
	order[3].draw = 1;
	for (auto& c : order) c.measure = boxes;
	Expect(hsb::PickFace(order, 7, boxes, boxes) == -1, "no proof leaves the default text path");
	Expect(hsb::PickFace(nullptr, 7, boxes, boxes) == -1, "no list is no proof");

	Expect(hsb::TextPx(13, false) == 13 && hsb::TextPx(13, true) == 16, "body text is 13 px, 16 px in the large movie");
	Expect(hsb::TextPx(12, false) == 13 && hsb::TextPx(12, true) == 15, "captions asked at 12 px draw at 13 px, 15 px in the large movie");
	Expect(hsb::TextPx(10, false) == 13 && hsb::TextPx(10, true) == 15, "nothing drops below 13 px");
	Expect(hsb::TextPx(14, true) == 17 && hsb::TextPx(21, false) == 21, "larger text scales by 1.2 with Math.round");
}

// ---- number, chip and anchor twins -------------------------------------------------------

static void CheckNumbers()
{
	Expect(hsb::FormatNumber(13, 2) == "13", "a whole stat has no decimals");
	Expect(hsb::FormatNumber(0.5, 2) == "0.5", "a half keeps one place");
	Expect(hsb::FormatNumber(1.23456, 2) == "1.23", "two places are kept");
	Expect(hsb::FormatNumber(2.675, 2) == "2.67", "the game cuts and does not round");
	Expect(hsb::FormatNumber(0.1 + 0.2, 2) == "0.30", "float noise is cut away");
	Expect(hsb::FormatNumber(-0.75, 2) == "-0.75", "a negative keeps its sign");
	Expect(hsb::FormatNumber(1560) == "1560", "the value has no group marks, as on the game card");
	Expect(hsb::FormatNumber(12.9) == "12", "no places cuts to the whole number");
	Expect(hsb::FormatNumber(std::numeric_limits<double>::quiet_NaN()) == "NaN", "a bad number reads as the game would show it");
	Expect(hsb::CardNumberText(true, 10) == "10" && hsb::CardNumberText(false, 10).empty(), "a missing cost or mass stays blank");
	Expect(hsb::NumberText(1.1920928955078125e-07) == "1.1920928955078125e-7" && hsb::NumberText(1e-7) == "1e-7",
		"toString writes an exponent below 1e-6");
	Expect(hsb::NumberText(0.000001) == "0.000001" && hsb::NumberText(1.5e-6) == "0.0000015", "toString keeps 1e-6 in plain digits");
	Expect(hsb::NumberText(1e21) == "1e+21" && hsb::NumberText(123456789012345680000.0) == "123456789012345680000",
		"toString writes an exponent from 1e21 up");
	Expect(hsb::NumberText(1152921504606846976.0) == "1152921504606847000" && hsb::NumberText(-0.0) == "0" && hsb::NumberText(-2.5) == "-2.5",
		"toString keeps the shortest digits");
	Expect(hsb::FormatNumber(1.1920928955078125e-07, 2) == "1.19", "a tiny stat is cut as the game card cuts it");
	Expect(hsb::FormatNumber(1e-7, 2) == "1e-7" && hsb::FormatNumber(1e21) == "1e+21", "text without a point is kept as the game keeps it");
	Expect(hsb::ChipNumber(1.1920928955078125e-07, 2) == "0" && hsb::ChipNumber(5e-9 * 100, 0) == "0", "chip float noise reads 0");
	Expect(hsb::ChipNumber(0.1 + 0.2, 2) == "0.3" && hsb::ChipNumber(0.336, 2) == "0.33" && hsb::ChipNumber(6, 2) == "6",
		"a chip cuts to the value's places and drops trailing zeros");
	Expect(hsb::ChipNumber(0.07 * 100, 0) == "7" && hsb::ChipNumber(0.29 * 100, 0) == "29", "a percent chip reads a whole percent");
	Expect(hsb::ChipNumber(1.5e21, 2) == "1.5e+21" && hsb::ChipNumber(std::numeric_limits<double>::infinity(), 2) == "Infinity",
		"a chip keeps toFixed's exponent text whole");

	const hsb::CardStat hab[] = {{"$HULL", 5, 0, false}, {"$PASSENGER_SLOTS", 0, 0, false}, {"$CREW_STATIONS", 6, 6, false}};
	Expect(hsb::StatValueText(hab[0]) == "5" && hsb::StatValueText(hab[1]) == "0" && hsb::StatValueText(hab[2]) == "6", "hab stats read as the game card");
	Expect(hsb::DiffChipText(hab[0]).empty() && hsb::DiffChipText(hab[2]) == "+6", "only a changed hab stat gets a chip");
	Expect(hsb::ToneOf(hab[2].diff) == hsb::DiffTone::Higher, "a higher stat uses the higher tone");
	const hsb::CardStat weapon[] = {{"$HULL_DMG", 13, 0, false}, {"$MAX_POWER", 4, 1, false}, {"Hull", 1, -2, false}, {"$FIRE_RATE", 0.83333, -0.25, false}};
	Expect(hsb::StatValueText(weapon[0]) == "13" && hsb::StatValueText(weapon[3]) == "0.83", "weapon stats read as the game card");
	Expect(hsb::DiffChipText(weapon[1]) == "+1" && hsb::DiffChipText(weapon[2]) == "-2" && hsb::DiffChipText(weapon[3]) == "-0.25",
		"weapon diffs keep the value's places");
	Expect(hsb::ToneOf(weapon[2].diff) == hsb::DiffTone::Lower, "a lower stat uses the lower tone");
	const hsb::CardStat reactor[] = {{"$CLASS", 66, 1, false}, {"$REPAIR", 0.125, 0.05, true}, {"$SHIELD_REGEN", 0.07, 0, true}};
	Expect(hsb::StatValueText(reactor[0]) == "B" && hsb::DiffChipText(reactor[0]) == "+", "the class stat is a letter and its chip a sign");
	Expect(hsb::StatValueText(reactor[1]) == "12%" && hsb::DiffChipText(reactor[1]) == "+5%", "a percent stat is cut to a whole percent");
	Expect(hsb::StatValueText(reactor[2]) == "7%", "a percent with float noise reads as a whole percent");
	Expect(hsb::CharCodeText(77) == "M" && hsb::CharCodeText(65.9) == "A", "class letters come from the char code");
	Expect(hsb::ToneOf(std::numeric_limits<double>::quiet_NaN()) == hsb::DiffTone::Same && hsb::ToneOf(-0.0) == hsb::DiffTone::Same,
		"a missing diff is the default frame");
	Expect(hsb::DiffChipText({"$HULL", 5, 1.1920928955078125e-07, false}).empty() && hsb::DiffChipText({"$REPAIR", 0.125, 5e-9, true}).empty(),
		"float noise in a diff gets no chip");
	Expect(hsb::DiffChipText({"$MASS_LIMIT", 1, -0.004, false}).empty(), "a diff below two places gets no chip");
	Expect(hsb::DiffChipText({"$HULL", 5, 0.1 + 0.2, false}) == "+0.3", "a chip has no float tail");
	Expect(hsb::ShortChip("+1234.56") == "+1234" && hsb::ShortChip("+9.5") == "+9", "a chip too wide drops its places");
	Expect(hsb::ShortChip("-0.25") == "-" && hsb::ShortChip("+12345%") == "+" && hsb::ShortChip("+Infinity") == "+" && hsb::ShortChip("+1.5e+21") == "+",
		"a short chip never reads as no change or a wrong number");
	Expect(hsb::CardStatRows(11) == 10 && hsb::CardStatRows(-1) == 0 && hsb::CardSkillRows(3) == 2, "the card shows up to ten stats and two skills");
	Expect(hsb::Substitute("Rank {0}", {"2"}) == "Rank 2" && hsb::Substitute("$(Rank #)", {"2"}) == "$(Rank #)", "substitutions follow DoSubstitutions");

	// Anchors round-trip at 1080p and on a wide screen.
	const int margin = hsb::kMarginDefault;
	Expect(hsb::StoreAnchor(true, 34, 350, 0, 1920, margin) == "L0" && hsb::ResolveAnchor(true, "L0", 0, 350, 0, 1920, margin) == 34,
		"a panel at the left margin stores L0");
	Expect(hsb::StoreAnchor(true, 785, 350, 0, 1920, margin) == "C0" && hsb::ResolveAnchor(true, "C0", 0, 350, 0, 1920, margin) == 785,
		"a centered panel stores C0");
	Expect(hsb::StoreAnchor(true, 1386, 500, 0, 1920, margin) == "R0" && hsb::ResolveAnchor(true, "R0", 0, 500, 0, 1920, margin) == 1386,
		"a panel at the right margin stores R0");
	Expect(hsb::StoreAnchor(false, 900, 96, 0, 1080, margin) == "B50" && hsb::ResolveAnchor(false, "B50", 0, 96, 0, 1080, margin) == 900,
		"a footer stores its distance from the bottom");
	Expect(hsb::ResolveAnchor(true, "-1", 77, 350, 0, 1920, margin) == 77 && hsb::ResolveAnchor(true, "Q5", 77, 350, 0, 1920, margin) == 77 &&
		hsb::ResolveAnchor(true, "Lx", 77, 350, 0, 1920, margin) == 77, "a default or unreadable anchor keeps the current spot");
	for (int x : {0, 120, 700, 1200, 2100}) {
		const std::string a = hsb::StoreAnchor(true, x, 420, 0, 2560, margin);
		Expect(hsb::ResolveAnchor(true, a, -999, 420, 0, 2560, margin) == x, "a wide-screen anchor round-trips at x=" + std::to_string(x));
	}
}

// ---- window input rules (hsb_input.h) -------------------------------------------------------

static void CheckInput()
{
	hsb::HotArea area = hsb::ParseHot("all");
	Expect(area.all && hsb::HotContains(area, -5000, 9000), "HOT all swallows everywhere");
	area = hsb::ParseHot("none");
	Expect(!area.all && area.rects.empty() && !hsb::HotContains(area, 10, 10), "HOT none swallows nothing");
	Expect(hsb::ParseHot("").rects.empty(), "an empty HOT body swallows nothing");
	area = hsb::ParseHot("10,20,300,400;5,5,0,10;1,2,3;a,b,c,d;-5,-6,7,8;1,2,30000,4;");
	Expect(area.rects.size() == 2 && area.rects[1].x == -5 && area.rects[1].y == -6, "bad rectangles are skipped and good ones kept");
	Expect(hsb::HotContains(area, 10, 20) && hsb::HotContains(area, 309, 419), "a rectangle includes its top-left and last pixel");
	Expect(!hsb::HotContains(area, 310, 20) && !hsb::HotContains(area, 9, 20) && !hsb::HotContains(area, 10, 420), "a rectangle excludes its far edges");
	{
		std::string many;
		for (int i = 0; i < 40; ++i) many += (i ? ";" : "") + std::to_string(i * 10) + ",0,5,5";
		Expect(static_cast<int>(hsb::ParseHot(many).rects.size()) == hsb::kMaxHotRects, "at most 32 rectangles are kept");
	}

	int sx = 0;
	int sy = 0;
	hsb::ClientToStage(1280, 720, 2560, 1440, hsb::StageView{}, sx, sy);
	Expect(sx == 960 && sy == 540, "1440p client maps to the 1080p stage");
	hsb::ClientToStage(2559, 1439, 2560, 1440, hsb::StageView{}, sx, sy);
	Expect(sx == 1919 && sy == 1079, "the last client pixel maps inside the stage");
	// Robert's 2560x1440 window onto the 1920x1080 Scaleform stage: panel corners stay
	// on the same stage pixels a 1080p window would feed, so hover and Settings hit
	// the control under the cursor.
	hsb::ClientToStage(0, 0, 2560, 1440, hsb::StageView{}, sx, sy);
	Expect(sx == 0 && sy == 0, "1440p top-left maps to the stage origin");
	hsb::ClientToStage(1785, 49, 2560, 1440, hsb::StageView{}, sx, sy);
	Expect(sx == 1338 && sy == 36, "1440p maps the parts-window corner onto the 1080p stage");
	hsb::ClientToStage(1920, 1080, 2560, 1440, hsb::StageView{}, sx, sy);
	Expect(sx == 1440 && sy == 810, "a 1080p stage point on a 1440p client is not treated as stage units");
	hsb::ClientToStage(960, 540, 1920, 1080, hsb::StageView{}, sx, sy);
	Expect(sx == 960 && sy == 540, "1080p client maps 1:1 onto the 1080p stage");
	hsb::ClientToStage(0, 0, 3440, 1440, hsb::StageView{-330, 0, 2580, 1080}, sx, sy);
	Expect(sx == -330 && sy == 0, "a wide view starts left of the stage");
	hsb::ClientToStage(5, 5, 0, 0, hsb::StageView{}, sx, sy);
	Expect(sx == 9600 && sy == 5400, "a zero client size does not divide by zero");

	hsb::InputState prev;
	hsb::InputState s = hsb::ParseState("STATE capture=1 text=0 arrange=0 stage=2560x1440 view=0,0,1920,1080 keys=1 hide=72 find=47", prev);
	Expect(s.capture && !s.text && !s.arrange && s.arrangeKey && s.hideChar == 72 && s.findChar == 47, "STATE flags and keys parse");
	Expect(s.assignChar == 0 && hsb::ParseState("STATE capture=0 hide=72 find=47 assign=78 wheel=1", s).assignChar == 78 &&
			hsb::ParseState("STATE capture=0 assign=0", hsb::ParseState("STATE assign=78", s)).assignChar == 0 && hsb::ParseState("STATE assign=400", s).assignChar == 0,
		"the assign key is off until the movie names it, follows each STATE line, and a bad code is off");
	Expect(s.stageW == 2560 && s.stageH == 1440 && s.view.w == 1920 && s.view.h == 1080, "STATE stage and view parse");
	hsb::InputState t = hsb::ParseState("STATE text=1 hide=999 find=x view=0,0,50,50", s);
	Expect(t.capture && t.text && t.hideChar == 0 && t.findChar == 47 && t.view.w == 1920, "a missing or bad field keeps or clears safely");
	Expect(!hsb::ParseState("STATE keys=0", s).arrangeKey, "keys=0 turns Ctrl+L off");
	// The wheel over the movie's boxes: Horizon's in the builder, the game's over the hangar
	// page's cards, which take presses only (STATE wheel=0).
	Expect(prev.wheel && s.wheel && !hsb::ParseState("STATE capture=0 wheel=0", s).wheel && hsb::ParseState("STATE capture=0 wheel=1", hsb::ParseState("STATE wheel=0", s)).wheel &&
			!hsb::ParseState("STATE capture=0", hsb::ParseState("STATE wheel=0", s)).wheel && hsb::ParseState("STATE wheel=x", s).wheel,
		"STATE wheel= says whether the wheel over a box is Horizon's; a line without it keeps the last answer, and the first answer is yes");
	{
		const hsb::HotArea cards = hsb::ParseHot("100,100,300,200;900,100,300,600");
		hsb::HotArea whole;
		whole.all = true;
		hsb::InputState builder;
		const hsb::InputState hangar = hsb::ParseState("STATE capture=0 wheel=0", builder);
		Expect(hsb::WheelInside(builder, cards, 150, 150) && !hsb::WheelInside(builder, cards, 500, 150), "in the builder the wheel over a panel is Horizon's and over the ship the game's");
		Expect(!hsb::WheelInside(hangar, cards, 150, 150) && !hsb::WheelInside(hangar, cards, 950, 400) && !hsb::WheelInside(hangar, cards, 500, 150),
			"on the hangar page the wheel is the game's, over a card and beside it");
		Expect(hsb::HotContains(cards, 150, 150) && hsb::PointerEdge(true, false, false, hsb::HotContains(cards, 150, 150), false).eat &&
				!hsb::PointerEdge(false, false, true, hsb::WheelInside(hangar, cards, 150, 150), false).eat &&
				hsb::PointerEdge(false, false, true, hsb::WheelInside(hangar, cards, 150, 150), false).feed,
			"a press on a hangar card is still Horizon's; a wheel step there reaches the game and is fed as not eaten");
		Expect(hsb::WheelInside(hangar, whole, 500, 150) && hsb::WheelInside(builder, whole, 500, 150), "while Horizon holds every press the wheel is Horizon's everywhere");
		Expect(!hsb::PressEaten(true, cards, 150, 150) && hsb::HotContains(cards, 150, 150),
			"with a menu open over the editor, a left press inside a hangar card is not eaten");
		Expect(hsb::PressEaten(false, cards, 150, 150),
			"after that menu closes, the same press on the hangar card is eaten again");
	}

	hsb::PointerCall c = hsb::PointerEdge(true, false, false, true, false);
	Expect(c.eat && c.feed, "a press inside a Horizon panel is swallowed and fed");
	c = hsb::PointerEdge(true, false, false, false, false);
	Expect(!c.eat && c.feed, "a press outside is fed and reaches the game");
	c = hsb::PointerEdge(false, true, false, false, true);
	Expect(c.eat && c.feed, "a release follows its swallowed press, wherever it lands");
	c = hsb::PointerEdge(false, true, false, true, false);
	Expect(!c.eat && c.feed, "a release whose press the game saw reaches the game, even over a panel");
	c = hsb::PointerEdge(false, false, true, true, false);
	Expect(c.eat && c.feed, "the wheel over a panel is swallowed");
	c = hsb::PointerEdge(false, false, true, false, false);
	Expect(!c.eat && c.feed, "the wheel over the ship reaches the game");
	Expect(!hsb::PointerEdge(false, false, false, true, true).feed, "nothing else is fed");
	Expect(hsb::MoveEdge().feed && !hsb::MoveEdge().eat, "moves are fed and never swallowed, so Scaleform keeps live mouseX/mouseY over every Horizon panel");
	{
		hsb::FreeAddGate gate;
		gate.OnSelectEnd(-1);
		Expect(gate.IgnoreSnap(), "a Free Add select ignores the snap the recenter can raise");
		gate.OnPlayerMove();
		Expect(!gate.IgnoreSnap(), "the first player move lets the next snap attach");
		gate.OnSelectEnd(3);
		Expect(!gate.IgnoreSnap(), "Attach mode keeps the snap the palette opened on");
		std::uint8_t view[hsb::kViewSnap + 1]{};
		view[hsb::kViewAttach] = 0xFF;
		view[hsb::kViewAttach + 1] = 0xFF;
		view[hsb::kViewAttach + 2] = 0xFF;
		view[hsb::kViewAttach + 3] = 0xFF;
		view[hsb::kViewSnap] = 1;
		Expect(hsb::LooksLikeView(view, sizeof(view)), "a view with attach -1 and snap 1 is accepted");
		view[hsb::kViewSnap] = 0;
		Expect(hsb::LooksLikeView(view, sizeof(view)) && view[hsb::kViewSnap] == 0, "clearing the snap byte leaves a valid Free Add view");
		Expect(hsb::StealLen(hsb::kSelectPrologue, sizeof(hsb::kSelectPrologue)) == hsb::kSelectSteal && hsb::kSelectSteal == 14,
			"Add select is stolen through push r14, 14 bytes");
		Expect(hsb::StealLen(hsb::kFollowPrologue, 13) == 0, "Follow's first 13 bytes are short of the 14-byte jump");
		Expect(hsb::StealLen(hsb::kFollowPrologue, sizeof(hsb::kFollowPrologue)) == hsb::kFollowSteal && hsb::kFollowSteal == 20,
			"Follow is stolen through cmp dword ptr [rcx+0xAD0], -1, 20 bytes");
		const std::uint8_t jump[] = { 0xE9, 0, 0, 0, 0 };
		Expect(hsb::StealLen(jump, sizeof(jump)) == 0, "a relative jump is not stolen");
		Expect(hsb::BytesEqual(hsb::kRecenterCallBytes, hsb::kRecenterCallBytes, sizeof(hsb::kRecenterCallBytes)) &&
				hsb::kRecenterCallBytes[0] == 0xE8 && hsb::kRecenterCallBytes[1] == 0xDE && hsb::kRecenterCallBytes[2] == 0xD6 &&
				hsb::kRecenterCallBytes[3] == 0x09 && hsb::kRecenterCallBytes[4] == 0x02 &&
				hsb::CallTargets(hsb::kRecenterCallBytes, sizeof(hsb::kRecenterCallBytes), 0, hsb::kRecenterRva - hsb::kSelectRecenterCall),
			"the recenter call is E8 DE D6 09 02");
		Expect(hsb::ViewFromSelect(nullptr, 0x1000) == 0 && hsb::ViewFromSelect(reinterpret_cast<const void*>(1), 0) == 0 &&
				hsb::ViewFromSelect(reinterpret_cast<const void*>(1), 0x1000) == 0x1000 + hsb::kViewFromEditor,
			"select reads the view from editor** and rejects a null slot or a null editor");
		Expect(hsb::FreeAddSelectArms(true, -1) && !hsb::FreeAddSelectArms(false, -1) && !hsb::FreeAddSelectArms(true, 3),
			"the gate arms only when select returned true and the attach target is still -1");
	}

	const struct {
		unsigned vk;
		bool shift;
		const char* token;
	} nav[] = {
		{hsb::kVkEscKey, false, "cancel"}, {hsb::kVkReturnKey, false, "ok"}, {hsb::kVkLeftKey, false, "left"}, {hsb::kVkLeftKey, true, "left40"},
		{hsb::kVkRightKey, true, "right40"}, {hsb::kVkUpKey, false, "up"}, {hsb::kVkDownKey, true, "down40"}, {hsb::kVkTabKey, false, "tab"},
		{hsb::kVkTabKey, true, "tabprev"}, {hsb::kVkPriorKey, false, "pgup"}, {hsb::kVkNextKey, false, "pgdn"}, {hsb::kVkBackKey, false, "bksp"},
		{hsb::kVkDeleteKey, false, "del"}, {'G', false, ""}, {0x70, false, ""},
	};
	for (const auto& n : nav) Expect(std::string(hsb::NavToken(n.vk, n.shift)) == n.token, std::string("nav token ") + n.token);

	hsb::InputState idle;
	idle.hideChar = 'H';
	idle.findChar = '/';
	auto press = [](unsigned vk, int ch, bool ctrl, bool alt, bool shift, bool repeat, const hsb::InputState& st) {
		return hsb::KeyPress(vk, ch, ctrl, alt, shift, repeat, st);
	};
	hsb::KeyCall k = press('H', 'H', false, false, false, false, idle);
	Expect(k.eat && std::string(k.token) == "hide", "the hide key is taken when nothing is open");
	k = press(0xBF, '/', false, false, false, false, idle);
	Expect(k.eat && std::string(k.token) == "find", "the find key is taken when nothing is open");
	k = press('G', 'G', false, false, false, false, idle);
	Expect(!k.eat && std::string(k.token).empty(), "a builder key reaches the game when nothing is open");
	k = press(hsb::kVkEscKey, 27, false, false, false, false, idle);
	Expect(!k.eat, "Esc reaches the game when nothing is open");
	k = press('L', 'L', true, false, false, false, idle);
	Expect(k.eat && std::string(k.token) == "open", "Ctrl+L opens Arrange");
	hsb::InputState noArrange = idle;
	noArrange.arrangeKey = false;
	Expect(!press('L', 'L', true, false, false, false, noArrange).eat, "Ctrl+L reaches the game when Settings turned it off");
	Expect(!press('H', 'H', true, false, false, false, idle).eat, "Ctrl+H is not the hide key");
	Expect(!press('H', 'H', false, false, false, true, idle).eat, "a held hide key does not repeat");
	Expect(!press('H', 'H', false, true, false, false, idle).eat, "Alt+H reaches the game");
	hsb::InputState off = idle;
	off.hideChar = 0;
	Expect(!press('H', 'H', false, false, false, false, off).eat, "a hide key the game uses (sent as 0) reaches the game");
	// The line the movie sends when the game has H only outside the builder: H is watched.
	const hsb::InputState told = hsb::ParseState("STATE capture=0 text=0 arrange=0 stage=1920x1080 view=0,0,1920,1080 keys=1 hide=72 find=47 assign=0 wheel=1", hsb::InputState{});
	k = press('H', 'H', false, false, false, false, told);
	Expect(told.hideChar == 'H' && k.eat && std::string(k.token) == "hide", "H named in STATE is taken as the hide key");
	// While a text field types (Find, a name) the same key is a letter for the field.
	const hsb::InputState typingNow = hsb::ParseState("STATE capture=0 text=1 arrange=0 keys=1 hide=72 find=47 assign=0 wheel=1", told);
	k = press('H', 'H', false, false, false, false, typingNow);
	Expect(typingNow.text && k.eat && std::string(k.token ? k.token : "") != "hide", "while a text field types, H is never the hide key");
	// With the rename screen up the movie names no key, and H reaches the game's field.
	const hsb::InputState renaming = hsb::ParseState("STATE capture=0 text=0 arrange=0 keys=0 hide=0 find=0 assign=0 wheel=1", told);
	Expect(!press('H', 'H', false, false, false, false, renaming).eat, "with no key named (the rename screen) H reaches the game");
	// The Assign key: taken only while the movie names it (the prompt bar shows ASSIGN).
	Expect(!press('N', 'N', false, false, false, false, idle).eat, "N reaches the game while the bar shows no ASSIGN");
	hsb::InputState assignOn = idle;
	assignOn.assignChar = 'N';
	k = press('N', 'N', false, false, false, false, assignOn);
	Expect(k.eat && std::string(k.token) == "assign", "the assign key is taken while the bar shows ASSIGN");
	Expect(!press('N', 'N', false, false, false, true, assignOn).eat && !press('N', 'N', true, false, false, false, assignOn).eat && !press('N', 'N', false, true, false, false, assignOn).eat,
		"a held, Ctrl or Alt N is not the assign key");
	k = press('H', 'H', false, false, false, false, assignOn);
	Expect(k.eat && std::string(k.token) == "hide", "the other keys are as before beside it");
	hsb::InputState assignCap = assignOn;
	assignCap.capture = true;
	k = press('N', 'N', false, false, false, false, assignCap);
	Expect(k.eat && std::string(k.token).empty(), "in a popup N is swallowed and is not the assign key");

	hsb::InputState cap;
	cap.capture = true;
	k = press(hsb::kVkEscKey, 27, false, false, false, false, cap);
	Expect(k.eat && std::string(k.token) == "cancel", "Esc in a popup is swallowed and cancels");
	k = press(hsb::kVkEscKey, 27, false, false, false, true, cap);
	Expect(k.eat && std::string(k.token).empty(), "a held Esc is swallowed without cancelling twice");
	k = press('G', 'G', false, false, false, false, cap);
	Expect(k.eat && std::string(k.token).empty(), "a builder key is swallowed while a popup is open");
	k = press(hsb::kVkLeftKey, 0, false, false, true, true, cap);
	Expect(k.eat && std::string(k.token) == "left40", "held arrows repeat in a popup");
	Expect(!press(0x73, 0, false, true, false, false, cap).eat, "Alt+F4 reaches Windows with a popup open");
	Expect(!press(hsb::kVkLWinKey, 0, false, false, false, false, cap).eat && !press(hsb::kVkRWinKey, 0, false, false, false, false, cap).eat,
		"the Windows keys reach Windows");
	Expect(!press(hsb::kVkSnapshotKey, 0, false, false, false, false, cap).eat, "Print Screen reaches Windows");
	Expect(!press('Q', 'Q', true, true, false, false, cap).eat, "Ctrl+Alt outside a text field is an Alt combination");
	hsb::InputState text;
	text.text = true;
	Expect(press('Q', 'Q', true, true, false, false, text).eat, "AltGr in a text field types, so it is swallowed");
	Expect(!press(0x09, 9, false, true, false, false, text).eat, "Alt+Tab reaches Windows from a text field");
	hsb::InputState arrange;
	arrange.arrange = true;
	Expect(press(hsb::kVkUpKey, 0, false, false, false, false, arrange).eat, "Arrange swallows its keys");

	Expect(hsb::CharForText('a', text) && hsb::CharForText(0xE9, text) && !hsb::CharForText(31, text) && !hsb::CharForText(127, text) &&
		!hsb::CharForText(0xD800, text), "a text field gets printable characters only");
	Expect(!hsb::CharForText('a', cap), "characters go nowhere without a text field");

	int rest = 0;
	Expect(hsb::WheelSteps(120, rest) == 1 && rest == 0, "one notch is one step");
	Expect(hsb::WheelSteps(60, rest) == 0 && rest == 60 && hsb::WheelSteps(60, rest) == 1 && rest == 0, "half notches add up");
	Expect(hsb::WheelSteps(-240, rest) == -2 && rest == 0, "two notches down are two steps");
	Expect(hsb::WheelSteps(-60, rest) == 0 && hsb::WheelSteps(-60, rest) == -1 && rest == 0, "half notches down add up");
	rest = 60;
	Expect(hsb::WheelSteps(-120, rest) == 0 && rest == -60, "a reversed wheel keeps its remainder");

	hsb::InputCounts counts{1, 2, 3, 4, 5, 6, 7};
	Expect(hsb::CountsLine(counts) == "presses=1 eaten=2 wheel=3 keys=4 chars=5 dropped=6 raw=7 rawEaten=0", "the close line is counts only");

	hsb::PressLedger ledger;
	ledger.Set(hsb::kVkEscKey, true);
	ledger.Set(300, true);
	Expect(ledger.Held(hsb::kVkEscKey) && !ledger.Held(hsb::kVkReturnKey) && !ledger.Held(300), "the ledger keeps key codes only");
	ledger.Set(hsb::kVkEscKey, false);
	Expect(!ledger.Held(hsb::kVkEscKey), "a release clears its key");
	ledger.Set(hsb::kVkLeftKey, true);
	ledger.Clear();
	Expect(!ledger.Held(hsb::kVkLeftKey), "clearing forgets every key");
	Expect(!hsb::IsProbeHotkey(false, hsb::kVkF6) && hsb::IsProbeHotkey(true, hsb::kVkF7) && !hsb::IsProbeHotkey(true, 0x78),
		"probe keys exist only with Probe=1, and F9 is never one");
}

// ---- user ini whitelist and merge (hsb_settings.h) ---------------------------------------

static bool Accepts(const char* section, const char* key, const char* value, const char* canon = nullptr, int isDefault = -1)
{
	hsb::Setting s;
	if (!hsb::CheckSetting(section, key, value, s)) return false;
	if (canon && s.value != canon) return false;
	if (isDefault >= 0 && s.isDefault != (isDefault == 1)) return false;
	return true;
}

static void CheckSettings()
{
	Expect(Accepts("Style", "AccentColor", "9", "9", 1) && Accepts("style", "accentcolor", " 3 ", "3", 0) && Accepts("Style", "AccentColor", "-1", "-1", 0),
		"AccentColor takes -1 to 13, 9 is the default");
	Expect(!Accepts("Style", "AccentColor", "14") && !Accepts("Style", "AccentColor", "-2") && !Accepts("Style", "AccentColor", "x"), "AccentColor refuses others");
	Expect(Accepts("Style", "AccentHex", "", "", 1) && Accepts("Style", "AccentHex", "#a1b2c3", "A1B2C3", 0), "AccentHex is empty or six hex digits");
	Expect(!Accepts("Style", "AccentHex", "zzzzzz") && !Accepts("Style", "AccentHex", "12345"), "AccentHex refuses others");
	Expect(Accepts("Style", "CardOpacity", "1", "1.00", 1) && Accepts("Style", "CardOpacity", "0.85", "0.85", 0) && Accepts("Style", "CardOpacity", "0.4", "0.40", 0),
		"CardOpacity is 0.40 to 1.00 with two places");
	Expect(!Accepts("Style", "CardOpacity", "0.39") && !Accepts("Style", "CardOpacity", "1.01") && !Accepts("Style", "CardOpacity", "0.855") &&
		!Accepts("Style", "CardOpacity", "-1") && !Accepts("Style", "CardOpacity", "."), "CardOpacity refuses others");
	Expect(Accepts("Layout", "ScreenMargin", "34", "34", 1) && Accepts("Layout", "ScreenMargin", "0") && Accepts("Layout", "ScreenMargin", "120"),
		"ScreenMargin is 0 to 120");
	Expect(!Accepts("Layout", "ScreenMargin", "121") && !Accepts("Layout", "ScreenMargin", "-1"), "ScreenMargin refuses others");
	Expect(Accepts("Layout", "UiScale", "1.00", "1.00", 1) && Accepts("Layout", "UiScale", "0.8", "0.80", 0) && Accepts("Layout", "UiScale", "1.3", "1.30", 0),
		"UiScale is 0.80 to 1.30");
	Expect(!Accepts("Layout", "UiScale", "1.31") && !Accepts("Layout", "UiScale", "0.79"), "UiScale refuses others");
	Expect(Accepts("Style", "Compact", "0", "0", 1) && Accepts("Style", "Compact", "1", "1", 0) && !Accepts("Style", "Compact", "2") && !Accepts("Style", "Compact", "yes"),
		"Style/Compact is 0 (default) or 1");
	Expect(Accepts("Style", "MatchHorizonFont", "1", "1", 1) && Accepts("Style", "MatchHorizonFont", "0", "0", 0) && !Accepts("Style", "MatchHorizonFont", "2"),
		"Style/MatchHorizonFont is 1 (default) or 0");
	Expect(Accepts("Style", "Font", "Exo2", "Exo2", 1) && Accepts("Style", "Font", "Saira", "Saira", 0) && Accepts("Style", "Font", "Game", "Game", 0) &&
			Accepts("Style", "Font", "HorizonStellar", "HorizonStellar", 0) && Accepts("Style", "Font", "Titillium", "Titillium", 0) &&
			Accepts("Style", "Font", "HorizonAerospace", "HorizonAerospace", 0) && Accepts("Style", "Font", "Roboto", "Roboto", 0) &&
			Accepts("Style", "Font", "Semi", "Semi", 0) && !Accepts("Style", "Font", "Comic"),
		"Style/Font is Game, Exo2, Saira, HorizonStellar, Titillium, HorizonAerospace, Roboto, or Semi");
	Expect(hsb::HorizonMappedFace("", "") == "$Horizon_Font" && hsb::HorizonMappedFace("[Style]\nFontFace=0\n", "") == "$MAIN_Font" &&
			hsb::HorizonMappedFace("[Style]\nFontFace=1\nFont=Saira\n", "") == "$Horizon_Font_Saira" &&
			hsb::HorizonMappedFace("[Style]\nFontFace=2\n", "") == "$Horizon_Font_Alt" &&
			hsb::HorizonMappedFace("[Style]\nFontFace=3\n", "") == "$NB_Grotesk_Semibold" &&
			hsb::HorizonMappedFace("[Style]\nFont=HorizonStellar\n", "[Style]\nFontFace=1\n") == "$Horizon_Font_Stellar" &&
			hsb::HorizonMappedFace("[Style]\nFont=HorizonAerospace\n", "[Style]\nFontFace=1\n") == "$Horizon_Font_Aerospace",
		"Horizon's FontFace and Font map to the same faces the HUD uses");
	Expect(Accepts("Panels", "PowerCompact", "-1", "-1", 1) && Accepts("Panels", "PowerCompact", "0", "0", 0) && Accepts("Panels", "PowerCompact", "1", "1", 0) && !Accepts("Panels", "PowerCompact", "2") &&
			Accepts("Panels", "ModuleCompact", "-1", "-1", 1) && Accepts("Panels", "CreditsCompact", "1", "1", 0) && Accepts("Panels", "StatsCompact", "0", "0", 0) && Accepts("Panels", "BrowserCompact", "1", "1", 0),
		"per-card compact overrides accept -1 (Global default), 0 (Normal), or 1 (Compact)");
	Expect(Accepts("Layout", "Density", "compact", "compact", 1) && Accepts("Layout", "Density", "Detailed", "detailed", 0) && !Accepts("Layout", "Density", "big"),
		"Density is compact or detailed");
	Expect(Accepts("Layout", "GroupByMaker", "0", "off", 0) && Accepts("Layout", "GroupByMaker", "1", "maker", 0) &&
			Accepts("Layout", "GroupByMaker", "type", "type", 0) && Accepts("Layout", "GroupByMaker", "Both", "both", 1) &&
			Accepts("Layout", "GroupByMaker", "tag", "tag", 0) && Accepts("Layout", "GroupByMaker", "TAG", "tag", 0) &&
			!Accepts("Layout", "GroupByMaker", "2") && !Accepts("Layout", "GroupByMaker", "tags"),
		"GroupByMaker is off, maker, type, both, or tag; both (type, then maker) is the default, and 0 and 1 still mean off and maker");
	Expect(Accepts("Layout", "RememberLayout", "1", "1", 1) && Accepts("Layout", "RememberLayout", "0", "0", 0), "RememberLayout is 0 or 1");
	Expect(Accepts("Layout", "PartMenu", "1", "1", 1) && Accepts("Layout", "PartMenu", "0", "0", 0) && Accepts("layout", "partmenu", "0", "0", 0) && !Accepts("Layout", "PartMenu", "2") && !Accepts("Layout", "PartMenu", ""),
		"PartMenu is a 0 or 1 flag, on by default");
	Expect(Accepts("Panels", "power", "0", "0", 0) && Accepts("Panels", "Cluster", "1", "1", 1) && Accepts("Panels", "BrowserPills", "0", "0", 0) && !Accepts("Panels", "Colors", "0") && !Accepts("Panels", "Power", "yes") && !Accepts("Panels", "Browser", "0") && !Accepts("Panels", "Browser", "1"),
		"Panels holds the panel ids and the sub-panel ids as 0 or 1, and not a parts-window starts-open key");
	{
		hsb::Setting p;
		Expect(hsb::CheckSetting("Panels", "power", "0", p) && p.key == "Power", "panel ids are written in canonical case");
	}
	Expect(Accepts("Notices", "ShowConflictNotice", "1", "1", 1) && Accepts("Notices", "ShowConflictNotice", "0", "0", 0) && !Accepts("Notices", "Other", "0"),
		"Notices holds the StarUI notice only");
	Expect(Accepts("Keys", "Arrange", "l", "L", 1) && Accepts("Keys", "Arrange", "0", "0", 0) && !Accepts("Keys", "Arrange", "K"), "Arrange is L or 0");
	Expect(Accepts("Keys", "HideAll", "h", "H", 1) && Accepts("Keys", "HideAll", "J", "J", 0) && Accepts("Keys", "HideAll", "0", "0", 0) &&
		Accepts("Keys", "Find", "/", "/", 1) && Accepts("Keys", "Find", "\\", "\\", 0) && Accepts("Keys", "Find", "=", "=", 0), "hotkeys are one bindable key or 0");
	Expect(!Accepts("Keys", "HideAll", ";") && !Accepts("Keys", "HideAll", "#") && !Accepts("Keys", "HideAll", "HH") && !Accepts("Keys", "Other", "J"),
		"hotkeys refuse ini comment characters, words and other names");
	Expect(Accepts("Keys", "Assign", "n", "N", 1) && Accepts("Keys", "Assign", "K", "K", 0) && Accepts("Keys", "Assign", "0", "0", 0) && !Accepts("Keys", "Assign", ";") && !Accepts("Keys", "Assign", "NN"),
		"the Assign key is one bindable key or 0, N by default");
	Expect(Accepts("Keys", "AssignPad", "AUTO", "auto", 1) && Accepts("Keys", "AssignPad", "0", "0", 0) && Accepts("Keys", "AssignPad", "R3", "R3", 0) && Accepts("Keys", "AssignPad", "Some_Event2", "Some_Event2", 0) &&
			!Accepts("Keys", "AssignPad", "") && !Accepts("Keys", "AssignPad", "R 3") && !Accepts("Keys", "AssignPad", "R3;x") && !Accepts("Keys", "AssignPad", "a=b") &&
			!Accepts("Keys", "AssignPad", std::string(25, 'A').c_str()) && Accepts("Keys", "AssignPad", std::string(24, 'A').c_str(), std::string(24, 'A').c_str(), 0),
		"the controller's Assign event is auto, 0 or one plain word of at most 24 characters");
	Expect(Accepts("Columns", "Habs", "", "", 1) && Accepts("Columns", "Habs", "Value,Mass", "Value,Mass", 0) && Accepts("Columns", "HabsSort", "Value-", "Value-", 0),
		"Columns holds column lists and sorts");
	Expect(!Accepts("Columns", "Habs", "Value,,Mass") && !Accepts("Columns", "Habs", "a,b,c,d,e,f,g,h,i") && !Accepts("Columns", "HabsSort", "Value--") &&
		!Accepts("Columns", "Grav Drives", "Value") && !Accepts("Columns", std::string(37, 'a').c_str(), "Value"), "Columns refuses bad ids and keys");
	Expect(!Accepts("Columns", "hasOwnProperty", "Value") && !Accepts("Columns", "toString", "Value") && !Accepts("Columns", "valueOf", "") &&
			!Accepts("Columns", "constructor", "Value") && Accepts("Columns", "HasOwnProperty", "Value", "Value", 0) && Accepts("Columns", "Tostring", "", "", 1),
		"Columns refuses the names AS3's Object defines, which the movie cannot use as keys");
	Expect(Accepts("Debug", "Probe", "0", "0", 1) && Accepts("Debug", "Probe", "1", "1", 0) &&
		Accepts("Debug", "FontStrip", "0", "0", 1) && Accepts("Debug", "FontStrip", "1", "1", 0) && !Accepts("Debug", "Other", "1"),
		"Debug holds Probe and FontStrip");
	Expect(Accepts("Arrange", "PowerX", "l10", "L10", 0) && Accepts("Arrange", "PowerY", "T-5", "T-5", 0) && Accepts("Arrange", "PowerX", "-1", "-1", 1) &&
		Accepts("Arrange", "ArrangeBarX", "0", "0", 1) && Accepts("Arrange", "ArrangeBarY", "-12", "-12", 0), "Arrange holds anchors and the bar offset");
	Expect(!Accepts("Arrange", "PowerX", "X10") && !Accepts("Arrange", "PowerY", "B4001") && !Accepts("Arrange", "ColorsX", "L0") && !Accepts("Foo", "Bar", "1"),
		"Arrange and unknown sections refuse the rest");

	hsb::Setting s;
	Expect(hsb::ParseSetBody("Style.AccentColor=3", s) && s.section == "Style" && s.key == "AccentColor" && s.value == "3", "a SET body parses");
	Expect(hsb::ParseSetBody("Style.CardOpacity=0.85", s) && s.value == "0.85", "a SET value may hold a dot");
	Expect(hsb::ParseSetBody("Keys.HideAll==", s) && s.value == "=" && hsb::ParseSetBody("Keys.Find=.", s) && s.value == ".", "a key binding may be = or .");
	Expect(hsb::ParseSetBody("Style.AccentHex=", s) && s.isDefault, "an empty SET value is the default");
	Expect(!hsb::ParseSetBody("StyleAccentColor=3", s) && !hsb::ParseSetBody(".AccentColor=3", s) && !hsb::ParseSetBody("Style.=3", s) &&
		!hsb::ParseSetBody("Columns.Habs.x=Value", s), "malformed SET bodies are refused");
	Expect(hsb::ParseArrangeBody("PowerX=L10", s) && s.section == "Arrange" && hsb::ParseArrangeBody("ArrangeBarY=-12", s), "ARRANGE bodies parse");
	Expect(!hsb::ParseArrangeBody("=L10", s) && !hsb::ParseArrangeBody("PowerX", s), "malformed ARRANGE bodies are refused");

	auto set = [](const char* section, const char* key, const char* value) {
		hsb::Setting out;
		hsb::CheckSetting(section, key, value, out);
		return out;
	};
	Expect(hsb::MergeSettings("", {set("Style", "AccentColor", "3")}) == "[Style]\nAccentColor=3\n", "a new file gets the section and key");
	Expect(hsb::MergeSettings("", {set("Style", "AccentColor", "9")}).empty(), "a default never creates a line");
	Expect(hsb::MergeSettings("", {set("Style", "AccentColor", "3"), set("Style", "AccentColor", "4")}) == "[Style]\nAccentColor=4\n", "a later update wins");
	const std::string notes = "; my notes\n[Style]\nAccentColor=3 ; old\nCardOpacity=0.85\n\n[Layout]\nScreenMargin=50\n";
	Expect(hsb::MergeSettings(notes, {set("Style", "AccentColor", "5")}) == "; my notes\n[Style]\nAccentColor=5\nCardOpacity=0.85\n\n[Layout]\nScreenMargin=50\n",
		"a key is edited in place and comments elsewhere stay");
	Expect(hsb::MergeSettings(notes, {set("Style", "AccentColor", "9")}) == "; my notes\n[Style]\nCardOpacity=0.85\n\n[Layout]\nScreenMargin=50\n",
		"a default removes the key");
	Expect(hsb::MergeSettings("[Style]\nAccentColor=3\n\n[Layout]\nScreenMargin=50\n", {set("Style", "CardOpacity", "0.85")}) ==
		"[Style]\nAccentColor=3\nCardOpacity=0.85\n\n[Layout]\nScreenMargin=50\n", "a missing key goes after its section's last entry");
	Expect(hsb::MergeSettings("[Style]\nAccentColor=3\nAccentColor=4\n", {set("Style", "AccentColor", "5")}) == "[Style]\nAccentColor=5\n",
		"a key listed twice is kept once");
	Expect(hsb::MergeSettings("[Style]\nAccentColor=3\n[Layout]\nScreenMargin=50\n[Style]\nAccentColor=4\n", {set("Style", "AccentColor", "6")}) ==
		"[Style]\nAccentColor=6\n[Layout]\nScreenMargin=50\n[Style]\n", "a key in a repeated section is kept once, at its first spot");
	Expect(hsb::MergeSettings("[Style]\nFoo=bar\n", {set("Style", "AccentColor", "3")}) == "[Style]\nFoo=bar\nAccentColor=3\n", "unknown lines stay");
	Expect(hsb::MergeSettings("[Style]\r\nAccentColor=3\r\n", {set("Style", "CardOpacity", "0.85")}) == "[Style]\nAccentColor=3\nCardOpacity=0.85\n",
		"CRLF files are rewritten with plain line ends");
	Expect(hsb::MergeSettings("[Style]\nAccentColor=3\n", {set("Layout", "ScreenMargin", "50")}) == "[Style]\nAccentColor=3\n\n[Layout]\nScreenMargin=50\n",
		"a missing section is added at the end");
	Expect(hsb::MergeSettings("[style]\naccentcolor=3\n", {set("Style", "AccentColor", "4")}) == "[style]\nAccentColor=4\n", "keys and sections match without case");
	Expect(hsb::MergeSettings("[Style]\n;AccentColor=3\n", {set("Style", "AccentColor", "4")}) == "[Style]\n;AccentColor=3\nAccentColor=4\n",
		"a commented-out key is not edited");

	// A save never merges over a user file it could not read, and a skipped save is retried.
	Expect(hsb::UserReadAllowsWrite(false, false) && hsb::UserReadAllowsWrite(true, true) && !hsb::UserReadAllowsWrite(true, false),
		"an existing user ini that could not be read is never merged over");
	{
		std::vector<hsb::Setting> queue = {set("Style", "AccentColor", "5")};
		hsb::RequeueSettings(queue, {set("Style", "AccentColor", "3"), set("Layout", "ScreenMargin", "50")});
		Expect(queue.size() == 2 && queue[0].key == "ScreenMargin" && queue[1].key == "AccentColor" && queue[1].value == "5",
			"a failed batch goes back in front, and a newer value for the same key wins");
		std::vector<hsb::Setting> full(hsb::kMaxSettingUpdates, set("Layout", "ScreenMargin", "40"));
		hsb::RequeueSettings(full, {set("Style", "AccentColor", "3")});
		Expect(full.size() == hsb::kMaxSettingUpdates && full.front().key == "AccentColor", "the requeued queue stays within its cap");
	}

	// The HUD accent is read as the HUD reads it: its own folder, user over default, default 0.
	{
		const hsb::HudAccent none = hsb::LayerHudAccent("", "");
		Expect(hsb::kHudAccentDefault == 0 && none.color == 0 && none.hex.empty(), "with no HUD ini values the HUD's own default accent applies");
		const hsb::HudAccent def = hsb::LayerHudAccent("", "[Style]\nAccentColor=4\nAccentHex=#a1b2c3\n");
		Expect(def.color == 4 && def.hex == "A1B2C3", "the HUD default file is read");
		const hsb::HudAccent user = hsb::LayerHudAccent("[Style]\nAccentColor=7\n", "[Style]\nAccentColor=4\nAccentHex=A1B2C3\n");
		Expect(user.color == 7 && user.hex == "A1B2C3", "the HUD user file wins key by key");
		const hsb::HudAccent other = hsb::LayerHudAccent("[Style]\nAccentHex=zz\n[Layout]\nAccentColor=3\n", "");
		Expect(other.color == 0 && other.hex.empty(), "only [Style] counts and a bad hex is dropped");
		const std::string hud = "D:\\Games\\Starfield\\Data\\Interface\\HorizonUI\\";
		Expect(hsb::HudIniMayRead(hud + "HorizonUI.user.ini", hud) && hsb::HudIniMayRead(hud + "horizonui.DEFAULT.ini", hud), "the HUD's two ini files may be read");
		Expect(!hsb::HudIniMayRead(hud + "HorizonUI.ini", hud) && !hsb::HudIniMayRead(hud + "shipbuilder\\HorizonUI.user.ini", hud) &&
			!hsb::HudIniMayRead(hud + "..\\HorizonUI.user.ini", hud) && !hsb::HudIniMayRead("D:\\Other\\HorizonUI.user.ini", hud) &&
			!hsb::HudIniMayRead(hud + "HorizonUI.user.ini", "D:\\Games\\Starfield\\Data\\") && !hsb::HudIniMayRead("", hud),
			"nothing else outside the builder's folders is read");
	}

	bool found = false;
	const std::string ini = "[Style]\nAccentColor=3 ; note\n[Layout]\nScreenMargin=500\nUiScale=1.2\n[Panels]\nPower=0\nStats=1\nBogus=0\nCredits=0\n"
		"[Columns]\nHabs=Value,Mass\nHabsSort=Value-\nBad Key=Value\n";
	Expect(hsb::IniValue(ini, "Style", "AccentColor", found) == "3" && found, "IniValue reads a value without its comment");
	hsb::IniValue(ini, "Layout", "AccentColor", found);
	Expect(!found, "IniValue reads only the named section");
	Expect(hsb::SectionSettings(ini, "Panels").size() == 2 && hsb::SectionSettings(ini, "Columns").size() == 2, "SectionSettings keeps valid changed keys only");
	Expect(hsb::SettingOr(ini, "Layout", "ScreenMargin", "34") == "34" && hsb::SettingOr(ini, "Layout", "UiScale", "1.00") == "1.20" &&
		hsb::SettingOr(ini, "Layout", "Density", "compact") == "compact", "SettingOr falls back on bad or missing values");
	Expect(hsb::SettingOr("[Style]\nAccentHex=\n", "Style", "AccentHex", "-") == "-", "an empty hex falls back");
}

// ---- builder files (hsb_files.h) --------------------------------------------------------------

static void CheckFiles()
{
	const std::string raw = "line one\nline\ttwo \\ end\r\n";
	Expect(hsb::EscapeText(raw) == "line one\\nline\\ttwo \\\\ end\\n", "escaping keeps one line and drops CR");
	Expect(hsb::UnescapeText(hsb::EscapeText(raw)) == "line one\nline\ttwo \\ end\n", "unescaping restores the text");

	hsb::FileRequest r;
	Expect(hsb::ParseFileRequest("a1\tPILLS\tREAD\tpacks\tExplorer pack.json\t", r) && r.id == "a1" && r.kind == "PILLS" && r.verb == "READ" &&
		r.args.size() == 2 && r.args[1] == "Explorer pack.json" && r.body.empty(), "a read request parses");
	Expect(hsb::ParseFileRequest("7\tPROFILE\tWRITE\t{\\n}", r) && r.args.empty() && r.body == "{\\n}", "the body is the last field");
	Expect(!hsb::ParseFileRequest("A1\tPILLS\tLIST\t", r) && !hsb::ParseFileRequest("1\tPILLS", r) && !hsb::ParseFileRequest("", r) &&
		!hsb::ParseFileRequest("1234567890123\tPILLS\tLIST\t", r), "ids are short lowercase tokens and requests have four fields");

	Expect(hsb::SafeShareName("My crew habs.json", "PILLS") && hsb::SafeShareName("gold_scheme-2.ini", "SCHEMES"), "plain names are allowed");
	Expect(!hsb::SafeShareName("..\\x.json", "PILLS") && !hsb::SafeShareName("a/b.json", "PILLS") && !hsb::SafeShareName("x.ini", "PILLS") &&
		!hsb::SafeShareName(" x.json", "PILLS") && !hsb::SafeShareName(".json", "PILLS") && !hsb::SafeShareName(std::string(41, 'a') + ".json", "PILLS") &&
		!hsb::SafeShareName("x.json", "PROFILE") && !hsb::SafeShareName("c\xC3\xA9.json", "PILLS"), "names cannot leave their folder or kind");

	auto verb = [](const std::string& line) {
		hsb::FileRequest q;
		if (!hsb::ParseFileRequest(line, q)) return hsb::FileVerb::kBad;
		return hsb::CheckRequest(q);
	};
	Expect(verb("1\tPROFILE\tREAD\t") == hsb::FileVerb::kProfileRead && verb("2\tPROFILE\tWRITE\t{}") == hsb::FileVerb::kProfileWrite &&
		verb("3\tPROFILE\tBAD\t") == hsb::FileVerb::kProfileBad, "profile verbs");
	Expect(verb("4\tPROFILE\tREAD\tuser\t") == hsb::FileVerb::kBad && verb("5\tPROFILE\tDELETE\t") == hsb::FileVerb::kBad, "the profile takes no names and no delete");
	Expect(verb("6\tPILLS\tLIST\t") == hsb::FileVerb::kList && verb("7\tSCHEMES\tLIST\t") == hsb::FileVerb::kList && verb("8\tPILLS\tLIST\tuser\t") == hsb::FileVerb::kBad,
		"LIST takes no arguments");
	Expect(verb("9\tPILLS\tREAD\tpacks\ta.json\t") == hsb::FileVerb::kRead && verb("10\tSCHEMES\tREAD\tuser\tb.ini\t") == hsb::FileVerb::kRead, "reads use either folder");
	Expect(verb("11\tPILLS\tWRITE\tuser\ta.json\t{}") == hsb::FileVerb::kWrite && verb("12\tPILLS\tWRITE\tpacks\ta.json\t{}") == hsb::FileVerb::kBad,
		"writes go to user only");
	Expect(verb("13\tPILLS\tREAD\tsaves\ta.json\t") == hsb::FileVerb::kBad && verb("14\tOTHER\tREAD\tuser\ta.json\t") == hsb::FileVerb::kBad &&
		verb("15\tPILLS\tDELETE\tuser\ta.json\t") == hsb::FileVerb::kBad, "other folders, kinds and verbs are refused");
	Expect(verb("19\tSCHEMES\tSTATE\tREAD\t") == hsb::FileVerb::kSchemeStateRead && verb("20\tSCHEMES\tSTATE\tWRITE\t[State]\n") == hsb::FileVerb::kSchemeStateWrite,
		"scheme state is a read or a replace of the one state file");
	Expect(verb("21\tPILLS\tSTATE\tREAD\t") == hsb::FileVerb::kBad && verb("22\tSCHEMES\tSTATE\tREAD\textra\t") == hsb::FileVerb::kBad &&
		verb("23\tSCHEMES\tSTATE\tWRITE\tuser\tx.ini\t") == hsb::FileVerb::kBad && verb("24\tSCHEMES\tWRITE\tuser\t.HorizonSchemeState.ini\t[State]\n") == hsb::FileVerb::kBad,
		"state cannot name a scheme file, and a scheme write cannot name the state file");
	Expect(!hsb::SafeShareName(std::string(hsb::kSchemeStateName), "SCHEMES"), "the state file name is not a scheme file name");
	Expect(verb("16\tPILLS\tWRITE\tuser\ta.json\t" + std::string(hsb::kMaxShareBytes * 2 + 1, 'x')) == hsb::FileVerb::kBad, "share writes are capped");
	{
		hsb::FileRequest big;
		big.id = "17";
		big.kind = "PROFILE";
		big.verb = "WRITE";
		big.body = std::string(hsb::kMaxProfileBytes * 2 + 1, 'x');
		const bool over = hsb::CheckRequest(big) == hsb::FileVerb::kBad;
		big.body.pop_back();
		Expect(over && hsb::CheckRequest(big) == hsb::FileVerb::kProfileWrite && verb("18\tPROFILE\tWRITE\t" + std::string(hsb::kMaxRequestBytes, 'x')) == hsb::FileVerb::kBad,
			"an escaped profile body is capped at twice the profile cap, and a request line at the request cap");
	}
	Expect(hsb::FileReply("a1", true, "x\ny") == "a1\t1\tx\\ny" && hsb::FileReply("a2", false, "") == "a2\t0\t", "replies escape their payload");
	Expect(hsb::RequestId("a1\tPILLS") == "a1" && hsb::RequestId("123456789012\tX") == "123456789012" && hsb::RequestId("a1").empty() &&
		hsb::RequestId("A1\tX").empty() && hsb::RequestId("\tX").empty() && hsb::RequestId("1234567890123\tX").empty(),
		"a request that does not parse still gets a failure reply when its id is valid");
	Expect(hsb::kReadMissing == "missing" && hsb::kReadUnreadable == "unreadable" && hsb::kReadDamaged == "damaged", "a failed profile read says why");
	Expect(hsb::FileReply("a3", true, std::string("{\"a\":1}\0junk", 12)) == "a3\t0\t" && hsb::FileReply("a4", false, std::string(3, '\0')) == "a4\t0\t" &&
			hsb::HasNul(std::string(1, '\0')) && !hsb::HasNul("{}"),
		"a payload with a NUL byte becomes a failure with no payload, so it cannot cut off the replies after it");
	Expect(!hsb::SafeShareName("Con.json", "PILLS") && !hsb::SafeShareName("nul.ini", "SCHEMES") && !hsb::SafeShareName("COM1.json", "PILLS") &&
		!hsb::SafeShareName("lpt9.json", "PILLS") && !hsb::SafeShareName("AUX.json", "PILLS") && hsb::SafeShareName("Cone.json", "PILLS") &&
		hsb::SafeShareName("COM.json", "PILLS") && hsb::SafeShareName("com10.json", "PILLS"), "Windows device names are refused");
	Expect(hsb::ListRow("user", "a.json", 12) == "user\ta.json\t12", "list rows are folder, name, bytes");

	const std::string docs = DocsTail('\\') + "Data\\Interface\\HorizonUI\\shipbuilder\\";
	const std::string game = "D:\\Steam\\steamapps\\common\\Starfield\\Data\\Interface\\HorizonUI\\shipbuilder\\";
	Expect(hsb::BuilderFileMayTouch(docs + "ShipBuilderPills.json", true) && hsb::BuilderFileMayTouch(docs + "ShipBuilderPills.json.tmp", true) &&
		hsb::BuilderFileMayTouch(docs + "ShipBuilderPills.bak", true) && hsb::BuilderFileMayTouch(docs + "ShipBuilderPills.bad.json", true),
		"the profile, its temp, backup and bad copy may be written in Documents");
	Expect(hsb::BuilderFileMayTouch(docs + "pills\\user\\a.json", true) && hsb::BuilderFileMayTouch(docs + "schemes\\user\\b.ini", true) &&
		hsb::BuilderFileMayTouch(docs + "schemes\\user\\" + std::string(hsb::kSchemeStateName), true) &&
		!hsb::BuilderFileMayTouch(game + "schemes\\user\\" + std::string(hsb::kSchemeStateName), true),
		"user shares and the scheme state file may be written in Documents, never in the game folder");
	Expect(!hsb::BuilderFileMayTouch(docs + "pills\\packs\\a.json", true) && hsb::BuilderFileMayTouch(docs + "pills\\packs\\a.json", false),
		"packs are read only");
	Expect(!hsb::BuilderFileMayTouch(game + "pills\\user\\a.json", true) && hsb::BuilderFileMayTouch(game + "pills\\packs\\a.json", false),
		"the game folder is never written and its packs may be read");
	Expect(!hsb::BuilderFileMayTouch(docs + "pills\\user\\..\\..\\x.json", true) && !hsb::BuilderFileMayTouch(docs + "pills\\user\\a.ini", true) &&
		!hsb::BuilderFileMayTouch(docs + "schemes\\user\\a.json", false) && !hsb::BuilderFileMayTouch(docs + "pills\\ShipBuilderPills.json", true) &&
		!hsb::BuilderFileMayTouch(DocsTail('\\') + "Saves\\Interface\\HorizonUI\\shipbuilder\\ShipBuilderPills.json", true) &&
		!hsb::BuilderFileMayTouch(docs + "HorizonShipBuilder.user.ini", true) && !hsb::BuilderFileMayTouch("", false),
		"anything else is refused");
	Expect(std::string(hsb::KindFolder("PILLS")) == "pills" && std::string(hsb::KindFolder("SCHEMES")) == "schemes" && std::string(hsb::KindFolder("X")).empty(),
		"each kind has its own folder");
}

// ---- pill profile rules on a failing disk (hsb_profile.h) ----------------------------------

// A disk whose every step can fail on purpose. A missing key in files is a missing file.
struct FakeDisk final : hsb::ProfileDisk {
	std::map<hsb::ProfileFile, std::string> files;
	std::set<hsb::ProfileFile> gated;       // MayTouch refuses
	std::set<hsb::ProfileFile> unreadable;  // present, but a read fails (locked, I/O error)
	std::set<hsb::ProfileFile> unwritable;  // the write or its rename fails; the file is unchanged
	std::set<hsb::ProfileFile> unknown;     // the system cannot say whether it is there
	bool moveFails = false;                 // the rename fails for another reason (locked, read only)
	bool noDir = false;                     // the folder is not there until EnsureDir makes it
	int writes = 0;
	int moves = 0;

	bool MayTouch(hsb::ProfileFile file, bool) override { return gated.count(file) == 0; }
	bool Exists(hsb::ProfileFile file) override { return files.count(file) > 0 || unknown.count(file) > 0; }
	bool Read(hsb::ProfileFile file, std::size_t cap, std::string& out) override
	{
		out.clear();
		const auto at = files.find(file);
		if (at == files.end() || unreadable.count(file) > 0 || at->second.size() > cap) return false;
		out = at->second;
		return true;
	}
	bool WriteReplace(hsb::ProfileFile file, std::string_view text) override
	{
		if (unwritable.count(file) > 0 || noDir) return false;
		files[file] = std::string(text);
		++writes;
		return true;
	}
	hsb::MoveResult MoveNoReplace(hsb::ProfileFile from, hsb::ProfileFile to) override
	{
		if (files.count(to) > 0) return hsb::MoveResult::kExists;
		if (moveFails || files.count(from) == 0) return hsb::MoveResult::kFailed;
		files[to] = files[from];
		files.erase(from);
		++moves;
		return hsb::MoveResult::kOk;
	}
	void EnsureDir() override { noDir = false; }

	std::string At(hsb::ProfileFile file) const
	{
		const auto at = files.find(file);
		return at == files.end() ? std::string("<none>") : at->second;
	}
};

static void CheckProfile()
{
	using hsb::ProfileFile;
	const ProfileFile P = ProfileFile::kProfile, B = ProfileFile::kBackup, X = ProfileFile::kBad;
	const std::string good = "{\"type\":\"HorizonShipBuilderPills\",\"version\":1,\"pills\":[]}";
	const std::string damaged = "{\"type\":\"HorizonShipBuilderPills\",\"version\":1,\"pills\":[";
	const std::string zeros(4096, '\0');
	const std::string embedded = std::string("{\"type\":\"Horizon") + '\0' + "ShipBuilderPills\"}";

	Expect(hsb::ProfileFileName(P) == "ShipBuilderPills.json" && hsb::ProfileFileName(B) == "ShipBuilderPills.bak" &&
			hsb::ProfileFileName(X) == "ShipBuilderPills.bad.json",
		"names: the profile, its backup and its bad copy each have their own file");

	// PROFILE READ
	{
		FakeDisk d;
		hsb::ProfileState s;
		auto r = hsb::ProfileRead(d, s);
		Expect(!r.ok && r.payload == hsb::kReadMissing, "READ: no profile is missing, so the movie may start fresh");
		d.files[P] = good;
		r = hsb::ProfileRead(d, s);
		Expect(r.ok && r.payload == good, "READ: a profile is returned whole");
		d.unreadable.insert(P);
		r = hsb::ProfileRead(d, s);
		Expect(!r.ok && r.payload == hsb::kReadUnreadable && d.At(P) == good, "READ: a profile that cannot be read is unreadable and left alone");
		d.unreadable.clear();
		d.gated.insert(P);
		r = hsb::ProfileRead(d, s);
		Expect(!r.ok && r.payload == hsb::kReadUnreadable, "READ: a profile the gate refuses is unreadable, never missing");
		d.gated.clear();
		d.files.erase(P);
		d.unknown.insert(P);
		r = hsb::ProfileRead(d, s);
		Expect(!r.ok && r.payload == hsb::kReadUnreadable, "READ: a profile the system cannot confirm missing is unreadable");
		d.unknown.clear();
		d.files[P] = std::string(hsb::kMaxProfileBytes + 1, ' ');
		r = hsb::ProfileRead(d, s);
		Expect(!r.ok && r.payload == hsb::kReadUnreadable, "READ: a profile over the cap is unreadable");
		d.files[P] = std::string(hsb::kMaxProfileBytes, ' ');
		r = hsb::ProfileRead(d, s);
		Expect(r.ok && r.payload.size() == hsb::kMaxProfileBytes && hsb::kMaxProfileBytes > hsb::kMaxShareBytes,
			"READ: a profile at the profile cap reads whole, larger than any share file");
		for (const std::string* nul : {&zeros, &embedded}) {
			d.files[P] = *nul;
			r = hsb::ProfileRead(d, s);
			Expect(!r.ok && r.payload == hsb::kReadDamaged && d.At(P) == *nul && d.writes == 0 && d.moves == 0,
				"READ: a profile with a NUL byte (zero-filled, or one inside) is damaged, not empty, and left alone");
		}
		s.held = true;
		d.files[P] = good;
		r = hsb::ProfileRead(d, s);
		Expect(r.ok && !s.held, "READ: a new visit clears the hold");
		s.held = true;
		d.files.erase(P);
		r = hsb::ProfileRead(d, s);
		Expect(!r.ok && r.payload == hsb::kReadMissing && !s.held, "READ: a new visit with no profile clears an earlier visit's hold, so it can start fresh");
	}

	// PROFILE WRITE
	{
		FakeDisk d;
		hsb::ProfileState s;
		d.noDir = true;
		auto r = hsb::ProfileWrite(d, s, good);
		Expect(r.ok && d.At(P) == good && d.files.count(B) == 0, "WRITE: the folder is made first, and a first profile needs no backup");
		r = hsb::ProfileWrite(d, s, "second");
		Expect(r.ok && d.At(P) == "second" && d.At(B) == good, "WRITE: the old profile goes to the backup first");

		d.unwritable.insert(B);
		r = hsb::ProfileWrite(d, s, "third");
		Expect(!r.ok && r.payload == hsb::kProfileBackupFailed && d.At(P) == "second" && d.At(B) == good,
			"WRITE: when the backup fails, nothing is written");
		d.unwritable = {P};
		r = hsb::ProfileWrite(d, s, "third");
		Expect(!r.ok && r.payload == hsb::kProfileFailed && d.At(P) == "second" && d.At(B) == "second",
			"WRITE: when the profile write fails, the profile is as it was and the backup holds it too");
		d.unwritable.clear();

		const int before = d.writes;
		d.files[P] = "second";
		d.files[B] = good;
		d.unreadable.insert(P);
		r = hsb::ProfileWrite(d, s, "third");
		Expect(!r.ok && r.payload == hsb::kReadUnreadable && d.At(P) == "second" && d.At(B) == good && d.writes == before,
			"WRITE: a profile that cannot be read whole is never backed up or replaced");
		d.unreadable.clear();
		d.unknown.insert(P);
		d.files.erase(P);
		r = hsb::ProfileWrite(d, s, "third");
		Expect(!r.ok && r.payload == hsb::kReadUnreadable && d.files.count(P) == 0 && d.At(B) == good && d.writes == before,
			"WRITE: a profile the system cannot confirm missing is never written over");
		d.unknown.clear();
		for (const std::string* nul : {&zeros, &embedded}) {
			d.files[P] = *nul;
			r = hsb::ProfileWrite(d, s, "third");
			Expect(!r.ok && r.payload == hsb::kReadDamaged && d.At(P) == *nul && d.At(B) == good && d.writes == before,
				"WRITE: a profile with a NUL byte is never copied over the good backup or saved over");
		}
		d.files[P] = good;
		for (const ProfileFile gate : {P, B}) {
			d.gated = {gate};
			r = hsb::ProfileWrite(d, s, "third");
			Expect(!r.ok && d.At(P) == good && d.writes == before, "WRITE: a file the gate refuses is never written");
		}
		d.gated.clear();
		r = hsb::ProfileWrite(d, s, std::string(hsb::kMaxProfileBytes + 1, ' '));
		Expect(!r.ok && d.At(P) == good && d.writes == before, "WRITE: a profile over the cap is refused");
		{
			FakeDisk c;
			hsb::ProfileState cs;
			const std::string full(hsb::kMaxProfileBytes, 'a');
			c.files[P] = full;
			r = hsb::ProfileWrite(c, cs, std::string(hsb::kMaxProfileBytes, 'b'));
			Expect(r.ok && c.At(B) == full && c.At(P) == std::string(hsb::kMaxProfileBytes, 'b'),
				"WRITE: a profile at the cap is written, and an old one at the cap is backed up");
		}
		s.held = true;
		r = hsb::ProfileWrite(d, s, "third");
		Expect(!r.ok && r.payload == hsb::kProfileHeld && d.At(P) == good && d.At(B) == good && d.writes == before,
			"WRITE: after a failed set-aside nothing is written");
	}

	// PROFILE BAD
	{
		FakeDisk d;
		hsb::ProfileState s;
		auto r = hsb::ProfileSetAside(d, s);
		Expect(r.ok && !s.held && d.moves == 0, "BAD: with no profile there is nothing to set aside");
		d.files[P] = damaged;
		r = hsb::ProfileSetAside(d, s);
		Expect(r.ok && !s.held && d.files.count(P) == 0 && d.At(X) == damaged, "BAD: the damaged profile becomes the bad copy");

		d.files[P] = "damaged again";
		r = hsb::ProfileSetAside(d, s);
		Expect(!r.ok && r.payload == hsb::kProfileBadExists && s.held && d.At(X) == damaged && d.At(P) == "damaged again",
			"BAD: an earlier bad copy is never replaced, and the new damaged profile stays where it is");

		FakeDisk f;
		hsb::ProfileState t;
		f.files[P] = damaged;
		f.moveFails = true;
		r = hsb::ProfileSetAside(f, t);
		Expect(!r.ok && r.payload == hsb::kProfileFailed && t.held && f.At(P) == damaged && f.files.count(X) == 0,
			"BAD: a rename that fails leaves the profile in place and holds writes");
		f.moveFails = false;
		r = hsb::ProfileSetAside(f, t);
		Expect(r.ok && !t.held && f.At(X) == damaged, "BAD: a set-aside that works clears the hold");

		for (const ProfileFile gate : {P, X}) {
			FakeDisk g;
			hsb::ProfileState u;
			g.files[P] = damaged;
			g.gated = {gate};
			r = hsb::ProfileSetAside(g, u);
			Expect(!r.ok && r.payload == hsb::kProfileFailed && u.held && g.At(P) == damaged && g.moves == 0, "BAD: a file the gate refuses is never moved");
		}
		FakeDisk h;
		hsb::ProfileState v;
		h.unknown.insert(P);
		h.moveFails = true;
		r = hsb::ProfileSetAside(h, v);
		Expect(!r.ok && v.held, "BAD: a profile the system cannot confirm missing must move before writes go on");
	}

	// Review A3's case: a damaged profile, a good backup, and a set-aside that fails because a
	// bad copy is already there or the rename fails. No save may touch any of the three files.
	for (const bool exists : {true, false}) {
		FakeDisk d;
		hsb::ProfileState s;
		d.files[P] = damaged;
		d.files[B] = good;
		if (exists) d.files[X] = "older damaged";
		else d.moveFails = true;
		auto r = hsb::ProfileRead(d, s);
		Expect(r.ok && r.payload == damaged, "A3: the damaged profile reads (the movie finds it does not parse)");
		r = hsb::ProfileSetAside(d, s);
		Expect(!r.ok && r.payload == (exists ? hsb::kProfileBadExists : hsb::kProfileFailed), "A3: the set-aside fails and says why");
		for (int save = 0; save < 2; ++save) {
			r = hsb::ProfileWrite(d, s, "starter pills plus one change");
			Expect(!r.ok && r.payload == hsb::kProfileHeld, "A3: every save in that visit is refused");
		}
		Expect(d.At(P) == damaged && d.At(B) == good && d.At(X) == (exists ? "older damaged" : "<none>") && d.writes == 0,
			"A3: the damaged profile, the good backup and the earlier bad copy are all unchanged");
		r = hsb::ProfileRead(d, s);
		Expect(r.ok && r.payload == damaged && !s.held, "A3: the next visit reads the same damaged profile and tries again");
		d.files.erase(X);
		d.moveFails = false;
		r = hsb::ProfileSetAside(d, s);
		Expect(r.ok && d.At(X) == damaged && d.files.count(P) == 0, "A3: once the way is clear, the damaged profile is set aside");
		r = hsb::ProfileWrite(d, s, "fresh");
		Expect(r.ok && d.At(P) == "fresh" && d.At(B) == good && d.At(X) == damaged, "A3: then saving starts fresh and the good backup is still there");
	}

	// A zero-filled profile after a power loss: it is damaged, set aside, and the good backup stays.
	{
		FakeDisk d;
		hsb::ProfileState s;
		d.files[P] = zeros;
		d.files[B] = good;
		auto r = hsb::ProfileRead(d, s);
		Expect(!r.ok && r.payload == hsb::kReadDamaged, "zeros: the profile reads as damaged, not as no profile");
		r = hsb::ProfileWrite(d, s, "fresh");
		Expect(!r.ok && d.At(P) == zeros && d.At(B) == good, "zeros: a save before the set-aside is refused and the backup stays");
		r = hsb::ProfileSetAside(d, s);
		Expect(r.ok && d.At(X) == zeros, "zeros: the zero-filled file is kept as the bad copy");
		r = hsb::ProfileWrite(d, s, "fresh");
		Expect(r.ok && d.At(P) == "fresh" && d.At(B) == good, "zeros: the first save after it needs no backup and keeps the good one");
		r = hsb::ProfileWrite(d, s, "fresh again");
		Expect(r.ok && d.At(P) == "fresh again" && d.At(B) == good && d.At(X) == zeros, "zeros: so does every later save in that visit");
	}

	// Review A4: an empty or blank profile (a crash between truncate and write, a sync conflict,
	// a hand edit) is a fresh start. It is never copied over the backup, and no save in that
	// visit rotates the last good copy out of it.
	Expect(hsb::ProfileBlank("") && hsb::ProfileBlank(" \t\r\n") && !hsb::ProfileBlank(" {") && !hsb::ProfileBlank("\v") && !hsb::ProfileBlank(zeros),
		"blank: only JSON whitespace is blank, and a NUL byte is not");
	for (const std::string& blank : {std::string(), std::string(" \t\r\n \r\n")}) {
		FakeDisk d;
		hsb::ProfileState s;
		d.files[P] = blank;
		d.files[B] = good;
		auto r = hsb::ProfileRead(d, s);
		Expect(r.ok && r.payload == blank && s.keepBackup && !s.held, "blank: the profile reads, and the visit keeps the backup");
		for (const char* save : {"first", "second", "third"}) {
			r = hsb::ProfileWrite(d, s, save);
			Expect(r.ok && d.At(P) == save && d.At(B) == good && d.files.count(X) == 0, "blank: every save in that visit keeps the good backup");
		}
		r = hsb::ProfileRead(d, s);
		Expect(r.ok && r.payload == "third" && !s.keepBackup, "blank: the next visit loads the saved pills");
		r = hsb::ProfileWrite(d, s, "fourth");
		Expect(r.ok && d.At(P) == "fourth" && d.At(B) == "third", "blank: and backs them up as usual");
	}
	{
		FakeDisk d;
		hsb::ProfileState s;
		d.files[P] = "";
		auto r = hsb::ProfileWrite(d, s, "first");
		Expect(r.ok && d.At(P) == "first" && d.files.count(B) == 0, "blank: an empty old profile is never copied to the backup");
		d.files[P] = " \r\n";
		d.files[B] = good;
		r = hsb::ProfileWrite(d, s, "second");
		Expect(r.ok && d.At(P) == "second" && d.At(B) == good, "blank: a blank old profile never replaces a good backup");
	}

	// A missing profile with a backup there (removed by hand or by a tool): the backup stays for
	// the visit. A first visit has none, so its second save makes one as before.
	{
		FakeDisk d;
		hsb::ProfileState s;
		d.files[B] = good;
		auto r = hsb::ProfileRead(d, s);
		Expect(!r.ok && r.payload == hsb::kReadMissing && s.keepBackup, "missing: a visit with no profile and a backup keeps it");
		for (const char* save : {"first", "second"}) {
			r = hsb::ProfileWrite(d, s, save);
			Expect(r.ok && d.At(P) == save && d.At(B) == good, "missing: each save in that visit keeps the good backup");
		}
		FakeDisk e;
		hsb::ProfileState t;
		r = hsb::ProfileRead(e, t);
		Expect(!r.ok && r.payload == hsb::kReadMissing && !t.keepBackup, "missing: a first visit has no backup to keep");
		r = hsb::ProfileWrite(e, t, "first");
		Expect(r.ok && e.files.count(B) == 0, "missing: its first save needs no backup");
		r = hsb::ProfileWrite(e, t, "second");
		Expect(r.ok && e.At(P) == "second" && e.At(B) == "first", "missing: its second save backs up the first");
		FakeDisk f;
		hsb::ProfileState u;
		f.unknown.insert(B);
		r = hsb::ProfileRead(f, u);
		r = hsb::ProfileWrite(f, u, "first");
		r = hsb::ProfileWrite(f, u, "second");
		Expect(r.ok && u.keepBackup && f.files.count(B) == 0 && f.At(P) == "second",
			"missing: a backup the system cannot confirm missing is kept, never written over");
	}

	// After a set-aside the backup may hold the player's last good pills: the visit keeps it,
	// whether the damaged profile had a NUL byte or did not parse.
	for (const std::string* bad : {&damaged, &zeros}) {
		FakeDisk d;
		hsb::ProfileState s;
		d.files[P] = *bad;
		d.files[B] = good;
		auto r = hsb::ProfileRead(d, s);
		r = hsb::ProfileSetAside(d, s);
		Expect(r.ok && s.keepBackup && !s.held && d.At(X) == *bad, "set aside: the visit keeps the backup");
		for (const char* save : {"first", "second", "third"}) {
			r = hsb::ProfileWrite(d, s, save);
			Expect(r.ok && d.At(P) == save && d.At(B) == good && d.At(X) == *bad, "set aside: each save keeps the good backup and the bad copy");
		}
		FakeDisk e;
		hsb::ProfileState t;
		e.files[P] = *bad;
		r = hsb::ProfileRead(e, t);
		r = hsb::ProfileSetAside(e, t);
		Expect(r.ok && !t.keepBackup, "set aside: with no backup there is none to keep");
		r = hsb::ProfileWrite(e, t, "first");
		r = hsb::ProfileWrite(e, t, "second");
		Expect(r.ok && e.At(B) == "first" && e.At(X) == *bad, "set aside: so the second save backs up the first");
	}

	// The plugin holds writes on its own after a read that failed or found a NUL byte, so a
	// save the movie should never send still changes nothing.
	for (int how = 0; how < 3; ++how) {
		FakeDisk d;
		hsb::ProfileState s;
		const std::string old = how == 2 ? zeros : good;
		d.files[P] = old;
		d.files[B] = good;
		if (how == 0) d.unreadable.insert(P);
		if (how == 1) d.gated.insert(P);
		auto r = hsb::ProfileRead(d, s);
		Expect(!r.ok && s.held && !s.keepBackup, "held: a read that fails, is gated or finds a NUL byte holds writes");
		d.unreadable.clear();
		d.gated.clear();
		r = hsb::ProfileWrite(d, s, "starter pills");
		Expect(!r.ok && r.payload == hsb::kProfileHeld && d.At(P) == old && d.At(B) == good && d.writes == 0 && d.moves == 0,
			"held: a save after it changes nothing, even once the profile could be read");
	}
}

// ---- tree scan ----------------------------------------------------------------------------

static const std::set<std::string>& VanillaEvents()
{
	// Every name is sent by the vanilla spaceship editor scripts with the same parameters.
	static const std::set<std::string> names = {
		"ShipEditor_ChangeModuleCategory", "ShipEditor_OnColorPickerControlChanged", "ShipEditor_OnColorPickerTabChanged",
		"ShipEditor_OnColorSliderMouseInput", "ShipEditor_OnFlightCheckTabChanged", "ShipEditor_OnHintButtonActivated",
		"ShipEditor_OnWeaponGroupChanged",
		"ShipEditor_OnRecentColorSwatchClicked", "ShipEditor_PreviewShipPart", "ShipEditor_SelectedShipPart",
	};
	return names;
}

static void ScanTree(const fs::path& root)
{
	const std::string retiredA = std::string("HU") + "SD";
	const std::string retiredB = std::string("rs") + "chr";
	const std::string userDir = std::string("C:") + "\\Users";
	// A repeating timer API, not a clock read (get + Timer).
	const std::string timeout = std::string("set") + "Timeout";
	const std::string interval = std::string("set") + "Interval";
	const std::string newTimer = std::string("new ") + "Timer";
	const std::string utilsTimer = std::string("utils.") + "Timer";
	const std::string glow = std::string("Glow") + "Filter";
	const std::string shipEdit = std::string("Ship") + "Editor_";
	const std::string shipBuild = std::string("Ship") + "Builder_";
	const std::string dispatch = std::string("dispatch") + "Event";
	const std::string del = std::string("Delete") + "File";
	const std::string move = std::string("Move") + "File";
	const std::string copy = std::string("Copy") + "File";
	const std::string rmdir = std::string("Remove") + "Directory";
	const std::string files = std::string("std::") + "filesystem";
	const std::string wideOpen = std::string("_wf") + "open_s";
	const std::string stream = std::string("of") + "stream";
	const std::string mouseListen = std::string("addEventListener(") + "MouseEvent";
	const std::string mojibake = std::string("\xC3\xA2\xE2\x82\xAC");
	std::error_code err;
	if (!fs::exists(root, err)) {
		Expect(false, "scan root exists");
		return;
	}
	std::size_t scanned = 0;
	for (auto it = fs::recursive_directory_iterator(root, fs::directory_options::skip_permission_denied, err);
		it != fs::recursive_directory_iterator(); it.increment(err)) {
		if (err) break;
		if (!it->is_regular_file()) continue;
		const std::string body = ReadFile(it->path());
		if (HasNul(body)) continue;
		++scanned;
		const std::string rel = it->path().lexically_normal().generic_string();
		const std::string name = it->path().filename().string();
		const bool test = Has(rel, "/tests/");
		const bool plugin = name == "probe.cpp" || name == "hsb_win32_files.h";
		// Its setup writes and clears files in its own temp folder (checked in CheckPlugin).
		const bool diskTest = test && name == "profile_disk_test.cpp";
		const bool horizonMovie = name.size() > 3 && name.substr(name.size() - 3) == ".as" && name != "document_splice.as" &&
			name != "HorizonShipBuilderProbe.as";
		auto fail = [&](const std::string& why) { Expect(false, rel + ": " + why); };
		if (Has(body, retiredA) || Has(body, retiredB)) fail("retired name");
		if (Has(body, userDir)) fail("a private user folder path");
		if (Has(body, mojibake)) fail("mojibake");
		if (body.size() >= 3 && body.compare(0, 3, "\xEF\xBB\xBF") == 0) fail("a UTF-8 byte order mark");
		if (Has(body, timeout) || Has(body, interval) || Has(body, newTimer)) fail("a timer call");
		for (std::size_t at = body.find(utilsTimer); at != std::string::npos; at = body.find(utilsTimer, at + 1)) {
			const std::size_t ev = at + utilsTimer.size();
			if (ev + 5 <= body.size() && body.compare(ev, 5, "Event") == 0) continue;
			fail("a timer call");
			break;
		}
		if (Has(body, glow)) fail("a glow filter");
		for (std::size_t at = body.find(shipEdit); at != std::string::npos; at = body.find(shipEdit, at + 1)) {
			std::size_t end = at + shipEdit.size();
			while (end < body.size() && ((body[end] >= 'A' && body[end] <= 'Z') || (body[end] >= 'a' && body[end] <= 'z'))) ++end;
			const std::string event = body.substr(at, end - at);
			if (!horizonMovie && !test && name != "README_P0.md") fail("an editor event name outside the movie");
			else if (!test && !VanillaEvents().count(event)) fail("an editor event the vanilla menu does not send: " + event);
		}
		for (std::size_t at = body.find(shipBuild); at != std::string::npos; at = body.find(shipBuild, at + shipBuild.size())) {
			const bool logName = at >= 7 && body.compare(at - 7, 7, "Horizon") == 0;
			if (!logName && !test) fail("a builder event name");
		}
		if (Has(body, dispatch) && name != "HorizonShipBuilder.as" && !test) fail("an event dispatch outside the hub");
		if ((Has(body, del) || Has(body, rmdir)) && !diskTest) fail("a delete call");
		if ((Has(body, move) || Has(body, copy)) && !plugin && !test) fail("a file move or copy outside the plugin");
		if (Has(body, files) && !test) fail("std::filesystem outside the test");
		if ((Has(body, wideOpen) || Has(body, stream)) && !plugin && !diskTest) fail("a file writer outside the plugin");
		if (horizonMovie && Has(body, mouseListen)) fail("a Scaleform mouse listener on a Horizon control");
	}
	Expect(scanned > 30, "the scan reads the tree");
}

// True when the line uses the field itself, not a longer name such as this.faceTries.
static bool UsesField(const std::string& line, const std::string& field)
{
	for (std::size_t at = line.find(field); at != std::string::npos; at = line.find(field, at + 1)) {
		const std::size_t next = at + field.size();
		const char c = next < line.size() ? line[next] : ' ';
		const bool ident = (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_';
		if (!ident) return true;
	}
	return false;
}

// Lines that build log text may carry candidate tags and metrics, never a face name.
// Exception: font readbacks (FONT clone, FONT field, FONT face read=/fbRead=) are built away
// from the note line and log only with FontStrip=1 (pinned in CheckMovie); the FONT face line
// names the asked faces by index only.
static bool NotesHideFaces(const std::string& source)
{
	std::istringstream in(source);
	std::string line;
	while (std::getline(in, line)) {
		const bool logs = Has(line, "note(") || Has(line, "report +=") || Has(line, "var report") || Has(line, "lines.push(");
		if (!logs) continue;
		if (Has(line, "FACES") || Has(line, "names[") || Has(line, "labelFace") || Has(line, "fieldFace(") || Has(line, ".font") ||
			UsesField(line, "kit.face") || UsesField(line, "this.face") || UsesField(line, "kit.boldFace"))
			return false;
	}
	return true;
}

// ---- movie pins ---------------------------------------------------------------------------------

static void CheckMovie(const fs::path& root)
{
	const fs::path as = root / "actionscript";
	const std::string hub = ReadFile(as / "HorizonShipBuilder.as");
	const std::string box = ReadFile(as / "HsbBox.as");
	const std::string browser = ReadFile(as / "HsbBrowser.as");
	const std::string settings = ReadFile(as / "HsbSettings.as");
	const std::string colors = ReadFile(as / "HsbColors.as");
	const std::string editor = ReadFile(as / "HsbPillEditor.as");
	const std::string kit = ReadFile(as / "HsbKit.as");
	const std::string splice = ReadFile(as / "document_splice.as");
	Expect(!hub.empty() && !box.empty() && !browser.empty() && !settings.empty() && !colors.empty() && !kit.empty() && !splice.empty(), "movie sources read");
	Expect(!Has(settings, "Exo  2") && Has(settings, "Exo 2"), "the French font help text uses one space in Exo 2");
	Expect(Has(FunctionBody(browser, "learn", "internal"), "if(this.classLetter(kept)) { row.cls = kept; }") &&
			!Has(FunctionBody(browser, "learn", "internal"), "if(!sawClass) { row.cls = \"\"; }") &&
			Has(FunctionBody(browser, "applyKnownClass"), "An empty card class must not hide a letter the plugin index stored."),
		"a card with no $CLASS does not wipe a class letter already stored from the plugin index");

	Expect(Has(hub, "internal static const VERSION:String = \"0.2.0.0\";") && Has(hub, "this.note(\"BUILDER \" + VERSION"), "the movie is 0.2.0.0");
	Expect(!Has(hub, "\"0.1.1.0\"") && !Has(hub, "\"0.1.0.0\""), "no stale movie version");

	// The p5 fix: no Horizon control waits for a Scaleform mouse event. Boxes take Scaleform hit
	// tests (so the engine sees UI under the cursor) and the hub hit-tests fed points itself.
	Expect(InOrder(box, {"this.mouseEnabled = true;", "this.mouseChildren = false;"}), "a Horizon box is one hit target");
	Expect(!Has(box, "buttonMode"), "a plain Horizon box stays a mouse target and is not itself a button");
	Expect(InOrder(hub, {"this.mouseEnabled = false;", "this.mouseChildren = true;"}), "the hub itself takes no hits");
	Expect(Has(FunctionBody(hub, "onToken"), "if(kind == \"M\" && bits.length >= 4)") && Has(FunctionBody(hub, "onToken"), "if(kind == \"W\" && bits.length >= 4)") &&
		Has(FunctionBody(hub, "onToken"), "if(kind == \"K\") { this.onKey(param1.substring(2)); return; }") &&
		Has(FunctionBody(hub, "onToken"), "if(kind == \"C\" && bits.length >= 2) { this.onChar(int(bits[1])); return; }"),
		"the movie reads every feed token the plugin writes");
	Expect(Has(FunctionBody(hub, "pushState"),
			R"AS("STATE capture=" + (this.capturing() ? 1 : 0) + " text=" + (this.textOwner != null ? 1 : 0) + " arrange=" + (arranging ? 1 : 0) + " stage=" + w + "x" + h + " view=" + this.viewText() + " keys=" + (hotkeys && this.keyArrange != "0" ? 1 : 0) + " hide=" + (hotkeys ? this.keyCode(this.keyHide) : 0) + " find=" + (hotkeys ? this.keyCode(this.keyFind) : 0) + " assign=" + (hotkeys && this.assignOn ? this.keyCode(this.keyAssign) : 0) + " wheel=" + this.wheelOurs();)AS") &&
			Has(FunctionBody(hub, "wheelOurs"), "return this.hangar != null && this.hangar.showing ? 0 : 1;"),
		"STATE carries every field the plugin reads");
	{
		// Horizon's hotkeys stand aside while the player types a ship name or Horizon is not drawn.
		Expect(Has(FunctionBody(hub, "pushState"), "var hotkeys:Boolean = this.hotkeysAllowed();") &&
			FunctionBody(hub, "hotkeysAllowed") == R"AS(private function hotkeysAllowed():Boolean
      {
         if(this.conflict || this.kit == null) { return false; }
         if(this.nativeOn("ShipRename_mc") || this.nativeOn("HangarInfoPanel_mc")) { return false; }
         if(this.nativeOn("ExitConfirmation_mc")) { return false; }
         var focus:InteractiveObject = stage != null ? stage.focus : null;
         var field:TextField = focus as TextField;
         if(field != null && field.type == TextFieldType.INPUT && !this.contains(field)) { return false; }
         return true;
      }
)AS",
			"hide, find and Arrange keys reach the game while a vanilla text field, the rename screen or the exit question is up");
		Expect(InOrder(FunctionBody(hub, "onKey"), {"if(!this.hotkeysAllowed()) { return; }", "if(param1 == \"open\")", "if(param1 == \"hide\")", "if(param1 == \"find\""}),
			"a hotkey token that arrives late is ignored when hotkeys stand aside");
	}
	Expect(FunctionBody(hub, "wantsStick", "public") == R"AS(public function wantsStick(param1:Boolean = false, param2:uint = 0):Boolean
      {
         var held:Boolean = this.capturing();
         if(!param1 || (param2 != STICK_DOWN && param2 != STICK_UP)) { return held; }
         if(held)
         {
            if(this.browserKeys() && this.topPop() == null && !this.popDue && !(this.arrange != null && this.arrange.visible) && this.textOwner == null) { this.browser.stickStep(param2 == STICK_DOWN ? 1 : -1); }
            return true;
         }
         // The weapon list still takes the step. Marking repaints the highlight on that step,
         // not on a frame, and the step is not consumed here.
         if(this.flight != null && this.flight.weaponsOn) { this.mark("Flight"); }
         return this.browserStep(param2 == STICK_DOWN ? 1 : -1,true);
      }
)AS", "the stick is consumed only while Horizon captures, or for a step the parts list took or had just taken; a weapon-list step is repainted and still reaches the game");
	// The game's own values for a stick step (Shared.BSInputDefines), and the two
	// arguments are optional so a movie spliced with the earlier line still runs.
	Expect(Has(hub, "private static const STICK_UP:uint = 1;") && Has(hub, "private static const STICK_DOWN:uint = 3;"),
		"a stick step up is 1 and a step down is 3, as the game sends them");
	{
		hsb::InputState st = hsb::ParseState("STATE capture=0 text=1 arrange=1 stage=1920x1080 view=0,0,1920,1080 keys=0 hide=72 find=0", hsb::InputState{});
		Expect(!st.capture && st.text && st.arrange && !st.arrangeKey && st.hideChar == 72 && st.findChar == 0, "the plugin reads the movie's STATE format");
	}
	const std::string hot = FunctionBody(hub, "hotText");
	Expect(Has(hot, "if(this.conflict || this.kit == null) { return \"none\"; }") && Has(hot, "if(this.capturing()) { return \"all\"; }") &&
		Has(hot, "out.join(\";\")"), "HOT is none when stood down, all while capturing, else the shown boxes");
	Expect(Has(FunctionBody(hub, "capturing", "internal"), "this.browserKeys()") && Has(FunctionBody(hub, "browserKeys"), "this.browser.keysHeld && this.shown(\"Browser\") && !this.folded(\"Browser\")") &&
			Has(browser, "internal function get keysHeld():Boolean\n      {\n         return this.grid || this.keyRow.length > 0;\n      }"),
		"the category grid, and the keys on a Moved-here row, capture input");
	Expect(FunctionBody(hub, "wantsEvent", "public") == R"AS(public function wantsEvent(param1:String, param2:Boolean):Boolean
      {
         this.settle();
         var capture:Boolean = this.capturing();
         if(this.debugOn) { this.note("INPUT ev=" + param1 + " down=" + (param2 ? 1 : 0) + " cap=" + (capture ? 1 : 0) + " text=" + (this.textOwner != null ? 1 : 0) + " sinceText=" + (this.frame() - this.lastTextEnd)); }
         if(param2 && !capture && (param1 == "Down" || param1 == "Up") && this.browserStep(param1 == "Down" ? 1 : -1,false))
         {
            // The press is Horizon's, and so is its release.
            this.heldEvents[param1] = this.frame();
            return true;
         }
         // The controller's Assign button, while the bar shows ASSIGN. The press is
         // Horizon's, and so is its release; at any other time it is the game's.
         if(param2 && !capture && this.assignOn && param1.length > 0 && param1 == this.padAssignEvent && this.hotkeysAllowed())
         {
            this.heldEvents[param1] = this.frame();
            this.note("ASSIGN by=pad");
            this.openAssign();
            return true;
         }
         // Just after a text field ended, its Enter or Esc is still the field's (TEXT_GRACE).
         var open:Boolean = capture || this.textGrace(param1);
         if(param2)
         {
            this.heldEvents[param1] = open ? this.frame() : -1;
            // A popup that is asked for and not built yet takes the press and does nothing.
            if(capture && !this.popDue) { this.padEvent(param1); }
            return open;
         }
         var pressed:int = this.heldEvents[param1] != null ? int(this.heldEvents[param1]) : -1;
         delete this.heldEvents[param1];
         var held:Boolean = pressed >= 0;
         if(!capture) { return held || open; }
         if(!held || this.popDue) { return true; }
         // The same key press may also have arrived as a DLL key token (cancelTop/acceptTop
         // stamp the frame), so a release acts only when nothing acted since its press.
         // A press in the text grace belongs to the field that just ended (inside a popup the
         // capture stays on), so it must not also cancel or accept the popup and drop a draft.
         var late:Boolean = pressed - this.lastTextEnd <= TEXT_GRACE;
         if(param1 == "Escape" || param1 == "Cancel") { if(this.lastCancel < pressed && !late) { this.cancelTop("pad"); } return true; }
         if(param1 == "Accept" || param1 == "Enter") { if(this.lastOk < pressed && !late) { this.acceptTop("pad"); } return true; }
         return true;
      }
)AS", "controller events are consumed only while Horizon captures (or in the text grace after a field ends, a Down the parts list took, or the Assign button while ASSIGN is on the bar), Accept and Cancel act once on release");
	Expect(Has(FunctionBody(hub, "cancelTop", "internal"), "if(this.popDue || this.frame() - this.lastCancel < DOUBLE_FRAMES) { return; }") &&
		Has(FunctionBody(hub, "acceptTop", "internal"), "if(this.popDue || this.frame() - this.lastOk < DOUBLE_FRAMES) { return; }"), "a cancel or accept acts once per press, and not at all while a popup is asked for and not built yet");
	Expect(Has(FunctionBody(hub, "cancelTop", "internal"), "if(this.browserKeys()) { this.browser.releaseKeys(\"cancel\"); }") &&
			InOrder(FunctionBody(browser, "releaseKeys", "internal"), { "this.endKeys(param1);", "this.closeGrid();" }) && !Has(FunctionBody(browser, "releaseKeys", "internal"), "return"),
		"Esc closes the category grid and gives the keys back from a Moved-here row, whichever is on");
	// Find makes the movie capture every press and key, so it may never outlive its field on
	// screen: folding or hiding the browser, opening a popup or pressing elsewhere ends it.
	Expect(Has(FunctionBody(browser, "endFind", "internal"), "if(this.findOn) { this.stopFind(); }") &&
			InOrder(FunctionBody(hub, "paint"), {"if(!this.browser.visible || this.browser.collapsed)", "this.browser.endFind(\"hidden\");", "this.browser.endKeys(\"hidden\");"}) &&
			InOrder(FunctionBody(hub, "openPop", "internal"), {"if(this.browser != null) { this.browser.endFind(\"popup\"); }", "this.pops.push(param1);"}) &&
			InOrder(FunctionBody(hub, "onPointer"), {"this.browser.releaseKeys(\"press outside\");",
				"if(top == null && this.textOwner == this.browser && !this.browser.contains2(param2,param3)) { this.browser.endFind(\"press outside\"); }",
				"var target:HsbBox = this.boxAt(param2,param3);"}),
		"Find ends when the browser folds or hides, a popup opens or a press lands outside the browser");

	// Vanilla panels stay alive: alpha 0 and no mouse, never invisible, moved or reparented.
	const std::string cover = FunctionBody(hub, "cover");
	Expect(Has(cover, "if(c.alpha != 0) { c.alpha = 0; }") && !Has(cover, "if(c.alpha != Number(row.alpha)) { c.alpha = Number(row.alpha); }") &&
		Has(cover, "(c as DisplayObjectContainer).mouseChildren = param1 == \"ModulePalette_mc\";") &&
		Has(cover, "if(!c.mouseEnabled) { c.mouseEnabled = true; }") && Has(cover, "c.mouseEnabled = row.hit == true;") &&
		Has(cover, "c.alpha = Number(row.alpha);") && !Has(cover, "visible") && !Has(cover, "removeChild") && !Has(cover, "addChild") &&
		!Has(cover, ".x =") && !Has(cover, ".y =") && !Has(hub, "raiseHorizon"),
		"game panels, the parts palette included, are hidden by alpha 0 and restored as found, and the palette stays a mouse target");
	for (const char* clip : {"ModulePalette_mc", "ModuleInfoCard_mc", "CostSummary_mc", "PowerAllocation_mc", "ColorPicker_mc", "FlightCheck_mc"}) {
		Expect(!Has(hub, std::string(clip) + "\"].visible") && !Has(hub, std::string(clip) + ".visible"), std::string("the movie never hides ") + clip);
	}
	Expect(!Has(hub, "aPartList") && !Has(browser, "aPartList = "), "the movie never writes the parts array");
	Expect(CountOf(hub, "BSUIDataManager.dispatchEvent(") == 1 && Has(FunctionBody(hub, "send", "internal"), "BSUIDataManager.dispatchEvent(new CustomEvent(param1,param2));"),
		"every game action goes through one send");
	Expect(Has(FunctionBody(hub, "send", "internal"), "if(this.debugOn) { this.note(\"SEND \" + param1); }"), "sent events are logged only with Probe=1");

	// Backend gaps are marked in the UI.
	Expect(Has(colors, "\"Not in the game: colors go to the parts you selected before Colors\""), "the color target gap is shown");
	Expect(Has(colors, "\"~#\" + HsbKit.hex6("), "a worked-out hex is marked with ~");
	Expect(CountOf(editor, "\"note\":\"No game data\"") == 2, "pill rules without game data are marked");
	Expect(!Has(settings, "\"OPEN FLIGHT CHECK ON ERRORS\"") && !Has(settings, "id:\"checks\"") && !Has(settings, "{p:\"checks\",k:\"flight\""),
		"the locked Flight Check row and its CHECKS page are hidden");

	// Settings and files agree with the plugin.
	{
		const std::string head = "private static const BINDABLE:String = \"";
		const std::size_t at = settings.find(head);
		std::string bindable;
		if (at != std::string::npos) {
			for (std::size_t i = at + head.size(); i < settings.size() && settings[i] != '"'; ++i) {
				if (settings[i] == '\\' && i + 1 < settings.size()) ++i;
				bindable.push_back(settings[i]);
			}
		}
		Expect(bindable == hsb::kBindableKeys, "the movie's key picker binds exactly the keys the plugin accepts");
	}
	Expect(Has(hub, "internal static const PANELS:Array = [\"Power\",\"Module\",\"Credits\",\"Browser\",\"Stats\",\"Hints\",\"Cluster\"];"),
		"the movie's panel ids are the plugin's");
	{
		// Every literal setting the movie writes passes the whitelist with a value of its kind.
		const std::vector<std::string> sources = {hub, browser, settings, ReadFile(as / "HsbPillImport.as")};
		std::set<std::string> found;
		for (const std::string& src : sources) {
			for (std::size_t at = src.find("setSetting(\""); at != std::string::npos; at = src.find("setSetting(\"", at + 1)) {
				const std::size_t s1 = at + 12;
				const std::size_t e1 = src.find('"', s1);
				if (e1 == std::string::npos || src.compare(e1, 3, "\",\"") != 0) continue;
				const std::size_t e2 = src.find('"', e1 + 3);
				if (e2 == std::string::npos) continue;
				const std::string section = src.substr(s1, e1 - s1);
				const std::string key = src.substr(e1 + 3, e2 - e1 - 3);
				const bool concat = e2 + 1 < src.size() && (src[e2 + 1] == ' ' || src[e2 + 1] == '+');
				if (concat && section == "Categories" && key == "Pin") {
					for (int slot = 1; slot <= 4; ++slot) {
						const std::string slotKey = "Pin" + std::to_string(slot);
						hsb::Setting out;
						Expect(hsb::CheckSetting(section, slotKey, "Reactors", out), "the plugin accepts the movie's setting " + section + "." + slotKey);
						found.insert(section + "." + slotKey);
					}
					continue;
				}
				std::string sample = "1";
				if (key == "AccentColor") sample = "3";
				else if (key == "AccentHex") sample = "A1B2C3";
				else if (key == "CardOpacity") sample = "0.85";
				else if (key == "ScreenMargin") sample = "40";
				else if (key == "BrowserWidth") sample = "640";
				else if (key == "BrowserHeight") sample = "926";
				else if (key == "UiScale") sample = "1.10";
				else if (key == "Density") sample = "detailed";
				else if (key == "HideAll" || key == "Find" || key == "Assign") sample = "J";
				else if (key == "Font") sample = "Saira";
				else if (key == "MatchHorizonFont") sample = "0";
				hsb::Setting out;
				Expect(hsb::CheckSetting(section, key, sample, out), "the plugin accepts the movie's setting " + section + "." + key);
				found.insert(section + "." + key);
			}
		}
		for (const char* need : {"Style.AccentColor", "Style.AccentHex", "Style.CardOpacity", "Style.MatchHorizonFont", "Style.Font", "Layout.ScreenMargin", "Layout.UiScale", "Layout.Density",
								 "Layout.GroupByMaker", "Layout.RememberLayout", "Layout.PartMenu", "Notices.ShowConflictNotice", "Keys.HideAll", "Keys.Find", "Keys.Assign"}) {
			Expect(found.count(need) > 0, std::string("the movie still writes ") + need);
		}
		Expect(Has(settings, "h.setSetting(\"Panels\",id,isOpen ? \"1\" : \"0\");") && Has(settings, "h.setSetting(\"Columns\",key,"),
			"panel open state and column sets are still written");
	}
	{
		// The Settings reset writes exactly the whitelist defaults.
		const std::string reset = FunctionBody(settings, "resetAll");
		const std::size_t at = reset.find("var pairs:Array = [");
		std::size_t pairs = 0;
		if (at != std::string::npos) {
			const std::string list = reset.substr(at, reset.find(";\n", at) - at);
			for (std::size_t p = list.find("[\""); p != std::string::npos; p = list.find("[\"", p + 1)) {
				const std::size_t end = list.find("\"]", p);
				if (end == std::string::npos) break;
				std::vector<std::string> parts;
				std::string cell;
				for (std::size_t i = p + 2; i < end; ++i) {
					if (list.compare(i, 3, "\",\"") == 0) {
						parts.push_back(cell);
						cell.clear();
						i += 2;
						continue;
					}
					cell.push_back(list[i]);
				}
				parts.push_back(cell);
				hsb::Setting out;
				Expect(parts.size() == 3 && hsb::CheckSetting(parts[0], parts[1], parts[2], out) && out.isDefault,
					"Settings reset writes the default for " + (parts.size() > 1 ? parts[0] + "." + parts[1] : std::string("?")));
				++pairs;
			}
		}
		// Twenty-one fixed settings (including Style.Compact and the five per-card
		// *Compact overrides) plus Debug ProbeOverlay (off by default).
		Expect(pairs == 24, "Settings reset covers every fixed setting");
	}
	Expect(Has(hub, "private static const FILE_QUEUE_MAX:int = 64;"), "the movie's file queue matches the plugin's cap");
	Expect(Has(FunctionBody(hub, "applyKey"), "case \"keyhide\": this.keyHide = v; this.noteKeys(); break;") && Has(FunctionBody(hub, "applyKey"), "case \"starfiles\":") &&
		Has(FunctionBody(hub, "applyKey"), "if(param1.indexOf(\"panel.\") == 0)") && Has(FunctionBody(hub, "applyKey"), "else if(param1.indexOf(\"col.\") == 0)"),
		"the movie reads the keys the plugin applies");

	// Face proof: mapped names first, measured against a name that cannot exist.
	Expect(Has(hub, "FACES:Array = [\"$NB_Grotesk_Semibold\",\"$MAIN_Font_Bold\",\"$MAIN_Font\"];") &&
		Has(hub, "NO_FACE:String = \"$Horizon_NoSuchFace_x\";") && CountOf(hub, "$Horizon_") == 1, "face candidates are the stock mapped names");
	Expect(Has(hub, "meter.text = \"WWWWWWWW\";") && Has(hub, "meter.text = \"iiiiiiii\";") && Has(hub, "if(wide < narrow * 1.6) { return false; }") &&
		Has(hub, "Math.abs(wide - missWide) < 0.5"), "the movie's face rule matches the twin");
	Expect(Has(hub, "this.pathField([\"ModuleInfoCard_mc\",\"ModuleLabel_mc\",\"text_tf\"])"), "the fallback face is the module name field");
	Expect(Has(FunctionBody(hub, "glyphsOf"), "font.hasGlyphs(GLYPH_PROBE)") && Has(FunctionBody(hub, "embeddedFonts"), "Font.enumerateFonts(false)") &&
		!Has(FunctionBody(hub, "glyphsOf"), "enumerateFonts(true)") &&
		!Has(FunctionBody(hub, "proveFace"), "if(drew)") &&
		Has(FunctionBody(hub, "proveFace"), "this.kit.nativeDraws(label)") &&
		Has(FunctionBody(hub, "proveFace"), "draw = err.errorID == 2077 ? -4 : -2;") &&
		Has(FunctionBody(hub, "chooseListed"), "return {name:name,why:\"glyphs\"};") &&
		Has(FunctionBody(hub, "chooseListed"), "return {name:listed,why:\"glyphs\"};") &&
		Has(FunctionBody(hub, "chooseListed"), "return {name:wide,why:\"width\"};") &&
		!Has(FunctionBody(hub, "chooseListed"), "why:\"listed\"") &&
		Has(FunctionBody(hub, "chooseBold"), "this.styleIsBold(this.styleOfListed(name,param1))") &&
		Has(FunctionBody(hub, "chooseBold"), "this.styleIsBold(style)") &&
		Has(FunctionBody(hub, "styleIsBold"), "param1.toLowerCase().indexOf(\"bold\") >= 0") &&
		Has(FunctionBody(kit, "nativeDraws", "internal"), "return -1;") &&
		Has(FunctionBody(kit, "nativeDraws", "internal"), "if(this.drawBlocked) { return -4; }") &&
		Has(FunctionBody(kit, "nativeDraws", "internal"), "result = this.drawFault(err);") &&
		Has(FunctionBody(kit, "nativeDraws", "internal"), "this.dropPixels(pixels);") &&
		!Has(FunctionBody(kit, "nativeDraws", "internal"), "catch(err:Error)") &&
		Has(FunctionBody(kit, "drawFault", "internal"), "this.drawBlocked = true;") &&
		Has(FunctionBody(kit, "drawFault", "internal"), "return -2;") &&
		Has(FunctionBody(kit, "turnUp", "internal"), "if(this.drawBlocked)") &&
		Has(FunctionBody(hub, "proveFace"), "if(err.errorID == 2077 && this.kit != null) { this.kit.drawBlocked = true; }") &&
		!Has(FunctionBody(kit, "nativeDraws", "internal"), "return true;"),
		"a listed face is ranked by hasGlyphs or width, and draw error 2077 does not count");
	Expect(Has(FunctionBody(kit, "turnUp", "internal"), "if(this.embed)") && Has(FunctionBody(kit, "turnUp", "internal"), "param1.rotation = -90;") &&
		Has(FunctionBody(kit, "turnUp", "internal"), "new BitmapData(") && Has(FunctionBody(kit, "turnUp", "internal"), "this.inked(pixels,INK_COUNT,INK_ALPHA)") &&
		Has(FunctionBody(kit, "turnUp", "internal"), "param1.rotation = 0;") &&
		Has(FunctionBody(kit, "inked", "internal"), "param1.getPixel32(x,y)") &&
		Has(browser, "k.turnUp(label)") && Has(browser, "k.turnUp(count)") &&
		!Has(browser, "label.rotation") && !Has(browser, "count.rotation"),
		"a blank turned-tab picture falls back to an upright label");
	Expect(Has(hub, "this.note(\"FONT try=\" + this.faceTries + \" pick=\" + pick + \" bold=\" + boldOk + \" fallback=\" + fallback + \" list=\" + list + \" body=\" + bodyName + \" why=\" + bodyWhy + \" head=\" + headName + \" headWhy=\" + headWhy + \" draw=\" + this.drawMark(draw));") &&
		Has(FunctionBody(hub, "noteFontList"), "this.note(line);") &&
		Has(FunctionBody(hub, "noteFontList"), "\"FONT list[\" + n + \"]=\" + name + \" type=\" + kind + \" style=\" + style + \" copy=\" + copy") &&
		Has(FunctionBody(hub, "proveFace"), "if(this.faceTries == 1) { listed = this.noteFontList(fonts); }") &&
		Has(FunctionBody(hub, "fontFor"), "kind.toLowerCase() == \"embedded\"") &&
		Has(FunctionBody(hub, "faceBanned"), "param1.indexOf(\"Genesis Controller\") == 0") &&
		Has(FunctionBody(hub, "faceBanned"), "param1 == \"Consolas\" || param1 == \"Handwritten_Institute\"") &&
		Has(FunctionBody(hub, "faceBanned"), "param1.indexOf(\"Univers LT Std 93\") == 0") &&
		Has(FunctionBody(hub, "chooseListed"), "if(this.keepFace(font,param2))") &&
		Has(FunctionBody(hub, "noteFontList"), "if(line.length > 400)") &&
		Has(FunctionBody(hub, "drawMark"), "return \"empty\";") && Has(FunctionBody(hub, "drawMark"), "return \"err\";") &&
		Has(FunctionBody(hub, "drawMark"), "return \"skip\";"),
		"the FONT lines name every embedded face and the chosen body and bold");
	Expect(Has(FunctionBody(hub, "onStage"), "this.note(\"INIT kit begin\");") && Has(FunctionBody(hub, "onStage"), "this.note(\"INIT kit end\");") &&
		Has(FunctionBody(hub, "onStage"), "this.note(\"INIT face begin\");") && Has(FunctionBody(hub, "onStage"), "this.note(\"INIT face end\");") &&
		Has(FunctionBody(hub, "onStage"), "this.note(\"INIT build begin\");") && Has(FunctionBody(hub, "onStage"), "this.note(\"INIT build end\");") &&
		Has(FunctionBody(hub, "onStage"), "this.note(\"FONT err=\" + this.errText(err));") &&
		Has(FunctionBody(hub, "proveFace"), "this.note(\"FONT phase=list begin\");") &&
		Has(FunctionBody(hub, "proveFace"), "this.note(\"FONT phase=glyphs begin\");") &&
		Has(FunctionBody(hub, "proveFace"), "this.note(\"FONT phase=width begin\");") &&
		Has(FunctionBody(hub, "proveFace"), "this.note(\"FONT phase=draw begin\");") &&
		Has(FunctionBody(hub, "proveFace"), "this.note(\"FONT phase=pick begin\");") &&
		Has(FunctionBody(hub, "proveFace"), "this.note(\"FONT err=\" + fault);") &&
		Has(FunctionBody(hub, "proveFaceWidth"), "embeds.push(true);") &&
		Has(FunctionBody(hub, "proveFaceWidth"), "if(candidate.charAt(0) == \"$\") { k++; continue; }") &&
		Has(FunctionBody(hub, "proveFaceWidth"), "boldPick.charAt(0) != \"$\"") &&
		!Has(FunctionBody(hub, "proveFaceWidth"), "nativeDraws") &&
		!Has(FunctionBody(hub, "proveFaceWidth"), "enumerateFonts") &&
		!Has(FunctionBody(hub, "proveFaceWidth"), "hasGlyphs") &&
		Has(hub, "BODY_FACES:Array = [\"NB Grotesk R Semibold\",\"NB Architekt\",\"NB Architekt Light\",\"Roboto Regular\",\"Exo 2 Regular\"];") &&
		Has(hub, "BOLD_FACES:Array = [\"NB Grotesk R Bold\",\"Roboto Bold\",\"Exo 2 Bold\"];") &&
		Has(FunctionBody(hub, "proveFace"), "if(fault.length > 0 && listed == 0)") &&
		Has(FunctionBody(hub, "proveFace"), "this.kit.embed = true;") &&
		Has(FunctionBody(hub, "proveFace"), "var head:Object = this.chooseBold(fonts,noneEmbed);") &&
		Has(FunctionBody(kit, "text", "internal"), "tf.embedFonts = this.face.length > 0 || this.boldFace.length > 0 || this.embed;") &&
		Has(FunctionBody(kit, "refreshFaces", "internal"), "tf.embedFonts = this.face.length > 0 || this.boldFace.length > 0 || this.embed;") &&
		Has(kit, "internal static const FACE:String = \"$Horizon_Font\";") &&
		Has(kit, "internal static const FACE_FALLBACK:String = \"$NB_Grotesk_Semibold\";") &&
		InOrder(FunctionBody(kit, "faceCheck", "internal"), {"tf.embedFonts = true;", "var fmt:TextFormat = new TextFormat(param1,13,TEXT);", "tf.defaultTextFormat = fmt;", "tf.text = \"Ab12 exo\";", "tf.setTextFormat(fmt);"}) &&
		Has(FunctionBody(kit, "faceCheck", "internal"), "shown != \"Times New Roman\"") &&
		Has(FunctionBody(kit, "faceCheck", "internal"), "Math.abs(per - TOFU_PER) >= 0.05") &&
		Has(FunctionBody(kit, "useFace", "internal"), "if(ok) { this.face = this.wantFace; }") &&
		Has(FunctionBody(kit, "useFace", "internal"), "$MAIN_Font_Bold") &&
		Has(FunctionBody(kit, "wantedFace", "internal"), "this.matchHorizon && this.horizonFound") &&
		Has(FunctionBody(kit, "wantedFace", "internal"), "return this.faceOfFont(this.shipFont);") &&
		Has(FunctionBody(hub, "index", "public"), "this.pendingIndex = param1") &&
		Has(hub, "this.browser.applyIndex(this.pendingIndex);") &&
		Has(kit, "internal function fontLive(") &&
		Has(FunctionBody(kit, "faceCheck", "internal"), "$Horizon_NoSuchFace_x") &&
		Has(FunctionBody(kit, "useFace", "internal"), "this.boldFace = \"\";") &&
		Has(FunctionBody(hub, "onStage"), "try { this.kit.useFace(); }") &&
		Has(FunctionBody(hub, "cloneProbe"), "if(this.kit != null && this.kit.faceNote.length > 0) { this.note(this.kit.faceNote); }") &&
		Has(FunctionBody(hub, "cloneExo"), "new TextFormat(HsbKit.FACE,13,0xF2F4F5)") &&
		Has(kit, "private static const TOFU_PER:Number = 6;") &&
		Has(FunctionBody(kit, "retryFace", "internal"), "if(!this.faceFallback) { return false; }") &&
		Has(FunctionBody(kit, "retryFace", "internal"), "if(want[2] != 1) { return false; }") &&
		Has(FunctionBody(kit, "retryFace", "internal"), "this.face = wantName;") && Has(FunctionBody(kit, "retryFace", "internal"), "this.faceFallback = false;") &&
		!Has(FunctionBody(kit, "retryFace", "internal"), "FACE_FALLBACK") &&
		Has(FunctionBody(kit, "useFace", "internal"), "var spare:Array = this.faceCheck(FACE_FALLBACK);") &&
		Has(FunctionBody(kit, "useFace", "internal"), "\" fbOk=\" + spare[2]") &&
		!Has(FunctionBody(kit, "useFace", "internal"), "\"FONT face want=\" + FACE") &&
		Has(FunctionBody(hub, "retryFaces"), "if(this.kit.faceFallback)") &&
		Has(FunctionBody(hub, "retryFaces"), "age >= FACE_RETRY_B_MS") &&
		CountOf(FunctionBody(hub, "retryFaces"), "this.kit.retryFace()") == 1 &&
		Has(FunctionBody(hub, "retryFaces"), "if(stripOn) { this.note(this.kit.faceNote); }") &&
		Has(FunctionBody(hub, "retryFaces"), "if(stripOn2) { this.note(\"FONT face err=\" + this.errText(err2)); }") &&
		CountOf(hub, "this.note(this.kit.faceNote);") == 2 && CountOf(hub, "{ this.note(this.kit.faceNote); }") == 2 &&
		Has(FunctionBody(hub, "cloneProbe"), "if(!this.fontStripOn || param1 == null) { return; }") &&
		Has(FunctionBody(hub, "onStage"), "this.kit.face = \"$MAIN_Font_Bold\";") && Has(FunctionBody(hub, "onStage"), "this.kit.faceFallback = true;") &&
		!Has(FunctionBody(hub, "onStage"), "this.noteFields();") && Has(FunctionBody(hub, "fontProbe"), "try { this.noteFields(); }") && CountOf(hub, "this.noteFields();") == 1 &&
		Has(FunctionBody(kit, "fieldReport", "internal"), "\"FONT field kind=\" + kind + \" font=\" + shown + \" embed=\"") &&
		Has(FunctionBody(hub, "noteFields"), "this.note(\"FONT vanilla font=\" + shown + \" embed=\" + embedBit + \" w=\" + wide + \" n=\" + count);") &&
		InOrder(FunctionBody(hub, "fontProbe"), {"tf.embedFonts = embedOn;", "fmt.size = 13;", "fmt.bold = wantBold;", "fmt.italic = wantBold;", "tf.defaultTextFormat = fmt;", "tf.text = \"Ab12 \" + String(tags[n]);"}) &&
		Has(FunctionBody(hub, "fontProbe"), "this.note(\"FONT probe ask=\" + asked + \" embed=\" + bit + \" bold=\" + boldBit + \" italic=\" + boldBit + \" font=\" + shown + \" w=\" + int(tf.textWidth) + \" n=\" + tf.text.length);") &&
		Has(FunctionBody(hub, "fontProbe"), "if(!this.fontStripOn || this.fontStrip != null) { return; }") &&
		Has(FunctionBody(hub, "fontProbe"), "var span:Number = Number(r.width);") &&
		Has(FunctionBody(hub, "fontProbe"), "try { this.cloneProbe(strip,span); }") &&
		Has(FunctionBody(hub, "cloneProbe"), "if(!this.fontStripOn || param1 == null) { return; }") &&
		Has(FunctionBody(hub, "noteClone"), "\"FONT clone kind=\" + param1 + \" stage=\" + onBit + \" font=\" + this.readFont(param2) + \" w=\" + int(w) + \" n=\" + n + \" per=\" + per") &&
		Has(FunctionBody(hub, "noteClone"), "if(line.length > 440)") &&
		Has(FunctionBody(hub, "cloneC4"), "kind=c4 skip reason=") &&
		Has(FunctionBody(hub, "cloneC4"), "var found:TextField = this.labelIn(inst,\"ModuleLabel_mc\");") &&
		Has(FunctionBody(hub, "cloneC4"), "\" pick=\" + pick + \" field=\" + where") &&
		Has(FunctionBody(hub, "cloneC4"), "this.stopClip(inst);") &&
		Has(FunctionBody(hub, "stopClip"), "if(param1 is MovieClip) { MovieClip(param1).stop(); }") &&
		Has(FunctionBody(hub, "cloneC5"), "kind=c5 skip reason=nomethod") &&
		Has(FunctionBody(hub, "paintDirty"), "if(painted > 0 && !this.fieldsNoted && this.fontStripOn) { this.noteFieldsLate(); }") &&
		Has(FunctionBody(hub, "noteFieldsLate"), "this.fieldsNoted = true;") &&
		Has(FunctionBody(hub, "noteFieldsLate"), "if(!this.fontStripOn || this.cloneCells == null) { return; }") &&
		Has(FunctionBody(hub, "onStage"), "if(this.fontStripOn) { this.fontProbe(); }") &&
		Has(FunctionBody(hub, "onStage"), "var savedDraw:String = err.errorID == 2077 ? \"skip\" : \"na\";") &&
		Has(FunctionBody(hub, "applyKey"), "case \"fontstrip\":") &&
		Has(FunctionBody(hub, "note", "internal"), "this.lines.unshift(\"FONT drop n=\" + this.linesDropped);") &&
		Has(FunctionBody(hub, "takeLines", "public"), "this.linesDropped = 0;") &&
		Has(FunctionBody(hub, "place", "internal"), "var extra:Number = this.fontStripH > band ? this.fontStripH - band + 4 : 0;") &&
		Has(FunctionBody(kit, "button", "internal"), "this.retag(t,\"button\");") &&
		Has(browser, "k.retag(tab,\"tab\");") &&
		Has(FunctionBody(hub, "proveFace"), "if(pick != \"0\") { fallback = 1; }") &&
		InOrder(FunctionBody(hub, "proveFace"), {"this.note(\"FONT err=width \" + this.errText(err));", "pick = \"0\";", "this.kit.face = \"\";", "this.kit.boldFace = \"\";", "this.kit.embed = false;"}) &&
		InOrder(FunctionBody(hub, "onStage"), {"this.note(\"FONT err=width \" + this.errText(err2));", "saved = \"0\";", "this.kit.face = \"\";", "this.kit.boldFace = \"\";", "this.kit.embed = false;"}) &&
		Has(FunctionBody(hub, "onStage"), "var savedFallback:int = saved != \"0\" ? 1 : 0;") &&
		Has(FunctionBody(hub, "onStage"), "this.note(\"BUILDER \" + VERSION + \" gold lrg=0 built=0\");") &&
		Has(FunctionBody(hub, "onStage"), "built = 1;") &&
		Has(FunctionBody(hub, "onStage"), "\" built=\" + built"),
		"a font-proof failure is logged and the builder still starts from the width check");
	// The label path builds its format the way the drawing cells do (c3, exo): one
	// new TextFormat(face,size,color), spacing and alignment, never bold or italic, and no
	// field's own defaultTextFormat copy is ever re-applied (put, refreshFaces or anywhere in the kit).
	Expect(Has(FunctionBody(kit, "labelFormat", "internal"), "var fmt:TextFormat = new TextFormat(param1 != null && param1.length > 0 ? param1 : null,param2,param3);") &&
		Has(FunctionBody(kit, "format", "internal"), "return this.labelFormat(pick,this.size(param1),param2,param4,param5);") &&
		Has(FunctionBody(kit, "freshFormat", "internal"), "return this.labelFormat(this.face,size,color,spacing,align);") &&
		InOrder(FunctionBody(kit, "text", "internal"), {"tf.embedFonts = this.face.length > 0", "var fmt:TextFormat = this.format(param1,param2,param3,param4,param5);", "tf.defaultTextFormat = fmt;", "tf.text = \"\";"}) &&
		InOrder(FunctionBody(kit, "put", "internal"), {"var fmt:TextFormat = this.freshFormat(param1,param3);", "if(same) { return; }", "param1.defaultTextFormat = fmt;", "param1.text = want;", "param1.setTextFormat(fmt);"}) &&
		Has(FunctionBody(kit, "put", "internal"), "param1.text == want") && Has(FunctionBody(kit, "put", "internal"), "String(have.font) == String(fmt.font)") &&
		!Has(FunctionBody(kit, "put", "internal"), "defaultTextFormat = param1.defaultTextFormat") &&
		!Has(FunctionBody(kit, "put", "internal"), "setTextFormat(param1.defaultTextFormat") &&
		CountOf(FunctionBody(kit, "put", "internal"), "setTextFormat(") == 1 && CountOf(FunctionBody(kit, "put", "internal"), "defaultTextFormat = ") == 1 &&
		Has(FunctionBody(kit, "refreshFaces", "internal"), "var fmt:TextFormat = this.freshFormat(tf,-1);") &&
		!Has(FunctionBody(kit, "format", "internal"), ".bold =") && !Has(FunctionBody(kit, "format", "internal"), ".italic =") &&
		!Has(FunctionBody(kit, "labelFormat", "internal"), ".bold =") && !Has(FunctionBody(kit, "labelFormat", "internal"), ".italic =") &&
		!Has(FunctionBody(kit, "freshFormat", "internal"), ".bold =") && !Has(FunctionBody(kit, "freshFormat", "internal"), ".italic =") &&
		!Has(FunctionBody(kit, "put", "internal"), ".bold =") && !Has(FunctionBody(kit, "refreshFaces", "internal"), ".bold =") &&
		!Has(FunctionBody(kit, "refreshFaces", "internal"), ".italic =") && !Has(FunctionBody(kit, "text", "internal"), ".bold =") &&
		NoFlagWrites(FunctionBody(kit, "format", "internal")) && NoFlagWrites(FunctionBody(kit, "labelFormat", "internal")) &&
		NoFlagWrites(FunctionBody(kit, "freshFormat", "internal")) && NoFlagWrites(FunctionBody(kit, "put", "internal")) &&
		NoFlagWrites(FunctionBody(kit, "refreshFaces", "internal")) && NoFlagWrites(FunctionBody(kit, "text", "internal")) &&
		NoFlagWrites(FunctionBody(kit, "fit", "internal")) && NoFlagWrites(FunctionBody(kit, "putCaps", "internal")) &&
		InOrder(FunctionBody(kit, "refreshFaces", "internal"), {"var fmt:TextFormat = this.freshFormat(tf,-1);", "tf.embedFonts = ", "tf.defaultTextFormat = fmt;", "tf.setTextFormat(fmt);"}) &&
		!Has(FunctionBody(kit, "refreshFaces", "internal"), "defaultTextFormat)") && !Has(FunctionBody(kit, "refreshFaces", "internal"), "= tf.defaultTextFormat;") &&
		CountOf(kit, "setTextFormat(") == CountOf(kit, "setTextFormat(fmt);") + CountOf(kit, "setTextFormat(missFmt);") && CountOf(kit, ".defaultTextFormat)") == 0 &&
		CountOf(kit, "= tf.defaultTextFormat;") == 0 && CountOf(kit, "= param1.defaultTextFormat;") == 2 &&
		Has(FunctionBody(kit, "freshFormat", "internal"), "var old:TextFormat = param1.defaultTextFormat;"),
		"labels use the drawing-cell recipe: one new TextFormat(face,size,color), no bold/italic writes, no getter copy re-applied");
	// FontStrip=1 diagnostics: the lbl cell (the real kit path), the c3n/c3g A/B cells and the
	// one-label step trace, all behind the strip gate.
	Expect(Has(FunctionBody(kit, "text", "internal"), "if(this.traceArmed) { this.traceArmed = false; this.traceTf = tf; }") &&
		Has(FunctionBody(kit, "step", "private"), "if(this.traceTf == null || param1 != this.traceTf") &&
		CountOf(hub, "this.kit.armTrace();") == 1 && Has(FunctionBody(hub, "fontProbe"), "if(this.kit != null) { this.kit.armTrace(); }") &&
		CountOf(hub, "this.kit.traceLine()") == 1 &&
		InOrder(FunctionBody(hub, "noteFieldsLate"), {"if(!this.fontStripOn || this.cloneCells == null) { return; }", "var traced:String = this.kit.traceLine();", "if(traced.length > 0) { this.note(traced); }"}) &&
		InOrder(FunctionBody(hub, "cloneLabel"), {"var tf:TextField = this.kit.text(13,HsbKit.TEXT);", "this.kit.retag(tf,\"lbl\");", "this.kit.put(tf,\"Ab12 lbl\");"}) &&
		Has(hub, "CLONE_KINDS:Array = [\"c1\",\"c2\",\"c3\",\"c3n\",\"c3g\",\"c4\",\"c5\",\"exo\",\"lbl\"];") &&
		Has(FunctionBody(hub, "cloneProbe"), "else if(kind == \"c5\") { tf = this.cloneC5(); }") && Has(FunctionBody(hub, "cloneProbe"), "else if(kind == \"exo\") { tf = this.cloneExo(); }") && Has(FunctionBody(hub, "cloneProbe"), "else { tf = this.cloneLabel(); }") &&
		InOrder(FunctionBody(hub, "cloneC3n"), {"var f:TextFormat = new TextFormat(String(FACES[0]),13,0xF2F4F5);", "f.bold = null;", "f.italic = null;", "tf.defaultTextFormat = f;", "tf.text = \"Ab12 c3n\";", "tf.setTextFormat(f);"}) &&
		InOrder(FunctionBody(hub, "cloneC3g"), {"tf.embedFonts = true;", "var f:TextFormat = new TextFormat(String(FACES[0]),13,0xF2F4F5);", "tf.defaultTextFormat = f;", "tf.text = \"Ab12 c3g\";", "tf.setTextFormat(f);", "var copy:TextFormat = tf.defaultTextFormat;", "tf.setTextFormat(copy);"}) &&
		NoFlagWrites(FunctionBody(hub, "cloneC3g")) && !Has(FunctionBody(hub, "cloneC3n"), "copy") &&
		Has(FunctionBody(hub, "cloneProbe"), "else if(kind == \"c3n\") { tf = this.cloneC3n(); }") && Has(FunctionBody(hub, "cloneProbe"), "else if(kind == \"c3g\") { tf = this.cloneC3g(); }") &&
		CountOf(hub, "this.cloneC3n()") == 1 && CountOf(hub, "this.cloneC3g()") == 1 && CountOf(hub, "this.cloneLabel()") == 1,
		"the lbl, c3n and c3g strip cells and the label step trace exist only behind FontStrip=1");
	// SF-1: the strip's lbl cell is a kit field too, but it never counts as a panel field, so the
	// one-shot field report (kind=head/body and the trace) waits until the real panels are on stage.
	Expect(Has(hub, "private static const STRIP_FIELD_ROW:String = \"FONT field kind=lbl \";") &&
		Has(FunctionBody(hub, "noteFieldsLate"), "if(String(rows[r]).indexOf(STRIP_FIELD_ROW) != 0) { panels++; }") &&
		InOrder(FunctionBody(hub, "noteFieldsLate"), {"var panels:int = 0;", "if(panels == 0 && this.fieldTries < FIELD_TRIES) { return; }", "this.fieldsNoted = true;", "if(panels == 0) { this.note(\"FONT field none paints=\" + this.fieldTries); }"}) &&
		!Has(FunctionBody(hub, "noteFieldsLate"), "rows.length == 0") &&
		Has(FunctionBody(kit, "fieldReport", "internal"), "out.push(\"FONT field kind=\" + kind + \" font=\""),
		"the one-shot field report ignores the strip's lbl cell and waits for real panel fields");
	// v4: every label carries its intended color as a format property. text() records the
	// caller's color per field; freshFormat (put, refreshFaces) takes that record first, then
	// put()'s override, and only then the getter's value; labelFormat sets fmt.color after the
	// constructor, the way the white strip cells (c1, c2, c4) and 1fc690c set it.
	Expect(Has(kit, "import flash.utils.Dictionary;") && Has(kit, "private var inks:Dictionary = new Dictionary(true);") &&
		InOrder(FunctionBody(kit, "labelFormat", "internal"), {"var fmt:TextFormat = new TextFormat(", "fmt.color = param3;", "fmt.letterSpacing = param4;", "return fmt;"}) &&
		InOrder(FunctionBody(kit, "text", "internal"), {"this.inks[tf] = param2;", "var fmt:TextFormat = this.format(param1,param2,param3,param4,param5);", "tf.defaultTextFormat = fmt;"}) &&
		InOrder(FunctionBody(kit, "freshFormat", "internal"), {"var color:uint = TEXT;", "if(old.color != null && this.inks[param1] == undefined) { color = uint(old.color); }",
			"if(this.inks[param1] != undefined) { color = uint(this.inks[param1]); }", "if(param2 >= 0) { color = uint(param2); this.inks[param1] = color; }",
			"return this.labelFormat(this.face,size,color,spacing,align);"}) &&
		Has(FunctionBody(kit, "put", "internal"), "var fmt:TextFormat = this.freshFormat(param1,param3);") &&
		Has(FunctionBody(kit, "refreshFaces", "internal"), "var fmt:TextFormat = this.freshFormat(tf,-1);") &&
		CountOf(kit, "this.labelFormat(") == 2 && CountOf(kit, "this.inks[") == 7 &&
		NoBlackInk(FunctionBody(kit, "labelFormat", "internal")) && NoBlackInk(FunctionBody(kit, "freshFormat", "internal")) &&
		NoBlackInk(FunctionBody(kit, "format", "internal")) && NoBlackInk(FunctionBody(kit, "text", "internal")) &&
		NoBlackInk(FunctionBody(kit, "put", "internal")) && NoBlackInk(FunctionBody(kit, "refreshFaces", "internal")) &&
		NoBlackInk(FunctionBody(kit, "fit", "internal")) && NoBlackInk(FunctionBody(kit, "putCaps", "internal")) &&
		Has(FunctionBody(kit, "traceLine", "internal"), "\" color=\" + HsbKit.colorOf(t) + \" ink=\" + HsbKit.hex6(t.textColor)") &&
		Has(FunctionBody(kit, "traceLine", "internal"), "if(head.length + tail.length > 440)"),
		"every label carries its intended color: text() records it, freshFormat keeps it, labelFormat sets fmt.color");
	// v5 item 1: outlines are eight closed filled pieces (4 snapped bars, 4 quarter rings), as
	// the HUD draws them, with the radius held to half the box: no stroke, no two-path fill.
	{
		const std::string outline = FunctionBody(kit, "outline", "internal");
		const std::string quarter = FunctionBody(kit, "quarterRing");
		Expect(InOrder(outline, {"var x:Number = Math.round(param2);", "var r:Number = Math.max(t,Math.min(param6,w / 2,h / 2));", "param1.lineStyle();",
				   "param1.drawRect(x + r,y,w - 2 * r,t);", "param1.drawRect(x + r,y + h - t,w - 2 * r,t);", "param1.drawRect(x,y + r,t,h - 2 * r);",
				   "param1.drawRect(x + w - t,y + r,t,h - 2 * r);", "this.quarterRing(param1,x + r,y + r,r,t,180,param7,a);", "this.quarterRing(param1,x + w - r,y + r,r,t,270,param7,a);",
				   "this.quarterRing(param1,x + w - r,y + h - r,r,t,0,param7,a);", "this.quarterRing(param1,x + r,y + h - r,r,t,90,param7,a);"}) &&
				CountOf(outline, "param1.beginFill(") == 4 && CountOf(outline, "param1.endFill();") == 4 &&
				!Has(outline, "drawRoundRect") && !Has(outline, "lineStyle(param9") &&
				InOrder(quarter, {"param1.beginFill(param7,param8);", "param1.moveTo(", "i = n;", "param1.lineTo(param2 + Math.cos(param6 * Math.PI / 180) * param4,", "param1.endFill();"}) &&
				Has(FunctionBody(kit, "card", "internal"), "this.outline(param1,param2,param3,param4,param5,param6,0xFFFFFF,CARD_EDGE_ALPHA,1);") &&
				Has(FunctionBody(browser, "paintPills"), "k.outline(g,plusX,param3,ph,ph,ph / 2,HsbKit.MUTED,1);") && !Has(browser, "k.dashed(g,plusX"),
			"every outline is a closed ring and the New pill has a solid edge");
	}
	// v5 item 2: makers come from the card logo (sLogoID) of any described module, are kept by
	// part name for the session and win over the name guess; the MAKER lines need probe=1.
	Expect(Has(browser, "\"Deimos\":\"Deimos\"") && Has(browser, "private static const LOGO_MARK:String = \"ShipModuleManufacturer\";") &&
			Has(FunctionBody(browser, "makerFromLogo", "internal static"), "var at:int = id.indexOf(LOGO_MARK);") &&
			Has(FunctionBody(browser, "assignMakers"), "r.maker = maker;") &&
			!Has(browser, "learnMaker") && !Has(browser, "$1 $2") &&
			CountOf(browser, "this.hsb.note(\"MAKER ") == 1 &&
			Has(hub, "internal function get debugging():Boolean { return this.debugOn; }"),
		"makers come from the scan, a logo name is cleaned without a replacement code, and the tab line stays behind probe=1");
	// v5 item 3: values, labels and names each stay inside their own column box.
	Expect(Has(FunctionBody(browser, "paintCells"), "k.fit(tf,Math.max(12,boxR - boxL + 2));") &&
			Has(FunctionBody(browser, "paintCells"), "tf.x = boxR + 2 - tf.width;") &&
			Has(FunctionBody(browser, "paintCells"), "tf.y = param5 + (param6 - tf.height) / 2;") &&
			!Has(FunctionBody(browser, "paintCells"), "tf.width = 120;") &&
			Has(FunctionBody(browser, "paintList"), "this.colX(param1,param2,-1,cols.length) - COL_GAP") &&
			!Has(FunctionBody(browser, "paintList"), "(cells[0] as TextField).textWidth") &&
			Has(FunctionBody(browser, "paintHeader"), "k.fit(t,Math.max(12,right - prevEnd + 2));"),
		"list columns never overlap: each value and header is cut to its box, names end before the first box");
	// v5 items 4 and 5: a value control splits at the middle of its box. The old row cut the
	// label 70px in from the right, so both arrows landed on the same half.
	Expect(Has(FunctionBody(settings, "paintDrop"), "this.hit(x,param2 - 14,w,28,\"drop\",param4);") &&
			!Has(FunctionBody(settings, "paintDrop"), "\"less\"") &&
			!Has(settings, "param2 - 70") &&
			Has(FunctionBody(kit, "iconY", "internal"), "param1.getLineMetrics(0)") &&
			CountOf(browser, "k.iconY(") == 6,
		"a value box splits at its middle and browser arrows line up with the text");
	// v5 item 6: the sample strip is never built, even with FontStrip=1.
	Expect(Has(hub, "private static const FONT_STRIP_BUILT:Boolean = false;") && CountOf(hub, "FONT_STRIP_BUILT") == 2 &&
			InOrder(FunctionBody(hub, "fontProbe"), {"try { this.noteFields(); }", "if(!FONT_STRIP_BUILT) { return; }", "var asks:Array"}),
		"the font sample strip is off for good");
	// v5 item 8: the conflict notice leaves the title and Find row in place; the field has a
	// clear (x) that empties it like Esc.
	Expect(InOrder(FunctionBody(browser, "paint", "internal"), {"if(banner) { y = this.paintBanner(w,pad,y,this.stripTopHeight()); }", "y = this.paintStripTop(w,pad,y,banner);"}) &&
			InOrder(FunctionBody(browser, "paintStripTop"), {"var cats:Boolean = !this.upgrade && !param4;", "var catsOpen:Boolean = cats && !this.subFolded(HorizonShipBuilder.FOLD_CATEGORIES);",
				"if(catsOpen)", "y = this.paintCats(param1,param2,y,corner);", "if(findOpen) { y = this.paintFind(param1,param2,y,corner); }"}) &&
			InOrder(FunctionBody(browser, "findBox"), {"this.hit(param1,param2,param3,param4,\"find\");", "this.hit(clx - 2,param2,clearS + 4,param4,\"findclear\");"}) &&
			Has(FunctionBody(browser, "onAct", "override internal"), "case \"findclear\": this.clearFind(); break;") &&
			Has(FunctionBody(browser, "onKey", "override internal"), "this.clearFind();") &&
			InOrder(FunctionBody(browser, "clearFind"), {"this.findText = \"\";", "if(this.findOn) { this.stopFind(); }", "this.afterFilter();"}),
		"Find stays in the panel header under the notice and clears with Esc or its (x)");
	// Settings 2.0 shell: five tabs (DEBUG last), the open tab underlined, LB / RB and a click switch tabs.
	Expect(Has(settings, "internal static const TABS:Array = [\"PANELS\",\"APPEARANCE\",\"PARTS\",\"SYSTEM\",\"DEBUG\"];") &&
			Has(FunctionBody(settings, "paintTabs"), "if(sel) { k.fill(g,tx,t.y + t.height + 2,tw,2.5,1,k.accent,1); }") &&
			Has(FunctionBody(settings, "onKey", "override internal"), "this.showTab(this.tab + (param1 == \"tab\" ? 1 : -1));") &&
			Has(FunctionBody(settings, "onAct", "override internal"), "case \"settab\": this.showTab(int(param2)); break;") &&
			Has(FunctionBody(settings, "keepFocusVisible"), "var top:Number = this.bodyTop();") &&
			Has(settings, "\"Search settings...\"") && Has(settings, "\"ARRANGE PANELS\"") &&
			Has(settings, "\"LIVE PREVIEW\"") && Has(settings, "\"SETTING DETAILS\"") && Has(settings, "\"KEYBOARD\""),
		"settings use the Settings 2.0 shell and LB / RB or a click switch its tabs");
	// v5b item 9: a category chip shows its locked parts (lock and +N) once it was read.
	Expect(Has(FunctionBody(browser, "onParts", "internal"), "if(!this.noteRing(this.catIndex,this.nativeName,this.tabCount,lockedHere))") &&
			Has(FunctionBody(browser, "noteRing"), "e.locked = param4;") &&
			Has(FunctionBody(browser, "buildGridTiles"), "\"locked\":int(e.locked)") &&
			Has(FunctionBody(browser, "paintGridTiles"), "k.icon(g,\"lock\",lx,k.iconY(lt,14),14,lockInk,1);"),
		"category chips show their locked parts");
	// v5b item 11: every card has a stacked soft shadow under a translucent body; no glow.
	Expect(InOrder(FunctionBody(kit, "card", "internal"), {"while(i < SHADOW_STEPS)", "param1.beginFill(0x000000,SHADOW_ALPHA);", "param1.beginFill(FILL,this.opacity * BODY_ALPHA);",
				"this.outline(param1,param2,param3,param4,param5,param6,0xFFFFFF,CARD_EDGE_ALPHA,1);"}) &&
			Has(kit, "private static const SHADOW_ALPHA:Number = 0.07;") && !Has(kit, std::string("Glow") + "Filter") && !Has(hub, std::string("Glow") + "Filter") && !Has(browser, std::string("Glow") + "Filter"),
		"cards have a soft bottom shadow and no glow");
	Expect(Has(FunctionBody(hub, "hotText"), "if(b == null) { i++; continue; }") &&
		Has(FunctionBody(hub, "takeLines", "public"), "try { this.pushState(); }") &&
		Has(FunctionBody(hub, "takeLines", "public"), "if(!this.stateNoted)") &&
		Has(FunctionBody(hub, "takeLines", "public"), "this.note(\"INIT err=state \" + err.errorID);") &&
		Has(FunctionBody(hub, "takeLines", "public"), "this.lines.join(\"\\n\")") &&
		Has(hub, "private var stateNoted:Boolean = false;"),
		"a missing panel or a failed state push still flushes the queued lines");
	for (const auto& entry : fs::directory_iterator(as)) {
		if (entry.path().extension() != ".as") continue;
		Expect(NotesHideFaces(ReadFile(entry.path())), entry.path().filename().string() + ": log lines name faces by index only");
	}
	Expect(!NotesHideFaces("         this.note(\"FONT face=\" + this.kit.face);") && !NotesHideFaces("         this.note(\"FONT list=\" + FACES.join(\",\"));") &&
		NotesHideFaces("         this.note(\"FONT try=\" + this.faceTries);"), "the face scan catches a face name in a log line");
	Expect(Has(kit, "var grow:Boolean = this.lrg && !this.flat;") &&
			Has(kit, "var n:Number = grow ? Math.round(param1 * 1.2) : param1;") &&
			Has(kit, "var floor:Number = this.lrg ? 15 : 13;") &&
			Has(kit, "if(this.flat) { floor = 13; }") &&
			Has(FunctionBody(settings, "paint", "internal"), "this.kit.flat = true;") &&
			Has(FunctionBody(settings, "paint", "internal"), "finally { this.kit.flat = false; }"),
		"the movie's text sizes match the twin");
	// The labels ask for Exo 2 by the HUD's mapped name only; the movie loads no font file itself.
	Expect(!Has(hub, "fonts_horizon") && !Has(kit, "fonts_horizon") && Has(kit, "$Horizon_Font_Alt") && Has(kit, "$Horizon_Font_Aerospace") && Has(kit, "$Horizon_Font_Saira") && Has(kit, "$Horizon_NoSuchFace_x") &&
			Has(kit, "param1 == \"HorizonStellar\" || param1 == \"Titillium\" || param1 == \"HorizonAerospace\" || param1 == \"Roboto\"") &&
			!Has(kit, "HorizonStellar\" && lang == \"pl\"") &&
			Has(FunctionBody(kit, "useFace", "internal"), "faceCheck"),
		"the movie asks for mapped Horizon faces and loads no font file");

	// Number twins: the movie code that runs in game.
	Expect(FunctionBody(hub, "statText", "internal static") == R"AS(internal static function statText(param1:Object):String
      {
         if(String(param1.text) == "$CLASS") { return String.fromCharCode(param1.fValue); }
         if(param1.bPercentage) { return GlobalFunc.FormatNumberToString(Number(param1.fValue) * 100) + "%"; }
         return GlobalFunc.FormatNumberToString(Number(param1.fValue),2);
      }
)AS", "stat text follows the game card, as the twin does");
	// The list prints a part stat as the card does, so a fire rate of 0.67 does not read "0" in
	// its column: up to 2 places, none for percentages and the game's whole numbers.
	Expect(Has(FunctionBody(browser, "cellText"), "return HsbKit.num(param1,this.placesOf(param2)) + this.unitOf(param2);") &&
			Has(FunctionBody(browser, "rangeText"), "HsbKit.range(lo,hi,this.placesOf(param2)) + this.unitOf(param2)") &&
			Has(FunctionBody(browser, "placesOf"), "if(param1 == this.statId || param1 == \"value\" || param1 == \"mass\" || param1 == \"variants\") { return 0; }") &&
			Has(FunctionBody(browser, "placesOf"), "return this.statPct[param1] === true ? 0 : 2;") &&
			Has(FunctionBody(kit, "num", "internal static"), "return GlobalFunc.FormatNumberToString(n,param2);") &&
			Has(FunctionBody(kit, "range", "internal static"), "return lo == hi ? lo : lo + \"\\u2013\" + hi;") &&
			Has(editor, "HsbKit.num(rule.value,2)"),
		"list cells, group ranges and rule values show part stats to the card's places");
	Expect(Has(FunctionBody(browser, "cellValue", "internal"), "if(param2 == \"name\") { return String(param1.name); }") &&
			Has(FunctionBody(browser, "columnLabel", "internal"), "{\"name\":\"Name\",") &&
			Has(FunctionBody(browser, "openSort"), "self.setSort(String(param2),false);") && !Has(FunctionBody(browser, "openSort"), "self.sortCol =") &&
			InOrder(FunctionBody(browser, "setSort"), {"this.sortCol = param1;", "this.hsb.setSetting(\"Columns\",this.tabId + \"Sort\",", "this.hsb.saveSettings();", "this.afterFilter();"}),
		"sorting by name orders the rows by name, and every sort choice is saved so the next PartEntries keeps it");
	Expect(Has(colors, "var wrap:Boolean = ax + aw > w - pad;") && Has(colors, "if(wrap) { ax = pad; y += k.u(26) + 8; }"),
		"the Colors APPLY TAKEN button moves to the next row rather than cross the card's edge");
	// The plugin refuses a profile write it cannot back up; the player must see that, and the
	// next change must still be allowed to save.
	Expect(InOrder(FunctionBody(hub, "savePills", "internal"), {"note(\"PILLS save \" + (param1 ? \"ok\" : \"failed\")",
				"pillsSaveFailed = !param1;", "if(browser != null && pillsWarning() != was) { browser.invalidate(); }"}) &&
			Has(FunctionBody(hub, "pillsWarning", "internal"), "if(this.pillsSaveFailed) { return \"Pill changes are not saved: the pills file could not be written\"; }") &&
			[&] {
				const std::string body = FunctionBody(hub, "savePills", "internal");
				const std::size_t write = body.find("this.fileOp(\"PROFILE\",[\"WRITE\"]");
				return write != std::string::npos && !Has(body.substr(write), "lockPills(");
			}(),
		"a failed pill save is shown on screen and clears on the next save that succeeds");
	// The browser (and the Colors card, which shares its height) ends 10 px above the hints bar
	// on both movies: the large movie's bars are taller than the normal movie's.
	// The height is the player's choice (Layout/BrowserHeight) or the built-in 846, and
	// never more than the room; with the Stats bar folded the room reaches down to the
	// prompt bar on the bottom edge.
	const std::string fit = FunctionBody(browser, "fitHeight", "internal");
	const std::string room = FunctionBody(browser, "heightRoom", "internal");
	Expect(Has(browser, "internal static const BUILT_H:int = 846;") && Has(browser, "internal static const MAX_H:int = 2000;") && Has(browser, "internal static const MIN_H:int = 420;") &&
			Has(browser, "internal static const PROMPT_GAP:int = 10;") &&
			InOrder(fit, {"var want:Number = this.hsb.browserHeight > BUILT_H ? Math.min(Number(this.hsb.browserHeight),MAX_H) : BUILT_H;", "return Math.max(MIN_H,Math.min(want,this.heightRoom()));"}) &&
			InOrder(room, {"var bars:Number = this.kit.u(HorizonShipBuilder.HINTS_HEIGHT);",
				"if(!this.subFolded(\"Stats\")) { bars += this.kit.u(this.statsCompactOn() ? HorizonShipBuilder.STATS_HEIGHT_COMPACT : HorizonShipBuilder.STATS_HEIGHT) + HorizonShipBuilder.BAR_GAP / sc; }",
				"return (r.height - edge * 2 - PROMPT_GAP) / sc - bars;"}) &&
			hsb::kBrowserHeightMin == 846 && hsb::kBrowserHeightMax == 2000 &&
			Has(hub, "case \"browserh\": this.browserHeight = int(v) == 0 ? 0 : clampInt(int(v),HsbBrowser.BUILT_H,HsbBrowser.MAX_H); break;") &&
			Has(ReadFile(root / "src" / "probe.cpp"), "blob += \"browserh=\" + hsb::SettingOr(ini, \"Layout\", \"BrowserHeight\", \"0\") + \"\\n\";") &&
			InOrder(FunctionBody(hub, "paintDirty"), {"if(this.dirty.Stats == true && this.folded(\"Stats\") != this.statsFoldSeen)", "this.statsFoldSeen = this.folded(\"Stats\");",
				"this.dirty.Browser = true;", "this.dirty.Colors = true;", "for(key in this.dirty)"}) &&
			Has(FunctionBody(ReadFile(as / "HsbColors.as"), "paint", "internal"), "this.hsb.browser.fitHeight()") &&
			Has(hub, "var h:Number = k.u(cmp ? STATS_HEIGHT_COMPACT : STATS_HEIGHT);") && Has(hub, "var h:Number = k.u(HINTS_HEIGHT);") &&
			Has(FunctionBody(hub, "place", "internal"), "this.stats.y - BAR_GAP - this.hints.boxH * sc"),
		"the browser keeps clear of the hints and stats bars on both movies");
	Expect(Has(FunctionBody(ReadFile(as / "HsbArrange.as"), "paintBar"), "var w:Number = Math.max(k.u(680),30 + how.width + 6 + bw * 3 + 16 + 14);"),
		"the Arrange bar grows so its how-to line never runs under RESET");
	Expect(Has(FunctionBody(hub, "diffText", "internal static"), "var size:String = param1.bPercentage ? chipNumber(Math.abs(diff) * 100,0) : chipNumber(Math.abs(diff),2);") &&
		Has(FunctionBody(hub, "diffText", "internal static"), "if(size == \"0\") { return \"\"; }"), "chips follow the twin");
	{
		const auto dragRow = FunctionBody(ReadFile(as / "HsbColumns.as"), "paint", "internal");
		Expect(InOrder(dragRow, {"if(dragging)", "k.fill(g,inset,ry,w - inset * 2,rowH,7,HsbKit.SELECT,1);",
					"k.fill(g,inset + 1,ry + 9,3,rowH - 18,1.5,k.accent,1);"}) &&
				!Has(dragRow, "k.accentDim(0.6)"),
			"the dragged column row is a filled row with its accent stripe inside, without an outline");
	}
	Expect(InOrder(FunctionBody(browser, "applyColumnDefaults"), {"if(raw.length > 0)", "this.sortCol = HsbPillModel.columnId(raw);",
				"else", "this.sortCol = \"\";", "this.sortDesc = false;"}),
		"a tab with no saved sort, or Game order saved, shows the game's order rather than the last tab's sort");
	Expect(Has(FunctionBody(hub, "shortChip", "internal static"), "if(dot < 0 || param1.indexOf(\"e\") >= 0) { return param1.charAt(0); }") &&
		Has(FunctionBody(hub, "shortChip", "internal static"), "return whole.length == 2 && whole.charAt(1) == \"0\" ? param1.charAt(0) : whole;"),
		"short chips follow the twin");
	Expect(Has(FunctionBody(hub, "chipNumber", "internal static"), "var text:String = param1.toFixed(6);") &&
		Has(FunctionBody(hub, "chipNumber", "internal static"), "if(dot < 0 || text.indexOf(\"e\") >= 0) { return text; }"), "chip numbers follow the twin");
	const std::string anchor = FunctionBody(hub, "storeAnchor", "internal");
	Expect(Has(anchor, "if(Math.abs(midX - cx) >= r.width / 6)") && Has(anchor, "dx = Math.round(param2 - (r.x + this.margin));") &&
		Has(anchor, "dx = Math.round(r.x + r.width - this.margin - param4 - param2);") && Has(anchor, "var dx:Number = Math.round(param2 - (cx - param4 / 2));"),
		"anchors are stored as the twin stores them");
	const std::string resolve = FunctionBody(hub, "resolve");
	Expect(Has(resolve, "if(edge == param6) { return param4 + this.margin + off; }") && Has(resolve, "if(edge == param7) { return param4 + param5 - this.margin - param3 - off; }") &&
		Has(resolve, "if(edge == \"C\") { return param4 + (param5 - param3) / 2 + off; }"), "anchors resolve as the twin resolves them");

	// Splice notes name every method the plugin invokes.
	for (const char* method : {"hsbProbePing", "hsbTakeLines", "hsbProbeStage", "hsbSetDebug", "hsbApply", "hsbFeed", "hsbSaved", "hsbTakeFiles", "hsbFiles", "hsbIndex", "hsbMakers"}) {
		Expect(Has(splice, std::string("public function ") + method + "("), std::string("the splice adds ") + method);
	}
	Expect(Has(splice, "public function hsbNewText(param1:String, param2:Number, param3:uint, param4:String):TextField"),
		"the splice notes the private c5 text factory");
	Expect(Has(splice, "if(this.hsb != null && this.hsb.wantsEvent(param1, param2))") && Has(splice, "Do not return early") &&
		Has(splice, "the category grid or Arrange is open"), "the splice consumes controller events only while Horizon captures");
	Expect(Has(splice, "has no onAddedToStage") && Has(splice, "import HorizonShipBuilder;") && Has(splice, "Do not construct HorizonShipBuilderProbe here."),
		"the splice builds the hub and leaves the probe to Probe=1");
	Expect(Has(splice, "public function OnLeftStickInput(param1:Number, param2:Number, param3:Number, param4:Boolean, param5:Boolean, param6:uint):Boolean") &&
		Has(Squeeze(splice), Squeeze("if(this.hsb != null && this.hsb.wantsStick(param4, param6))")) && Has(splice, "wantsStick() with no\n      //    arguments, still works"),
		"the splice keeps the stick off the hidden lists while Horizon captures, and hands over the step and its direction");
	Expect(Has(Squeeze("if (this.hsb!=null && this.hsb.wantsStick( param4,\tparam6 ))\r\n"), Squeeze("if(this.hsb != null && this.hsb.wantsStick(param4, param6))")) &&
		!Has(Squeeze("this.hsb.wantsStick(param4)"), Squeeze("wantsStick(param4, param6)")) && !Has(Squeeze("this.hsb.wantsStick(param6, param4)"), Squeeze("wantsStick(param4, param6)")) &&
		Has(splice, "compare with all whitespace removed"),
		"the stick line is looked for with whitespace removed: its spacing is free, its arguments and their order are not, and the splice says so");

	// Pill profile safety: never save over a file the movie could not use, never write what it
	// could not read back, and never save before the profile reply.
	{
		const std::string profile = FunctionBody(hub, "onProfile");
		const std::string save = FunctionBody(hub, "savePills", "internal");
		const std::string json = ReadFile(as / "HsbJson.as");
		const std::string model = ReadFile(as / "HsbPillModel.as");
		Expect(Has(hub, "internal var pillsLock:String = \"loading\";"), "pill saves wait for the profile reply");
		Expect(Has(profile, "this.lockPills(param2 == \"missing\" ? \"\" : \"unreadable\");") &&
			Has(profile, "this.lockPills(count == HsbPillModel.LOAD_NEWER ? \"newer\" : \"toolong\");") &&
			InOrder(profile, {"if(param2 == \"damaged\") { this.setAsideProfile(); }", "else if(count == HsbPillModel.LOAD_BAD) { this.setAsideProfile(); }",
				"else if(count == HsbPillModel.LOAD_FAILED)", "this.lockPills(\"loadfailed\");"}) &&
			!Has(hub, "this.fileOp(\"PROFILE\",[\"BAD\"],\"\",null);"),
			"only a missing or damaged profile may be replaced, and a profile the model fails to take in is left alone");
		// Review A3: a set-aside that fails must not let the next save replace the damaged profile.
		Expect(InOrder(FunctionBody(hub, "setAsideProfile"), {"this.lockPills(\"setaside\");", "this.fileOp(\"PROFILE\",[\"BAD\"],\"\",this.onSetAside);"}),
			"saving stays locked until the plugin answers the set-aside");
		const std::string aside = FunctionBody(hub, "onSetAside");
		Expect(InOrder(aside, {"if(!param1)", "this.lockPills(param2 == \"exists\" ? \"badexists\" : \"badfailed\");", "return;",
				   "this.pillsSetAside = true;", "this.pillsBakKept = true;", "this.lockPills(\"\");", "this.runWaitingSave();"}) &&
				InOrder(FunctionBody(hub, "runWaitingSave"), {"if(!this.pillsWaiting) { return; }", "this.pillsWaiting = false;", "this.savePills();"}),
			"a failed set-aside keeps saving locked; one that works opens it and runs the save that waited");
		// Review A4: an empty or blank profile starts fresh with a line on screen, and a visit that
		// starts without a loaded profile never claims the backup holds the list just replaced.
		Expect(InOrder(profile, {"this.pillsBakKept = param2 == \"missing\";", "this.lockPills(param2 == \"missing\" ? \"\" : \"unreadable\");",
				   "if(param2 == \"missing\") { this.runWaitingSave(); }", "return;", "if(isBlank(param2))", "this.pillsEmpty = true;", "this.pillsBakKept = true;",
				   "this.lockPills(\"\");", "this.note(\"PILLS profile empty\");", "this.runWaitingSave();", "return;", "var count:int = this.pills.load(param2);"}) &&
				!Has(profile, "param2.length == 0"),
			"an empty or blank profile is a fresh start that says so, and the visit keeps the backup");
		// Review A4 NIT 3 and Review B4 NIT 1: a change made before the profile reply is saved once
		// saving opens on the pills on screen, or dropped with a line when a profile loads over it.
		Expect(InOrder(profile, {"if(count >= 0)", "this.pillsLock = \"\";", "this.pillsDropped = this.pillsWaiting;", "this.pillsWaiting = false;"}) &&
				CountOf(profile, "this.runWaitingSave();") == 2 && CountOf(hub, "this.runWaitingSave();") == 3,
			"a save refused while loading runs when saving opens on the pills shown, and is dropped with a line when a profile loads");
		Expect(Has(FunctionBody(hub, "isBlank", "internal static"), "return param1 == null || /^[ \\t\\r\\n]*$/.test(param1);") &&
				Has(ReadFile(root / "src" / "hsb_profile.h"), "return text.find_first_not_of(\" \\t\\r\\n\") == std::string_view::npos;"),
			"the movie and the plugin agree on what a blank profile is");
		Expect(InOrder(FunctionBody(ReadFile(as / "HsbPillEditor.as"), "askDelete"),
				   {"var bakLine:String = this.hsb.pillsBakKept ? \"An earlier list may be kept as a .bak backup.\" : \"Your previous list is kept as a .bak backup.\";",
					   "[\"This removes the pill from your list.\",bakLine,\"Horizon never deletes pill files you exported or imported.\"]"}),
			"the remove dialog promises the previous list only when the backup holds it");
		Expect(InOrder(save, {"if(this.pillsLock.length > 0 && !retry)", "if((this.pillsLock == \"loading\" || this.pillsLock == \"setaside\") && !this.pillsWaiting)",
				   "this.pillsWaiting = true;", "return;"}),
			"a save refused while the profile loads or is set aside waits for it");
		// Review A4 NIT 4: the plugin answers a request refused by its full queue ahead of older
		// queued ones, so an older save's reply never decides whether the pills shown are on disk.
		Expect(InOrder(save, {"var seq:int = ++this.pillsSaveSeq;", "this.fileOp(\"PROFILE\",[\"WRITE\"],text,function(param1:Boolean, param2:String):void",
				   "if(seq != pillsSaveSeq) { return; }", "var was:String = pillsWarning();", "pillsSaveFailed = !param1;", "if(param1) { pillsDropped = false; }",
				   "if(browser != null && pillsWarning() != was) { browser.invalidate(); }"}) &&
				CountOf(hub, "pillsSaveFailed = ") == 1 && CountOf(hub, "++this.pillsSaveSeq") == 1,
			"only the latest pill save's reply sets or clears the could-not-be-written line");
		const std::string warn = FunctionBody(hub, "pillsWarning", "internal");
		Expect(Has(warn, "case \"setaside\": return \"Pill changes wait: the damaged pills file is being set aside\";") &&
				Has(warn, "case \"badexists\": return \"Pill changes are not saved: the pills file is damaged\\nMove ShipBuilderPills.bad.json away, then reopen the builder"
						  "\\nIt is in Data\\\\Interface\\\\HorizonUI\\\\shipbuilder\\\\\";") &&
				Has(warn, "case \"badfailed\": return \"Pill changes are not saved: the pills file is damaged\\nIt could not be renamed to ShipBuilderPills.bad.json"
						  "\\nClose programs using the pills file, then reopen the builder\";") &&
				Has(warn, "case \"loading\": return this.pillsWaiting ? \"Pill changes wait: the pills file is still loading\" : \"\";") &&
				Has(warn, "case \"loadfailed\": return \"Pill changes are not saved: the pills file could not be loaded\";") &&
				InOrder(warn, {"if(this.pillsSaveFailed) { return \"Pill changes are not saved: the pills file could not be written\"; }",
								  "if(this.pillsDropped) { return \"Pill changes made while the pills file loaded were not kept\"; }",
								  "if(this.pillsSetAside) { return \"The damaged pills file is kept as ShipBuilderPills.bad.json\\nAn older copy may be in ShipBuilderPills.bak\"; }",
								  "if(this.pillsEmpty) { return \"The pills file was empty, so the starter pills are shown\\nAn older copy may be in ShipBuilderPills.bak\"; }"}),
			"every set-aside outcome, an empty profile and an early save are explained on screen");
		{
			// Every lock the movie sets has its own line, so saving never stops without one.
			std::set<std::string> locks;
			for (std::size_t at = hub.find("lockPills("); at != std::string::npos; at = hub.find("lockPills(", at + 1)) {
				const std::size_t end = hub.find(')', at);
				const std::string call = hub.substr(at, end == std::string::npos ? std::string::npos : end - at);
				for (const char* lead : {"lockPills(\"", "? \"", ": \""}) {
					for (std::size_t q = call.find(lead); q != std::string::npos; q = call.find(lead, q + 1)) {
						const std::size_t from = q + std::string(lead).size();
						const std::size_t close = call.find('"', from);
						if (close != std::string::npos && close > from) locks.insert(call.substr(from, close - from));
					}
				}
			}
			bool lined = locks.size() >= 9;
			for (const auto& lock : locks) lined = lined && Has(warn, "case \"" + lock + "\": return \"");
			Expect(lined, "every pill lock the movie sets has its own line on screen");
		}
		Expect(InOrder(browser, {"var pillsWarn:String = this.hsb.pillsWarning();", "var warnLines:Array = pillsWarn.split(\"\\n\");",
				   "y = this.paintNoteLine(w,pad,y,String(warnLines[wl]),HsbKit.ORANGE);"}),
			"each warning line gets its own row");
		// v7 item 6: Import, Export and Manage moved from the More menu to the pills gear, which
		// is always in the row; More shows only while pills are left out of it.
		{
			const std::string pillRow = FunctionBody(browser, "paintPills");
			// The bar: the pinned pills, More, and at the row's end a round plus and the gear. A
			// pill that is on and not pinned has no chip: More carries it in a badge.
			Expect(InOrder(pillRow, {"var row:Array = this.hsb.pills.pinned(this.tabId);", "var gearX:Number = param1 - param2 - ph;", "k.icon(g,\"gear\",gearX + (ph - 14) / 2,",
					   "var plusX:Number = gearX - gap - ph;", "k.icon(g,\"plus\",plusX + (ph - 14) / 2,",
					   "if(row.indexOf(list[i]) < 0 && this.hsb.pills.isOn(String(list[i].id)))", "k.put(badgeT,loose == 1 ? looseName : loose + \" on\");",
					   "k.fit(badgeT,Math.max(k.u(MORE_BADGE_MIN),Math.min(k.u(MORE_BADGE_MAX),room - natural - 10)));", "var cap:Number = this.pillCap(row,room);",
					   "var pw:Number = Math.min(cap,this.pillWidth(String(p.name),on ? PILL_ON : PILL_OFF));", "this.hit(x,param3,pw,ph,\"pill\",String(p.id));",
					   "this.hit(x,param3,moreW,ph,\"more\");", "this.hit(plusX,param3,ph,ph,\"newpill\");", "this.hit(gearX,param3,ph,ph,\"pillgear\");", "return param3 + ph;"}) &&
					CountOf(pillRow, "\"more\")") == 1 && CountOf(pillRow, "\"pill\",String(p.id));") == 1 && !Has(pillRow, " More\"") && !Has(pillRow, "New pill\"") &&
					!Has(browser, "PILL_BUTTON") && !Has(browser, "this.overflow") &&
					Has(FunctionBody(browser, "pillCap"), "return Math.max(this.kit.u(PILL_MIN),cap);") &&
					!Has(FunctionBody(browser, "openMore"), "Import pills") && !Has(FunctionBody(browser, "openMore"), "Manage pills") &&
					InOrder(FunctionBody(browser, "openPillTools"), {"items.push({\"label\":\"Import pills\\u2026\",\"id\":\"import\"});",
								     "items.push({\"label\":\"Export / Share\\u2026\",\"id\":\"export\"});",
								     "items.push({\"label\":\"Manage pills\\u2026\",\"id\":\"manage\"});", "HsbPillImport.openFor(self.kit,self.hsb,self);",
								     "self.openManage(param1 == \"export\");", "self.anchorBelow(param9,\"pillgear\");"}) &&
					Has(FunctionBody(browser, "onAct", "override internal"), "case \"pillgear\": this.openPillTools(); break;"),
				"the pills gear holds Import, Export and Manage; the bar is the pinned pills, More, a round plus and the gear, and More carries an unpinned pill that is on");
		}
		// Review B3 SHOULD-FIX 1: vanilla hides only the palette clip, so a re-feed while the game
		// hides it must not call the list's selection handler, which would send a part preview.
		Expect(InOrder(FunctionBody(browser, "refeed"), {"var was:Boolean = Boolean(list.visible);", "list.visible = false;", "list.InitializeEntries(entries);",
				   "list.visible = was;"}) &&
				!Has(FunctionBody(browser, "refeed"), "onListSelectionChanged()") &&
				CountOf(browser, "onListSelectionChanged()") == 0 &&
				Has(FunctionBody(browser, "refeed"), "this.sessionHold || this.cmdKind == \"use\"") &&
				InOrder(FunctionBody(browser, "onParts", "internal"), {"this.data = param1;", "if(!Boolean(param1.bShowWidget))", "this.previewId = \"\";", "return;"}),
			"a re-feed hides the list while it fills it and sends no part preview of its own");
		// Review B4 NIT 4: a pack with many column sets keeps its list and switch inside the dialog.
		{
			const std::string importBox = ReadFile(as / "HsbPillImport.as");
			const std::string right = FunctionBody(importBox, "paintRight");
			Expect(Has(importBox, "private static const MAX_SET_LINES:int = 6;") &&
					InOrder(right, {"var colsH:Number = setCount > 0 ? k.u(26) + Math.min(setCount,MAX_SET_LINES) * k.u(19) + k.u(34) : 0;",
							   "var limit:Number = bottom - colsH;", "var setLines:int = 0;", "for(key in e.columnSets)",
							   "if(setCount > MAX_SET_LINES && setLines == MAX_SET_LINES - 1)",
							   "k.label(this,param1,y,\"+\" + (setCount - setLines) + \" more column sets\",13,HsbKit.MUTED,false,0,param3);", "break;",
							   "setLines++;", "k.toggle(g,param1,y + 2,this.useColumns);"}),
				"the Import preview lists at most six column-set lines, so its switch stays inside the dialog");
		}
		// Review A4 SHOULD-FIX 2: the lines that keep a damaged, newer or unreadable profile from
		// being saved over, each pinned so a one-character slip fails here.
		Expect(InOrder(profile, {"var count:int = this.pills.load(param2);", "if(count >= 0)", "this.pillsLock = \"\";",
				   "else if(count == HsbPillModel.LOAD_BAD) { this.setAsideProfile(); }", "else if(count == HsbPillModel.LOAD_FAILED)", "else",
				   "this.lockPills(count == HsbPillModel.LOAD_NEWER ? \"newer\" : \"toolong\");"}) &&
				CountOf(profile, "if(count >= 0)") == 1 && CountOf(profile, "this.pillsLock = \"\";") == 1,
			"only a profile that loads opens saving; a damaged one is set aside and every other result stays locked");
		const std::string loadBody = FunctionBody(model, "load", "internal");
		Expect(InOrder(loadBody, {"if(param1.length > HsbJson.MAX_CHARS) { return LOAD_TOO_BIG; }", "var data:* = HsbJson.parse(param1);",
				   "if(data == null || typeof data != \"object\" || String(data.type) != PROFILE_TYPE) { return LOAD_BAD; }",
				   "if(Number(data.version) > VERSION) { return LOAD_NEWER; }", "if(!(data.pills is Array)) { return LOAD_BAD; }", "var next:Array = [];"}) &&
				CountOf(loadBody, "return LOAD_BAD;") == 2,
			"load calls a file of the wrong type or without a pills array damaged, and a newer one newer");
		{
			std::map<std::string, long> codes;
			for (const char* name : {"LOAD_BAD", "LOAD_TOO_BIG", "LOAD_NEWER", "LOAD_FAILED"}) {
				const std::string head = std::string("internal static const ") + name + ":int = ";
				const std::size_t at = model.find(head);
				codes[name] = at == std::string::npos ? 0 : std::strtol(model.c_str() + at + head.size(), nullptr, 10);
			}
			std::set<long> distinct;
			bool negative = true;
			for (const auto& code : codes) {
				distinct.insert(code.second);
				negative = negative && code.second < 0;
			}
			Expect(negative && distinct.size() == 4, "load's four failure results are below zero and distinct, so none reads as a pill count or as another");
		}
		Expect(Has(warn, "case \"unreadable\": return \"Pill changes are not saved: the pills file could not be read\";") &&
				Has(warn, "case \"newer\": return \"Pill changes are not saved: the pills file is from a newer version\";") &&
				Has(warn, "case \"toolong\": return \"Pill changes are not saved: the pills file is too long to read\";"),
			"an unreadable, newer or too long profile is explained on screen");
		Expect(InOrder(FunctionBody(hub, "fileOp", "internal"), {"if(this.fileOut.length > FILE_QUEUE_MAX)", "var dropped:String = String(this.fileOut.shift());",
				   "var dropCb:Function = this.fileWait[dropId] as Function;", "delete this.fileWait[dropId];", "try { dropCb(false,\"\"); }",
				   "catch(err:Error) { this.note(\"FILE reply failed \" + err.errorID); }"}),
			"a request dropped from a full queue answers its caller with a failure, so a dropped READ never leaves saving waiting");
		Expect(InOrder(FunctionBody(hub, "files", "public"), {"var cb:Function = this.fileWait[id] as Function;", "delete this.fileWait[id];",
				   "try { cb(String(parts[1]) == \"1\",parts.length > 2 ? unescapeText(String(parts.slice(2).join(\"\\t\"))) : \"\"); }",
				   "catch(err:Error) { this.note(\"FILE reply failed \" + err.errorID); }"}),
			"a file reply whose callback throws is noted, and the replies after it still run");
		{
			const std::string import = ReadFile(as / "HsbPillImport.as");
			Expect(Has(import, "var usable:Boolean = e.loading != true && e.bad != true && list != null && list.length > 0;") &&
					Has(FunctionBody(import, "readOne"), "if(data != null && data.pills is Array && (data.pills as Array).length > 0)"),
				"an import entry with no pills is never usable or taken in");
		}
		// Review A3: crafted JSON never throws. Object's own member names are never keys, and the
		// parser, the model and the readers each end in a catch.
		Expect(InOrder(json, {"private static const RESERVED:Array = [\"constructor\",\"hasOwnProperty\",\"isPrototypeOf\",\"propertyIsEnumerable\","
				   "\"setPropertyIsEnumerable\",\"toLocaleString\",\"toString\",\"valueOf\"];"}) &&
				Has(FunctionBody(json, "safeKey", "internal static"), "return RESERVED.indexOf(param1) < 0;"),
			"the reserved names are Object's own members");
		for (const char* name : {"constructor", "hasOwnProperty", "isPrototypeOf", "propertyIsEnumerable", "setPropertyIsEnumerable", "toLocaleString", "toString",
				 "valueOf"}) {
			Expect(hsb::ObjectMemberName(name) && Has(json, std::string("\"") + name + "\""), std::string("the movie and the plugin both refuse ") + name);
		}
		Expect(InOrder(FunctionBody(json, "parse", "internal static"), {"try", "var p:HsbJson = new HsbJson();", "return out;", "catch(err:Error) { }", "return null;"}),
			"parse returns null instead of throwing");
		Expect(Has(FunctionBody(json, "object"), "if(this.bad || !safeKey(key)) { this.bad = true; return null; }"), "a JSON key naming an Object member makes the file invalid");
		const std::string load = FunctionBody(model, "load", "internal");
		Expect(InOrder(load, {"try", "var kept:Object = {};", "this.pills = next;", "this.keep = kept;", "return next.length;", "catch(err:Error) { }",
				   "return LOAD_FAILED;"}) && CountOf(load, "this.pills = ") == 1 && CountOf(load, "this.keep") == 1,
			"load takes a file in whole or not at all, and never throws");
		Expect(InOrder(FunctionBody(model, "readShared", "internal static"), {"try { return readSharedText(param1); }", "catch(err:Error) { }", "return null;"}),
			"readShared returns null instead of throwing");
		Expect(Has(FunctionBody(model, "tabKey", "internal static"), "return out.length > 0 && HsbJson.safeKey(out) ? out : \"Tab\";") &&
				InOrder(FunctionBody(model, "columnId", "internal static"), {"if(!HsbJson.safeKey(id)) { return \"\"; }", "spoken"}) &&
				Has(FunctionBody(model, "clean", "internal static"), "var out:Object = {\"id\":HsbJson.safeKey(id) ? id : \"\",\"name\":name};"),
			"tab keys, column ids and pill ids from files never name an Object member");
		const std::string readOne = FunctionBody(ReadFile(as / "HsbPillImport.as"), "readOne");
		Expect(InOrder(readOne, {"entry.loading = false;", "entry.bad = true;", "HsbPillModel.readShared(param4)", "entry.pills = data.pills;", "entry.bad = false;"}),
			"an import entry is bad until its file is taken in");
		Expect(InOrder(FunctionBody(hub, "apply", "public"), {"try { this.applyKey(line.substring(0,eq),line.substring(eq + 1)); }",
				   "catch(err:Error) { this.note(\"SETTINGS fault \" + err.errorID); }"}) &&
				Has(FunctionBody(hub, "applyKey"), "if(HsbJson.safeKey(param1.substring(4))) { this.columnSets[param1.substring(4)] = v; }"),
			"a settings line that fails is skipped, and a column key never names an Object member");
		Expect(InOrder(save, {"var retry:Boolean = this.pillsLock == \"full\" || this.pillsLock == \"unsavable\";", "if(this.pillsLock.length > 0 && !retry)",
				   "return false;", "if(text.length > HsbJson.MAX_CHARS)", "this.lockPills(\"full\");", "return false;", "if(HsbJson.parse(text) == null)",
				   "this.lockPills(\"unsavable\");", "return false;", "if(retry) { this.lockPills(\"\"); }", "this.fileOp(\"PROFILE\",[\"WRITE\"],text,"}),
			"the movie never writes a profile it could not read back");
		Expect(Has(FunctionBody(hub, "pillsWarning", "internal"), "case \"unsavable\": return \"Pill changes are not saved: a pill holds data the file cannot keep\";"),
			"a profile the reader would refuse is explained on screen");
		const std::string clean = FunctionBody(model, "clean", "internal static");
		Expect(InOrder(clean, {"var extra:* = param1[key];", "var plain:Boolean = extra == null || extra is String || extra is Number || extra is Boolean;",
				   "if(plain && out[key] === undefined && "}),
			"a pill keeps only plain unknown values, so a single-pill import cannot nest the profile past the reader's depth");
		Expect(InOrder(FunctionBody(json, "parse", "internal static"), {"if(param1.length > 0 && param1.charCodeAt(0) == 0xFEFF) { param1 = param1.substring(1); }",
				   "if(param1.length > MAX_CHARS) { return null; }"}),
			"a file saved with a byte-order mark still reads");
		Expect(Has(model, "if(param1.length > HsbJson.MAX_CHARS) { return LOAD_TOO_BIG; }"), "a profile too long to parse is reported as such");
		Expect(Has(browser, "var pillsWarn:String = this.hsb.pillsWarning();"), "the browser says when pill changes are not saved");
		// Scaleform may count a character outside the Basic Multilingual Plane as one character,
		// and UTF-8 stores it in 4 bytes.
		const std::string head = "internal static const MAX_CHARS:int = ";
		const std::size_t at = json.find(head);
		const long maxChars = at == std::string::npos ? -1 : std::strtol(json.c_str() + at + head.size(), nullptr, 10);
		Expect(maxChars > 0 && static_cast<std::size_t>(maxChars) * 4 <= hsb::kMaxProfileBytes &&
			static_cast<std::size_t>(maxChars) * 4 + 64 <= hsb::kMaxRequestBytes, "the movie's largest profile fits the plugin's read and request caps");
	}

	// Card numbers are cached only for the previewed part while the palette and card are shown.
	{
		const std::string learn = FunctionBody(browser, "learn", "internal");
		// v5: the maker is read from every card first; the numbers keep the same guard.
		Expect(InOrder(learn, {"if(param1 == null) { return; }",
				   "if(!Boolean(param1.bShowWidget) || this.data == null || !Boolean(this.data.bShowWidget) || r == null || this.cleanText(param1.sModuleName).toLowerCase() != this.cleanText(r.name).toLowerCase())",
				   "return;", "row.stats = {};"}) && !Has(learn, "learnMaker"),
			"ModuleInfo for another module never lands on the previewed row, and a card does not regroup makers");
		Expect(InOrder(FunctionBody(browser, "onParts", "internal"), {"if(!Boolean(param1.bShowWidget))", "this.previewId = \"\";", "this.nativeSel = \"\";"}),
			"a closed palette forgets its preview");
		Expect(Has(browser, "private var jumpIdx:int = -1;"), "a category jump starts with nothing pending");
		Expect(Has(FunctionBody(browser, "goIndex"), "this.sendCategory(param1 - from);") &&
			CountOf(FunctionBody(browser, "goIndex"), "Category(") == 1 &&
			!Has(FunctionBody(browser, "jumpLanding"), "Category("),
			"a category jump sends one offset and does not walk a step per event");
		Expect(Has(FunctionBody(browser, "gridKey"), "if(this.gridFocus < tiles.length) { this.onAct(\"cat\",String(tiles[this.gridFocus].id)); }") &&
			Has(FunctionBody(browser, "onAct", "override internal"), "if(this.lap != null && param1 != \"collapse\" && param1 != \"grid\") { return; }"),
			"the category grid takes no pick while it is still reading the ring");
		Expect(Has(learn, "row.stats[sid] = pct ? Number(s.fValue) * 100 : Number(s.fValue);") &&
			Has(FunctionBody(browser, "unitOf"), "return param1 != this.statId && this.statPct[param1] === true ? \"%\" : \"\";"),
			"percentage stats are cached, compared and shown in percent, as the game card shows them");
	}

	Expect(Has(colors, "var got:Boolean = !isNaN(hsbNow[0]) && !isNaN(hsbNow[1]) && !isNaN(hsbNow[2]);") &&
		Has(colors, "if(got)") && Has(colors, "this.slots[tab] = hsbNow;") &&
		Has(FunctionBody(colors, "clamp01", "private static"), "if(isNaN(param1)) { return 0; }"), "a slot color is never NaN");
	// While a scheme walk runs, sel is the slot the walk is on: a walk started then (another
	// preview, or Export ending the preview) must still return to the player's slot and control.
	Expect(Has(FunctionBody(colors, "walking"), "return this.steps.length > 0 || this.waitTab >= 0;") &&
			InOrder(FunctionBody(colors, "applySlots"), {"if(!this.walking())", "this.walkHome = this.sel != null ? int(this.sel.iSelectedTab) : 0;",
				"this.walkCtl = this.sel != null ? int(this.sel.iSelectedControl) : HUE;", "this.steps = [];", "this.queueSlots(param1);"}) &&
			InOrder(FunctionBody(colors, "queueSlots"), {"var home:int = this.walkHome;", "var ctl:int = this.walkCtl;",
				"this.steps.push({\"kind\":\"tab\",\"v\":home});", "this.steps.push({\"kind\":\"ctl\",\"v\":ctl});"}) &&
			InOrder(FunctionBody(colors, "discover"), {"if(!this.walking()) { this.walkHome =", "var home:int = this.walkHome;"}) &&
			InOrder(FunctionBody(colors, "onAct", "override internal"), {"case \"slot\":", "this.walkHome = at;", "this.steps.push({\"kind\":\"tab\",\"v\":at});"}) &&
			Has(FunctionBody(colors, "onPress", "override internal"), "this.walkCtl = this.sliderKind;"),
		"a color walk started while another runs returns to the player's slot and control, not the walk's");
	// Colors: TAKE FROM PART, select a part, preview took a second press. An apply walk
	// is now checked: each slot it set is read back from the game, and a slot the game
	// does not show is sent once more; ColorInitializationData during the walk keeps it.
	Expect(Has(colors, "private var job:Object = null;") && Has(colors, "private static const APPLY_RESENDS:int = 1;") && Has(colors, "private static const COLOR_SLACK:int = 16;") &&
			InOrder(FunctionBody(colors, "applySlots"), {"this.job = {\"slots\":param1,\"tries\":0};", "this.steps = [];", "this.queueSlots(param1);"}) &&
			InOrder(FunctionBody(colors, "queueSlots"), {"this.steps.push({\"kind\":\"tab\",\"v\":i});", "this.steps.push({\"kind\":\"ctl\",\"v\":k});",
				"this.steps.push({\"kind\":\"val\",\"v\":sent});", "set.push(i);", "if(pass == 0 && !this.queueReadBack(set)) { this.job = null; }",
				"if(pass > 0) { this.job = null; }", "this.steps.push({\"kind\":\"tab\",\"v\":home});"}) &&
			InOrder(FunctionBody(colors, "queueReadBack"), {"if(param1.length == 0) { return false; }", "if(other < 0) { return false; }", "this.steps.push({\"kind\":\"mark\"});",
				"this.steps.push({\"kind\":\"tab\",\"v\":other,\"read\":true});", "this.steps.push({\"kind\":\"tab\",\"v\":int(param1[i]),\"read\":true});",
				"this.steps.push({\"kind\":\"check\"});", "return true;"}) &&
			Has(FunctionBody(colors, "tick", "internal"), "else if(s.kind == \"check\") { this.checkApply(); }"),
		"an apply walk sets each slot, reads each back by entering it again, and ends with a check before it goes home");
	Expect(InOrder(FunctionBody(colors, "checkApply"), {"if(job == null) { return; }",
				"var fresh:Boolean = this.slots[i] != null && int(this.seen[i]) > stamp;",
				"var differs:Boolean = want[i] != null && this.tabs[i].enabled == true && (!fresh || !sameColor(want[i] as Array,this.slots[i] as Array));",
				"if(bad == 0)", "this.hsb.note(\"COLORS apply ok resends=\" + int(job.tries));", "this.job = null;",
				"if(int(job.tries) >= APPLY_RESENDS)", "this.hsb.note(\"COLORS apply differs slots=\" + bad);", "this.job = null;",
				"job.tries = int(job.tries) + 1;", "this.hsb.note(\"COLORS apply resend slots=\" + bad);", "this.steps = [];", "this.queueSlots(again);"}) &&
			InOrder(FunctionBody(colors, "sameColor", "internal static"), {"if(param1 == null || param2 == null) { return false; }", "HsbKit.hsb(clamp01(Number(param1[0]))",
				"if(Math.abs(int((a >> shift) & 255) - int((b >> shift) & 255)) > COLOR_SLACK) { return false; }"}),
		"the check sends the slots the game does not show once more, at most once, and logs counts only; colors are compared as RGB with slack");
	Expect(InOrder(FunctionBody(colors, "discover"), {"if(this.tabs.length == 0) { return; }", "if(this.job != null && this.walking())", "this.hsb.note(\"COLORS walk kept left=\" + this.steps.length);",
				"return;", "if(!this.walking()) { this.walkHome =", "this.steps = [];"}) &&
			InOrder(FunctionBody(colors, "closed"), {"if(this.job != null) { this.hsb.note(\"COLORS apply dropped left=\" + this.steps.length); }", "this.job = null;", "this.steps = [];"}) &&
			InOrder(FunctionBody(colors, "cancelPreview"), {"this.applySlots(this.before.slots as Array);", "this.previewing = false;"}),
		"ColorInitializationData during an apply walk keeps the walk; closing Colors drops it; CANCEL goes back the same checked way");
	// The checked walk is steps on the queue the settle already works off: no timer,
	// no listener, and nothing that runs when no walk is queued.
	for (const char* fn : {"applySlots", "queueSlots", "queueReadBack", "checkApply", "sameColor", "discover"}) {
		const std::string body = FunctionBody(colors, fn, std::string(fn) == "sameColor" ? "internal static" : "private");
		Expect(!body.empty() && !Has(body, "addEventListener") && !Has(body, "Timer") && !Has(body, "ENTER_FRAME") && !Has(body, "fileOp") && !Has(body, "this.hsb.settle()"),
			std::string("Colors ") + fn + " adds no listener, timer, file call or settle of its own");
	}
	Expect(InOrder(FunctionBody(colors, "tick", "internal"), {"if(this.steps.length == 0) { return; }", "var s:Object = this.steps.shift();", "if(this.steps.length == 0) { this.hsb.mark(\"Colors\"); }",
				"else { this.hsb.settle(); }"}),
		"the settle is kept only while steps remain: an idle Colors panel does no frame work");
	Expect(Has(FunctionBody(ReadFile(as / "HsbDialog.as"), "safeFileName", "internal static"), "return device ? out + \"_\" : out;"),
		"an exported name is never a Windows device name");
	// Review B3: an export or a saved scheme never replaces a player's file of the same name.
	{
		const std::string dialog = ReadFile(as / "HsbDialog.as");
		std::size_t writes = 0;
		std::size_t shareWrites = 0;
		for (const auto& entry : fs::directory_iterator(as)) {
			if (entry.path().extension() != ".as") continue;
			const std::string text = ReadFile(entry.path());
			writes += CountOf(text, "\"WRITE\"");
			shareWrites += CountOf(text, "[\"WRITE\",\"user\",");
		}
		const std::string share = FunctionBody(hub, "writeShare", "internal");
		const std::string stateWrite = FunctionBody(ReadFile(as / "HsbColors.as"), "saveState");
		Expect(writes == 3 && shareWrites == 1 &&
				Has(share, "self.fileOp(param1,[\"WRITE\",\"user\",file],String(param5(n)),function(param7:Boolean, param8:String):void") &&
				Has(FunctionBody(hub, "savePills", "internal"), "this.fileOp(\"PROFILE\",[\"WRITE\"],text,") &&
				Has(stateWrite, "this.hsb.fileOp(\"SCHEMES\",[\"STATE\",\"WRITE\"],text,") &&
				Has(stateWrite, "var text:String = stateText(this.pins,this.gone);") &&
				!Has(stateWrite, "[\"WRITE\",\"user\""),
			"the movie writes in three places only: the pills profile, new shared files through writeShare, and the scheme state file");
		Expect(InOrder(share, {"var n:int = param3;", "var file:String = String(param4(n)) + param2;", "self.fileOp(param1,[\"WRITE\",\"user\",file],String(param5(n)),",
					   "if(!param7 && param8 == \"exists\" && n < SHARE_TRIES)", "n++;", "attempt();", "return;",
					   "param6(param7,param7 && param8.length > 0 ? param8 : file,param7 ? n : (param8 == \"exists\" ? -1 : 0));"}) &&
				Has(hub, "internal static const SHARE_TRIES:int = 9;"),
			"a shared file whose name is taken goes to the next free number, up to nine tries, and the caller learns the name written");
		Expect(InOrder(FunctionBody(hub, "numberedName", "internal static"), {"if(param2 <= 1) { return param1.substring(0,param3); }",
					   "var tail:String = \" \" + param2;", "return HsbPillModel.trim(param1.substring(0,param3 - tail.length)) + tail;"}),
			"a numbered name keeps its number within the length cap");
		const std::string exportPill = FunctionBody(dialog, "exportNow", "private static");
		Expect(InOrder(exportPill, {"var stem:String = safeFileName(String(param3.name));", "var text:String = HsbPillModel.pillFile(param3);",
					   "param2.writeShare(\"PILLS\",\".json\",1,function(param4:int):String { return HorizonShipBuilder.numberedName(stem,param4,MAX_STEM); },",
					   "function(param4:int):String { return text; }", "d.state = param4 ? \"ok\" : (param6 < 0 ? \"taken\" : \"fail\");",
					   "if(param4) { d.fileName = param5; }"}) &&
				!Has(exportPill, "fileOp(") && Has(dialog, "internal static const MAX_STEM:int = 40;") && hsb::kMaxFileStem == 40 &&
				Has(FunctionBody(dialog, "safeFileName", "internal static"), "out.length < MAX_STEM") &&
				InOrder(FunctionBody(dialog, "paintExport"), {"var failed:Boolean = this.state == \"fail\" || this.state == \"taken\";",
							"k.label(this,pad,y,failed ? \"Not saved to\" : \"Saved to\",12,HsbKit.MUTED);",
							"msg = this.state == \"taken\" ? \"Not saved: \" + HorizonShipBuilder.SHARE_TRIES + \" files already use this name\" : \"Could not save the file\";"}),
			"a pill export never replaces an earlier file: it takes the next free name and shows it, or says every name is taken");
		const std::string writeScheme = FunctionBody(colors, "writeScheme");
		Expect(InOrder(writeScheme, {"var nameFor:Function = function(param3:int):String { return HorizonShipBuilder.numberedName(base,param3,NAME_MAX); };",
					   "while(param2 && first < HorizonShipBuilder.SHARE_TRIES && this.schemeByName(nameFor(first)) >= 0) { first++; }",
					   "this.hsb.writeShare(\"SCHEMES\",\".ini\",first,function(param3:int):String { return HsbDialog.safeFileName(nameFor(param3)); },",
					   "return schemeText({\"name\":nameFor(param3),\"author\":param1.author,\"slots\":param1.slots});",
					   "self.note1 = param5 < 0 ? \"Not saved: \" + HorizonShipBuilder.SHARE_TRIES + \" scheme files already use this name\" : \"Could not save the scheme file\";",
					   "var written:String = nameFor(param5);", "if(param2)", "param1.name = written;", "param1.file = param4;",
					   "self.exported = {\"name\":written,\"file\":param4};"}) &&
				!Has(writeScheme, "fileOp(") && Has(colors, "private static const NAME_MAX:int = 32;") &&
				Has(FunctionBody(colors, "parseScheme", "internal static"), "if(key == \"name\") { out.name = HsbPillModel.safeName(val,NAME_MAX,false); }") &&
				Has(FunctionBody(colors, "saveScheme"), "\"file\":\"\""),
			"a saved or exported scheme never replaces a file: the file and the scheme take the next free name together");
		Expect(InOrder(FunctionBody(colors, "onAct", "override internal"), {"case \"export\":", "this.startExport();"}) &&
				InOrder(FunctionBody(colors, "startExport"), {"this.naming = true;", "this.nameMode = \"export\";", "this.hsb.beginText(this);"}) &&
				InOrder(FunctionBody(colors, "exportAs"), {"var name:String = HsbPillModel.safeName(param1,NAME_MAX);",
					   "if(s != null && String(s.source) == \"user\" && String(s.file).length > 0 && String(s.name) == name)",
					   "this.exported = {\"name\":String(s.name),\"file\":String(s.file)};", "return;",
					   "this.writeScheme({\"name\":name,\"source\":\"user\",\"author\":s != null ? s.author : \"\",\"file\":\"\",\"slots\":slots},false);"}),
			"exporting asks for a name first; the player's own scheme under its own name names its file and writes nothing");
	}
	// Flight Check tabs click the game's own tab bar, which selects and reports the tab itself.
	{
		const std::string flight = ReadFile(as / "HsbFlight.as");
		const std::string act = FunctionBody(flight, "onAct", "override internal");
		Expect(InOrder(act, {"entry = bar != null ? bar.GetClipByIndex(index) as EventDispatcher : null;",
				   "if(!this.hsb.clickNative(entry) && index >= 0 && index < this.tabTypes.length)",
				   "this.hsb.send(\"ShipEditor_OnFlightCheckTabChanged\",{\"tabType\":int(this.tabTypes[index])});"}),
			"a Flight Check tab click goes through the game's tab bar");
		Expect(Has(FunctionBody(hub, "clickNative", "internal"), "param1.dispatchEvent(new MouseEvent(MouseEvent.CLICK));"),
			"the hub presses the vanilla control with a plain click");
		Expect(Has(FunctionBody(flight, "nativeTabs"), "return host.FlightCheck_mc.FlightCheckCategories_mc;") &&
			Has(FunctionBody(flight, "selectedTab"), "var n:int = int(bar.selectedIndex);"), "the highlighted tab is the game's selected tab");
		Expect(Has(FunctionBody(flight, "coversVanilla", "internal"), "if(Boolean(param1.bShowWeapons)) { return (param1.aWeaponGroups as Array) != null; }") &&
				Has(FunctionBody(hub, "coverAll"), "if(key == \"Flight\" && bare) { on = false; }") &&
				InOrder(act, {"if(param1 == \"weapon\")", "this.hsb.send(\"ShipEditor_OnWeaponGroupChanged\",{\"groupNum\":int(picked.uGroupNum),\"value\":int(picked.uValue)});"}) &&
				Has(FunctionBody(flight, "paintWeapons"), "k.label(this,textX,y + (rowH - 4 - k.u(20)) / 2,label,15,k.accent,true,1,40);"),
			"weapon groups from FlightCheckData are drawn here and a row sends the game's own assignment event; without that list the game's panel stays up");
		const std::string readOnly = FunctionBody(browser, "setReadOnly", "internal");
		Expect(Has(hub, "this.browser.setReadOnly(flightOn);") && !Has(hub, "this.browser.readOnly =") &&
				InOrder(readOnly, {"if(this.readOnly == param1) { return; }", "this.endFind(\"read only\");", "this.endKeys(\"read only\");", "this.closeGrid();", "this.invalidate();"}),
			"opening or closing Flight Check repaints the list in its read-only view");
		// Leaving Flight Check, the game refills its hidden list in game order (PartEntries, then the
		// palette's Update) while Horizon's list is still read-only; without a fresh feed a hover or
		// click would pick the part at that row of the game's order.
		Expect(InOrder(readOnly, {"if(param1)", "else", "this.rebuild();", "this.refeed();", "this.ensureVisible(this.selId);", "this.invalidate();"}),
			"leaving Flight Check rebuilds the grouped rows and feeds the hidden list again");
		Expect(Has(FunctionBody(browser, "paint", "internal"), "if(!this.readOnly) { y = this.paintStrip(w,pad,y); }") &&
				InOrder(FunctionBody(browser, "paintCats"), {"var live:Boolean = !this.readOnly;", "if(live) { this.hit(param2 - 4,y,14 + qT.width + 6,tileH,stepAct,-1); }",
					"if(live) { this.hit(tx - 2,y,tT.width + 12 + 6,tileH,stepAct,1); }", "live && t != 1,stepAct,t - 1);", "if(live)", "\"grid\");"}) &&
				Has(FunctionBody(browser, "paintFindScope"), "if(this.upgrade || this.readOnly) { return param3; }") &&
				Has(FunctionBody(browser, "findBox"), "if(live) { this.hit(param1,param2,param3,param4,\"find\"); }"),
			"the read-only list offers no pills, sort, columns, category steps or Find");
	}

	// Hide all takes every panel off the screen, tabs included; a panel's own fold is kept.
	{
		const std::string hideReadme = ReadFile(root / "README_P0.md");
		const std::string hubPaints = FunctionBody(hub, "paintPower") + FunctionBody(hub, "paintCard") + FunctionBody(hub, "paintCredits") + FunctionBody(hub, "paintStats") +
			FunctionBody(hub, "paintHints") + FunctionBody(hub, "paint") + FunctionBody(hub, "paintUpgrade");
		Expect(Has(FunctionBody(hub, "shown"), "return this.vis[param1] == true && !this.hideAll;") &&
				Has(FunctionBody(hub, "folded"), "return this.collapsed[param1] == true;") && !Has(hub, "TABBED") &&
				!Has(hub, "this.collapsed[\"Browser\"] == true") && Has(hub, "this.browser.collapsed = this.folded(\"Browser\");") &&
				CountOf(hubPaints, "this.shown(\"") == 10 && !Has(hubPaints, "this.vis[") &&
				InOrder(FunctionBody(hub, "paintCluster"), {"b.visible = this.vis[\"Cluster\"] == true;", "k.put(label,this.hideAll ? \"SHOW ALL\" : \"HIDE ALL\");", "b.hit(bx,0,bw,h,\"hide\");"}),
			"Hide all hides every panel and tab, each paint asks the one place that knows, and only the header button stays");
		Expect(InOrder(FunctionBody(hub, "toggleHide", "internal"), {"this.hideAll = !this.hideAll;", "this.markAll();", "this.note(\"HIDEALL \" + (this.hideAll ? 1 : 0) + \" panels=\" + up);"}) &&
				CountOf(hub, "this.toggleHide()") == 2 && Has(FunctionBody(hub, "onKey"), "if(param1 == \"hide\") { this.toggleHide(); return; }") &&
				Has(FunctionBody(hub, "act", "internal"), "case \"hide\": this.toggleHide(); break;") &&
				!Has(FunctionBody(hub, "setCollapsed", "internal"), "hideAll"),
			"the key and the header button are one switch, every panel is marked once, and folding a panel is its own state");
		Expect(InOrder(FunctionBody(browser, "openPart"), {"if(!this.visible || this.collapsed) { return false; }", "if(this.rowById(param1) == null) { return false; }"}) &&
				Has(hideReadme, "H takes every Horizon panel off the screen, the parts list and every panel that was folded to its tab included") &&
				Has(hideReadme, "`HIDEALL <0|1> panels=<n>`"),
			"a hidden or folded parts list opens no part menu, and the readme says what Hide all does");
	}

	const std::string probe = ReadFile(as / "HorizonShipBuilderProbe.as");
	Expect(Has(probe, "captureOn = false") && Has(probe, "enumerateFonts(false)") && !Has(probe, "enumerateFonts(true)") && !Has(probe, "stopPropagation") &&
		!Has(probe, "Keyboard.F9") && Has(probe, "PROBE off"), "the debug probe stays quiet and swallows nothing");
}

// ---- plugin pins --------------------------------------------------------------------------------

static void CheckPlugin(const fs::path& root)
{
	const std::string plugin = ReadFile(root / "src" / "probe.cpp");
	Expect(!plugin.empty(), "plugin source read");
	Expect(Has(plugin, "ProbeMayAppend") && Has(plugin, "ShouldRestoreWndProc") && Has(plugin, "DllMain") && Has(plugin, "hsbDll") &&
			!Has(plugin, "AdvanceFrame") && !Has(plugin, "WriteSafeData"),
		"the plugin keeps its log guard and unhook rule and does not hook the movie frame");
	Expect(!Has(plugin, "this line is only a test") && !Has(plugin, "TryHudOnce") && !Has(plugin, "ShowHUDMessageEvent") &&
			!Has(plugin, "kHudText") && !Has(plugin, "g_hudTried"),
		"the plugin does not post the leftover HUD probe toast");
	Expect(!Has(plugin, "SendMessage") && Has(plugin, "PostMessageW"), "the job side never waits on the window");
	Expect(Has(plugin, "if (invoked && ping.rfind(\"0.2\", 0) == 0) g_movieGen.store(kMovieGen);"), "only a 0.2 movie gets fed input");
	Expect(Has(plugin, "constexpr std::size_t kFileQueueCap = 64;"), "the plugin's file queue matches the movie's cap");

	const auto jobA = plugin.find("JOBTICK-BEGIN");
	const auto jobB = plugin.find("JOBTICK-END");
	Expect(jobA != std::string::npos && jobB != std::string::npos && jobB > jobA, "job tick is marked");
	if (jobA != std::string::npos && jobB != std::string::npos && jobB > jobA) {
		const std::string job = plugin.substr(jobA, jobB - jobA);
		Expect(!Has(job, "Invoke") && !Has(job, "SetWindowLongPtr") && !Has(job, "_wfopen"), "the job tick neither calls Scaleform nor opens files itself");
		Expect(Has(job, "RunFileJobs()"), "file requests run on the job tick");
		Expect(Has(job, "EnsureMakerFiles()") && Has(job, "EnsureClassFiles()"), "the maker list and the plugin class letters are loaded on the job tick");
		Expect(Has(job, "TryIndex();"), "the finished index string is built on the job tick");
		Expect(Has(job, "FlushMakerUser()"), "a player assignment is saved on the job tick");
	}

	const std::string wnd = CppBody(plugin, "LRESULT CALLBACK ProbeWnd(");
	const std::string input = CppBody(plugin, "bool HandleBuilderInput(");
	const std::string typed = CppBody(plugin, "void FeedTypedChars(");
	Expect(!wnd.empty() && !input.empty() && !typed.empty(), "the window procedure and input path are present");
	Expect(Has(wnd, "if (g_menuOpen.load() && g_movieGen.load() == kMovieGen) {\n\t\t// A raw record kept from the game still goes to DefWindowProc, which frees it.\n\t\tif (HandleBuilderInput(hwnd, msg, wp, lp)) return msg == WM_INPUT ? DefWindowProcW(hwnd, msg, wp, lp) : 0;"),
		"input is handled only while a 0.2 builder is open");
	for (const std::string* body : {&wnd, &input, &typed}) {
		Expect(!Has(*body, "Fact(") && !Has(*body, "_wfopen") && !Has(*body, "Invoke") && !Has(*body, "SetWindowLongPtr"),
			"the window thread logs nothing per message, opens no file and never calls Scaleform");
	}
	Expect(Has(plugin, "note = hsb::NoteOverlayEvent(g_overlay, menu, event.opening);") &&
			Has(plugin, "overlay opened name=") && Has(plugin, "overlay closed name=") &&
			Has(ReadFile(root / "src" / "hsb_guard.h"), "return name == kCrewMenuName;"),
		"only an allowlisted menu sets the overlay flag, and the log names that menu");
	Expect(InOrder(input, {"if (g_overlayOpen.load()) return false;", "hsb::PointerEdge(!release, release, false, hsb::HotContains(hot, sx, sy), g_buttonsEaten.Held(button));"}) &&
		Has(input, "hsb::PointerEdge(!release, release, false, hsb::HotContains(hot, sx, sy), g_buttonsEaten.Held(button));") &&
		Has(input, "g_buttonsEaten.Set(button, !release && call.eat);"), "buttons follow PointerEdge, and a release follows its press");
	Expect(Has(input, "hsb::PointerEdge(false, false, true, hsb::WheelInside(in, hot, sx, sy), false);") && Has(input, "hsb::WheelSteps(GET_WHEEL_DELTA_WPARAM(wp), g_wheelRest);") &&
			CountOf(input, "hsb::HotContains(hot, sx, sy)") == 1,
		"the wheel follows PointerEdge inside the area WheelInside names, and keeps fine-wheel remainders");
	Expect(Has(input, "const hsb::KeyCall call = hsb::KeyPress(vk, KeyChar(vk), ctrl, alt, shift, repeat, in);") && Has(input, "if (!repeat) g_keysEaten.Set(vk, call.eat);") &&
		Has(input, "g_eatChar = eat;"), "keys follow KeyPress, and a character goes with its key");
	Expect(InOrder(input, {"if (!repeat) g_keysEaten.Set(vk, call.eat);", "const bool eat = call.eat || (repeat && g_keysEaten.Held(vk));", "return eat;"}),
		"the repeats of a key Horizon took stay Horizon's until its release");
	Expect(Has(input, "case WM_INPUT: {\n\t\tg_cRaw.fetch_add(1);\n\t\tconst bool eat = RawInputEaten(hwnd, lp, in, hot);"), "raw input is counted and follows the raw rules");
	Expect(Has(input, "case WM_MOUSEMOVE:") && Has(input, "if (hsb::MoveEdge().feed) Feed(\"M M \"") && Has(input, "return false;\n\t}\n\tcase WM_LBUTTONDOWN:"),
		"moves are fed and never swallowed, so Scaleform still receives WM_MOUSEMOVE over Horizon panels");
	Expect(InOrder(CppBody(plugin, "bool RawInputEaten("), {"if (flags == 0) {", "NoteFreeAddMove();", "return false;", "const bool modal = in.capture || in.text || in.arrange;", "hsb::RawMouseEdge(flags, modal"}),
		"raw motion returns before the modal press rules, so Settings capture cannot eat mouse motion");
	Expect(Has(plugin, "InstallFreeAddHooks();") && Has(plugin, "g_freeAdd.OnSelectEnd") && Has(plugin, "ClearSnapIfIgnored") &&
			!Has(plugin, "AdvanceFrame") && Has(ReadFile(root / "src" / "hsb_freeadd.h"), "suppress.store(attachTarget < 0") &&
			Has(plugin, "RestoreFn(base + hsb::kSelectRva") &&
			Has(plugin, "bool SelectHook(void* addState, void* editorSlot, void* arg8, bool arg9)") &&
			Has(plugin, "ViewFromSelectArg(editorSlot)") && Has(plugin, "FreeAddSelectArms(placed, attach)") &&
			Has(plugin, "void FollowHook(void* view)") && Has(plugin, "kFollowSteal") && Has(plugin, "kSelectSteal"),
		"the Free Add gate hooks select and follow once, and raw motion still reaches the game");
	Expect(!Has(plugin, "g_mouseDown") && !Has(plugin, "RawMotionButtons") && !Has(plugin, "move.eat"),
		"the window hook does not keep a held-button mask for swallowing mouse motion");
	Expect(Has(ReadFile(root / "README_P0.md"), "Moves are never swallowed") &&
			Has(ReadFile(root / "README_P0.md"), "2560x1440 onto a 1920x1080 stage"),
		"the README says moves reach Scaleform and that 1440p maps onto the 1080p stage");
	Expect(Has(plugin, "// Window thread only.\nhsb::PressLedger g_keysEaten;\nhsb::PressLedger g_buttonsEaten;\n") &&
		CountOf(plugin, "g_keysEaten.") == CountOf(input, "g_keysEaten.") + CountOf(wnd, "g_keysEaten.") &&
		CountOf(plugin, "g_buttonsEaten.") == CountOf(input, "g_buttonsEaten.") + CountOf(wnd, "g_buttonsEaten."), "only the window thread touches the press ledgers");
	Expect(Has(typed, "ToUnicodeEx(vk, scan, state, buf, 4, 4, GetKeyboardLayout(0));") && Has(typed, "if (!hsb::CharForText(code, in)) continue;"),
		"typed characters keep the dead-key state and pass CharForText");
	Expect(Has(plugin, "Fact(\"input\", CountsNow());"), "the close line holds counts only");
	Expect(Has(plugin, "if (tid != GetCurrentThreadId())") && Has(plugin, "SetMember(\"hsbDll\", fn)") &&
			Has(plugin, "void DriveFromInput()"),
		"a drive runs on the movie thread, through the callback the movie calls");
	Expect(Has(plugin, "GetMember(\"BGSCodeObj\", &code)") && Has(plugin, "code.SetMember(\"hsbDll\", fn)") &&
			!Has(plugin, "menu->menuObj.SetMember(\"hsbDll\"") &&
			!Has(plugin, "g_callbackFailed") &&
			Has(plugin, "callback installed") && Has(plugin, "callback wait no-code") &&
			Has(plugin, "if (g_menuOpen.load() && !g_callbackNoted.load()) TryInstallCallback();") &&
			Has(plugin, "if (!g_menuOpen.load() || g_indexBuilt.load() || !g_settingsRead.load()) return;") &&
			InOrder(CppBody(plugin, "void EnsureIndex("), {"if (!g_settingsRead.load()) return;", "if (g_makerFileState.load() == 0) return;", "if (g_classFileState.load() == 0) return;", "if (g_indexBuilt.exchange(true)) return;"}) &&
			Has(plugin, "index parts=%d classA=%d classB=%d classC=%d classM=%d noClass=%d") &&
			!Has(wnd, "TryIndex();") && !Has(wnd, "EnsureIndex();") && !Has(wnd, "BuildShipIndex") &&
			!Has(CppBody(plugin, "void InstallOnWindowThread("), "TryIndex();") &&
			!Has(CppBody(plugin, "void OnMovieCall("), "EnsureIndex();"),
		"the native function is registered on the code object, a missing one is retried without a frame poll, and the index waits for Probe before the once-per-open flag");
	const std::string splice = ReadFile(root / "actionscript" / "document_splice.as");
	const std::string hub = ReadFile(root / "actionscript" / "HorizonShipBuilder.as");
	Expect(Has(splice, "public var BGSCodeObj:Object;") &&
			InOrder(splice, {"super();", "this.RepairButtonHintData = new ButtonBaseData(\"$REPAIR\",[new UserEventData(\"Repair\",this.SendRepairEvent)]);", "this.BGSCodeObj = new Object();"}) &&
			Has(splice, "var native:Object = code != null ? code[\"hsbDll\"] : null;") &&
			Has(splice, "this.hsb.callbackDown();") && Has(splice, "public function hsbWake():void") &&
			Has(splice, "public function hsbMakers():void") && Has(hub, "public function makers():void") &&
			Has(FunctionBody(hub, "adapt"), "if(this.callbackHeld) { return; }") &&
			Has(FunctionBody(hub, "exchangeOnce"), "if(this.callbackLive) { this.dllReady = true; }") &&
			InOrder(FunctionBody(hub, "exchangeOnce"), {"var heldFiles:Array = this.fileOut.slice();", "var files:String = this.takeFiles();", "if(!this.callbackLive)", "this.fileOut.unshift(heldFiles[back]);"}) &&
			Has(hub, "public function callbackDown():void") && Has(hub, "public function wake():void"),
		"a missing native callback hides Horizon and leaves the vanilla clips clickable");

	// The Win32 file code lives in hsb_win32_files.h, so tests/profile_disk_test.cpp runs the
	// same code on a real disk; probe.cpp keeps no copy of its own.
	const std::string w32 = ReadFile(root / "src" / "hsb_win32_files.h");
	Expect(Has(plugin, "#include \"hsb_win32_files.h\"") && Has(plugin, "using hsb::w32::Win32ProfileDisk;") && Has(plugin, "using hsb::w32::ReadCapped;") &&
			Has(plugin, "using hsb::w32::WriteReplace;") && !Has(plugin, "bool ReadCapped(") && !Has(plugin, "bool WriteReplace(") &&
			!Has(plugin, "class Win32ProfileDisk") && !Has(plugin, "std::string NarrowPath("),
		"the plugin uses the shared Win32 file code");
	{
		const std::string diskTest = ReadFile(root / "tests" / "profile_disk_test.cpp");
		Expect(Has(diskTest, "#include \"hsb_win32_files.h\""), "the Windows disk test runs the plugin's own file code");
		std::size_t calls = 0;
		std::size_t inFolder = 0;
		for (const std::string& call : {std::string("Delete") + "FileW(", std::string("Remove") + "DirectoryW("}) {
			for (std::size_t at = diskTest.find(call); at != std::string::npos; at = diskTest.find(call, at + call.size())) {
				++calls;
				const std::string arg = diskTest.substr(at + call.size(), 12);
				if (arg.rfind("PathOf(", 0) == 0 || arg.rfind("dir.c_str()", 0) == 0 || arg.rfind("base.c_str()", 0) == 0) ++inFolder;
			}
		}
		Expect(calls > 0 && calls == inFolder && Has(diskTest, "const std::wstring base = std::wstring(tmp) + L\"hsb-profile-test-\" + std::to_wstring(GetCurrentProcessId()) + L\"\\\\\";") &&
				Has(diskTest, "g_folder = base + L\"My Games\\\\Starfield\\\\Data\\\\Interface\\\\HorizonUI\\\\shipbuilder\\\\\";"),
			"the Windows disk test clears files only in its own temp folder");
	}
	const std::string runFile = CppBody(plugin, "std::string RunFileRequest(");
	const auto diskAt = w32.find("class Win32ProfileDisk final : public ProfileDisk {");
	const auto diskEnd = diskAt == std::string::npos ? std::string::npos : w32.find("\n};\n", diskAt);
	const std::string disk = diskEnd == std::string::npos ? std::string() : w32.substr(diskAt, diskEnd - diskAt);
	Expect(!runFile.empty() && CountOf(runFile, "BuilderFileMayTouch(") >= 2 &&
			Has(disk, "bool MayTouch(ProfileFile file, bool write) override { return BuilderFileMayTouch(NarrowPath(PathOf(file)), write); }"),
		"every builder file goes through BuilderFileMayTouch");
	Expect(Has(runFile, "Win32ProfileDisk disk(g_docsBuilder);") && Has(runFile, "hsb::ProfileResult result = hsb::ProfileRead(disk, g_profileState);") &&
			Has(runFile, "hsb::ProfileResult result = hsb::ProfileWrite(disk, g_profileState, body);") &&
			Has(runFile, "hsb::ProfileResult result = hsb::ProfileSetAside(disk, g_profileState);") && !Has(plugin, "CopyFileW(") && !Has(w32, "CopyFileW("),
		"the profile's read, write and set-aside follow hsb_profile.h in the Documents shipbuilder folder");
	Expect(Has(plugin, "// Job thread only.\nhsb::ProfileState g_profileState;\n") && CountOf(plugin, "g_profileState") == CountOf(runFile, "g_profileState") + 1,
		"only the file jobs touch the profile hold");
	// Review A4: each line of the profile disk, so a slip in one is not passed by every check.
	Expect(Has(disk, "std::wstring PathOf(ProfileFile file) const { return folder_ + WidenAscii(ProfileFileName(file)); }"),
		"each profile file has its own path (names checked in CheckProfile)");
	Expect(InOrder(disk, {"bool Exists(ProfileFile file) override", "if (GetFileAttributesW(PathOf(file).c_str()) != INVALID_FILE_ATTRIBUTES) return true;",
				   "const DWORD err = GetLastError();", "return err != ERROR_FILE_NOT_FOUND && err != ERROR_PATH_NOT_FOUND;"}),
		"a profile file counts as missing only when the system says so");
	Expect(Has(disk, "bool Read(ProfileFile file, std::size_t cap, std::string& out) override { return ReadCapped(PathOf(file), cap, out); }") &&
			Has(disk, "bool WriteReplace(ProfileFile file, std::string_view text) override { return w32::WriteReplace(PathOf(file), std::string(text)); }") &&
			Has(disk, "void EnsureDir() override { EnsureDirsFor(PathOf(ProfileFile::kProfile)); }"),
		"the profile disk reads with the cap it is given, writes the file it is given, and makes the profile's folder");
	const std::string renameNew = CppBody(w32, "inline MoveResult RenameNew(");
	Expect(Has(disk, "MoveResult MoveNoReplace(ProfileFile from, ProfileFile to) override { return RenameNew(PathOf(from), PathOf(to)); }") &&
			InOrder(renameNew, {"if (MoveFileExW(from.c_str(), to.c_str(), MOVEFILE_WRITE_THROUGH)) return MoveResult::kOk;", "const DWORD err = GetLastError();",
						   "return err == ERROR_ALREADY_EXISTS || err == ERROR_FILE_EXISTS ? MoveResult::kExists : MoveResult::kFailed;"}) &&
			!Has(disk, "MOVEFILE_REPLACE_EXISTING") && !Has(renameNew, "MOVEFILE_REPLACE_EXISTING") && CountOf(w32, "MOVEFILE_REPLACE_EXISTING") == 1 &&
			!Has(plugin, "MOVEFILE_REPLACE_EXISTING") && !Has(plugin, "MoveFileExW("),
		"a set-aside never replaces an earlier bad copy");
	Expect(InOrder(runFile, {"if (ok) payload = std::move(result.payload);", "else failReason = std::move(result.payload);"}) &&
			Has(runFile, "if (!ok) payload = failReason;"),
		"a failed profile request tells the movie why");
	Expect(Has(runFile, "ok = ReadCapped(path, hsb::kMaxShareBytes, payload) && !hsb::HasNul(payload);") &&
			Has(runFile, "if (dirs.empty() || body.size() > hsb::kMaxShareBytes) break;"),
		"a share file with a NUL byte is refused, and share files are read and written within their cap");
	Expect(InOrder(CppBody(w32, "inline bool WriteFlushed("), {std::string("_wf") + "open_s(&file, path.c_str(), L\"wb\")",
				   "const bool wrote = fwrite(text.data(), 1, text.size(), file) == text.size();",
				   "const bool flushed = wrote && fflush(file) == 0 && _commit(_fileno(file)) == 0;", "const bool closed = fclose(file) == 0;",
				   "return flushed && closed;"}),
		"a file is written whole and flushed to disk, or the write fails");
	const std::string writeReplace = CppBody(w32, "inline bool WriteReplace(");
	Expect(InOrder(writeReplace, {"const std::wstring temp = path + L\".tmp\";", "if (!WriteFlushed(temp, text)) return false;",
				   "MoveFileExW(temp.c_str(), path.c_str(), MOVEFILE_REPLACE_EXISTING | MOVEFILE_WRITE_THROUGH)"}),
		"a write goes to a .tmp twin, is flushed to disk, then renamed over the file");
	// Review B3: an export or a saved scheme never replaces a player's file of the same name.
	const std::string writeNew = CppBody(w32, "inline MoveResult WriteNew(");
	Expect(InOrder(writeNew, {"if (GetFileAttributesW(path.c_str()) != INVALID_FILE_ATTRIBUTES) return MoveResult::kExists;",
				   "const std::wstring temp = path + L\".tmp\";", "if (!WriteFlushed(temp, text)) return MoveResult::kFailed;", "return RenameNew(temp, path);"}) &&
			!Has(writeNew, "MOVEFILE_REPLACE_EXISTING") && !Has(writeNew, "MoveFileExW("),
		"a new file goes to a .tmp twin, flushed, and is renamed only to a name no file or folder holds");
	Expect(InOrder(runFile, {"if (dirs.empty() || body.size() > hsb::kMaxShareBytes) break;", "EnsureDirsFor(path);",
				   "const hsb::MoveResult wrote = WriteNew(path, body);", "ok = wrote == hsb::MoveResult::kOk;", "if (ok) payload = r.args[1];",
				   "else if (wrote == hsb::MoveResult::kExists) failReason = std::string(hsb::kShareExists);"}) &&
			!Has(runFile, "WriteReplace(") && Has(plugin, "using hsb::w32::WriteNew;") && hsb::kShareExists == "exists",
		"a share write makes a new file and never replaces one; a name already taken fails with exists");
	Expect(InOrder(CppBody(w32, "inline bool ReadCapped("), {"if (out.size() + n > cap) {", "fits = false;", "out.append(buf, n);",
				   "const bool failed = ferror(file) != 0;", "fclose(file);", "if (!fits || failed) out.clear();", "return fits && !failed;"}),
		"a read over its cap, or one that fails partway, never passes for the whole file");
	Expect(InOrder(CppBody(w32, "inline void EnsureDirsFor("), {"for (wchar_t c : dir) {", "built.push_back(c);",
				   "if (c == L'\\\\' || c == L'/') CreateDirectoryW(built.c_str(), nullptr);", "CreateDirectoryW(dir.c_str(), nullptr);"}),
		"a write first makes every folder on its way");
	Expect(InOrder(runFile, {"if (!hsb::ParseFileRequest(line, r)) {", "const std::string id = hsb::RequestId(line);",
			   "return id.empty() ? std::string() : hsb::FileReply(id, false, \"\");"}), "a request that does not parse is answered");
	const std::string writeIni = CppBody(plugin, "void WriteIniNow(");
	Expect(InOrder(writeIni, {"const bool exists = FileExists(g_iniPath);", "const bool readOk = exists && ReadCapped(g_iniPath, kUserIniCap, existing);",
			   "if (!hsb::UserReadAllowsWrite(exists, readOk)) {",
			   "RequeueUpdates(updates);", "hsb::MergeSettings(existing, updates);", "if (!WriteReplace(g_iniPath, merged)) {", "RequeueUpdates(updates);"}),
		"the user ini is merged only after a full read, and a skipped or failed save is retried");
	Expect(Has(CppBody(plugin, "bool CoreIniMayRead("), "return hsb::HudIniMayRead(NarrowPath(path), NarrowPath(HudIniDir()));") &&
		Has(CppBody(plugin, "std::wstring HudIniDir("), R"CPP(return dir + L"\\Data\\Interface\\HorizonUI\\";)CPP"),
		"the HUD ini is read from the HUD's own folder only");
	for (const std::string* code : {&plugin, &w32}) {
		Expect(!Has(*code, std::string("Delete") + "File") && !Has(*code, "_wremove") && !Has(*code, "_wunlink") && !Has(*code, std::string("Remove") + "Directory"),
			"a bad profile is renamed, never deleted");
	}
	Expect(Has(plugin, "Fact(\"files\""), "file jobs are logged");
	const std::string apply = CppBody(plugin, "void BuildApply(");
	Expect(Has(apply, "const std::wstring hudDir = HudIniDir();") && Has(apply, "FileExists(hudDir + L\"HorizonUI.user.ini\")") &&
		Has(apply, "FileExists(hudDir + L\"HorizonUI.default.ini\")"), "the HUD ini files are looked up in the HUD's folder");
	Expect(InOrder(CppBody(plugin, "void NoteMovieLine("), {"if (!set && (body == \"open\" || body == \"saved\" || body == \"cancel\")) {",
			   "Fact(\"movie\", clean);", "return;", "++g_setRejected;"}),
		"Arrange open, saved and cancel notes are logged, not counted as refused settings");
	Expect(Has(apply, "const hsb::HudAccent hud = hsb::LayerHudAccent(coreUser, coreDefault);") &&
		Has(apply, "const int coreAccent = coreFound ? hsb::ResolveAccent(hud.color, coreHex, false, 0, \"\") : -1;"),
		"the HUD accent is layered as the HUD layers it");
	Expect(Has(apply, "HorizonShipBuilder.default.ini") && Has(apply, "Debug\", \"FontStrip\", \"0\"") &&
		Has(apply, "hsb::SettingOr(ini, \"Debug\", \"FontStrip\""),
		"FontStrip comes from the player ini, then the installed default, then off");
	Expect(Has(apply, "const bool horizonDll = GetModuleHandleA(\"HorizonUI.dll\") != nullptr;") &&
			Has(apply, "horizonDll ? \"1\" : \"0\"") &&
			!Has(apply, "horizon=\") + (coreFound ? \"1\" : \"0\")"),
		"horizon=1 only when HorizonUI.dll is loaded, not when a leftover ini is on disk");
	for (const char* key : {"accent=", "hex=", "core=", "coreaccent=", "corehex=", "probe=", "fontstrip=", "margin=", "conflict=", "starfiles=", "keys=", "opacity=", "scale=",
			 "density=", "bymaker=", "remember=", "partmenu=", "notice=", "keyhide=", "keyfind=", "keyassign=", "padassign=", "panel.", "col.", "ArrangeBarX=", "ArrangeBarY=", "matchfont=", "font=", "horizon=", "horizonface="}) {
		Expect(Has(apply, std::string("\"") + key), std::string("the plugin applies ") + key);
	}
	Expect(Has(plugin, "hsb::MergeSettings(") && Has(plugin, "Fact(\"ini\", \"user file merged n=\""), "the user ini is merged through the whitelist");
	Expect(!Has(plugin, "VK_F9"), "F9 is never a plugin key");
}

// ---- docs, package and versions ---------------------------------------------------------------

static void CheckDocs(const fs::path& repo, const fs::path& root)
{
	const std::string readme = ReadFile(root / "README_P0.md");
	const std::string lua = ReadFile(repo / "xmake.lua");
	const std::string rc = ReadFile(root / "res" / "HorizonShipBuilder.rc.in");
	const std::string vortex = ReadFile(root / "package_vortex.sh");
	const std::string defaults = ReadFile(root / "Interface" / "HorizonUI" / "shipbuilder" / "HorizonShipBuilder.default.ini");

	Expect(std::string(HSB_FILE_VERSION_STR) == "0.2.0.0", "plugin version is 0.2.0.0");
	Expect(Has(lua, "set_version(\"0.2.0\")") && Has(lua, "set_version(\"0.44.0.0\")"), "the builder target is 0.2.0 and the core version stays");
	Expect(Has(lua, "target(\"HorizonShipBuilder\")") && Has(lua, "target(\"probe_logic_test\")") && Has(lua, "set_default(false)") &&
			InOrder(lua, {"target(\"profile_disk_test\")", "set_default(false)", "add_files(\"shipbuilder/tests/profile_disk_test.cpp\")"}) &&
			Has(readme, "xmake build profile_disk_test"),
		"xmake targets, and the readme says how to run the Windows disk test");
	Expect(Has(rc, "Horizon Ship Builder") && !Has(rc, "0.43"), "the resource names the builder and not the HUD version");

	Expect(Has(readme, "# Horizon Ship Builder 0.2.0.0") && Has(readme, "HorizonShipBuilder-0.2.0.0.zip"), "the readme names 0.2.0.0");
	Expect(Has(readme, "xmake build -y HorizonShipBuilder") && Has(readme, "Data\\Interface\\spaceshipeditormenu.swf") &&
		Has(readme, "Data\\Interface\\spaceshipeditormenu_lrg.swf") && Has(readme, "Starfield - Interface.ba2") && Has(readme, "spaceshipeditormenu*.swf") &&
		Has(readme, "HorizonShipBuilder_vanilla_backup") && Has(readme, "throwaway save") && Has(readme, "game root"), "the readme keeps build, install and restore");
	Expect(Has(readme, "copy /Y shipbuilder\\actionscript\\Hsb*.as shipbuilder\\work\\normal\\") && Has(readme, "copy /Y shipbuilder\\actionscript\\Hsb*.as shipbuilder\\work\\lrg\\"),
		"the readme copies every Horizon class into both movies");
	Expect(Has(readme, "\n- `spaceshipeditormenu.swf`, 260994 bytes: `6A66089EE9410ECB126B4BEDE8BED81551E5661555AA1F50FA217C495404C2EC`\n") &&
		Has(readme, "\n- `spaceshipeditormenu_lrg.swf`, 260965 bytes: `3457A49CF9B79A346C4B3FCFA7EF360B10CCC86D41899B6D8004DF12E90F2C67`\n") &&
		Has(readme, "\n- `spaceshipeditormenu_assetlibrary2.swf`, 151358 bytes: `2B6D854C3C66973C2948246D1D1DA21A3ADA314B5FDD1899DA375FBCCB8052BC`\n") &&
		Has(readme, "Stop and report it rather than splicing."), "the readme checks the splice source against the stock movies");
	Expect(Has(readme, "interface/spaceshipeditormenu_lrg.swf") && Has(readme, "Creations included") && Has(readme, "another mod adds") &&
		Has(readme, "Do not enable StarUI Ship Builder with this mod."), "the readme keeps the conflict checks");
	Expect(Has(readme, "## Why the 0.1 buttons were dead (p5)") && Has(readme, "23 left-button press and release pairs") && Has(readme, "MouseEvent.CLICK"),
		"the readme explains the dead-button mechanism");
	Expect(Has(readme, "`FACT input | presses=N eaten=M ... raw=R`") && Has(readme, "`CATEGORIES lap end closed tabs=`") && Has(readme, "`CATEGORIES probe`") && Has(readme, "Known gap: a part that a DLC defines and a patch plugin both overrides and renames") && Has(readme, "FONT try=") &&
		Has(readme, "ping=0.2.0.0") && !Has(readme, "this line is only a test") && !Has(readme, "thread=menu-close") &&
		!Has(readme, "HUD message"), "the readme names the log lines the gates read and does not ask for the leftover HUD probe toast");
	Expect(Has(readme, "## Backend gaps, shown in the UI") && Has(readme, "No game data") && Has(readme, "locked row is hidden in 0.2.0.0") &&
		Has(readme, "Not in the game: colors go to the parts you selected before Colors"), "the readme lists the marked backend gaps");
	Expect(Has(readme, "## Unknowns") && Has(readme, "Every stock language config maps all three") && Has(readme, "needs no other Horizon mod"),
		"the readme lists the unknowns and stands alone");
	for (const auto& event : VanillaEvents()) Expect(Has(readme, "`" + event + "`"), "the readme lists " + event);
	Expect(!Has(readme, "Data folder as the mod root"), "the readme does not call Data the mod root");
	Expect(Has(readme, "The rename never replaces an existing `ShipBuilderPills.bad.json`") && Has(readme, "is never replaced") &&
		Has(readme, "flushed to disk") && Has(readme, "holds a NUL byte, or cannot be copied to `.bak`") &&
		Has(readme, "`Move ShipBuilderPills.bad.json away, then reopen the builder`") && !Has(readme, "renamed to `ShipBuilderPills.bad.json`, so it is kept"),
		"the readme says how a damaged profile is set aside and when a profile save is skipped");
	Expect(Has(readme, "unless the old profile is empty or blank") && Has(readme, "A profile that is not valid pill JSON, or holds NUL bytes, is renamed") &&
			Has(readme, "keeps `ShipBuilderPills.bak` as it was until the builder closes") && Has(readme, "then copy `ShipBuilderPills.bak` over it") &&
			Has(readme, "`The pills file was empty, so the starter pills are shown`") && !Has(readme, "the second save replaces it") &&
			!Has(readme, "A profile the movie cannot read, including one holding NUL bytes, is renamed"),
		"the readme says which profiles are renamed, when the backup is kept, and how to restore it");
	Expect(Has(readme, "exported pills and color schemes. A file already there is never replaced.") &&
			Has(readme, "gets the next free number, up to 9 (`Desert 2.ini`, holding `Name=Desert 2`)") &&
			Has(readme, "never over any file for an export or a scheme") && Has(readme, "the second export is `<name> 2.json`, and the first file is unchanged") &&
			!Has(readme, "renamed over the old one."),
		"the readme says an export or a saved scheme never replaces a file, and the gates check it");

	Expect(Has(vortex, "00 Ship Builder/SFSE/Plugins/HorizonShipBuilder.dll") && Has(vortex, "00 Ship Builder/Interface/spaceshipeditormenu.swf") &&
		Has(vortex, "00 Ship Builder/Interface/spaceshipeditormenu_lrg.swf") && Has(vortex, "HorizonShipBuilder.default.ini") &&
		Has(vortex, "00 Ship Builder/SFSE/Plugins/HorizonShipBuilder/makers.json") &&
		Has(vortex, "makers_user.json must not be packaged") &&
		Has(vortex, "01 Horizon Font/Interface/fonts_horizon.swf") && Has(vortex, "OFL-Exo2.txt") && Has(vortex, "CC0-HorizonAerospace.txt") &&
		Has(vortex, "THIRD-PARTY-NOTICES.txt") && Has(vortex, "README-HorizonAerospace.md") && Has(vortex, "README-Roboto.md") &&
		Has(vortex, "fomod/info.xml") && Has(vortex, "fomod/ModuleConfig.xml") && Has(vortex, "<Author>Moragar</Author>") &&
		Has(vortex, "game root") && !Has(vortex, "Data/Data"),
		"the package is a FOMOD of the plugin, the maker list, both movies and the default ini");
	Expect(Has(readme, "fomod/info.xml") && Has(readme, "fomod/ModuleConfig.xml") && Has(readme, "font_marker_gate.py") &&
		!Has(readme, "font_export_gate.py") && Has(readme, "00 Ship Builder"),
		"the readme tells the Windows build to produce the FOMOD and to run the font marker gate");
	Expect(Has(vortex, "6A66089EE9410ECB126B4BEDE8BED81551E5661555AA1F50FA217C495404C2EC") &&
		Has(vortex, "3457A49CF9B79A346C4B3FCFA7EF360B10CCC86D41899B6D8004DF12E90F2C67") &&
		Has(vortex, "grep -a -q -F 'HorizonShipBuilder'"),
		"the packager rejects a stock movie and a movie with no splice marker");

	// Every key in the shipped defaults is whitelisted and is its own default.
	std::string section;
	std::size_t keys = 0;
	std::istringstream in(defaults);
	std::string line;
	while (std::getline(in, line)) {
		const std::string name = hsb::SectionName(line);
		if (!name.empty()) {
			section = name;
			continue;
		}
		std::string k, v;
		if (!hsb::SplitKey(line, k, v)) continue;
		hsb::Setting out;
		Expect(hsb::CheckSetting(section, k, v, out) && out.isDefault, "default ini " + section + "." + k + " is a whitelisted default");
		++keys;
	}
	Expect(keys >= 35, "the default ini lists every setting");
	Expect(Has(defaults, "AccentColor=9") && Has(defaults, "Probe=0") && Has(defaults, "FontStrip=0") && Has(defaults, "HideAll=H") && Has(defaults, "Find=/") &&
			Has(defaults, "0 does not open, append, or flush HorizonShipBuilder_probe.log."),
		"default accent, probe, font strip and keys");
	Expect(Has(vortex, "--private-test") && Has(vortex, "text.replace(old, \"FontStrip=1\", 1)") &&
			Has(vortex, "public package must leave FontStrip=0") && Has(vortex, "if [ \"$private\" -eq 1 ]; then"),
		"the public package leaves FontStrip off, and only --private-test turns it on");
	Expect(Has(vortex, "SFSE/Plugins/HorizonShipBuilder/LICENSE") && Has(vortex, "SFSE/Plugins/HorizonShipBuilder/EXCEPTIONS") &&
			Has(vortex, "a .pdb must not be packaged"),
		"the public package carries LICENSE and EXCEPTIONS beside the plugin, and refuses a .pdb");
}

// v6a: Enter, Esc and the button beside Find end the field without reaching the vanilla menu;
// an empty Find names its category.
static void CheckV6Keys(const fs::path& root)
{
	const fs::path as = root / "actionscript";
	const std::string hub = ReadFile(as / "HorizonShipBuilder.as");
	const std::string browser = ReadFile(as / "HsbBrowser.as");
	Expect(!hub.empty() && !browser.empty(), "v6a sources read");

	// Bug 1: Enter or Esc that ends a text field never reaches the vanilla menu.
	Expect(Has(hub, "internal static const TEXT_GRACE:int = 20;") &&
			InOrder(FunctionBody(hub, "endText", "internal"), {"if(this.textOwner == param1)", "this.textOwner = null;", "this.lastTextEnd = this.frame();"}),
		"ending a text field stamps the frame");
	const std::string grace = FunctionBody(hub, "textGrace", "internal");
	Expect(Has(grace, "if(param1 != \"Accept\" && param1 != \"Enter\" && param1 != \"Cancel\" && param1 != \"Escape\") { return false; }") &&
			Has(grace, "return this.frame() - this.lastTextEnd <= TEXT_GRACE;"),
		"the text grace covers Accept, Enter, Cancel and Escape for TEXT_GRACE frames");
	const std::string wants = FunctionBody(hub, "wantsEvent", "public");
	Expect(InOrder(wants, {"var capture:Boolean = this.capturing();", "var open:Boolean = capture || this.textGrace(param1);", "if(param2)",
				   "this.heldEvents[param1] = open ? this.frame() : -1;", "if(capture && !this.popDue) { this.padEvent(param1); }", "return open;",
				   "if(!capture) { return held || open; }", "if(!held || this.popDue) { return true; }"}),
		"a press in the text grace is consumed (and so is its release), and only a capture acts on it");
	Expect(InOrder(FunctionBody(browser, "stopFind"), {"this.findOn = false;", "this.hsb.endText(this);"}) &&
			InOrder(FunctionBody(browser, "clearFind"), {"this.findText = \"\";", "if(this.findOn) { this.stopFind(); }", "this.afterFilter();"}) &&
			InOrder(FunctionBody(browser, "endFind", "internal"), {"if(this.findOn) { this.stopFind(); }"}),
		"every way out of Find goes through stopFind, which ends the text field (and starts the grace)");
	// The button that folds the browser is on the header's corner now, away from the field:
	// beside it, players read it as the search button and a press closed the parts window.
	const std::string strip = FunctionBody(browser, "paintFind");
	Expect(InOrder(strip, {"var applies:Boolean = this.findOn;", "var fw:Number = param1 - param2 - fx - (applies ? cb + 6 : 0);", "if(applies)", "k.icon(g,\"check\",",
				"this.hit(param1 - param2 - cb - 4,y,cb + 8,k.u(32),\"findapply\");"}) &&
			!Has(strip, "\"collapse\"") && !Has(strip, "dockR") &&
			InOrder(FunctionBody(browser, "paintCorner"), {"k.icon(g,\"dockR\",", "this.hit(x - 3,param2 - cb / 2,cb + 6,cb,\"collapse\");"}),
		"while typing in Find a check button at the field's end applies the text, and the button that folds the browser is on the header's corner, away from the field");
	Expect(Has(FunctionBody(browser, "onAct", "override internal"), "case \"findapply\": this.endFind(\"apply\"); break;") &&
			!Has(FunctionBody(browser, "endFind", "internal"), "setCollapsed"),
		"the apply button keeps the filter and never folds the browser");

	// Bug 4: a Find with no match names the category it looked in.
	Expect(Has(FunctionBody(browser, "findMissText", "internal"), "return \"No matches for \\u201C\" + shown + \"\\u201D in \" + cat;") &&
			Has(FunctionBody(browser, "findMissText", "internal"), "return \"No matches for \\u201C\" + shown + \"\\u201D in any category\";") &&
			InOrder(FunctionBody(browser, "paintList"), {"var searching:Boolean = this.findShown.length > 0 && this.findPool() > 0;",
					   "this.findMissText()", "Searched every category: the maker list and every tab opened",
					   "Find looks in this category only \\u00B7 "}),
		"an empty Find result says it searched every category, and falls back to this category when the maker list has no names");

}

// v6b: typed names are cleaned and capped, typing faults are caught, native writes are single
// and logged on both sides.
static void CheckV6Names(const fs::path& root)
{
	const fs::path as = root / "actionscript";
	const std::string hub = ReadFile(as / "HorizonShipBuilder.as");
	const std::string colors = ReadFile(as / "HsbColors.as");
	const std::string editor = ReadFile(as / "HsbPillEditor.as");
	const std::string model = ReadFile(as / "HsbPillModel.as");
	const std::string kit = ReadFile(as / "HsbKit.as");
	const std::string plugin = ReadFile(root / "src" / "probe.cpp");
	Expect(!hub.empty() && !colors.empty() && !editor.empty() && !model.empty() && !kit.empty() && !plugin.empty(), "v6b sources read");
	const std::string nameChar = FunctionBody(model, "nameChar", "internal static");
	Expect(Has(model, "internal static const NAME_REFUSED:String = \"\\\"\\\\|;=[]#\";") &&
			Has(nameChar, "if(param1 < 32 || param1 == 127 || (param1 >= 0x80 && param1 < 0xA0)) { return false; }") &&
			Has(nameChar, "if(param1 >= 0xD800 && param1 <= 0xDFFF) { return false; }") && Has(nameChar, "if(param1 >= 0xFFFE) { return false; }") &&
			Has(nameChar, "return NAME_REFUSED.indexOf(String.fromCharCode(param1)) < 0;"),
		"a typed name refuses control characters, surrogate halves and the line-breaking marks");
	const std::string safe = FunctionBody(model, "safeName", "internal static");
	Expect(Has(safe, "while(i < param1.length && out.length < param2)") && Has(safe, "return out.substring(0,param2);") &&
			Has(safe, "var keep:Boolean = param3 ? nameChar(code) :"),
		"safeName caps the length and drops what nameChar refuses");
	Expect(Has(FunctionBody(editor, "typeChar"), "if(param1 != 32 && !HsbPillModel.nameChar(param1)) { return; }") &&
			Has(FunctionBody(colors, "typeChar"), "if(param1 != 32 && !HsbPillModel.nameChar(param1)) { return; }") &&
			Has(FunctionBody(editor, "stopEditing"), "HsbPillModel.safeName(this.editText,HsbPillModel.MAX_NAME)") &&
			Has(FunctionBody(editor, "save"), "var name:String = HsbPillModel.safeName(String(this.draft.name),HsbPillModel.MAX_NAME);") &&
			Has(FunctionBody(colors, "saveScheme"), "var name:String = HsbPillModel.safeName(param1,NAME_MAX);") &&
			Has(FunctionBody(colors, "schemeText", "internal static"), "\"[Scheme]\\nName=\" + HsbPillModel.safeName(String(param1.name),NAME_MAX)") &&
			Has(FunctionBody(model, "clean", "internal static"), "safeName(String(param1.name),MAX_NAME,false)"),
		"pill and scheme names are cleaned when typed, when kept and when written");
	Expect(Has(FunctionBody(editor, "onChar", "override internal"), "catch(err:*) { this.hsb.note(\"PILLS type fault \" + HorizonShipBuilder.faultId(err)); }") &&
			Has(FunctionBody(colors, "onChar", "override internal"), "catch(err:*) { this.hsb.note(\"COLORS type fault \" + HorizonShipBuilder.faultId(err)); }") &&
			Has(FunctionBody(hub, "feed", "public"), "catch(err:*) { this.note(\"FEED fault \" + faultId(err)") &&
			InOrder(FunctionBody(hub, "savePills", "internal"), {"try { text = this.pills.save(); }", "catch(err:*)", "if(text == null)", "this.lockPills(\"unsavable\");"}),
		"a throw of any kind while typing or saving pills is caught and logged");
	Expect(Has(FunctionBody(kit, "outline", "internal"), "if(!(param8 > 0) || !(w > t * 2) || !(h > t * 2) || isNaN(x) || isNaN(y)) { return; }") &&
			Has(FunctionBody(kit, "fill", "internal"), "if(!(param4 > 0) || !(param5 > 0) || isNaN(param2) || isNaN(param3)) { return; }"),
		"a NaN size or position draws nothing");
	Expect(hsb::BodyPrintable("[Scheme]\nName=Desert 2\r\nSlot1=0.1,0.2,0.3\t\n") && !hsb::BodyPrintable(std::string("a\0b", 3)) &&
			!hsb::BodyPrintable("a\x01" "b") && !hsb::BodyPrintable("a\x7f") && hsb::BodyPrintable("caf\xc3\xa9"),
		"a written body keeps tab, CR, LF and UTF-8 and refuses NUL, other control bytes and DEL");
	const std::string runFile = CppBody(plugin, "std::string RunFileRequest(");
	Expect(InOrder(runFile, {"const bool writes = verb == hsb::FileVerb::kProfileWrite || verb == hsb::FileVerb::kProfileBad || verb == hsb::FileVerb::kWrite || verb == hsb::FileVerb::kSchemeStateWrite;",
				   "NativeWrite guard(\"file\", writes);", "if (!guard.ok()) return hsb::FileReply(r.id, false, \"busy\");"}) &&
			CountOf(runFile, "if (!hsb::BodyPrintable(body)) {") == 2,
		"every file write holds the write slot and refuses an unprintable body");
	const std::string ini = CppBody(plugin, "void WriteIniNow(");
	Expect(InOrder(ini, {"NativeWrite guard(\"ini\", true);", "if (!guard.ok()) {", "g_writeIni.store(true);", "return;", "if (g_iniPath.empty()) BuildApply();"}),
		"an ini merge holds the write slot, and a refused merge waits for the next tick");
	const auto nwA = plugin.find("class NativeWrite");
	const auto nwB = nwA == std::string::npos ? std::string::npos : plugin.find("\n};\n", nwA);
	const std::string nw = nwB == std::string::npos ? std::string() : plugin.substr(nwA, nwB - nwA);
	Expect(InOrder(nw, {"ok_(!active || !g_inNativeWrite.exchange(true))", "if (ok_) FlushLog();", "else Fact(\"write\", std::string(\"reentry refused \") + what);",
				   "~NativeWrite()", "if (!active_ || !ok_) return;", "FlushLog();", "g_inNativeWrite.store(false);"}),
		"a native write flushes the log before it starts and after its outcome line, one write at a time");
	Expect(InOrder(CppBody(plugin, "void JobTick("), {"if (g_inJobTick.exchange(true)) return;", "~Leave() { g_inJobTick.store(false); }", "FlushLog();"}),
		"a job tick never runs inside another");

}

// v6c: the Colors panel.
static void CheckV6Colors(const fs::path& root)
{
	const fs::path as = root / "actionscript";
	const std::string hub = ReadFile(as / "HorizonShipBuilder.as");
	const std::string colors = ReadFile(as / "HsbColors.as");
	const std::string kit = ReadFile(as / "HsbKit.as");
	Expect(!hub.empty() && !colors.empty() && !kit.empty(), "v6c sources read");
	Expect(Has(FunctionBody(colors, "onInit", "internal"), "if(Boolean(param1.bVisible) && this.visible) { this.discover(); }") &&
			InOrder(FunctionBody(colors, "tick", "internal"), {"if(!on && this.wasOn) { this.closed(); }", "if(on && !this.wasOn) { this.discover(); }",
					   "this.wasOn = on;", "if(!on) { return; }", "COLORS slot unread"}),
		"the slot walk runs only while the color picker is up, so a hidden picker never times out");
	Expect(!Has(colors, "\"applyto\"") && Has(colors, "\"THE PARTS YOU SELECTED\"") && Has(colors, "\"APPLIES TO\""),
		"the Apply to row states the target instead of offering buttons the game cannot act on");
	Expect(Has(colors, "this.iconButton(bx,y,\"dropper\",\"TAKE FROM PART\",known ? \"take\" : \"\");") &&
			Has(FunctionBody(colors, "onAct", "override internal"), "case \"take\": this.takeColors(); break;") &&
			Has(FunctionBody(colors, "onAct", "override internal"), "case \"applytaken\": this.applyTaken(); break;") &&
			Has(FunctionBody(colors, "takeColors"), "this.taken = this.currentSlots();") &&
			Has(FunctionBody(colors, "applyTaken"), "this.previewSlots(this.taken);") &&
			!Has(FunctionBody(colors, "closed"), "this.taken") &&
			InOrder(FunctionBody(colors, "preview"), {"if(s == null) { return; }", "this.taken = null;", "this.takenNote = \"\";", "this.previewSlots(s.slots as Array);"}) &&
			!Has(FunctionBody(colors, "applyTaken"), "this.taken = null"),
		"TAKE FROM PART keeps its copy across a close and for APPLY TAKEN; choosing a scheme drops it");
	Expect(InOrder(FunctionBody(colors, "onAct", "override internal"), {"case \"namesave\":", "var forExport:Boolean = this.nameMode == \"export\";",
				   "if(forExport) { this.exportAs(name); }", "else { this.saveScheme(name); }"}) &&
			Has(FunctionBody(colors, "paintBox"), "if(this.previewing)\n         {"),
		"the name field's SAVE writes the export under the typed name, and a taken-colors preview shows its box");
	Expect(Has(FunctionBody(kit, "drawFault", "internal"), "this.drawErr = id;") &&
			Has(FunctionBody(hub, "proveFace"), "if(draw == -2) { this.note(\"FONT draw fault id=\" + this.kit.drawErr); }"),
		"a draw sample that throws something other than 2077 logs its id");
	Expect(Has(colors, "\"en\":{\"ask\":\"Delete {name}?\"") && Has(colors, "\"de\":") && Has(colors, "\"fr\":") && Has(colors, "\"it\":") &&
			Has(colors, "\"es\":") && Has(colors, "\"es-mx\":") && Has(colors, "\"ja\":") && Has(colors, "\"pl\":") &&
			Has(colors, "\"pt-br\":") && Has(colors, "\"zh-cn\":") && Has(FunctionBody(colors, "mapLang", "internal static"), "return WORDS[code] != null ? code : \"en\";"),
		"the delete question has a phrase for each of the ten languages, and an unknown language is English");
	Expect(Has(FunctionBody(colors, "schemeText", "internal static"), "\"[Scheme]\\nName=\"") && !Has(FunctionBody(colors, "schemeText", "internal static"), "Pin=") &&
			Has(FunctionBody(colors, "stateText", "internal static"), "out += \"Pin=\"") && Has(FunctionBody(colors, "stateText", "internal static"), "out += \"Gone=\""),
		"an exported scheme has no pin line; pins and deletions live in the state text");
	Expect(Has(FunctionBody(colors, "askDelete"), "String(s.source) != \"user\"") && Has(FunctionBody(colors, "commitDelete"), "if(previewed) { this.cancelPreview(); }") &&
			Has(FunctionBody(colors, "commitDelete"), "this.saveState();") && Has(FunctionBody(colors, "togglePin"), "this.saveState();") &&
			!Has(FunctionBody(colors, "paint", "internal"), "saveState") && !Has(FunctionBody(colors, "tick", "internal"), "saveState") &&
			!Has(FunctionBody(colors, "closed"), "this.taken"),
		"only a scheme of yours can be deleted, deleting the preview restores the ship, and the state file is written on that action");
	Expect(Has(FunctionBody(colors, "paintScheme"), "k.icon(g,pinned ? \"pin\" : \"pinOff\"") && Has(FunctionBody(colors, "paintScheme"), "\"schemedel\"") &&
			Has(FunctionBody(colors, "paintBox"), "this.words(\"ask\",who)") && Has(FunctionBody(colors, "paintBox"), "keyName(\"Accept\")") &&
			Has(FunctionBody(colors, "paintBox"), "keyName(\"Cancel\")") && Has(FunctionBody(colors, "onKey", "override internal"), "if(param1 == \"ok\") { this.commitDelete(); }") &&
			Has(FunctionBody(colors, "onKey", "override internal"), "this.dismissDelete();"),
		"the row shows a pin, yours can be deleted, and the confirm card uses Enter to delete and Tab to cancel");
	Expect(Has(FunctionBody(hub, "capturing", "internal"), "this.colorsAsking()") &&
			Has(FunctionBody(hub, "acceptTop", "internal"), "if(this.colorsAsking()) { this.colors.onKey(\"ok\"); return; }") &&
			Has(FunctionBody(hub, "cancelTop", "internal"), "if(this.colorsAsking()) { this.colors.onKey(\"cancel\"); return; }") &&
			Has(FunctionBody(hub, "onKey"), "if((param1 == \"tab\" || param1 == \"tabprev\") && this.colorsAsking()) { this.cancelTop(\"key\"); return; }"),
		"while the delete question is up, Enter, Tab and the controller's Accept and Cancel reach it");
	const std::string plugin = ReadFile(root / "src" / "probe.cpp");
	Expect(Has(plugin, "ok = ReadSchemeState(payload, failReason);") && Has(plugin, "ok = WriteSchemeState(body, failReason);") &&
			Has(plugin, "hsb::kSchemeStateName") && !Has(plugin, std::string("Delete") + "File"),
		"the state file is read and replaced by name, and no scheme file is deleted");
}

// v6d: pins for paths that mutants showed unguarded (the v5 review's SF-T list and the v6 Find
// empty-state line).
static void CheckV6Pins(const fs::path& root)
{
	const fs::path as = root / "actionscript";
	const std::string browser = ReadFile(as / "HsbBrowser.as");
	const std::string settings = ReadFile(as / "HsbSettings.as");
	Expect(!browser.empty() && !settings.empty(), "v6d sources read");
	Expect(Has(FunctionBody(browser, "paintList"), "(findMiss ? this.findMissText() : \"No parts match"),
		"a Find with no match shows the line that names its category");
	const std::string settingsKey = FunctionBody(settings, "onKey", "override internal");
	const auto editAt = settingsKey.find("if(this.editing.length > 0)");
	const auto tabAt = settingsKey.find("showTab(");
	Expect(editAt != std::string::npos && tabAt != std::string::npos && editAt < tabAt &&
			InOrder(settingsKey, {"if(this.editing.length > 0)", "return true;\n         }", "this.showTab(this.tab + (param1 == \"tab\" ? 1 : -1));"}),
		"Settings: a key edit or hex entry takes Tab before the tabs switch (no tab switch comes first)");
	Expect(InOrder(FunctionBody(settings, "showTab"), {"if(next == this.tab) { return; }", "this.tab = next;", "this.scroll = 0;", "this.focusAt = -1;", "this.paint();"}),
		"Settings: a tab switch starts at the top with no focused control");
	Expect(CountOf(browser, "if(lockN > 0)") == 1 && Has(browser, "var lockN:int = cat.locked != null ? int(cat.locked) : -1;"),
		"the category grid shows +N locked only for a known, positive count");
	Expect(Has(FunctionBody(browser, "splitCapitals", "internal static"), "if(prev >= \"a\" && prev <= \"z\") { out += \" \"; }") &&
			!Has(FunctionBody(browser, "makerFromLogo", "internal static"), "$1") &&
			Has(FunctionBody(browser, "makerFromLogo", "internal static"), "return splitCapitals(id);"),
		"an unknown logo key is split at its capitals without a replacement code");
}

// v6f: the late Esc in a popup, native catch-alls, the held slider value, the export recheck
// and the synchronous log writes at Enter and pill-name commits.
static void CheckV6f(const fs::path& root)
{
	const fs::path as = root / "actionscript";
	const std::string hub = ReadFile(as / "HorizonShipBuilder.as");
	const std::string colors = ReadFile(as / "HsbColors.as");
	const std::string editor = ReadFile(as / "HsbPillEditor.as");
	const std::string plugin = ReadFile(root / "src" / "probe.cpp");
	Expect(!hub.empty() && !colors.empty() && !editor.empty() && !plugin.empty(), "v6f sources read");

	// S1
	const std::string wants = FunctionBody(hub, "wantsEvent", "public");
	Expect(InOrder(wants, {"if(!held || this.popDue) { return true; }", "var late:Boolean = pressed - this.lastTextEnd <= TEXT_GRACE;",
				   "if(this.lastCancel < pressed && !late) { this.cancelTop(\"pad\"); }", "if(this.lastOk < pressed && !late) { this.acceptTop(\"pad\"); }"}),
		"a release whose press came in the text grace never cancels or accepts the popup that holds the field");
	// S3 and N4
	Expect(Has(FunctionBody(colors, "closed"), "this.pendingValue = -1;"), "closing Colors drops a slider value held for the next tick");
	Expect(InOrder(FunctionBody(colors, "exportAs"), {"if(s == null && !this.allKnown())", "return;", "this.writeScheme("}),
		"an export of the current colors checks again at confirm that every slot is known");
	// Synchronous log writes.
	Expect(Has(FunctionBody(hub, "syncLog", "internal"), "this.note(\"SYNC \" + param1);") &&
			InOrder(FunctionBody(hub, "onKey"), {"if(this.capturing())", "this.acceptTop(\"key\");", "this.syncLog(\"enter\");"}) &&
			InOrder(FunctionBody(editor, "stopEditing"), {"this.hsb.note(\"PILLS name commit len=\"", "this.hsb.syncLog(\"pill name\");"}) &&
			InOrder(FunctionBody(editor, "save"), {"if(this.hsb.savePills())", "this.hsb.note(\"PILLS edit saved n=\"", "this.hsb.syncLog(\"pill save\");", "this.hsb.closePop(this,true);"}),
		"Enter and the pill-name commits ask for the log on disk at once, and a refused save is not called saved");
	// No permanent ENTER_FRAME: the hub attaches its listener only in settle() and removes
	// it in unsettle(); the probe only in arm() and unwatch(). Every feed, plugin call and
	// input arms a short settle, and an idle pass allocates nothing.
	const std::string probeSrc = ReadFile(as / "HorizonShipBuilderProbe.as");
	const std::string browserSrc = ReadFile(as / "HsbBrowser.as");
	Expect(CountOf(hub, "addEventListener(Event.ENTER_FRAME") == 1 && CountOf(hub, "removeEventListener(Event.ENTER_FRAME") == 1 &&
			Has(FunctionBody(hub, "settle", "internal"), "st.addEventListener(Event.ENTER_FRAME,this.onFrame);") &&
			Has(FunctionBody(hub, "unsettle"), "this.settleStage.removeEventListener(Event.ENTER_FRAME,this.onFrame);") &&
			Has(FunctionBody(hub, "onFrame"), "now - this.settleStart > SETTLE_CAP_MS) { this.unsettle(); }") &&
			!Has(FunctionBody(hub, "onStage"), "stage.addEventListener(Event.ENTER_FRAME") &&
			Has(FunctionBody(hub, "sub"), "self.settle();") &&
			Has(FunctionBody(hub, "mark", "internal"), "this.settle();") &&
			Has(FunctionBody(hub, "feed", "public"), "this.settle();") &&
			Has(FunctionBody(hub, "listen"), "this.sub(\"ExitConfirmationData\"") &&
			Has(FunctionBody(hub, "paintDirty"), "if(seen > 0) { this.dirty = {}; }") &&
			Has(FunctionBody(hub, "frame", "internal"), "return int(getTimer() * 0.06);") &&
			Has(FunctionBody(browserSrc, "invalidate", "internal"), "this.hsb.settle();") &&
			Has(FunctionBody(browserSrc, "tick", "internal"), "this.hsb.frame() - this.hoverAt >= DWELL_FRAMES") &&
			CountOf(probeSrc, "addEventListener(Event.ENTER_FRAME") == 1 && CountOf(probeSrc, "removeEventListener(Event.ENTER_FRAME") == 1 &&
			Has(FunctionBody(probeSrc, "arm"), "stage.addEventListener(Event.ENTER_FRAME,this.onFrame);") &&
			Has(FunctionBody(probeSrc, "onFrame"), "this.unwatch();") &&
			!Has(FunctionBody(probeSrc, "startProbe"), "ENTER_FRAME"),
		"the per-frame listeners exist only during a bounded settle or a probe arm");
	Expect(!Has(FunctionBody(hub, "onFrame"), "this.exchange(") &&
			Has(FunctionBody(hub, "paintDirty"), "if(painted > 0) { this.exchange(); }") &&
			Has(FunctionBody(hub, "fileOp", "internal"), "this.exchange();") &&
			Has(FunctionBody(hub, "syncLog", "internal"), "this.exchange();"),
		"the movie calls the plugin when a panel draws, a file is requested, or the log must be written");
	Expect(hsb::FeedWantsSync("K ok\n", false) && hsb::FeedWantsSync("C 97\nK ok\n", true) && !hsb::FeedWantsSync("C 97\nC 98\n", true) &&
			!hsb::FeedWantsSync("K bksp\n", true) && hsb::FeedWantsSync("K tab\n", true) && !hsb::FeedWantsSync("K tab\n", false) &&
			hsb::FeedWantsSync("M D 10 20 1\n", true) && !hsb::FeedWantsSync("M D 10 20 1\n", false) && !hsb::FeedWantsSync("M U 10 20 1\n", true) &&
			!hsb::FeedWantsSync("", true),
		"only Enter, or Tab and a press while a field is active, write the log before the feed; typed characters never do");
	std::string tag;
	Expect(hsb::SyncLine("SYNC pill name", tag) && tag == "pill name" && !hsb::SyncLine("PILLS edit saved n=1", tag) &&
			hsb::SyncLine("SYNC " + std::string(40, 'x'), tag) && tag.size() == 24,
		"a SYNC line carries a short tag");
	// A crash to desktop on a press on a Moved-here row: the fault was in Scaleform's display
	// list under the plugin's hsbFeed call. Three things are pinned. The press log asks
	// Scaleform nothing. Nothing that opens a popup builds it inside the call that asks. A
	// native fault inside a text invoke is caught, logged by method name and written out.
	{
		const fs::path asRoot = root / "actionscript";
		const std::string hubAs = ReadFile(asRoot / "HorizonShipBuilder.as");
		const std::string dialogAs = ReadFile(asRoot / "HsbDialog.as");
		bool noTopTest = true;
		bool noDirectMenu = true;
		for (const char* name : { "HorizonShipBuilder.as", "HsbBrowser.as", "HsbDialog.as", "HsbAssign.as", "HsbBulk.as", "HsbPillEditor.as", "HsbPillImport.as",
				     "HsbSettings.as", "HsbColumns.as", "HsbBox.as", "HsbHangar.as", "HsbUpgrade.as", "HsbRename.as", "HsbExit.as", "HsbKit.as", "HsbArrange.as", "HsbColors.as", "HsbFlight.as", "HsbPillModel.as",
				     "HsbJson.as", "HorizonShipBuilderProbe.as" }) {
			const std::string body = ReadFile(asRoot / name);
			if (body.empty() || Has(body, "getTopMostEntity") || Has(body, "topName")) noTopTest = false;
			if (std::string(name) != "HsbDialog.as" && Has(body, "HsbDialog.menu(")) noDirectMenu = false;
		}
		Expect(noTopTest && Has(FunctionBody(hubAs, "onPointer"), "this.note(\"PRESS \" + int(param2) + \",\" + int(param3) + \" box=\" + target.name + \" hit=\" + (hit != null ? String(hit.id) : \"-\")); }") &&
				!Has(FunctionBody(hubAs, "onPointer"), "top="),
			"a press is logged from Horizon's own boxes; no Horizon class asks Scaleform what is under the pointer");
		Expect(InOrder(FunctionBody(hubAs, "later", "internal"), { "if(param1 == null || this.stage == null) { return; }", "this.dueLater.push(param1);", "this.settle();" }) &&
				InOrder(FunctionBody(hubAs, "onFrame"), { "this.pumps++;", "if(this.dueLater.length > 0) { this.runLater(); }", "this.retryFaces(now);" }) &&
				InOrder(FunctionBody(hubAs, "runLater"), { "while(this.dueLater.length > 0 && rounds < LATER_ROUNDS)", "this.dueLater = [];", "try { (due[i] as Function)(); }",
					"catch(err:*) { this.note(\"LATER fault \" + faultId(err)); }", "if(this.dueLater.length > 0) { this.settle(); }", "this.exchange();" }) &&
				Has(hubAs, "private static const LATER_ROUNDS:int = 4;") &&
				Has(FunctionBody(hubAs, "capturing", "internal"), "return this.pops.length > 0 || this.dueLater.length > 0 ||") &&
				CountOf(hubAs, "this.runLater();") == 1 && CountOf(hubAs, "Event.ENTER_FRAME,this.onFrame") == 2,
			"a popup asked for is kept, holds the input, and is built on the settle's own frame: no timer and no second listener");
		Expect(noDirectMenu && Has(dialogAs, "private static function menu(") &&
				InOrder(FunctionBody(dialogAs, "menuLater", "internal static"), { "param2.later(function():void", "var d:HsbDialog = menu(param1,param2,param3,param4,param5);",
					"if(param6 != null) { param6(d); }", "param2.openPop(d);" }) &&
				Has(FunctionBody(dialogAs, "exportPill", "internal static"), "param2.later(function():void { exportNow(") &&
				Has(FunctionBody(dialogAs, "confirm", "internal static"), "param2.later(function():void { confirmNow(") &&
				Has(FunctionBody(dialogAs, "askName", "internal static"), "param2.later(function():void { askNow(") &&
				Has(FunctionBody(ReadFile(asRoot / "HsbAssign.as"), "open", "internal static"), "param2.later(function():void") &&
				Has(FunctionBody(ReadFile(asRoot / "HsbBulk.as"), "open", "internal static"), "param2.later(function():void") &&
				Has(FunctionBody(ReadFile(asRoot / "HsbPillImport.as"), "openFor", "internal static"), "param2.later(function():void") &&
				Has(FunctionBody(ReadFile(asRoot / "HsbBrowser.as"), "openEditor", "internal"), "this.hsb.later(function():void") &&
				Has(FunctionBody(ReadFile(asRoot / "HsbBrowser.as"), "openColumns"), "this.hsb.later(function():void") &&
				Has(FunctionBody(hubAs, "openSettings", "internal"), "this.later(function():void { self.openSettingsNow(); });") &&
				Has(FunctionBody(hubAs, "openArrange", "internal"), "this.later(function():void { self.openArrangeNow(); });") &&
				!Has(FunctionBody(hubAs, "openSettings", "internal"), "new HsbSettings") && !Has(FunctionBody(hubAs, "openArrange", "internal"), "new HsbArrange"),
			"every menu, dialog, panel and window is built through later: none inside the call that asks for it");
		const std::string guarded = CppBody(plugin, "int GuardedInvoke(");
		const std::string invokeText = CppBody(plugin, "void InvokeText(");
		Expect(InOrder(guarded, { "__try {", "return menu->menuObj.Invoke(name, nullptr, arg, 1) ? 1 : 0;", "} __except (EXCEPTION_EXECUTE_HANDLER) {", "return -1;" }) &&
				!Has(guarded, "std::") && !Has(guarded, "Fact(") &&
				InOrder(invokeText, { "const int ran = GuardedInvoke(menu, name, &arg);", "if (ran > 0) return;", "if (ran < 0) {",
					"if ((g_invokeFault.fetch_or(missBit) & missBit) == 0) {", "Fact(\"movie\", std::string(\"invoke fault \") + name);", "FlushLog();", "return;",
					"Fact(\"movie\", std::string(\"invoke failed \") + name);" }) &&
				!Has(invokeText, "menuObj.Invoke(") && !Has(invokeText, "+ text") &&
				InOrder(plugin, { "g_invokeMiss.store(0);", "g_invokeFault.store(0);" }),
			"a native fault inside a text invoke is caught, logged once per visit as invoke fault <method> without the text, and written out at once");
		// The crash came back with the popup built on the settle frame: the log ended on the
		// line of the press, before any line of that frame. Four more things are pinned. The
		// focus ring is linked to its box before it is drawn and never on its own. The
		// moved-part menu opens from a press like the menus known to work. With the probe on,
		// every step of a popup's build is in the log file before the next. No call into the
		// movie is made without a guard.
		const std::string boxAs = ReadFile(asRoot / "HsbBox.as");
		const std::string drawFocus = FunctionBody(boxAs, "drawFocus", "internal");
		Expect(InOrder(drawFocus, { "var r:Object = this.focusedHit();", "if(r == null)", "if(this.ring != null) { this.ring.graphics.clear(); }", "return;",
					"if(this.ring == null)", "this.ring = new Sprite();", "this.ring.mouseEnabled = false;", "this.addChild(this.ring);", "this.ring.graphics.clear();",
					"this.kit.outline(this.ring.graphics," }) &&
				CountOf(boxAs, "this.addChild(this.ring);") == 1 && CountOf(boxAs, "removeChild(this.ring)") == 0 &&
				InOrder(FunctionBody(boxAs, "wipe", "internal"), { "this.removeChildAt(0);", "this.ring = null;", "this.newInk();" }) &&
				Has(FunctionBody(boxAs, "clearRing", "internal"), "if(this.ring != null) { this.ring.graphics.clear(); }") && !Has(FunctionBody(boxAs, "clearRing", "internal"), "Child("),
			"the focus ring is put on its box before it is drawn into, and is never linked or unlinked by itself");
		const std::string browserAs = ReadFile(asRoot / "HsbBrowser.as");
		const std::string openMoved = FunctionBody(browserAs, "openMoved");
		Expect(!Has(openMoved, "\"right\"") && !Has(openMoved, "\"note\"") && !Has(openMoved, "\"on\"") && !Has(openMoved, "\"swatch\"") && !Has(openMoved, "param9.focusFirst();\n         });") &&
				Has(openMoved, "this.hsb.note(\"MOVED menu from=\" + home + \" key=\" + (param8 ? 1 : 0));"),
			"the moved-part menu has plain rows, no focused row on a press, and its log line says who asked");
		const std::string trail = FunctionBody(hubAs, "trail", "internal");
		Expect(InOrder(trail, { "if(!this.debugOn || !this.callbackLive || this.host == null) { return; }", "var queued:String = this.lines.join(\"\\n\");", "this.lines = [];",
					"this.host.hsbDll(\"lines\",(queued.length > 0 ? queued + \"\\n\" : \"\") + \"SYNC \" + param1);", "catch(err:Error) { }" }) &&
				!Has(trail, "pushState") && !Has(trail, "exchange") && !Has(trail, "graphics") && !Has(trail, "addChild") &&
				InOrder(FunctionBody(hubAs, "runLater"), { "this.trail(\"later run\");", "try { (due[i] as Function)(); }", "this.trail(\"later ran\");", "this.trailFrame = true;", "this.exchange();" }) &&
				InOrder(FunctionBody(hubAs, "onFrame"), { "if(this.dueLater.length > 0) { this.runLater(); }", "try { this.adapt(); }", "if(this.trailFrame)", "this.trailFrame = false;",
					"this.trail(\"later frame\");", "if(this.settleLeft > 0) { this.settleLeft--; }" }) &&
				InOrder(FunctionBody(dialogAs, "menuLater", "internal static"), { "param2.trail(\"menu build\");", "var d:HsbDialog = menu(", "param2.trail(\"menu place\");",
					"if(param6 != null) { param6(d); }", "param2.trail(\"menu open\");", "param2.openPop(d);" }) &&
				CountOf(hubAs, "this.trail(") == 3 && CountOf(dialogAs, ".trail(") == 3,
			"with the probe on, a popup's build leaves a mark on disk before each step; the mark draws nothing and sends no state");
		{
			bool whole = true;
			for (const char* mark : { "later run", "later ran", "later frame", "menu build", "menu place", "menu open" }) {
				std::string kept;
				if (!hsb::SyncLine(std::string("SYNC ") + mark, kept) || kept != mark) whole = false;
			}
			Expect(whole, "every mark fits the plugin's sync tag whole");
		}
		const std::string guardedCall = CppBody(plugin, "int GuardedCall(");
		const std::string callMovie = CppBody(plugin, "int CallMovie(");
		Expect(InOrder(guardedCall, { "__try {", "return menu->menuObj.Invoke(name, result, arg, arg ? 1u : 0u) ? 1 : 0;", "} __except (EXCEPTION_EXECUTE_HANDLER) {", "return -1;" }) &&
				!Has(guardedCall, "std::") && !Has(guardedCall, "Fact(") &&
				InOrder(callMovie, { "const int ran = GuardedCall(menu, name, result, arg);", "if (ran < 0 && (g_invokeFault.fetch_or(faultBit) & faultBit) == 0) {",
					"Fact(\"movie\", std::string(\"invoke fault \") + name);", "FlushLog();", "return ran;" }) &&
				CountOf(plugin, "menuObj.Invoke(") == 2 &&
				Has(CppBody(plugin, "void DriveMovie("), "CallMovie(menu, \"hsbSetDebug\", 64u, nullptr, &arg);") &&
				Has(CppBody(plugin, "void DriveMovie("), "CallMovie(menu, \"hsbSaved\", 128u, nullptr, &arg);") &&
				InOrder(CppBody(plugin, "void PullMovieLines("), { "const int ran = CallMovie(menu, \"hsbTakeLines\", 32u, &result, nullptr);", "if (ran <= 0) {",
					"if (ran == 0 && (g_invokeMiss.fetch_or(32u) & 32u) == 0) Fact(\"movie\", \"invoke failed hsbTakeLines\");", "return;" }) &&
				Has(CppBody(plugin, "void NoteWindowMap("), "if (CallMovie(menu, \"hsbProbeStage\", 256u, &result, nullptr) > 0) {") &&
				InOrder(CppBody(plugin, "void WakeMovie("), { "const int ran = CallMovie(menu, \"hsbWake\", 16u, nullptr, nullptr);",
					"if (ran == 0 && (g_invokeMiss.fetch_or(16u) & 16u) == 0) Fact(\"movie\", \"invoke failed hsbWake\");" }),
			"every call into the movie runs under a guard: the plugin has two Invoke calls, both inside a __try");
		const std::string readme0 = ReadFile(root / "README_P0.md");
		Expect(Has(readme0, "`FACT sync | later run`") && Has(readme0, "`later frame`") && Has(readme0, "(`GuardedCall`, `CallMovie`)") &&
				Has(readme0, "`MOVED menu from=<tab> key=0`") && Has(readme0, "It is never linked or unlinked by itself"),
			"the README names the marks, the second guard and the ring's rule");
		Expect(Has(readme0, "`PRESS x,y box=<panel> hit=<control>`") && Has(readme0, "`LATER fault <error number>`") && Has(readme0, "`FACT movie | invoke fault hsbFeed`") &&
				Has(readme0, "the next settle frame, which the movie runs itself, builds and opens it"),
			"the README names the press line, the deferred popups and the invoke fault line");
	}
	const std::string drive = CppBody(plugin, "void DriveMovie(");
	Expect(InOrder(drive, {"const std::string feed = TakeFeed();", "textActive = g_in.text;", "if (hsb::FeedWantsSync(feed, textActive)) {", "FlushLog();",
				   "g_syncAfter.store(true);", "InvokeText(menu, \"hsbFeed\", 2u, feed);", "InvokeText(menu, \"hsbFiles\", 4u, TakeReplies());", "PullMovieLines(menu);"}),
		"the log reaches the disk before an Enter or a commit press goes to the movie, and a popup opened by that press publishes its capture before the drive ends");
	Expect(			InOrder(CppBody(plugin, "void NoteMovieLine("), {"if (hsb::SyncLine(clean, syncTag)) {", "Fact(\"sync\", syncTag);", "g_syncAfter.store(true);", "return;",
				   "if (raw.rfind(\"STATE \", 0) == 0) {"}) &&
			InOrder(CppBody(plugin, "void OnMovieCall("), {"NoteMovieLine(raw, clean);", "if (g_syncAfter.exchange(false)) FlushLog();", "QueueFileRequests(body)"}),
		"after a sync point the movie's lines reach the disk on the movie thread");
	// S2
	const std::string flush = CppBody(plugin, "void FlushLog() noexcept");
	Expect(InOrder(flush, {"if (!hsb::ProbeLogWrites(g_settingsRead.load(), g_probeDebug.load())) return;", "try {", "std::lock_guard flush(g_flushMu);", "batch.swap(g_queue);", "WriteBatch(batch);", "} catch (...) {"}),
		"writing the log never throws, and two writers keep their order");
	Expect(!hsb::ProbeLogWrites(false, false) && !hsb::ProbeLogWrites(false, true) && !hsb::ProbeLogWrites(true, false) && hsb::ProbeLogWrites(true, true),
		"the probe log is written only after the ini read and only when Probe=1");
	Expect(InOrder(CppBody(plugin, "void PrepareLog("), {"g_logPath = std::move(path);", "Fact(\"boot\""}) &&
			!Has(CppBody(plugin, "void PrepareLog("), "FlushLog();") && !Has(CppBody(plugin, "void PrepareLog("), "g_logReady.store(true);"),
		"plugin load names the probe log and does not open or flush it");
	Expect(InOrder(CppBody(plugin, "void BuildApply("), {"g_probeDebug.store(probe);", "g_logReady.store(true);", "g_logReady.store(false);", "g_queue.clear();"}) &&
			Has(CppBody(plugin, "void Enqueue("), "if (g_settingsRead.load() && !g_probeDebug.load()) return;"),
		"Probe=1 opens the log after the ini read, and Probe=0 drops queued lines without writing");
	Expect(Has(plugin, "~NativeWrite() noexcept") && Has(plugin, "void NoteFault(const char* where, const char* what) noexcept") &&
			Has(plugin, "std::string FaultReply(const std::string& line) noexcept") && Has(plugin, "void IniFaultCleanup(std::vector<hsb::Setting>& updates) noexcept"),
		"the write slot's release and the fault paths cannot throw");
	Expect(InOrder(CppBody(plugin, "void JobTick("), {"} leave;", "try {", "FlushLog();", "RunFileJobs();", "} catch (const std::exception& err) {",
				   "NoteFault(\"tick\", err.what());", "} catch (...) {", "NoteFault(\"tick\", nullptr);"}),
		"a throw in the job tick is logged and never leaves the SFSE task");
	Expect(InOrder(CppBody(plugin, "std::string RunFileRequest("), {"try {", "NativeWrite guard(\"file\", writes);", "return hsb::FileReply(r.id, ok, payload);",
				   "} catch (const std::exception& err) {", "NoteFault(\"files\", err.what());", "} catch (...) {", "return FaultReply(line);"}),
		"a throw in a file request releases the write slot and replies as a failure");
	Expect(InOrder(CppBody(plugin, "void WriteIniNow("), {"std::vector<hsb::Setting> updates;", "try {", "NativeWrite guard(\"ini\", true);", "updates.swap(g_updates);",
				   "} catch (const std::exception& err) {", "IniFaultCleanup(updates);", "} catch (...) {", "IniFaultCleanup(updates);"}),
		"a throw in an ini merge releases the write slot, requeues the batch and reports not saved");
}

// v7 item 1 and 2: the game reads keys and buttons from raw input, so raw records follow the
// same rules as the messages the hook swallows; a sheet behind popups and fields keeps the
// 3D scene from hover and picks; a hover under a popup never picks a part.
static void CheckV7Input(const fs::path& root)
{
	const fs::path as = root / "actionscript";
	const std::string hub = ReadFile(as / "HorizonShipBuilder.as");
	const std::string browser = ReadFile(as / "HsbBrowser.as");
	const std::string plugin = ReadFile(root / "src" / "probe.cpp");
	Expect(!hub.empty() && !browser.empty() && !plugin.empty(), "v7 input sources read");

	hsb::RawHeld k = hsb::RawHeld::none;
	Expect(hsb::RawKeyEdge(false, k, true) && k == hsb::RawHeld::eaten && hsb::RawKeyEdge(false, k, false) && hsb::RawKeyEdge(true, k, false) &&
			k == hsb::RawHeld::none,
		"a raw key the movie took keeps its repeats and its release from the game, even after capture ends");
	Expect(!hsb::RawKeyEdge(false, k, false) && k == hsb::RawHeld::passed && !hsb::RawKeyEdge(false, k, true) && !hsb::RawKeyEdge(true, k, true) &&
			k == hsb::RawHeld::none,
		"a raw key the game saw go down keeps going to the game when capture starts mid-press");
	Expect(hsb::RawKeyPasses(0x10) && hsb::RawKeyPasses(0x11) && hsb::RawKeyPasses(0x12) && hsb::RawKeyPasses(0xA4) && hsb::RawKeyPasses(0x14) &&
			!hsb::RawKeyPasses(0x0D) && !hsb::RawKeyPasses(0x1B) && !hsb::RawKeyPasses('A'),
		"modifiers reach the game raw; Enter, Esc and letters follow the key rules");
	hsb::InputState text;
	text.text = true;
	text.capture = true;
	Expect(hsb::KeyPress(0x0D, 0, false, false, false, false, text).eat && hsb::KeyPress('Q', 'Q', false, false, false, false, text).eat &&
			!hsb::KeyPress(0x5B, 0, false, false, false, false, text).eat,
		"while a field is active every raw key but the system keys is kept from the game");
	hsb::RawMouseCall m = hsb::RawMouseEdge(0x0001, true, true, 0);
	Expect(m.eat && m.held == 1u, "a raw press while a popup or field holds the pointer is kept from the game");
	m = hsb::RawMouseEdge(0x0002, false, false, m.held);
	Expect(m.eat && m.held == 0u, "its release follows it after capture ends");
	m = hsb::RawMouseEdge(0x0001, false, true, 0);
	Expect(m.eat && m.held == 1u, "a raw press on a Horizon rectangle is kept from the game even when no popup holds the pointer");
	m = hsb::RawMouseEdge(0x0002, false, false, m.held);
	Expect(m.eat && m.held == 0u, "its release follows it after the pointer leaves that rectangle");
	m = hsb::RawMouseEdge(0x0001, false, false, 0);
	Expect(!m.eat && m.held == 0u, "a raw press outside every Horizon rectangle still reaches the game");
	m = hsb::RawMouseEdge(0x0002, true, true, 0);
	Expect(!m.eat, "a release whose press the game saw goes to the game");
	m = hsb::RawMouseEdge(0x0004 | 0x0002, true, true, 0);
	Expect(!m.eat && m.held == 0u, "a record that mixes kept and passed edges goes to the game whole");
	Expect(hsb::RawMouseEdge(0x0400, true, true, 0).eat && !hsb::RawMouseEdge(0x0400, true, false, 0).eat && !hsb::RawMouseEdge(0x0400, false, true, 0).eat,
		"a raw wheel step is kept only while Horizon holds the pointer in its area");
	Expect(hsb::CountsLine(hsb::InputCounts{}) == "presses=0 eaten=0 wheel=0 keys=0 chars=0 dropped=0 raw=0 rawEaten=0", "the close line counts kept raw records");
	Expect(hsb::RawMouseEdge(0, true, true, 0).eat == false, "a raw record with no button or wheel flags is not a press, even while Settings holds every click");

	const std::string raw = CppBody(plugin, "bool RawInputEaten(");
	Expect(InOrder(raw, {"GetRawInputData(reinterpret_cast<HRAWINPUT>(lp), RID_INPUT, &raw, &size, sizeof(RAWINPUTHEADER))", "if (raw.header.dwType == RIM_TYPEKEYBOARD) {",
				   "const bool release = (raw.data.keyboard.Flags & RI_KEY_BREAK) != 0;", "!hsb::RawKeyPasses(vk)",
				   "eats = hsb::KeyPress(vk, KeyChar(vk), ctrl, alt, shift, false, in).eat;", "return hsb::RawKeyEdge(release, g_rawKeys[vk], eats);",
				   "if (raw.header.dwType == RIM_TYPEMOUSE) {", "const bool modal = in.capture || in.text || in.arrange;",
				   "hsb::RawMouseEdge(flags, modal, hsb::HotContains(hot, sx, sy), g_rawButtons);", "g_rawButtons = call.held;", "return call.eat;"}),
		"raw keyboard and mouse records go through the raw rules");
	const std::string handle = CppBody(plugin, "bool HandleBuilderInput(");
	Expect(InOrder(handle, {"case WM_INPUT: {", "g_cRaw.fetch_add(1);", "const bool eat = RawInputEaten(hwnd, lp, in, hot);", "if (eat) g_cRawEaten.fetch_add(1);", "return eat;"}),
		"WM_INPUT is no longer passed on unread");
	Expect(Has(CppBody(plugin, "LRESULT CALLBACK ProbeWnd("), "if (HandleBuilderInput(hwnd, msg, wp, lp)) return msg == WM_INPUT ? DefWindowProcW(hwnd, msg, wp, lp) : 0;") &&
			InOrder(CppBody(plugin, "LRESULT CALLBACK ProbeWnd("), {"g_eatChar = false;", "hsb::RawLedgerOpen(g_rawKeys.data(), g_rawKeys.size(), nullptr);", "g_rawButtons = 0;"}) &&
			InOrder(CppBody(plugin, "void ResetInput("), {"g_cRawEaten.store(0);", "g_rawResetGen.fetch_add(1);"}),
		"a kept raw record is still freed by DefWindowProc, and the raw ledgers reset with the menu");

	const std::string scrim = FunctionBody(hub, "updateScrim");
	Expect(InOrder(scrim, {"var on:Boolean = this.pops.length > 0 || this.textOwner != null;", "g.beginFill(0x000000,SCRIM_ALPHA);", "this.scrim.visible = key.length > 0;"}) &&
			Has(hub, "internal static const SCRIM_ALPHA:Number = 0.01;") && InOrder(FunctionBody(hub, "pushState"), {"this.updateScrim();", "var line:String = \"STATE capture=\""}) &&
			InOrder(FunctionBody(hub, "build"), {"addChild(this.popLayer);", "this.scrim.mouseEnabled = true;", "this.scrim.buttonMode = true;", "this.scrim.useHandCursor = false;", "this.popLayer.addChild(this.scrim);"}),
		"a clear sheet under the popups covers the stage while a popup or field is open");
	Expect(InOrder(FunctionBody(browser, "HsbBrowser", "public"), {"this.buttonMode = true;", "this.useHandCursor = false;"}) &&
			!Has(browser, "addEventListener(MouseEvent") &&
			InOrder(ReadFile(root / "actionscript" / "HsbDialog.as"), {"super(param1,\"HsbDialog\");", "this.buttonMode = true;", "this.useHandCursor = false;"}),
		"the parts browser and the part menu answer the editor as buttons, with no mouse listener and no hand cursor");
	Expect(!Has(FunctionBody(browser, "placePart"), "ShipEditor_Add") && !Has(FunctionBody(browser, "acceptKey"), "ShipEditor_Add") &&
			Has(FunctionBody(browser, "placePart"), "onListEntrySelected"),
		"a Free Add pick still uses the vanilla select path, and neither click mode nor Accept sends Add");
	Expect(InOrder(FunctionBody(hub, "openPop", "internal"), {"this.browser.endFind(\"popup\");", "if(this.hoverBox != null) { this.hoverBox.onHover(-1,-1); this.hoverBox = null; }", "this.pops.push(param1);"}) &&
			InOrder(FunctionBody(browser, "tick", "internal"), {"this.hoverId != this.selId && !this.hsb.holdsPointer())", "this.selectPart(this.hoverId);"}) &&
			Has(FunctionBody(hub, "holdsPointer", "internal"), "return this.pops.length > 0 || (this.textOwner != null && this.textOwner != this.browser) || (this.arrange != null && this.arrange.visible);"),
		"a hover dwell never picks a part under a popup or a name field");
	Expect(InOrder(FunctionBody(hub, "adapt"), {"if(this.vis.Browser == true && want.Browser != true) { this.notePaletteLost(); }", "for(key in want)"}) &&
			InOrder(FunctionBody(hub, "notePaletteLost"), {"if(!this.debugOn) { return; }", "this.note(\"FIND palette closed by game text=\"", "this.syncLog(\"palette\");"}) &&
			Has(FunctionBody(hub, "wantsEvent", "public"), "if(this.debugOn) { this.note(\"INPUT ev=\"") &&
			Has(FunctionBody(browser, "endFind", "internal"), "if(this.findOn && this.hsb.debugging) { this.hsb.note(\"FIND end why=\" + param1); }"),
		"the next test logs why a palette closed and how Find ended");
}

// v7 item 4: an "All tabs" pill. The editor's count now says what the list will show with the
// other pills, Find and the maker chip, and a rule on the tab's list stat checks every row.
static void CheckV7Pills(const fs::path& root)
{
	const fs::path as = root / "actionscript";
	const std::string browser = ReadFile(as / "HsbBrowser.as");
	const std::string editor = ReadFile(as / "HsbPillEditor.as");
	const std::string model = ReadFile(as / "HsbPillModel.as");
	Expect(!browser.empty() && !editor.empty() && !model.empty(), "v7 pill sources read");
	const std::string shown = FunctionBody(browser, "countShown", "internal");
	Expect(InOrder(shown, {"var on:Array = this.hsb.pills.onFor(this.tabId);", "HsbPillModel.test(param1,row,c) != 0 && this.otherFilters(row);",
				   "if(String(on[p].id) != param2 && HsbPillModel.test(on[p],row,c) == 0) { ok = false; }", "if(ok) { n++; }"}),
		"the shown count applies every other pill on in this tab, the draft replacing its original");
	const std::string other = FunctionBody(browser, "otherFilters");
	const std::string passes = FunctionBody(browser, "passes");
	Expect(Has(other, "if(String(param1.name).toLowerCase().indexOf(needle) < 0 && String(param1.maker).toLowerCase().indexOf(needle) < 0) { return false; }") &&
			Has(passes, "if(String(param1.name).toLowerCase().indexOf(needle) < 0 && String(param1.maker).toLowerCase().indexOf(needle) < 0) { return false; }") &&
			Has(other, "if(this.grid && this.makerChip.length > 0 && String(param1.maker) != this.makerChip) { return false; }") &&
			Has(passes, "if(this.grid && this.makerChip.length > 0 && String(param1.maker) != this.makerChip) { return false; }"),
		"the editor's count uses the list's own Find and maker-chip tests");
	Expect(Has(FunctionBody(browser, "countMatches", "internal"), "if(t == 1) { n++; }"), "the Matches count is confirmed passes only");
	Expect(Has(FunctionBody(browser, "countUnchecked", "internal"), "HsbPillModel.test(param1,this.rows[i],c) == 2"), "unchecked parts are counted apart from Matches");
	Expect(Has(FunctionBody(model, "ruleState", "internal static"), "if(noClassFamily(param2)) { return \"pass\"; }") &&
			Has(FunctionBody(model, "ruleState", "internal static"), "if(have != null && String(have).length == 0) { return \"fail\"; }") &&
			Has(FunctionBody(model, "noClassFamily", "private static"), "kind == \"Hab\"") &&
			Has(FunctionBody(model, "noClassFamily", "private static"), "kind == \"Fuel Tank\"") &&
			Has(FunctionBody(model, "noClassFamily", "private static"), "kind == \"Cargo\""),
		"a no-class family passes a Class rule, and a checked empty class on a class-bearing part still fails");
	Expect(Has(editor, "countUnchecked") && Has(browser, "not checked yet"), "the editor names parts that are not checked yet");
	Expect(InOrder(FunctionBody(editor, "paint", "internal"), {"var shownN:int = this.browser.countShown(this.draft,this.orig != null ? String(this.orig.id) : \"\");",
				   "(shownN != (n + uncheckedN) ? \" \\u00B7 \" + shownN + \" with your other filters\" : \"\")"}),
		"the editor says when the other filters leave fewer parts than the pill matches");
	Expect(Has(FunctionBody(browser, "ctx"), "\"statId\":this.statId") &&
			Has(FunctionBody(model, "ruleState", "internal static"), "if(have == null && param3.statId != null && id == String(param3.statId) && !isNaN(Number(param2.stat1))) { have = Number(param2.stat1); }"),
		"a rule on the tab's list stat reads the list value every row carries");
	Expect(InOrder(FunctionBody(browser, "rebuild"), {"if(shown.length == 0 && this.rows.length > 0 && this.hsb.debugging && !this.pillsOut()) { this.notePillsEmpty(c); }", "shown.sort("}) &&
			Has(FunctionBody(browser, "notePillsEmpty"), "this.hsb.note(\"PILLS empty tab=\""),
		"with Probe=1 an empty list logs which pill or filter emptied it");
}

// The maker list is data, not a model table in the code. A user entry replaces a
// shipped one, the form key wins over the name, and a name used by two makers is not used.
static void CheckMakerList(const fs::path& root)
{
	Expect(hsb::LocalFormId(0x00076F0Du) == 0x00076F0Du && hsb::LocalFormId(0xFE000ABCu) == 0xABCu &&
			hsb::LocalFormId(0xFD001234u) == 0x1234u,
		"a full master keeps 24 bits, a light plugin 12 and a medium plugin 16");
	hsb::MakerTable table;
	const auto shipped = hsb::MergeMakerText(
		R"({"version":1,"parts":[{"plugin":"Starfield.esm","form":"00076F0D","maker":"Other","name":"KE-20 Cannon"},{"plugin":"../nope.esm","form":"00000001","maker":"Deimos","name":"Hidden"}]})",
		table);
	const auto user = hsb::MergeMakerText(
		R"({"parts":[{"plugin":"Starfield.esm","form":"00076F0D","maker":"Ballistic Solutions","group":"Ballistic"}]})",
		table);
	Expect(shipped.parsed && user.parsed &&
			hsb::LookupMaker(table, "Starfield.esm", 0x00076F0Du, "KE-20 Cannon") == "Ballistic" &&
			hsb::LookupMaker(table, "", 0, "Hidden").empty(),
		"the user file replaces the shipped form, the group label is used, and a path is not a plugin name");
	hsb::MakerTable clash;
	Expect(hsb::MergeMakerText(
			R"({"parts":[{"plugin":"A.esm","form":"00000001","maker":"Deimos","name":"Thruster"},{"plugin":"A.esm","form":"00000002","maker":"Nova Galactic","name":"Thruster"}]})",
			clash).parsed &&
			hsb::LookupMaker(clash, "", 0, "Thruster").empty() &&
			hsb::LookupMaker(clash, "A.esm", 1, "Thruster") == "Deimos",
		"a name shared by two makers is not a key, and each form id still is");
	const auto broken = hsb::MergeMakerText("{", table);
	Expect(!broken.parsed && hsb::LookupMaker(table, "Starfield.esm", 0x00076F0Du, "") == "Ballistic",
		"a file that is not a maker list does not clear the ones already read");
	hsb::MakerTable typed;
	Expect(hsb::MergeMakerText(
			R"({"parts":[{"plugin":"Starfield.esm","form":"00076F0D","maker":"Ballistic Solutions","name":"KE-20 Cannon","type":"Weapon","subtype":"Ballistic"}]})",
			typed).parsed &&
			hsb::MergeMakerText(R"({"parts":[{"plugin":"Starfield.esm","form":"00076F0D","maker":"Edited"}]})", typed).parsed,
		"a later maker object parses");
	{
		const hsb::MakerHit kept = hsb::FindMaker(typed, "Starfield.esm", 0x00076F0Du, "");
		Expect(kept.found && kept.label == "Edited" && kept.type == "Weapon" && kept.subtype == "Ballistic",
			"a user object that sets only the maker keeps the shipped type and subtype");
	}
	Expect(hsb::MergeMakerText(
			R"({"parts":[{"plugin":"Starfield.esm","form":"00076F0D","maker":"Edited","type":"Hab","subtype":"Armory"}]})",
			typed).parsed,
		"a user object can replace type and subtype");
	{
		const hsb::MakerHit replaced = hsb::FindMaker(typed, "Starfield.esm", 0x00076F0Du, "");
		Expect(replaced.type == "Hab" && replaced.subtype == "Armory",
			"type and subtype change when the user object includes them");
	}
	const std::string text = ReadFile(root / "SFSE" / "Plugins" / "HorizonShipBuilder" / "makers.json");
	hsb::MakerTable vanilla;
	const auto parsed = hsb::MergeMakerText(text, vanilla);
	const hsb::MakerHit cannon = hsb::FindMaker(vanilla, "Starfield.esm", 0x00076F0Du, "");
	const hsb::MakerHit armory = hsb::FindMaker(vanilla, "Starfield.esm", 0x00011AF6u, "Deimos Armory 2x1");
	Expect(parsed.parsed && parsed.kept >= 1400 &&
			hsb::LookupMaker(vanilla, "Starfield.esm", 0x00076F0Du, "") == "Ballistic Solutions" &&
			hsb::LookupMaker(vanilla, "", 0, "KE-20 Cannon") == "Ballistic Solutions" &&
			hsb::LookupMaker(vanilla, "", 0, "Flare 15MW IR Laser") == "Light Scythe" &&
			hsb::LookupMaker(vanilla, "Starfield.esm", 0x0032B410u, "Deimos Cowling - Aft") == "Deimos" &&
			cannon.type == "Weapon" && cannon.subtype == "Ballistic" &&
			armory.type == "Hab" && armory.subtype == "Armory",
		"the shipped list names the vanilla parts, their types, and a hab room");
	const std::string readme = ReadFile(root / "README_P0.md");
	Expect(Has(readme, "makers.json") && Has(readme, "makers_user.json") &&
			Has(readme, "The plugin never writes `makers.json`.") &&
			Has(readme, "Saving an assignment writes `makers_user.json` only") &&
			Has(readme, "category") && Has(readme, "import_makers.ps1") &&
			Has(readme, "subtype") && Has(readme, "GroupByMaker") && Has(text, "subtype comes from the editor id") &&
			Has(text, "category is Horizon's own group name"),
		"the readme and the file header document type, subtype, category, and which file a save writes");
	hsb::MakerTable moved;
	Expect(hsb::MergeMakerText(
			R"({"parts":[{"plugin":"Starfield.esm","form":"00011AF6","maker":"Deimos","type":"Hab","subtype":"Armory","category":"Workshop"}]})",
			moved).parsed,
		"a category object parses");
	{
		const hsb::MakerHit hit = hsb::FindMaker(moved, "Starfield.esm", 0x00011AF6u, "");
		Expect(hit.found && hit.category == "Workshop" && hit.type == "Hab" && hit.subtype == "Armory",
			"a category is stored with the type and the subtype");
	}
	Expect(hsb::MergeMakerText(
			R"({"parts":[{"plugin":"Starfield.esm","form":"00011AF6","maker":"Deimos"}]})",
			moved).parsed &&
			hsb::FindMaker(moved, "Starfield.esm", 0x00011AF6u, "").category == "Workshop",
		"a later object that leaves category out keeps the category");
	const std::string written = hsb::WriteMakerText(moved);
	hsb::MakerTable round;
	Expect(hsb::MergeMakerText(written, round).parsed &&
			hsb::FindMaker(round, "Starfield.esm", 0x00011AF6u, "").category == "Workshop",
		"the user file text round-trips a category");
	hsb::MakerTable base;
	hsb::MakerTable userTable;
	hsb::MakerTable merged;
	hsb::MakerRecord shippedRow;
	shippedRow.maker = "Deimos";
	shippedRow.type = "Hab";
	shippedRow.subtype = "Living Quarters";
	shippedRow.hasType = true;
	shippedRow.hasSubtype = true;
	const std::string key = "starfield.esm|00000001";
	base.byForm[key] = shippedRow;
	merged.byForm[key] = shippedRow;
	hsb::MakerRecord edited = shippedRow;
	edited.maker = "Mine";
	edited.type = "Weapon";
	edited.subtype.clear();
	edited.hasSubtype = true;
	edited.category = "Ops";
	edited.hasCategory = true;
	userTable.byForm[key] = edited;
	merged.byForm[key] = edited;
	const hsb::MakerRecord shown = hsb::ClearUserOverride(userTable, merged, base, key, "Nova Hall");
	Expect(shown.maker == "Deimos" && shown.type == "Hab" && shown.subtype == "Living Quarters" && shown.category.empty() &&
			userTable.byForm.find(key) == userTable.byForm.end() &&
			merged.byForm[key].subtype == "Living Quarters",
		"reset removes the user override and restores the shipped hab subtype");
}

// The part list's maker lookup. The game names the last plugin that touched a form, and the
// shipped list is keyed by the plugin that defined it, so a part a mod overrides is found
// through its defining row. The player's own row comes first, and a name is never a key
// for another part.
static void CheckPartMakerLookup(const fs::path& root)
{
	hsb::MakerTable table;
	Expect(hsb::MergeMakerText(
			R"({"parts":[{"plugin":"Starfield.esm","form":"00076F0D","maker":"Ballistic Solutions","name":"KE-20 Cannon","type":"Weapon","subtype":"Ballistic"},{"plugin":"ShatteredSpace.esm","form":"00001A2B","maker":"Deimos","name":"Belly Bay","type":"Bay"},{"plugin":"Starfield.esm","form":"00011AF6","maker":"Deimos","name":"Deimos Armory 2x1","type":"Hab","subtype":"Armory"}]})",
			table).parsed,
		"the lookup table parses");
	{
		const auto row = table.byForm.find(hsb::FormKey("Starfield.esm", 0x00076F0Du));
		Expect(row != table.byForm.end() && row->second.hasLocal && row->second.localId == 0x00076F0Du &&
				table.byName["Belly Bay"].hasLocal && table.byName["Belly Bay"].localId == 0x1A2Bu,
			"a row keeps its own local form id");
	}
	{
		const hsb::MakerHit hit = hsb::FindPartMaker(table, "SomePatch.esm", 0x00076F0Du, "KE-20 Cannon", true);
		Expect(hit.found && hit.label == "Ballistic Solutions" && hit.type == "Weapon" && hit.subtype == "Ballistic" &&
				!hsb::FindMaker(table, "SomePatch.esm", 0x00076F0Du, "Renamed Cannon").found &&
				hsb::FindPartMaker(table, "SomePatch.esm", 0x00076F0Du, "Renamed Cannon", true).label == "Ballistic Solutions",
			"a base game part another plugin overrides keeps its shipped maker and type, even renamed");
	}
	{
		const hsb::MakerHit dlc = hsb::FindPartMaker(table, "SomePatch.esm", 0x05001A2Bu, "Belly Bay", true);
		const hsb::MakerHit namesake = hsb::FindPartMaker(table, "OtherMod.esm", 0x07000802u, "Belly Bay", true);
		const hsb::MakerHit unread = hsb::FindPartMaker(table, "", 0x07000802u, "Belly Bay", false);
		Expect(dlc.found && dlc.label == "Deimos" && dlc.type == "Bay" && !namesake.found && unread.found && unread.label == "Deimos",
			"a name is a key for a read form only when the row is that form, and for an unread form as before");
	}
	Expect(!hsb::FindPartMaker(table, "OtherMod.esm", 0x07000900u, "Mod Engine", true).found &&
			hsb::FindDefinedRecord(table, 0x07000900u, "", true) == nullptr &&
			hsb::FindDefinedRecord(table, 0x07000900u, "Mod Engine", true) == nullptr,
		"a part no row names is not found");
	Expect(hsb::MergeMakerText(
			R"({"parts":[{"plugin":"SomePatch.esm","form":"00076F0D","maker":"Unsorted","category":"Guns"},{"plugin":"OtherMod.esm","form":"00000900","maker":"Unsorted","type":"Engine"},{"plugin":"SomePatch.esm","form":"00011AF6","maker":"Mine","type":"Cargo","subtype":"","category":""}]})",
			table).parsed,
		"the player's rows parse");
	{
		const hsb::MakerHit filled = hsb::FindPartMaker(table, "SomePatch.esm", 0x00076F0Du, "KE-20 Cannon", true);
		const auto ownRow = table.byForm.find(hsb::FormKey("SomePatch.esm", 0x00076F0Du));
		Expect(filled.found && filled.label == "Ballistic Solutions" && filled.type == "Weapon" && filled.subtype == "Ballistic" &&
				filled.category == "Guns" && ownRow != table.byForm.end() && ownRow->second.category == "Guns",
			"the player's row comes first, and what it leaves open is filled from the defining row");
	}
	{
		const hsb::MakerHit mod = hsb::FindPartMaker(table, "OtherMod.esm", 0x07000900u, "Mod Engine", true);
		Expect(mod.found && mod.label.empty() && mod.type == "Engine",
			"a part saved with a type and no maker answers with an empty maker, never the placeholder");
	}
	{
		const hsb::MakerHit set = hsb::FindPartMaker(table, "SomePatch.esm", 0x00011AF6u, "Deimos Armory 2x1", true);
		Expect(set.found && set.label == "Mine" && set.type == "Cargo" && set.subtype.empty() && set.category.empty(),
			"what the player's row sets, a cleared tag and category included, is kept");
	}
	Expect(hsb::IsNoMaker("") && hsb::IsNoMaker("Unsorted") && !hsb::IsNoMaker("Deimos") && !hsb::IsNoMaker("unsorted") &&
			hsb::kNoMakerLabel == "Unsorted" && hsb::kBasePlugin == "Starfield.esm",
		"only the empty label and the placeholder mean no maker");
	{
		// The known gap of FindDefinedRecord: a part a DLC defines and a patch both
		// overrides and renames has no key left. The player's Assign row closes it.
		const hsb::MakerHit renamed = hsb::FindPartMaker(table, "SomePatch.esm", 0x05001A2Bu, "Belly Bay Mk II", true);
		hsb::MakerTable assigned = table;
		const bool parsed = hsb::MergeMakerText(
			R"({"parts":[{"plugin":"SomePatch.esm","form":"00001A2B","maker":"Deimos","type":"Bay"}]})", assigned).parsed;
		const hsb::MakerHit own = hsb::FindPartMaker(assigned, "SomePatch.esm", 0x05001A2Bu, "Belly Bay Mk II", true);
		const std::string makersHeader = ReadFile(root / "src" / "hsb_makers.h");
		Expect(!renamed.found && parsed && own.found && own.label == "Deimos" && own.type == "Bay" &&
				Has(makersHeader, "// Known gap: only the base game's load-order byte (00) is turned into a plugin") &&
				Has(makersHeader, "Neither read is verified on the supported game version") &&
				!Has(makersHeader, "FindPartRecord") && !Has(makersHeader, "PlanCategoryJump"),
			"a DLC part a patch overrides and renames is the documented gap: not found by form id, found once the player assigns it");
	}
	{
		hsb::FaultedForms faults;
		const bool empty = !faults.Has(0x00076F0Du) && faults.Size() == 0;
		faults.Add(0x00076F0Du);
		faults.Add(0x00076F0Du);
		const bool kept = faults.Has(0x00076F0Du) && !faults.Has(0x00076F0Eu) && faults.Size() == 1;
		for (std::uint32_t id = 1; id <= hsb::kFaultedFormsCap + 10; ++id) faults.Add(0x01000000u + id);
		const bool capped = faults.Size() == hsb::kFaultedFormsCap && faults.Has(0x00076F0Du) &&
			!faults.Has(0x01000000u + static_cast<std::uint32_t>(hsb::kFaultedFormsCap) + 10);
		faults.Clear();
		Expect(empty && kept && capped && faults.Size() == 0 && !faults.Has(0x00076F0Du) && hsb::kFaultedFormsCap == 4096,
			"a form whose keyword read faulted is remembered until the visit ends, and the set is capped");
	}
	Expect(hsb::KeywordReadWorth(0, 0) && hsb::KeywordReadWorth(hsb::kKeywordDeadAfter - 1, 0) &&
			!hsb::KeywordReadWorth(hsb::kKeywordDeadAfter, 0) && !hsb::KeywordReadWorth(5000, 0) &&
			hsb::KeywordReadWorth(5000, 1) && hsb::kKeywordDeadAfter == 32,
		"the keyword read stops after 32 empty reads in a visit and goes on once one read found a keyword");
	{
		hsb::MakerRecord dest;
		dest.maker = "Deimos";
		dest.localId = 0x10u;
		dest.hasLocal = true;
		hsb::MakerRecord plain;
		plain.maker = "Mine";
		hsb::OverlayRecord(dest, plain, true);
		const bool kept = dest.hasLocal && dest.localId == 0x10u;
		hsb::MakerRecord keyed;
		keyed.maker = "Mine";
		keyed.localId = 0x22u;
		keyed.hasLocal = true;
		hsb::OverlayRecord(dest, keyed, true);
		Expect(kept && dest.hasLocal && dest.localId == 0x22u,
			"an overlay keeps the row's own form id unless the newer row gives one");
	}
}

// v7 item 5: makers. Rows match cards on the cleaned name, a card for the previewed part
// teaches that part by id, a bracketed category maker counts, and kind words never pass for
// makers.
static void CheckV7Makers(const fs::path& root)
{
	const std::string browser = ReadFile(root / "actionscript" / "HsbBrowser.as");
	Expect(!browser.empty(), "v7 maker source read");
	Expect(Has(FunctionBody(browser, "onParts", "internal"), "var partKey:String = this.cleanText(name).toLowerCase();") &&
			Has(FunctionBody(browser, "onParts", "internal"), "\"key\":partKey") &&
			InOrder(FunctionBody(browser, "onParts", "internal"), {"this.rows = built;", "this.askMakers();", "this.tabMaker = makerFromCategory(this.tabName);", "this.assignMakers();"}),
		"every row carries its cleaned name, and makers are assigned when the list arrives");
	const std::string ask = FunctionBody(browser, "askMakers");
	Expect(InOrder(ask, {"host[\"BGSCodeObj\"]", "code[\"hsbDll\"] as Function", "fn.call(code, \"makers\", ask.join(\"\\n\"))", "if(bits.length >= 2 && String(bits[0]).length > 0)", "if(maker == \"Unsorted\") { maker = \"\"; }",
				"this.makerByForm[String(bits[0])] = maker;", "if(maker.length > 0) { this.makerGen++; }", "if(param1 == null)", "this.makerByForm[askId] == null", "if(waiting) { this.makersLate = true; }"}) &&
			InOrder(FunctionBody(browser, "lateMakers"), {"if(!this.makersLate || this.lap != null || this.data == null) { return; }", "this.makersLate = false;", "this.askMakers();"}) &&
			Has(FunctionBody(browser, "makersReady", "internal"), "this.lateMakers();") &&
			Has(ask, "this.typeByForm[String(bits[0])]") &&
			Has(ask, "this.subByForm[String(bits[0])]") &&
			Has(ask, "this.catByForm[String(bits[0])]") &&
			Has(FunctionBody(browser, "kindOf"), "param1.category") &&
			Has(FunctionBody(browser, "kindOf"), "Unsorted") &&
			// A header comes from the one field the mode names: the type modes never
			// read the tag, and BY TAG reads nothing else.
			!Has(FunctionBody(browser, "kindOf"), "subtype") && Has(FunctionBody(browser, "kindOf"), "param1.partType") &&
			Has(FunctionBody(browser, "tagOf"), "return tag.length > 0 ? tag : NO_TAG;") &&
			InOrder(FunctionBody(browser, "groupName"), {"if(param2 == \"tag\") { return this.tagOf(param1); }", "if(param2 == \"type\" || param2 == \"both\") { return this.kindOf(param1); }", "return String(param1.maker);"}) &&
			Has(FunctionBody(browser, "appendModeGroups"), "var m:String = this.groupName(param3[i],param4);") &&
			Has(FunctionBody(browser, "appendModeGroups"), "if(a == \"Other\" || a == NO_TAG) { return 1; }") &&
			Has(FunctionBody(browser, "rebuild"), "this.appendModeGroups(out,order,rest,mode,finding);") &&
			InOrder(FunctionBody(browser, "ensureVisible"), {"var gname:String = this.groupName(r,mode);", "this.openGroup(this.groupKey(\"m:\" + gname));",
				"else if(mode == \"both\") { this.openGroup(this.groupKey(\"k:\" + gname + \"|\" + String(r.maker))); }"}) &&
			Has(FunctionBody(browser, "openSort"), "if(cols.indexOf(\"tag\") < 0) { items.push({\"label\":this.columnLabel(\"tag\"),\"id\":\"sort\",\"data\":\"tag\",\"on\":this.sortCol == \"tag\"}); }") &&
			Has(FunctionBody(browser, "rebuild"), "this.appendBucket(out,order,moved,\"c:\")") &&
			Has(FunctionBody(browser, "rebuild"), "this.hsb.groupMode") &&
			!Has(FunctionBody(browser, "tick", "internal"), "groupMode") &&
			Has(ask, "id + \"\\t\" + clean") &&
			Has(ask, "ask.length < 512") &&
			Has(ask, "var clean:String = this.partName(src[i]);") &&
			Has(FunctionBody(browser, "partName", "internal"), "name.length > PART_NAME_CAP ? name.substring(0,PART_NAME_CAP) : name") &&
			Has(ask, "this.collectFormIds(src[i].raw, ask, seen, 0);") &&
			Has(FunctionBody(browser, "collectFormIds"), "var id:String = formText(param1.uFormID);") &&
			Has(FunctionBody(browser, "collectFormIds"), "child is Array") &&
			!Has(ask, "learnMaker"),
		"every part list asks for its rows and any nested form ids before the rows are grouped");
	const std::string bulk = ReadFile(root / "actionscript" / "HsbBulk.as");
	const std::string bulkPaint = FunctionBody(bulk, "paint", "override internal");
	Expect(!bulk.empty() && !bulkPaint.empty() && !Has(bulkPaint, "wipe") && Has(bulk, "private static const POOL:int = 12;") &&
			Has(bulk, "Move to category") && Has(ReadFile(root / "actionscript" / "HsbAssign.as"), "Move to category") &&
			!Has(bulkPaint, "function tick"),
		"the bulk list reuses its rows and both panels can move a part to a Horizon category");
	const std::string assign = FunctionBody(browser, "assignMakers");
	Expect(InOrder(assign, {"var clean:String = this.cleanText(String(r.name));", "var fromIndex:String = this.makerFromIndex(String(r.id));",
				   "var maker:String = fromIndex.length > 0 ? fromIndex : this.tabMaker;",
				   "if(maker.length == 0) { maker = makerOf(clean); }",
				   "if(maker.length == 0) { maker = \"Unsorted\"; other++; if(missed.length < 6 && clean.length > 0) { missed.push(clean.length > 24 ? clean.substring(0,23) + \"\\u2026\" : clean); } }", "r.maker = maker;"}) &&
			!Has(assign, "makerById") && !Has(assign, "kindWord") && !Has(assign, "sLogoID") && Has(assign, "r.size = sizeOf(clean);") &&
			Has(browser, "[\"Ballistic Solutions\",\"Ballistic Solutions\"]") &&
			Has(browser, "[\"Light Scythe\",\"Light Scythe\"]") &&
			!Has(browser, "Light Scan"),
		"makers: the file or keyword reply, then a bracketed category, then the leading brand, and only then Unsorted");
	Expect(Has(FunctionBody(browser, "applyIndex", "internal"), "if(id.length > 0 && maker.length > 0 && this.makerByForm[id] == null)") &&
			!Has(FunctionBody(browser, "applyIndex", "internal"), "makerFromIndex") &&
			!Has(FunctionBody(browser, "applyIndex", "internal"), "this.cats = built") &&
			!Has(FunctionBody(browser, "applyIndex", "internal"), "== \"C\"") &&
			Has(FunctionBody(browser, "onParts", "internal"), "this.noteRing(") &&
			!Has(FunctionBody(browser, "onParts", "internal"), "keepMenuCat(") &&
			Has(FunctionBody(browser, "startLap"), "this.menuTab(this.data.sNextCategoryName)") &&
			Has(FunctionBody(browser, "startLap"), "this.menuTab(this.data.sPrevCategoryName)") &&
			Has(FunctionBody(browser, "buildGridTiles"), "var name:String = String(e.name);") &&
			!Has(FunctionBody(browser, "namesAgree", "private static"), ".indexOf(") &&
			Has(FunctionBody(browser, "typeTokens", "private static"), "word.length > 3 && word.charAt(word.length - 1) == \"s\""),
		"the grid uses the menu's own tab names, and the keyword list is not drawn");
	// The review fixes of the ring lap.
	Expect(InOrder(FunctionBody(browser, "startLap"), {"if(next.length == 0)", "if(this.lapsThisShow >= LAP_SHOW_CAP)", "this.lapsThisShow++;",
				"if(next == lapName && prev == lapName) { return this.probeRing(); }", "this.lap = {"}) &&
			!Has(FunctionBody(browser, "startLap"), "next == this.tabName && prev == next") &&
			CountOf(FunctionBody(browser, "probeRing"), "sendCategory(") == 1 && Has(FunctionBody(browser, "probeRing"), "this.sendCategory(1);") &&
			Has(FunctionBody(browser, "probeRing"), "return this.heldCount != seen;") &&
			!Has(FunctionBody(browser, "probeRing"), "this.lap = ") && !Has(FunctionBody(browser, "probeRing"), "showLoading") &&
			!Has(FunctionBody(browser, "probeRing"), "settle") &&
			InOrder(FunctionBody(browser, "lapFromProbe"), {"this.probeAt = -1;", "this.lap = {\"start\":from,\"startName\":this.probeName,\"from\":from,\"steps\":0,\"seen\":{}};",
				"this.lapAt = getTimer();"}) &&
			!Has(FunctionBody(browser, "lapFromProbe"), "sendCategory(") &&
			InOrder(FunctionBody(browser, "onParts", "internal"), {"if(!this.noteRing(this.catIndex,this.nativeName,this.tabCount,lockedHere))",
				"if(this.probeAt >= 0 && this.lap == null && this.jumpIdx < 0 && this.catIndex != this.probeAt) { this.lapFromProbe(); }",
				"if(this.lap != null) { this.noteTwinParts(list); }", "if(this.lapStep()) { this.inParts = false; this.invalidate(); return; }"}) &&
			Has(FunctionBody(browser, "clearRing"), "this.probeAt = -1;"),
		"a tab that is its own neighbor by name takes one +1 that leaves the index alone on a ring of one tab, and a lap from there on a ring of several");
	Expect(Has(FunctionBody(browser, "hidePalette"), "if(this.paletteShown) { this.hidInCall = this.heldFromCall; }") &&
			!Has(FunctionBody(browser, "hidePalette"), "lapsThisShow") &&
			InOrder(FunctionBody(browser, "onParts", "internal"), {"if(shownNow)", "this.clearRing();", "if(!this.hidInCall) { this.lapsThisShow = 0; }", "this.hidInCall = false;"}) &&
			InOrder(FunctionBody(browser, "sendCategory"), {"this.jumpBurst = false;", "var was:Boolean = this.heldFromCall;", "this.heldCount++;", "this.heldFromCall = true;",
				"this.onParts(held);", "this.heldFromCall = was;"}),
		"a palette show gets its laps back unless the hide before it came inside a category call");
	Expect(InOrder(FunctionBody(browser, "applyIndex", "internal"), {"var before:String = this.shownOrder();", "this.assignMakers();", "this.rebuild();",
				"if(this.shownOrder() != before) { this.refeed(); }"}) &&
			CountOf(FunctionBody(browser, "applyIndex", "internal"), "this.refeed();") == 1 &&
			InOrder(FunctionBody(browser, "lateMakers"), {"var before:String = this.shownOrder();", "this.askMakers();", "this.rebuild();", "if(this.shownOrder() != before) { this.refeed(); }"}) &&
			CountOf(FunctionBody(browser, "lateMakers"), "this.refeed();") == 1 &&
			!Has(FunctionBody(browser, "shownOrder"), "hsb.send") && !Has(FunctionBody(browser, "shownOrder"), "refeed"),
		"the recipe index fills only a part with no answer, and the game list is fed again only when the shown order changed");
	Expect(Has(FunctionBody(browser, "ringIndexOf"), "return this.ringFirst.hasOwnProperty(param1) ? int(this.ringFirst[param1]) : -1;") &&
			InOrder(FunctionBody(browser, "noteRing"), {"if(this.ringFirst.hasOwnProperty(param2)) { e.twin = true; }", "else { this.ringFirst[param2] = param1; }"}) &&
			InOrder(FunctionBody(browser, "jumpAgain"), {"this.retryIdx = this.jumpIdx;", "this.jumpIdx = -1;", "this.retryTab = name;"}) &&
			InOrder(FunctionBody(browser, "retryJump"), {"var idx:int = this.retryIdx;", "this.retryIdx = -1;", "var kept:Object = idx >= 0 ? this.ring[idx] : null;",
				"if(kept == null || String(kept.name) != name) { idx = this.ringIndexOf(name); }", "this.sendCategory(idx - this.catIndex);"}) &&
			InOrder(FunctionBody(browser, "resolveIndex"), {"if(param3.length > 0 && this.nativeHas(param3)) { return this.catIndex; }",
				"if(this.idxByForm.hasOwnProperty(param3)) { seenAt = int(this.idxByForm[param3]); }", "if(seenAt >= 0 && this.ring[seenAt] != null) { return seenAt; }",
				"this.ringIndexOf(String(listed))"}) &&
			InOrder(FunctionBody(browser, "noteTwinParts"), {"if(here == null || here.twin != true || param1 == null) { return; }", "this.idxByForm[this.entryId(e)] = this.catIndex;"}) &&
			InOrder(FunctionBody(browser, "onParts", "internal"), {"var rowId:String = this.entryId(e);", "this.idxByForm[rowId] = this.catIndex;"}) &&
			InOrder(FunctionBody(browser, "clearRing"), {"this.ringFirst = {};", "this.idxByForm = {};", "this.idxByPart = {};"}) &&
			Has(FunctionBody(browser, "clearJump"), "this.retryIdx = -1;"),
		"a retry keeps the index it was for and a part goes by the index it was listed at, so the second of two tabs with one name is reached");
	Expect(InOrder(FunctionBody(browser, "selectPart"), {"if(this.lap != null || this.cmdKind == \"use\") { return; }", "var list:Object = this.nativeList();"}) &&
			InOrder(FunctionBody(browser, "previewById"), {"if(this.lap != null) { return; }", "this.sendPreview(param1);"}) &&
			InOrder(FunctionBody(browser, "previewForPlace"), {"if(this.lap != null || this.upgrade) { return; }", "this.sendPreview(param1);"}) &&
			!Has(FunctionBody(browser, "previewForPlace"), "nativePreviewId == param1") &&
			Has(FunctionBody(browser, "placePart"), "if(this.lap != null || this.readOnly || this.browseTab.length > 0 || param1.indexOf(\"find:\") == 0) { return; }") &&
			InOrder(FunctionBody(browser, "tick", "internal"),
				{"if(this.lap == null && this.hoverId.indexOf(\"find:\") != 0 && this.hoverId != this.selId && !this.hsb.holdsPointer())", "this.selectPart(this.hoverId);"}) &&
			CountOf(browser, "\"ShipEditor_PreviewShipPart\"") == 1,
		"no part is selected, previewed or placed while the lap runs");
	Expect(InOrder(FunctionBody(browser, "makerFromCategory", "internal static"), {"var open:int = s.lastIndexOf(\"[\");", "if(open < 0 || close < open + 2 || close != s.length - 1) { return \"\"; }"}) &&
			InOrder(FunctionBody(browser, "baseCategory", "internal static"), {"var p:int = s.indexOf(\" (\");", "var q:int = s.indexOf(\" [\");", "return s.substring(0,cut);"}),
		"\"Bays [DerreTech]\" names DerreTech, and \"Weapons (Laser) [VTI]\" belongs to Weapons");
	Expect(Has(FunctionBody(browser, "kindWord"), "if(NOT_MAKERS.indexOf(w) >= 0) { return true; }") && Has(browser, "\"cargo\",") && Has(browser, "\"landing\",") &&
			Has(FunctionBody(browser, "kindWord"), "return words.indexOf(w) >= 0 || words.indexOf(w + \"s\") >= 0;"),
		"\"Cargo Hold\" and \"Landing Gear\" never make Cargo or Landing a maker");
	Expect(Has(FunctionBody(browser, "makerFromLogo", "internal static"), "id == \"Empty\""), "the card's empty logo frame names no maker");
	const std::string plugin = ReadFile(root / "src" / "probe.cpp");
	Expect(Has(plugin, "offsetof(RE::BGSKeyword, formEditorID) == 0x38") &&
			Has(plugin, "offsetof(RE::BGSGenericBaseForm, formEditorID) == 0xF0") &&
			Has(CppBody(plugin, "RecipeCopy CopyConstructibleForms"), "__finally") &&
			Has(CppBody(plugin, "RecipeCopy CopyConstructibleForms"), "slot.lock.UnlockRead()") &&
			Has(plugin, "cats=%d dropped=%d parts=%d makers=%d unknown=%d scanCap=%d partsCap=%d childCap=%d nested=%d") &&
			!Has(CppBody(plugin, "std::string EditorIdOf"), "0xE8") &&
			Has(plugin, "sample kw=%d kwVia=%c part=%d partVia=%c maker=%s") &&
			Has(plugin, "if (!g_probeDebug.load()) return;") &&
			Has(plugin, "A recipe-filter keyword whose editor id names") &&
			Has(plugin, "constexpr std::uint32_t kShipBenchFormId = 0x0029C480;") &&
			Has(plugin, "BGSKeywordForm_Component") &&
			Has(plugin, "unavailable reason=%s kw=%d kwId=%d cobj=%d bench=%d comp=%d fault=%d") &&
			Has(plugin, "bench=%d kw=%d kwId=%d cobj=%d comp=%d fault=%d") &&
			Has(plugin, "gbfm=%d") &&
			Has(plugin, "if (result->kwCopied == 0 && result->cobjCopied == 0 && result->gbfmCopied == 0)") &&
			Has(plugin, "SetWhy(result, \"arrays\")"),
		"editor ids fall back to the asserted keyword and ship-part fields, a fault releases the form-array lock, and Probe=1 logs one sample");
	const std::string makers = CppBody(plugin, "std::string ResolveMakers(");
	const std::string fill = CppBody(plugin, "void FillMakerCache()\n");
	const std::string one = CppBody(plugin, "MakerAnswer ResolveOneMaker(");
	Expect(!makers.empty() && !Has(makers, "DriveMovie") && !Has(makers, "g_makerLogged") &&
			!Has(makers, "ReadForm") && !Has(makers, "ReadModuleKeywords") && !Has(makers, "ClassFromModule") && !Has(makers, "OwningPlugin") &&
			Has(makers, "g_makerCacheReady") && Has(makers, "g_makerCache.find") &&
			Has(fill, "ResolveOneMaker") && Has(one, "ReadForm") && Has(one, "ReadModuleKeywords") && !Has(one, "ClassFromModule") &&
			Has(one, "FileClassOf") && Has(one, "KeywordReadWorth") &&
			Has(makers, "makers ids=%d found=%d named=%d comp=%d fault=%d cached=%d sample=%s") &&
			Has(makers, "kMakerBodyCap = 65536") &&
			InOrder(makers, {"if (g_makerFileState.load() == 0) {", "return {};", "if (!g_makerCacheReady.load()) {", "QueueMakerAsk", "return {};", "QueueMakerAsk", "continue;", "MakerFromTable", "reply.append(part.key);"}) &&
			!Has(makers, "return {};\n\t}\n\tbool missing") &&
			!Has(makers, "if (maker.empty()) continue;") &&
			InOrder(CppBody(plugin, "void DropIndex()"), {"g_makerCache.clear();", "g_makerWantIds.clear();", "g_makerAskIds.clear();", "g_makerCacheReady.store(false);", "g_makersPending.store(false);", "g_kwProbed.store(0);", "g_kwTried.store(0);", "g_kwWith.store(0);", "g_kwFaulted.Clear();"}) &&
			Has(plugin, "hsb::FaultedForms g_kwFaulted;") &&
			InOrder(one, {"ReadForm", "MakerFromTable", "ReadModuleKeywords", "MakerFromKeywords", "FileClassOf"}) &&
			Has(plugin, "FileClassOf") && Has(plugin, "classfile files=%d failed=%d") &&
			InOrder(CppBody(plugin, "void EnsureIndex("), {"g_indexPending.store(true);", "AskDrive();", "FillMakerCache();"}) &&
			Has(fill, "g_makerWantIds") && Has(fill, "g_makerAskIds") &&
			Has(CppBody(plugin, "bool BuildShipIndex("), "RememberMakerId") &&
			Has(CppBody(plugin, "void FillAskedMakers()\n"), "ResolveOneMaker") &&
			!Has(CppBody(plugin, "void FillAskedMakers()\n"), "ClassFromModule") &&
			!Has(makers, "ReadForm") && !Has(CppBody(plugin, "void QueueMakerAsk(std::uint32_t id)\n"), "ReadForm") &&
			!Has(CppBody(plugin, "bool BuildShipIndex("), "ReadModuleKeywords") &&
			!Has(CppBody(plugin, "bool BuildShipIndex("), "ClassFromModule") &&
			Has(CppBody(plugin, "bool BuildShipIndex("), "FileClassOf") &&
			Has(CppBody(plugin, "void EnsureClassFiles("), "g_classDataReady") &&
			Has(CppBody(plugin, "void EnsureClassFiles("), "CopyCompiledPlugins") &&
			Has(CppBody(plugin, "int CopyCompiledPlugins("), "__try") &&
			Has(plugin, "kPostDataLoad") &&
			Has(makers, "hsb::ParseMakerAsks(std::string_view(body).substr(0, limit), kMakerAskCap)") &&
			Has(CppBody(plugin, "hsb::MakerHit MakerFromTable("), "return hsb::FindPartMaker(g_makerTable, pluginName, formId, name, formRead);") &&
			Has(makers, "partType") && Has(makers, "partSubtype") && Has(makers, "partCategory") &&
			!Has(makers, "maker = \"Unsorted\"") &&
			!Has(makers, "maker.empty() && !fileReady") &&
			!Has(makers, "ProbeListedForms") && !Has(makers, "_wfopen") &&
			Has(plugin, "kwprobe path=%d ptr=%d n=%d a=%s b=%s c=%s") &&
			Has(plugin, "BGSKeywordForm::VTABLE[0].address()") &&
			!Has(makers, "0x002C2E94") && !Has(plugin, "compdump") &&
			Has(plugin, "AppendCategoryKeywords") && Has(plugin, "hsb::kRecipeListFormId") &&
			Has(plugin, "ShowOnGrid") &&
			Has(plugin, "FormType::kFLST") && !Has(plugin, "if (cat.count > 0)") &&
			InOrder(plugin, {"if (kind == \"catalog\")", "heldCatalog = MakerCatalog();", "if (params.ret) *params.ret = heldCatalog.c_str();"}),
		"every asked part is answered once the maker files are read, a part nothing names or whose keyword read faulted with an empty maker; a faulted form is not read again in the visit, and the keyword read stops once it has proven empty");
	Expect(!Has(CppBody(plugin, "MakerAnswer ResolveOneMaker("), "ClassFromModule") &&
			Has(CppBody(plugin, "MakerAnswer ResolveOneMaker("), "FileClassOf") &&
			!Has(CppBody(plugin, "MakerAnswer ResolveOneMaker("), "ReadModuleKeywords(read.form, &keywordKey);\n\t\t\tconst char letter"),
		"maker class comes from the plugin file and does not run the dead module keyword scan");
	Expect(InOrder(CppBody(plugin, "void EnsureIndex("), {"LogIndexSample(result);", "AskDrive();", "FillMakerCache();"}) &&
			InOrder(CppBody(plugin, "void EnsureIndex("), {"MarkIndexFailed();", "AskDrive();", "FillMakerCache();"}),
		"the index is delivered before the maker cache fill");
	Expect(Has(CppBody(plugin, "void FillMakerCache()\n"), "g_makerWantIds") &&
			Has(CppBody(plugin, "bool BuildShipIndex("), "RememberMakerId") &&
			Has(CppBody(plugin, "std::string ResolveMakers("), "QueueMakerAsk") &&
			Has(CppBody(plugin, "void FillAskedMakers()\n"), "ResolveOneMaker") &&
			Has(plugin, "makers asked for ids the cache does not have yet"),
		"empty-maker part ids and later movie asks are cached on the job thread, so a makers reply does not miss them");
	Expect(InOrder(CppBody(plugin, "void FillMakerCache()\n"), {"g_makerCacheReady.store(true);", "FillAskedMakers();", "PokeMakers();"}) &&
			InOrder(CppBody(plugin, "void FillAskedMakers()\n"), {"ResolveOneMaker", "PokeMakers();"}) &&
			InOrder(CppBody(plugin, "void PokeMakers()\n"), {"g_makersPending.store(true);", "AskDrive();"}) &&
			InOrder(CppBody(plugin, "void DriveMovie("), {"g_makersPending.exchange(false)", "CallMovie(menu, \"hsbMakers\", 512u, nullptr, nullptr);"}) &&
			Has(CppBody(plugin, "std::string ResolveMakers("), "continue;") &&
			!Has(CppBody(plugin, "std::string ResolveMakers("), "bool missing") &&
			InOrder(FunctionBody(ReadFile(root / "actionscript" / "HorizonShipBuilder.as"), "makers", "public"), {"this.browser.makersReady();", "this.pendingMakers = true;"}) &&
			Has(FunctionBody(ReadFile(root / "actionscript" / "HsbBrowser.as"), "makersReady", "internal"), "this.lateMakers();") &&
			InOrder(FunctionBody(ReadFile(root / "actionscript" / "HsbBrowser.as"), "lateMakers"), {"this.makersLate = false;", "this.askMakers();"}),
		"a finished maker cache or queued fill pokes the movie once, and the movie asks late makers only while that flag is set");
	Expect(InOrder(CppBody(plugin, "void EnsureMakerFiles"), {"makers.json", "makers_user.json", "OverlayRecord"}) &&
			Has(CppBody(plugin, "void EnsureMakerFiles"), "g_makerFileState.store(1)") &&
			!Has(CppBody(plugin, "void EnsureMakerFiles"), "WriteFlushed") &&
			!Has(CppBody(plugin, "void EnsureMakerFiles"), "WriteReplace"),
		"the user file overlays the shipped list, and that read does not write either file");
	const std::string flush = CppBody(plugin, "void FlushMakerUser(");
	Expect(Has(flush, "WriteReplace") && Has(flush, "makers user write failed") &&
			Has(flush, "makers user wrote n=") && !Has(flush, "makers.json") &&
			Has(CppBody(plugin, "std::string StoreAssignments("), "OwningPlugin") &&
			InOrder(plugin, {"if (kind == \"assign\")", "heldAssign = StoreAssignments(text);", "if (params.ret) *params.ret = heldAssign.c_str();"}),
		"an assignment updates memory and the user file is replaced later, on the job thread");
	const std::string fromKeywords = CppBody(plugin, "std::string MakerFromKeywords");
	Expect(Has(fromKeywords, "IsManufacturerId") && Has(fromKeywords, "\"_Mfr_\"") && !Has(fromKeywords, "arrayOfForms"),
		"a module keyword names a maker from ShipModuleManufacturer or an _Mfr_ mark, not from a form list");
	const std::string engineKey = CppBody(plugin, "const RE::BSFixedString* EngineKeywordKey");
	const std::string acceptKw = CppBody(plugin, "int AcceptKeywordComponent");
	Expect(InOrder(engineKey, {"BGSKeywordForm::VTABLE[0].address()", "slots[1](nullptr)"}) && !Has(engineKey, "VTABLE[1]") &&
			InOrder(acceptKw, {"if (vt == second)", "if (vt != primary) return 0;", "slots[1](component)"}),
		"the registry key calls GetFormComponentType on VTABLE[0], and the object scan does not call HasKeyword");
	Expect(InOrder(plugin, {"if (kind == \"makers\")", "held = ResolveMakers(text);", "if (params.ret) *params.ret = held.c_str();", "OnMovieCall(kind, text);"}),
		"a makers call returns its lines and does not take the drive path");
	Expect(InOrder(CppBody(plugin, "std::string RunFileRequest("), {"EnsureDocs();", "if (g_docsBuilder.empty()) {", "failReason = \"waiting\";", "hsb::ProfileResult result = hsb::ProfileRead(disk, g_profileState);"}),
		"a profile read before the Documents folder is known waits and does not open the file");
	const std::string hub = ReadFile(root / "actionscript" / "HorizonShipBuilder.as");
	const std::string probe = ReadFile(root / "actionscript" / "HorizonShipBuilderProbe.as");
	Expect(InOrder(FunctionBody(hub, "paintPower", "private"), {"var english:Array = [\"W1\",\"W2\",\"W3\",\"ENG\",\"SHD\",\"GRV\"];", "k.put(lab,english[i]);"}) &&
			!Has(FunctionBody(hub, "paintPower", "private"), "$ENG") &&
			!Has(FunctionBody(hub, "paintPower", "private"), "$SHD") &&
			!Has(FunctionBody(hub, "paintPower", "private"), "$GRV"),
		"power meter labels are the words ENG, SHD and GRV, not the icon-font keys");
	Expect(InOrder(FunctionBody(probe, "labelFormat", "private"), {"this.host.hsb.kit.face", "face = \"$MAIN_Font_Bold\";", "this.useEmbed = true;"}) &&
			!Has(FunctionBody(probe, "labelFormat", "private"), "findVanillaField"),
		"the probe overlay uses the panel face, not the first vanilla icon field");
	Expect(InOrder(FunctionBody(hub, "onProfile", "private"), {"else if(param2 == \"waiting\")", "this.note(\"PILLS profile waiting\");"}) &&
			InOrder(FunctionBody(hub, "apply", "public"), {"this.restyle();", "if(this.pillsLock == \"loading\" && !this.profileRetried)", "this.fileOp(\"PROFILE\",[\"READ\"],\"\",this.onProfile);"}),
		"the movie keeps loading while the folder is unknown and asks for the profile once more");
	Expect(Has(FunctionBody(hub, "adapt"), "var want:Object = this.wantVis;") &&
			!Has(FunctionBody(hub, "adapt"), "var want:Object = {};"),
		"adapt reuses one visibility object instead of allocating one each frame");
	Expect(!Has(FunctionBody(browser, "tick", "internal"), "this.listMoved(list)") &&
			!Has(FunctionBody(browser, "tick", "internal"), "selectedEntry") &&
			!Has(FunctionBody(browser, "tick", "internal"), "frame() % 15") &&
			!Has(FunctionBody(browser, "tick", "internal"), "nativeSig") &&
			Has(FunctionBody(browser, "syncList"), "this.listMoved(list)") &&
			Has(FunctionBody(browser, "syncList"), "list.selectedEntry") &&
			Has(FunctionBody(browser, "learn", "internal"), "this.syncList();") &&
			Has(FunctionBody(browser, "watchList"), "Event.CHANGE") &&
			Has(FunctionBody(browser, "listMoved"), "var head:Number = formNum(this.entryId(param1.GetDataForEntry(0)));"),
		"the list is read when the game reports a change, not every frame, and the check uses endpoint form ids");
}

// v7 item 3: the stats bar's titles and values are larger and both centered.
// v7e: the category carousel (slim tiles, icon left of the label), "Category X of N", page
// dots, and the ALL CATEGORIES overlay whose small tiles all fit without scrolling.
// v7f (review of 0ee028b): a key held through the menu open keeps its release (MF-1); the
// raw ledger resets on the window thread (S-2) and on focus loss (S-3); the palette line is
// Probe-only (S-1); maker order and name clashes (S-4, S-5); one tile per category (S-6); the draft's
// tabs (S-7); the cover sheet after a rescale (S-8).
static void CheckV7f(const fs::path& root)
{
	const fs::path as = root / "actionscript";
	const std::string hub = ReadFile(as / "HorizonShipBuilder.as");
	const std::string browser = ReadFile(as / "HsbBrowser.as");
	const std::string editor = ReadFile(as / "HsbPillEditor.as");
	const std::string model = ReadFile(as / "HsbPillModel.as");
	const std::string plugin = ReadFile(root / "src" / "probe.cpp");
	Expect(!hub.empty() && !browser.empty() && !editor.empty() && !model.empty() && !plugin.empty(), "v7f sources read");

	// A review repro: W goes down before the open (or before the handshake), a field holds the
	// keyboard at the first record Horizon judges, then W auto-repeats and is released.
	hsb::InputState text;
	text.text = true;
	text.capture = true;
	{
		std::array<hsb::RawHeld, 256> keys{};
		hsb::RawKeySeen(false, keys['W']);                       // the game saw the press (menu closed or no handshake yet)
		hsb::RawLedgerOpen(keys.data(), keys.size(), nullptr);   // the open reset
		const bool pressEats = keys['W'] == hsb::RawHeld::none && hsb::KeyPress('W', 'W', false, false, false, false, text).eat;
		const bool repeat = hsb::RawKeyEdge(false, keys['W'], pressEats);
		const bool release = hsb::RawKeyEdge(true, keys['W'], false);
		Expect(hsb::KeyPress('W', 'W', false, false, false, false, text).eat && !pressEats && !repeat && !release && keys['W'] == hsb::RawHeld::none,
			"MF-1: a key held through the open keeps its auto-repeat and its release going to the game");
	}
	{
		std::array<hsb::RawHeld, 256> keys{};
		bool down[256] = {};
		down['W'] = true;                                        // pressed before the window was watched at all
		hsb::RawLedgerOpen(keys.data(), keys.size(), down);
		const bool repeat = hsb::RawKeyEdge(false, keys['W'], keys['W'] == hsb::RawHeld::none);
		Expect(!repeat && !hsb::RawKeyEdge(true, keys['W'], false), "MF-1: a key already down at the open is the game's, though no record of it was seen");
	}
	{
		std::array<hsb::RawHeld, 256> keys{};
		keys['Q'] = hsb::RawHeld::eaten;
		keys['E'] = hsb::RawHeld::passed;
		hsb::RawLedgerOpen(keys.data(), keys.size(), nullptr);
		Expect(keys['Q'] == hsb::RawHeld::none && keys['E'] == hsb::RawHeld::passed, "the open forgets only keys Horizon ate");
		hsb::RawKeySeen(true, keys['E']);
		Expect(keys['E'] == hsb::RawHeld::none, "a release while Horizon handles no input clears the key");
		keys['Q'] = hsb::RawHeld::eaten;
		keys['E'] = hsb::RawHeld::passed;
		hsb::RawLedgerFocusLost(keys.data(), keys.size());
		Expect(keys['Q'] == hsb::RawHeld::none && keys['E'] == hsb::RawHeld::none && !hsb::RawKeyEdge(true, keys['Q'], false),
			"S-3: focus loss clears the ledger and leaves no release waiting to be eaten");
		Expect(hsb::RawKeyEdge(false, keys['Q'], true) && keys['Q'] == hsb::RawHeld::eaten, "a fresh press during the visit is still kept from the game");
	}
	const std::string wnd = CppBody(plugin, "LRESULT CALLBACK ProbeWnd(");
	Expect(InOrder(wnd, {"const unsigned rawGen = g_rawResetGen.load();", "if (rawGen != g_rawSeenGen) {", "RawLedgerRefresh();",
				   "if ((msg == WM_ACTIVATEAPP && wp == FALSE) || msg == WM_KILLFOCUS || (msg == WM_ACTIVATE && LOWORD(wp) == WA_INACTIVE)) {",
				   "hsb::RawLedgerFocusLost(g_rawKeys.data(), g_rawKeys.size());", "} else if ((msg == WM_ACTIVATEAPP && wp != FALSE) || msg == WM_SETFOCUS) {", "RawLedgerRefresh();",
				   "if (g_menuOpen.load() && g_movieGen.load() == kMovieGen) {", "} else if (msg == WM_INPUT) {", "RawKeyOutside(lp);"}) &&
			!Has(wnd, "g_rawKeys.fill("),
		"the window thread applies the open reset, clears on focus loss, and keeps the ledger before the handshake");
	Expect(InOrder(CppBody(plugin, "void RawKeyOutside("), {"RID_HEADER", "if (head.dwType != RIM_TYPEKEYBOARD) return;", "RID_INPUT",
				   "hsb::RawKeySeen((raw.data.keyboard.Flags & RI_KEY_BREAK) != 0, g_rawKeys[vk]);"}) &&
			InOrder(CppBody(plugin, "void RawLedgerRefresh("), {"GetAsyncKeyState", "hsb::RawLedgerOpen(g_rawKeys.data(), g_rawKeys.size(), down);", "g_rawButtons = 0;"}) &&
			!Has(CppBody(plugin, "void ResetInput("), "g_rawKeys") && !Has(CppBody(plugin, "void ResetInput("), "g_rawButtons"),
		"S-2: only the window thread writes the raw ledgers; outside Horizon's input only keyboard records are read");

	Expect(InOrder(FunctionBody(hub, "notePaletteLost"), {"if(!this.debugOn) { return; }", " recent=\" + (typing || since <= PALETTE_WATCH ? 1 : 0)"}),
		"S-1: the palette line is written only with Probe=1");
	const std::string scrim = FunctionBody(hub, "updateScrim");
	Expect(InOrder(scrim, {"a = this.popLayer.globalToLocal(new Point(0,0));", "b = this.popLayer.globalToLocal(new Point(w,h));",
				   "key = w + \"x\" + h + \"@\" + Math.round(a.x) + \",\" + Math.round(a.y) + \",\" + Math.round(b.x) + \",\" + Math.round(b.y);", "if(key == this.scrimKey) { return; }",
				   "g.drawRect(a.x,a.y,b.x - a.x,b.y - a.y);"}),
		"S-8: the cover sheet is redrawn over the mapped stage when the UI scale or stage size changes");
	Expect(!Has(browser, "learnMaker") && !Has(browser, "makerByName") && !Has(FunctionBody(browser, "learn", "internal"), "makerOf(") &&
			Has(FunctionBody(browser, "assignMakers"), "var maker:String = fromIndex.length > 0 ? fromIndex : this.tabMaker;"),
		"S-5: a card logo does not teach a maker, and a shared name does not regroup the list");
	Expect(Has(browser, "// Maker order: the plugin reply") &&
			InOrder(FunctionBody(browser, "assignMakers"), {"fromIndex.length > 0 ? fromIndex : this.tabMaker", "maker = makerOf(clean);", "maker = \"Unsorted\";"}),
		"S-4: the file or keyword reply, then a bracketed category, then the leading brand, and only then Unsorted");
	Expect(InOrder(FunctionBody(browser, "buildGridTiles"), {"while(i < this.ringList.length)", "\"label\":tileLabel(name)", "\"index\":int(e.index)",
				"while(this.lap == null && i < this.partCacheTabs.length)", "\"index\":-1", "while(c < this.customNames.length)", "\"custom\":true"}) &&
			Has(FunctionBody(browser, "tileLabel", "internal static"), "return param1 == \"CARGO\" ? \"Cargo\" : param1;") &&
			!Has(FunctionBody(browser, "buildGridTiles"), "node.next") &&
			!Has(FunctionBody(browser, "buildGridTiles"), "pickN") &&
			!Has(FunctionBody(browser, "buildGridTiles"), "cat.game"),
		"S-6: the tiles are the game's ring in index order under the game's names, then saved tabs, then the player's categories");
	Expect(InOrder(FunctionBody(browser, "countShown", "internal"), {"if(!HsbPillModel.onTab(param1,this.tabId)) { return -1; }", "var on:Array = this.hsb.pills.onFor(this.tabId);"}) &&
			Has(FunctionBody(model, "onTab", "internal static"), "return tabs == null || tabs.indexOf(\"*\") >= 0 || tabs.indexOf(param2) >= 0;") &&
			Has(FunctionBody(model, "forTab", "internal"), "if(onTab(p,param1)) { out.push(p); }") &&
			Has(FunctionBody(editor, "paint", "internal"), "shownN < 0 ? \" \\u00B7 not used on this tab\""),
		"S-7: the shown count follows the draft's tabs, and says when the pill is not used here");
	Expect(Has(browser, "internal static const CAT_TEAL:uint = 0x4FD1BE;"), "the teal accent stays");

	// v7g MF-2, a review's stale.cpp: Esc passes in visit 1 (no field) and closes the builder; the
	// subclass is gone before its release. At the next open nothing is down, and Esc pressed
	// while typing in Find must be kept from the game.
	{
		std::array<hsb::RawHeld, 256> keys{};
		bool down[256] = {};
		const unsigned esc = 0x1B;
		hsb::InputState idle;
		const bool e1 = hsb::RawKeyEdge(false, keys[esc], hsb::KeyPress(esc, 0, false, false, false, false, idle).eat);
		Expect(!e1 && keys[esc] == hsb::RawHeld::passed, "MF-2 setup: visit 1's Esc goes to the game");
		hsb::RawLedgerOpen(keys.data(), keys.size(), down);
		Expect(keys[esc] == hsb::RawHeld::none, "MF-2: the open forgets a key left passed by the last visit once it is up");
		hsb::InputState typing;
		typing.text = true;
		const bool e2 = hsb::RawKeyEdge(false, keys[esc], keys[esc] == hsb::RawHeld::none && hsb::KeyPress(esc, 0, false, false, false, false, typing).eat);
		Expect(e2 && hsb::RawKeyEdge(true, keys[esc], false), "MF-2: Esc while typing in the next visit is kept from the game, and so is its release");
	}
	{
		// The same staleness through the focus path: lost focus, then back with nothing down.
		std::array<hsb::RawHeld, 256> keys{};
		bool down[256] = {};
		keys['W'] = hsb::RawHeld::passed;
		keys['Q'] = hsb::RawHeld::eaten;
		hsb::RawLedgerFocusLost(keys.data(), keys.size());
		down['E'] = true;
		keys['T'] = hsb::RawHeld::passed;                         // a stale entry the focus loss did not see
		hsb::RawLedgerOpen(keys.data(), keys.size(), down);
		bool clean = true;
		for (unsigned vk = 0; vk < 256; ++vk) clean = clean && keys[vk] == (vk == 'E' ? hsb::RawHeld::passed : hsb::RawHeld::none);
		Expect(clean, "MF-2: a refresh with the down keys rebuilds every entry from them (open and focus regain)");
		keys['Q'] = hsb::RawHeld::eaten;
		keys['W'] = hsb::RawHeld::passed;
		hsb::RawLedgerOpen(keys.data(), keys.size(), nullptr);
		Expect(keys['Q'] == hsb::RawHeld::none && keys['W'] == hsb::RawHeld::passed && keys['E'] == hsb::RawHeld::passed,
			"without the down keys (a press while closed) only eaten entries are forgotten");
	}
	{
		// S-12: the refresh asks about every key a raw record can carry, 1 to 254.
		bool asked[256] = {};
		unsigned calls = 0;
		bool down[256] = {};
		hsb::RawPollDown(down, [&](unsigned vk) { if (vk < 256) asked[vk] = true; ++calls; return vk == 1 || vk == 0x1B || vk == 254; });
		bool all = true;
		for (unsigned vk = 1; vk <= 254; ++vk) all = all && asked[vk];
		Expect(all && calls == 254 && !asked[0] && !asked[255] && down[1] && down[0x1B] && down[254] && !down['A'],
			"S-12: the down-key poll covers vk 1 to 254 and copies each answer");
		Expect(Has(CppBody(plugin, "void RawLedgerRefresh("), "hsb::RawPollDown(down, [](unsigned vk) { return (GetAsyncKeyState(static_cast<int>(vk)) & 0x8000) != 0; });"),
			"the plugin's refresh uses that poll");
	}
	{
		// S-11: the cover sheet's per-frame test reads plain numbers; corners only on a change.
		const std::string sheet = FunctionBody(hub, "updateScrim");
		Expect(InOrder(sheet, {"var live:Boolean = on && w > 0 && h > 0;",
					   "if(live == this.scrimOn && (!live || (w == this.scrimW && h == this.scrimH && this.uiScale == this.scrimScale))) { return; }",
					   "this.scrimScale = this.uiScale;", "a = this.popLayer.globalToLocal(new Point(0,0));"}),
			"S-11: the cover sheet is recomputed only when it opens, the stage resizes or the UI scale changes");
	}
}

static void CheckV7Categories(const fs::path& root)
{
	const std::string browser = ReadFile(root / "actionscript" / "HsbBrowser.as");
	const std::string kit = ReadFile(root / "actionscript" / "HsbKit.as");
	Expect(!browser.empty() && !kit.empty(), "v7 category sources read");
	Expect(Has(browser, "internal static const TILE_H:Number = 30;") && Has(browser, "internal static const CAT_TEAL:uint = 0x4FD1BE;") &&
			Has(browser, "internal static const GRID_TILE_H:Number = 48;") && Has(browser, "internal static const GRID_COLS:int = 4;") &&
			InOrder(FunctionBody(browser, "stripTopHeight"), {"if(this.upgrade || this.subFolded(HorizonShipBuilder.FOLD_CATEGORIES)) { return 0; }",
				"return FRAME_LINE + FRAME_TOP + k.u(TILE_H) + CAROUSEL_GAP + k.u(NAV_H) + FRAME_BOTTOM + FRAME_GAP;"}),
		"slim 30 px carousel tiles, teal accent, 48 px overlay tiles four to a row");
	const std::string tile = FunctionBody(browser, "catTile");
	Expect(InOrder(tile, {"if(param6)", "k.fill(g,param1,param2,param3,param4,8,CAT_TEAL,TEAL_FILL_ALPHA);", "var tab:TextField = k.text(13,ink,param6,1);",
				   "k.icon(g,this.catIcon(param5),gx,param2 + (param4 - iconS) / 2,iconS", "this.add(tab,gx + (empty ? 0 : iconS + 6),param2 + (param4 - tab.height) / 2);"}),
		"a carousel tile puts the icon left of the label in one row; the current one is teal");
	// Option B's toolbar: the step keys stand beside the three tiles on one row; under it All
	// categories (a link with the grid icon), the page dots and the category's place.
	const std::string top = FunctionBody(browser, "paintCats");
	Expect(InOrder(top, {"var y:Number = this.frameHead(param1,param3,\"CATEGORIES\",HorizonShipBuilder.FOLD_CATEGORIES,param4);",
				   "if(live) { this.hit(param2 - 4,y,14 + qT.width + 6,tileH,stepAct,-1); }", "if(live) { this.hit(tx - 2,y,tT.width + 12 + 6,tileH,stepAct,1); }",
				   "var tilesX:Number = param2 + 14 + qT.width + TILE_GAP;", "var tileW:Number = (tx - TILE_GAP - tilesX - TILE_GAP * 2) / 3;",
				   "this.catTile(tilesX + t * (tileW + TILE_GAP),y,tileW,tileH,String(names[t]),t == 1,live && t != 1,stepAct,t - 1);",
				   "k.icon(g,\"grid4\",param2,y + (navH - 14) / 2,14,k.accent,1);", "k.put(all,\"All categories\");", "this.hit(param2 - 4,y - 2,18 + all.width + 8,navH + 4,\"grid\");",
				   "k.put(cl,this.catLabel() + (unsortedN > 0 ? \" \\u00B7 \" + unsortedN + \" unsorted\" : \"\"));", "this.paintDots(navX,clx - 12,y + navH / 2);",
				   "return this.frameEnd(param1,y);"}) &&
			!Has(top, "Pick a category") && !Has(top, "k.button(this,param2,y + (k.u(32)"),
		"the step keys stand beside the three category tiles on one row; All categories, the page dots and the category's place are on the row under it");
	Expect(Has(FunctionBody(browser, "catLabel", "internal"), "return \"Category \" + Math.min(at,this.catTotal) + \" of \" + this.catTotal;"),
		"the label reads Category X of N once the ring was read");
	const std::string grid = FunctionBody(browser, "paintGridTop");
	const std::string tiles = FunctionBody(browser, "paintGridTiles");
	Expect(InOrder(grid, {"k.put(title,\"ALL CATEGORIES\");", "k.button(this,param1 - param2 - allW,y + (headH - k.u(28)) / 2,\"Close\",\"accentOutline\",\"grid\",null,k.u(28));", "var tiles:Array = this.gridTiles();",
				   "var tileW:Number = (param1 - param2 * 2 - GRID_GAP * (GRID_COLS - 1)) / GRID_COLS;", "return this.paintGridTiles();"}) &&
			InOrder(tiles, {"k.fill(g,tx,ty,tileW,tileH,8,CAT_TEAL,TEAL_FILL_ALPHA);",
				   "var slot:Object = this.gridSlot(n);", "if(!empty) { this.hit(tx,ty,tileW,tileH,\"cat\",String(cat.id)); }"}) &&
			!Has(grid, "k.text(") && !Has(tiles, "k.text(") && !Has(grid, "this.findBox") && !Has(grid, "\"maker\""),
		"the overlay reuses its tile labels; a tile opens its category by name");
	Expect(Has(FunctionBody(browser, "buildGridTiles"), "while(i < this.ringList.length)") &&
			Has(FunctionBody(browser, "buildGridTiles"), "\"id\":\"idx:\" + int(e.index)") &&
			!Has(FunctionBody(browser, "buildGridTiles"), "GRID_TILES_MAX") &&
			!Has(FunctionBody(browser, "buildGridTiles"), "baseCategory(name)"),
		"every tab of the game's ring is a tile, keyed by its reported index; the overlay scrolls");
	const std::string paint = FunctionBody(browser, "paint", "internal");
	Expect(Has(paint, "if(!this.grid && this.readOnly) { this.paintSimpleList(w,LIST_PAD,y); }") && Has(paint, "else if(!this.grid) { this.paintList(w,LIST_PAD,y); }"),
		"the overlay stands in for the parts list");
	Expect(InOrder(paint, {"this.parkGrid();", "this.wipe();"}) && Has(FunctionBody(browser, "gridSlot"), "while(this.gridPool.length <= param1 && this.gridPool.length < 96)") &&
			Has(FunctionBody(browser, "ensureGridChrome"), "if(this.gridHold != null) { return; }"),
		"category tiles are created once and parked before the wipe, so a repaint does not allocate them again");
	Expect(Has(browser, "internal static const CAT_CAP:int = 512;") && Has(browser, "internal static const LAP_SHOW_CAP:int = 3;") &&
			InOrder(FunctionBody(browser, "noteRing"), {"if(e != null && String(e.name) != param2) { return false; }", "this.ring[param1] = e;", "this.ringList.splice(at,0,e);"}) &&
			InOrder(FunctionBody(browser, "startLap"), {"if(this.lapsThisShow >= LAP_SHOW_CAP)", "return false;", "this.lapsThisShow++;", "this.lapAt = getTimer();", "this.lapSend();", "return true;"}) &&
			InOrder(FunctionBody(browser, "lapSend"), {"if(this.lapSending)", "this.lapMore = true;", "return;", "this.sendCategory(1);", "while(this.lapMore && this.lap != null);"}) &&
			CountOf(FunctionBody(browser, "lapSend"), "sendCategory(") == 1 &&
			InOrder(FunctionBody(browser, "lapStep"), {"if(this.catIndex == int(lap.from)) { return true; }", "lap.steps = int(lap.steps) + 1;", "if(int(lap.steps) >= CAT_CAP)",
				"this.endLap(\"cap\");", "this.lapAt = getTimer();", "this.lapSend();"}) &&
			!Has(FunctionBody(browser, "lapStep"), "askMakers") && !Has(FunctionBody(browser, "lapStep"), "refeed") && !Has(FunctionBody(browser, "lapStep"), "rebuild"),
		"the ring table takes one name per index, the lap takes one step per landing and none for a repeated list, and the lap is capped");
	Expect(Has(browser, "\"ballistic\":\"Weapon\",\"energy\":\"Weapon\",\"electromagnetic\":\"Weapon\",\"particle\":\"Weapon\",\"missiles\":\"Weapon\",\"missile\":\"Weapon\"") &&
			Has(browser, "\"fuel tanks\":\"Fuel Tank\",\"fuel tank\":\"Fuel Tank\"") &&
			Has(browser, "\"reactors\":\"Reactor\",\"reactor\":\"Reactor\"") &&
			InOrder(FunctionBody(browser, "typeForTab", "internal static"), {"var base:String = baseCategory(param1);", "var known:* = TAB_TYPES[base.toLowerCase()];",
				"if(known is String) { return String(known); }", "return base;"}) &&
			Has(FunctionBody(browser, "typeFromTab"), "return typeForTab(this.tabName);") &&
			Has(FunctionBody(browser, "subtypeForTab", "internal static"), "if(key == \"energy\") { return \"Laser\"; }") &&
			Has(FunctionBody(browser, "subtypeForTab", "internal static"), "if(key == \"electromagnetic\") { return \"EM\"; }") &&
			Has(FunctionBody(browser, "subtypeForTab", "internal static"), "if(key == \"ballistic\") { return \"Ballistic\"; }") &&
			Has(FunctionBody(browser, "subtypeForTab", "internal static"), "if(key == \"particle\") { return \"Particle\"; }") &&
			Has(FunctionBody(browser, "subtypeForTab", "internal static"), "if(key == \"missiles\" || key == \"missile\") { return \"Missile\"; }") &&
			Has(FunctionBody(browser, "assignMakers"), "if(sub.length == 0 && String(r.partType) == \"Weapon\") { sub = this.subtypeFromTab(); }") &&
			InOrder(FunctionBody(browser, "poolRow"), {"if(typed.length == 0) { typed = typeForTab(param2); }", "if(sub.length == 0 && typed == \"Weapon\") { sub = subtypeForTab(param2); }"}),
		"Ballistic, Energy, Electromagnetic, Particle and Missiles are weapons, Fuel Tanks (Booster) and Reactors (Supplemental) keep their base type, and a tab that is not in the table gives its own label");
	Expect(InOrder(FunctionBody(browser, "pickTile"), {"this.grid = false;", "this.clearJump();", "this.goIndex(idx,name);"}) &&
			InOrder(FunctionBody(browser, "goIndex"), {"this.jumpIdx = param1;", "this.showLoading(param2);", "this.sendCategory(param1 - from);"}) &&
			Has(FunctionBody(browser, "sendCategory"), "this.jumpBurst = true;") &&
			!Has(FunctionBody(browser, "sendCategory"), "this.rebuild();") &&
			!Has(FunctionBody(browser, "sendCategory"), "this.afterFilter();") &&
			InOrder(FunctionBody(browser, "onParts", "internal"), {"if(this.jumpBurst)", "if(this.lapStep()) { this.inParts = false; this.invalidate(); return; }",
				"else if(this.jumpLanding()) { this.inParts = false; this.invalidate(); return; }", "while(list != null && i < list.length)", "this.askMakers();", "this.rebuild();", "this.invalidate();"}) &&
			InOrder(FunctionBody(browser, "jumpLanding"), {"if(this.catIndex == this.jumpIdx && this.tabName == this.jumpTab)", "this.landJump();", "return false;",
				"if(this.jumpEchoes < 1 && this.catIndex == this.jumpFromIdx)", "return this.jumpAgain();"}) &&
			!Has(FunctionBody(browser, "jumpLanding"), "Category(") &&
			InOrder(FunctionBody(browser, "jumpAgain"), {"if(this.jumpRetried)", "this.holdJump(name,\"ring\");", "return false;", "this.jumpRetried = true;", "this.clearRing();",
				"if(this.startLap()) { return true; }", "return this.retryJump();"}) &&
			CountOf(FunctionBody(browser, "retryJump"), "sendCategory(") == 1 &&
			Has(FunctionBody(browser, "holdJump"), "this.jumpHint = param2 == \"ring\" ? param1 + ") &&
			Has(FunctionBody(browser, "paintScanBanner"), "this.jumpHint;") &&
			Has(FunctionBody(browser, "scheduleFind"), "this.findWait = now == 0 ? 1 : now;") &&
			Has(FunctionBody(browser, "refeed"), "if(this.findShown.length > 0 || this.browseTab.length > 0 || this.sessionHold || this.cmdKind == \"use\") { return; }") &&
			Has(FunctionBody(browser, "askCatalog"), "fn.call(code, \"catalog\", \"\");"),
		"picking a tile closes the overlay and sends one index offset, and a landing elsewhere gets one retry; Find waits, then searches the catalog without feeding those rows to the game");
	const std::string keys = FunctionBody(browser, "gridKey");
	Expect(Has(keys, "if(param1 == \"left\" || param1 == \"tabprev\") { step = -1; }") && Has(keys, "else if(param1 == \"up\") { step = -GRID_COLS; }"),
		"overlay focus moves with arrows and Q/T, up and down by a row");
	Expect(Has(FunctionBody(kit, "icon", "internal"), "case \"grid4\":"), "the grid button has its own four-square icon");
	Expect(Has(browser, "? \"Find \" + viewName.toLowerCase() : \"Find parts\""), "the search placeholder follows the category shown");
}

static void CheckV7Stats(const fs::path& root)
{
	const std::string hub = ReadFile(root / "actionscript" / "HorizonShipBuilder.as");
	Expect(!hub.empty(), "v7 stats source read");
	Expect(Has(hub, "internal static const STAT_TITLE_SIZE:int = 14;") && Has(hub, "internal static const STAT_VALUE_SIZE:int = 24;") &&
			Has(hub, "internal static const STAT_VALUE_MIN:int = 16;") && Has(hub, "internal static const STATS_HEIGHT:Number = 96;"),
		"stats titles 14 px and values 24 px (never below 16) in the same 96 px bar");
	const std::string stats = FunctionBody(hub, "paintStats");
	Expect(InOrder(stats, {"var wl:TextField = this.statTitle(cmp ? \"$WEAPONS\" : \"$WEAPON GROUPS\",cmp ? \"WEAPONS\" : \"WEAPON GROUPS\",cw,cmp);", "var vh:Number = this.statValueHeight(cmp);",
				   "var top:Number = Math.round((h - (wl.height + vgap + vh)) / 2);", "b.add(wl,20 + (cw - wl.width) / 2,top);",
				   "var lab:TextField = this.statTitle(String(defs[i][0]),String(defs[i][1]),cw,cmp);", "b.add(lab,x + (cw - lab.width) / 2,top);",
				   "var val:TextField = this.statValue(", "var vx:Number = x + (cw - val.width - chipW) / 2;", "b.add(val,vx,valY + (vh - val.height) / 2);"}) &&
			!Has(stats, "k.text(12,"),
		"each title and value is centered in its column, as one block in the middle of the bar, with no 12 px text");
	Expect(InOrder(FunctionBody(hub, "statValue"), {"var size:int = param3 ? STAT_VALUE_SIZE_COMPACT : STAT_VALUE_SIZE;", "var minSize:int = param3 ? 13 : STAT_VALUE_MIN;", "while(size > minSize && t.width > param2)", "size -= 2;"}) &&
			Has(FunctionBody(hub, "statTitle"), "this.kit.fit(t,param3 - 6);"),
		"a value too wide for a narrow column steps down, and a long title ends in an ellipsis");
	Expect(InOrder(FunctionBody(hub, "paintCard"), {"this.assignOn = b.visible && this.browser != null && this.browser.assignTarget() != null;", "if(!b.visible) { return; }", "var assignable:Boolean = this.assignOn;",
				"k.button(b,pad,y,\"ASSIGN\",assignable ? \"accentOutline\" : \"dim\",\"assign\");", "if(!assignable)"}) &&
			Has(hub, "private static const CARD_ASSIGN_GAP:Number = 10;") && CountOf(hub, "y += CARD_ASSIGN_GAP;") == 1 &&
			InOrder(FunctionBody(hub, "paintCard"), {"y += subT.height + 4;", "y += CARD_ASSIGN_GAP;", "var assignW:Number = k.button(b,pad,y,\"ASSIGN\"", "y += k.u(28) + 6;"}) &&
			Has(FunctionBody(hub, "openAssign", "internal"), "var row:Object = this.browser.assignTarget(true);") &&
			!Has(FunctionBody(hub, "openAssign", "internal"), "selectedRow()"),
		"the selected module's assign control is a Horizon button, and it acts on the part the card shows");
}

static void CheckIndex()
{
	Expect(hsb::MakerOf("SMS_Cockpit_Deimos_DS101_Phobos") == "Deimos", "a Deimos editor id names Deimos");
	Expect(hsb::MakerOf("SMS_Hab_Nova_Science_2L") == "Nova Galactic", "a Nova token uses the card's Nova Galactic name");
	Expect(hsb::MakerOf("SMS_Hab_NovaGalactic_A") == "Nova Galactic", "NovaGalactic is the same maker as Nova");
	Expect(hsb::MakerOf("SMS_Hab_HopeTech_Control_2L2W") == "HopeTech", "HopeTech stays one word");
	Expect(hsb::MakerOf("SMS_Engine_Stroud_A") == "Stroud-Eklund", "a Stroud token uses the Stroud-Eklund name");
	Expect(hsb::MakerOf("ShipModuleManufacturerStroudEklund") == "Stroud-Eklund", "a logo frame names its maker");
	Expect(hsb::MakerOf("DM_KYWD_ShipModuleManufacturerAntares") == "Antares", "a mod logo keyword drops DM_KYWD_ and ShipModuleManufacturer");
	Expect(hsb::MakerOf("DM_KYWD_ShipModuleManufacturerLightScythe") == "Light Scythe", "a known maker keeps its display name after the prefixes");
	Expect(hsb::SplitCapitals("LightScythe") == "Light Scythe" && hsb::SplitCapitals("Antares") == "Antares", "capitals are split by walking letters, not by a replacement code");
	Expect(hsb::MakerOf("SBC_Category_ShipMod_Hab_Mfr_VTI") == "VTI", "an unknown _Mfr_ token is kept whole");
	Expect(hsb::MakerOf("Category_ShipMod_Bay").empty() && hsb::MakerOf("SMS_Cargo_Bay_Large").empty(), "a category word is not a maker");
	Expect(hsb::MakerFromEditors({ "SMS_Hab_Generic", "co_SMS_Cockpit_Deimos_DS101" }) == "Deimos", "the first editor id that names a maker wins");
	Expect(hsb::CategoryLabel("Category_ShipMod_Bay") == "Bays", "Bay is Bays");
	Expect(hsb::CategoryLabel("Category_ShipMod_FuelTank") == "Fuel Tanks", "FuelTank is Fuel Tanks");
	Expect(hsb::CategoryLabel("Category_ShipMod_GravDrive") == "Grav Drives", "GravDrive is Grav Drives");
	Expect(hsb::CategoryLabel("Category_ShipMod_Structure") == "Structural", "Structure is Structural");
	Expect(hsb::CategoryLabel("Category_ShipMod_Weapon") == "Weapons", "Weapon is Weapons");
	Expect(hsb::CategoryLabel("SBC_Category_ShipMod_Hab_Mfr_Deimos") == "Habs [Deimos]", "an _Mfr_ category names the type and the maker");
	Expect(hsb::CategoryLabel("Category_ShipMod_Hab_Deimos") == "Habs [Deimos]", "a trailing maker token is kept");
	Expect(hsb::CategoryLabel("SBC_Category_ShipMod_FuelTank_Typ_Booster") == "Fuel Tanks (Booster)", "a fuel subtype keeps the menu name");
	Expect(hsb::CategoryLabel("SBC_Category_ShipMod_Reactor_Typ_Supplemental") == "Reactors (Supplemental)", "a reactor subtype keeps the menu name");
	Expect(hsb::CategoryLabel("SBC_Category_ShipMod_Weapon_Typ_Ballistic") == "Ballistic", "a ballistic weapon class is its own tab");
	Expect(hsb::CategoryLabel("SBC_Category_ShipMod_Weapon_Typ_Laser") == "Energy", "a laser weapon class is Energy");
	Expect(hsb::CategoryLabel("SBC_Category_ShipMod_Weapon_Typ_EM") == "Electromagnetic", "an EM weapon class is Electromagnetic");
	Expect(hsb::CategoryLabel("SBC_Category_ShipMod_Weapon_Typ_Particle") == "Particle", "a particle weapon class is Particle");
	Expect(hsb::CategoryLabel("SBC_Category_ShipMod_Weapon_Typ_Missile") == "Missiles", "a missile weapon class is Missiles");
	Expect(hsb::CategoryLabel("Category_ShipMod_Gear") == "Landing Gear", "Gear is Landing Gear");
	Expect(hsb::CategoryLabel("SBC_Category_ShipMod_Hab_Typ_Shell") == "Habs (Shells)", "a hab shell subtype uses the menu plural");
	Expect(hsb::CategoryLabel("SBC_Category_ShipMod_Thruster") == "Thrusters", "Thruster is Thrusters");
	Expect(hsb::ShowOnGrid("Category_ShipMod_Bay") && hsb::ShowOnGrid("Category_ShipMod_Hab") && hsb::ShowOnGrid("SBC_Category_ShipMod_FuelTank_Typ_Booster"),
		"a ship-module keyword, including a subtype, stays on the grid");
	Expect(!hsb::ShowOnGrid("SBC_Category_ShipMod_Bay_Mfr_Antares") && !hsb::ShowOnGrid("SBC_Category_ShipMod_Hab_Mfr_Deimos"),
		"a Base [Maker] keyword is not its own tile");
	Expect(!hsb::ShowOnGrid("Category_ShipMod_NoPlayer") && !hsb::ShowOnGrid("Category_ShipMod_NonModular"),
		"not-player and non-modular keywords are not tiles");
	Expect(!hsb::ShowOnGrid("Category_StnMod_Hab") && !hsb::ShowOnGrid("Category_StnMod_Docker") && !hsb::ShowOnGrid("Category_StnMod_Pipe") &&
			!hsb::ShowOnGrid("Category_StnMod_Sign") && !hsb::ShowOnGrid("Category_StnMod_Struct") && !hsb::ShowOnGrid("Category_StnMod_Truss") &&
			!hsb::ShowOnGrid("Category_StnMod_Wall") && !hsb::ShowOnGrid("Category_StnMod_Outpost"),
		"station and outpost keywords are not ship-builder tiles");
	Expect(hsb::kIndexCatCap >= 512 && hsb::kRecipeListFormId == 0x002C2E94u, "the category cap holds a mod list and the recipe list has its published id");
	hsb::IndexCategory cat;
	cat.formId = 0x29C470;
	cat.editorId = "Category_ShipMod_Bay";
	cat.name = "Bays";
	cat.count = 3;
	hsb::IndexPart part;
	part.formId = 4660;
	part.maker = "Deimos";
	part.categoryFormId = cat.formId;
	const auto text = hsb::FormatIndex({ cat }, { part });
	Expect(text.find("C\t0\t" + std::to_string(cat.formId) + "\tCategory_ShipMod_Bay\tBays\t3\n") != std::string::npos, "a category row is tab separated and decimal");
	Expect(text.find("P\t4660\tDeimos\t" + std::to_string(cat.formId) + "\n") != std::string::npos, "a part row carries the form id and the maker");
	Expect(hsb::ClassLetter("ShipModuleClassA") == 'A' && hsb::ClassLetter("ShipModuleClassB") == 'B' && hsb::ClassLetter("ShipModuleClassC") == 'C' && hsb::ClassLetter("ShipModuleClassM") == 'M',
		"the four ShipModuleClass keywords are the class letters");
	Expect(hsb::ClassLetter("ShipModuleManufacturerDeimos") == 0 && hsb::ClassLetter("SMA_Reactor") == 0, "a maker keyword and an editor-id prefix are not a class");
	{
		std::string owner;
		std::uint32_t local = 0;
		const std::vector<std::string> masters{ "Starfield.esm" };
		Expect(hsb::ClassOwnerOf(masters, "stroudpremiumedition.esm", 0xFD015BECu, owner, local) &&
				owner == "stroudpremiumedition.esm" && local == 0x5BECu,
			"a medium plugin record keeps its own file and 16-bit local id");
		Expect(hsb::ClassOwnerOf(masters, "light.esp", 0xFE000ABCu, owner, local) &&
				owner == "light.esp" && local == 0xABCu,
			"a light plugin record keeps its own file and 12-bit local id");
	}
	{
		std::string body;
		body.append("XXXX", 4);
		body.push_back(4);
		body.push_back(0);
		const std::uint32_t ext = 4;
		body.append(reinterpret_cast<const char*>(&ext), 4);
		body.append("KWDA", 4);
		body.push_back(0);
		body.push_back(0);
		const std::uint32_t id = 0x0026FE57u;
		body.append(reinterpret_cast<const char*>(&id), 4);
		std::vector<std::uint32_t> keywords;
		hsb::CollectKeywords(body, keywords);
		Expect(keywords.size() == 1 && keywords[0] == id, "an XXXX subrecord still yields the class keyword");
	}
	{
		const fs::path classHeader = fs::path(__FILE__).parent_path().parent_path() / "src" / "hsb_classfile.h";
		Expect(Has(ReadFile(classHeader), "tes4Size > 8u << 20") &&
				!Has(ReadFile(classHeader), "tes4Size > 1u << 20"),
			"a TES4 header larger than 1 MB is still scanned");
	}
	{
		// The live master is the proof that a ship part's class is on the GBFM record.
		// A machine without the game skips this check; the source checks still run.
		const std::filesystem::path esm = "C:\\Program Files (x86)\\Steam\\steamapps\\common\\Starfield\\Data\\Starfield.esm";
		if (std::filesystem::exists(esm)) {
			std::vector<hsb::ClassFileHit> hits;
			const bool read = hsb::ReadPluginClasses(esm.wstring(), "Starfield.esm", hits);
			char sample = 0;
			int classed = 0;
			for (const auto& hit : hits) {
				if (hit.letter) ++classed;
				if (hit.localId == 0x00076F0Du) sample = hit.letter;
			}
			Expect(read && sample == 'A' && classed > 500, "Starfield.esm ship modules carry their class keyword on the record");
		}
	}
	part.cls = 'C';
	const auto classed = hsb::FormatIndex({ cat }, { part });
	Expect(classed.find("P\t4660\tDeimos\t" + std::to_string(cat.formId) + "\tC\n") != std::string::npos, "a known class is the fifth field of the part row");
	part.cls = 0;
	Expect(hsb::FormatIndex({ cat }, { part }).find("P\t4660\tDeimos\t" + std::to_string(cat.formId) + "\n") != std::string::npos, "a part with no class keyword keeps the four-field row");
	Expect(hsb::SanitizeIndex("a\tb\nc").find('\t') == std::string::npos && hsb::SanitizeIndex("HopeTech") == "HopeTech", "index text keeps HopeTech and drops tabs");
	Expect(std::string_view(hsb::kRecipeListEditorId) == "ShipModuleRecipeCategories" && std::string_view(hsb::kWorkbenchEditorId) == "WorkbenchShipBuildingKeyword",
		"the index reads the vanilla list and the ship workbench keyword");
}

// The movie's ring and tile-click rules, run here without the game. A ring is the
// neighbor pair PartEntries reports. A different next link is a new ring. A tile
// click stops when the open tab is the chosen name, before another step.
struct MenuRing
{
	bool walked = false;
	std::map<std::string, std::string> nexts;
	std::map<std::string, std::string> prevs;
	bool has(const std::string& name) const { return nexts.find(name) != nexts.end() || prevs.find(name) != prevs.end(); }
};

struct MenuBook
{
	std::vector<std::string> order;
	std::map<std::string, bool> known;
	std::vector<MenuRing> rings;
	int live = -1;

	void remember(const std::string& name)
	{
		if (known.find(name) != known.end()) return;
		known[name] = true;
		order.push_back(name);
	}

	int ringFor(const std::string& name, const std::string& next, const std::string& prev)
	{
		for (int i = 0; i < static_cast<int>(rings.size()); ++i) {
			MenuRing& ring = rings[static_cast<std::size_t>(i)];
			if (ring.has(name)) {
				const std::string knownNext = ring.nexts.find(name) != ring.nexts.end() ? ring.nexts[name] : "";
				const std::string knownPrev = ring.prevs.find(name) != ring.prevs.end() ? ring.prevs[name] : "";
				if (!next.empty() && !knownNext.empty() && knownNext != next) continue;
				if (!prev.empty() && !knownPrev.empty() && knownPrev != prev) continue;
				if (ring.walked && ((!next.empty() && knownNext.empty()) || (!prev.empty() && knownPrev.empty()))) continue;
				return i;
			}
			const auto prevNext = ring.nexts.find(prev);
			if (!prev.empty() && prevNext != ring.nexts.end() && prevNext->second == name) return i;
			const auto nextPrev = ring.prevs.find(next);
			if (!next.empty() && nextPrev != ring.prevs.end() && nextPrev->second == name) return i;
		}
		rings.push_back(MenuRing{});
		return static_cast<int>(rings.size()) - 1;
	}

	void learn(const std::string& name, const std::string& next, const std::string& prev)
	{
		remember(name);
		if (!next.empty()) remember(next);
		if (!prev.empty()) remember(prev);
		if (next.empty() && prev.empty()) return;
		const int id = ringFor(name, next, prev);
		MenuRing& ring = rings[static_cast<std::size_t>(id)];
		if (!next.empty() && next != name) {
			if (ring.nexts.find(name) == ring.nexts.end() || ring.nexts[name] == next) ring.nexts[name] = next;
			if (ring.prevs.find(next) == ring.prevs.end()) ring.prevs[next] = name;
		}
		if (!prev.empty() && prev != name) {
			if (ring.prevs.find(name) == ring.prevs.end() || ring.prevs[name] == prev) ring.prevs[name] = prev;
			if (ring.nexts.find(prev) == ring.nexts.end()) ring.nexts[prev] = name;
		}
		live = id;
	}

	std::vector<std::string> tiles(const std::string& start) const
	{
		std::vector<std::string> out;
		std::set<std::string> seen;
		if (live >= 0) {
			std::string name = start;
			int guard = 0;
			const MenuRing& ring = rings[static_cast<std::size_t>(live)];
			while (!name.empty() && seen.find(name) == seen.end() && guard < 64) {
				seen.insert(name);
				out.push_back(name);
				const auto nxt = ring.nexts.find(name);
				name = nxt == ring.nexts.end() ? "" : nxt->second;
				++guard;
			}
		}
		for (const std::string& extra : order) {
			if (seen.find(extra) != seen.end()) continue;
			seen.insert(extra);
			out.push_back(extra);
		}
		return out;
	}
};

struct TileJump
{
	std::string target;
	std::string from;
	std::string seen;
	std::string here;
	int dir = 1;
	int tries = 0;
	int sent = 0;
	bool going = false;

	void pick(const std::string& current, const std::string& livePrev, const std::string& want)
	{
		target = want;
		from = current;
		here = current;
		dir = 1;
		tries = 0;
		sent = 0;
		going = false;
		if (current == want) return;
		if (!livePrev.empty() && livePrev == want) dir = -1;
		seen = current;
		going = true;
		sent = 1;
	}

	// One part list. A matching name stops before another step. A repeated list
	// does not step. A lap that returns to the start, or 64 steps, stops.
	bool arrive(const std::string& tab)
	{
		if (!going) return false;
		here = tab;
		if (tab == target) {
			going = false;
			return false;
		}
		if (tab == seen) return false;
		if (tries > 64 || (tries > 0 && tab == from)) {
			going = false;
			return false;
		}
		seen = tab;
		++tries;
		++sent;
		return true;
	}
};

static void CheckMenuNodes()
{
	{
		TileJump jump;
		jump.pick("Structural", "Shields", "Missiles");
		Expect(jump.dir == 1 && jump.sent == 1, "a middle tile steps forward from the open tab");
		Expect(jump.arrive("Weapons"), "the walk leaves the start toward the middle tile");
		Expect(!jump.arrive("Missiles") && jump.here == "Missiles" && !jump.going && jump.sent == 2,
			"a middle tile stops when the open tab matches, before another step");
	}
	{
		TileJump jump;
		jump.pick("Habs (Misc)", "Grav Drives", "Grav Drives");
		Expect(jump.dir == -1 && jump.sent == 1, "the first tile's previous neighbor is one step backward");
		Expect(!jump.arrive("Grav Drives") && jump.here == "Grav Drives" && !jump.going,
			"the wrapped neighbor of the first tile stops on arrival");
	}
	{
		TileJump jump;
		jump.pick("Grav Drives", "Gear", "Habs (Misc)");
		Expect(jump.dir == 1 && jump.sent == 1, "the last tile's next neighbor is one step forward");
		Expect(!jump.arrive("Habs (Misc)") && jump.here == "Habs (Misc)" && !jump.going,
			"the wrapped neighbor of the last tile stops on arrival");
	}
	{
		TileJump jump;
		jump.pick("Weapons", "Structural", "Nowhere");
		Expect(jump.arrive("Fuel Tanks (Booster)"), "the first step of a miss leaves the start");
		Expect(!jump.arrive("Fuel Tanks (Booster)") && jump.sent == 2, "a repeated part list does not send another step");
		Expect(jump.arrive("Reactors (Supplemental)"), "the next real tab still steps");
		bool walked = true;
		for (int i = 0; i < 80 && jump.going; ++i) walked = jump.arrive("tab" + std::to_string(i));
		Expect(!jump.going && !walked && jump.sent <= 66, "a walk that never matches stops, and does not run without a bound");
	}
	{
		MenuBook book;
		const char* filtered[][3] = {
			{"Weapons", "Fuel Tanks (Booster)", "Structural"},
			{"Fuel Tanks (Booster)", "Structural", "Weapons"},
			{"Structural", "Weapons", "Fuel Tanks (Booster)"},
		};
		for (const auto& row : filtered) book.learn(row[0], row[1], row[2]);
		Expect(book.rings.size() == 1, "one neighbor pair is one ring");
		book.rings[0].walked = true;
		const char* full[][3] = {
			{"Weapons", "Cockpits (Supplemental)", "Structural"},
			{"Cockpits (Supplemental)", "Habs (Misc)", "Weapons"},
			{"Habs (Misc)", "Structural", "Cockpits (Supplemental)"},
			{"Structural", "Weapons", "Habs (Misc)"},
		};
		for (const auto& row : full) book.learn(row[0], row[1], row[2]);
		Expect(book.rings.size() == 2 && book.live == 1 && !book.rings[1].walked, "a new neighbor on a shared tab is an unwalked ring");
		Expect(book.rings[0].nexts["Weapons"] == "Fuel Tanks (Booster)" && book.rings[1].nexts["Weapons"] == "Cockpits (Supplemental)",
			"the filtered next link stays when the full ring is learned");
		const std::vector<std::string> fullTiles = book.tiles("Weapons");
		Expect(fullTiles.size() >= 4 && fullTiles[0] == "Weapons" && fullTiles[1] == "Cockpits (Supplemental)" && fullTiles[2] == "Habs (Misc)",
			"the grid follows the active ring, not the other ring's next link");
		Expect(std::find(fullTiles.begin(), fullTiles.end(), "Fuel Tanks (Booster)") != fullTiles.end(),
			"a name learned on the filtered ring stays on the grid");
		book.learn("Weapons", "Fuel Tanks (Booster)", "Structural");
		Expect(book.live == 0 && book.rings[0].walked, "returning to the filtered neighbor uses the ring that was already walked");
		const std::vector<std::string> shortTiles = book.tiles("Weapons");
		Expect(shortTiles.size() >= 3 && shortTiles[0] == "Weapons" && shortTiles[1] == "Fuel Tanks (Booster)" && shortTiles[2] == "Structural",
			"the grid follows the filtered ring again");
		Expect(std::find(shortTiles.begin(), shortTiles.end(), "Habs (Misc)") != shortTiles.end(),
			"a name learned on the full ring stays when the filter comes back");
	}
}

// Settings 2.0 navigation, Cancel, OK and search. The movie walks the same order: sidebar
// entries of the open tab, then that page's rows, then Cancel, then OK. OK queues only keys
// that differ. Enter on Cancel closes through the same revert path as the Cancel button.
// A changed AccentHex is queued even when empty, which removes the key. Cancel restores the
// open snapshot and queues nothing. Search is an in-memory scan of the row names and
// descriptions, and a slash is a character in that query.
// Purpose: the first category open uses a cached tab list when the live neighbor
//    still matches, and otherwise walks once with the list covered.
// Inputs: the shipbuilder tree. Outputs: failed checks. Dependencies: hsb_makers.h.
// Author: Moragar. Last modified: 2026-12-06.
static void CheckCategoryCache(const fs::path& root)
{
	std::string out;
	Expect(hsb::AcceptCategoryText("", out) && out.empty(), "an empty category cache is valid");
	Expect(hsb::AcceptCategoryText("T\tWeapons\nT\tEngines\nC\tMine\n", out) && out == "T\tWeapons\nT\tEngines\nC\tMine",
		"tabs and one custom category round-trip");
	Expect(!hsb::AcceptCategoryText("T\tWeapons\nX\tNope\n", out), "a bad category line is refused");
	Expect(hsb::AcceptCategoryText("T\t  Weapons \n", out) && out == "T\tWeapons", "a category name is trimmed");
	Expect(!hsb::AcceptCategoryText("T\t\n", out), "an empty category name is refused");
	Expect(hsb::CleanCategoryName("Weap\tons") == "Weapons", "a control in a category name is dropped");
	std::string many;
	for (int i = 0; i < 65; ++i) many += "T\tTab" + std::to_string(i) + "\n";
	Expect(!hsb::AcceptCategoryText(many, out), "more than 64 tabs is refused");
	many.clear();
	for (int i = 0; i < 64; ++i) many += "T\tTab" + std::to_string(i) + "\n";
	Expect(hsb::AcceptCategoryText(many, out), "64 tabs are accepted");
	std::string customs;
	for (int i = 0; i < 200; ++i) customs += "C\tMine" + std::to_string(i) + "\n";
	Expect(hsb::AcceptCategoryText(customs, out), "custom categories have no count cap");
	const std::string parent =
		"T\tGrav Drives\nT\tHabs\nT\tReactors\nT\tShields\nT\tStructural\nT\tWeapons\nT\tAntares Fulcrum Components\n"
		"T\tBallistic\nT\tEnergy\nT\tElectromagnetic\nT\tParticle\nT\tMissiles\nT\tBays\nT\tCARGO\nT\tCockpits\n"
		"T\tDockers\nT\tEngines\nT\tEquipment\nT\tFuel Tanks\nT\tGear\nC\tMine";
	const std::string weaponGroup = "T\tWeapons\nT\tBallistic\nT\tEnergy";
	Expect(hsb::PreferCategoryCache(weaponGroup, parent) == parent,
		"a longer walked ring replaces a shorter one");
	Expect(hsb::PreferCategoryCache("", weaponGroup) == weaponGroup,
		"an empty cache accepts the first walk");
	// The shorter walk keeps the stored tab ring. Custom lines come from the
	// new save, even when it has none, so a deleted category stays deleted.
	Expect(hsb::PreferCategoryCache(parent, weaponGroup) ==
		std::string(parent).substr(0, parent.rfind('\n')),
		"a three-name weapon group keeps the longer cached ring and drops stored custom lines");
	Expect(hsb::PreferCategoryCache(parent, weaponGroup + "\nC\tYard") ==
		std::string(parent).substr(0, parent.rfind('\n')) + "\nC\tYard",
		"a short walk keeps the stored tabs and takes the new custom category");
	Expect(hsb::SameCategory("Habs", "Habs [Deimos]") && hsb::SameCategory("Habs", "Habs (Misc)") &&
			hsb::SameCategory("Hab", "Habs") && hsb::SameCategory("Weapons", "Weapons (Laser)") &&
			hsb::SameCategory("Gear", "Landing Gear"),
		"a category pill matches a bracket, a parenthetical, a plural and Landing Gear");
	Expect(!hsb::SameCategory("Habs", "Weapons") && !hsb::SameCategory("", "Habs") && !hsb::SameCategory("Habs", ""),
		"Habs does not match Weapons, and an empty label matches nothing");
	// The pill keeps a row when its category or its open tab matches. An empty
	// category does not match, so a weapon row on the Weapons tab is hidden.
	auto listed = [](const std::string& category, const std::string& tab, const std::string& want) {
		return hsb::SameCategory(category, want) || hsb::SameCategory(tab, want);
	};
	Expect(!listed("", "Weapons", "Habs") && !listed("Weapons", "Weapons", "Habs") && !listed("Weapons (Laser)", "Ballistic", "Habs"),
		"a Habs pill hides a weapon row, including one whose category is empty");
	Expect(listed("Habs [Deimos]", "Weapons", "Habs") && listed("Habs (Misc)", "Weapons", "Habs") &&
			listed("", "Habs (Misc)", "Habs") && listed("Hab", "Ballistic", "Habs"),
		"a Habs pill keeps Habs [Deimos], Habs (Misc), a Habs tab, and the plural Hab");
	// The signed offset is exact, on one level. SameCategory still groups a
	// pill, and it is not how a tile is chosen.
	const std::vector<std::string> parentRing = {
		"Grav Drives", "Habs", "Reactors", "Shields", "Structural", "Weapons", "Antares Fulcrum Components",
		"Ballistic", "Energy", "Electromagnetic", "Particle", "Missiles", "Bays", "CARGO", "Cockpits",
		"Dockers", "Engines", "Equipment", "Fuel Tanks", "Gear"};
	const std::vector<std::string> groupRing = {"Weapons", "Ballistic", "Energy", "Electromagnetic", "Particle", "Missiles", "Equipment", "Structural"};
	auto apply = [](const std::vector<std::string>& ring, const std::string& from, int offset) {
		const int n = static_cast<int>(ring.size());
		int at = -1;
		for (int i = 0; i < n; ++i) {
			if (ring[static_cast<std::size_t>(i)] == from) { at = i; break; }
		}
		if (at < 0 || n == 0 || offset == 0) return from;
		const int i = (at + (offset % n) + n) % n;
		return ring[static_cast<std::size_t>(i)];
	};
	const auto wrapped = apply(groupRing, "Weapons", hsb::ExactCategoryOffset(parentRing, "Weapons", "Habs"));
	Expect(wrapped == "Particle" && wrapped != "Habs",
		"the parent offset from Weapons wraps onto Particle inside the weapon group");
	// The weapon group is the ring the game builds while a weapon is selected.
	// -1 from its Weapons wraps to its own Structural (the playtest).
	Expect(apply(groupRing, "Weapons", -1) == "Structural",
		"-1 from the group's Weapons wraps to the group's Structural");
	// A probe log's ring: iCategoryIndex is the position on the live ring, and it wraps.
	const std::vector<std::string> loggedRing = {"Equipment", "Structural", "Weapons", "Fuel Tanks (Booster)",
		"Reactors (Supplemental)", "Ballistic", "Energy", "Electromagnetic", "Particle", "Missiles"};
	Expect(apply(loggedRing, "Missiles", 1) == "Equipment" &&
			hsb::ExactCategoryOffset(loggedRing, "Weapons", "Ballistic") == 5 - 2,
		"the offset on the live ring is the difference of the reported indexes");
	// The group's -1 lands on the main list's Structural, whose next is Weapons.
	// The previous name says it is not the group's Structural.
	Expect(hsb::StillInWeaponGroup(groupRing, "Structural", "Weapons", "Equipment") &&
			!hsb::StillInWeaponGroup(groupRing, "Structural", "Weapons", "Shields") &&
			hsb::ActiveCategoryLevel("Structural", "Weapons", parentRing, groupRing, "child", "Shields") == "parent" &&
			hsb::ActiveCategoryLevel("Structural", "Weapons", parentRing, groupRing, "child", "Equipment") == "child" &&
			hsb::ActiveCategoryLevel("Weapons", "Ballistic", parentRing, groupRing, "parent", "Structural") == "child" &&
			hsb::ActiveCategoryLevel("Weapons", "Antares Fulcrum Components", parentRing, groupRing, "child", "Structural") == "parent",
		"Weapons, Equipment and Structural are told apart by their previous name, so Habs from Ballistic does not land on Weapons");
	Expect(hsb::ExactCategoryOffset(groupRing, "Ballistic", "Missiles") == 4 &&
			apply(groupRing, "Ballistic", hsb::ExactCategoryOffset(groupRing, "Ballistic", "Missiles")) == "Missiles" &&
			apply(groupRing, "Missiles", hsb::ExactCategoryOffset(groupRing, "Missiles", "Weapons")) == "Weapons",
		"weapon-group offsets are taken on the 8-name group");
	Expect(hsb::IsWeaponGroupOnly(groupRing) && !hsb::IsWeaponGroupOnly(parentRing),
		"the 8-name weapon group is not a complete category list");
	const std::vector<hsb::CategoryTile> rows = {
		{"grav", "Grav Drives", ""}, {"hab", "Habs", ""}, {"hab-deimos", "Habs [Deimos]", ""},
		{"hab-misc", "Habs (Misc)", ""}, {"reactors", "Reactors", ""}, {"shields", "Shields", ""},
		{"structural", "Structural", ""}, {"weapons", "Weapons", ""}, {"cockpits", "Cockpits", ""},
		{"ballistic", "Ballistic", ""}, {"energy", "Energy", ""}, {"em", "Electromagnetic", ""},
		{"particle", "Particle", ""}, {"missiles", "Missiles", ""}};
	const auto built = hsb::BuildCategoryLevels(rows);
	auto hasTile = [&](const std::string& id, const std::string& name) {
		for (const auto& tile : built.tiles) {
			if (tile.id == id && tile.name == name) return true;
		}
		return false;
	};
	Expect(hasTile("hab", "Habs") && hasTile("hab-deimos", "Habs [Deimos]") && hasTile("hab-misc", "Habs (Misc)") &&
			hasTile("shields", "Shields") && hasTile("cockpits", "Cockpits") && hasTile("ballistic", "Ballistic"),
		"a first open from Weapons already has the full set, with no walk");
	bool ballisticChild = false;
	for (const auto& tile : built.tiles) {
		if (tile.id == "ballistic" && tile.parent == "Weapons") ballisticChild = true;
	}
	Expect(ballisticChild && built.tiles.size() == rows.size(),
		"Ballistic is a child of Weapons, and each row keeps its own id");
	bool mainHasBallistic = false;
	for (const auto& name : built.parent) {
		if (name == "Ballistic") mainHasBallistic = true;
	}
	Expect(mainHasBallistic && !built.child.empty(),
		"the weapon types are on the main list too, and the weapon group order is still built");
	const auto banner = hsb::ScanBannerBox(1920, 1080, 1388, 37, 501, 180, 40);
	Expect(banner.y >= 0 && hsb::BannerInsideView(1920, 1080, 1388, 37, banner),
		"the scan card sits inside the view, under the category header");
	hsb::BannerBox clipped;
	clipped.x = 0;
	clipped.y = -(40 + 16) - 8;
	clipped.w = 420;
	clipped.h = 56;
	Expect(!hsb::BannerInsideView(1920, 1080, 1388, 37, clipped),
		"a card drawn above the parts panel is outside the view");

	const std::string browser = ReadFile(root / "actionscript" / "HsbBrowser.as");
	const std::string plugin = ReadFile(root / "src" / "probe.cpp");
	const std::string hub = ReadFile(root / "actionscript" / "HorizonShipBuilder.as");
	Expect(Has(FunctionBody(hub, "holdFor", "internal"), "if(this.settleOn) { this.settleStart = getTimer(); }"),
		"a hold while the settle is on restarts the cap window");
	Expect(Has(FunctionBody(browser, "holdJump"), "param2 == \"ring\"") &&
			Has(FunctionBody(browser, "holdJump"), "Couldn't open ") &&
			Has(FunctionBody(browser, "holdJump"), "is not offered for the selected part."),
		"the selection hint is only for a tab that is not on the live ring");
	Expect(Has(FunctionBody(browser, "noteRing"), "if(e != null && String(e.name) != param2) { return false; }") &&
			InOrder(FunctionBody(browser, "onParts", "internal"), {"if(!this.noteRing(this.catIndex,this.nativeName,this.tabCount,lockedHere))", "this.endLap(\"ring changed\");",
				"this.clearRing();", "this.lapWanted = true;"}),
		"an index reported under another name starts the ring table over and asks for a lap");
	Expect(Has(FunctionBody(browser, "seedCategories"), "this.hsb.callDll(\"cats\",\"\")") &&
			Has(FunctionBody(browser, "seedCategories"), "line.charAt(0) == \"C\"") &&
			!Has(FunctionBody(browser, "seedCategories"), "\"T\"") &&
			!Has(FunctionBody(browser, "seedCategories"), "walked"),
		"the saved category file gives only the player's own categories; the tabs come from the game");
	Expect(Has(FunctionBody(browser, "saveCategories"), "this.hsb.callDll(\"catsave\",lines)") &&
			!Has(FunctionBody(browser, "saveCategories"), "makers.json"),
		"the learned tabs are saved through the plugin, not into the shipped maker list");
	Expect(Has(FunctionBody(browser, "paintScanBanner"), "var line:String = this.lap != null && !this.sessionHold ? \"Scanning parts...\" : this.jumpHint;") &&
			!Has(browser, "Close and reopen the ship builder") &&
			Has(FunctionBody(browser, "paint", "internal"), "this.paintScanBanner(w,pad,y);") &&
			Has(FunctionBody(browser, "paintScanBanner"), "var y:Number = param3;") &&
			Has(FunctionBody(browser, "paintScanBanner"), "if(y < 0) { y = 0; }") &&
			!Has(FunctionBody(browser, "paintScanBanner"), "changeCategory(") &&
			!Has(FunctionBody(browser, "paintScanBanner"), "sendCategory(") &&
			Has(FunctionBody(browser, "paintList"), "if(this.lap != null) { return; }") &&
			!Has(FunctionBody(browser, "paintList"), "paintScan(") &&
			!Has(FunctionBody(browser, "paintGridTop"), "paintScanNote") &&
			!Has(FunctionBody(browser, "paintGridTop"), "scanLine()"),
		"the scan banner sits above the selector while the lap runs, draws only, and the list does not carry the sentence");
	Expect(Has(FunctionBody(browser, "onParts", "internal"), "this.seedCategories();") &&
			InOrder(FunctionBody(browser, "onParts", "internal"), {"var shownNow:Boolean = !this.paletteShown;", "if(shownNow)", "this.clearRing();", "this.lapWanted = !this.upgrade;",
				"if(this.restoreRing()) { this.lapWanted = false; }", "else if(this.startLap()) { this.inParts = false; this.invalidate(); return; }"}) &&
			Has(FunctionBody(browser, "restoreRing"), "this.ring = ring;") && !Has(FunctionBody(browser, "restoreRing"), "this.ring = this.savedRing.ring;") &&
			Has(FunctionBody(browser, "startLap"), "if(this.readOnly) { return false; }") &&
			Has(FunctionBody(browser, "applyIndex", "internal"), "param1 == \"F\"") &&
			!Has(FunctionBody(browser, "applyIndex", "internal"), "== \"C\"") &&
			Has(FunctionBody(browser, "beginJump"), "var idx:int = this.resolveIndex(param1,name,formId);") &&
			!Has(browser, "modelTiles") && !Has(browser, "weaponGroupOnly") && !Has(browser, "categoryOffset") && !Has(browser, "resolveTab(") &&
			!Has(browser, "startDiscovery") && !Has(browser, "startFallback") && !Has(browser, "parentNames") && !Has(browser, "childNames"),
		"the game's ring is the category model: a matching ring is reused, otherwise one lap is asked, and no recipe list, weapon group or name walk picks an offset");
	Expect(!Has(FunctionBody(hub, "paintCard"), "Scanning parts") && !Has(hub, "dismissScan") &&
			InOrder(FunctionBody(browser, "hidePalette"), {"this.endLap(\"hidden\");", "this.clearRing();", "this.clearJump();"}),
		"the module card does not carry the scan sentence, and a hidden palette ends the lap and empties the ring table");
	// The header's own hint line is gone (the Categories sub-panel says the keys on its
	// row and counts the unsorted parts beside the category's place); the ALL CATEGORIES
	// overlay keeps its hint and divider.
	Expect(!Has(FunctionBody(browser, "paintStripTop"), "Pick a category") && !Has(FunctionBody(browser, "paintCats"), "Pick a category") &&
			!Has(FunctionBody(browser, "paintFind"), "Pick a category") && CountOf(browser, "\"Pick a category") == 1 &&
			InOrder(FunctionBody(browser, "paintGridTiles"), {"Pick a category", " unsorted", "k.hline(g,param2,y,param1 - param2 * 2,HsbKit.EDGE,1);"}) &&
			!Has(FunctionBody(browser, "paintGridTop"), "this.findBox"),
		"the header has no category hint line; the All categories overlay keeps its hint, the unsorted line and the divider under them");
	Expect(!Has(FunctionBody(browser, "paintStripTop"), "scanLine()") &&
			Has(FunctionBody(browser, "goIndex"), "this.sendCategory(param1 - from);") &&
			CountOf(FunctionBody(browser, "goIndex"), "sendCategory(") == 1 &&
			Has(FunctionBody(browser, "holdJump"), "this.clearJump();") &&
			Has(FunctionBody(browser, "onParts", "internal"), "if(this.jumpBurst)") &&
			InOrder(FunctionBody(browser, "lapStep"), {"if(home && (this.sessionHold ? this.nativeName : this.tabName) == String(lap.startName))", "this.endLap(\"closed\");", "this.ringClosed = true;", "return false;"}) &&
			Has(FunctionBody(browser, "startLap"), "if(this.lap != null) { return true; }"),
		"a category click sends one offset, the difference of two reported indices, and the lap ends when the start tab comes back");
	Expect(Has(FunctionBody(browser, "rebuild"), "if(this.findListed())") &&
			Has(FunctionBody(browser, "findListed"), "this.findShown.length > 0 && this.findEverywhere() && this.findPool() > 0") &&
			Has(FunctionBody(browser, "findEverywhere"), "return this.findAll && !this.upgrade && !this.findInPills();") &&
			!Has(FunctionBody(browser, "onAct", "override internal"), "case \"scope\":") && !Has(browser, ",\"scope\")") &&
			Has(FunctionBody(browser, "onAct", "override internal"), "if(side > 0) { this.findAll = side == 2; }") &&
			!Has(FunctionBody(browser, "onAct", "override internal"), "this.findAll = true;") &&
			Has(FunctionBody(browser, "paintFindScope"), "var chosen:int = this.findInPills() ? 0 : (withPills ? 1 : 0) + (this.findAll ? 1 : 0);") &&
			Has(FunctionBody(browser, "findMissText", "internal"), "this.findEverywhere() && this.findPool() > 0"),
		"Find searches every category or only the open one, and the choice is shown");
	Expect(Has(FunctionBody(browser, "buildGridTiles"), "\"custom\":true") &&
			Has(FunctionBody(browser, "buildGridTiles"), "while(c < this.customNames.length)") &&
			!Has(FunctionBody(browser, "buildGridTiles"), "out.length < 64") &&
			!Has(FunctionBody(browser, "addCustom", "internal"), ">= 24") &&
			Has(FunctionBody(browser, "gridTiles", "internal"), "if(this.tileCache != null && this.tileKey == key) { return this.tileCache; }") &&
			!Has(FunctionBody(browser, "addCustom", "internal"), "startDiscovery") &&
			!Has(FunctionBody(browser, "addCustom", "internal"), "changeCategory") &&
			!Has(FunctionBody(browser, "saveAssign", "internal"), "startDiscovery") &&
			!Has(FunctionBody(browser, "saveAssign", "internal"), "changeCategory") &&
			Has(FunctionBody(browser, "addCustom", "internal"), "this.saveCategories();") &&
			Has(FunctionBody(browser, "askDeleteCategory"), "HsbDialog.confirm(") &&
			Has(FunctionBody(browser, "onAct", "override internal"), "case \"newcat\":") &&
			!Has(ReadFile(root / "actionscript" / "HsbSettings.as"), "kind:\"newcat\"") &&
			!Has(FunctionBody(browser, "saveCategories"), "makers.json"),
		"a custom category is stored in the user file and shown as a Horizon grouping, and Settings has no New category row");
	Expect(Has(ReadFile(root / "actionscript" / "HsbAssign.as"), "openCategoryMenu") &&
			Has(ReadFile(root / "actionscript" / "HsbAssign.as"), "categoryChoices") &&
			Has(ReadFile(root / "actionscript" / "HsbBulk.as"), "openCategoryMenu") &&
			Has(ReadFile(root / "actionscript" / "HsbAssign.as"), "Move to category") &&
			Has(ReadFile(root / "actionscript" / "HsbBulk.as"), "Move to category"),
		"Move to category opens a menu of game tabs and custom categories and saves");
	const std::string dialog = ReadFile(root / "actionscript" / "HsbDialog.as");
	Expect(!Has(FunctionBody(ReadFile(root / "actionscript" / "HsbAssign.as"), "openCategoryMenu"), "items.length < 24") &&
			!Has(FunctionBody(ReadFile(root / "actionscript" / "HsbBulk.as"), "openCategoryMenu"), "items.length < 24") &&
			!Has(FunctionBody(ReadFile(root / "actionscript" / "HsbAssign.as"), "categories"), "out.length < 80") &&
			Has(FunctionBody(ReadFile(root / "actionscript" / "HsbAssign.as"), "menuRows", "internal static"), "CUSTOM CATEGORIES") &&
			Has(FunctionBody(dialog, "paintMenu"), "this.menuAt") &&
			Has(FunctionBody(dialog, "onWheel", "override internal"), "this.menuAt"),
		"the category menu pages every game tab and custom category");
	Expect(Has(FunctionBody(ReadFile(root / "actionscript" / "HsbAssign.as"), "clearPart"), "this.hsb.browser.assignLines(this.row,\"\",\"\",\"\",\"\",\"R\")") &&
			Has(FunctionBody(browser, "saveAssign", "internal"), "flags.indexOf(\"R\")") &&
			Has(plugin, "ClearUserOverride") &&
			Has(plugin, "g_makerBase"),
		"reset drops the user override for maker, type, subtype and category");
	Expect(Has(FunctionBody(browser, "statChoices", "internal"), "id != \"category\""),
		"Category is a pill rule once, not also a stat");
	const std::string pills = ReadFile(root / "actionscript" / "HsbPillModel.as");
	Expect(Has(FunctionBody(pills, "ruleState", "internal static"), "HsbBrowser.sameCategory(catText, wantCat)") &&
			Has(FunctionBody(pills, "ruleState", "internal static"), "HsbBrowser.sameCategory(tabText, wantCat)") &&
			Has(FunctionBody(pills, "ruleState", "internal static"), "return \"fail\";") &&
			Has(FunctionBody(browser, "sameCategory", "internal static"), "HsbBrowser.baseCategory(param1)") &&
			Has(FunctionBody(browser, "sameCategory", "internal static"), "if(a.length == 0 || b.length == 0) { return false; }") &&
			Has(FunctionBody(browser, "assignMakers"), "r.tab = this.tabName;"),
		"a Habs pill matches Habs [Deimos] and the open tab, and does not keep a weapon row");
	Expect(Has(FunctionBody(dialog, "askNow", "private static"), "d.anchorX = -1;") &&
			Has(FunctionBody(dialog, "askNow", "private static"), "param2.beginText(d);") &&
			Has(FunctionBody(dialog, "paintPrompt"), "\"OK\"") &&
			Has(FunctionBody(dialog, "paintPrompt"), "\"Cancel\"") &&
			Has(FunctionBody(dialog, "paintPrompt"), "k.put(field,before + \"|\" + after);") &&
			Has(FunctionBody(dialog, "onKey", "override internal"), "this.answer(\"ok\")") &&
			Has(FunctionBody(dialog, "onKey", "override internal"), "this.answer(\"cancel\")") &&
			Has(FunctionBody(browser, "onAct", "override internal"), "this.promptCategory();") &&
			!Has(ReadFile(root / "actionscript" / "HsbSettings.as"), "browser.promptCategory()"),
		"New category opens a centered dialog with a caret, OK and Cancel, from the category grid and not from Settings");
	Expect(Has(CppBody(plugin, "std::string QueueCats("), "PreferCategoryCache"),
		"a shorter nested walk cannot replace the stored category cache");
	Expect(Has(ReadFile(root / "actionscript" / "HsbAssign.as"), "openFieldMenu") &&
			Has(ReadFile(root / "actionscript" / "HsbAssign.as"), "clearPart") &&
			Has(ReadFile(root / "actionscript" / "HsbAssign.as"), "\"MAKER\"") &&
			Has(ReadFile(root / "actionscript" / "HsbAssign.as"), "\"TYPE\"") &&
			Has(ReadFile(root / "actionscript" / "HsbAssign.as"), "\"$HSB Tag\",\"Tag\""),
		"Assign edits maker and type from menus, the tag as text, and Clear resets the part");
	Expect(Has(FunctionBody(hub, "openSettingsNow"), "s.anchorX = -1;") &&
			Has(FunctionBody(hub, "openSettingsNow"), "s.anchorY = -1;") &&
			Has(FunctionBody(hub, "placePops"), "if(p.anchorX < 0)"),
		"the settings window is centered on the screen");
	Expect(Has(FunctionBody(ReadFile(root / "actionscript" / "HsbSettings.as"), "paintHead"), "k.text(16,HsbKit.TEXT,true,2.4)") &&
			Has(FunctionBody(ReadFile(root / "actionscript" / "HsbSettings.as"), "paintHead"), "k.text(11,HsbKit.LABEL,true,2)") &&
			Has(FunctionBody(ReadFile(root / "actionscript" / "HsbSettings.as"), "paintTabs"), "k.text(12,sel ? k.accent : HsbKit.MUTED,true,1.6)") &&
			Has(FunctionBody(ReadFile(root / "actionscript" / "HsbSettings.as"), "paintRowText"), "k.text(11,HsbKit.MUTED,false,0.1)") &&
			Has(ReadFile(root / "actionscript" / "HsbKit.as"), "var floor:Number = this.lrg ? 15 : 13;") &&
			Has(ReadFile(root / "actionscript" / "HsbKit.as"), "if(this.flat) { floor = 13; }") &&
			InOrder(FunctionBody(ReadFile(root / "actionscript" / "HsbSettings.as"), "paint", "internal"), {"this.kit.flat = true;", "this.paintAll();", "this.kit.flat = false;"}),
		"settings text uses the main Settings 2.0 sizes at 13 px in both movies, and nothing draws under 13");
	Expect(Has(FunctionBody(ReadFile(root / "actionscript" / "HsbSettings.as"), "paintSide"), "if(on && this.selKind == \"side\")") &&
			Has(FunctionBody(ReadFile(root / "actionscript" / "HsbSettings.as"), "paintSide"), "k.text(10,HsbKit.MUTED,true,1.4)") &&
			Has(FunctionBody(ReadFile(root / "actionscript" / "HsbSettings.as"), "paintRowText"), "var top:Number = String(param1.kind) == \"slider\" ? param3 + 8 : Math.round(param3 + (rh - block) / 2) - 2;") &&
			// The (i) is the kit's vector icon, not a letter in a ring: no font metric places it.
			Has(FunctionBody(ReadFile(root / "actionscript" / "HsbSettings.as"), "paintRowText"), "this.infoMark(ix,iy);") &&
			!Has(FunctionBody(ReadFile(root / "actionscript" / "HsbSettings.as"), "paintRowText"), "k.put(mark,\"i\")") &&
			Has(FunctionBody(ReadFile(root / "actionscript" / "HsbSettings.as"), "infoMark"), "this.kit.icon(this.gfx,\"info\",param1 - inset,param2 - inset,INFO_ICON,this.kit.accent,1);") &&
			Has(FunctionBody(ReadFile(root / "actionscript" / "HsbSettings.as"), "paintDrop"), "var w:Number = 148;"),
		"one selected sidebar row, row text centered on its control, and one control column");
	Expect(Has(ReadFile(root / "actionscript" / "HsbPillModel.as"), "\"category\"") &&
			Has(ReadFile(root / "actionscript" / "HsbPillEditor.as"), "[\"category\",\"Category\"]") &&
			Has(FunctionBody(browser, "availableColumns", "internal"), "\"category\"") &&
			Has(FunctionBody(browser, "columnLabel", "internal"), "\"category\":\"Category\"") &&
			Has(FunctionBody(browser, "cellValue", "internal"), "param2 == \"category\""),
		"Category is a column and a pill rule");
	hsb::Setting widthDefault;
	Expect(hsb::CheckSetting("Layout", "BrowserWidth", "0", widthDefault) && widthDefault.isDefault, "a default parts width is not stored");
	hsb::Setting wide;
	Expect(hsb::CheckSetting("Layout", "BrowserWidth", "640", wide) && !wide.isDefault && wide.value == "640", "a parts width in range is kept");
	Expect(hsb::CheckSetting("Layout", "BrowserWidth", "550", wide) && wide.value == "550" && hsb::CheckSetting("Layout", "BrowserWidth", "980", wide) && wide.value == "980",
		"the built-in width and the widest parts window are kept");
	Expect(!hsb::CheckSetting("Layout", "BrowserWidth", "549", wide) && !hsb::CheckSetting("Layout", "BrowserWidth", "501", wide) && !hsb::CheckSetting("Layout", "BrowserWidth", "981", wide),
		"a parts width outside the default-to-wide range is refused, the old 501 included");
	hsb::Setting tall;
	Expect(hsb::CheckSetting("Layout", "BrowserHeight", "0", tall) && tall.isDefault && tall.key == "BrowserHeight", "a default parts height is not stored");
	Expect(hsb::CheckSetting("Layout", "browserheight", "926", tall) && !tall.isDefault && tall.value == "926" && tall.key == "BrowserHeight" &&
			hsb::CheckSetting("Layout", "BrowserHeight", "846", tall) && tall.value == "846" && hsb::CheckSetting("Layout", "BrowserHeight", "2000", tall) && tall.value == "2000",
		"a parts height from the built-in 846 to 2000 (Fill) is kept");
	Expect(!hsb::CheckSetting("Layout", "BrowserHeight", "845", tall) && !hsb::CheckSetting("Layout", "BrowserHeight", "2001", tall) && !hsb::CheckSetting("Layout", "BrowserHeight", "-1", tall) &&
			!hsb::CheckSetting("Layout", "BrowserHeight", "tall", tall) && !hsb::CheckSetting("Layout", "BrowserHeight", "", tall) && !hsb::CheckSetting("Layout", "BrowserHeight", "900px", tall),
		"a parts height outside the range, or one that is not a number, is refused");
	{
		const std::string st = ReadFile(root / "actionscript" / "HsbSettings.as");
		Expect(Has(st, "PARTS WINDOW HEIGHT") &&
				Has(FunctionBody(st, "commit"), "if(int(b.browserh) != h.browserHeight) { h.setSetting(\"Layout\",\"BrowserHeight\",h.browserHeight > 0 ? String(h.browserHeight) : \"0\"); }") &&
				Has(FunctionBody(st, "revert"), "h.browserHeight = int(b.browserh);") &&
				Has(FunctionBody(st, "resetAll"), "[\"Layout\",\"BrowserHeight\",\"0\"]") &&
				Has(FunctionBody(st, "setDrop"), "h.browserHeight = int(param2) <= HsbBrowser.BUILT_H ? 0 : HorizonShipBuilder.clampInt(int(param2),HsbBrowser.BUILT_H,HsbBrowser.MAX_H);") &&
				InOrder(FunctionBody(st, "dropOptions"), {"var room:Number = this.hsb.browser != null ? this.hsb.browser.heightRoom() : 0;", "while(tall < room && tall < HsbBrowser.MAX_H)", "\"value\":HsbBrowser.MAX_H});"}),
			"PARTS WINDOW HEIGHT is saved on OK, put back on Cancel, reset with the rest, and offers only heights the view has room for, then Fill");
	}
	// One built-in width, 550 (615 in the large-text movie), read from one place by the
	// browser, the hub and Settings, and the same number as the plugin's lower bound.
	Expect(hsb::kBrowserWidthMin == 550 && hsb::kBrowserWidthMax == 980 &&
			Has(browser, "internal static const BUILT_W:int = 550;") && Has(browser, "internal static const BUILT_W_LRG:int = 615;") && Has(browser, "internal static const MAX_W:int = 980;") &&
			Has(FunctionBody(browser, "builtWidth", "internal static"), "return param1 ? BUILT_W_LRG : BUILT_W;") &&
			Has(FunctionBody(browser, "paint", "internal"), "var w:Number = this.clampWidth(builtWidth(k.lrg,cmp));") &&
			!Has(browser, "k.lrg ? 560 : 501") && !Has(ReadFile(root / "actionscript" / "HsbSettings.as"), "? 560 : 501") &&
			Has(ReadFile(root / "actionscript" / "HorizonShipBuilder.as"), "case \"browserw\": this.browserWidth = int(v) == 0 ? 0 : clampInt(int(v),HsbBrowser.BUILT_W,HsbBrowser.MAX_W); break;") &&
			Has(FunctionBody(ReadFile(root / "actionscript" / "HorizonShipBuilder.as"), "place", "internal"), "var slot:Number = HsbBrowser.builtWidth(this.kit.lrg,this.isCompact(\"Browser\")) * sc;") &&
			InOrder(FunctionBody(ReadFile(root / "actionscript" / "HsbSettings.as"), "setDrop"), {"var built:int = HsbBrowser.builtWidth(this.kit.lrg);",
				"h.browserWidth = int(param2) <= built ? 0 : HorizonShipBuilder.clampInt(int(param2),built,HsbBrowser.MAX_W);"}),
		"the parts window's built-in width is 550 (615 large), from one function, and the plugin's range starts there");
	Expect(Has(FunctionBody(browser, "clampWidth"), "if(w > maxW) { w = maxW; }") &&
			InOrder(FunctionBody(ReadFile(root / "actionscript" / "HsbSettings.as"), "dropOptions"), {"var built:int = HsbBrowser.builtWidth(this.kit.lrg);", "while(built + add * 80 <= HsbBrowser.MAX_W)"}) &&
			Has(ReadFile(root / "actionscript" / "HsbSettings.as"), "PARTS WINDOW WIDTH") &&
			!Has(FunctionBody(browser, "paint"), "\"resize\"") &&
			!Has(browser, "settingsHeld"),
		"parts window width is a setting, in steps, from the current width, and clamped to the screen");
	const auto jobA = plugin.find("JOBTICK-BEGIN");
	const auto jobB = plugin.find("JOBTICK-END");
	Expect(jobA != std::string::npos && jobB != std::string::npos && Has(plugin.substr(jobA, jobB - jobA), "FlushCats()"),
		"the category cache is written on the job tick");
	Expect(Has(plugin, "g_catPath = dir + L\"categories_user.txt\";") && Has(plugin, "kind == \"cats\"") && Has(plugin, "kind == \"catsave\"") &&
			!Has(CppBody(plugin, "void FlushCats("), "makers.json"),
		"the category file is a sibling of the user maker file");
	// The open tab is already in the cache, so this open does not walk. A missing tab
	// still walks, and that walk stops at 64. The live neighbor is not the test.
	struct Cache
	{
		bool walked = false;
		int steps = 0;
		bool begin(bool tabInCache)
		{
			if (tabInCache) { walked = true; return false; }
			return true;
		}
		bool step()
		{
			if (!walked && steps < 64) { ++steps; return true; }
			walked = true;
			return false;
		}
	};
	Cache hit;
	Expect(!hit.begin(true) && hit.walked && hit.steps == 0, "an open tab that is already cached does not walk");
	Cache nested;
	Expect(!nested.begin(true) && nested.steps == 0, "a nested weapon neighbor does not walk when Weapons is cached");
	Cache miss;
	Expect(miss.begin(false) && !miss.walked, "a tab missing from the cache still walks");
	int spins = 0;
	while (miss.step() && spins < 80) ++spins;
	Expect(miss.walked && miss.steps == 64 && spins == 64, "a scan stops at 64 steps");
}

static void CheckSettingsNav(const fs::path& root)
{
	struct Row {
		int tab;
		int page;
		const char* name;
		const char* desc;
	};
	const Row rows[] = {
		{0, 0, "POWER", "The power pips card starts open."},
		{0, 0, "SELECTED MODULE", "The card for the part under the cursor starts open."},
		{0, 0, "CREDITS", "The credits card starts open."},
		{0, 0, "STATS", "The stats bar starts open."},
		{0, 0, "HINTS", "The hints card starts open."},
		{0, 0, "PARTS WINDOW LAYOUT", "Global follows the Compact toggle at the top. Normal or Compact overrides it."},
		{0, 0, "PARTS WINDOW WIDTH", "How wide the parts window is. Default is the built-in width."},
		{0, 0, "PARTS WINDOW HEIGHT", "How tall the parts window is. Fill ends it just above the prompt bar."},
		{0, 0, "CATEGORIES", "The Categories part of the parts window is open."},
		{0, 0, "SEARCH", "The Search part of the parts window is open."},
		{0, 0, "PILLS", "The Pills part of the parts window is open."},
		{0, 1, "SCREEN MARGIN", "Space between the panels and the screen edge."},
		{0, 1, "UI SCALE", "Size of every builder panel. Default 1.0."},
		{0, 1, "REMEMBER MY LAYOUT", "Keeps panel positions for the next visit."},
		{1, 0, "ACCENT", "Buttons, the open tab, and highlights."},
		{1, 0, "FOLLOW HORIZON HUD ACCENT", "Uses the main mod's accent when that menu is loaded."},
		{1, 0, "CUSTOM HEX", "Six digits. Enter applies it."},
		{1, 1, "CARD OPACITY", "How solid the builder cards are. Default 1."},
		{1, 1, "MATCH HORIZON UI FONT", "Uses Horizon UI's current font when that menu is installed."},
		{1, 1, "FONT", "Ship Builder's own font. Used when Match is off, or when Horizon UI is not installed."},
		{2, 0, "DENSITY", "Compact or Detailed rows in the parts list."},
		{2, 0, "GROUP BY", "Type, then maker. Also Maker, Type, Tag, or Off."},
		{2, 1, "PER-TAB SETS ARE EDITED IN THE BUILDER.", "The open category's columns are listed in the builder."},
		{3, 0, "HIDE ALL", "Folds every panel to its tab."},
		{3, 0, "FIND", "Opens Find in the parts browser."},
		{3, 1, "WARN IF ANOTHER SHIP BUILDER MOD IS FOUND", "A notice when another builder mod is also loaded."},
		{3, 2, "HORIZON SHIP BUILDER", "Version 0.2.0.0"},
		{3, 2, "MAKERS: PART CARDS, THEN PART NAMES", "Sizes: part names. Core: not found"},
		{3, 2, "RESET ALL SETTINGS", "Accent, layout, panels, keys and column sets go back to the defaults."},
	};
	const int rowN = int(sizeof(rows) / sizeof(rows[0]));
	auto pagesOn = [](int tab) {
		const int n[] = {2, 2, 2, 3};
		return n[tab];
	};
	auto rowsOn = [&](int tab, int page) {
		int n = 0;
		for (const Row& row : rows)
			if (row.tab == tab && row.page == page) ++n;
		return n;
	};
	enum Kind { Side, RowKind, Cancel, Ok };
	struct Slot {
		Kind k;
		int i;
	};
	struct Nav {
		int tab = 0;
		int page = 0;
		Kind kind = RowKind;
		int at = 0;
		int margin = 34;
		double opacity = 1;
		std::string group = "both";
		bool power = true;
		bool remember = true;
		int snapMargin = 34;
		double snapOpacity = 1;
		std::string snapGroup = "both";
		bool snapPower = true;
		bool snapRemember = true;
		bool saved = false;
		bool closed = false;
		std::vector<std::string> keys;
	};
	auto slotsOf = [&](const Nav& nav) {
		std::vector<Slot> out;
		const int sides = pagesOn(nav.tab);
		for (int i = 0; i < sides; ++i) out.push_back({Side, i});
		const int n = rowsOn(nav.tab, nav.page);
		for (int i = 0; i < n; ++i) out.push_back({RowKind, i});
		out.push_back({Cancel, 0});
		out.push_back({Ok, 0});
		return out;
	};
	auto indexOf = [](const std::vector<Slot>& slots, const Nav& nav) {
		for (int i = 0; i < int(slots.size()); ++i)
			if (slots[i].k == nav.kind && slots[i].i == nav.at) return i;
		return 0;
	};
	auto move = [&](Nav& nav, int dir) {
		const std::vector<Slot> slots = slotsOf(nav);
		int at = indexOf(slots, nav);
		at = (at + dir + int(slots.size())) % int(slots.size());
		nav.kind = slots[at].k;
		nav.at = slots[at].i;
		if (nav.kind == Side) nav.page = nav.at;
	};
	auto showTab = [&](Nav& nav, int next) {
		next = ((next % 4) + 4) % 4;
		if (next == nav.tab) return;
		nav.tab = next;
		nav.page = 0;
		nav.kind = RowKind;
		nav.at = 0;
	};
	auto cycle = [](std::string mode, int dir) {
		const char* order[] = {"off", "maker", "type", "both"};
		int at = 0;
		for (int i = 0; i < 4; ++i)
			if (mode == order[i]) at = i;
		int n = at + dir;
		while (n < 0) n += 4;
		while (n >= 4) n -= 4;
		return std::string(order[n]);
	};
	auto commit = [](Nav& nav) {
		nav.keys.clear();
		if (nav.margin != nav.snapMargin) nav.keys.push_back("Layout.ScreenMargin");
		if (nav.opacity != nav.snapOpacity) nav.keys.push_back("Style.CardOpacity");
		if (nav.group != nav.snapGroup) nav.keys.push_back("Layout.GroupByMaker");
		if (nav.power != nav.snapPower) nav.keys.push_back("Panels.Power");
		if (nav.remember != nav.snapRemember) nav.keys.push_back("Layout.RememberLayout");
		nav.saved = true;
		nav.snapMargin = nav.margin;
		nav.snapOpacity = nav.opacity;
		nav.snapGroup = nav.group;
		nav.snapPower = nav.power;
		nav.snapRemember = nav.remember;
	};
	auto cancel = [](Nav& nav) {
		nav.margin = nav.snapMargin;
		nav.opacity = nav.snapOpacity;
		nav.group = nav.snapGroup;
		nav.power = nav.snapPower;
		nav.remember = nav.snapRemember;
		nav.saved = false;
		nav.keys.clear();
	};
	auto lower = [](std::string s) {
		for (char& c : s) c = char(std::tolower(static_cast<unsigned char>(c)));
		return s;
	};
	auto search = [&](const std::string& query) {
		const std::string q = lower(query);
		if (q.empty()) return -1;
		for (int i = 0; i < rowN; ++i) {
			if (lower(rows[i].name).find(q) != std::string::npos || lower(rows[i].desc).find(q) != std::string::npos) return i;
		}
		return -1;
	};

	Nav nav;
	move(nav, 1);
	Expect(nav.kind == RowKind && nav.at == 1 && nav.page == 0, "down moves from the first row to the next row");
	for (int i = 0; i < 10; ++i) move(nav, 1);
	Expect(nav.kind == Cancel, "down past the last row lands on Cancel");
	move(nav, 1);
	Expect(nav.kind == Ok, "down from Cancel lands on OK");
	move(nav, 1);
	Expect(nav.kind == Side && nav.at == 0 && nav.page == 0, "down from OK wraps to the first sidebar entry");
	move(nav, -1);
	Expect(nav.kind == Ok, "up from the first sidebar entry wraps to OK");

	auto changeSide = [&](Nav& who, int dir) {
		if (who.kind != Side) return;
		const int n = pagesOn(who.tab);
		who.at = (who.at + dir + n) % n;
		who.page = who.at;
	};
	Nav side;
	move(side, -1);
	Expect(side.kind == Side && side.at == 1 && side.page == 1, "up from the first row enters the last sidebar entry and opens that page");
	move(side, 1);
	Expect(side.kind == RowKind && side.at == 0 && side.page == 1, "down from a sidebar entry enters that page's first row");
	side.kind = Side;
	side.at = 0;
	side.page = 0;
	changeSide(side, 1);
	Expect(side.page == 1 && side.at == 1, "right on the sidebar opens the next page");
	changeSide(side, -1);
	Expect(side.page == 0 && side.at == 0, "left on the sidebar opens the previous page");
	changeSide(side, -1);
	Expect(side.page == 1, "the sidebar wraps from the first page to the last");
	Expect(pagesOn(0) == 2 && pagesOn(1) == 2 && pagesOn(2) == 2 && pagesOn(3) == 3, "each tab keeps its own pages");

	Nav tabs;
	showTab(tabs, 1);
	Expect(tabs.tab == 1 && tabs.page == 0 && tabs.kind == RowKind && tabs.at == 0, "the next tab opens its first row");
	showTab(tabs, tabs.tab);
	Expect(tabs.tab == 1, "the same tab does not reset the page");
	showTab(tabs, 6);
	Expect(tabs.tab == 2, "a tab index wraps");
	showTab(tabs, -1);
	Expect(tabs.tab == 3, "a negative tab index wraps to the last tab");

	Nav edit;
	edit.page = 2;
	edit.kind = RowKind;
	edit.at = 0;
	edit.margin = 34 + 2;
	Expect(edit.margin == 36, "right on screen margin steps by 2");
	edit.margin = 0;
	edit.margin = std::max(0, edit.margin - 2);
	Expect(edit.margin == 0, "screen margin stops at 0");
	edit.margin = 120;
	edit.margin = std::min(120, edit.margin + 2);
	Expect(edit.margin == 120, "screen margin stops at 120");
	Expect(cycle("both", 1) == "off" && cycle("both", -1) == "type" && cycle("off", -1) == "both",
		"group by cycles Off, Maker, Type, Type then maker");
	edit.group = cycle(edit.group, 1);
	edit.opacity = 0.95;
	edit.power = false;
	cancel(edit);
	Expect(!edit.saved && edit.keys.empty() && edit.margin == 34 && edit.opacity == 1 && edit.group == "both" && edit.power,
		"Cancel puts back the open snapshot and queues no setting");
	edit.margin = 36;
	edit.opacity = 0.95;
	commit(edit);
	Expect(edit.saved && edit.keys.size() == 2 && edit.keys[0] == "Layout.ScreenMargin" && edit.keys[1] == "Style.CardOpacity",
		"OK queues only the settings that changed");
	edit.power = false;
	commit(edit);
	Expect(edit.keys.size() == 1 && edit.keys[0] == "Panels.Power", "a second OK queues only the new difference");
	Nav same;
	commit(same);
	Expect(same.saved && same.keys.empty(), "OK with no difference queues nothing, so the ini file is not rewritten");

	Expect(search("power") == 0 && rows[search("POWER")].name == std::string("POWER"), "search finds POWER and ignores case");
	Expect(search("") == -1 && search("zzzz") == -1, "an empty or unknown search finds nothing");
	Expect(search("hex") >= 0 && rows[search("hex")].name == std::string("CUSTOM HEX"), "search matches a description or a name");
	Expect(search("margin") >= 0 && rows[search("margin")].tab == 0 && rows[search("margin")].page == 1, "search can land on another page");
	Expect(search("maker") >= 0 && rows[search("maker")].name == std::string("GROUP BY"), "the first matching row wins");

	auto accept = [&](Nav& who) {
		if (who.kind == Cancel) {
			cancel(who);
			who.closed = true;
			return;
		}
		if (who.kind == Ok) {
			commit(who);
			who.closed = true;
		}
	};
	Nav cancelFocus;
	for (int i = 0; i < 20 && cancelFocus.kind != Cancel; ++i) move(cancelFocus, 1);
	cancelFocus.margin = 40;
	cancelFocus.opacity = 0.8;
	accept(cancelFocus);
	Expect(cancelFocus.kind == Cancel && cancelFocus.closed && !cancelFocus.saved && cancelFocus.keys.empty() &&
			cancelFocus.margin == 34 && cancelFocus.opacity == 1,
		"Enter on Cancel closes with revert and queues nothing");

	struct Accent {
		int accent = 13;
		std::string hex = "A1B2C3";
		bool follow = false;
		int snapAccent = 13;
		std::string snapHex = "A1B2C3";
		bool snapFollow = false;
		std::vector<std::string> lines;
	};
	auto commitAccent = [](Accent& a) {
		a.lines.clear();
		if (a.hex != a.snapHex) a.lines.push_back("Style.AccentHex=" + a.hex);
		if (a.follow != a.snapFollow || a.accent != a.snapAccent)
			a.lines.push_back(std::string("Style.AccentColor=") + (a.follow ? "-1" : std::to_string(a.accent)));
	};
	Accent resetHex;
	resetHex.accent = 9;
	resetHex.hex = "";
	commitAccent(resetHex);
	Expect(resetHex.lines.size() == 2 && resetHex.lines[0] == "Style.AccentHex=" && resetHex.lines[1] == "Style.AccentColor=9",
		"Reset then OK writes the empty hex and the default accent");
	Accent hexOnly;
	hexOnly.hex = "00FF00";
	commitAccent(hexOnly);
	Expect(hexOnly.lines.size() == 1 && hexOnly.lines[0] == "Style.AccentHex=00FF00", "a new custom hex is written without rewriting the accent");
	Accent sameHex;
	commitAccent(sameHex);
	Expect(sameHex.lines.empty(), "an unchanged hex queues nothing");
	hsb::Setting cleared;
	Expect(hsb::CheckSetting("Style", "AccentHex", "", cleared) && cleared.isDefault && cleared.value.empty(), "an empty AccentHex is the default");
	Expect(hsb::MergeSettings("[Style]\nAccentColor=13\nAccentHex=A1B2C3\n", {cleared}) == "[Style]\nAccentColor=13\n",
		"an empty AccentHex removes the key");

	auto typeFind = [](std::string& text, int ch) {
		if (ch < 32 || ch > 126 || text.size() >= 24) return false;
		text.push_back(static_cast<char>(ch));
		return true;
	};
	std::string query;
	Expect(typeFind(query, '/') && query == "/", "a slash typed while search is open stays in the query");
	for (int i = 0; i < 23; ++i) Expect(typeFind(query, '/'), "search keeps accepting slash up to the length cap");
	Expect(query.size() == 24 && query.find_first_not_of('/') == std::string::npos && !typeFind(query, 'a'),
		"search stops at 24 characters, slash included");

	const std::string settings = ReadFile(root / "actionscript" / "HsbSettings.as");
	const std::string input = ReadFile(root / "src" / "hsb_input.h");
	Expect(!settings.empty() && !input.empty(), "settings navigation sources read");
	{
		// The COMPACT switch in the Settings header is this setting: it steps the
		// DENSITY row, whose only effect is the parts list's row height. The category
		// grid and the Flight Check list have one row height, so it shows nothing there.
		const std::string& st = settings;
		const std::string br = ReadFile(root / "actionscript" / "HsbBrowser.as");
		Expect(InOrder(FunctionBody(st, "paintHead"), {"this.tr(\"compact\")", "this.switchAt(cx + cw - 8,26,this.hsb.compact == true,true);", "this.hit(cx,11,cw,30,\"compact\");"}) &&
				Has(FunctionBody(st, "onAct", "override internal"), "case \"compact\": this.flip(\"compact\"); break;") &&
				Has(FunctionBody(st, "flip"), "h.compact = !h.compact;") &&
				Has(FunctionBody(st, "commit"), "h.setSetting(\"Style\",\"Compact\",h.compact ? \"1\" : \"0\");") &&
				Has(st, "\"en\":") && Has(st, "\"de\":") && Has(st, "\"fr\":") && Has(st, "\"it\":") && Has(st, "\"es\":") &&
				Has(st, "\"es-mx\":") && Has(st, "\"ja\":") && Has(st, "\"pl\":") && Has(st, "\"pt-br\":") && Has(st, "\"zh-cn\":"),
			"the Settings header's COMPACT switch is the global Compact mode toggle (Style/Compact) with 10-language localization");
	}
	{
		// Bulk Assign entry lives in the Settings top bar beside COMPACT (reachable on
		// every tab), and the old ASSIGN PARTS ON THIS TAB row is removed from PARTS > LIST.
		const std::string& st = settings;
		const std::string bk = ReadFile(root / "actionscript" / "HsbBulk.as");
		Expect(InOrder(FunctionBody(st, "paintHead"), {"this.tr(\"bulkAssign\")", "this.hit(bx,11,bw,30,\"assignparts\");"}) &&
				Has(FunctionBody(st, "onAct", "override internal"), "case \"assignparts\":") &&
				!Has(st, "ASSIGN PARTS ON THIS TAB") &&
				Has(bk, "\"en\":") && Has(bk, "\"de\":") && Has(bk, "\"fr\":") && Has(bk, "\"it\":") && Has(bk, "\"es\":") &&
				Has(bk, "\"es-mx\":") && Has(bk, "\"ja\":") && Has(bk, "\"pl\":") && Has(bk, "\"pt-br\":") && Has(bk, "\"zh-cn\":") &&
				Has(bk, "openTabMenu") && Has(bk, "openMakerMenu") && Has(bk, "openTypeMenu") && Has(bk, "openTagMenu") && Has(bk, "openCategoryMenu") &&
				!Has(bk, "ENTER_FRAME") && !Has(bk, "Timer") && !Has(bk, "wipe("),
			"Bulk Assign opens from the Settings top bar with 10-language UI, pooled rows, all four Assign dropdowns, and no per-frame work");
	}
	{
		// Settings, PANELS: sections as in the HUD's Settings (a row with h starts
		// one), with the parts window in its own section: its switch, its width and
		// height, and the three parts of its header.
		const std::string hubSrc = ReadFile(root / "actionscript" / "HorizonShipBuilder.as");
		Expect(Has(settings, "private static const SECTION_H:Number = 36;") &&
				InOrder(settings, {"{p:\"cardsbars\",h:\"CARDS AND BARS\",k:\"Power\"", "{p:\"cardsbars\",k:\"Module\"", "{p:\"cardsbars\",k:\"Credits\"", "{p:\"cardsbars\",k:\"Stats\"",
									  "{p:\"cardsbars\",k:\"Hints\"", "{p:\"partswindow\",h:\"PARTS WINDOW\",k:\"BrowserCompact\"", "{p:\"partswindow\",k:\"browserw\"", "{p:\"partswindow\",k:\"browserh\"",
									  "{p:\"partswindow\",k:\"BrowserCategories\",n:\"CATEGORIES\"", "{p:\"partswindow\",k:\"BrowserSearch\",n:\"SEARCH\"", "{p:\"partswindow\",k:\"BrowserPills\",n:\"PILLS\"",
									  "{p:\"place\",k:\"margin\""}) &&
				Has(settings, "id:\"cardsbars\"") && Has(settings, "id:\"partswindow\"") && Has(settings, "FONT AND TYPOGRAPHY") &&
				Has(settings, "\"de\":{\"cards\":\"SCHRIFT UND TYPOGRAFIE\"") && Has(settings, "\"zh-cn\":{\"cards\":") &&
				!Has(settings, "id:\"panels\"") && !Has(settings, "l:\"CARDS\"") &&
				!Has(settings, "{p:\"checks\",k:\"flight\"") &&
				!Has(settings, "{p:\"place\",k:\"browserw\"") && !Has(settings, "{p:\"place\",k:\"browserh\"") &&
				Has(hubSrc, "internal static const SUBPANELS:Array = [FOLD_CATEGORIES,FOLD_SEARCH,FOLD_PILLS];") &&
				Has(hubSrc, "internal static const FOLD_CATEGORIES:String = \"BrowserCategories\";") && Has(hubSrc, "internal static const FOLD_SEARCH:String = \"BrowserSearch\";") &&
				Has(hubSrc, "internal static const FOLD_PILLS:String = \"BrowserPills\";"),
			"Settings PANELS has two pages, CARDS AND BARS and PARTS WINDOW, and the parts window's width, height and header parts are on the second");
		Expect(InOrder(FunctionBody(settings, "sectionAt"), {"if(row != null && row.h != null) { return this.sectionWord(String(row.h)); }", "return param1 == 0 ? this.pageWord(PAGES[this.page],\"l\") : \"\";"}) &&
				InOrder(FunctionBody(settings, "paintBody"), {"var section:String = this.sectionAt(ri);", "this.paintSection(section,x0,y,w,listY,bottom,this.sectionRowsH(ri));", "y += this.px(SECTION_H);",
																		  "if(y >= listY && y + rh <= bottom)", "if(ri < n - 1 && this.sectionAt(ri + 1).length == 0) { k.hline(g,x0,y + rh - 1,w,HsbKit.TEXT,0.08); }"}) &&
				InOrder(FunctionBody(settings, "paintSection"), {"if(param3 >= param5 && param3 + this.px(SECTION_H) <= param6)", "var head:TextField = k.text(10,k.accent,true,1.4);",
																			 "k.hline(g,param2 + head.width + 12,param3 + 16,Math.max(16,param4 - head.width - 12),k.accent,0.28);",
																			 "var boxTop:Number = Math.max(boxY,param5);", "var boxBot:Number = Math.min(boxY + param7,param6);",
																			 "k.fill(g,param2,boxTop,param4,boxBot - boxTop,6,0x060A0E,0.55);", "k.outline(g,param2,boxTop,param4,boxBot - boxTop,6,k.accent,0.18,1);"}),
			"a section is the HUD's: a 10 px accent caption with a 0.28 rule, 36 px, then a radius 6 box with a 0.18 accent ring, cut to the list");
		Expect(InOrder(FunctionBody(settings, "rowTop"), {"if(this.sectionAt(i).length > 0) { y += this.px(SECTION_H); }", "if(i < param1) { y += this.rowH(this.rowAt(i)); }"}) &&
				Has(FunctionBody(settings, "contentH"), "var h:Number = this.rowTop(n);") &&
				InOrder(FunctionBody(settings, "keepFocusVisible"), {"var at:Number = this.rowTop(this.selAt);", "var lead:Number = this.sectionAt(this.selAt).length > 0 ? this.px(SECTION_H) : 0;",
																				 "if(y - lead < top) { this.scroll = Math.max(0,at - lead); }", "else if(y + rh > bottom) { this.scroll += y + rh - bottom; }"}) &&
				InOrder(FunctionBody(settings, "goRow"), {"this.scroll = 0;", "this.keepFocusVisible();"}) && !Has(settings, "rowYs"),
			"the list's height, the focus scroll and a search jump use one layout (rowTop), so a row under the fold is scrolled to before the page is painted");
		Expect(InOrder(FunctionBody(settings, "setSub"), {"if(HorizonShipBuilder.SUBPANELS.indexOf(param1) < 0) { return; }", "if(param2) { delete h.collapsed[param1]; }", "else { h.collapsed[param1] = true; }",
																		"if(h.browser != null) { h.browser.invalidate(); }"}) &&
				!Has(FunctionBody(settings, "setSub"), "setSetting") && !Has(FunctionBody(settings, "setSub"), "saveSettings") && !Has(FunctionBody(settings, "setSub"), "setFolds") &&
				Has(FunctionBody(settings, "changeRow"), "else if(kind == \"sub\") { this.setSub(key,this.hsb.collapsed[key] == true); }") &&
				Has(FunctionBody(settings, "activate"), "else if(kind == \"sub\") { this.setSub(key,this.hsb.collapsed[key] == true); }") &&
				Has(FunctionBody(settings, "paintControl"), "if(kind == \"panel\" || kind == \"sub\") { this.switchAt(param4,cy,this.hsb.collapsed[key] != true,true); }") &&
				Has(FunctionBody(settings, "commit"), "if((b.open[sub] == true) != (h.collapsed[sub] != true)) { h.setSetting(\"Panels\",sub,h.collapsed[sub] != true ? \"1\" : \"0\"); }") &&
				InOrder(FunctionBody(settings, "revert"), {"var sub:String = String(HorizonShipBuilder.SUBPANELS[i]);", "if(b.open[sub] == true) { delete h.collapsed[sub]; }", "else { h.collapsed[sub] = true; }"}),
			"a sub-panel switch in Settings changes memory only: OK writes Panels/<id> when it differs, Cancel puts it back, and nothing is saved on the press");
		// The new code adds no timer, listener or per-frame work.
		for (const char* fn : {"sectionAt", "sectionRowsH", "paintSection", "rowTop", "keepFocusVisible", "setSub"}) {
			const std::string body = FunctionBody(settings, fn);
			Expect(!body.empty() && !Has(body, "addEventListener") && !Has(body, "Timer") && !Has(body, "ENTER_FRAME"),
				std::string("Settings ") + fn + " adds no listener or timer");
		}
	}
	for (const Row& row : rows) Expect(Has(settings, std::string("\"") + row.name + "\""), std::string("settings still has ") + row.name);
	Expect(InOrder(FunctionBody(settings, "slots"), {"out.push({k:\"side\",i:n});", "out.push({k:\"row\",i:i});", "out.push({k:\"cancel\",i:0});", "out.push({k:\"ok\",i:0});"}),
		"up and down walk the sidebar, then the rows, then Cancel, then OK");
	Expect(Has(FunctionBody(settings, "cycleGroup"), "h.groupMode = HorizonShipBuilder.groupAfter(h.groupMode,param1);") &&
			Has(ReadFile(root / "actionscript" / "HorizonShipBuilder.as"), "internal static const GROUP_MODES:Array = [\"off\",\"maker\",\"type\",\"both\",\"tag\"];") &&
			Has(FunctionBody(ReadFile(root / "actionscript" / "HorizonShipBuilder.as"), "nextGroup", "internal"), "this.groupMode = groupAfter(this.groupMode,param1);") &&
			Has(FunctionBody(settings, "fillHits"), "if(q.length == 0) { return; }") &&
			Has(FunctionBody(settings, "fillHits"), "name.indexOf(q)") && Has(FunctionBody(settings, "fillHits"), "desc.indexOf(q)"),
		"group order and search match the navigation model, and search reads no file");
	const std::string commitBody = FunctionBody(settings, "commit");
	const std::string keyBody = FunctionBody(settings, "onKey", "override internal");
	const std::string charBody = FunctionBody(settings, "onChar", "override internal");
	Expect(Has(commitBody, "h.setSetting(") && Has(commitBody, "h.saveSettings();") &&
			Has(commitBody, "if(String(b.hex) != h.accentHex) { h.setSetting(\"Style\",\"AccentHex\",h.accentHex); }") &&
			!Has(commitBody, "h.accent == 13") &&
			!Has(FunctionBody(settings, "revert"), "setSetting") && !Has(FunctionBody(settings, "revert"), "saveSettings") &&
			!Has(FunctionBody(settings, "resetAll"), "saveSettings") && !Has(FunctionBody(settings, "resetAll"), "setSetting") &&
			InOrder(FunctionBody(settings, "onClose", "override internal"), {"if(param1) { this.commit(); }", "else { this.revert(); }"}),
		"OK writes a changed hex, including empty, Cancel restores without a SET line, and Reset waits for OK");
	Expect(Has(keyBody, "if(this.selKind == \"cancel\") { this.hsb.closePop(this,false); return true; }") &&
			Has(keyBody, "if(this.selKind == \"ok\") { this.hsb.closePop(this,true); return true; }"),
		"Enter, A and X on Cancel close with revert, the same path as the Cancel button");
	Expect(Has(charBody, "this.findText += String.fromCharCode(param1);") && !Has(charBody, "param1 == 47"),
		"search keeps a typed slash in the query");
	Expect(!Has(settings, "addEventListener") && !Has(settings, "ENTER_FRAME") && !Has(FunctionBody(settings, "commit"), "Flight"),
		"the settings window does no per-frame work and does not write the flight-check row");
	hsb::InputState cap;
	cap.capture = true;
	hsb::KeyCall slash = hsb::KeyPress(0xBF, '/', false, false, false, false, cap);
	Expect(slash.eat && std::string(slash.token) == "find", "slash opens settings search while a popup is open");
	cap.text = true;
	hsb::KeyCall typed = hsb::KeyPress(0xBF, '/', false, false, false, false, cap);
	Expect(typed.eat && std::string(typed.token) != "find", "slash in a text field stays a character");
	Expect(Has(input, "call.token = \"find\";"), "the slash rule lives in the shared key path");
}

// Round 4: a category click builds once and reuses its labels, Find covers every category,
// the player's makers are a list in the user file, and Settings uses the HUD metrics with
// one highlight and real dropdowns.
// Round 5: the saved part lists, categories that open with no game call, moves that move
// the part in Horizon's list and Find, the Assign text fields and tag, a free maker name,
// the accent menu, and the hidden probe panel.
static void CheckRound6(const fs::path& root)
{
	const fs::path as = root / "actionscript";
	const std::string browser = ReadFile(as / "HsbBrowser.as");
	const std::string pillEditor = ReadFile(as / "HsbPillEditor.as");

	// 1. The carousel names the shown view (a custom category or a saved tab) and steps
	//    through Horizon's order there, not the game's ring.
	{
		const std::string top = FunctionBody(browser, "paintCats");
		Expect(Has(top, "var viewing:Boolean = this.viewName() != this.tabName;") &&
				   Has(top, "[this.viewStepName(-1),this.viewName(),this.viewStepName(1)]") &&
				   Has(top, "live && t != 1,stepAct,t - 1);") && !Has(top, "live && t != 1,\"tab\",t - 1);") &&
				   Has(top, "tileH,stepAct,-1);") && Has(top, "tileH,stepAct,1);"),
			"the category strip centers on the shown category and its side tiles and LB/RB step from it");
		const std::string step = FunctionBody(browser, "viewStep");
		Expect(InOrder(step, {"this.gridTiles()", "String(tiles[i].name) == cur", "(at + param1 + tiles.length) % tiles.length"}),
			"a view step wraps through the All categories order");
		const std::string act = FunctionBody(browser, "onAct", "override internal");
		Expect(InOrder(act, {"case \"vstep\":", "this.viewStep(int(param2))", "stepTile.custom == true", "this.horizonCat = String(stepTile.name);",
							   "this.afterFilter();", "this.horizonCat = \"\";", "this.pickTile(String(stepTile.id));", "case \"findscope\":"}),
			"a step to a custom category opens it at once; a step to a game tab picks it as a tile does");
	}

	// 2 and 4. A click selects the game list entry by form id, and an assignment feeds
	//    the list again so Horizon's rows and the game's entries stay in step.
	{
		const std::string sel = FunctionBody(browser, "selectPart");
		Expect(Has(sel, "var j:int = this.listIndexOf(list,param1);") && !Has(sel, "fed++"),
			"a part is selected at its own index in the game list, not by counting Horizon's rows");
		const std::string idx = FunctionBody(browser, "listIndexOf");
		Expect(InOrder(idx, {"int(param1.entryCount)", "param1.GetDataForEntry(i)", "this.entryId(d) == param2", "return i;"}) && Has(idx, "return -1;"),
			"the list index comes from the game list's own entries");
		const std::string save = FunctionBody(browser, "saveAssign", "internal");
		Expect(InOrder(save, {"this.assignMakers();", "this.rebuild();", "this.refeed();", "this.invalidate();"}),
			"an assignment rebuilds and feeds the game list again");
	}

	// 3. A saved row with no maker is asked again once, on a later part list.
	{
		const std::string pool = FunctionBody(browser, "askPoolMakers");
		Expect(InOrder(pool, {"var ready:Boolean = this.makersRead();", "this.makerByForm[id] == null", "(was.length == 0 || (was == \"early\" && ready))",
								"this.poolAsked[id] = ready ? \"ready\" : \"early\";"}) && !Has(pool, "this.poolAsked[id] = true;") && !Has(browser, "partsGen"),
			"a saved row's maker is asked when first seen and once more after the plugin has read its maker files");
		Expect(InOrder(browser, {"this.rows = built;", "this.askPartCache();", "this.countGated(built);", "this.notePartCache(this.tabName"}),
			"the part list arrival counts gated parts before it is saved");
	}

	// 5. Pills: every maker, a paged menu, and the one-rule note.
	{
		const std::string makers = FunctionBody(browser, "pillMakerNames", "internal");
		Expect(InOrder(makers, {"String(this.rows[i].maker)", "this.partCacheTabs", "makerFromCategory(tab)", "this.makerFromIndex(", "makerOf(", "HsbAssign.MAKERS.concat(this.customMakerNames())",
								  "out.sort(Array.CASEINSENSITIVE);"}) && Has(makers, "param1 == \"Unsorted\""),
			"a maker rule offers the open rows, every saved row, the shipped list and the player's own makers");
		const std::string menu = FunctionBody(pillEditor, "openValueMenu");
		Expect(Has(menu, "field == \"maker\" ? this.browser.pillMakerNames()") && Has(menu, "var most:int = field == \"maker\" ? 200 : 24;") &&
				   Has(menu, "items.length < most"),
			"the maker value menu lists every maker");
		Expect(Has(pillEditor, "var oneRule:Boolean = this.rules().length < 2;") && Has(pillEditor, "With one rule, both modes keep the same parts."),
			"the editor says why Match all and Match any keep the same parts with one rule");
	}

	// 6. Gated parts are named, not hidden.
	{
		const std::string gated = FunctionBody(browser, "countGated");
		Expect(InOrder(gated, {"this.lockedNow = 0;", "this.notOffered = 0;", "Boolean(param1[i].disabled)", "this.partCache[this.tabName]",
								 "here[String(rows[i].id)] != true", "this.notOffered++;"}),
			"locked rows and saved parts the game left out are counted once per part list");
		const std::string text = FunctionBody(browser, "gatedText");
		Expect(Has(text, "\" locked\"") && Has(text, "\" not offered here\"") && Has(text, "this.browseTab.length > 0 || this.isCustom(this.horizonCat)"),
			"the status line names locked and not-offered parts on a game tab");
		Expect(Has(browser, "\"Showing \" + this.shownCount() + \" of \" + this.rows.length + this.hiddenText() + this.gatedText()") &&
				   Has(browser, "The game lists only the parts this ship technician sells at your level. With a part selected on the ship, it lists only parts that fit it; deselect it to see the rest."),
			"an empty game tab says why it is empty");
	}
}

// Round 6 follow-up: the review's should-fixes, and parts with no maker (often a plugin's
// own parts) shown at the top and open instead of in a closed group at the bottom.
static void CheckRound6Follow(const fs::path& root)
{
	const std::string browser = ReadFile(root / "actionscript" / "HsbBrowser.as");

	// S-1: a click on a part the game list does not hold feeds the list once and looks again.
	const std::string sel = FunctionBody(browser, "selectPart");
	Expect(InOrder(sel, {"var j:int = this.listIndexOf(list,param1);", "if(j < 0)", "if(this.rowById(param1) == null) { return; }", "if(this.missId != param1)",
						   "this.missId = param1;", "this.fedSig = \"\";", "this.refeed();", "j = list != null ? this.listIndexOf(list,param1) : -1;",
						   "this.hsb.note(\"SELECT miss id=\"", "this.previewById(param1);", "list.selectedIndex = j;"}) &&
			InOrder(FunctionBody(browser, "previewById"), {"if(this.upgrade || this.nativePreviewId == param1) { return; }",
				"this.sendPreview(param1);"}) &&
			Has(FunctionBody(browser, "sendPreview"), "this.hsb.send(\"ShipEditor_PreviewShipPart\",{\"uFormID\":uint(formNum(param1))});"),
		"a missed form id feeds the game list once, retries and logs; a second miss previews that form id once and never the entry beside it");
	Expect(InOrder(FunctionBody(browser, "onParts", "internal"), {"this.fedCount = -1;", "this.missId = \"\";"}),
		"a new part list clears the missed id");

	// S-2: the second ask waits for the maker files, so a miss after that is the real answer.
	const std::string read = FunctionBody(browser, "makersRead");
	Expect(InOrder(read, {"if(this.userMakers == null) { this.customMakerNames(); }", "return this.userMakers != null;"}),
		"the maker files count as read once the plugin answers the maker list");

	// S-4: the pill maker list is built again only when its inputs change.
	const std::string makers = FunctionBody(browser, "pillMakerNames", "internal");
	Expect(InOrder(makers, {"var key:String = this.tileGen + \"|\" + this.partCacheN", "if(this.pillMakers != null && this.pillMakersKey == key) { return this.pillMakers.concat(); }",
							  "var addName:Function", "this.pillMakers = out;", "this.pillMakersKey = key;", "return out.concat();"}) && !Has(makers, "var add:Function"),
		"the pill maker list is cached by the saved parts, the open list and the player's makers");

	// Doors: Unsorted keeps its place after the maker groups and is open until closed;
	// Find opens the groups that hold matches.
	const std::string rebuild = FunctionBody(browser, "rebuild");
	Expect(InOrder(rebuild, {"var finding:Boolean = this.findText.length > 0;", "var mode:String = this.hsb.groupMode;",
							   "this.appendModeGroups(out,order,rest,mode,finding);", "this.appendBucket(out,order,loose,\"u:\");",
							   "this.unsortedShown = loose.length;", "this.movedAway = shown.length - rest.length - loose.length;",
							   "this.appendBucket(out,order,moved,\"c:\");", "this.closedRows = order.length - leafN;"}) &&
			   Has(FunctionBody(browser, "appendModeGroups"), "var openG:Boolean = param5 ? this.findOpen(makerKey) : this.groupOpen(makerKey);") &&
			   Has(FunctionBody(browser, "appendModeGroups"), "var openS:Boolean = param5 ? this.findOpen(key) : this.groupOpen(key);") &&
			   Has(FunctionBody(browser, "findOpen"), "return this.findShut == null || this.findShut[param1] != true;") &&
			   Has(FunctionBody(browser, "findKey"), "return \"q:\" + param1;") &&
			   Has(FunctionBody(browser, "groupOpen"), "return this.upgrade ? this.open[param1] != true : this.open[param1] == true;"),
		"parts with no maker stay after the maker groups, and Find opens the groups it matches in");
	Expect(InOrder(rebuild, {"this.closedRows = 0;", "this.unsortedShown = 0;", "this.movedAway = 0;", "this.movedAwayAll = 0;", "this.shownRows = shown;"}),
		"the status counts start over on every rebuild, including the saved and Find views");
	const std::string bucket = FunctionBody(browser, "appendBucket");
	Expect(Has(bucket, "var openG:Boolean = this.findText.length > 0 ? this.findBucketOpen(key,param4) : (param4 == \"u:\" || param4 == \"t:\" ? this.open[key] != true : this.open[key] == true);"),
		"Unsorted and the groups from other tabs are open until the player closes them; moved-here groups stay closed until opened");
	Expect(Has(FunctionBody(browser, "rebuildFind"), "this.appendModeGroups(out,order,rest,mode,true);") &&
			   Has(FunctionBody(browser, "rebuildFind"), "var openG:Boolean = this.findOpen(catKey);") &&
			   Has(FunctionBody(browser, "rebuildFind"), "\"partType\":typeForTab(String(src.tab))") &&
			   Has(FunctionBody(browser, "onAct", "override internal"), "this.findShut[groupId] = this.findShut[groupId] != true;") &&
			   Has(FunctionBody(browser, "clearFind"), "this.resetFindGroups();") &&
			   Has(FunctionBody(browser, "applyFind"), "if(text != this.findShown) { this.resetFindGroups(); }"),
		"an every-category search uses the group mode, keeps its own collapse flags, and types catalog hits");
	Expect(Has(FunctionBody(browser, "ensureVisible"), "if(this.open[\"u:Unsorted\"] == true) { this.open[\"u:Unsorted\"] = false; this.rebuild(); }"),
		"bringing an Unsorted part into view opens the group under the open-until-closed flag");

	// The status line says where listed parts are out of sight.
	const std::string hidden = FunctionBody(browser, "hiddenText");
	Expect(InOrder(hidden, {"var hidden:int = this.rows.length - this.shownCount() - (this.movedAwayAll - this.movedAway);", "if(hidden > 0 && filtering)", "\" hidden by pills or Find\"",
							   "if(this.movedAway > 0 && this.findShown.length == 0)", "\" moved to another category\"",
							   "if(this.unsortedShown > 0)", "\" unsorted\"", "if(this.closedRows > 0)", "\" in closed groups\""}),
		"the status line names hidden, moved-away, unsorted and closed-group parts; closed-group and unsorted counts show with no filter on");
	Expect(Has(browser, "\"Showing \" + this.shownCount() + \" of \" + this.rows.length + this.hiddenText() + this.gatedText()"),
		"the status line carries the hidden counts");

	// Change-only debug lines.
	const std::string view = FunctionBody(browser, "noteView");
	Expect(InOrder(view, {"if(!this.hsb.debugging || this.upgrade) { return; }", "\"PARTS view tab=\"", "\" game=\"", "\" shown=\"", "\" unsorted=\"", "\" group=after,\"",
							"\" closed=\"", "\" pills=\"", "if(line == this.viewNoted) { return; }", "this.hsb.note(line);"}),
		"a part list logs its counts and where Unsorted parts landed, only with debugging on and only on a change");
	Expect(InOrder(FunctionBody(browser, "onParts", "internal"), {"this.rebuild();", "this.noteView();", "this.refeed();"}),
		"the view line is logged once per part list, after the rebuild");
	Expect(InOrder(FunctionBody(browser, "rebuildFind"), {"if(hits.length >= 48 && this.hsb.debugging && this.findCapNoted != this.findShown)", "this.findCapNoted = this.findShown;",
														   "\"FIND cap 48 reached", "for(var seenKey:String in this.seenParts)"}),
		"Find across categories logs once per search when the hit cap cut it short");
}

// S-A: the pill maker list is built again when a maker name can change.
static void CheckRound6Makers(const fs::path& root)
{
	const std::string browser = ReadFile(root / "actionscript" / "HsbBrowser.as");
	Expect(Has(FunctionBody(browser, "pillMakerNames", "internal"), "+ \"|\" + this.makerGen;") && Has(browser, "private var makerGen:int = 0;"),
		"the pill maker list key holds the maker generation");
	Expect(Has(FunctionBody(browser, "askMakers"), "this.makerGen++;"), "a stored maker answer bumps the maker generation");
	Expect(Has(FunctionBody(browser, "renameMaker", "internal"), "this.makerGen++;") && Has(FunctionBody(browser, "addMaker", "internal"), "this.makerGen++;") &&
			   Has(FunctionBody(browser, "deleteMaker", "internal"), "this.makerGen++;"),
		"a rename, a maker added and a maker removed bump the maker generation");
}

static void CheckRound5(const fs::path& root)
{
	const fs::path as = root / "actionscript";
	const std::string browser = ReadFile(as / "HsbBrowser.as");
	const std::string assign = ReadFile(as / "HsbAssign.as");
	const std::string settings = ReadFile(as / "HsbSettings.as");
	const std::string dialog = ReadFile(as / "HsbDialog.as");
	const std::string hub = ReadFile(as / "HorizonShipBuilder.as");
	const std::string probeAs = ReadFile(as / "HorizonShipBuilderProbe.as");
	const std::string pillModel = ReadFile(as / "HsbPillModel.as");
	const std::string pillEditor = ReadFile(as / "HsbPillEditor.as");
	const std::string plugin = ReadFile(root / "src" / "probe.cpp");
	const std::string settingsH = ReadFile(root / "src" / "hsb_settings.h");

	// The saved part list: parse, write, merge, and the per-visit check.
	{
		const std::string file = "HSBPARTS 1\nT\tReactors\tPower\nP\t123\tStarfield.esm\tNG-210 Reactor\t12\t2\t0\nP\t123\tStarfield.esm\tdup\t1\t0\t0\n"
								 "P\tx\tStarfield.esm\tbad id\t1\t0\t0\nP\t88\t\tNo plugin\t1\t0\t0\nT\tHabs\t\nP\t77\tMod.esm\tHab\tnope\t1\t1\nE\t2\n";
		hsb::PartCache cache = hsb::ParsePartCacheText(file);
		Expect(cache.tabs.size() == 2 && cache.tabs[0].tab == "Reactors" && cache.tabs[0].stat == "Power" && cache.tabs[0].parts.size() == 1 &&
				   cache.tabs[0].parts[0].formId == 123 && cache.tabs[0].parts[0].plugin == "Starfield.esm" && cache.tabs[0].parts[0].stat1 == "12" &&
				   cache.tabs[0].parts[0].variants == 2 && cache.tabs[1].parts.size() == 1 && cache.tabs[1].parts[0].stat1.empty() && cache.tabs[1].parts[0].disabled,
			"the saved part list reads each tab once, skips a duplicate or bad id or a row with no plugin, and drops a stat that is not a number");
		Expect(hsb::ParsePartCacheText(file.substr(0, file.size() - 4)).tabs.empty() && hsb::ParsePartCacheText(file.substr(0, file.find("T\tHabs"))).tabs.empty() &&
				   hsb::ParsePartCacheText(file.substr(0, file.size() - 4) + "E\t3\n").tabs.empty() && hsb::ParsePartCacheText(file + "P\t9\tA.esm\tLate\t1\t0\t0\n").tabs.empty() &&
				   hsb::ParsePartCacheText("HSBPARTS 1\nE\t0\n").tabs.empty(),
			"a saved part list with no end line, a wrong tab count, or lines after the end reads as empty, so a cut file is rebuilt");
		Expect(hsb::ParsePartCacheText("T\tReactors\t\nP\t1\tA.esm\tX\t1\t0\t0\n").tabs.empty(), "a saved part list with no header reads as empty");
		const std::string text = hsb::WritePartCacheText(cache);
		const hsb::PartCache again = hsb::ParsePartCacheText(text);
		Expect(again.tabs.size() == 2 && hsb::WritePartCacheText(again) == text && Has(text, "\nE\t2\n"), "the saved part list is written with its end line and read back the same");
		{
			// S-1: the 4 MB cap leaves out whole tabs, least recently shown first.
			hsb::PartCache big;
			for (int t = 0; t < 4; ++t) {
				hsb::CachedTab block;
				block.tab = "Tab" + std::to_string(t);
				for (int r = 0; r < 50; ++r) block.parts.push_back(hsb::CachedPart{ static_cast<std::uint32_t>(1000 * (t + 1) + r), "Starfield.esm", std::string(60, static_cast<char>('a' + t)), "1", 0, false });
				big.tabs.push_back(block);
			}
			const std::size_t one = hsb::PartCacheBlockText(big.tabs[0]).size();
			const std::size_t cap = 3 * one + 40;
			const std::string capped = hsb::WritePartCacheText(big, cap);
			const hsb::PartCache back = hsb::ParsePartCacheText(capped);
			Expect(capped.size() <= cap && !Has(capped, "Tab0") && Has(capped, "Tab1") && Has(capped, "Tab3") && back.tabs.size() == 3 && back.tabs[0].parts.size() == 50 &&
					   back.tabs[2].parts.size() == 50 && Has(capped, "\nE\t3\n") && hsb::WritePartCacheText(big).size() > cap,
				"over the cap, the writer leaves out the oldest whole tab and never cuts one");
			hsb::PartCache fit = big;
			Expect(hsb::FitPartCache(fit, cap) == 1 && fit.tabs.size() == 3 && fit.tabs[0].tab == "Tab1" && hsb::WritePartCacheText(fit, cap) == capped,
				"the table in memory drops the same tabs, so the next visit reads what this one keeps");
			hsb::CachedTab again0 = big.tabs[0];
			again0.parts.pop_back();
			Expect(hsb::StorePartTab(big, again0) && big.tabs.back().tab == "Tab0" && big.tabs[0].tab == "Tab1" && !Has(hsb::WritePartCacheText(big, cap), "Tab1\t"),
				"a tab the game shows again moves to the end, so the least recently shown tab is the one left out");
			hsb::PartCache full;
			for (std::size_t t = 0; t < hsb::kPartCacheTabs; ++t) full.tabs.push_back(hsb::CachedTab{ "T" + std::to_string(t), "", {} });
			hsb::CachedTab extra;
			extra.tab = "New";
			extra.parts.push_back(hsb::CachedPart{ 5, "A.esm", "Part", "", 0, false });
			Expect(hsb::StorePartTab(full, extra) && full.tabs.size() == hsb::kPartCacheTabs && full.tabs.front().tab == "T1" && full.tabs.back().tab == "New",
				"at the tab cap a new tab takes the place of the least recently shown one");
		}
		hsb::PartSave save = hsb::ParsePartSaveText("T\tReactors\tPower\n123\tNG-210 Reactor\t14\t2\t0\n456\tNew Reactor\t\t0\t0\n0\tzero\t1\t0\t0\n");
		Expect(save.ok && save.block.tab == "Reactors" && save.block.parts.size() == 2 && save.block.parts[0].stat1 == "14",
			"one tab from the movie parses, and a zero form id is skipped");
		Expect(!hsb::ParsePartSaveText("123\tNo tab line\n").ok, "a tab from the movie needs its T line first");
		save.block.parts[0].plugin = "Starfield.esm";
		save.block.parts[1].plugin = "Starfield.esm";
		const hsb::CachedTab copy = save.block;
		Expect(hsb::StorePartTab(cache, save.block) && !hsb::StorePartTab(cache, copy), "storing a tab reports a change once");
		int dropped = 0;
		const std::string reply = hsb::PartCacheReply(cache, [](std::uint32_t id, const std::string& plugin) { return id != 456 && plugin != "Mod.esm"; }, dropped);
		Expect(dropped == 2 && Has(reply, "T\tReactors\tPower\n123\tNG-210 Reactor\t14\t2\t0\n") && !Has(reply, "456") && !Has(reply, "Habs") &&
				   !Has(reply, "Starfield.esm"),
			"the per-visit check drops a row whose form is gone or moved plugin, and the movie gets no plugin names");
		{
			// S-2 and S-4: the check runs in slices with a cursor, and a row with no plugin
			// name is dropped without a lookup.
			hsb::PartCache sliced;
			hsb::CachedTab a;
			a.tab = "A";
			for (std::uint32_t r = 1; r <= 5; ++r) a.parts.push_back(hsb::CachedPart{ r, r == 3 ? "" : "A.esm", "P" + std::to_string(r), "", 0, false });
			hsb::CachedTab b;
			b.tab = "B";
			for (std::uint32_t r = 6; r <= 8; ++r) b.parts.push_back(hsb::CachedPart{ r, "B.esm", "P" + std::to_string(r), "", 0, false });
			sliced.tabs = { a, b };
			hsb::PartCheckCursor at;
			int lookups = 0;
			int gone = 0;
			auto check = [&lookups](std::uint32_t id, const std::string&) { ++lookups; return id != 7; };
			const bool first = hsb::CheckPartRows(sliced, at, 3, check, gone);
			const int afterFirst = lookups;
			bool done = first;
			int ticks = 1;
			while (!done && ticks < 10) {
				done = hsb::CheckPartRows(sliced, at, 3, check, gone);
				++ticks;
			}
			Expect(!first && afterFirst == 2 && done && ticks == 3 && gone == 2 && lookups == 7 && sliced.tabs[0].parts.size() == 4 && sliced.tabs[1].parts.size() == 2 &&
					   hsb::PartCacheReplyText(sliced) == "T\tA\t\n1\tP1\t\t0\t0\n2\tP2\t\t0\t0\n4\tP4\t\t0\t0\n5\tP5\t\t0\t0\nT\tB\t\n6\tP6\t\t0\t0\n8\tP8\t\t0\t0\n",
				"the row check takes a few rows per call, skips the lookup for a row with no plugin name, and the reply reads no form");
		}
		Expect(hsb::CleanPartField(std::string(300, 'a')).size() == hsb::kPartCacheFieldBytes && hsb::CleanPartField("a\tb\nc") == "abc",
			"a saved field is capped and has no tab or line break");
	}
	Expect(Has(plugin, "#include \"hsb_partcache.h\"") && Has(plugin, "g_partPath = dir + L\"parts_cache.txt\";") &&
			Has(plugin, "if (kind == \"partcache\")") && Has(plugin, "if (kind == \"partsave\")") &&
			Has(CppBody(plugin, "void JobTick()"), "FlushPartCache();") &&
			Has(CppBody(plugin, "void FlushPartCache()"), "WriteReplace(path, text)") &&
			!Has(CppBody(plugin, "std::string PartCacheText()"), "WriteReplace") && !Has(CppBody(plugin, "std::string PartCacheText()"), "ReadCapped") &&
			!Has(CppBody(plugin, "std::string QueuePartTab("), "WriteReplace") &&
			Has(CppBody(plugin, "void CheckPartCache()"), "return OwningPlugin(read.form) == plugin;") &&
			Has(CppBody(plugin, "std::string QueuePartTab("), "part.plugin = hsb::CleanPartField(OwningPlugin(read.form));"),
		"the plugin reads parts_cache.txt with the maker files, checks rows per visit, and writes it on the job tick only");
	// S-1, S-2, S-4 in the plugin: the check is a job-tick slice, the movie's ask reads no
	// form, the write fits the cap, and a row with no plugin name is not stored.
	{
		const std::string ask = CppBody(plugin, "std::string PartCacheText()");
		const std::string check = CppBody(plugin, "void CheckPartCache()");
		Expect(!Has(ask, "ReadForm") && !Has(ask, "OwningPlugin") && !Has(ask, "PartCacheReply(") && Has(ask, "if (g_partReady.load() != g_partVisit.load()) return {};") &&
				   Has(ask, "hsb::PartCacheReplyText(g_partCache)") &&
				   Has(check, "hsb::CheckPartRows(g_partCache, g_partCursor, hsb::kPartChecksPerTick,") && Has(check, "g_partReady.store(visit);") &&
				   !Has(check, "WriteReplace") && !Has(check, "ReadCapped") &&
				   InOrder(CppBody(plugin, "void JobTick()"), { "EnsureMakerFiles();", "CheckPartCache();", "FlushPartCache();" }) &&
				   Has(plugin, "if (event.opening) g_partVisit.fetch_add(1);") && hsb::kPartChecksPerTick <= 512,
			"the saved rows are checked on the job tick a slice at a time, and a click or the Find pause never resolves every row");
		Expect(InOrder(CppBody(plugin, "void FlushPartCache()"), { "hsb::FitPartCache(g_partCache);", "text = hsb::WritePartCacheText(g_partCache);" }) &&
				   Has(CppBody(plugin, "std::string QueuePartTab("), "if (part.plugin.empty()) continue;"),
			"the file write fits the cap by whole tabs, and a row with no plugin name is not stored");
		const std::string kindBody = CppBody(plugin, "std::string PartKindText(");
		Expect(Has(plugin, "if (kind == \"partkind\")") && Has(kindBody, "read.type == static_cast<unsigned>(RE::FormType::kGBFM) ? \"module\" : \"other\"") &&
				   !Has(kindBody, "WriteReplace") && !Has(kindBody, "ReadCapped"),
			"the plugin says whether a form id is a ship module with one lookup");
	}

	// A tile of a tab on the game's ring opens the game's own list. A saved list is shown
	// only for a tab the ring does not have now.
	const std::string pick = FunctionBody(browser, "pickTile");
	Expect(InOrder(pick, {"if(idx < 0)", "this.askPartCache();", "this.browseTo(name,\"\");", "return;", "if(idx == this.catIndex)", "this.goIndex(idx,name);"}) &&
			!Has(pick, "savedCount(") &&
			!Has(FunctionBody(browser, "browseTo"), "sendCategory") && !Has(FunctionBody(browser, "browseTo"), "changeCategory") &&
			!Has(FunctionBody(browser, "rebuildPool"), "sendCategory") && !Has(FunctionBody(browser, "rebuildPool"), "callDll") &&
			Has(FunctionBody(browser, "rebuild"), "if(this.browseTab.length > 0 || this.isCustom(this.horizonCat))") &&
			Has(FunctionBody(browser, "selectPart"), "this.browseTab.length > 0 || param1.indexOf(\"find:\") == 0") &&
			Has(FunctionBody(browser, "placePart"), "this.browseTab.length > 0 || param1.indexOf(\"find:\") == 0") &&
			Has(FunctionBody(browser, "refeed"), "if(!isSaved(this.leaves[i]))"),
		"a tab on the game's ring opens the game's own list, only a tab that is not on it opens from the saved list, and saved rows are never fed to the game list");
	Expect(InOrder(FunctionBody(browser, "onParts", "internal"), {"this.rows = built;", "this.askPartCache();", "this.notePartCache(this.tabName,this.statName,built);"}) &&
			Has(FunctionBody(browser, "notePartCache"), "if(!this.mergeCacheTab(param1,param2,plain,true)) { return; }") &&
			Has(FunctionBody(browser, "notePartCache"), "this.hsb.callDll(\"partsave\",lines.join(\"\\n\"));") &&
			Has(FunctionBody(browser, "askPartCache"), "if(this.partCacheAsked) { return; }") &&
			!Has(FunctionBody(browser, "tick", "internal"), "partCache") && !Has(FunctionBody(browser, "paint", "internal"), "callDll(\"partcache\""),
		"each part list is merged into the saved list and sent only when it changed; the saved list is asked once per visit");
	Expect(InOrder(FunctionBody(browser, "holdJump"), {"this.landFormId = \"\";", "this.landPlace = false;", "this.clearJump();"}) &&
			!Has(FunctionBody(browser, "holdJump"), "was placed") && !Has(FunctionBody(browser, "holdJump"), "placePart") &&
			InOrder(FunctionBody(browser, "selectLanded"), {"if(this.rowById(formId) != null) { hit = formId; }", "this.selectPart(hit);", "if(place) { this.placePart(hit); }"}) &&
			InOrder(FunctionBody(browser, "placePart"), {"if(this.rowById(param1) == null)", "return;", "this.selectPart(param1);", "if(held == param1)",
				"self.previewForPlace(param1);", "self.palette().onListEntrySelected();", "self.previewForPlace(param1);", "self.hsb.send(\"ShipEditor_SelectedShipPart\",{\"uFormID\":uint(formNum(param1))});"}) &&
			!Has(FunctionBody(browser, "placePart"), "addHintEvent") && !Has(FunctionBody(browser, "placePart"), "ShipEditor_OnHintButtonActivated") &&
			!Has(FunctionBody(browser, "openPart"), "addHintEvent"),
		"a saved part is placed after its one category change, by its own form id, and only when the game lists it there; a list click places through the vanilla handler and never sends Add");
	// S-3: nothing is sent for a part the game is not listing. The landing finds the part
	// by its form id on the list the game sent, or says it is not offered here.
	Expect(!Has(browser, "settlePlace") && !Has(browser, "was placed from the saved list") &&
			!Has(browser, "placeByForm") && !Has(browser, "placeSaved") &&
			Has(FunctionBody(browser, "selectLanded"), "this.jumpHint = (landed.length > 0 ? landed : \"The part\") + \" is not offered here.\";") &&
			InOrder(FunctionBody(browser, "learn", "internal"), {"this.syncList();", "this.lateMakers();"}),
		"a part the game is not listing is never sent for placement; the hint says it is not offered here");
	// S-5: the name dialog edits like Assign's fields.
	{
		const std::string dlgKey = FunctionBody(dialog, "onKey", "override internal");
		Expect(Has(dlgKey, "if(param1 == \"bksp\" || param1 == \"del\" || param1 == \"left\" || param1 == \"right\")") &&
				   Has(dlgKey, "else if(param1 == \"del\" && at < text.length) { text = text.substring(0,at) + text.substring(at + 1); }") &&
				   Has(FunctionBody(dialog, "onChar", "override internal"), "this.promptText = this.promptText.substring(0,at) + ch + this.promptText.substring(at);") &&
				   Has(FunctionBody(dialog, "paintPrompt"), "k.put(field,before + \"|\" + after);") &&
				   Has(dialog, "d.promptCaret = d.promptText.length;"),
			"the maker name dialog has a caret, Delete, and arrow-key editing");
	}
	Expect(Has(FunctionBody(browser, "rebuildFind"), "this.partCache[cacheTab].rows") && Has(FunctionBody(browser, "rebuildFind"), "hit.findOnly = true;") &&
			Has(FunctionBody(browser, "findPool"), "this.partCacheN +"),
		"Find in every category searches the saved part lists first");
	Expect(Has(FunctionBody(browser, "poolSource"), "home ? (cat.length == 0 || cat == param1 || homes.indexOf(cat) >= 0) : cat == param1") &&
			Has(FunctionBody(browser, "rebuild"), "if(movedCat.length > 0 && movedCat != this.tabName) { }") &&
			Has(FunctionBody(browser, "rebuild"), "var moved:Array = this.upgrade ? [] : this.movedHere();") &&
			Has(FunctionBody(browser, "countCategory"), "if(this.partCacheN > 0) { return this.savedCount(param1); }"),
		"a moved part leaves its tab's list and shows under its new category");
	// The big title is drawn above the Upgrade list only (it has no category tiles); in Add
	// Parts the current tile, the Find hint and FIND IN name the category shown.
	Expect(InOrder(FunctionBody(browser, "paintFind"), {"var viewName:String = this.viewName();", "if(this.upgrade)", "k.put(title,viewName.toUpperCase());",
				"this.findEverywhere() ? \"Find every category\" : (viewName.length > 0 ? \"Find \" + viewName.toLowerCase() : \"Find parts\");"}) &&
			!Has(browser, "if(!this.findAll) { k.fill(g,titleX,") && !Has(browser, "allW,2,0,k.accent,1);") &&
			Has(FunctionBody(browser, "scopeLabels"), "out.push(view.length > 0 ? cutName(view.toUpperCase(),param1) : \"THIS CATEGORY\");") &&
			InOrder(FunctionBody(browser, "viewName", "internal"), {"this.horizonCat", "this.browseTab", "return this.tabName;"}),
		"the Upgrade list's title, the Find hint and FIND IN name the category shown, and nothing is underlined");

	// Assign: input fields with a caret and editing keys, a free tag, and the Tag pill field.
	Expect(Has(FunctionBody(assign, "onKey", "override internal"), "(param1 == \"bksp\" || param1 == \"del\" || param1 == \"left\" || param1 == \"right\")") &&
			Has(FunctionBody(assign, "onKey", "override internal"), "text = text.substring(0,at - 1) + text.substring(at); at--;") &&
			Has(FunctionBody(assign, "onChar", "override internal"), "this.setTyped(text.substring(0,at) + ch + text.substring(at));") &&
			Has(FunctionBody(assign, "inputRow"), "k.fill(param1,Math.min(cx,bx + bw - 4),param4,2,17,0,k.accent,1);") &&
			Has(FunctionBody(assign, "paint", "override internal"), "\"Type a category name\"") &&
			Has(FunctionBody(assign, "fields"), "[\"maker\",\"type\",\"tag\"]") &&
			!Has(assign, "\"HAB SUBTYPE\"") &&
			Has(FunctionBody(assign, "write"), "var sub:String = HsbPillModel.trim(this.tagText"),
		"Assign fields look like inputs, Backspace, Delete and the arrows edit them, and the tag is free text");
	Expect(Has(pillModel, "\"category\",\"tag\",\"canAfford\"") && Has(FunctionBody(pillModel, "ruleState", "internal static"), "else if(field == \"tag\")") &&
			Has(FunctionBody(pillModel, "opsFor", "internal static"), "param1 == \"tag\"") &&
			Has(FunctionBody(pillEditor, "fieldItems"), "[\"tag\",\"Tag\"]") &&
			Has(FunctionBody(pillEditor, "openValueMenu"), "this.browser.tagNames()"),
		"a pill rule can match the tag");
	Expect(Has(FunctionBody(dialog, "onChar", "override internal"), "this.promptText.length >= this.promptMax") &&
			Has(FunctionBody(dialog, "onChar", "override internal"), "(!this.promptWide || param1 < 160)") &&
			Has(FunctionBody(assign, "makerRows", "internal static"), "var items:Array = [{\"label\":\"Type a new maker\\u2026\""),
		"a maker name can be typed first in the menu, up to the 64-character cap, accented letters included");

	// Settings: the accent menu with names and swatches, the hex box only for CUSTOM,
	// and the DEBUG tab with the probe panel off by default.
	Expect(Has(settings, "{p:\"accent\",k:\"accent\",n:\"ACCENT\"") && Has(settings, "kind:\"drop\"},\n            {p:\"accent\",k:\"follow\"") &&
			Has(FunctionBody(settings, "dropOptions"), "out.push({\"label\":\"CUSTOM\",\"value\":13,\"swatch\":this.customColor()});") &&
			Has(FunctionBody(settings, "rowHidden"), "String(param1.k) == \"hex\" && (this.hsb.accent != 13") &&
			Has(settings, "ACCENT_NAMES:Array = [\"CYAN\",\"TEAL\",\"AMBER\",\"VIOLET\",\"LIME\",\"WHITE\",\"ROSE\",\"ORANGE\",\"SKY\",\"GOLD\",\"MINT\",\"STEEL\",\"DEEP BLUE\"]") &&
			Has(FunctionBody(dialog, "paintMenu"), "if(row.swatch != null)"),
		"Accent is a menu of named swatches with CUSTOM last, and the hex box shows only for CUSTOM");
	Expect(Has(settings, "{p:\"debug\",k:\"probeui\",n:\"PROBE OVERLAY\"") &&
			Has(FunctionBody(settings, "commit"), "h.setSetting(\"Debug\",\"ProbeOverlay\",h.probeOverlay ? \"1\" : \"0\");") &&
			Has(hub, "internal var probeOverlay:Boolean = false;") &&
			Has(FunctionBody(hub, "setDebug", "public"), "this.probe.showPanel(this.probeOverlay);") &&
			Has(probeAs, "private var panelOn:Boolean = false;") && Has(probeAs, "this.panel.visible = this.panelOn;") &&
			Has(plugin, "blob += std::string(\"probeui=\")") && Has(settingsH, "EqualsFold(key, \"ProbeOverlay\")"),
		"the probe panel is hidden unless Settings, DEBUG, Probe overlay is on, and that choice is saved");
	{
		hsb::Setting out;
		Expect(hsb::CheckSetting("Debug", "ProbeOverlay", "1", out) && out.key == "ProbeOverlay" && !out.isDefault &&
				   hsb::CheckSetting("Debug", "ProbeOverlay", "0", out) && out.isDefault,
			"Debug ProbeOverlay is a saved flag, off by default");
	}
}

static void CheckRound4(const fs::path& root)
{
	const fs::path as = root / "actionscript";
	const std::string browser = ReadFile(as / "HsbBrowser.as");
	const std::string assign = ReadFile(as / "HsbAssign.as");
	const std::string settings = ReadFile(as / "HsbSettings.as");
	const std::string kit = ReadFile(as / "HsbKit.as");
	const std::string dialog = ReadFile(as / "HsbDialog.as");
	const std::string plugin = ReadFile(root / "src" / "probe.cpp");

	// Item 1: no new field per cleaned name, no second fill of an unchanged list, pooled rows,
	// and a Loading state set on the first offset and cleared on landing.
	const std::string clean = FunctionBody(browser, "cleanText");
	Expect(Has(clean, "if(known is String) { return String(known); }") &&
			Has(clean, "if(this.cleanTf == null) { this.cleanTf = this.kit.text(13,0); }") &&
			CountOf(clean, "this.kit.text(") == 1 &&
			Has(clean, "if(this.cleanMemoN >= CLEAN_MEMO_CAP)") &&
			!Has(FunctionBody(browser, "onParts", "internal"), "var t:TextField = this.kit.text(13,0);"),
		"a cleaned name reuses one field and a capped memo");
	Expect(InOrder(FunctionBody(browser, "refeed"), {"var same:Boolean = this.listHolds(list,ids);", "list.visible = false;",
				   "if(!same) { list.InitializeEntries(entries); }", "list.visible = was;"}) &&
			Has(FunctionBody(browser, "listHolds"), "if(n != param2.length || n == 0) { return false; }") &&
			Has(FunctionBody(browser, "listHolds"), "this.entryId(d) != String(param2[i])"),
		"the game list is filled again only when Horizon's order differs");
	Expect(Has(FunctionBody(browser, "rowField"), "if(n < pool.length)") &&
			Has(FunctionBody(browser, "rowField"), "this.kit.reuse(tf);") &&
			Has(FunctionBody(browser, "paintCells"), "tf = this.rowField(strong ? \"cellStrong\" : \"cell\",14,ink,strong,0,\"right\");") &&
			!Has(FunctionBody(browser, "paintCells"), "k.text(") &&
			Has(FunctionBody(browser, "paintList"), "this.rowField(marked ? \"nameSel\" : \"name\",14,color,marked);") &&
			Has(FunctionBody(browser, "paintList"), "this.beginRows();") &&
			Has(FunctionBody(browser, "paintList"), "this.endRows();") &&
			InOrder(FunctionBody(browser, "paint", "internal"), {"this.parkGrid();", "this.parkRows();", "this.wipe();", "this.listInk = null;", "this.ensureListInk();", "this.listInk.graphics.clear();"}) &&
			Has(FunctionBody(ReadFile(as / "HsbBox.as"), "wipe", "internal"), "inkChild.name == \"listInk\"") &&
			Has(FunctionBody(ReadFile(as / "HsbBox.as"), "wipe", "internal"), "graphics.clear();") &&
			Has(FunctionBody(browser, "onWheel", "override internal"), "this.invalidateList();") &&
			!Has(FunctionBody(browser, "onWheel", "override internal"), "wipe(") &&
			!Has(FunctionBody(browser, "onWheel", "override internal"), "this.invalidate();") &&
			Has(FunctionBody(browser, "selectPart"), "this.invalidateList();") &&
			!Has(FunctionBody(browser, "selectPart"), "this.invalidate();") &&
			!Has(FunctionBody(browser, "paintListOnly"), "wipe(") &&
			Has(FunctionBody(browser, "tick", "internal"), "this.paintListOnly();") &&
			Has(FunctionBody(kit, "reuse", "internal"), "param1.embedFonts = "),
		"list rows reuse their labels across paints and only take new text and color");
	Expect(InOrder(FunctionBody(browser, "goIndex"), {"this.showLoading(param2);", "this.sendCategory(param1 - from);"}) &&
			Has(FunctionBody(browser, "showLoading"), "this.paint();") &&
			Has(FunctionBody(browser, "showLoading"), "this.loadingAt = getTimer();") &&
			Has(FunctionBody(browser, "clearJump"), "this.clearLoading();") &&
			Has(FunctionBody(browser, "clearLoading"), "this.loadingTab = \"\";") &&
			InOrder(FunctionBody(browser, "onParts", "internal"), {"else if(this.jumpLanding())", "this.clearLoading();", "this.rebuild();"}) &&
			InOrder(FunctionBody(browser, "checkLoadingCap", "internal"), {"if(this.lap != null)", "if(param1 - this.lapAt <= HorizonShipBuilder.SETTLE_CAP_MS) { return true; }",
				"this.endLap(\"stall\");", "return false;"}) &&
			Has(FunctionBody(browser, "setReadOnly", "internal"), "this.clearLoading();") &&
			Has(FunctionBody(browser, "paint", "internal"), "if(!this.visible) { this.clearLoading(); return; }") &&
			InOrder(FunctionBody(browser, "paint", "internal"), {"if(this.collapsed)", "this.clearLoading();", "this.paintTab(w);"}) &&
			Has(FunctionBody(browser, "paint", "internal"), "else if(!this.grid && this.loadingTab.length > 0) { this.paintLoading(w,LIST_PAD,y); }") &&
			Has(FunctionBody(browser, "paintLoading"), "\"Loading \" + this.loadingTab + \"\\u2026\"") &&
			Has(FunctionBody(browser, "checkLoadingCap", "internal"), "param1 - this.loadingAt <= HorizonShipBuilder.SETTLE_CAP_MS") &&
			Has(FunctionBody(browser, "checkLoadingCap", "internal"), "this.holdJump(this.loadingTab,\"timeout\");") &&
			Has(FunctionBody(ReadFile(as / "HorizonShipBuilder.as"), "onFrame"), "this.browser.checkLoadingCap(now)) { return; }") &&
			Has(ReadFile(as / "HorizonShipBuilder.as"), "internal static const SETTLE_CAP_MS:int = 4000;"),
		"a click shows Loading at once and the landing, a folded or read-only panel, or the settle cap clears it, with no timer");

	// Item 2: Find with every category searches the maker list and every listed part.
	Expect(Has(FunctionBody(browser, "onParts", "internal"), "this.seenParts[partKey] = {\"name\":this.cleanText(name),\"tab\":this.nativeName,\"maker\":\"\",\"id\":rowId};") &&
			Has(FunctionBody(browser, "onParts", "internal"), "this.tabByForm[rowId] = this.nativeName;") &&
			Has(FunctionBody(browser, "rebuildFind"), "for(var seenKey:String in this.seenParts)") &&
			Has(FunctionBody(browser, "rebuildFind"), "named[seenKey] == true") &&
			Has(FunctionBody(browser, "findPool"), "this.seenCount") &&
			InOrder(FunctionBody(browser, "startFind", "internal"), {"if(this.grid)", "this.grid = false;", "this.findAll = true;", "this.findOn = true;"}),
		"Find with every category covers parts the maker list does not name, and typing over the overlay shows the results");

	// Item 3: the player's makers.
	Expect(Has(FunctionBody(assign, "makerRows", "internal static"), "\"Type a new maker\\u2026\",\"id\":\"newmaker\"") &&
			Has(FunctionBody(assign, "makerRows", "internal static"), "\"id\":\"renamemaker\"") &&
			Has(FunctionBody(assign, "makerRows", "internal static"), "\"id\":\"deletemaker\"") &&
			!Has(assign, "MAKERS.concat([\"Custom\"])") &&
			!Has(FunctionBody(assign, "openFieldMenu"), "items.length < 24") &&
			Has(FunctionBody(assign, "askMaker"), "HsbDialog.askName(") &&
			Has(FunctionBody(dialog, "askNow", "private static"), "d.promptText = param5 != null ? param5.substring(0,d.promptMax) : \"\";") &&
			Has(FunctionBody(assign, "askMaker"), "HorizonShipBuilder.MAKER_NAME_CAP,true);") &&
			Has(FunctionBody(browser, "customMakerNames", "internal"), "this.hsb.callDll(\"makerlist\",\"\")") &&
			Has(FunctionBody(browser, "saveMakers"), "this.hsb.callDll(\"makersave\",lines)") &&
			Has(FunctionBody(browser, "cleanMakerName"), "out.length < HorizonShipBuilder.MAKER_NAME_CAP") &&
			Has(ReadFile(as / "HorizonShipBuilder.as"), "internal static const MAKER_NAME_CAP:int = 64;") &&
			Has(FunctionBody(browser, "renameMaker", "internal"), "if(String(this.makerByForm[id]) == param1) { this.makerByForm[id] = name; }") &&
			Has(plugin, "if (kind == \"makerlist\")") && Has(plugin, "if (kind == \"makersave\")") &&
			Has(CppBody(plugin, "std::string StoreMakerList("), "g_makerUserDirty.store(true);") &&
			!Has(CppBody(plugin, "std::string StoreMakerList("), "WriteReplace"),
		"New maker opens a centered name dialog, the list has rename and delete, and the plugin saves it on the job tick");
	{
		hsb::MakerTable user;
		const auto read = hsb::MergeMakerText(R"({"version":2,"parts":[],"makers":["Kepler Works","kepler works"," Orion  ","Unsorted"]})", user);
		Expect(read.parsed && user.makers.size() == 2 && user.makers[0] == "Kepler Works" && user.makers[1] == "Orion",
			"the user file's makers are read once each, trimmed, and Unsorted is not a maker");
		const std::string text = hsb::WriteMakerText(user);
		hsb::MakerTable again;
		Expect(hsb::MergeMakerText(text, again).parsed && again.makers == user.makers && Has(text, "\"makers\": ["),
			"the makers list is written and read back the same");
		hsb::MakerTable plain;
		Expect(!Has(hsb::WriteMakerText(plain), "makers"), "a file with no makers of the player's own has no makers key");
		const hsb::MakerListEdit edit = hsb::ParseMakerListText("R\tKepler Works\tKepler Yards\nM\tKepler Yards\nM\tOrion\n");
		Expect(edit.ok && edit.names.size() == 2 && edit.renameFrom == "Kepler Works" && edit.renameTo == "Kepler Yards",
			"a maker save carries the whole list and one rename");
		Expect(!hsb::ParseMakerListText("X\tbad\n").ok && !hsb::ParseMakerListText("R\tonly\n").ok && hsb::ParseMakerListText("").ok,
			"a bad maker save line is refused, and an empty list is allowed");
		hsb::MakerTable rows;
		hsb::MakerRecord row;
		row.maker = "Kepler Works";
		rows.byForm["a.esm|00000001"] = row;
		rows.byName["Hull"] = row;
		Expect(hsb::RenameMakerRows(rows, "Kepler Works", "Kepler Yards") == 2 && rows.byForm["a.esm|00000001"].maker == "Kepler Yards",
			"a rename moves every part stored with the old maker");
		Expect(hsb::kMakerLabelCap == 64 && hsb::kMakerLabelBytes == 256,
			"the maker name cap is 64 characters on both sides");
		Expect(hsb::CleanMakerLabel(std::string(64, 'A')).size() == 64 && hsb::CleanMakerLabel(std::string(65, 'A')).size() == 64,
			"an ASCII maker name is cut to 64 characters");
		const std::string acute = "\xC3\xA9";
		std::string manyAcute;
		for (int i = 0; i < 65; ++i) manyAcute += acute;
		const std::string clipped = hsb::CleanMakerLabel(manyAcute);
		Expect(clipped.size() == 64 * 2 && clipped.substr(clipped.size() - 2) == acute && hsb::Utf8CharBytes(clipped, clipped.size() - 2) == 2,
			"a 65-character UTF-8 name is cut to 64 characters at a code-point boundary");
		Expect(hsb::CleanMakerLabel("caf\xC3") == "caf",
			"a truncated UTF-8 sequence is dropped, not kept as a partial character");
		Expect(hsb::CleanMakerLabel("  Orion  ") == "Orion", "outer spaces are still trimmed");
	}

	// Item 4: one highlight, HUD metrics, real dropdowns.
	Expect(!Has(FunctionBody(settings, "paintSide"), "k.outline(") &&
			!Has(FunctionBody(settings, "paintSide"), "k.fill(g,0,y + 6,3,") &&
			Has(FunctionBody(settings, "paintSide"), "var ih:Number = this.px(SIDE_ROW);") &&
			Has(FunctionBody(settings, "drawFocus", "override internal"), "this.clearRing();") &&
			!Has(FunctionBody(settings, "paintBody"), "k.fill(g,x0,y + 8,3,rh - 16,1,k.accent,1);"),
		"a selected sidebar or list row shows one highlight: a soft fill, no bar, outline or ring");
	Expect(Has(settings, "private static const ROW_H:Number = 48;") && Has(settings, "private static const SIDE_ROW:Number = 44;") &&
			Has(FunctionBody(settings, "px"), "return param1;") &&
			Has(FunctionBody(settings, "fitWindow"), "Math.max(1000,Math.min(1260,maxW - 48))") &&
			Has(FunctionBody(kit, "u", "internal"), "this.lrg && !this.flat"),
		"Settings uses the HUD Settings lengths and window fit in both movies");
	Expect(Has(FunctionBody(settings, "openDrop"), "HsbDialog.menuLater(") &&
			Has(FunctionBody(settings, "activate"), "else if(kind == \"step\" || kind == \"drop\") { this.openDrop(key); }") &&
			Has(FunctionBody(settings, "onAct", "override internal"), "case \"drop\":") &&
			Has(FunctionBody(settings, "step"), "var opts:Array = this.dropOptions(param1);") &&
			Has(FunctionBody(settings, "dropOptions"), "[0,8,16,24,34,48,64,80,100,120]") &&
			Has(FunctionBody(settings, "dropOptions"), "this.includeCurrent(param1,out);") &&
			Has(FunctionBody(settings, "includeCurrent"), "if(this.dropIndex(param1,param2) >= 0) { return; }") &&
			Has(FunctionBody(settings, "includeCurrent"), "param2.splice(i,0,row);") &&
			Has(FunctionBody(settings, "paintDrop"), "k.icon(g,\"chevD\","),
		"every value box opens a menu of options, including a stored value between the usual steps, and L/R steps through the same options");
}

// Purpose: the rules behind the fixes for the in-game feedback on plugin 0.2.0.0: a
//    refused assignment says why, a mod's file name with ordinary punctuation is a
//    usable key, column widths are a checked setting, and the movie's new input paths
//    write only when something changed and run nothing per frame.
// Inputs: the shipbuilder folder. Outputs: Expect lines.
// Dependencies: hsb_makers.h, hsb_settings.h, the movie sources, tools/subset_exo2.py.
//    The layout and input behavior itself is run by tests/builder_ui_test.js and
//    tests/parts_view_test.js; this pins the plugin side and the two sides to each other.
static void CheckFeedback(const fs::path& repo, const fs::path& root)
{
	// A plugin file name: any plain file name, never a path.
	using hsb::maker_detail::PlainPlugin;
	Expect(PlainPlugin("Starfield.esm") && PlainPlugin("My Ship Parts.esm") && PlainPlugin("Hab-Pack_v2.esl"), "the file names accepted before still are");
	Expect(PlainPlugin("Captain's Habs.esm") && PlainPlugin("Parts (Extended).esm") && PlainPlugin("Hull & Bay.esm") && PlainPlugin("A+B, C.esp") &&
			PlainPlugin("[New] Decks!.esm") && PlainPlugin("50% more #1 @home.esm"),
		"a mod file named with an apostrophe, parentheses, an ampersand, a plus, a comma or brackets is a plugin name");
	Expect(!PlainPlugin("") && !PlainPlugin(".") && !PlainPlugin("..") && !PlainPlugin("../nope.esm") && !PlainPlugin("..\\nope.esm") &&
			!PlainPlugin("C:nope.esm") && !PlainPlugin("a/b.esm") && !PlainPlugin("a|b.esm") && !PlainPlugin("a*.esm") && !PlainPlugin("a?.esm") &&
			!PlainPlugin("a\"b.esm") && !PlainPlugin("a<b>.esm") && !PlainPlugin(std::string(81, 'a')) && PlainPlugin(std::string(80, 'a')) &&
			!PlainPlugin(std::string("a\tb.esm")) && !PlainPlugin(std::string("a\nb.esm")) && !PlainPlugin(std::string("a\x7F.esm")) &&
			!PlainPlugin("caf\xC3\xA9.esm") && !PlainPlugin(std::string("a\0b.esm", 7)),
		"a path, a name Windows forbids, a control character, a non-ASCII byte and a name over 80 are refused");
	{
		// The whole way: such a name is read from a maker file, found again by form, and
		// written back as valid JSON that reads the same.
		hsb::MakerTable table;
		const auto read = hsb::MergeMakerText(
			R"({"parts":[{"plugin":"Captain's Habs (v2) & Bays.esm","form":"00000ABC","maker":"Deimos","subtype":"Bunks"},{"plugin":"..\\up.esm","form":"00000001","maker":"Deimos"}]})",
			table);
		const hsb::MakerHit hit = hsb::FindMaker(table, "Captain's Habs (v2) & Bays.esm", 0xABCu, "");
		Expect(read.parsed && hit.found && hit.label == "Deimos" && hit.subtype == "Bunks" && table.byForm.size() == 1,
			"a part of a mod with such a file name keeps its maker and tag, and the path beside it is dropped");
		const std::string text = hsb::WriteMakerText(table);
		hsb::MakerTable again;
		Expect(hsb::MergeMakerText(text, again).parsed && hsb::FindMaker(again, "Captain's Habs (v2) & Bays.esm", 0xABCu, "").label == "Deimos",
			"and the file written for it reads back the same");
	}

	// Why an assignment was not stored.
	const std::vector<std::pair<hsb::AssignFail, std::string>> reasons = {
		{ hsb::AssignFail::Closed, "closed" }, { hsb::AssignFail::Files, "files" }, { hsb::AssignFail::Line, "line" },
		{ hsb::AssignFail::Form, "form" }, { hsb::AssignFail::Plugin, "plugin" }, { hsb::AssignFail::Store, "store" } };
	const std::string browser = ReadFile(root / "actionscript" / "HsbBrowser.as");
	const std::string failText = FunctionBody(browser, "assignFailText", "internal");
	bool words = true;
	for (const auto& [why, word] : reasons) {
		const std::string reply = hsb::AssignFailReply(why);
		// The movie reads "fail " and then lower-case letters, at most 12.
		bool letters = !word.empty() && word.size() <= 12;
		for (const char ch : word) letters = letters && ch >= 'a' && ch <= 'z';
		if (std::string(hsb::AssignFailWord(why)) != word || reply != "fail " + word || !letters || reply.rfind("ok", 0) == 0 ||
				!Has(failText, "\"" + word + "\":\"Not saved")) {
			words = false;
		}
	}
	Expect(words, "every refusal has its own word, is never read as ok, and the movie has a sentence for it");
	const std::string plugin = ReadFile(root / "src" / "probe.cpp");
	const std::string store = CppBody(plugin, "std::string StoreAssignments(");
	Expect(!store.empty() && !Has(store, "return \"fail\";") &&
			InOrder(store, { "refuse(hsb::AssignFail::Closed", "refuse(hsb::AssignFail::Files", "refuse(hsb::AssignFail::Line",
				"badPlugin > 0 ? hsb::AssignFail::Plugin : hsb::AssignFail::Form", "refuse(hsb::AssignFail::Store" }) &&
			Has(store, "Fact(\"assign\", \"not stored why=\"") && Has(store, "return hsb::AssignFailReply(why);"),
		"the plugin answers every refused assignment with its reason and queues one log line for it");
	Expect(CountOf(store, "Fact(") == 2 && !Has(store, "edit.name +") && !Has(store, "item.plugin +") && !Has(store, "+ plugin"),
		"the assign log lines hold counts and a reason word, never a part or file name");
	const std::string save = FunctionBody(browser, "saveAssign", "internal");
	Expect(InOrder(save, { "this.assignFail = \"\";", "var back:String = this.hsb.callDll(\"assign\", param1.join(\"\\n\"));", "this.assignFail = failWord(back);",
				"this.hsb.note(\"ASSIGN not stored why=\" + this.assignFail", "return false;", "try", "catch(", "return true;" }),
		"a stored save answers yes even when the list refresh after it faults, and a refused one keeps its reason");
	const std::string assign = ReadFile(root / "actionscript" / "HsbAssign.as");
	Expect(Has(FunctionBody(assign, "write"), "else { this.saveFailed(\"save\"); }") && Has(FunctionBody(assign, "clearPart"), "else { this.saveFailed(\"reset\"); }") &&
			InOrder(FunctionBody(assign, "saveFailed"), { "this.failText = browser != null ? browser.assignFailText()", "this.hsb.note(\"ASSIGN \" + param1 + \" failed why=\"", "this.paint();" }) &&
			Has(FunctionBody(assign, "onAct", "override internal"), "if(param1 == \"cancel\") { this.hsb.closePop(this,false); return; }") &&
			Has(FunctionBody(assign, "categories"), "if(this.catChoices != null) { return this.catChoices; }"),
		"the Assign panel shows why a save failed, Cancel always closes it, and its category list is read once");

	// Column widths: a checked setting, saved under "<tab>_ColW".
	Expect(hsb::ValidWidthValue("massw90") && hsb::ValidWidthValue("hullw48,massw220,valuew130") && hsb::ValidWidthValue("ww48") &&
			hsb::ValidWidthValue("a1w100,b2w100,c3w100,d4w100,e5w100,f6w100,g7w100,h8w100"),
		"a width list is up to eight entries of id, w and a width");
	Expect(!hsb::ValidWidthValue("") && !hsb::ValidWidthValue("mass") && !hsb::ValidWidthValue("massw") && !hsb::ValidWidthValue("w90") &&
			!hsb::ValidWidthValue("massw47") && !hsb::ValidWidthValue("massw221") && !hsb::ValidWidthValue("massw0090") && !hsb::ValidWidthValue("massw-90") &&
			!hsb::ValidWidthValue("massw90,") && !hsb::ValidWidthValue(",massw90") && !hsb::ValidWidthValue("mass w90") && !hsb::ValidWidthValue("ma.ssw90") &&
			!hsb::ValidWidthValue("massw90;valuew90") && !hsb::ValidWidthValue(std::string(33, 'a') + "w90") && hsb::ValidWidthValue(std::string(32, 'a') + "w90") &&
			!hsb::ValidWidthValue("a1w100,b2w100,c3w100,d4w100,e5w100,f6w100,g7w100,h8w100,i9w100") && !hsb::ValidWidthValue("massw90\nx"),
		"a width outside 48 to 220, a ninth entry, a long id and any other text are refused");
	Expect(Accepts("Columns", "Habs_ColW", "", "", 1) && Accepts("Columns", "Habs_ColW", "massw90,valuew130", "massw90,valuew130", 0) &&
			!Accepts("Columns", "Habs_ColW", "Value,Mass") && !Accepts("Columns", "Habs_ColW", "massw999") && !Accepts("Columns", "Habs_ColW", "massw90=1") &&
			Accepts("Columns", (std::string(32, 'a') + "_ColW").c_str(), "massw90", "massw90", 0) && !Accepts("Columns", (std::string(33, 'a') + "_ColW").c_str(), "massw90") &&
			!Accepts("Columns", "_ColW", "massw90") && !Accepts("Columns", "Ha_bs_ColW", "massw90") && !Accepts("Columns", "Habs_ColW_ColW", "massw90") &&
			!Accepts("Columns", "Habs_colw", "massw90") && !Accepts("Columns", "Habs_Sort", "Value-") && !Accepts("Columns", "Habs_", "Value") &&
			!Accepts("Columns", "constructor_ColW", "massw90"),
		"the settings whitelist takes a width list under a tab's width key, and an underscore nowhere else");
	// A tab key cannot hold the width suffix, so no tab's own key is a width key.
	Expect(hsb::kWidthKeySuffix == "_ColW" && !hsb::AlnumSpan(hsb::kWidthKeySuffix, hsb::kMaxColumnKey) && hsb::kMaxColumnKey == hsb::kMaxTabKey + 4 &&
			Has(FunctionBody(ReadFile(root / "actionscript" / "HsbPillModel.as"), "tabKey", "internal static"), "while(i < src.length && out.length < " + std::to_string(hsb::kMaxTabKey) + ")") &&
			Has(FunctionBody(ReadFile(root / "actionscript" / "HsbPillModel.as"), "tabKey", "internal static"),
				"if((c >= \"a\" && c <= \"z\") || (c >= \"A\" && c <= \"Z\") || (c >= \"0\" && c <= \"9\")) { out += c; }"),
		"the width suffix has a character the movie never puts in a tab key");
	// A tab whose key ends in ColW ("Deck ColW") saves a column set, a sort and widths.
	Expect(Accepts("Columns", "DeckColW", "Value,Mass", "Value,Mass", 0) && Accepts("Columns", "DeckColWSort", "Value-", "Value-", 0) &&
			Accepts("Columns", "DeckColW_ColW", "massw90", "massw90", 0) && !Accepts("Columns", "DeckColW_ColW", "Value,Mass") &&
			Accepts("Columns", (std::string(28, 'a') + "ColW").c_str(), "Value,Mass", "Value,Mass", 0),
		"a tab whose key ends in ColW keeps a column set, a sort and widths of its own");
	// A file from the first key form: "<tab>ColW" with a width list still loads.
	Expect(Accepts("Columns", "HabsColW", "", "", 1) && Accepts("Columns", "HabsColW", "massw90,valuew130", "massw90,valuew130", 0) &&
			Accepts("Columns", (std::string(32, 'a') + "ColW").c_str(), std::string(32, 'b').append("w90").c_str()) &&
			!Accepts("Columns", (std::string(33, 'a') + "ColW").c_str(), "massw90") && !Accepts("Columns", "HabsColW", "massw90=1") &&
			!Accepts("Columns", "HabsColW", "massw90,") && !Accepts("Columns", "HabsColW", "mass w90") &&
			!Accepts("Columns", "Habs", std::string(33, 'b').append("w90").c_str()) && !Accepts("Columns", "HabsSort", "massw90,valuew130"),
		"widths saved under the first key form are still accepted, and only under a key of that form");
	{
		const std::string old = "[Columns]\nHabs=Value,Mass\nHabsColW=massw90,valuew130\nHabsSort=Value-\n";
		const auto rows = hsb::SectionSettings(old, "Columns");
		Expect(rows.size() == 3 && rows[1].key == "HabsColW" && rows[1].value == "massw90,valuew130", "an old file's width line is read as it was");
		// What the movie sends on the next width save: the old key cleared, the new key set.
		hsb::Setting drop, keep;
		Expect(hsb::ParseSetBody("Columns.HabsColW=", drop) && hsb::ParseSetBody("Columns.Habs_ColW=massw120,valuew130", keep) &&
				hsb::MergeSettings(old, { drop, keep }) == "[Columns]\nHabs=Value,Mass\nHabsSort=Value-\nHabs_ColW=massw120,valuew130\n",
			"the next width save moves the line to the new key");
		const auto after = hsb::SectionSettings(hsb::MergeSettings(old, { drop, keep }), "Columns");
		Expect(after.size() == 3 && after[2].key == "Habs_ColW" && after[2].value == "massw120,valuew130", "and the new line is read back");
	}
	Expect(Accepts("Columns", "Habs", "Value,Mass", "Value,Mass", 0) && !Accepts("Columns", "Habs", "massw90,valuew130x,") &&
			Accepts("Columns", "ColW", "Value,Mass", "Value,Mass", 0) && Accepts("Columns", "HabsSort", "Value-", "Value-", 0),
		"a column set and a sort are checked as before");
	Expect(Has(browser, "private static const COL_MIN:Number = " + std::to_string(hsb::kMinColumnWidth) + ";") &&
			Has(browser, "private static const COL_MAX:Number = " + std::to_string(hsb::kMaxColumnWidth) + ";") &&
			Has(browser, "internal static const WIDTH_KEY:String = \"" + std::string(hsb::kWidthKeySuffix) + "\";") &&
			Has(browser, "internal static const OLD_WIDTH_KEY:String = \"" + std::string(hsb::kOldWidthKeySuffix) + "\";") &&
			Has(browser, "private static const MAX_SAVED_WIDTHS:int = " + std::to_string(hsb::kMaxColumns) + ";"),
		"the movie's width limits and key are the plugin's");
	const std::string move = FunctionBody(browser, "onMove", "override internal");
	const std::string release = FunctionBody(browser, "onRelease", "override internal");
	Expect(!move.empty() && !Has(move, "setSetting") && !Has(move, "saveSettings") && !Has(move, "callDll") &&
			InOrder(move, { "if(this.widthDrag == null) { return; }", "if(units != Number(this.widthDrag.units))", "this.invalidate();" }) &&
			InOrder(release, { "if(Number(drag.units) == Number(drag.start)) { return; }", "this.hsb.setSetting(\"Columns\",key,text);", "this.hsb.saveSettings();" }) &&
			CountOf(release, "saveSettings") == 1,
		"a divider drag repaints only when the width changes and saves once, on a release that changed it");

	// Key labels: the movie's rule for what the label face can show is the font subset's.
	const std::string kit = ReadFile(root / "actionscript" / "HsbKit.as");
	const std::string hub = ReadFile(root / "actionscript" / "HorizonShipBuilder.as");
	const std::string subset = ReadFile(repo / "tools" / "subset_exo2.py");
	Expect(Has(subset, "for cp in range(0x0020, 0x007F):") && Has(subset, "for cp in range(0x00A0, 0x0100):") && Has(subset, "for cp in range(0x0100, 0x0180):") &&
			Has(subset, "for cp in range(0x2000, 0x2070):") && Has(subset, "0x20AC, 0x2122, 0x2212,") &&
			Has(FunctionBody(kit, "capDrawable", "internal static"),
				"(c >= 0x20 && c <= 0x7E) || (c >= 0xA0 && c <= 0x17F) || (c >= 0x2000 && c <= 0x206F) || c == 0x20AC || c == 0x2122 || c == 0x2212;"),
		"the key cap's list of characters the face has is the font subset's");
	Expect(InOrder(FunctionBody(kit, "keycap", "internal"), { "var shapes:Array = capShapes(param4);", "if(shapes != null)", "this.icon(g,String(shapes[n])", "this.put(tf,capWords(param4));" }) &&
			InOrder(FunctionBody(hub, "pcLabel", "private static"), { "if(PC_ARROWS[param1] != null) { return String(PC_ARROWS[param1]); }", "HsbKit.capDrawable(text)" }) &&
			Has(hub, "\"Left\":\"\\u2190\",\"Right\":\"\\u2192\",\"Up\":\"\\u2191\",\"Down\":\"\\u2193\"") &&
			Has(FunctionBody(hub, "paintHints"), "var cap:String = this.keyName(String(hint.sEvent));") &&
			Has(FunctionBody(hub, "paintHints"), "k.keycap(b,x,(h - k.u(22)) / 2,String(it.cap),HsbKit.LABEL)"),
		"a hint's key comes from the control map and is drawn as a shape when the face has no character for it");

	// Nothing new runs per frame or reads a file (ScanTree already refuses a timer in any
	// source file).
	bool quiet = true;
	for (const char* name : { "HsbColumns.as", "HsbColors.as", "HsbAssign.as", "HsbKit.as" }) {
		const std::string body = ReadFile(root / "actionscript" / name);
		if (body.empty() || Has(body, "ENTER_FRAME") || Has(body, "URLLoader")) quiet = false;
	}
	const std::string columns = ReadFile(root / "actionscript" / "HsbColumns.as");
	Expect(quiet && Has(columns, "override internal function onWheel(") && Has(FunctionBody(columns, "scrollAvail"), "if(to == this.availAt) { return false; }") &&
			!Has(columns, "saveSettings") && !Has(columns, "callDll"),
		"the column chooser scrolls on input only, repaints only when the window moved, and writes nothing while scrolling");
	Expect(InOrder(FunctionBody(browser, "openMoved"), { "this.movedSel = ", "HsbDialog.menuLater(" }) && Has(FunctionBody(browser, "moveBack"), "this.saveAssign([") &&
			Has(FunctionBody(browser, "availableColumns", "internal"), "return uniqueIds(out);") && Has(FunctionBody(browser, "columnLabel", "internal"), "\"tag\":\"Tag\""),
		"a moved part opens its menu in place, a move back is one assignment, and the column list has Tag and no repeats");

	// Review fixes. Accept on the Assign panel acts on the focused control.
	Expect(InOrder(FunctionBody(assign, "onKey", "override internal"), { "if(param1 == \"ok\")", "if(this.focusId == \"cancel\") { this.hsb.closePop(this,false); }",
				"else if(this.focusId == \"clear\") { this.clearPart(); }", "else { this.save(); }" }) &&
			Has(FunctionBody(assign, "onAct", "override internal"), "if(param1 == \"clear\") { this.clearPart(); return; }"),
		"Accept on the Assign panel's Reset resets the part, as a press on Reset does");

	// The keys reach the Moved-here rows: a Down step, offered to the browser only while
	// nothing of Horizon's holds the input, from in front of the game's list (its arrow
	// key, the stick) or from the user event chain, where it takes two presses.
	const std::string step = FunctionBody(browser, "keyStep", "internal");
	Expect(InOrder(FunctionBody(hub, "browserStep", "internal"), { "if(this.browser == null) { return false; }", "if(this.browser.stepEcho(param1)) { return true; }",
				"if(this.browser.sessionHeld)", "if(this.capturing() || !this.shown(\"Browser\") || this.folded(\"Browser\") || !this.hotkeysAllowed()) { return false; }", "return this.browser.keyStep(param1,param2);",
				"!this.browser.movedListed || this.capturing() || !this.shown(\"Browser\") || this.folded(\"Browser\") || !this.hotkeysAllowed()", "return this.browser.keyStep(param1,param2);" }) &&
			Has(browser, "internal function get movedListed():Boolean\n      {\n         return this.movedShown > 0;\n      }") &&
			InOrder(step, { "param1 > 0 && this.movedShown > 0 && this.keyRow.length == 0 && this.visible && !this.readOnly && !this.grid && this.lap == null",
				"var at:Number = this.gameRow();", "var wrapped:Boolean = !param2 && at != last && this.endArmed == String(last) && at == this.firstGameRow();", "if(at != last && !wrapped)",
				"if(!param2 && this.endArmed != String(last))", "return false;", "this.keyRow = String(first.formId);", "this.stepTaken(1);", "this.syncPause();", "return true;" }) &&
			!Has(step, "this.hsb.send(") && !Has(step, "callDll") && !Has(step, "selectedIndex") && !Has(step, "refeed") && !Has(step, "onListEntrySelected") &&
			!Has(FunctionBody(browser, "movedKey"), "this.hsb.send(") && !Has(FunctionBody(browser, "movedKey"), "callDll") && !Has(FunctionBody(browser, "movedKey"), "refeed"),
		"a Down at the end of the game's rows moves the keys to the Moved-here rows without a game call");
	Expect(InOrder(FunctionBody(browser, "onKey", "override internal"), { "if(this.grid) { return this.gridKey(param1); }", "if(this.keyRow.length > 0) { return this.movedKey(param1); }" }) &&
			InOrder(FunctionBody(browser, "movedKey"), { "if(param1 == \"ok\")", "this.openMoved(here,true);", "if(to == null)", "if(dir < 0) { this.endKeys(\"up\"); }" }) &&
			InOrder(FunctionBody(browser, "endKeys", "internal"), { "var held:Boolean = this.keyRow.length > 0;", "this.keyRow = \"\";",
				"if(held || (this.pausedList != null && !this.fedEmpty)) { this.syncPause(); }", "if(!held) { return; }", "this.hsb.note(\"MOVED keys off why=\" + param1);" }) &&
			InOrder(FunctionBody(browser, "onPress", "override internal"), { "this.endKeys(\"press\");", "if(param1 == null || String(param1.id) != \"colsize\"" }) &&
			Has(FunctionBody(hub, "onPointer"), "this.browser.releaseKeys(\"press outside\");") &&
			CountOf(FunctionBody(browser, "rebuild"), "this.checkKeyRow();") == 3 &&
			InOrder(FunctionBody(browser, "syncList"), { "var armed:String = this.endArmed;", "this.endKeys(\"list\");", "if(armed.length > 0 && armed != id && idNum == this.firstGameRow()) { this.endArmed = armed; }" }) &&
			Has(FunctionBody(browser, "onParts", "internal"), "this.endKeys(\"hidden\");") && Has(FunctionBody(browser, "onParts", "internal"), "this.endKeys(\"tab\");"),
		"on a Moved-here row Accept opens its menu, and Up, a press, a rebuilt list, a moved selection, a tab change or a hidden palette give the keys back");
	// The game list's input switch has one writer. It follows both reasons for a pause
	// (no game rows on the tab, the keys on a Moved-here row), lifts a pause from the
	// clip it was set on, and tries again later when that write failed.
	const std::string pause = FunctionBody(browser, "syncPause");
	const std::string refeed = FunctionBody(browser, "refeed");
	Expect(InOrder(pause, { "var want:Boolean = this.fedEmpty || this.keyRow.length > 0 || this.sessionHold;", "var list:Object = this.nativeList();",
				"if(this.pausedList != null && (!want || this.pausedList != list))", "this.pausedList.disableInput = false;", "this.pausedList = null;",
				"if(!want || list == null) { return; }", "list.disableInput = true;", "this.pausedList = list;" }) &&
			CountOf(browser, "disableInput = ") == 2 && !Has(browser, "pauseGameList") &&
			InOrder(refeed, { "if(entries.length == 0)", "this.fedEmpty = true;", "this.syncPause();", "return;", "if(this.fedEmpty)", "this.fedEmpty = false;", "this.syncPause();",
				"list.InitializeEntries(entries);", "list.visible = was;", "if(this.keyRow.length > 0) { this.syncPause(); }" }) &&
			InOrder(step, { "this.keyRow = String(first.formId);", "this.syncPause();" }) &&
			InOrder(FunctionBody(browser, "checkKeyRow"), { "if(this.keyRow.length == 0)", "if(this.pausedList != null && !this.fedEmpty) { this.syncPause(); }", "return;" }),
		"the game list's pause is written in one place, survives a feed while the keys are on a Moved-here row, and is lifted again after a failed write");
	// Stepping aside never runs the browser's paint, so it gives the keys back itself.
	Expect(InOrder(FunctionBody(hub, "standDown"), { "if(this.stoodDown) { return; }", "this.stoodDown = true;", "if(this.browser != null) { this.browser.endKeys(\"stand down\"); }", "this.cover(" }) &&
			InOrder(FunctionBody(hub, "callbackDown", "public"), { "if(this.callbackHeld) { return; }", "this.callbackHeld = true;", "if(this.browser != null) { this.browser.endKeys(\"callback\"); }", "this.cover(" }) &&
			InOrder(FunctionBody(hub, "adapt"), { "if(this.conflict)", "this.standDown();", "return;", "if(this.callbackHeld) { return; }", "this.paintDirty();" }),
		"standing down for another ship builder, or losing the native callback, gives the keys back and lifts the list's pause");
	// The list's arrow key is heard on the list's parent in the capture phase, which runs
	// before the list's own handler; one listener per clip, nothing per frame.
	const std::string listKey = FunctionBody(browser, "onListKey");
	Expect(InOrder(FunctionBody(browser, "watchList"), { "if(param1 == null || param1 == this.watchedList) { return; }", "host = param1.parent;", "if(host == this.keyHost) { return; }",
				"if(this.keyHost != null && this.keyHeard != null)", "this.keyHost.removeEventListener(KEY_PRESS,this.keyHeard,true);", "this.keyHost.removeEventListener(KEY_RELEASE,this.keyHeard,true);",
				"this.keyHost = null;", "if(host == null) { return; }",
				"host.addEventListener(KEY_PRESS,this.keyHeard,true,0,true);", "host.addEventListener(KEY_RELEASE,this.keyHeard,true,0,true);", "this.keyHost = host;" }) &&
			CountOf(browser, "removeEventListener(") == 2 && Has(browser, "private static const KEY_RELEASE:String = \"keyUp\";") && Has(browser, "private static const ENTER_KEY:uint = 13;") &&
			Has(browser, "private static const KEY_PRESS:String = \"keyDown\";") && Has(browser, "private static const ARROW_UP:uint = 38;") && Has(browser, "private static const ARROW_DOWN:uint = 40;") &&
			InOrder(listKey, { "if(code != ARROW_DOWN && code != ARROW_UP) { return; }",
				"if(this.sessionHold) { this.heldStep(code == ARROW_DOWN ? 1 : -1); param1.stopImmediatePropagation(); return; }",
				"if(this.keyRow.length > 0 || this.hsb.browserStep(code == ARROW_DOWN ? 1 : -1,true)) { param1.stopImmediatePropagation(); }" }) &&
			InOrder(listKey, { "if(String(param1.type) == KEY_RELEASE)", "if(code == ENTER_KEY && this.acceptKey()) { param1.stopImmediatePropagation(); }", "return;",
				"if(code != ARROW_DOWN && code != ARROW_UP) { return; }" }) &&
			CountOf(listKey, "stopImmediatePropagation") == 3 && !Has(listKey, "TURN_FRAMES") && !Has(listKey, "stepAt") &&
			CountOf(browser, "addEventListener(") == 3 && !Has(browser, "ENTER_FRAME"),
		"the Down arrow on the last game row is taken before the list wraps, by one key-press and one key-release listener on one parent and no frame listener; an arrow is kept from the list only while the keys are held or the step is Horizon's, and a release only when it is Enter and the part menu takes it");
	// One press can arrive by more than one road (the plugin's key token, the user event,
	// the stick, the list's arrow key): every step down or up is stamped, and the same
	// step again inside the window is not taken, as for Accept and Cancel. The token,
	// the event and the stick all end in movedKey.
	const std::string movedKey = FunctionBody(browser, "movedKey");
	Expect(Has(browser, "private static const TURN_FRAMES:int = 6;") && Has(hub, "private static const DOUBLE_FRAMES:int = 6;") &&
			InOrder(FunctionBody(browser, "stepEcho", "internal"), { "var echo:Boolean = param1 == this.stepDir && this.hsb.frame() - this.stepAt < TURN_FRAMES;",
				"if(echo && this.hsb.debugging) { this.hsb.note(\"MOVED step dir=\" + param1 + \" echo=1\"); }", "return echo;" }) &&
			InOrder(FunctionBody(browser, "stepTaken"), { "this.stepAt = this.hsb.frame();", "this.stepDir = param1;", "if(this.hsb.debugging) { this.hsb.note(\"MOVED step dir=\" + param1 + \" echo=0\"); }" }) &&
			InOrder(movedKey, { "if(param1 != \"up\" && param1 != \"down\") { return true; }", "var dir:int = param1 == \"down\" ? 1 : -1;", "if(this.stepEcho(dir)) { return true; }", "this.stepTaken(dir);",
				"var to:Object = this.movedNear(this.keyRow,dir);", "if(dir < 0) { this.endKeys(\"up\"); }", "this.keyRow = String(to.formId);" }) &&
			!Has(browser, "movedLeaves") && !Has(movedKey, "Array") && !Has(movedKey, "[]") && !Has(step, "[]") && !Has(FunctionBody(browser, "movedNear"), "[]") && !Has(FunctionBody(browser, "movedNear"), "push(") &&
			CountOf(movedKey, "this.stepTaken(") == 1 && CountOf(browser, "this.stepTaken(") == 2 && !Has(browser, "keysTurn") &&
			InOrder(FunctionBody(browser, "stickStep", "internal"), { "if(this.keyRow.length == 0) { return; }", "this.movedKey(param1 > 0 ? \"down\" : \"up\");" }) &&
			Has(FunctionBody(hub, "padEvent"), "if(this.browserKeys() && map[param1] != null) { this.browser.onKey(String(map[param1])); }") &&
			Has(FunctionBody(hub, "onKey"), "this.browser.onKey(param1);"),
		"a Down or Up that arrives by two or three roads takes one step, into, on and out of the Moved-here rows");
	const std::string dialog = ReadFile(root / "actionscript" / "HsbDialog.as");
	Expect(InOrder(FunctionBody(browser, "openMoved"), { "HsbDialog.menuLater(", "self.anchorMoved(param9,formId);", "if(param8) { param9.focusFirst(); }" }) &&
			CountOf(browser, "this.openMoved(") == 2 && Has(FunctionBody(browser, "onAct", "override internal"), "if(movedPick != null) { this.openMoved(movedPick); }") &&
			InOrder(FunctionBody(dialog, "focusFirst", "internal"), { "if(this.focusAt >= 0) { return; }", "this.moveFocus(1);" }) &&
			!Has(FunctionBody(dialog, "menu", "private static"), "focusFirst") && !Has(FunctionBody(dialog, "menu", "private static"), "moveFocus") &&
			!Has(FunctionBody(dialog, "menuLater", "internal static"), "focusFirst"),
		"the moved-part menu focuses its first row only when a key or the controller asked, and other menus open as before");
	for (const char* name : { "keyStep", "movedKey", "movedNear", "endKeys", "stickStep", "stepEcho", "onListKey", "checkKeyRow", "showMoved", "syncPause" }) {
		const std::string access = std::string(name) == "keyStep" || std::string(name) == "endKeys" || std::string(name) == "stickStep" || std::string(name) == "stepEcho" ? "internal" : "private";
		const std::string body = FunctionBody(browser, name, access);
		Expect(!body.empty() && !Has(body, ".name") && !Has(body, "findName"), std::string("no part name is read or logged in ") + name);
	}

	// A button name is a label only when the key cap can show it.
	Expect(InOrder(FunctionBody(hub, "pcLabel", "private static"), { "var capital:String = param1.toUpperCase();", "if(HsbKit.capDrawable(capital)) { return capital; }", "return shownOrNone(param1);" }) &&
			!Has(FunctionBody(hub, "pcLabel", "private static"), "return param1;") && !Has(FunctionBody(hub, "pcLabel", "private static"), "return param1.toUpperCase();") &&
			Has(FunctionBody(hub, "padLabel", "private static"), "return shownOrNone(") &&
			Has(FunctionBody(hub, "shownOrNone", "private static"), "return HsbKit.capDrawable(param1) ? param1 : \"\";"),
		"a button name outside the label face is never returned as a key label");

	// The readme tells a tester what to look for and names the same keys and log lines.
	const std::string readme = ReadFile(root / "README_P0.md");
	Expect(Has(readme, "`<tab>" + std::string(hsb::kWidthKeySuffix) + "`") && Has(readme, "from " + std::to_string(hsb::kMinColumnWidth) + " to " + std::to_string(hsb::kMaxColumnWidth) + " units") &&
			Has(readme, "`ASSIGN not stored why=<closed|files|line|form|plugin|store|none> lines=<n>`") && Has(readme, "`FACT assign | not stored why=") &&
			Has(readme, "Move back to its own tab") && Has(readme, "a key cap draws those as shapes") && Has(readme, "up to 80 printable ASCII characters"),
		"the readme describes the widths key, the assign reasons, the moved-part menu, the key caps and the plugin name rule");
	Expect(Has(readme, "One press is one step, whichever roads it arrives by.") && Has(readme, "the same step again within six frames is not taken") &&
			Has(readme, "`MOVED step dir=<1|-1> echo=<0|1>`") && Has(readme, "|list|gone|stand down|callback>`") &&
			Has(readme, "The list's input switch (`disableInput`) has one writer") && Has(readme, "the second Down still moves the keys") &&
			Has(readme, "moves exactly one row, never two") && Has(readme, "does not also move the list one row up") &&
			Has(readme, "see `Habs_ColW` written and the old line gone") && Has(readme, "without a cap and without an empty box") &&
			Has(readme, "Accept on Reset restores the shipped part") && !Has(readme, "One press that arrives by two roads acts once"),
		"the readme says one press is one step by every road, names the new log lines and carries the review's in-game checks");
}

// ---- a part with no id to save under -----------------------------------------------------------

// Purpose: the key a part is saved under. An Assign was refused with "this part has no
//    id to save under" on a mod's part. Checked here: the plugin reads a form id in
//    either sign, a carriage return in a field no longer ends a line, a part with no
//    plugin and form id is stored and found under its exact name, such a row survives
//    the file, files written before this still load, and the movie reads every game
//    id and builds every Assign line in one place.
// Inputs: the shipbuilder folder. Outputs: Expect results. Dependencies: hsb_makers.h
//    and the sources. The movie side is run by tests/parts_view_test.js (section 12).
// Author: Moragar. Last modified: 2026-12-10.
static void CheckPartKeys(const fs::path& root)
{
	// The form id field.
	Expect(hsb::ParseAssignId("21") == 21u && hsb::ParseAssignId("4261473980") == 0xFE00EEBCu && hsb::ParseAssignId("4294967295") == 0xFFFFFFFFu,
		"a decimal form id is read, up to 32 bits");
	Expect(hsb::ParseAssignId("-33493316") == 0xFE00EEBCu && hsb::ParseAssignId("-1") == 0xFFFFFFFFu && hsb::ParseAssignId("-2147483648") == 0x80000000u,
		"a negative id is the same 32 bits read as a signed number");
	Expect(hsb::ParseAssignId("") == 0u && hsb::ParseAssignId("0") == 0u && hsb::ParseAssignId("-0") == 0u && hsb::ParseAssignId("-") == 0u &&
			hsb::ParseAssignId("4294967296") == 0u && hsb::ParseAssignId("-2147483649") == 0u && hsb::ParseAssignId("12345678901") == 0u &&
			hsb::ParseAssignId("n:door") == 0u && hsb::ParseAssignId("12a") == 0u && hsb::ParseAssignId("1.5") == 0u && hsb::ParseAssignId(" 21") == 0u,
		"nothing, 0, a number out of range and any other text are no form id");
	Expect(hsb::AssignKeyEcho("n:door (stbd)") == "n:door (stbd)" && hsb::AssignKeyEcho(std::string("21\r")) == "21" && hsb::AssignKeyEcho("").empty() &&
			hsb::AssignKeyEcho(std::string(hsb::kAssignKeyCap + 1, 'a')).empty() && hsb::AssignKeyEcho(std::string(hsb::kAssignKeyCap, 'a')).size() == hsb::kAssignKeyCap,
		"the key is repeated without control characters, and a key past the cap is not taken");

	// One assignment line.
	{
		hsb::UserEdit edit;
		Expect(hsb::ParseAssignLine("167774209\tPDY\tHab\tDoors\tHabs\tDoor (Stbd)\tMTSC", edit) == hsb::AssignLineFault::None &&
				edit.id == 167774209u && edit.key == "167774209" && edit.maker == "PDY" && edit.type == "Hab" && edit.subtype == "Doors" &&
				edit.category == "Habs" && edit.name == "Door (Stbd)" && edit.setMaker && edit.setType && edit.setSubtype && edit.setCategory && !edit.reset,
			"a full line is read");
		Expect(hsb::ParseAssignLine("167774209\tPDY\tHab\t\t\tDoor (Stbd)\r\tMTSC", edit) == hsb::AssignLineFault::None && edit.name == "Door (Stbd)" &&
				hsb::ParseAssignLine("167774209\tPDY\r\tHab\t\t\tDoor\r (Stbd)\tMTSC\r", edit) == hsb::AssignLineFault::None && edit.maker == "PDY" &&
				edit.name == "Door (Stbd)" && edit.setMaker && edit.setCategory,
			"a carriage return in a field is dropped and does not end the line");
		Expect(hsb::ParseAssignLine("-33493316\tPDY\t\t\t\tShutter\tM", edit) == hsb::AssignLineFault::None && edit.id == 0xFE00EEBCu && edit.key == "-33493316",
			"a signed id is read and its key is repeated as it came");
		Expect(hsb::ParseAssignLine("n:door (stbd)\tPDY\tHab\t\t\tDoor (Stbd)\tMTSC", edit) == hsb::AssignLineFault::None && edit.id == 0u &&
				edit.key == "n:door (stbd)" && edit.name == "Door (Stbd)",
			"a key that is no form id is taken with the part's name");
		Expect(hsb::ParseAssignLine("21\t\t\t\t\tHab A\tR", edit) == hsb::AssignLineFault::None && edit.reset && !edit.setMaker &&
				hsb::ParseAssignLine("21\tPDY\t\t\t\tHab A\tM\textra\tfields", edit) == hsb::AssignLineFault::None && edit.setMaker && !edit.reset,
			"a reset line is read, and fields after the seventh are ignored");
		Expect(hsb::ParseAssignLine("21\tPDY\tHab\t\t\tHab A", edit) == hsb::AssignLineFault::Fields && hsb::ParseAssignLine("", edit) == hsb::AssignLineFault::Fields &&
				hsb::ParseAssignLine("n:x\tPDY\t\t\t\t\tM", edit) == hsb::AssignLineFault::Key && hsb::ParseAssignLine("0\tPDY\t\t\t\t\tM", edit) == hsb::AssignLineFault::Key &&
				hsb::ParseAssignLine("\tPDY\t\t\t\tHab A\tM", edit) == hsb::AssignLineFault::Key &&
				hsb::ParseAssignLine("21\tPDY\t\t\t\tHab A\t", edit) == hsb::AssignLineFault::Flags && hsb::ParseAssignLine("21\tPDY\t\t\t\tHab A\tx", edit) == hsb::AssignLineFault::Flags &&
				hsb::ParseAssignLine("21\t\t\t\t\tHab A\tM", edit) == hsb::AssignLineFault::Maker && hsb::ParseAssignLine("21\t \t\t\t\tHab A\tMT", edit) == hsb::AssignLineFault::Maker,
			"a short line, a line with neither an id nor a name, a line with no flag and a maker flag with no maker each have their own reason");
		Expect(hsb::ParseAssignLine("999\tPDY\t\t\t\t\tM", edit) == hsb::AssignLineFault::None && edit.name.empty(),
			"a form id needs no name");
	}

	// A maker request.
	{
		const auto asked = hsb::ParseMakerAsks("21\tHab A\nn:door (stbd)\tDoor (Stbd)\n-33493316\n\nabc\nn:x\n22\tTrailing  \r\n0\tZero Door\n", 512);
		Expect(asked.size() == 5 && asked[0].id == 21u && asked[0].key == "21" && asked[0].name == "Hab A" &&
				asked[1].id == 0u && asked[1].key == "n:door (stbd)" && asked[1].name == "Door (Stbd)" &&
				asked[2].id == 0xFE00EEBCu && asked[2].key == "-33493316" && asked[2].name.empty() &&
				asked[3].id == 22u && asked[3].name == "Trailing" && asked[4].id == 0u && asked[4].key == "0" && asked[4].name == "Zero Door",
			"a request line is a form id, with or without a name, or another key with a name; a line with neither is skipped");
		Expect(hsb::ParseMakerAsks("1\n2\n3\n4\n", 3).size() == 3 && hsb::ParseMakerAsks("", 512).empty() &&
				hsb::ParseMakerAsks("21\t" + std::string(300, 'x'), 512)[0].name.size() == hsb::kMakerNameCap,
			"the request is capped by count and a name by length");
	}

	// A part stored under its name.
	{
		hsb::MakerTable base;
		Expect(hsb::MergeMakerText(R"({"parts":[{"name":"Shipped Door","maker":"Deimos","type":"Hab"},{"plugin":"Starfield.esm","form":"00001234","name":"Bay A","maker":"Stroud"}]})", base).parsed,
			"a shipped list with a row by name and a row by form reads");
		hsb::MakerTable merged = base;
		hsb::MakerTable user;
		// A part nothing names: the edit starts empty.
		hsb::UserEdit edit;
		hsb::ParseAssignLine("n:door (stbd)\tPDY\tHab\tDoors\tHabs\tDoor (Stbd)\tMTSC", edit);
		hsb::MakerRecord row = hsb::NameKeyStart(merged, 0, edit.name, false);
		hsb::ApplyUserEdit(row, edit);
		Expect(row.nameKey && !row.hasLocal && hsb::StoreNameKey(user, merged, edit.name, row) && user.byName.count("Door (Stbd)") == 1 &&
				user.byForm.empty() && merged.byName["Door (Stbd)"].nameKey,
			"a part with no form key is stored under its exact name, in the user table and the merged one");
		Expect(!hsb::StoreNameKey(user, merged, "", row) && !hsb::StoreNameKey(user, merged, std::string(hsb::kMakerNameCap + 1, 'n'), row) &&
				!hsb::StoreNameKey(user, merged, "No Maker", hsb::MakerRecord{}),
			"no name, a name past the cap and a row with no maker are not stored");
		// Found again: by name alone, for a form the game cannot read, and for a readable form with no usable file name.
		const hsb::MakerHit byName = hsb::FindPartMaker(merged, "", 0, "Door (Stbd)", false);
		const hsb::MakerHit unread = hsb::FindPartMaker(merged, "", 0x0A000801u, "Door (Stbd)", false);
		const hsb::MakerHit keyless = hsb::FindPartMaker(merged, "", 0x0A000801u, "Door (Stbd)", true);
		Expect(byName.found && byName.label == "PDY" && byName.type == "Hab" && byName.subtype == "Doors" && byName.category == "Habs" &&
				unread.found && unread.label == "PDY" && keyless.found && keyless.category == "Habs",
			"it is found by that name: with no form id, with a form the game cannot read, and with a form whose file name is no key");
		Expect(!hsb::FindPartMaker(merged, "Other.esm", 0x0A000801u, "Door (Stbd)", true).found,
			"a part that has its own plugin and form id does not take the row of a part saved by name");
		Expect(!hsb::FindPartMaker(merged, "", 0x0A000801u, "Shipped Door", true).found && hsb::FindPartMaker(merged, "", 0x0A000801u, "Shipped Door", false).found,
			"a shipped row by name is taken as before: for a form the game cannot read, not for one it can");
		// An edit of one field keeps the others.
		hsb::ParseAssignLine("n:door (stbd)\t\t\t\tStructural\tDoor (Stbd)\tC", edit);
		row = hsb::NameKeyStart(merged, 0, edit.name, false);
		hsb::ApplyUserEdit(row, edit);
		hsb::StoreNameKey(user, merged, edit.name, row);
		const hsb::MakerHit moved = hsb::FindPartMaker(merged, "", 0, "Door (Stbd)", false);
		Expect(moved.label == "PDY" && moved.subtype == "Doors" && moved.category == "Structural", "a later edit of the category keeps the maker and the tag");
		// A shipped row by name is the start for a part the game cannot read.
		hsb::MakerRecord shippedStart = hsb::NameKeyStart(merged, 0, "Shipped Door", false);
		Expect(shippedStart.maker == "Deimos" && shippedStart.type == "Hab" && shippedStart.nameKey && hsb::NameKeyStart(merged, 0x0A000801u, "Shipped Door", true).maker.empty(),
			"the edit starts from the row the list shows for the part, and from nothing when it shows none");

		// A form row with the same name does not replace it, and a reset of that form leaves it.
		hsb::MakerRecord formRow;
		formRow.maker = "Stroud";
		formRow.partName = "Door (Stbd)";
		formRow.localId = 0x801u;
		formRow.hasLocal = true;
		const std::string formKey = hsb::FormKey("Other.esm", 0x801u);
		merged.byForm[formKey] = formRow;
		user.byForm[formKey] = formRow;
		hsb::KeepFormName(merged, formRow);
		hsb::KeepFormName(user, formRow);
		Expect(user.byName["Door (Stbd)"].maker == "PDY" && user.byName["Door (Stbd)"].nameKey, "a part saved by form with the same name leaves the row saved by name");
		hsb::MakerRecord plain;
		plain.maker = "Stroud";
		plain.partName = "Plain Part";
		hsb::KeepFormName(user, plain);
		Expect(user.byName.count("Plain Part") == 1 && !user.byName["Plain Part"].nameKey, "a form row's name is kept as before when no row is saved under it");
		user.byName.erase("Plain Part");

		// The file: written, read, written again.
		const std::string text = hsb::WriteMakerText(user);
		Expect(Has(text, "\"key\": \"name\"") && Has(text, "\"name\": \"Door (Stbd)\"") && Has(text, "\"plugin\": \"other.esm\"") &&
				InOrder(text, { "\"plugin\": \"other.esm\"", "\"key\": \"name\"" }),
			"the user file holds the row by form first and the row by name after it, marked");
		hsb::MakerTable again;
		Expect(hsb::MergeMakerText(text, again).parsed && again.byName.count("Door (Stbd)") == 1 && again.byName["Door (Stbd)"].nameKey &&
				again.byName["Door (Stbd)"].maker == "PDY" && again.byName["Door (Stbd)"].category == "Structural" && again.byForm.count(formKey) == 1 &&
				hsb::WriteMakerText(again) == text,
			"the file reads back the same and writes the same again: the row by name survives a form row of the same name with another maker");
		// The same file with the row by name first.
		hsb::MakerTable swapped;
		Expect(hsb::MergeMakerText(R"j({"parts":[{"key":"name","name":"Door (Stbd)","maker":"PDY"},{"plugin":"Other.esm","form":"00000801","maker":"Stroud","name":"Door (Stbd)"}]})j", swapped).parsed &&
				swapped.byName.count("Door (Stbd)") == 1 && swapped.byName["Door (Stbd)"].maker == "PDY" && swapped.byName["Door (Stbd)"].nameKey,
			"and in either order");
		// Loaded over the shipped list, as the plugin does at start.
		hsb::MakerTable loaded = base;
		for (const auto& item : again.byName) {
			hsb::MakerRecord over;
			const auto it = loaded.byName.find(item.first);
			if (it != loaded.byName.end()) over = it->second;
			hsb::OverlayRecord(over, item.second, it != loaded.byName.end());
			loaded.byName[item.first] = over;
		}
		Expect(hsb::FindPartMaker(loaded, "", 0, "Door (Stbd)", false).label == "PDY" && hsb::FindPartMaker(loaded, "", 0x0A000801u, "Door (Stbd)", true).category == "Structural",
			"after a restart the part is found by its name again");

		// Reset.
		hsb::ClearUserOverride(user, merged, base, formKey, "Door (Stbd)");
		Expect(user.byForm.count(formKey) == 0 && user.byName.count("Door (Stbd)") == 1 && merged.byName.count("Door (Stbd)") == 1,
			"a reset of the part saved by form leaves the row saved by name");
		hsb::ClearNameKey(user, merged, base, "Door (Stbd)");
		Expect(user.byName.count("Door (Stbd)") == 0 && merged.byName.count("Door (Stbd)") == 0 && !hsb::FindPartMaker(merged, "", 0, "Door (Stbd)", false).found,
			"a reset of the part saved by name drops its row");
		hsb::StoreNameKey(user, merged, "Shipped Door", hsb::NameKeyStart(merged, 0, "Shipped Door", false));
		hsb::ClearNameKey(user, merged, base, "Shipped Door");
		Expect(merged.byName.count("Shipped Door") == 1 && !merged.byName["Shipped Door"].nameKey && merged.byName["Shipped Door"].maker == "Deimos",
			"and puts the shipped row of that name back");
	}

	// A user file written before this change loads as it did.
	{
		hsb::MakerTable old;
		const auto read = hsb::MergeMakerText(
			"{\n  \"version\": 2,\n  \"parts\": [\n    {\n      \"plugin\": \"shipmod.esm\",\n      \"form\": \"00000ABC\",\n      \"maker\": \"Deimos\",\n"
			"      \"name\": \"Bay B\",\n      \"type\": \"Hab\",\n      \"subtype\": \"\",\n      \"category\": \"Test\"\n    }\n  ],\n  \"makers\": [\n    \"PDY\"\n  ]\n}\n", old);
		const hsb::MakerHit hit = hsb::FindPartMaker(old, "ShipMod.esm", 0xFE000ABCu, "Bay B", true);
		Expect(read.parsed && read.kept == 1 && hit.found && hit.label == "Deimos" && hit.category == "Test" && old.makers.size() == 1 &&
				!old.byName["Bay B"].nameKey && !Has(hsb::WriteMakerText(old), "\"key\""),
			"a user file from before loads the same, and is written back without a name row");
	}

	// The plugin uses them.
	const std::string plugin = ReadFile(root / "src" / "probe.cpp");
	const std::string store = CppBody(plugin, "std::string StoreAssignments(");
	Expect(Has(store, "hsb::ParseAssignLine(line, edit)") && Has(store, "auto end = text.find('\\n', at);") && !Has(store, "body[at] != '\\r'") &&
			!Has(store, "snprintf(idText") && CountOf(store, "reply += item.edit.key;") == 4,
		"the plugin reads each line with the header's reader, ends a line only at a line feed, and repeats each line's key in its answer");
	Expect(InOrder(store, { "if (edit.id != 0) {", "const FormRead read = ReadForm(edit.id);", "++noForm;", "plugin = OwningPlugin(read.form);",
				"if (plugin.empty() || !hsb::maker_detail::PlainPlugin(plugin)) {", "++badPlugin;", "plugin.clear();",
				"if (plugin.empty() && edit.name.empty()) continue;", "if (item.plugin.empty()) {", "hsb::ClearNameKey(g_makerUser, g_makerTable, g_makerBase, item.edit.name);",
				"hsb::NameKeyStart(g_makerTable, item.edit.id, item.edit.name, item.formRead);", "hsb::StoreNameKey(g_makerUser, g_makerTable, item.edit.name, std::move(named))",
				"const std::string key = hsb::FormKey(item.plugin, hsb::LocalFormId(item.edit.id));", "hsb::KeepFormName(g_makerTable, row);", "hsb::KeepFormName(g_makerUser, row);" }),
		"a part with no plugin and form id is stored under its name, and only a part with neither is refused");
	Expect(Has(store, "\" short=\"") && Has(store, "\" nokey=\"") && Has(store, "\" noflag=\"") && Has(store, "\" nomaker=\"") && Has(store, "\" byname=\""),
		"the log line of a refused batch counts which check turned its lines away, and a stored one counts the parts stored by name");
	const std::string makers = CppBody(plugin, "std::string ResolveMakers(");
	Expect(InOrder(CppBody(plugin, "MakerAnswer ResolveOneMaker("), { "const FormRead read = id != 0 ? ReadForm(id) : FormRead{};", "if (id == 0 || read.fault) {", "MakerFromTable(id, nullptr, name, false);",
				"const bool keyed = !plugin.empty() && hsb::maker_detail::PlainPlugin(plugin);", "MakerFromTable(id, keyed ? plugin.c_str() : nullptr, name, read.form != nullptr);" }) &&
			!Has(CppBody(plugin, "std::string ResolveMakers("), "ReadForm") && !Has(CppBody(plugin, "std::string ResolveMakers("), "ReadModuleKeywords"),
		"the job thread looks a part up by form and name, and the movie makers reply does no form read");
	Expect(!Has(plugin, "struct UserEdit") && !Has(plugin, "std::string CleanAssignField(") && !Has(plugin, "void ApplyUserEdit("),
		"the line reader lives in the header the tests run, not in the plugin file");

	// The movie reads a game id and builds a line in one place.
	const std::string browser = ReadFile(root / "actionscript" / "HsbBrowser.as");
	const std::string assign = ReadFile(root / "actionscript" / "HsbAssign.as");
	const std::string bulk = ReadFile(root / "actionscript" / "HsbBulk.as");
	const std::string hub = ReadFile(root / "actionscript" / "HorizonShipBuilder.as");
	Expect(CountOf(browser, "String(e.uFormID)") == 0 && CountOf(browser, "String(d.uFormID)") == 0 && CountOf(browser, "String(se.uFormID)") == 0 &&
			CountOf(browser, "Number(se.uFormID)") == 0 && CountOf(browser, "uint(Number(") == 0 &&
			CountOf(browser, "String(param1.uFormID)") == 1 && Has(FunctionBody(browser, "entryId"), "String(param1.uFormID)"),
		"no part of the browser turns a game id into text or a number on its own");
	const std::string entryId = FunctionBody(browser, "entryId");
	Expect(InOrder(entryId, { "if(param1 == null || param1.uFormID == null) { return \"\"; }", "var id:String = formText(param1.uFormID);", "if(id.length > 0) { return id; }",
				"oneLine(this.cleanText(param1.text)).toLowerCase()", "return key.length > 0 ? NAME_KEY + key : String(param1.uFormID);" }) &&
			InOrder(FunctionBody(browser, "formText", "internal static"), { "if(isNaN(n) || n != Math.floor(n) || n < -2147483648 || n > FORM_ID_MAX) { return \"\"; }",
				"if(n < 0) { n += FORM_ID_MAX + 1; }", "return n > 0 ? String(n) : \"\";" }) &&
			Has(browser, "internal static const NAME_KEY:String = \"n:\";") && Has(browser, "private static const PART_NAME_CAP:int = 96;"),
		"an entry's id is its form id, unsigned, or a name key when the game gives no usable id");
	Expect(Has(FunctionBody(browser, "syncList"), "var id:String = this.entryId(se);") && Has(FunctionBody(browser, "syncList"), "var idNum:Number = formNum(id);") &&
			Has(FunctionBody(browser, "gameRow"), "return formNum(this.entryId(se));") &&
			Has(FunctionBody(browser, "sendPreview"), "{\"uFormID\":uint(formNum(param1))}"),
		"the game's selection, and what the game is sent, go through the same id");
	const std::string line = FunctionBody(browser, "assignLine", "internal");
	Expect(InOrder(line, { "param1.formId != null && String(param1.formId).length > 0 ? String(param1.formId) : String(param1.id)",
				"oneLine(key) + \"\\t\" + oneLine(param2)", "this.partName(param1) + \"\\t\" + param6" }) &&
			Has(FunctionBody(browser, "oneLine", "internal static"), "param1.split(\"\\t\").join(\" \").split(\"\\n\").join(\" \").split(\"\\r\").join(\" \")") &&
			Has(FunctionBody(assign, "write"), "this.hsb.browser.assignLines(this.row,maker,type,sub,cat,maker.length > 0 ? \"MTSC\" : \"TSC\")") &&
			InOrder(FunctionBody(browser, "assignLines", "internal"), { "if(twins == null || twins.length == 0) { return [this.assignLine(param1,param2,param3,param4,param5,param6)]; }",
				"out.push(this.assignLine({\"id\":String(twins[i]),\"name\":param1.name},param2,param3,param4,param5,param6));" }) &&
			Has(FunctionBody(bulk, "apply"), "lines.push(this.hsb.browser.assignLine(r,sentMaker,type,sub,cat,flags));") &&
			Has(FunctionBody(browser, "moveBack"), "var line:String = this.assignLine(param1,\"\",\"\",\"\",\"\",param2 ? \"R\" : \"C\");") &&
			CountOf(assign, "\\t\\t\\t") == 0 && CountOf(bulk, "+ \"\\t\" +") == 0 && CountOf(assign, "+ \"\\t\" +") == 0,
		"the Assign panel, the bulk panel and the moved-part menu all build their line in the browser, which cleans every field");
	Expect(Has(FunctionBody(hub, "openAssign", "internal"), "HsbBrowser.isFormId(String(row.id)) ? \"form\" : (String(row.id).indexOf(HsbBrowser.NAME_KEY) == 0 ? \"name\" : \"other\")"),
		"the log says whether the panel opened over a form id, a name key or neither, and never the name");
	const std::string readme = ReadFile(root / "README_P0.md");
	Expect(Has(readme, "`ASSIGN open id=<form|name|other> pick=<source> same=<n>`") && Has(readme, "followed by `short= nokey= noflag= nomaker=`") &&
			Has(readme, "`FACT assign | stored= lines= noform= badplugin= byname=`") && Has(readme, "is read as an unsigned number wherever the movie takes it from the game (`HsbBrowser.formText`)") &&
			Has(readme, "the plugin ends a line only at a line feed") && Has(readme, "is saved under its exact name instead") &&
			Has(readme, "`{\"key\": \"name\", \"name\": ..., \"maker\": ...}`") && Has(readme, "every part with that exact name and no key of its own shares the row") &&
			Has(readme, "Files written before this load as they did"),
		"the readme says what a part is saved under, the three fixes, the name row and its limits, and the new log fields");
}

// Purpose: pin that a pick from the list keeps the Find text and its results.
// Inputs: the shipbuilder folder. Outputs: Expect lines. Dependencies: ReadFile,
//    FunctionBody, Has, InOrder. Author: Moragar. Last modified: 2026-12-10.
static void CheckFindKept(const fs::path& root)
{
	const std::string browser = ReadFile(root / "actionscript" / "HsbBrowser.as");
	const std::string jump = FunctionBody(browser, "beginJump");
	const std::string land = FunctionBody(browser, "landJump");
	Expect(!Has(jump, "this.findText = \"\";") && !Has(jump, "this.findShown = \"\";") && !Has(jump, "this.findWait = 0;") &&
			!Has(land, "this.findText") && !Has(land, "this.findShown") &&
			InOrder(jump, {"this.findOn = false;", "this.hsb.endText(this);", "var idx:int = this.resolveIndex(param1,name,formId);"}),
		"a pick from the list ends typing and leaves the Find text and its results alone, on the press and on the landing");
	// The only places that empty the search: the field's clear and Esc (clearFind),
	// Delete in the field, Clear filters, and the change between the Upgrade Ship list
	// and Add Parts (dropFind, from onParts only).
	Expect(CountOf(browser, "this.findText = \"\";") == 4 && Has(FunctionBody(browser, "clearFind"), "this.findText = \"\";") &&
			Has(FunctionBody(browser, "dropFind"), "this.findText = \"\";") && CountOf(browser, "this.dropFind()") == 2 &&
			CountOf(FunctionBody(browser, "onParts", "internal") + FunctionBody(browser, "upgradeList"), "this.dropFind()") == 2 &&
			Has(FunctionBody(browser, "onKey", "override internal"), "if(param1 == \"del\") { this.findText = \"\";") &&
			InOrder(FunctionBody(browser, "onAct", "override internal"), {"case \"clear\":", "this.hsb.pills.clearTab(this.tabId);", "this.findText = \"\";"}),
		"the search is emptied by the field's clear, Esc or Delete in the field, Clear filters and a change between the upgrades and Add Parts, and nowhere else");
	Expect(Has(FunctionBody(browser, "findListed"), "return this.findShown.length > 0 && this.findEverywhere() && this.findPool() > 0;") &&
			Has(FunctionBody(browser, "rebuild"), "if(this.findListed())") &&
			Has(FunctionBody(browser, "onParts", "internal"), "if(!this.findListed() && !sameList) { this.scroll = 0; }") &&
			Has(FunctionBody(browser, "onParts", "internal"), "var sameList:Boolean = !shownNow && this.tabName == wasTab && this.upgrade == wasUpgrade;") &&
			Has(FunctionBody(browser, "onParts", "internal"), "if(!sameList) { this.ensureVisible(this.selId); }") &&
			Has(FunctionBody(browser, "syncList"), "if(this.fedSig == \"fed\" && this.listMoved(list))") &&
			Has(FunctionBody(browser, "showFlat"), "if(this.listH <= 0) { return; }") &&
			InOrder(FunctionBody(browser, "selectPart"), {"this.nativeSelNum = formNum(param1);", "list.selectedIndex = j;"}),
		"a new part list leaves the kept results where they were scrolled to, a same-tab refresh keeps the scroll, and a click does not yank a row to the top");
	Expect(InOrder(FunctionBody(browser, "jumpFind"), {"var again:Boolean = formId.length > 0 && formId == this.selId && (this.findListed() || this.leaves[i].findOnly == true);",
				"this.leaves[i].findOnly != true || again);"}) &&
			Has(FunctionBody(browser, "beginJump"), "this.startUse(idx,dest,formId,param4 && formId.length > 0);") &&
			Has(FunctionBody(browser, "onParts", "internal"), "if(!this.upgrade && this.keepSession())") &&
			Has(FunctionBody(browser, "keepSession"), "return this.sessionHold && this.catIndex == this.holdIndex;") &&
			Has(FunctionBody(browser, "finishUse"), "if(this.cmdKind != \"use\" || this.cmdAt != this.cmdGen) { return; }") &&
			!Has(FunctionBody(browser, "finishUse"), "sendCategory") &&
			!Has(FunctionBody(browser, "startUse"), "showLoading") &&
			Has(FunctionBody(browser, "rowSelected"), "return isSaved(param1) && param1.formId != null && String(param1.formId) == this.selId;") &&
			Has(FunctionBody(browser, "paintList"), "var sel:Boolean = this.rowSelected(row);") &&
			Has(FunctionBody(browser, "paintCells"), "var sel:Boolean = leaf && this.rowSelected(param1.row);"),
		"the hit of the selected part is drawn selected, and a press on it places the part");
	// No new clock, listener or per-frame work came with it.
	Expect(!Has(jump, "Timer") && !Has(jump, "ENTER_FRAME") && !Has(FunctionBody(browser, "jumpFind"), "Timer") && !Has(FunctionBody(browser, "rowSelected"), "getTimer"),
		"keeping the search adds no timer and no frame listener");
	const std::string readme = ReadFile(root / "README_P0.md");
	Expect(Has(readme, "the Find text and its results stay") && Has(readme, "a second press on it places the part") &&
			Has(readme, "The search is emptied only by the field's x, or by Esc while the field is typing") && Has(readme, "`FIND end why=pick kept=<0|1>`"),
		"the readme says the search is kept after a pick, how a result is placed and what empties it");
}

// ---- the hangar page (the first Ship Services screen) -----------------------------------------

// Purpose: source pins for the hangar page. The behavior is proven by
//    tests/hangar_ui_test.js, which runs the same ActionScript under Node; these pins keep
//    the wiring and the limits that test cannot see (what is subscribed, that nothing runs
//    per frame, that the game keeps its keys, that no value reaches the log).
// Inputs: the shipbuilder folder. Outputs: Expect results. Dependencies: the sources.
static void CheckTagDropdown(const fs::path& root);
static void CheckPillReach(const fs::path& root);
static void CheckHangar(const fs::path& root)
{
	const std::string hub = ReadFile(root / "actionscript" / "HorizonShipBuilder.as");
	const std::string page = ReadFile(root / "actionscript" / "HsbHangar.as");
	Expect(!page.empty() && Has(page, "public class HsbHangar extends HsbBox"), "the hangar page is a Horizon box");

	// 0.43.4 baseline: change-driven only (ScanTree already refuses a timer in any source file).
	bool quiet = true;
	for (const char* bad : { "ENTER_FRAME", "URLLoader", "addEventListener", "callDll", "fileOp", "saveSettings", "setSetting", ".note(" }) {
		if (Has(page, bad)) quiet = false;
	}
	Expect(quiet, "the hangar page has no frame handler, timer, listener, file or settings call and writes no log line of its own");
	Expect(!Has(page, "new TextFormat") && !Has(page, "embedFonts") && !Has(page, "Exo") && !Has(page, "new TextField"),
		"the hangar page takes every text field and its face from the kit, as the builder's panels do");

	// The feeds: the five of the game's own hangar classes, plus the two the builder already has.
	const std::string feeds = FunctionBody(hub, "listenHangar");
	Expect(CountOf(feeds, "this.sub(\"") == 5 && Has(feeds, "this.sub(\"ShipNameData\"") && Has(feeds, "this.sub(\"ShipCountData\"") && Has(feeds, "this.sub(\"ShipStatsData\"") &&
			Has(feeds, "this.sub(\"ShipHangarPowerAllocationData\"") && Has(feeds, "this.sub(\"ShipHangarModuleInfoData\"") &&
			InOrder(FunctionBody(hub, "listen"), { "this.sub(\"HangarData\"", "this.listenHangar();" }),
		"the hub subscribes to the game's five hangar feeds");
	Expect(Has(FunctionBody(hub, "listen"), "hangarFeed(\"credits\",\"\",null);") && Has(FunctionBody(hub, "listen"), "hangarFeed(\"prompts\",\"\",null);"),
		"the credits and the prompt list the builder already reads also repaint the hangar's cards");
	const std::string feed = FunctionBody(hub, "hangarFeed");
	Expect(InOrder(feed, { "this.hangar.touch(param1);", "if(this.vis.Hangar == true) { this.mark(\"Hangar\"); }", "if(this.debugOn && param2.length > 0)", "HsbHangar.shapeOf(param3)" }),
		"a feed marks its card, arms a paint only while the page is drawn, and logs field names only with Probe=1");

	// The gate and the fallback.
	const std::string ready = FunctionBody(hub, "hangarReady");
	Expect(InOrder(ready, { "if(!this.hangarRestyle) { why = \"off\"; }", "else if(this.hangarFault) { why = \"fault\"; }", "HANGAR_YIELDS", "HsbHangar.gate(panel,this.dShipName,this.dShipCount,this.dShipStats,this.dHangarPower,this.dHangar)",
			"if(why != this.hangarWhy)", "\"HANGAR styled\" : \"HANGAR vanilla why=\" + why" }),
		"the page is drawn only with the setting on, no fault, no other page up and complete data, and the reason is logged when it changes");
	Expect(InOrder(ready, { "if(why == \"off\" && this.debugOn)", "why = \"off gate=\" + (would.length == 0 ? \"ok\" : would);", "if(why != this.hangarWhy)", "return why.length == 0;" }) &&
			CountOf(ready, "HsbHangar.gate(") == 2,
		"with Probe=1 the off reason also carries what the gate would answer, and the page stays off");
	// The game shows its vehicles on the same panel. The ship cards must never be drawn
	// there, so the gate asks that first, from the game's own three flags, and both of the
	// hub's gate calls hand it the page feed.
	const std::string gate = FunctionBody(page, "gate", "internal static");
	Expect(InOrder(gate, { "if(vehiclePage(param6,param2,param3)) { return \"vehicle\"; }", "PANEL_CLIPS", "NAME_FIELDS", "return \"noship\";" }) &&
			Has(FunctionBody(page, "vehiclePage", "internal static"), "return flag(param1,\"bVehicleMode\") || flag(param2,\"bDisplayingVehicles\") || flag(param3,\"bDisplayVehicles\");") &&
			CountOf(ready, ",this.dHangarPower,this.dHangar)") == 2 && Has(FunctionBody(hub, "listen"), "this.sub(\"HangarData\",function(param1:Object):void { dHangar = param1; });"),
		"the gate stands down for the vehicle page before it looks at anything else");
	Expect(Has(hub, "private static const HANGAR_YIELDS:Array = [\"SystemUpgrade_mc\",\"ShipRename_mc\",\"ExitConfirmation_mc\",\"FlightCheck_mc\",\"ColorPicker_mc\",\"ModulePalette_mc\",\"PowerAllocation_mc\",\"RepairMeter_mc\",\"Spinner_mc\"];") &&
			Has(hub, "private static const REPAIR_CLIP:String = \"RepairMeter_mc\";") &&
			InOrder(FunctionBody(hub, "hangarYield"), { "if(!this.nativeOn(param1)) { return false; }", "if(param1 != REPAIR_CLIP) { return true; }", "return c != null && c.alpha > 0;" }) &&
			Has(ready, "if(this.hangarYield(String(HANGAR_YIELDS[i]))) { why = \"page:\" + HANGAR_YIELDS[i]; }"),
		"the upgrade list, the rename screen, the exit question, the builder's pages, the game's Repair hold button (when not faded out) and its wait spinner keep the game's own hangar page under them");
	const std::string adapt = FunctionBody(hub, "adapt");
	Expect(InOrder(adapt, { "var hangar:Boolean = this.nativeOn(\"HangarInfoPanel_mc\");", "want.Power = builder && !hangar;", "var styled:Boolean = hangar && this.hangarReady();", "if(!hangar) { this.hangarWhy = \"-\"; }",
			"want.Hangar = styled;", "this.nativeOn(\"CostSummary_mc\")", "this.nativeOn(\"ButtonBar_mc\")", "if(styled && this.hangar.selectionMoved()) { this.dirty.Hangar = true; }", "this.coverAll(hangar);", "this.paintDirty();" }),
		"the hangar page is decided in the same pass as the builder's panels, which stay off there");
	const std::string coverAll = FunctionBody(hub, "coverAll");
	Expect(Has(hub, "\"Hangar\":[\"HangarInfoPanel_mc\"]") && Has(coverAll, "if(key == \"Hangar\") { on = param1 && this.vis.Hangar == true; }") &&
			Has(coverAll, "else if(param1 && key == \"Credits\") { on = this.vis.Hangar == true && this.hangar.creditsOn; }") &&
			Has(coverAll, "else if(param1 && key == \"Hints\") { on = this.vis.Hangar == true && this.hangar.promptsOn; }"),
		"the game's hangar panel, credits and prompt bar are covered only while Horizon draws their replacement");
	// The system card. The game fills its own module card on this page from ModuleInfo, the
	// feed the builder's module panel already reads, and hides its overview on the word of
	// its hangar feed. The page follows both: the system card is drawn from ModuleInfo, and
	// only in place of the game's module card (which is then covered).
	const std::string paintInfo = FunctionBody(page, "paintInfo");
	Expect(InOrder(paintInfo, { "var mode:String = infoMode(this.cardOn,this.hsb.dHangarInfo);", "if(mode == INFO_SYSTEM) { this.paintSystemCard(this.hsb.dModule); }", "else if(mode == INFO_OVERVIEW) { this.paintOverview(); }",
			"else { this.clear(this.infoBox); }" }) && !Has(page, "info.sModuleName") && CountOf(page, "this.hsb.dHangarInfo") == 1 &&
			InOrder(FunctionBody(page, "infoMode", "internal static"), { "if(param1) { return INFO_SYSTEM; }", "if(flag(param2,\"bShowWidget\")) { return INFO_NONE; }", "return INFO_OVERVIEW;" }),
		"the info card shows the overview, the system from the module feed, or nothing, as the game's own two cards do");
	Expect(Has(FunctionBody(hub, "listen"), "this.sub(\"ModuleInfo\",function(param1:Object):void { onModuleInfo(param1); });") &&
			InOrder(FunctionBody(hub, "onModuleInfo", "internal"), { "this.dModule = param1;", "this.browser.learn(param1);", "this.mark(\"Module\");", "this.hangarModule(param1);" }) &&
			Has(FunctionBody(hub, "hangarModule"), "this.hangarFeed(\"info\",this.debugOn && this.nativeOn(\"HangarInfoPanel_mc\") ? \"ModuleInfo\" : \"\",param1);") &&
			InOrder(adapt, { "var cardOn:Boolean = styled && this.nativeOn(\"ModuleInfoCard_mc\") && HsbHangar.has(this.dModule,\"sModuleName\");", "if(cardOn != this.hangar.cardOn)", "this.hangar.cardOn = cardOn;",
				"this.hangar.touch(\"info\");", "this.dirty.Hangar = true;", "this.coverAll(hangar);" }) &&
			Has(coverAll, "else if(param1 && key == \"Module\") { on = this.vis.Hangar == true && this.hangar.cardOn; }") && Has(hub, "\"Module\":[\"ModuleInfoCard_mc\"]"),
		"the module feed repaints the hangar's info card, and the game's module card is covered only while the system card replaces it");
	Expect(InOrder(feed, { "var seen:String = param2 + \" \" + shape;", "if(this.hangarShapes[seen] != true && this.hangarShapeCount < HANGAR_SHAPE_LINES)", "this.hangarShapes[seen] = true;", "this.hangarShapeCount++;", "this.note(\"HANGAR data \"" }) &&
			Has(hub, "private static const HANGAR_SHAPE_LINES:int = 24;"),
		"with Probe=1 each set of a feed's field names is logged once, and a session's lines are bounded");
	const std::string cover = FunctionBody(hub, "cover");
	Expect(Has(cover, "if(c.alpha != 0) { c.alpha = 0; }") && !Has(cover, ".visible =") &&
		Has(cover, "param1 == \"ModulePalette_mc\"") && !Has(cover, "if(c.alpha != Number(row.alpha)) { c.alpha = Number(row.alpha); }"),
		"a covered game clip stays visible to the game's own code, and the parts palette is hidden at alpha 0 and stays on the mouse");
	Expect(InOrder(FunctionBody(hub, "paintHangar"), { "var on:Boolean = this.vis.Hangar == true && !this.hangarFault;", "this.hangar.show(on);", "try { this.hangar.paintPage(); }", "catch(err:Error)", "this.hangarFault = true;",
			"this.hangar.show(false);", "this.note(\"HANGAR fault \" + err.errorID);", "this.settle();" }) && !Has(FunctionBody(hub, "paintHangar"), "this.shown("),
		"a card that fails to draw takes the page down, logs the error number and arms the pass that uncovers the game's clips; Hide all does not apply");

	// The home mark is the game's own label: its string key, with the English words as the fallback.
	Expect(Has(page, "internal static const HOME_KEY:String = \"$ShipInfo_HomeShip\";") && Has(FunctionBody(page, "paintName"), "k.putCaps(home,HOME_KEY,\"HOME SHIP\");") && !Has(page, "\"$HOME SHIP\""),
		"the home ship mark uses the string key of the game's own home ship label");

	// The game keeps its keys; the pointer drives the game's own controls.
	Expect(Has(FunctionBody(hub, "hotkeysAllowed"), "this.nativeOn(\"HangarInfoPanel_mc\")) { return false; }") && !Has(page, "function onKey(") && !Has(page, "function onChar(") && !Has(page, "function onWheel(") &&
			!Has(page, "function onPress("),
		"on the hangar page every key, character and wheel step stays with the game");
	Expect(Has(FunctionBody(hub, "overNative", "internal"), "param1.dispatchEvent(new MouseEvent(MouseEvent.ROLL_OVER));") && Has(FunctionBody(page, "select"), "this.hsb.overNative(") &&
			InOrder(FunctionBody(page, "onAct", "override internal"), { "case \"hint\": this.hsb.sendHint(String(param2)); break;", "if(this.select(String(param2))) { this.hsb.clickNative(", "case \"overview\": this.select(OVERVIEW_CLIP); break;",
				"case \"reactor\": this.select(REACTOR_CLIP); break;" }) &&
			InOrder(FunctionBody(hub, "act", "internal"), { "if(this.hangar != null && this.hangar.owns(param1))", "this.hangar.onAct(param2,param3);", "return;", "if(param1 != this.power" }),
		"a press on the page goes to the game's own event or the game's own meter");
	Expect(Has(FunctionBody(hub, "hotText"), "boxes.push(this.hangar,this.hangar.nameBox,this.hangar.creditsBox,this.hangar.infoBox,this.hangar.promptBox);") &&
			Has(FunctionBody(hub, "boxAt"), "boxes.push(this.hangar,this.hangar.nameBox,this.hangar.creditsBox,this.hangar.infoBox,this.hangar.promptBox);") &&
			Has(FunctionBody(hub, "place", "internal"), "if(this.hangar != null) { this.hangar.layout(r,dm,sc,extra); }") &&
			InOrder(FunctionBody(hub, "build"), { "this.hangar = new HsbHangar(this.kit,this);", "this.hangar.attach(this.layer);" }),
		"the page's cards are built once, placed with the others and take the pointer like any Horizon box");

	// No value of the game's data reaches the log: names of fields and clips only.
	bool plain = true;
	std::size_t at = 0;
	std::size_t lines = 0;
	while ((at = hub.find("this.note(", at)) != std::string::npos) {
		const std::size_t end = hub.find('\n', at);
		const std::string line = hub.substr(at, end == std::string::npos ? std::string::npos : end - at);
		if (Has(line, "HANGAR")) {
			++lines;
			for (const char* bad : { "dShipName", "sShipName", "dShipStats", "dCost", "dShipCount", "sModuleName", "param3)" }) {
				if (Has(line, bad) && !Has(line, "HsbHangar.shapeOf(")) plain = false;
			}
		}
		at += 10;
	}
	Expect(lines == 3 && plain && Has(FunctionBody(page, "shapeOf", "internal static"), "names.push(key);") && !Has(FunctionBody(page, "shapeOf", "internal static"), "param1[key]") &&
			CountOf(hub, "this.noteNames(\"HANGAR clips ") == 3 && CountOf(FunctionBody(hub, "hangarReady"), "this.noteNames(\"HANGAR clips ") == 3 &&
			CountOf(FunctionBody(hub, "hangarReady"), "=\",HsbHangar.childNames(") == 3 && Has(FunctionBody(page, "childNames", "internal static"), "names.push(String(param1.getChildAt(i).name));"),
		"the hangar log lines carry reasons, field names and clip names, never a ship name or an amount");
	Expect(Has(FunctionBody(hub, "applyKey"), "case \"hangar\": this.hangarRestyle = v == \"1\"; break;") && Has(hub, "internal var hangarRestyle:Boolean = false;"),
		"the movie draws the hangar page only when the plugin's settings say 1");

	// The switch: Layout/HangarRestyle in the player file, then the installed default, then
	// the built-in default.
	const std::string plugin = ReadFile(root / "src" / "probe.cpp");
	const std::string apply = CppBody(plugin, "void BuildApply(");
	Expect(Has(apply, "blob += \"hangar=\" + hsb::SettingOr(ini, \"Layout\", \"HangarRestyle\", hsb::SettingOr(shipped, \"Layout\", \"HangarRestyle\", hsb::kHangarRestyleDefault)) + \"\\n\";"),
		"the plugin sends the hangar switch from the player file, then the installed default, then the built-in default");
	const std::string defaults = ReadFile(root / "Interface" / "HorizonUI" / "shipbuilder" / "HorizonShipBuilder.default.ini");
	const std::string def = hsb::kHangarRestyleDefault;
	const std::string other = def == "1" ? "0" : "1";
	Expect((def == "0" || def == "1") && hsb::SettingOr(defaults, "Layout", "HangarRestyle", "") == def, "the installed default ini and the built-in default of the hangar switch agree");
	Expect(def == "1" && hsb::SettingOr(defaults, "Layout", "HangarRestyle", "") == "1" && hsb::SettingOr("", "Layout", "HangarRestyle", hsb::SettingOr(defaults, "Layout", "HangarRestyle", def)) == "1",
		"the hangar page is on by default: the built-in default and the installed default ini both say 1, and a player file without the key gets 1");
	Expect(hsb::SettingOr("[Layout]\nHangarRestyle=0\n", "Layout", "HangarRestyle", hsb::SettingOr(defaults, "Layout", "HangarRestyle", def)) == "0",
		"HangarRestyle=0 in the player file still turns the page off");
	Expect(hsb::SettingOr("[Layout]\nHangarRestyle=" + other + "\n", "Layout", "HangarRestyle", def) == other && hsb::SettingOr("[Layout]\nUiScale=1.10\n", "Layout", "HangarRestyle", def) == def &&
			hsb::SettingOr("[Layout]\nHangarRestyle=maybe\n", "Layout", "HangarRestyle", def) == def,
		"a player file sets the hangar switch; without the key, or with a value that is not 0 or 1, the default stands");
	hsb::Setting flag;
	Expect(hsb::CheckSetting("Layout", "HangarRestyle", other, flag) && flag.key == "HangarRestyle" && flag.value == other && !flag.isDefault &&
			hsb::CheckSetting("layout", "hangarrestyle", def, flag) && flag.isDefault && !hsb::CheckSetting("Layout", "HangarRestyle", "2", flag) &&
			!hsb::CheckSetting("Layout", "HangarRestyle", "", flag),
		"HangarRestyle is a 0 or 1 flag");
	hsb::Setting scale;
	Expect(hsb::CheckSetting("Layout", "UiScale", "1.10", scale) &&
			hsb::MergeSettings("[Layout]\nHangarRestyle=" + other + "\n", { scale }) == "[Layout]\nHangarRestyle=" + other + "\nUiScale=1.10\n",
		"saving another setting keeps the player's HangarRestyle line");
	const std::string settingsPanel = ReadFile(root / "actionscript" / "HsbSettings.as");
	Expect(!settingsPanel.empty() && !Has(settingsPanel, "HangarRestyle") && !Has(hub, "\"HangarRestyle\""), "the movie never writes the hangar switch");

	// The documents a tester follows say what the code does: on unless the player turns it
	// off, which log lines to send back, and that the game's scripts stay out of the repo.
	const std::string readme = ReadFile(root / "README_P0.md");
	const std::string plan = ReadFile(root.parent_path() / "docs" / "mockups" / "ship_services_plan.md");
	const std::string turnOn = "HangarRestyle=" + other;
	Expect(!readme.empty() && Has(readme, "| Hangar page (Ship Services first screen, on by default) |") && Has(readme, "`" + turnOn + "`") &&
			Has(readme, "the default is " + def + ", and") && !Has(readme, "off by default") && !Has(readme, "stays 0 by default") && Has(readme, "`HANGAR vanilla why=<reason>`") && Has(readme, "`HANGAR styled`") &&
			Has(readme, "`HANGAR clips panel=`") && Has(readme, "`HANGAR vanilla why=off gate=ok`") && Has(readme, "17. Hangar page.") && Has(readme, "docs/mockups/ship_services_plan.md") &&
			Has(readme, "`gate=vehicle`") && Has(readme, "`HANGAR vanilla why=vehicle`") && Has(readme, "`page:RepairMeter_mc`, `page:Spinner_mc`") && Has(readme, "`HangarData`, `ModuleInfo`, `CostSummaryData`"),
		"the README lists the hangar page, its switch, its feeds, its log lines and its desktop gate");
	Expect(!plan.empty() && Has(plan, "add `" + turnOn + "`") && Has(plan, "The default is " + def + ".") && !Has(plan, "switched off by default") && Has(plan, "`kHangarRestyleDefault`") &&
			Has(plan, "`HANGAR clips doc=<names>`") && Has(plan, "Go on only when one reads `HANGAR vanilla why=off gate=ok`.") && Has(plan, "ffdec -export script shipbuilder\\work\\normal shipbuilder\\work\\ba2\\spaceshipeditormenu.swf") &&
			Has(plan, "do not\n  add them to the repository") && Has(plan, "Ship\n   cards over a vehicle page are a fail.") &&
			Has(plan, "the log has `HANGAR vanilla why=vehicle`") && Has(plan, "On the vehicle page the line must\n   read `gate=vehicle`.") &&
			Has(plan, "There must be exactly one card on the right") && Has(plan, "`HANGAR vanilla why=page:RepairMeter_mc`") && Has(plan, "(`page:Spinner_mc`)"),
		"the hangar plan says how to turn the page on, what to send back and what to check");
	// The mapping in the plan is the one checked against the current movie: the vehicle flags,
	// the system card's feed, and no tab list (this movie has none). No game script is quoted.
	Expect(Has(plan, "`HangarData.bVehicleMode`, `ShipNameData.bDisplayingVehicles`, `ShipCountData.bDisplayVehicles`") && Has(plan, "| `ModuleInfo`: `sModuleName`, `aStats`") &&
			Has(plan, "`$ShipInfo_HomeShip`") && !Has(plan, "ShipMenuTab") && !Has(plan, "ShipMenuUpdateData") && !Has(readme, "ship menu tabs") && !Has(plan, "function ") && !Has(plan, "BSUIDataManager"),
		"the hangar plan holds the mapping checked against the current movie and no game code");
	for (const char* reason : { "`off`", "`vehicle`", "`clip:<name>`", "`hidden:<name>`", "`name:<field>`", "`count:<field>`", "`stats:<field>`", "`power:<field>`", "`noship`", "`page:<clip>`", "`fault`" })
		Expect(Has(plan, reason), std::string("the hangar plan explains the fallback reason ") + reason);
}

// Purpose: pin the Assign panel's Tag dropdown: what it lists, that it opens on the
//    next settle frame through the builder's own pick menu, that the panel takes
//    characters only while the text field is shown, and that nothing runs per frame.
//    The behavior is proven by tests/parts_view_test.js and tests/builder_ui_test.js.
// Inputs: the shipbuilder folder. Outputs: Expect lines. Dependencies: ReadFile,
//    FunctionBody, Has, InOrder, CountOf. Author: Moragar. Last modified: 2026-12-10.
// ---- the Upgrade Ship screen's system strip ----------------------------------------------------

// Purpose: source pins for the system strip of the Upgrade Ship screen. The behavior is
//    proven by tests/hangar_ui_test.js, which runs the same ActionScript under Node; these
//    pins keep the wiring and the limits that test cannot see (what is subscribed, that
//    nothing runs per frame, that the game keeps its keys, that no value reaches the log).
// Inputs: the repository and the shipbuilder folder. Outputs: Expect results.
// Dependencies: the sources, the readme and docs/mockups/ship_services_plan.md.
static void CheckUpgradeStrip(const fs::path& repo, const fs::path& root)
{
	const std::string hub = ReadFile(root / "actionscript" / "HorizonShipBuilder.as");
	const std::string strip = ReadFile(root / "actionscript" / "HsbUpgrade.as");
	Expect(!strip.empty() && Has(strip, "public class HsbUpgrade extends HsbBox"), "the upgrade strip is a Horizon box");

	// 0.43.4 baseline: change-driven only (ScanTree already refuses a timer in any source file).
	bool quiet = true;
	for (const char* bad : { "ENTER_FRAME", "URLLoader", "addEventListener", "callDll", "fileOp", "saveSettings", "setSetting", ".note(", "wantsEvent", "onKey" }) {
		if (Has(strip, bad)) quiet = false;
	}
	Expect(quiet, "the upgrade strip has no frame handler, timer, listener, file or settings call, takes no key and writes no log line of its own");
	Expect(!Has(strip, "new TextFormat") && !Has(strip, "embedFonts") && !Has(strip, "Exo") && !Has(strip, "new TextField"),
		"the upgrade strip takes every text field and its face from the kit, as the builder's panels do");
	Expect(Has(strip, "internal static const CLIP:String = \"SystemUpgrade_mc\";") &&
			Has(strip, "internal static const ENTRY_CLIPS:Array = [\"SystemEntry1_mc\",\"SystemEntry2_mc\",\"SystemEntry3_mc\",\"SystemEntry4_mc\",\"SystemEntry5_mc\"];") &&
			Has(strip, "internal static const SELECTED:String = \"Selected\";") && Has(strip, "internal static const PREVIOUS:String = \"PrevCategory\";") &&
			Has(strip, "internal static const NEXT:String = \"NextCategory\";"),
		"the strip reads the game's own strip, its five entries and its selected frame, and names the game's two step events");

	// The feed: one subscription, change-driven.
	const std::string feeds = FunctionBody(hub, "listenUpgrade");
	Expect(CountOf(feeds, "this.sub(\"") == 1 && Has(feeds, "this.sub(\"SystemUpgradeData\",function(param1:Object):void { self.dUpgrade = param1; self.mark(\"Upgrade\"); });") &&
			InOrder(FunctionBody(hub, "listen"), { "this.listenHangar();", "this.listenUpgrade();" }) && CountOf(hub, "\"SystemUpgradeData\"") == 1,
		"the hub subscribes once to the game's upgrade feed, which marks the strip");

	// The gate and the cover: drawn only over the game's own strip, from complete data.
	const std::string adapt = FunctionBody(hub, "adapt");
	Expect(InOrder(adapt, { "var stripUp:Boolean = this.upgrade != null && !hangar && this.nativeOn(HsbUpgrade.CLIP);", "if(!stripUp) { this.upgradeWhy = \"-\"; }",
				"want.Upgrade = stripUp && this.upgradeReady();", "if(want.Upgrade == true && this.upgrade.selectionMoved()) { this.dirty.Upgrade = true; }",
				"this.coverAll(hangar);", "this.paintDirty();" }),
		"the strip is wanted only while the game shows its own in the builder and the gate passes; a selection the game moved marks it");
	const std::string ready = FunctionBody(hub, "upgradeReady");
	Expect(InOrder(ready, { "if(!this.hangarRestyle) { why = \"off\"; }", "else if(this.upgradeFault) { why = \"fault\"; }", "else { why = HsbUpgrade.gate(strip,this.dUpgrade); }",
				"if(why != this.upgradeWhy)", "this.note(why.length == 0 ? \"UPGRADE styled\" : \"UPGRADE vanilla why=\" + why);",
				"if(this.debugOn) { this.noteNames(\"UPGRADE clips strip=\",HsbHangar.childNames(strip)); }", "return why.length == 0;" }),
		"the strip's gate logs one line when its answer changes, and the clip names with Probe=1");
	Expect(Has(hub, "\"Upgrade\":[\"SystemUpgrade_mc\"]") && Has(FunctionBody(hub, "coverAll"), "if(key == \"Upgrade\") { on = !param1 && this.vis.Upgrade == true; }"),
		"the game's strip is covered only while Horizon draws its own");
	const std::string paint = FunctionBody(hub, "paintUpgrade");
	Expect(InOrder(paint, { "if(this.upgrade == null) { return; }", "var on:Boolean = this.shown(\"Upgrade\") && !this.upgradeFault;", "this.upgrade.show(on);", "if(!on) { return; }",
				"this.upgrade.paintStrip();", "catch(err:Error)", "this.upgradeFault = true;", "this.upgrade.show(false);", "this.note(\"UPGRADE fault \" + err.errorID);", "this.settle();" }) &&
			Has(FunctionBody(hub, "paint"), "case \"Upgrade\": this.paintUpgrade(); break;"),
		"a strip that fails to draw is hidden, logged once and left to the game");
	Expect(Has(FunctionBody(hub, "hotText"), "if(this.upgrade != null) { boxes.push(this.upgrade); }") && Has(FunctionBody(hub, "boxAt"), "if(this.upgrade != null) { boxes.push(this.upgrade); }") &&
			Has(FunctionBody(hub, "place", "internal"), "this.placeUpgrade(r,left,bottom,sc);") &&
			InOrder(FunctionBody(hub, "build"), { "this.upgrade = new HsbUpgrade(this.kit,this);", "this.layer.addChild(this.upgrade);" }) &&
			Has(FunctionBody(hub, "markAll", "internal"), "\"Upgrade\":true"),
		"the strip is built once, placed with the others, repainted on a restyle and takes the pointer like any Horizon box");

	// Presses go to the game's own controls; keys are never taken.
	const std::string act = FunctionBody(strip, "onAct", "override internal");
	Expect(InOrder(act, { "case \"sys\":", "this.hsb.clickNative(HsbHangar.child(HsbHangar.child(this.hsb.hostClip(),CLIP),String(param2)) as EventDispatcher)", "case \"step\":", "this.hsb.sendHint(String(param2));" }) &&
			!Has(strip, "dispatchCustomEvent") && !Has(strip, "ShipEditor_SystemSelected\"") && !Has(strip, "MoveSelection"),
		"a press on a cell clicks the game's own entry and a step key sends the game's own prompt event; the strip sends no event of its own making");
	Expect(Has(FunctionBody(strip, "selectionMoved", "internal"), "return this.showing && stamp(rows(HsbHangar.child(this.hsb.hostClip(),CLIP),this.hsb.dUpgrade)) != this.drawn;") &&
			CountOf(hub, "this.upgrade.selectionMoved()") == 1,
		"the game's entries are read again only from adapt, while the strip is drawn");

	// No value of the game's data reaches the log.
	bool plain = true;
	std::size_t at = 0;
	std::size_t lines = 0;
	while ((at = hub.find("this.note(", at)) != std::string::npos) {
		const std::size_t end = hub.find('\n', at);
		const std::string line = hub.substr(at, end == std::string::npos ? std::string::npos : end - at);
		if (Has(line, "UPGRADE")) {
			++lines;
			for (const char* bad : { "dUpgrade", "sSystemName", "sSystemType", "aSystemEntries" }) {
				if (Has(line, bad)) plain = false;
			}
		}
		at += 10;
	}
	Expect(lines == 3 && plain && Has(paint, "this.note(\"UPGRADE drawn hits=\" + this.upgrade.hits.length + \" w=\" + int(this.upgrade.boxW) + \" prompts=\" + (this.shown(\"Hints\") ? 1 : 0) + \" bar=\" + (bar != null ? String(bar.alpha) : \"-\"));"),
		"the strip's log lines carry reasons, clip names and counts, never a system's name");

	const std::string readme = ReadFile(root / "README_P0.md");
	const std::string plan = ReadFile(repo / "docs" / "mockups" / "ship_services_plan.md");
	Expect(Has(readme, "The Upgrade Ship screen's row of systems (`HsbUpgrade.as`)") && Has(readme, "`UPGRADE vanilla why=<reason>`") && Has(readme, "`HangarRestyle=0` turns it off together with the hangar page"),
		"the readme says what the strip is, when the game's own shows and how to turn it off");
	Expect(Has(plan, "## The Upgrade Ship screen") && Has(plan, "`UPGRADE drawn hits=<n> w=<n> prompts=<0|1> bar=<alpha>`") && Has(plan, "are checked at run time only") &&
			!Has(plan, "stays the game's own page |"),
		"the plan says how the strip follows the game, what the log shows and what is not verified in the game");
}

// Purpose: pins for the Upgrade Ship list: the browser builds it from every entry the
//    game sent, nothing of the Add Parts view stands in for it or narrows it, and what
//    it adds runs once per list the game sends.
// Inputs: the repository and the shipbuilder folder. Outputs: Expect lines.
// Dependencies: FunctionBody, InOrder, CountOf. The behavior is run in section 13 of
//    parts_view_test.js and section 4b of builder_ui_test.js.
// Author: Moragar. Last modified: 2026-12-12.
static void CheckUpgradeList(const fs::path& repo, const fs::path& root)
{
	const std::string hub = ReadFile(root / "actionscript" / "HorizonShipBuilder.as");
	const std::string browser = ReadFile(root / "actionscript" / "HsbBrowser.as");
	const std::string onParts = FunctionBody(browser, "onParts", "internal");
	const std::string put = FunctionBody(browser, "upgradeList");
	const std::string count = FunctionBody(browser, "noteUpgrade");
	const std::string rebuild = FunctionBody(browser, "rebuild");

	// Both of the game's lists reach the same builder, and an upgrade list is told by the game's own flag.
	Expect(Has(hub, "this.sub(\"PartEntries\",function(param1:Object):void { browser.onParts(param1); });") &&
			Has(hub, "this.sub(\"UpgradeEntries\",function(param1:Object):void { browser.onParts(param1); });") &&
			InOrder(onParts, {"var wasUpgrade:Boolean = this.upgrade;", "this.upgrade = Boolean(param1.bIsUpgradeMode);"}),
		"the game's upgrade list reaches the parts browser by its own feed and is told by the game's flag");
	Expect(InOrder(onParts, {"var list:Array = param1.aPartList as Array;", "if(this.upgrade) { this.upgradeList(shownNow || !wasUpgrade || this.tabName != wasTab); }",
							   "if(this.lap != null)", "while(list != null && i < list.length)", "if(e != null && e.uFormID != null)", "this.rows = built;",
							   "this.rebuild();", "this.noteUpgrade(list);", "this.refeed();"}) &&
			CountOf(browser, "this.upgradeList(") == 1 && CountOf(browser, "this.noteUpgrade(") == 1,
		"an upgrade list puts the Add Parts view away before the scan is asked about, then every entry with a form id becomes a row and is fed to the game's list");
	Expect(InOrder(put, {"this.endLap(\"upgrade\");", "this.clearJump();", "this.lapWanted = false;", "this.landFormId = \"\";", "this.landPlace = false;",
						  "this.browseTab = \"\";", "this.horizonCat = \"\";", "this.grid = false;", "this.makerChip = \"\";",
						  "if(param1 && this.dropFind()) { left.push(\"find\"); }", "this.endKeys(\"upgrade\");"}) &&
			!Has(put, "this.findAll") && !Has(put, "pills") && !Has(put, "this.rebuild(") && !Has(put, "this.refeed("),
		"the scan, a waiting pick, a saved tab, a custom category, the grid and a Find typed for another list are put away; Find's scope and the pills are left alone");
	Expect(InOrder(onParts, {"else if(wasUpgrade)", "if(this.dropFind()) { this.hsb.note(\"PARTS upgrade left, Find emptied\"); }",
							   "if(!shownNow && !this.ringClosed) { this.lapWanted = true; }"}),
		"the first Add Parts list after the upgrades opens with an empty Find, and reads the ring when no show asked for it");

	// What the list holds: the game's entries, whatever the player filed them under, in open groups.
	Expect(Has(rebuild, "var rowCat:String = !this.upgrade && this.rows[i].category != null ? String(this.rows[i].category) : \"\";") &&
			Has(rebuild, "var movedCat:String = !this.upgrade && movedRow.category != null ? String(movedRow.category) : \"\";") &&
			Has(rebuild, "var moved:Array = this.upgrade ? [] : this.movedHere();") &&
			Has(FunctionBody(browser, "ensureVisible"), "var movedName:String = !this.upgrade && r.category != null ? String(r.category) : \"\";"),
		"an upgrade is listed whatever category the player gave the part, and no moved part joins the upgrades");
	Expect(Has(browser, "private static const UPGRADE_GROUP:String = \"up:\";") &&
			Has(FunctionBody(browser, "groupKey"), "return this.upgrade ? UPGRADE_GROUP + param1 : param1;") &&
			InOrder(FunctionBody(browser, "openGroup"), {"if(this.groupOpen(param1)) { return; }", "this.open[param1] = !this.upgrade;", "this.rebuild();"}) &&
			Has(FunctionBody(browser, "appendModeGroups"), "var makerKey:String = this.groupKey(\"m:\" + maker);") &&
			Has(FunctionBody(browser, "appendModeGroups"), "var key:String = this.groupKey((param4 == \"maker\" ? \"s:\" : \"k:\") + maker + \"|\" + sg.size);") &&
			CountOf(FunctionBody(browser, "ensureVisible"), "this.openGroup(this.groupKey(") == 3,
		"the groups of the upgrade list are open until closed and keep their flags apart from the Add Parts groups");
	Expect(Has(FunctionBody(browser, "reachView"), "!this.upgrade") && Has(FunctionBody(browser, "findEverywhere"), "return this.findAll && !this.upgrade && !this.findInPills();") &&
			Has(FunctionBody(browser, "paintList"), "if(searching && this.findEverywhere())") &&
			Has(FunctionBody(browser, "paintStripTop"), "var cats:Boolean = !this.upgrade && !param4;") &&
			Has(FunctionBody(browser, "stripTopHeight"), "if(this.upgrade || this.subFolded(HorizonShipBuilder.FOLD_CATEGORIES)) { return 0; }") &&
			Has(FunctionBody(browser, "paintFind"), "this.findEverywhere() ? \"Find every category\" :"),
		"no part of another tab joins the upgrades by a pill or by Find, and the Categories sub-panel is not drawn above them");

	// The log: counts and fixed words. 0.43.4 baseline: once per list the game sends.
	Expect(InOrder(count, {"if(!this.upgrade) { return; }", "\"PARTS upgrade tab=\" + this.tabName + \" game=\" + (param1 != null ? param1.length : 0) + \" listed=\" + this.rows.length + \" shown=\" + this.shownCount()",
							 "if(line == this.viewNoted) { return; }", "this.hsb.note(line);"}) &&
			!Has(count, ".name") && !Has(count, ".text") && !Has(count, "uFormID") &&
			Has(put, "this.hsb.note(\"PARTS upgrade put away \" + left.join(\",\"));") && !Has(put, ".name") && !Has(put, "this.landName)"),
		"the upgrade list's log lines hold counts and fixed words, never a part's name or id, and are written once per changed list");
	bool quiet = true;
	for (const std::string& body : { put, count, FunctionBody(browser, "dropFind"), FunctionBody(browser, "groupKey"), FunctionBody(browser, "groupOpen"),
									 FunctionBody(browser, "openGroup"), FunctionBody(browser, "findEverywhere") }) {
		if (body.empty()) quiet = false;
		for (const char* bad : { "ENTER_FRAME", "addEventListener", "getTimer", "Timer", "URLLoader", "callDll", "fileOp", "saveSettings", "setSetting", "this.hsb.settle(", "this.hsb.send(" }) {
			if (Has(body, bad)) quiet = false;
		}
	}
	Expect(quiet, "the upgrade list adds no frame handler, listener, timer, settle, file or settings call, and sends the game nothing");

	const std::string readme = ReadFile(root / "README_P0.md");
	const std::string plan = ReadFile(repo / "docs" / "mockups" / "ship_services_plan.md");
	Expect(Has(readme, "The Upgrade Ship list.") && Has(readme, "`PARTS upgrade tab=<list> game=<n> listed=<n> shown=<n> closed=<n> pills=<n>`") &&
			Has(readme, "`PARTS upgrade put away <what>`") && Has(readme, "24. Upgrade Ship list.") &&
			Has(readme, "How many upgrades the game sends for a system was not seen in the game."),
		"the readme says what the upgrade list shows, what the log counts, how to check it in the game and what is not known");
	Expect(Has(plan, "### The list of upgrades") && Has(plan, "`PARTS upgrade tab=<list> game=<n> listed=<n> shown=<n> closed=<n> pills=<n>`") &&
			Has(plan, "Not verified in the game: how many upgrades the game sends for a system."),
		"the plan says where the upgrade list comes from and what is not verified in the game");
}

// Purpose: pins for the Rename Ship card: it is drawn over the game's own screen, reads
//    the game's name field, takes no key, listens to the game's screen only while it is
//    up, and hands a press to the game's own handler.
// Inputs: the repository and the shipbuilder folder. Outputs: Expect lines.
// Dependencies: FunctionBody, InOrder, CountOf. The behavior is run in hangar_ui_test.js.
// Author: Moragar. Last modified: 2026-12-12.
// Where Find looks while a pill is on: inside the pills, or in the categories without
// them, chosen on a switch under the Find field.
static void CheckFindScope(const fs::path& root)
{
	const std::string browser = ReadFile(root / "actionscript" / "HsbBrowser.as");
	const std::string readme = ReadFile(root / "README_P0.md");
	Expect(Has(browser, "private var findPill:Boolean = true;") && Has(browser, "private static const SCOPE_NAME_MAX:int = 16;") &&
			InOrder(FunctionBody(browser, "pillScope"), {"if(this.upgrade || this.readOnly || this.browseTab.length > 0) { return false; }",
				"return (param1 != null ? param1 : this.hsb.pills.onFor(this.tabId)).length > 0;"}) &&
			Has(FunctionBody(browser, "findInPills"), "return this.findPill && this.pillScope();") &&
			Has(FunctionBody(browser, "pillsOut"), "return !this.findPill && this.findText.length > 0 && this.pillScope(param1);"),
		"Find has the choice only while a pill of the open tab is on, never in the Upgrade list, Flight Check's list or a saved tab, and it starts on the pills");
	Expect(InOrder(FunctionBody(browser, "passes"), {"var on:Array = this.hsb.pills.onFor(param3 != null ? param3 : this.tabId);", "if(this.pillsOut(on)) { on = NO_PILLS; }", "while(i < on.length)",
				"if(this.findText.length > 0)"}) &&
			Has(FunctionBody(browser, "findListed"), "this.findShown.length > 0 && this.findEverywhere() && this.findPool() > 0") &&
			Has(FunctionBody(browser, "jumpFind"), "if(this.findListed()) { this.findPill = false; }") &&
			Has(FunctionBody(browser, "jumpFind"), "if(again && this.hsb.partMenu) { this.askSavedMenu(this.leaves[i]); return; }"),
		"inside the pills every pill and the text hold for a part; in the categories the pills are left out of the search, and a pick from its results keeps them listed");
	const std::string row = FunctionBody(browser, "paintFindScope");
	Expect(InOrder(row, {"if(this.upgrade || this.readOnly) { return param3; }", "var on:Array = this.hsb.pills.onFor(this.tabId);", "var withPills:Boolean = this.pillScope(on);",
				"k.put(cap,\"FIND IN\");", "var labels:Array = this.scopeLabels(SCOPE_NAME_MAX);", "if(k.segmentsWidth(labels) > param1 - param2 - sx)",
				"if(k.segmentsWidth(labels,segPad,segSpace) > param1 - param2 - sx) { labels = this.scopeLabels(SCOPE_NAME_MIN); }",
				"var chosen:int = this.findInPills() ? 0 : (withPills ? 1 : 0) + (this.findAll ? 1 : 0);", "k.segments(this,sx,param3,labels,chosen,\"findscope\",h,true,segPad,segSpace);",
				"if(withPills)", "if(sx + sw + 10 + note.width <= param1 - param2)", "return param3 + h;"}) &&
			InOrder(FunctionBody(browser, "paintFind"), {"this.findBox(fx,y,fw,k.u(32),findHint);", "var scopeEnd:Number = this.paintFindScope(param1,param2,scopeY);", "return this.frameEnd(param1,y);"}) &&
			CountOf(browser, "this.paintFindScope(") == 1 &&
			InOrder(FunctionBody(browser, "scopeLabels"), {"if(this.pillScope(on)) { out.push(on.length == 1 ? cutName(String(on[0].name).toUpperCase(),param1) : on.length + \" PILLS\"); }",
				"out.push(view.length > 0 ? cutName(view.toUpperCase(),param1) : \"THIS CATEGORY\");", "out.push(\"ALL CATEGORIES\");"}),
		"the switch is the kit's segmented control under the Find field, drawn from one place, fitted to the panel: the pills while one is on, then the category shown and every category");
	Expect(InOrder(FunctionBody(browser, "onAct", "override internal"), {"case \"findscope\":", "var withPills:Boolean = this.pillScope();", "var side:int = int(param2) + (withPills ? 0 : 1);", "var wasAll:Boolean = this.findAll;",
				"if(withPills) { this.findPill = side == 0; }", "if(side > 0) { this.findAll = side == 2; }",
				"this.hsb.note(\"FIND scope=\" + (side == 0 ? \"pills\" : (side == 2 ? \"categories\" : \"category\")));",
				"if(this.findText.length > 0 || wasAll != this.findAll) { this.afterFilter(); }", "else { this.invalidate(); }"}) &&
			InOrder(FunctionBody(browser, "paintFind"), {"if(this.findInPills())", "findHint = \"Find in \" +", "this.findBox(fx,y,fw,k.u(32),findHint);"}) &&
			InOrder(FunctionBody(browser, "findMissText", "internal"), {"if(this.findInPills())", "if(this.findEverywhere() && this.findPool() > 0)"}) &&
			InOrder(FunctionBody(browser, "paintList"), {"if(this.findInPills())", "else if(searching && this.findEverywhere())"}) &&
			!Has(row, "getTimer") && !Has(row, "addEventListener") && !Has(browser, "setSetting(\"Find") && !Has(row, "note("),
		"a press on a side sets where Find looks and rebuilds only when there is a text or the categories side changed; the field and the empty list say where Find looked; nothing is saved, timed or listened for");
	Expect(Has(readme, "Find and pills. A switch under the Find field, `FIND IN`, sets where Find looks.") && Has(readme, "while a pill of the open tab is on a third side stands before them") &&
			Has(readme, "`FIND scope=<pills|category|categories>`") && Has(readme, "25. Find inside a pill."),
		"the readme says how the choice works, what it logs and how to check it in game");
}

static void CheckRenameCard(const fs::path& repo, const fs::path& root)
{
	const std::string hub = ReadFile(root / "actionscript" / "HorizonShipBuilder.as");
	const std::string card = ReadFile(root / "actionscript" / "HsbRename.as");
	Expect(!card.empty() && Has(card, "public class HsbRename extends HsbBox"), "the rename card is a Horizon box");

	// 0.43.4 baseline: change-driven only (ScanTree already refuses a timer in any source file).
	bool quiet = true;
	for (const char* bad : { "ENTER_FRAME", "URLLoader", "getTimer", "callDll", "fileOp", "saveSettings", "setSetting", ".note(", "wantsEvent", "onKey", "onChar", "textOwner", "stage.focus", ".focus =" }) {
		if (Has(card, bad)) quiet = false;
	}
	Expect(quiet, "the rename card has no frame handler, timer, file or settings call, takes no key or character, never moves the keyboard focus and writes no log line of its own");
	Expect(!Has(card, "new TextFormat") && !Has(card, "embedFonts") && !Has(card, "Exo") && !Has(card, "new TextField"),
		"the rename card takes every text field and its face from the kit, as the builder's panels do");
	Expect(Has(card, "internal static const CLIP:String = \"ShipRename_mc\";") &&
			Has(card, "internal static const NAME_PATH:Array = [\"ShipName_mc\",\"Text_mc\",\"text_tf\"];") &&
			Has(card, "internal static const FEEDS:Array = [\"ShipRenameInitialization\",\"ShipRenameData\",\"ShipRenameDisplayUpdate\"];") &&
			Has(card, "private static const PROMPTS:Array = [[RENAME,\"$RENAME\",\"RENAME\"],[ACCEPT,\"$CONFIRM\",\"CONFIRM\"],[CANCEL,\"$CANCEL\",\"CANCEL\"]];") &&
			Has(card, "internal static const RENAME:String = \"Rename\";") && Has(card, "internal static const ACCEPT:String = \"Accept\";") &&
			Has(card, "internal static const CANCEL:String = \"Cancel\";") && Has(card, "private static const HEADER_KEY:String = \"$ShipRenameHeader\";"),
		"the card reads the game's own screen and name field, and names the game's three feeds, three prompt events and its header");

	// The listeners: on the game's screen only while the card is up, and they only wake the hub.
	const std::string watch = FunctionBody(card, "watch");
	Expect(CountOf(card, "addEventListener(") == 1 && CountOf(card, "removeEventListener(") == 1 &&
			InOrder(watch, { "if(param1 == this.watched) { return; }", "this.watched.removeEventListener(String(WATCHED[i]),this.heard);", "this.watched = null;", "if(param1 == null) { return; }",
				"if(this.heard == null) { this.heard = function(param2:Event):void { self.hsb.settle(); }; }", "param1.addEventListener(String(WATCHED[i]),this.heard,false,0,true);", "this.watched = param1;" }) &&
			Has(card, "private static const WATCHED:Array = [\"keyDown\",\"keyUp\",\"change\"];") && CountOf(card, "this.watch(") == 1 &&
			Has(FunctionBody(card, "show", "internal"), "this.watch(param1 ? HsbHangar.child(this.hsb.hostClip(),CLIP) : null);"),
		"the card listens to the game's screen from show only, takes the old listeners off first, and a heard event only arms the hub's settle");
	Expect(Has(FunctionBody(card, "moved", "internal"), "return this.showing && stamp(state(HsbHangar.child(this.hsb.hostClip(),CLIP))) != this.drawn;") &&
			CountOf(hub, "this.rename.moved()") == 1,
		"the game's field is read again only from adapt, while the card is drawn");

	// Presses go to the game's own handler; the card sends no event of its own making.
	const std::string act = FunctionBody(card, "onAct", "override internal");
	Expect(InOrder(act, { "case \"press\":", "if(this.hsb.pressNative(clip,String(param2))) { this.hsb.mark(\"Rename\"); }", "case \"field\":",
				"if(state(clip).edit == true) { this.caretTo(nameField(clip)); }", "else if(this.hsb.pressNative(clip,RENAME)) { this.hsb.mark(\"Rename\"); }" }) &&
			!Has(card, "dispatchEvent") && !Has(card, "BSUIDataManager") && !Has(card, "ShipEditor_") && !Has(card, ".text =") && !Has(card, ".type ="),
		"a press on a prompt or on the name is handed to the game's screen; the card sends no event of its own and never writes the game's field");
	const std::string press = FunctionBody(hub, "pressNative", "internal");
	Expect(InOrder(press, { "if(param1 == null || param2 == null || param2.length == 0) { return false; }", "param1.ProcessUserEvent(param2,true);", "param1.ProcessUserEvent(param2,false);",
				"if(this.debugOn) { this.note(\"NATIVE event \" + param2); }", "return true;", "this.note(\"NATIVE event fault \" + param2 + \" \" + err.errorID);", "return false;" }),
		"the hub hands the game's screen the press and then the release of the prompt's own event, and logs the event's name only");

	// The feeds: three subscriptions that only mark the card.
	const std::string feeds = FunctionBody(hub, "listenRename");
	Expect(CountOf(feeds, "this.sub(") == 1 && Has(feeds, "this.sub(String(HsbRename.FEEDS[i]),function(param1:Object):void { self.mark(\"Rename\"); });") &&
			InOrder(FunctionBody(hub, "listen"), { "this.listenUpgrade();", "this.listenRename();" }) && !Has(hub, "\"ShipRenameData\""),
		"the hub subscribes to the game's rename feeds, which only mark the card and keep nothing");

	// The gate and the cover: drawn only over the game's own screen, decided before the hangar page.
	const std::string adapt = FunctionBody(hub, "adapt");
	Expect(InOrder(adapt, { "var renameUp:Boolean = this.rename != null && this.nativeOn(HsbRename.CLIP);", "if(!renameUp) { this.renameWhy = \"-\"; }",
				"want.Rename = renameUp && this.renameReady();", "if(want.Rename == true && this.rename.moved()) { this.dirty.Rename = true; }",
				"var styled:Boolean = hangar && this.hangarReady();", "this.coverAll(hangar);", "this.paintDirty();" }),
		"the card is wanted only while the game shows its own screen and the gate passes; what the game's field changed marks it; the hangar page is decided after it");
	Expect(Has(FunctionBody(hub, "hangarYield"), "if(this.wantVis.Rename == true && param1 == HsbRename.CLIP) { return false; }") && Has(hub, "\"ShipRename_mc\",\"ExitConfirmation_mc\""),
		"the hangar page stays Horizon's under Horizon's rename card and still yields to the game's own rename screen");
	const std::string ready = FunctionBody(hub, "renameReady");
	Expect(InOrder(ready, { "if(!this.hangarRestyle) { why = \"off\"; }", "else if(this.renameFault) { why = \"fault\"; }", "else { why = HsbRename.gate(modal); }",
				"if(why != this.renameWhy)", "this.note(why.length == 0 ? \"RENAME styled\" : \"RENAME vanilla why=\" + why);",
				"if(this.debugOn) { this.noteNames(\"RENAME clips screen=\",HsbHangar.childNames(modal)); }", "return why.length == 0;" }),
		"the card's gate logs one line when its answer changes, and the clip names with Probe=1");
	Expect(Has(hub, "\"Rename\":[\"ShipRename_mc\"]") && Has(FunctionBody(hub, "coverAll"), "if(key == \"Rename\") { on = this.vis.Rename == true; }"),
		"the game's rename screen is covered only while Horizon draws its own, on any page");
	const std::string paint = FunctionBody(hub, "paintRename");
	Expect(InOrder(paint, { "if(this.rename == null) { return; }", "var on:Boolean = this.vis.Rename == true && !this.renameFault;", "this.rename.show(on);", "if(!on) { return; }",
				"this.rename.paintCard(Number(view.width) / sc,Number(view.height) / sc);", "catch(err:Error)", "this.renameFault = true;", "this.rename.show(false);",
				"this.note(\"RENAME fault \" + err.errorID);", "this.settle();" }) &&
			!Has(paint, "this.shown(") && Has(FunctionBody(hub, "paint"), "case \"Rename\": this.paintRename(); break;"),
		"a card that fails to draw is hidden, logged once and left to the game; Hide all does not hide the game's question");
	Expect(InOrder(FunctionBody(hub, "build"), { "this.notice = this.box(\"HsbNotice\");", "this.rename = new HsbRename(this.kit,this);", "this.layer.addChild(this.rename);", "this.popLayer = new Sprite();" }) &&
			Has(FunctionBody(hub, "place", "internal"), "this.placeRename(r,sc);") && Has(FunctionBody(hub, "markAll", "internal"), "\"Rename\":true") &&
			Has(FunctionBody(hub, "standDown"), "if(this.rename != null) { this.rename.show(false); }"),
		"the card is built once as the last panel, placed with the others, repainted on a restyle and put away when Horizon stands down");

	// Input: every press is held while the card is up, no key is.
	const std::string hot = FunctionBody(hub, "hotText");
	const std::string capture = FunctionBody(hub, "capturing", "internal");
	Expect(InOrder(hot, { "if(this.capturing()) { return \"all\"; }", "if(this.renameUp()) { return \"all\"; }", "var out:Array = [];" }) &&
			InOrder(FunctionBody(hub, "boxAt"), { "if(i >= 0) { return this.pops[i] as HsbBox; }", "if(this.renameUp()) { return this.rename.contains2(param1,param2) ? this.rename : null; }", "var boxes:Array" }) &&
			Has(FunctionBody(hub, "renameUp"), "return this.rename != null && this.rename.showing && !this.callbackHeld;"),
		"while the card is up the plugin holds every press and only the card takes one");
	Expect(!Has(capture, "rename") && !Has(FunctionBody(hub, "wantsEvent", "public"), "rename") && !Has(FunctionBody(hub, "pushState"), "rename") &&
			Has(FunctionBody(hub, "hotkeysAllowed"), "if(this.nativeOn(\"ShipRename_mc\") || this.nativeOn(\"HangarInfoPanel_mc\")) { return false; }"),
		"the card holds no key: capture and the key route do not know it, and Horizon's own hotkeys stay off while the game's screen is up");

	// No ship name reaches the log.
	bool plain = true;
	std::size_t at = 0;
	std::size_t lines = 0;
	while ((at = hub.find("this.note(", at)) != std::string::npos) {
		const std::size_t end = hub.find('\n', at);
		const std::string line = hub.substr(at, end == std::string::npos ? std::string::npos : end - at);
		if (Has(line, "RENAME") || Has(line, "NATIVE event")) {
			++lines;
			for (const char* bad : { ".text", "sShipName", "shownText", "state(", "stamp(" }) {
				if (Has(line, bad)) plain = false;
			}
		}
		at += 10;
	}
	Expect(lines == 5 && plain && Has(paint, "this.note(\"RENAME drawn edit=\" + (this.rename.editing ? 1 : 0) + \" len=\" + this.rename.nameLength + \" hits=\" + this.rename.hits.length);"),
		"the card's log lines carry reasons, clip names, event names and counts, never the ship's name");

	const std::string readme = ReadFile(root / "README_P0.md");
	const std::string plan = ReadFile(repo / "docs" / "mockups" / "ship_services_plan.md");
	const std::string ini = ReadFile(root / "Interface" / "HorizonUI" / "shipbuilder" / "HorizonShipBuilder.default.ini");
	Expect(Has(readme, "The Rename Ship screen (`HsbRename.as`)") && Has(readme, "`RENAME vanilla why=<reason>`") && Has(readme, "Horizon takes no key there.") &&
			Has(readme, "No log line holds the ship's name.") && Has(readme, "`HangarRestyle=0` turns the card off together with the hangar page") && Has(readme, "23. Rename Ship."),
		"the readme says what the card is, that typing stays the game's, when the game's own screen shows, how to turn it off and how to check it in the game");
	Expect(Has(plan, "## The Rename Ship screen") && Has(plan, "`RENAME drawn edit=<0|1> len=<n> hits=<n>`") && Has(plan, "Not verified in the game: that the game's field keeps the keyboard") &&
			Has(ini, "; The same switch draws the Upgrade Ship screen's row of systems and the Rename Ship screen."),
		"the plan says how the card follows the game, what the log shows and what is not verified in the game; the default ini names the switch");
}

// The ship editor's exit question, drawn as a Horizon card over ExitConfirmation_mc.
// Purpose: the card presents the game's own question and routes each choice to the
//    game's clip. It sends no exit event, takes no key, and has no setting.
// Inputs: the repository and the shipbuilder folder. Outputs: Expect lines.
// Dependencies: FunctionBody. Author: Moragar. Last modified: 2026-12-14.
static void CheckExitCard(const fs::path& repo, const fs::path& root)
{
	(void)repo;
	const std::string hub = ReadFile(root / "actionscript" / "HorizonShipBuilder.as");
	const std::string card = ReadFile(root / "actionscript" / "HsbExit.as");
	Expect(!card.empty() && Has(card, "public class HsbExit extends HsbBox"), "the exit card is a Horizon box");
	Expect(Has(card, "internal static const CLIP:String = \"ExitConfirmation_mc\";") &&
			Has(card, "private static const CHOICES:Array = [[ACCEPT,\"$ACCEPT\",\"ACCEPT\"],[EXIT,\"$CANCEL MODIFICATION\",\"CANCEL MODIFICATION\"],[CANCEL,\"$BACK\",\"BACK\"]];") &&
			Has(card, "private static const HEADER_KEY:String = \"$ExitConfirmHeader\";"),
		"the choices and the header are the game's own string keys, in the game's order");
	Expect(!Has(card, "dispatchEvent") && !Has(card, "BSUIDataManager") && !Has(card, "ShipEditor_") && !Has(card, "addEventListener") && !Has(card, "ENTER_FRAME"),
		"the card sends no event, listens to nothing and does no per-frame work");
	const std::string act = FunctionBody(card, "onAct", "override internal");
	Expect(InOrder(act, { "if(param1 != \"press\") { return; }", "if(this.hsb.pressNative(clip,String(param2))) { this.hsb.mark(\"Exit\"); }" }),
		"a press is handed to the game's question as that choice's user event");
	Expect(Has(FunctionBody(hub, "listen"), "this.sub(\"ExitConfirmationData\",function(param1:Object):void { exitSelf.dExit = param1; exitSelf.mark(\"Exit\"); });"),
		"the exit feed is kept for the message type and only marks the card");
	Expect(InOrder(FunctionBody(hub, "adapt"), { "var exitOn:Boolean = this.exit != null && this.nativeOn(HsbExit.CLIP);", "if(!exitOn) { this.exitWhy = \"-\"; }",
				"want.Exit = exitOn && this.exitReady();", "var styled:Boolean = hangar && this.hangarReady();" }),
		"the card is wanted only while the game shows its question, and the hangar page is decided after it");
	Expect(Has(FunctionBody(hub, "hangarYield"), "if(this.wantVis.Exit == true && param1 == HsbExit.CLIP) { return false; }"),
		"the hangar page stays Horizon's under Horizon's exit card");
	Expect(Has(hub, "\"Exit\":[\"ExitConfirmation_mc\"]") && Has(FunctionBody(hub, "coverAll"), "if(key == \"Exit\") { on = this.vis.Exit == true; }"),
		"the game's question is covered only while Horizon draws its own, on any page");
	Expect(InOrder(FunctionBody(hub, "exitReady"), { "if(this.exitFault) { why = \"fault\"; }", "else { why = HsbExit.gate(modal,this.dExit); }",
				"this.note(why.length == 0 ? \"EXIT styled\" : \"EXIT vanilla why=\" + why);", "return why.length == 0;" }) &&
			!Has(FunctionBody(hub, "exitReady"), "hangarRestyle"),
		"the card is on by default: no setting turns it off, and the gate logs one line when its answer changes");
	Expect(InOrder(FunctionBody(hub, "paintExit"), { "var on:Boolean = this.vis.Exit == true && !this.exitFault;", "this.exit.show(on);", "if(!on) { return; }",
				"this.exit.paintCard(Number(view.width) / sc,Number(view.height) / sc);", "this.exitFault = true;", "this.note(\"EXIT fault \" + err.errorID);" }) &&
			!Has(FunctionBody(hub, "paintExit"), "this.shown("),
		"a card that fails to draw is hidden and left to the game; Hide all does not hide the question");
	Expect(InOrder(FunctionBody(hub, "hotText"), { "if(this.renameUp()) { return \"all\"; }", "if(this.exitUp()) { return \"all\"; }" }) &&
			InOrder(FunctionBody(hub, "boxAt"), { "if(this.renameUp()) { return this.rename.contains2(param1,param2) ? this.rename : null; }",
				"if(this.exitUp()) { return this.exit.contains2(param1,param2) ? this.exit : null; }" }) &&
			!Has(FunctionBody(hub, "capturing", "internal"), "exit") && !Has(FunctionBody(hub, "wantsEvent", "public"), "Exit") &&
			Has(FunctionBody(hub, "hotkeysAllowed"), "if(this.nativeOn(\"ExitConfirmation_mc\")) { return false; }"),
		"while the card is up presses are held and keys stay with the game, and Horizon's own hotkeys stay off");
	Expect(Has(FunctionBody(hub, "place", "internal"), "this.placeExit(r,sc);") &&
			Has(FunctionBody(hub, "build"), "this.exit = new HsbExit(this.kit,this);") &&
			Has(FunctionBody(hub, "standDown"), "if(this.exit != null) { this.exit.show(false); }") &&
			Has(FunctionBody(hub, "paint"), "case \"Exit\": this.paintExit(); break;"),
		"the card is built with the panels, placed, painted and put away when Horizon stands down");
	const std::string readme = ReadFile(root / "README_P0.md");
	Expect(Has(readme, "The exit question (`HsbExit.as`)") && Has(readme, "`EXIT vanilla why=<reason>`") && Has(readme, "Horizon takes no key there") &&
			Has(readme, "not to the game's MessageBoxMenu") && Has(readme, "There is no setting"),
		"the readme says the card replaces only the ship editor's question, that keys stay the game's, and that it has no switch");
}

// The Selected Module card for a part the pointer or the keys are on.
// Purpose: pins for Assign on a module selected on the ship. The game's card names the
//    module and carries no form id, so the part is found by name. The card itself
//    stays the game's: nothing holds it when the game hides its own.
// Inputs: the shipbuilder folder. Outputs: Expect lines. Dependencies: FunctionBody.
// Author: Moragar. Last modified: 2026-12-12.
static void CheckPlacedAssign(const fs::path& root)
{
	const std::string hub = ReadFile(root / "actionscript" / "HorizonShipBuilder.as");
	const std::string browser = ReadFile(root / "actionscript" / "HsbBrowser.as");
	const std::string assign = ReadFile(root / "actionscript" / "HsbAssign.as");
	const std::string readme = ReadFile(root / "README_P0.md");

	// The part: never null for a card with a name, never a guess between parts.
	const std::string target = FunctionBody(browser, "assignTarget", "internal");
	Expect(InOrder(target, {"if(card == null || !Boolean(card.bShowWidget)) { return null; }", "if(card.hsbRow != null) { return this.formRow(card.hsbRow); }",
				"if(want.length == 0) { return null; }", "if(this.picked != null && String(this.picked.key) == want)", "if(same.length == 1) { return same[0]; }",
				"var saved:Array = this.savedNamed(want);", "if(same.length == 1) { return same[0]; }",
				"return same.length > 1 ? this.twinTarget(same) : this.nameTarget(this.cleanText(card.sModuleName),param1);"}) &&
			CountOf(target, "return null;") == 2 && !Has(browser, "savedTarget"),
		"a card with a part name always has a part to assign: the picked one, the one of that name, all of that name, or the name itself");
	const std::string named = FunctionBody(browser, "nameTarget");
	Expect(InOrder(named, {"var key:String = oneLine(param1).toLowerCase();", "if(key.length > PART_NAME_CAP) { key = key.substring(0,PART_NAME_CAP); }",
				"\"id\":NAME_KEY + key", "if(param2) { this.askMakers([row]); }", "row.assignNote ="}) &&
			InOrder(FunctionBody(browser, "entryId"), {"var key:String = oneLine(this.cleanText(param1.text)).toLowerCase();", "if(key.length > PART_NAME_CAP) { key = key.substring(0,PART_NAME_CAP); }"}) &&
			!Has(named, "callDll") && !Has(named, ".send("),
		"a module no list names is known by the same name key as a part with no form id, and the plugin is asked only when the panel opens");
	const std::string twin = FunctionBody(browser, "twinTarget");
	Expect(InOrder(twin, {"for(key in param1[0]) { out[key] = param1[0][key]; }", "out.twins = ids;", "out.assignNote = ids.length + \" parts have this name."}) &&
			!Has(twin, "askMakers") && !Has(twin, "callDll") &&
			InOrder(FunctionBody(browser, "savedNamed"), {"if(memo == this.savedNamedKey) { return this.savedNamedRows; }", "var r:Object = this.poolRow(rows[i],tab,out.length);", "r.id = id;"}),
		"several parts of one name are one row that carries every form id, and the saved lists are searched once per name");
	Expect(InOrder(FunctionBody(browser, "assignRefresh", "internal"), {"if(param1 == null || param1.assignNote == null) { return param1; }", "var now:Object = this.assignTarget(true);"}) &&
			Has(FunctionBody(assign, "clearPart"), "this.applyRow(this.hsb.browser.assignRefresh(this.row));") &&
			InOrder(FunctionBody(assign, "paint", "override internal"), {"k.put(name,String(this.row.name));", "if(this.row.assignNote != null)", "about.wordWrap = true;", "k.put(about,String(this.row.assignNote));",
				"y += Math.ceil(about.height);", "y = this.rowOf(g,w,pad,y,\"maker\""}),
		"the panel says what a save does for such a row, under the part's name, and a reset shows the row as the reset left it");

	// The card is the game's: nothing holds it while the pointer moves away from a module.
	const std::string pointer = FunctionBody(hub, "onPointer");
	const std::string adapt = FunctionBody(hub, "adapt");
	Expect(!Has(hub, "cardPin") && !Has(hub, "pinCard") && !Has(hub, "dropPin") && !Has(hub, "CARD held") && !Has(hub, "CARD let go") && !Has(browser, "paletteOpen") &&
			InOrder(pointer, {"this.pointerX = param2;", "this.pointerY = param3;", "if(this.arrange != null && this.arrange.visible)"}) && !Has(pointer, "\"Module\"") &&
			Has(adapt, "want.Module = (this.nativeOn(\"ModuleInfoCard_mc\") || this.browser.previewRow() != null) && !hangar && !flightOn;") &&
			Has(FunctionBody(hub, "cardData", "internal"), "return preview != null ? preview : this.dModule;"),
		"the Selected Module card shows the game's module or a described row and nothing else: no hold, and a pointer move never touches it");
	Expect(Has(FunctionBody(hub, "openAssign", "internal"), "\" same=\" + (row.twins is Array ? (row.twins as Array).length : 1));") &&
			Has(readme, "a module selected on the ship included") && Has(readme, "a save writes each of them") && Has(readme, "the panel says the part is saved under its name") &&
			Has(readme, "The button is dim only on a card with no part name.") && Has(readme, "Horizon does not keep it up.") && !Has(readme, "CARD held") &&
			Has(readme, "19. Assign for a module on the ship."),
		"the log and the readme say how a module on the ship is assigned, that the card hides with the game's own, and how to check both in game");
}

// The device in use: the bar's key caps follow the game's control map and its menu object,
// with no listener, timer or file of Horizon's own.
static void CheckController(const fs::path& root)
{
	const std::string hub = ReadFile(root / "actionscript" / "HorizonShipBuilder.as");
	const std::string browser = ReadFile(root / "actionscript" / "HsbBrowser.as");
	const std::string kit = ReadFile(root / "actionscript" / "HsbKit.as");
	const std::string readme = ReadFile(root / "README_P0.md");

	Expect(Has(FunctionBody(hub, "listen"), "this.sub(\"ControlMapData\",function(param1:Object):void { onControlMap(param1); });") &&
			InOrder(FunctionBody(hub, "onControlMap", "internal"), {"this.dControls = param1.vMappedEvents as Array;", "this.setPad(uint(param1.uiController),\"feed\");", "this.markAll();"}) &&
			InOrder(FunctionBody(hub, "setPad"), {"var ui:uint = param1 == PAD_UNSET ? 0 : param1;", "var changed:Boolean = (ui > 0) != (this.padUi > 0);", "this.padUi = ui;", "if(!changed) { return; }",
				"this.note(\"PAD ui=\" + ui + \" src=\" + param2 + \" rows=\"", "if(this.debugOn && ui > 0) { this.notePadMap(); }"}),
		"the control map feed sets the device, and only a change of device is logged (the bindings only with the probe)");
	const std::string sync = FunctionBody(hub, "syncPad");
	Expect(InOrder(sync, {"this.host[\"uiController\"]", "if(ui == PAD_UNSET || ui == this.docUi) { return; }", "var first:Boolean = this.docUi == PAD_UNSET;", "this.docUi = ui;",
				"if((ui > 0) == (this.padUi > 0) || (first && ui == 0)) { return; }", "BSUIDataManager.GetDataFromClient(\"ControlMapData\").data;", "this.setPad(ui,\"doc\");", "this.markAll();"}) &&
			CountOf(hub, "this.syncPad();") == 1 && InOrder(FunctionBody(hub, "adapt"), {"if(this.callbackHeld) { return; }", "this.syncPad();", "this.paintDirty();"}) &&
			!Has(sync, "addEventListener") && !Has(sync, "callDll") && !Has(sync, ".send("),
		"between feeds the device follows the game's menu object, on settle frames only, when its value changed; nothing is listened for or sent");
	const std::string map = FunctionBody(hub, "notePadMap");
	Expect(InOrder(map, {"while(i < rows.length && lines < PADMAP_LINES)", "String(row.strUserEventName) + \"=\" + button", "this.note(\"PADMAP \" + pairs.join(\" \"));"}) &&
			CountOf(hub, "this.notePadMap();") == 1,
		"the controller's bindings are written by name, capped, from one place");
	Expect(InOrder(FunctionBody(hub, "closeCap", "internal"), {"if(!(this.padUi > 0)) { return \"ESC\"; }", "var cap:String = this.keyName(\"Cancel\");", "return cap.length > 0 ? cap : \"B\";"}) &&
			Has(FunctionBody(hub, "paintCluster"), "var capLabel:String = !this.padOn && this.keyHide.length > 0 && this.keyHide != \"0\" && this.keyClash(this.keyHide).length == 0 ? this.keyHide : \"\";") &&
			Has(FunctionBody(browser, "findBox"), "var key:String = !this.hsb.padOn && this.hsb.keyFind.length > 0 && this.hsb.keyFind != \"0\" ? this.hsb.keyFind : \"\";") &&
			Has(FunctionBody(browser, "closeWord"), "return this.hsb.padOn ? HsbKit.capWords(this.hsb.closeCap()) : \"Esc\";") && CountOf(browser, "this.closeWord() + \" returns to the parts\"") == 1 &&
			InOrder(FunctionBody(kit, "closeCap", "internal"), {"param4 == \"ESC\" ? param2 : param2 + this.keycapWidth(\"ESC\",param5) - this.keycapWidth(param4,param5);", "return this.keycap(param1,x,param3,param4,LABEL,param5);"}),
		"with a controller Horizon's keyboard keys show no cap, and a popup's close cap is the game's Cancel button, ending where ESC ends");
	for(const char* name : {"HsbDialog.as", "HsbPillEditor.as", "HsbColumns.as", "HsbPillImport.as"})
	{
		const std::string pop = ReadFile(root / "actionscript" / name);
		Expect(CountOf(pop, "k.closeCap(this,") == 1 && Has(pop, "this.hsb.closeCap(),") && !Has(pop, "\"ESC\",HsbKit.LABEL"), std::string(name) + " draws its close cap from the device in use");
	}
	const std::string settings = ReadFile(root / "actionscript" / "HsbSettings.as");
	Expect(InOrder(FunctionBody(settings, "paintFoot"), {"var pad:Boolean = this.hsb.padOn;", "pad ? \"CONTROLLER\" : \"KEYBOARD\"",
				"pad ? this.footKeys() : [[\"UP/DN\",\"SELECT\"],[\"L/R\",\"CHANGE\"],[\"ENTER\",\"OK\"],[\"ESC\",\"CANCEL\"],[\"/\",\"SEARCH\"]];"}) &&
			Has(FunctionBody(settings, "footKeys"), "[[\"D-PAD\",\"SELECT / CHANGE\"],[HsbKit.capWords(ok.length > 0 ? ok : \"A\"),\"OK\"],[HsbKit.capWords(this.hsb.closeCap()),\"CANCEL\"]]"),
		"the Settings legend is the keyboard's as before, and the controller's with a controller");
	Expect(Has(readme, "- The device in use.") && Has(readme, "`PAD ui=<n> src=<feed|doc> rows=<n>`") && Has(readme, "`PADMAP`") && Has(readme, "20. Controller prompts."),
		"the readme says how the prompts follow the device, what is logged, and how to check it in game");
}

// ASSIGN on the bottom prompt bar: one answer from the card, a key the plugin watches only
// while the prompt is up, and a controller event the game leaves free.
static void CheckBarAssign(const fs::path& root)
{
	const std::string hub = ReadFile(root / "actionscript" / "HorizonShipBuilder.as");
	const std::string settings = ReadFile(root / "actionscript" / "HsbSettings.as");
	const std::string plugin = ReadFile(root / "src" / "probe.cpp");
	const std::string input = ReadFile(root / "src" / "hsb_input.h");
	const std::string ini = ReadFile(root / "Interface" / "HorizonUI" / "shipbuilder" / "HorizonShipBuilder.default.ini");
	const std::string readme = ReadFile(root / "README_P0.md");

	const std::string hints = FunctionBody(hub, "paintHints");
	Expect(InOrder(hints, {"this.assignDrawn = this.assignOn;", "b.wipe();", "items.push({\"cap\":cap,\"lab\":lab,\"event\":String(hint.sEvent),\"idx\":i});", "if(this.assignOn)", "k.put(assignLab,\"ASSIGN\");",
				"items.push({\"cap\":this.assignCap(),\"lab\":assignLab,\"event\":\"\",\"assign\":true});", "if(it.assign == true) { b.hit(start - 4,0,x - start - 10,h,\"assign\"); }",
				"else { b.hit(start - 4,0,x - start - 10,h,\"hint\",it.event); }"}) &&
			!Has(hints, "assignTarget") && Has(FunctionBody(hub, "act", "internal"), "case \"assign\": this.openAssign(); break;"),
		"ASSIGN is the last prompt on the bar, drawn from the card's answer, and a press on it opens Assign");
	const std::string dirty = FunctionBody(hub, "paintDirty");
	Expect(InOrder(dirty, {"try { this.paint(key); painted++; }", "if(this.assignOn != this.assignDrawn)", "try { this.paint(\"Hints\"); painted++; }", "if(seen > 0) { this.dirty = {}; }"}) &&
			CountOf(hub, "this.browser.assignTarget()") == 1 && CountOf(hub, "this.assignOn = ") == 1,
		"the bar is painted again only when the card's answer changed, and the part is looked up in one place");
	Expect(InOrder(FunctionBody(hub, "assignCap", "internal"), {"if(this.padUi > 0)", "if(this.padAssignEvent.length == 0) { return \"\"; }",
				"return this.padAssignButton.length > 0 ? buttonLabel(this.padAssignButton,true) : this.keyName(this.padAssignEvent);",
				"return this.keyClash(this.keyAssign).length > 0 ? \"\" : this.keyAssign;"}) &&
			InOrder(FunctionBody(hub, "onKey"), {"if(!this.hotkeysAllowed()) { return; }", "if(param1 == \"assign\" && this.assignOn)", "this.note(\"ASSIGN by=key\");", "this.openAssign();"}) &&
			Has(hub, "internal var keyAssign:String = \"N\";") && Has(FunctionBody(hub, "applyKey"), "case \"keyassign\": this.keyAssign = v; this.noteKeys(); break;"),
		"the Assign key shows on the prompt unless the game uses it, and acts only while the prompt is up and Horizon's keys are allowed");
	const std::string resolve = FunctionBody(hub, "resolveAssignPad");
	Expect(Has(hub, "private static const PAD_ASSIGN_EVENTS:Array = [\"Select\"];") && Has(hub, "internal var padAssign:String = \"auto\";") &&
			Has(hub, "internal var padAssignButton:String = \"\";") && !Has(hub, "padFree") &&
			InOrder(resolve, {"if(this.padUi > 0 && this.padAssign != \"0\" && this.padAssign.length > 0)", "var names:Array = auto ? PAD_ASSIGN_EVENTS : [this.padAssign];",
				"button = this.padButton(String(names[i]));", "if(button.length > 0 || !auto) { ev = String(names[i]); }", "else { why = this.padWhy; }",
				"var changed:Boolean = ev != this.padAssignEvent || button != this.padAssignButton;",
				"var line:String = \"ASSIGN pad=\" + (ev.length > 0 ? ev : \"none\") + \" button=\" + (button.length > 0 ? button : \"none\") + \" set=\" + this.padAssign + (why.length > 0 ? \" why=\" + why : \"\");",
				"if(!changed && (!(this.padUi > 0) || line == this.padAssignNoted)) { return; }", "this.note(line);", "this.mark(\"Hints\");"}) &&
			InOrder(FunctionBody(hub, "padButton"), {"this.padWhy = \"unlisted\";", "if(row != null && String(row.strUserEventName) == param1 && row.strButtonName != null && String(row.strButtonName).length > 0 && builderRow(row))",
				"var other:String = this.padSharer(String(row.strButtonName),param1);", "if(other.length == 0)", "return String(row.strButtonName);", "this.padWhy = \"shared:\" + other;", "return \"\";"}) &&
			InOrder(FunctionBody(hub, "padSharer"), {"if(row != null && String(row.strUserEventName) != param2 && builderRow(row))",
				"if(String(row.strButtonName) == param1 || (names != null && names.indexOf(param1) >= 0)) { return String(row.strUserEventName); }", "return \"\";"}) &&
			CountOf(hub, "this.resolveAssignPad();") == 3 &&
			Has(FunctionBody(hub, "applyKey"), "this.padAssign = /^[A-Za-z0-9_]{1,24}$/.test(v) ? v : \"auto\";"),
		"the controller's Assign event is the View button's when the game's control map leaves that button free, chosen when the map, the device or the setting changes");
	// The control map lists every context of the game; only the builder's are asked.
	Expect(Has(hub, "private static const BUILDER_CONTEXT_STEMS:Array = [\"ShipBuilder\",\"SpaceshipEditor\"];") &&
			Has(hub, "private static const BUILDER_CONTEXTS:Array = [\"BasicMenuNav\",\"VirtualController\"];") && !Has(hub, "\"MainGameplay\"") &&
			InOrder(FunctionBody(hub, "builderRow", "private static"), {"var context:String = param1.sContextName != null ? String(param1.sContextName).toLowerCase() : \"\";", "if(context.length == 0) { return true; }",
				"if(context == String(BUILDER_CONTEXTS[i]).toLowerCase()) { return true; }", "if(context.indexOf(String(BUILDER_CONTEXT_STEMS[i]).toLowerCase()) == 0) { return true; }", "return false;"}) &&
			Has(readme, "only the contexts the game runs in the builder are asked") && Has(readme, "an event of `MainGameplay` is never the reason"),
		"a button is free for ASSIGN when no event of the builder's contexts has it: a gameplay binding on the same button is not asked");
	// The same for Horizon's keyboard keys: H is a gameplay key, and that is no clash here.
	const std::string keyRow = FunctionBody(hub, "keyRow");
	const std::string noteKeys = FunctionBody(hub, "noteKeys", "internal");
	Expect(InOrder(keyRow, {"if(param1 == null || param1.length != 1 || param1 == \"0\" || this.dControls == null || this.padUi > 0) { return null; }",
				"if(row != null && pcLabel(String(row.strButtonName)).toUpperCase() == want && builderRow(row) == param2) { return row; }", "return null;"}) &&
			InOrder(FunctionBody(hub, "keyClash", "internal"), {"var row:Object = this.keyRow(param1,true);", "return row != null ? String(row.strUserEventName) : \"\";"}) &&
			InOrder(FunctionBody(hub, "keyCode"), {"if(this.keyClash(param1).length > 0) { return 0; }", "return param1.toUpperCase().charCodeAt(0);"}) &&
			Has(FunctionBody(hub, "pushState"), "\" hide=\" + (hotkeys ? this.keyCode(this.keyHide) : 0)"),
		"a Horizon key is given up only to an event of the builder's contexts, and STATE names it to the plugin otherwise");
	Expect(InOrder(noteKeys, {"if(!this.debugOn) { return; }", "var row:Object = live ? this.keyRow(key,true) : null;", "var other:Object = live ? this.keyRow(key,false) : null;",
				"if(line == this.keysNoted) { return; }", "this.keysNoted = line;", "this.note(line);"}) &&
			CountOf(hub, "this.noteKeys();") == 6 && CountOf(settings, "noteKeys();") == 3 && !Has(FunctionBody(hub, "pushState"), "noteKeys") && !Has(FunctionBody(hub, "paintCluster"), "noteKeys") &&
			!Has(noteKeys, "getTimer") && !Has(keyRow, "getTimer"),
		"the KEYS line is written with the probe on, when the map, the device or a key changes, and never from a paint or the state line");
	Expect(Has(readme, "`KEYS hide=<on|off|game:event> find=<...> assign=<...>`") && Has(readme, "H is a gameplay key of the game") && !Has(noteKeys, "key.toUpperCase()") &&
			Has(readme, "It never holds key names, typed characters, pill or scheme names, or file contents.") &&
			Has(readme, "Type an h in Find and in the Rename Ship field"),
		"the readme says why H did nothing, what the KEYS line shows and how to check the key in game");
	Expect(InOrder(FunctionBody(hub, "wantsEvent", "public"), {"if(param2 && !capture && this.assignOn && param1.length > 0 && param1 == this.padAssignEvent && this.hotkeysAllowed())", "this.note(\"ASSIGN by=pad\");", "this.openAssign();"}) && Has(hub, "\"Xenon_Select\":\"VIEW\""),
		"the event's press opens Assign in front of the game's own handling, and its button has a label for the prompt");
	Expect(InOrder(input, {"int assignChar = 0;", "const int assign = StateInt(line, \"assign\", prev.assignChar);", "s.assignChar = assign >= 0 && assign < 128 ? assign : 0;",
				"} else if (s.assignChar != 0 && ch == s.assignChar) {", "call.token = \"assign\";"}) &&
			Has(plugin, "blob += \"keyassign=\" + hsb::SettingOr(ini, \"Keys\", \"Assign\", hsb::kAssignKeyDefault) + \"\\n\";") &&
			InOrder(plugin, {"const bool padOk = hsb::CheckSetting(\"Keys\", \"AssignPad\", hsb::SettingOr(ini, \"Keys\", \"AssignPad\", hsb::kAssignPadDefault), pad);",
				"blob += std::string(\"padassign=\") + (padOk ? pad.value : std::string(hsb::kAssignPadDefault)) + \"\\n\";"}) &&
			std::string(hsb::kAssignKeyDefault) == "N" && std::string(hsb::kAssignPadDefault) == "auto" &&
			hsb::SettingOr(ini, "Keys", "Assign", "") == hsb::kAssignKeyDefault && hsb::SettingOr(ini, "Keys", "AssignPad", "") == hsb::kAssignPadDefault,
		"the plugin watches the key the movie names, hands both settings to the movie through the whitelist, and the installed defaults agree");
	Expect(Has(settings, "{p:\"keys\",k:\"keyassign\",n:\"ASSIGN\",d:\"Opens Assign for the part on the Selected Module card.\"") &&
			InOrder(FunctionBody(settings, "keyOf"), {"if(param1 == \"keyhide\") { return this.hsb.keyHide; }", "if(param1 == \"keyassign\") { return this.hsb.keyAssign; }", "return this.hsb.keyFind;"}) &&
			CountOf(settings, "this.keyOf(") == 2 && Has(FunctionBody(settings, "setKey"), "else if(param1 == \"keyassign\") { this.hsb.keyAssign = param2; }") &&
			Has(settings, "if(String(b.keyassign) != h.keyAssign) { h.setSetting(\"Keys\",\"Assign\",h.keyAssign); }") && Has(settings, "h.keyAssign = String(b.keyassign);") &&
			Has(FunctionBody(settings, "applyDefault"), "else if(param2 == \"Assign\") { h.keyAssign = param3; }") && !Has(settings, "AssignPad"),
		"Settings has the Assign key row, saves it, puts it back on Cancel and resets it; the controller event is set by hand");
	Expect(Has(readme, "The same Assign is on the bottom prompt bar") && Has(readme, "`ASSIGN pad=<event|none> button=<name|none> set=<setting>`") && Has(readme, "`ASSIGN by=<key|pad>`") &&
			Has(readme, "takes the View button, which is the game's Select event") && Has(readme, "the same log showed a press of it reaching this menu under that name") &&
			Has(readme, "the prompt shows no button on a controller and Assign is reached from the part menu of the parts list") && !Has(readme, "Whether the game hands either of those events") &&
			Has(ini, "auto takes the View button (the game's Select event)") && Has(readme, "the bottom prompt bar ends with ASSIGN and its key"),
		"the readme says how ASSIGN on the bar works with the mouse, the key and the controller, why the View button was picked, and how to check it in game");
}

// The part menu of the parts list: a press or Accept on a part opens it when the setting
// is on, and is the game's placement when it is off.
static void CheckPartMenu(const fs::path& root)
{
	const std::string hub = ReadFile(root / "actionscript" / "HorizonShipBuilder.as");
	const std::string browser = ReadFile(root / "actionscript" / "HsbBrowser.as");
	const std::string settings = ReadFile(root / "actionscript" / "HsbSettings.as");
	const std::string plugin = ReadFile(root / "src" / "probe.cpp");
	const std::string ini = ReadFile(root / "Interface" / "HorizonUI" / "shipbuilder" / "HorizonShipBuilder.default.ini");
	const std::string readme = ReadFile(root / "README_P0.md");

	const std::string open = FunctionBody(browser, "openPart");
	Expect(InOrder(open, {"if(!this.hsb.partMenu || this.lap != null || this.readOnly || this.browseTab.length > 0 || this.upgrade) { return false; }", "if(this.rowById(param1) == null) { return false; }",
				"this.selectPart(param1);", "{\"label\":\"Place part\",\"id\":\"part\",\"data\":\"place\"}", "{\"label\":\"Assign\\u2026\",\"id\":\"part\",\"data\":\"assign\"}",
				"{\"label\":\"Reset part\",\"id\":\"part\",\"data\":\"reset\",\"accent\":true}", "HsbDialog.menuLater(this.kit,this.hsb,\"PART\",items,", "var row:Object = self.rowById(param1);",
				"self.placePart(param1);", "if(row != null) { HsbAssign.open(self.kit,self.hsb,row); }", "if(row != null) { self.resetRow(row); }", "self.anchorUnder(param5,param1);",
				"if(param2) { param5.focusFirst(); }", "this.hsb.note(\"PART menu key=\" + (param2 ? 1 : 0));", "return true;"}) &&
			!Has(open, "callDll") && !Has(open, ".send(") && !Has(open, "new HsbDialog"),
		"the part menu selects the part and asks for a menu on the next settle frame: Place part, Assign, Reset part; nothing is built or sent in the press");
	Expect(InOrder(FunctionBody(browser, "onAct", "override internal"), {"if(movedPick != null) { this.openMoved(movedPick); }", "else if(!this.openPart(String(param2)))", "this.movedSel = \"\";", "this.placePart(String(param2));"}) &&
			CountOf(browser, "this.placePart(") == 3,
		"a press on a part opens the part menu, or places the part as before when the menu is off or does not apply");
	Expect(			InOrder(FunctionBody(browser, "acceptKey"), {"var taken:Boolean = this.enterTaken;", "this.enterTaken = false;", "if(!this.hsb.partMenu)", "if(this.sessionHold && this.selId.length > 0) { this.placeVisible(this.selId); return true; }", "if(placeId.length > 0) { this.previewForPlace(placeId); }", "return false;", "if(taken || this.hsb.acceptBusy()) { return true; }", "if(this.sessionHold && this.selId.length > 0) { return this.openVisibleMenu(true); }",
				"id = this.entryId(list != null ? list.selectedEntry : null);", "return id.length > 0 && this.openPart(id,true);"}) &&
			InOrder(FunctionBody(browser, "onListKey"), {"if(code == ENTER_KEY)", "if(this.hsb.partMenu && this.hsb.acceptBusy()) { this.enterTaken = true; }", "return;", "if(code != ARROW_DOWN && code != ARROW_UP) { return; }"}) &&
			CountOf(browser, "this.enterTaken = true;") == 1 &&
			Has(FunctionBody(hub, "acceptBusy", "internal"), "return this.capturing() || this.frame() - this.lastOk < DOUBLE_FRAMES;") && CountOf(browser, "this.acceptKey()") == 1,
		"Enter let go on the game's list opens the part menu; with the menu off it is the game's, and a popup's own Accept never acts on the list too, however long the key is held");
	Expect(InOrder(FunctionBody(browser, "resetRow"), {"if(this.saveAssign([this.assignLine(param1,\"\",\"\",\"\",\"\",\"R\")]))", "this.hsb.note(\"PART reset\");", "this.assignFailed();"}) &&
			InOrder(FunctionBody(browser, "assignFailed"), {"this.jumpHintAt = this.tabName;", "this.jumpHint = this.assignFailText();", "this.invalidate();"}) &&
			Has(FunctionBody(browser, "moveBack"), "this.assignFailed();") && CountOf(browser, "this.jumpHint = this.assignFailText();") == 1 &&
			InOrder(FunctionBody(browser, "anchorMoved"), {"var row:Object = this.movedNear(param2,0);", "if(row != null) { this.anchorUnder(param1,String(row.id)); }"}) &&
			Has(FunctionBody(browser, "anchorUnder"), "var at:Object = this.hitFor(\"leaf\",param2);"),
		"Reset part writes the reset line the Assign panel writes, and both row menus share one anchor and one failure line");
	Expect(Has(hub, "internal var partMenu:Boolean = true;") && Has(FunctionBody(hub, "applyKey"), "case \"partmenu\": this.partMenu = v != \"0\"; break;") &&
			Has(plugin, "blob += \"partmenu=\" + hsb::SettingOr(ini, \"Layout\", \"PartMenu\", hsb::kPartMenuDefault) + \"\\n\";") &&
			std::string(hsb::kPartMenuDefault) == "1" && hsb::SettingOr(ini, "Layout", "PartMenu", "") == hsb::kPartMenuDefault,
		"the part menu is on by default in the movie, the plugin and the installed ini");
	Expect(Has(settings, "{p:\"list\",k:\"partmenu\",n:\"PART MENU\",") && Has(FunctionBody(settings, "toggleOn"), "if(param1 == \"partmenu\") { return h.partMenu; }") &&
			Has(FunctionBody(settings, "flip"), "else if(param1 == \"partmenu\") { h.partMenu = !h.partMenu; }") &&
			Has(FunctionBody(settings, "commit"), "if((b.partmenu == true) != h.partMenu) { h.setSetting(\"Layout\",\"PartMenu\",h.partMenu ? \"1\" : \"0\"); }") &&
			Has(FunctionBody(settings, "revert"), "h.partMenu = b.partmenu == true;") && Has(FunctionBody(settings, "applyDefault"), "else if(param2 == \"PartMenu\") { h.partMenu = param3 != \"0\"; }"),
		"Settings has the switch on its LIST page, saves it on OK, puts it back on Cancel and resets it");
	Expect(Has(readme, "- The part menu.") && Has(readme, "`PartMenu=0`") && Has(readme, "`PART menu key=<0|1>`") && Has(readme, "21. Part menu.") &&
			Has(readme, "was not seen in game before this was written"),
		"the readme says what the part menu does, how to turn it off, what is logged, what is not confirmed and how to check it in game");
}

// Purpose: pin how a pill that names parts lists them from every tab.
// Inputs: the shipbuilder folder. Outputs: failures through Expect.
// Dependencies: HsbPillModel.as, HsbBrowser.as, HsbPillEditor.as, README_P0.md.
// Author: Moragar. Last modified: 2026-12-12.
static void CheckPillReach(const fs::path& root)
{
	const fs::path as = root / "actionscript";
	const std::string model = ReadFile(as / "HsbPillModel.as");
	const std::string browser = ReadFile(as / "HsbBrowser.as");
	const std::string editor = ReadFile(as / "HsbPillEditor.as");
	const std::string readme = ReadFile(root / "README_P0.md");

	// Which pills reach other tabs: the model decides, from the rules and the scope.
	const std::string names = FunctionBody(model, "names", "internal static");
	Expect(Has(names, "if((field == \"maker\" || field == \"tag\" || field == \"category\") && values != null && values.length > 0) { named++; }") &&
			   Has(names, "else if(hasBackend(field)) { other++; }") && Has(names, "return named > 0 && (String(param1.match) != \"any\" || other == 0);"),
		"a pill names parts when a maker, tag or category rule decides it; a limit never does");
	const std::string reaches = FunctionBody(model, "reaches", "internal static");
	Expect(InOrder(reaches, {"if(!names(param1)) { return false; }", "return tabs == null || tabs.indexOf(\"*\") >= 0 || tabs.length > 1;"}),
		"only a pill for more than one tab reaches other tabs");
	const std::string signature = FunctionBody(model, "signature", "internal static");
	Expect(Has(signature, "String(param1.match)") && Has(signature, "String(rules[i].field)") && Has(signature, "values.join(") && !Has(signature, "param1.name") && !Has(signature, "param1.id"),
		"a pill's signature is its scope, match mode and rules, not its name");

	// The list: after the open tab's own rows, from the saved lists, and only when asked for.
	const std::string rebuild = FunctionBody(browser, "rebuild");
	Expect(InOrder(rebuild, {"this.reachShown = 0;", "if(this.findListed())", "this.appendBucket(out,order,moved,\"c:\");", "var reach:Array = this.pillReach();",
							   "this.reachShown = reach.length;", "this.unchecked += this.reachUnsure;", "this.appendBucket(out,order,reach,\"t:\");", "this.flat = out;"}),
		"parts from other tabs come last, after Moved here, and their unknowns are counted");
	Expect(Has(FunctionBody(browser, "appendBucket"), "(param4 == \"t:\" ? \"From \" + String(param3[i].from) : String(param3[i].category))"),
		"their groups are headed From and the category or tab");
	const std::string view = FunctionBody(browser, "reachView");
	Expect(Has(view, "return !this.grid && !this.readOnly && !this.upgrade && this.lap == null && this.horizonCat.length == 0 && this.browseTab.length == 0 && this.tabName.length > 0 && this.partCacheTabs.length > 0;"),
		"only the game's own tab as a plain list shows parts of other tabs");
	const std::string reach = FunctionBody(browser, "pillReach");
	Expect(InOrder(reach, {"if(!this.reachView() || this.pillsOut()) { return []; }", "var on:Array = this.hsb.pills.onFor(this.tabId);", "reaching = HsbPillModel.reaches(on[i]);", "if(!reaching) { return []; }",
							 "var pool:Array = this.reachPoolRows();", "pillsKey(on);", "if(this.reachMemo == null || this.reachKey != key)", "var hits:Array = this.reachScan(on,pool,credits);",
							 "hits.length > REACH_CAP ? hits.slice(0,REACH_CAP) : hits;", "this.reachKey = key;", "return this.reachMemo.rows as Array;"}),
		"no saved list is read unless a pill that is on reaches other tabs, and the answer is kept until an input changes");
	Expect(Has(reach, "if(this.hsb.debugging) { this.hsb.note(\"PILLS reach on=\" + on.length + \" pool=\" + pool.length + \" hits=\" + hits.length + \" listed=\" + listed.length + \" unsure=\" + unsure); }") &&
			   !Has(reach, ".name") && !Has(reach, ".label"),
		"the reach line is written with Probe=1 only and holds counts, no part or pill name");
	Expect(Has(browser, "private static const REACH_CAP:int = 200;"), "at most 200 parts of other tabs are listed");
	const std::string pool = FunctionBody(browser, "reachPoolRows");
	Expect(InOrder(pool, {"if(this.reachPool != null && this.reachPoolKey == key) { return this.reachPool; }", "this.askPoolMakers();", "key = this.reachPoolId();",
							"if(tab != this.tabName && saved != null)", "if(ids[id] != true)", "if(this.catFromIndex(id) != this.tabName)", "var r:Object = this.poolRow(saved[i],tab,out.length);",
							"r.id = \"find:p\" + out.length;", "r.findOnly = true;", "this.reachPool = out;", "this.reachPoolKey = key;"}),
		"the pool is built once per change, of other tabs' saved rows, each as a saved row a press jumps to");
	Expect(Has(FunctionBody(browser, "reachPoolId"), "this.tileGen + \"|\" + this.formGen + \"|\" + this.makerGen + \"|\" + this.partCacheN + \"|\" + this.rows.length") &&
			   Has(FunctionBody(browser, "askMakers"), "if(answered > 0) { this.formGen++; }"),
		"a new list, a new saved row or a new maker answer builds the pool again");
	const std::string scan = FunctionBody(browser, "reachScan");
	Expect(InOrder(scan, {"var ok:Boolean = this.otherFilters(r);", "if(!HsbPillModel.onTab(param1[p],String(c.tabKey))) { ok = false; }", "var t:int = HsbPillModel.test(param1[p],r,c);",
							"if(t == 0) { ok = false; }", "else if(t == 2) { soft = true; }", "r.unsure = soft;"}),
		"every pill must apply on the part's own tab and none may fail; unknown data passes and is marked");
	const std::string count = FunctionBody(browser, "countReach", "internal");
	Expect(InOrder(count, {"if(!this.reachView() || !HsbPillModel.names(param1) || !HsbPillModel.onTab(param1,this.tabId)) { return 0; }",
							 "HsbPillModel.reaches(param1) ? param1 : {\"tabs\":[\"*\"],\"match\":param1.match,\"rules\":param1.rules}", "if(String(on[i].id) != param2) { pills.push(on[i]); }",
							 "if(key != this.reachCountKey)", "return this.reachCountN;"}),
		"the editor's count takes the draft for all tabs, leaves out the pill it replaces and is kept until it changes");
	Expect(Has(FunctionBody(browser, "hiddenText"), "if(this.reachShown > 0) { out += \" \\u00B7 \" + (this.reachTotal > this.reachShown ? this.reachShown + \" of \" + this.reachTotal : String(this.reachShown)) + \" from other tabs\"; }"),
		"the status line counts the parts from other tabs");
	const std::string paint = FunctionBody(editor, "paint", "internal");
	Expect(InOrder(paint, {"\"APPLIES TO\"", "if(applies < 0)", "var moreN:int = this.browser.countReach(this.draft,this.orig != null ? String(this.orig.id) : \"\");",
							 "applies == 1 ? \"Adds \" + moreN + \" from other tabs\" : \"ALL TABS adds \" + moreN"}),
		"the editor says beside APPLIES TO what the list adds from other tabs");
	// No work outside a rebuild or an editor paint.
	for (const std::string& fn : {std::string("pillReach"), std::string("reachPoolRows"), std::string("reachScan")}) {
		const std::string body = FunctionBody(browser, fn);
		Expect(!Has(body, "ENTER_FRAME") && !Has(body, "addEventListener") && !Has(body, "Timer") && !Has(body, "ExternalInterface"), fn + " adds no listener, timer or plugin call of its own");
	}
	Expect(CountOf(browser, "this.pillReach()") == 1 && CountOf(browser, "this.reachScan(") == 2, "the other tabs are tested from rebuild and the editor's count only");
	Expect(Has(readme, "- Pills and other tabs. A pill filters the list of the open tab.") && Has(readme, "`From <category or tab>`") && Has(readme, "`N of M from other tabs`") &&
			   Has(readme, "`PILLS reach on=<pills on> pool=<parts of other tabs> hits=<parts kept> listed=<parts shown> unsure=<not checked yet>`") &&
			   Has(readme, "these rows are reached with the pointer, not with the list keys") && Has(readme, "22. A pill across tabs."),
		"the README says what a pill lists from other tabs, its limits, its log line and the desktop gate");
}

static void CheckCardPreview(const fs::path& root)
{
	const std::string hub = ReadFile(root / "actionscript" / "HorizonShipBuilder.as");
	const std::string browser = ReadFile(root / "actionscript" / "HsbBrowser.as");

	// The pointer: change-driven, and a rest before the game is asked.
	const std::string hover = FunctionBody(browser, "onHover", "override internal");
	Expect(InOrder(hover, {"if(id == this.hoverId) { return; }", "this.hoverId = id;", "this.hoverAt = this.hsb.frame();",
				"if(id.length > 0) { this.hsb.holdFor(int((DWELL_FRAMES + 2) * 1000 / 60)); }"}) &&
			!Has(hover, "selectPart") && !Has(hover, ".send(") && !Has(hover, "callDll") && !Has(hover, "paint") && !Has(hover, "rebuild") &&
			Has(browser, "private static const DWELL_FRAMES:int = 5;"),
		"a pointer move does nothing while the row under it is the same, and a new row only arms the settle: the game is asked after the rest");
	const std::string tick = FunctionBody(browser, "tick", "internal");
	Expect(InOrder(tick, {"this.hsb.frame() - this.hoverAt >= DWELL_FRAMES", "this.hoverAt = -1;", "this.selectPart(this.hoverId);",
				"if(this.hsb.debugging) { this.hsb.note(\"HOVER pick took=\" + (this.selId == this.hoverId ? 1 : 0)); }"}),
		"the rest is decided once, and the log says whether the game's list took the row");

	// A row the game is not listing: described by Horizon, nothing sent.
	const std::string row = FunctionBody(browser, "previewRow", "internal");
	const std::string card = FunctionBody(browser, "previewCard", "internal");
	const std::string moved = FunctionBody(browser, "previewMoved", "internal");
	Expect(InOrder(row, {"if(!this.visible || this.readOnly || this.grid || this.lap != null || this.data == null || !Boolean(this.data.bShowWidget)) { return null; }",
				"if(this.hoverId.indexOf(\"find:\") == 0)", "var id:String = this.keyRow.length > 0 ? this.keyRow : this.movedSel;", "return id.length > 0 ? this.movedNear(id,0) : null;"}),
		"the described row is the saved row under the pointer, else the Moved-here row under the keys or with its menu open, and never a row of the game's list");
	bool quiet = true;
	for (const std::string* body : { &row, &card, &moved }) {
		for (const char* bad : { ".send(", "callDll", "hsbDll", "selectedIndex", "previewById", "selectPart", "rebuild(", "refeed(", "invalidate(" }) {
			if (Has(*body, bad)) quiet = false;
		}
	}
	Expect(quiet && !row.empty() && !card.empty() && !moved.empty(), "describing a saved row sends nothing to the game or the plugin and builds no list");
	Expect(InOrder(card, {"var c:Object = this.seen[String(row.formId)];", "var info:Object = c != null ? c.info : null;", "\"hsbRow\":row,"}) &&
			Has(FunctionBody(browser, "learn", "internal"), "row.info = param1;") &&
			InOrder(moved, {"if(now == this.previewShown) { return false; }", "this.previewShown = now;",
				"this.hsb.note(\"HOVER card seen=\" + (c != null && c.info != null ? 1 : 0) + \" moved=\" + (row.moved == true ? 1 : 0));"}),
		"a part the game described earlier in the visit is shown from what was kept, and the log line has two flags and no name");
	Expect(Has(FunctionBody(browser, "selectPart"), "this.movedSel = \"\";"), "a row of the game's list selected later takes the card back from a picked Moved-here row");

	// The hub: the card follows on a settle pass and is painted from one source.
	const std::string adapt = FunctionBody(hub, "adapt");
	Expect(InOrder(adapt, {"if(this.browser.previewMoved()) { this.dirty.Module = true; }", "want.Module = (this.nativeOn(\"ModuleInfoCard_mc\")", "this.browser.previewRow() != null", "&& !hangar && !flightOn;",
				"this.paintDirty();"}) && CountOf(hub, "previewMoved()") == 1,
		"the card is marked on the settle pass that finds another row under the pointer or the keys, and stays up for it when the game shows no card");
	const std::string paint = FunctionBody(hub, "paintCard");
	Expect(InOrder(FunctionBody(hub, "cardData", "internal"), {"this.browser.previewCard()", "this.dModule"}) &&
			InOrder(paint, {"var data:Object = this.cardData();", "var own:Boolean = data.hsbRow != null;", "var chip:String = own ? \"\" : diffText(stat);", "k.put(where,String(data.hsbNote));",
				"if(own && data.iModuleCost == null && data.iModuleMass == null)", "if(!own && st != null && Boolean(st.bShowingPreview)", "if(!own && cost != null"}) &&
			CountOf(paint, "this.dModule") == 0 && Has(FunctionBody(browser, "assignTarget", "internal"), "if(card.hsbRow != null) { return this.formRow(card.hsbRow); }"),
		"one painter draws the game's card and a saved row's, the saved row with no comparison with the ship, and ASSIGN acts on the described part");

	const std::string readme = ReadFile(root / "README_P0.md");
	Expect(Has(readme, "The Selected Module card describes the part the pointer or the keys are on, with no click.") && Has(readme, "`HOVER pick took=<0|1>`") &&
			Has(readme, "`HOVER card seen=<0|1> moved=<0|1>`") && Has(readme, "nothing is asked of the game for a part it is not offering on the open tab") && Has(readme, "18. Part info without a click."),
		"the readme says what the card shows without a click, what it cannot show, and what the log holds");
}

static void CheckTagDropdown(const fs::path& root)
{
	const std::string assign = ReadFile(root / "actionscript" / "HsbAssign.as");
	const std::string open = FunctionBody(assign, "openTagMenu");
	Expect(InOrder(open, {"var list:Array = this.tagList();", "var current:int = this.tagIndex(list);", "{\"label\":TAG_NONE,\"id\":\"tag\",\"data\":0,",
				"items.push({\"label\":TAG_CUSTOM,\"id\":\"tag\",\"data\":list.length + 1,", "var start:int = current > 0 ? current : (list.length > 0 ? 1 : 0);",
				"HsbDialog.menuLater(this.kit,this.hsb,\"TAG\",items,",
				"if(self.pickTag(list,int(param3))) { self.write(false); }", "if(param1) { param9.focusRow(start); }"}) &&
			!Has(open, "new HsbDialog") && !Has(open, "openPop") && !Has(open, "HsbDialog.menu(") && !Has(open, "focusFirst"),
		"the Tag dropdown is the builder's pick menu, asked for and built on the next settle frame, focused on the part's tag when a key opened it");
	const std::string dialogSrc = ReadFile(root / "actionscript" / "HsbDialog.as");
	const std::string focusRow = FunctionBody(dialogSrc, "focusRow", "internal");
	Expect(InOrder(focusRow, {"if(String(this.hits[i].id) == \"row\" && int(this.hits[i].data) == param1 && this.focusable(this.hits[i]))", "this.focusAt = i;", "this.drawFocus();", "return;", "this.focusFirst();"}) &&
			!Has(focusRow, "paint") && !Has(focusRow, "addChild") && !Has(focusRow, "menuAt"),
		"a menu can be opened on one row: the drawn row of that item gets the focus, and the first row when it is not drawn; nothing is repainted or scrolled");
	Expect(Has(ReadFile(root / "README_P0.md"), "Accept opens the list on the part's own tag, or on the first tag in use when the part has none"),
		"the readme says where the Tag list opens for the keys");
	Expect(InOrder(FunctionBody(assign, "tagList"), {"browser.tagNames()", "seen[key] != true", "out.sort(function(a:String, b:String):int"}) &&
			Has(assign, "private static const TAG_CUSTOM:String = \"Custom\\u2026\";") && Has(assign, "private static const TAG_NONE:String = \"(none)\";"),
		"its rows are the tags in use, each once and sorted without case, between (none) and Custom");
	Expect(InOrder(FunctionBody(assign, "beginTag"), {"if(!this.tagCustom) { return; }", "this.focusId = \"tagtext\";", "this.typing = \"tag\";", "this.hsb.beginText(this);"}) &&
			Has(FunctionBody(assign, "onChar", "override internal"), "if(this.typing.length == 0 ||") &&
			InOrder(FunctionBody(assign, "onAct", "override internal"), {"if(param1 == \"tag\") { this.endTyping(); this.openTagMenu(false); return; }", "if(param1 == \"tagtext\") { this.beginTag(); }"}) &&
			Has(FunctionBody(assign, "onKey", "override internal"), "else if(this.focusId == \"tag\") { this.endTyping(); this.openTagMenu(true); }") &&
			InOrder(FunctionBody(assign, "clearPart"), {"this.endTyping();", "saveAssign("}),
		"the panel takes characters only while the text field under the Tag row is shown and typed in");
	Expect(InOrder(FunctionBody(assign, "paint", "override internal"), {"y = this.rowOf(g,w,pad,y,\"tag\",\"$HSB Tag\",\"Tag\",this.tagShown());", "if(this.tagCustom)",
				"y = this.inputRow(g,w,pad,y,\"tagtext\",\"$HSB Custom tag\",\"Custom tag\",this.tagText,\"Type a tag\",this.typing == \"tag\");", "\"category\""}) &&
			CountOf(assign, "private function rowOf(") == 1 && CountOf(assign, "private function inputRow(") == 1,
		"the Tag row and its text field are drawn by the panel's existing row and field painters");
	Expect(!Has(assign, "Timer") && !Has(assign, "ENTER_FRAME") && !Has(assign, "getTimer") && !Has(assign, "addEventListener") && !Has(assign, "import flash.events"),
		"the Assign panel has no timer, frame listener or listener of its own");
	const std::string readme = ReadFile(root / "README_P0.md");
	Expect(Has(readme, "The row is a dropdown, like Maker and Type") && Has(readme, "and Custom... at the end, which shows a text field under the row for a new tag") &&
			Has(readme, "The list takes keys only while it is open") && Has(readme, "`ASSIGN tag menu tags=<n> at=<row> key=<0|1>`, never a tag"),
		"the readme says what the Tag dropdown lists, how the keys work it and what the log holds");
}

// The parts window's header as three sub-panels the player folds one by one, the pills
// bar with three pinned pills, the pins in More's list, and what each of them stores.
// Purpose: pins the lines that make the header change-driven and its settings safe.
// Inputs: the shipbuilder folder. Outputs: Expect failures. Dependencies: hsb_settings.h,
// HsbBrowser.as, HsbDialog.as, HsbPillModel.as, HsbKit.as, HorizonShipBuilder.as,
// HsbSettings.as, HsbPillEditor.as, README_P0.md.
static void CheckHeaderSubPanels(const fs::path& root)
{
	const std::string browser = ReadFile(root / "actionscript" / "HsbBrowser.as");
	const std::string dialog = ReadFile(root / "actionscript" / "HsbDialog.as");
	const std::string model = ReadFile(root / "actionscript" / "HsbPillModel.as");
	const std::string hub = ReadFile(root / "actionscript" / "HorizonShipBuilder.as");
	const std::string settings = ReadFile(root / "actionscript" / "HsbSettings.as");
	const std::string kit = ReadFile(root / "actionscript" / "HsbKit.as");
	const std::string editor = ReadFile(root / "actionscript" / "HsbPillEditor.as");
	const std::string readme = ReadFile(root / "README_P0.md");

	// The plugin keeps a fold only for a name it knows, as 0 or 1, like the other panels.
	for (const char* id : {"BrowserCategories", "BrowserSearch", "BrowserPills"}) {
		hsb::Setting fold;
		Expect(hsb::CheckSetting("Panels", id, "0", fold) && !fold.isDefault && fold.value == "0", std::string("a folded sub-panel is kept: ") + id);
		Expect(hsb::CheckSetting("Panels", id, "1", fold) && fold.isDefault, std::string("an open sub-panel is the default: ") + id);
		Expect(!hsb::CheckSetting("Panels", id, "2", fold) && !hsb::CheckSetting("Panels", id, "", fold), std::string("a sub-panel fold is 0 or 1 only: ") + id);
	}
	hsb::Setting other;
	Expect(!hsb::CheckSetting("Panels", "BrowserTable", "0", other) && !hsb::CheckSetting("Panels", "BrowserSearch2", "0", other) &&
			hsb::CheckSetting("Panels", "browsersearch", "0", other) && other.key == "BrowserSearch",
		"a sub-panel name the plugin does not know is refused, and a known one is written in canonical case");

	// The hub: the three ids, read back like any panel, written in one save per press.
	const std::string folds = FunctionBody(hub, "setFolds", "internal");
	Expect(Has(hub, "internal static const FOLD_CATEGORIES:String = \"BrowserCategories\";") && Has(hub, "internal static const FOLD_SEARCH:String = \"BrowserSearch\";") &&
			Has(hub, "internal static const FOLD_PILLS:String = \"BrowserPills\";") && Has(hub, "internal static const SUBPANELS:Array = [FOLD_CATEGORIES,FOLD_SEARCH,FOLD_PILLS];") &&
			Has(hub, "if(this.startOpen[String(SUBPANELS[k])] === false) { this.collapsed[String(SUBPANELS[k])] = true; }") &&
			InOrder(FunctionBody(hub, "applyKey"), {"if(param1.indexOf(\"panel.\") == 0)", "var pkey:String = param1.substring(6);", "else if(pkey != \"Browser\") { this.startOpen[pkey] = v != \"0\"; }"}),
		"the three sub-panel ids are the setting's key names and start folded when the settings say so");
	Expect(InOrder(folds, {"if(SUBPANELS.indexOf(id) < 0 || (this.collapsed[id] == true) == param2) { continue; }", "if(param2) { this.collapsed[id] = true; }", "else { delete this.collapsed[id]; }",
				"if(this.rememberLayout) { this.setSetting(\"Panels\",id,param2 ? \"0\" : \"1\"); }", "if(this.debugging) { this.note(\"FOLD \" + id + \"=\" + (param2 ? \"1\" : \"0\")); }",
				"if(changed == 0) { return; }", "if(this.rememberLayout) { this.saveSettings(); }", "if(this.browser != null) { this.browser.invalidate(); }"}) &&
			CountOf(folds, "this.saveSettings()") == 1 && CountOf(folds, "this.browser.invalidate()") == 1,
		"a fold press changes only a sub-panel whose state differs, writes the settings once while the layout is remembered, and repaints once");

	// The browser: a press folds, COLLAPSE ALL and EXPAND ALL fold the three at once, the
	// folded ones stand as chips, and Find opens a folded Search.
	const std::string act = FunctionBody(browser, "onAct", "override internal");
	Expect(InOrder(act, {"case \"fold\":", "this.foldSubs([String(param2)],!this.subFolded(String(param2)));", "case \"foldall\":", "this.foldSubs(HorizonShipBuilder.SUBPANELS,param2 == true);"}) &&
			Has(FunctionBody(browser, "subFolded"), "return this.hsb.collapsed != null && this.hsb.collapsed[param1] == true;") &&
			InOrder(FunctionBody(browser, "foldSubs"), {"if(param2 && this.findOn && param1.indexOf(HorizonShipBuilder.FOLD_SEARCH) >= 0) { this.endFind(\"folded\"); }", "this.hsb.setFolds(param1,param2);"}) &&
			Has(FunctionBody(browser, "startFind", "internal"), "if(this.subFolded(HorizonShipBuilder.FOLD_SEARCH)) { this.hsb.setFolds([HorizonShipBuilder.FOLD_SEARCH],false); }"),
		"a caption or chip press folds one sub-panel, the corner control folds or opens all three, folding Search ends typing and Find opens a folded Search");
	Expect(InOrder(FunctionBody(browser, "frameHead"), {"k.icon(this.gfx,\"chevD\",cx,lineY - 6,12,HsbKit.LABEL,1);", "this.hit(cx - 4,param2,cap.width + 22,FRAME_LINE * 2,\"fold\",param4);",
				"this.frameCorner0 = param5 ? this.paintCorner(param1 - FRAME_IN - 8,lineY,true,false,this.frameCap1 + 8) : this.frameCorner1;"}) &&
			InOrder(FunctionBody(browser, "paintChips"), {"catT = this.chipText(view.length > 0 ? view.toUpperCase() : \"CATEGORIES\",HsbKit.TEXT);",
				"var findT:TextField = param5 ? this.chipText(\"SEARCH\",HsbKit.TEXT) : null;", "var findB:TextField = param5 && this.findText.length > 0 ? this.chipText(\"ON\",HsbKit.INK_ON_ACCENT) : null;",
				"var pillT:TextField = param6 ? this.chipText(\"PILLS\",HsbKit.TEXT) : null;", "var pillB:TextField = onN > 0 ? this.chipText(onN + \" ON\",HsbKit.INK_ON_ACCENT) : null;",
				"var right:Number = this.paintCorner(param1 - param2,param3 + h / 2,param7,true,chipsEnd + 4);",
				"this.paintChip(x,param3,h,catT,catN,null,HorizonShipBuilder.FOLD_CATEGORIES)", "this.paintChip(x,param3,h,findT,null,findB,HorizonShipBuilder.FOLD_SEARCH)",
				"this.paintChip(x,param3,h,pillT,null,pillB,HorizonShipBuilder.FOLD_PILLS)"}) &&
			Has(FunctionBody(browser, "paintChip"), "this.hit(param1,param2,w,param3,\"fold\",param7);") &&
			InOrder(FunctionBody(browser, "cornerButton"), {"if(left >= param6)", "this.hit(left - 3,param2 - 10,param1 - left + 6,20,\"foldall\",param5);",
				"k.outline(g,left,param2 - cb / 2,cb,cb,5,HsbKit.EDGE_HI,1);", "this.hit(left - 3,param2 - cb / 2,cb + 6,cb,\"foldall\",param5);"}),
		"an open sub-panel folds from its caption, a folded one is a chip (its category, SEARCH with ON, PILLS with the count on) in sub-panel order, and the corner control keeps its press when its words do not fit");
	Expect(InOrder(FunctionBody(browser, "paintStrip"), {"if(!this.subFolded(HorizonShipBuilder.FOLD_PILLS)) { y = this.paintPillBox(param1,param2,y); }", "this.ctrlY = y;"}) &&
			InOrder(FunctionBody(browser, "paintStripTop"), {"y = this.paintChips(", "y = this.paintCats(", "y = this.paintFind("}) &&
			Has(kit, "internal function frame(param1:Graphics, param2:Number, param3:Number, param4:Number, param5:Number, param6:Number, param7:uint, param8:Number = 0, param9:Number = 0, param10:Number = 0, param11:Number = 0):void"),
		"the header is the chips of what is folded, then Categories, Search and Pills, then the table bar; each open one is in the kit's frame");

	// Settings: Cancel puts the folds back, Save writes what changed, Reset opens them.
	Expect(Has(FunctionBody(settings, "snapshot"), "open[String(HorizonShipBuilder.SUBPANELS[i])] = h.collapsed[String(HorizonShipBuilder.SUBPANELS[i])] != true;") &&
			Has(FunctionBody(settings, "commit"), "if((b.open[sub] == true) != (h.collapsed[sub] != true)) { h.setSetting(\"Panels\",sub,h.collapsed[sub] != true ? \"1\" : \"0\"); }") &&
			InOrder(FunctionBody(settings, "revert"), {"var sub:String = String(HorizonShipBuilder.SUBPANELS[i]);", "if(b.open[sub] == true) { delete h.collapsed[sub]; }", "else { h.collapsed[sub] = true; }"}) &&
			Has(FunctionBody(settings, "resetAll"), "delete h.collapsed[String(HorizonShipBuilder.SUBPANELS[i])];"),
		"Settings counts the sub-panels in its snapshot, its Save, its Cancel and Reset all settings");

	// The pins: a pill's own flag in the profile, three per tab, changed by one function.
	Expect(Has(model, "internal static const MAX_PINNED:int = 3;") &&
			InOrder(FunctionBody(model, "pinned", "internal"), {"var list:Array = this.forTab(param1);", "while(i < list.length && out.length < MAX_PINNED)", "if(list[i].inRow == true) { out.push(list[i]); }"}) &&
			InOrder(FunctionBody(model, "setPin", "internal"), {"var now:Array = this.pinned(param2);", "if(has == param3) { return false; }", "if(param3 && now.length >= MAX_PINNED) { return false; }",
				"if(list[i].inRow == true && now.indexOf(list[i]) < 0) { list[i].inRow = false; }", "p.inRow = param3;", "return true;"}) &&
			Has(FunctionBody(model, "clean", "internal static"), "out.inRow = param1.inRow != false;") && Has(model, "\"inRow\":false"),
		"three pills at most are pinned per tab, a fourth is refused, a profile with more flagged shows its first three, and the flag is read from the profile as before");
	const std::string toggle = FunctionBody(browser, "togglePin");
	Expect(InOrder(toggle, {"this.pinNotice = \"\";", "var tab:String = HsbPillModel.pinTab(p,this.tabId);", "var want:Boolean = !pills.isPinned(param1,tab);",
				"var block:String = want ? pills.pinBlock(p,tab) : null;", "this.pinNotice = this.pinWarning(block);", "else if(pills.setPin(param1,tab,want))",
				"if(!this.hsb.savePills()) { pills.setPin(param1,tab,!want); }",
				"this.hsb.note(\"PILLS pinned=\" + pills.pinned(tab).length + \" of \" + HsbPillModel.MAX_PINNED);", "this.invalidate();",
				"return param2 ? this.manageItems(false) : this.moreItems();"}) &&
			CountOf(toggle, "savePills()") == 1 && !Has(toggle, ".name") &&
			InOrder(FunctionBody(browser, "moreItems"), {"\"PINNED TO THE BAR\"", "\"NOT PINNED\""}) && Has(FunctionBody(browser, "moreItems"), "\"pin\":") &&
			InOrder(FunctionBody(browser, "openMore"), {"HsbDialog.menuLater(this.kit,this.hsb,\"PILLS\",this.moreItems(),", "self.hsb.pills.toggle(String(param2));",
				"param9.pinFn = function(param3:*):Array", "var rows:Array = self.togglePin(String(param3));", "param9.pinNote = self.pinNotice;", "self.anchorBelow(param9,\"more\");"}),
		"a pin press writes the profile once, is put back when the profile cannot be written, logs a count and no name, and More lists every pill of the tab under its two captions");
	const std::string menu = FunctionBody(dialog, "paintMenu");
	const std::string dact = FunctionBody(dialog, "onAct", "override internal");
	Expect(Has(dialog, "internal var pinFn:Function = null;") &&
			InOrder(menu, {"pinned += it.pin == \"on\" ? 1 : 0;", "this.pinTally && pinned >= HsbPillModel.MAX_PINNED ? \"Unpin one to pin another.\" : \"Pin up to \" + HsbPillModel.MAX_PINNED + \" pills to \"",
				"var full:Boolean = this.pinTally && pinned >= HsbPillModel.MAX_PINNED;", "k.put(count,pinned + \"/\" + HsbPillModel.MAX_PINNED + \" pinned\");",
				"if(row.head == true)",
				"k.icon(g,isPin ? \"pin\" : \"pinOff\",px + 4,py + 4,pinS - 8,isPin ? k.accent : (canPin ? HsbKit.LABEL : HsbKit.DIM),1);", "if(canPin || this.pinFn != null) { this.hit(px - 2,y,pinS + 4,rowH,\"pin\",i); }"}) &&
			InOrder(dact, {"if(param1 == \"pin\")", "var next:Array = pinRow != null && this.pinFn != null ? this.pinFn(pinRow.data) as Array : null;", "this.items = next;", "this.paint();",
				"if(follow) { this.focusData(pinRow.data); }", "return;", "if(param1 != \"row\") { return; }", "if(row == null || row.dim == true || row.head == true) { return; }", "this.hsb.closePop(this,true);"}) &&
			Has(kit, "case \"pin\":") && Has(kit, "case \"pinOff\":") && Has(kit, "case \"chevDD\":"),
		"More's list counts the pins on its title line, draws a filled pin for a pinned pill and an outline for the rest, and a pin press leaves the list open with the keys on the same pill");

	// The pin limit holds in every place a pin can be set: More, Manage Pills and the
	// pill editor all ask one function, and a refused pin says why.
	const std::string block = FunctionBody(model, "pinBlock", "internal");
	const std::string eact = FunctionBody(editor, "onAct", "override internal");
	Expect(InOrder(block, {"var every:Boolean = own == null || own.indexOf(\"*\") >= 0;", "if(onTab(param1,param2)) { tabs.push(param2); }",
				"if(every && tabs.indexOf(\"\") < 0) { tabs.push(\"\"); }", "var list:Array = this.pinned(String(tabs[t]));", "if(String(list[i].id) != id) { others++; }",
				"if(others >= MAX_PINNED) { return String(tabs[t]); }", "return null;"}) &&
			Has(FunctionBody(model, "setPin", "internal"), "if(param3 && this.pinBlock(p,param2) != null) { return false; }") &&
			InOrder(FunctionBody(model, "pinTab", "internal static"), {"if(onTab(param1,param2)) { return param2; }", "return tabs.length > 0 ? String(tabs[0]) : param2;"}),
		"a pin is refused while any bar the pill would show on already holds three other pinned pills, the open tab's first");
	Expect(Has(FunctionBody(model, "pinWarning", "internal static"), "return \"Max \" + MAX_PINNED + \" pinned\" + param1 + \" \\u2014 unpin one first\";") &&
			Has(FunctionBody(browser, "pinWarning", "internal"), "return HsbPillModel.pinWarning(where);") &&
			Has(FunctionBody(browser, "pinWarning", "internal"), "\" on \" + this.tabNameFor(param1)") &&
			Has(FunctionBody(browser, "moreItems"), "this.hsb.pills.pinBlock(p,this.tabId) != null ? \"full\" : \"off\"") &&
			InOrder(FunctionBody(browser, "manageItems"), {"\"right\":param1 ? \"EXPORT\" : \"EDIT\"", "if(!param1)", "var tab:String = HsbPillModel.pinTab(p,this.tabId);",
				"row.pin = pills.isPinned(String(p.id),tab) ? \"on\" : (pills.pinBlock(p,tab) != null ? \"full\" : \"off\");"}) &&
			InOrder(FunctionBody(browser, "openManage", "internal"), {"this.manageItems(param1)", "else { self.openEditor(p); }", "param9.pinTally = false;",
				"var rows:Array = self.togglePin(String(param4),true);", "param9.pinNote = self.pinNotice;", "self.anchorBelow(param9,\"pillgear\");"}) &&
			!Has(FunctionBody(browser, "pinWarning", "internal"), ".name") && Has(toggle, "this.hsb.note(\"PILLS pin refused full=\" + HsbPillModel.MAX_PINNED);"),
		"Manage Pills has a pin beside EDIT on every row, and a pin refused for a full bar gives one warning that names the tab, with counts only in the log");
	Expect(Has(dialog, "internal var pinNote:String = \"\";") && Has(dialog, "internal var pinTally:Boolean = true;") &&
			InOrder(menu, {"var lines:Array = [hint,HsbPillModel.pinWarning(\"\"),this.pinNote];", "widest = Math.max(widest,foot.textWidth - 6);", "if(this.pinTally)", "var warned:Boolean = this.pinNote.length > 0;",
				"k.label(this,pad,h - footH + 3,warned ? this.pinNote : hint,12,warned ? HsbKit.ORANGE : HsbKit.MUTED,false,0,w - pad * 2);"}) &&
			InOrder(dact, {"var wide:Number = this.boxW;", "this.paint();", "if(this.boxW != wide) { this.hsb.place(); }"}) &&
			Has(menu, "this.add(rt,w - pad - pinRoom - k.u(90),y + (rowH - rt.height) / 2 + 1);") &&
			InOrder(FunctionBody(dialog, "menuLater", "internal static"), {"if(param6 != null) { param6(d); }", "if(d.pinFn != null) { d.paint(); }", "param2.openPop(d);"}),
		"the menu shows a refused pin's warning under its rows, keeps EDIT clear of the pin, and is painted with its pin settings before it opens");
	Expect(InOrder(editor, {"if(this.draft.rules == null) { this.draft.rules = []; }", "this.startPin();", "this.paint();"}) &&
			InOrder(FunctionBody(editor, "startPin"), {"if(this.orig == null) { this.draft.inRow = this.pinBlocked().length == 0; }",
				"else { this.draft.inRow = this.hsb.pills.isPinned(String(this.draft.id),HsbPillModel.pinTab(this.draft,this.tabId)); }"}) &&
			InOrder(eact, {"this.problem = \"\";", "case \"applies\": this.setScope(int(param2) == 1); break;", "case \"inrow\": this.pressPin(); break;"}) &&
			InOrder(FunctionBody(editor, "setScope"), {"this.draft.tabs = param1 ? [\"*\"] : [this.tabId];", "if(this.draft.inRow != false && this.pinBlocked().length > 0)", "this.draft.inRow = false;", "this.problem = \"\";"}) &&
			InOrder(FunctionBody(editor, "pressPin"), {"if(this.draft.inRow == false && this.pinBlocked().length > 0) { this.problem = this.pinBlocked(); }", "this.draft.inRow = this.draft.inRow == false;", "if(this.draft.inRow == false) { this.problem = \"\"; }"}) &&
			Has(FunctionBody(editor, "save"), "if(this.problem.length == 0 && this.draft.inRow != false) { this.problem = this.pinBlocked(); }") &&
			InOrder(FunctionBody(editor, "pinBlocked"), {"this.hsb.pills.pinBlock(this.draft,HsbPillModel.pinTab(this.draft,this.tabId));", "return tab != null ? this.browser.pinWarning(tab) : \"\";"}),
		"the pill editor refuses a fourth pin with the warning, takes the pin off when a new scope has no place, starts a new pill unpinned on a full bar, and checks again at Save");
	Expect(Has(editor, "\"PIN TO PILLS BAR\"") && Has(editor, "\"Up to \" + HsbPillModel.MAX_PINNED + \" per tab\"") && !Has(editor, "SHOW IN PILL ROW"),
		"the pill editor names the flag as the pin it is now");

	// Nothing here runs on a clock or a frame: a press or a paint only.
	for (const char* name : {"paintStripTop", "frameHead", "frameEnd", "paintCorner", "cornerButton", "paintChips", "paintChip", "paintCats", "paintFind", "paintFindScope", "paintPillBox",
			 "paintStrip", "paintPills", "pillCap", "moreItems", "togglePin", "openMore", "foldSubs", "subFolded"}) {
		const std::string body = FunctionBody(browser, name);
		Expect(!body.empty() && !Has(body, "Timer") && !Has(body, "ENTER_FRAME") && !Has(body, "addEventListener") && !Has(body, "saveSettings") && !Has(body, "loadText") &&
				   (std::string(name) == "togglePin" || !Has(body, "savePills")),
			std::string("the header painter or handler has no timer, listener or file work of its own: ") + name);
	}
	Expect(!Has(folds, "Timer") && !Has(folds, "ENTER_FRAME") && !Has(folds, "addEventListener") && !Has(FunctionBody(model, "setPin", "internal"), "save") &&
			!Has(FunctionBody(model, "pinned", "internal"), "save"),
		"the fold and pin functions keep no timer or listener, and the model writes no file");

	const std::string defaults = ReadFile(root / "Interface" / "HorizonUI" / "shipbuilder" / "HorizonShipBuilder.default.ini");
	Expect(InOrder(defaults, {"[Panels]", "BrowserCategories=1", "BrowserSearch=1", "BrowserPills=1", "[Notices]"}) && !Has(defaults, "Browser=1") && !Has(defaults, "Browser=0"),
		"the default ini lists the three sub-panels, open, and no parts-window starts-open line");
	Expect(Has(readme, "The header's sub-panels.") && Has(readme, "The pills bar.") && Has(readme, "The parts window's width.") && Has(readme, "26. Header sub-panels, pins and width.") &&
			Has(readme, "`PILLS pinned=<n> of 3`") && Has(readme, "`FOLD <id>=<0|1>`"),
		"the readme says how the sub-panels fold, how pills are pinned, what the width is and what the log holds");
}

int main()
{
	CheckGuard();
	CheckIndex();
	CheckFace();
	CheckNumbers();
	CheckInput();
	CheckSettings();
	CheckFiles();
	CheckProfile();
	Expect(hsb::kAccentGold == 0xE8C547, "default accent is gold");
	Expect(hsb::ResolveAccent(-1, "", false, 3, "") == hsb::kAccentDefault && hsb::ResolveAccent(-1, "", true, 3, "") == 3,
		"follow uses the HUD accent only when the HUD ini is found");
	Expect(hsb::ResolveAccent(13, "E8C547", false, 3, "") == 13 && hsb::ResolveAccent(13, "zz", false, 3, "") == hsb::kAccentDefault, "a bad custom hex falls back to gold");

	fs::path repo = fs::path(__FILE__).parent_path().parent_path().parent_path();
#ifdef HSB_REPO_ROOT
	if (std::string(HSB_REPO_ROOT).size() > 0) repo = fs::path(HSB_REPO_ROOT);
#endif
	const fs::path root = repo / "shipbuilder";
	ScanTree(root);
	CheckMovie(root);
	CheckPlugin(root);
	CheckDocs(repo, root);
	CheckV6Keys(root);
	CheckV6Names(root);
	CheckV6Colors(root);
	CheckV6Pins(root);
	CheckV6f(root);
	CheckV7Input(root);
	CheckV7Pills(root);
	CheckMakerList(root);
	CheckPartMakerLookup(root);
	CheckV7Makers(root);
	CheckV7Stats(root);
	CheckV7Categories(root);
	CheckV7f(root);
	CheckMenuNodes();
	CheckSettingsNav(root);
	CheckCategoryCache(root);
	CheckRound4(root);
	CheckRound5(root);
	CheckRound6(root);
	CheckRound6Follow(root);
	CheckRound6Makers(root);
	CheckFeedback(repo, root);
	CheckPartKeys(root);
	CheckFindKept(root);
	CheckTagDropdown(root);
	CheckHangar(root);
	CheckUpgradeStrip(repo, root);
	CheckRenameCard(repo, root);
	CheckExitCard(repo, root);
	CheckUpgradeList(repo, root);
	CheckFindScope(root);
	CheckCardPreview(root);
	CheckPlacedAssign(root);
	CheckController(root);
	CheckBarAssign(root);
	CheckPartMenu(root);
	CheckPillReach(root);
	CheckHeaderSubPanels(root);

	if (g_fails) {
		std::cerr << g_fails << " failed\n";
		return 1;
	}
	std::cout << "probe_logic_test passed (" << g_checks << " checks)\n";
	return 0;
}
