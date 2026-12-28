#pragma once

// Purpose: the user ini whitelist and merge for protocol 0.2.
// Inputs: "SET Section.Key=value" and "ARRANGE Key=value" lines from the movie, and the
// current text of HorizonShipBuilder.user.ini.
// Outputs: canonical settings, and the merged file text. A value equal to its default is
// removed, so the user file only holds what the player changed. Unknown lines and comments
// in the file are kept as they are.
// Dependencies: hsb_arrange.h (Arrange values, hex, trim, fold). No game calls.
// Author: Moragar. Last modified: 2026-12-09.

#include "hsb_arrange.h"

#include <cstddef>
#include <string>
#include <string_view>
#include <vector>

namespace hsb {

inline constexpr int kMarginMax = 120;
// 0 keeps the built-in parts width. A chosen width starts at the compact
// default and stops once several extra columns fit. The movie also keeps
// it on the screen. The minimum is the movie's built-in width
// (HsbBrowser.BUILT_W): 550 since the header's sub-panels, which need the
// room for three pinned pills, More, New pill and the pills gear on one row;
// it was 501. A width saved below it is not kept and reads as the built-in one.
inline constexpr int kBrowserWidthMin = 550;
inline constexpr int kBrowserWidthMax = 980;
// Layout/BrowserHeight: 0 keeps the built-in parts window height. A chosen
// height runs from that built-in height (HsbBrowser.BUILT_H) to
// HsbBrowser.MAX_H, which is what Settings saves for "Fill". The movie never
// draws the window past the room above the prompt bar, whatever is saved, so
// the largest value needs no knowledge of the screen here.
inline constexpr int kBrowserHeightMin = 846;
inline constexpr int kBrowserHeightMax = 2000;
// Layout/HangarRestyle when no file sets it: "1" draws the hangar page (the first Ship
// Services screen) in the Horizon style, "0" leaves it to the game. It is "1": the page is
// on unless the player file says HangarRestyle=0. The shipped default ini must say the same
// (a test compares them). The page still checks the game's clips and fields before each draw
// and leaves the screen to the game when anything is missing (HorizonShipBuilder.hangarReady).
inline constexpr const char* kHangarRestyleDefault = "1";
inline constexpr int kOpacityMinHundredths = 40;
inline constexpr int kScaleMinHundredths = 80;
inline constexpr int kScaleMaxHundredths = 130;
// A tab key is letters and digits only (HsbPillModel.tabKey keeps at most this many).
// A [Columns] key is a tab key, or a tab key with "Sort" after it.
inline constexpr std::size_t kMaxTabKey = 32;
inline constexpr std::size_t kMaxColumnKey = kMaxTabKey + 4;
inline constexpr std::size_t kMaxColumnId = 32;
inline constexpr std::size_t kMaxColumns = 8;
inline constexpr std::size_t kMaxSettingUpdates = 128;
// A pinned category name, percent-encoded (up to three bytes per character).
inline constexpr std::size_t kMaxCategoryPin = 300;

// The keys the movie's key picker can bind (HsbSettings BINDABLE). ; and # would read as
// an ini comment, and the plugin matches hotkeys by the unshifted key character.
inline constexpr std::string_view kBindableKeys = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789/\\.,-=[]'`";
// Layout/PartMenu: the part menu of the parts list is on unless the player turned it off.
inline constexpr const char* kPartMenuDefault = "1";
// Keys/Assign: the key that opens Assign from the prompt bar. N is free in the game's
// ship builder and hangar bindings.
inline constexpr const char* kAssignKeyDefault = "N";
// Keys/AssignPad: "auto" lets the movie take the View button (the game's Select event)
// when the game's control map leaves it free in the ship builder.
inline constexpr const char* kAssignPadDefault = "auto";
// The longest user event name AssignPad takes.
inline constexpr std::size_t kPadEventMax = 24;

struct Setting {
	std::string section;
	std::string key;
	std::string value;
	bool isDefault = false;
};

inline bool IsAlnum(char c)
{
	return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9');
}

inline bool AlnumSpan(std::string_view text, std::size_t limit)
{
	if (text.empty() || text.size() > limit) return false;
	for (const char c : text)
		if (!IsAlnum(c)) return false;
	return true;
}

// "0.85" or "1" as hundredths. At most two places; no sign.
inline bool ParseHundredths(std::string_view text, int& out)
{
	out = 0;
	if (text.empty() || text.size() > 6) return false;
	int whole = 0;
	int frac = 0;
	int places = 0;
	bool dot = false;
	bool digit = false;
	for (const char c : text) {
		if (c == '.') {
			if (dot) return false;
			dot = true;
			continue;
		}
		if (c < '0' || c > '9') return false;
		digit = true;
		if (!dot) whole = whole * 10 + (c - '0');
		else if (places < 2) {
			frac = frac * 10 + (c - '0');
			++places;
		} else return false;
	}
	if (!digit) return false;
	if (places == 1) frac *= 10;
	out = whole * 100 + frac;
	return true;
}

inline std::string HundredthsText(int value)
{
	const int whole = value / 100;
	const int frac = value % 100;
	return std::to_string(whole) + "." + (frac < 10 ? "0" : "") + std::to_string(frac);
}

inline bool ParseFlag(std::string_view text, std::string& out)
{
	if (text == "0" || text == "1") {
		out = std::string(text);
		return true;
	}
	return false;
}

inline bool ParseCompactChoice(std::string_view text, std::string& out)
{
	if (text == "-1" || text == "0" || text == "1") {
		out = std::string(text);
		return true;
	}
	return false;
}

inline bool CanonCompactPanelId(std::string_view key, std::string& out)
{
	static constexpr std::string_view kCompactPanels[] = {"PowerCompact", "ModuleCompact", "CreditsCompact", "StatsCompact", "BrowserCompact"};
	for (const auto name : kCompactPanels) {
		if (EqualsFold(key, name)) {
			out = std::string(name);
			return true;
		}
	}
	return false;
}

inline bool CanonPanelId(std::string_view key, std::string& out)
{
	// The last three are the parts window's header sub-panels (Categories, Search,
	// Pills), which fold on their own; the movie's HorizonShipBuilder.SUBPANELS
	// lists the same names. 0 is folded and 1 (the default, not stored) is open.
	// Browser is not a starts-open key. Folding the parts window lasts for the
	// visit and is not written. BrowserCategories, BrowserSearch and BrowserPills
	// are the header sub-panels and stay.
	static constexpr std::string_view kPanels[] = {"Power", "Module", "Credits", "Stats", "Hints", "Cluster",
		"BrowserCategories", "BrowserSearch", "BrowserPills"};
	for (const auto name : kPanels) {
		if (EqualsFold(key, name)) {
			out = std::string(name);
			return true;
		}
	}
	return false;
}

// The names AS3's Object defines. The movie keeps column sets in a plain Object, where these
// cannot be keys; HsbJson.RESERVED is the same list.
inline bool ObjectMemberName(std::string_view key)
{
	for (const char* name : { "constructor", "hasOwnProperty", "isPrototypeOf", "propertyIsEnumerable", "setPropertyIsEnumerable", "toLocaleString",
			 "toString", "valueOf" }) {
		if (key == name) return true;
	}
	return false;
}

// A column list is up to kMaxColumns ids joined by commas. A sort is one id with an
// optional trailing - for descending.
inline bool ValidColumnValue(bool sort, std::string_view value)
{
	if (sort) {
		std::string_view id = value;
		if (!id.empty() && id.back() == '-') id.remove_suffix(1);
		return AlnumSpan(id, kMaxColumnId);
	}
	std::size_t count = 0;
	std::size_t at = 0;
	while (at <= value.size()) {
		const auto comma = value.find(',', at);
		const std::string_view id = value.substr(at, comma == std::string_view::npos ? std::string_view::npos : comma - at);
		if (!AlnumSpan(id, kMaxColumnId)) return false;
		if (++count > kMaxColumns) return false;
		if (comma == std::string_view::npos) break;
		at = comma + 1;
	}
	return count > 0;
}

// Column widths the player set by dragging a header divider, saved per tab under the
// key "<tab>_ColW". The movie clamps a drag to the same limits (HsbBrowser COL_MIN, COL_MAX).
// A tab key has no underscore, so a width key is never a tab's own key: a tab named
// "Deck ColW" keeps its column set under "DeckColW" and its widths under "DeckColW_ColW".
inline constexpr int kMinColumnWidth = 48;
inline constexpr int kMaxColumnWidth = 220;
inline constexpr std::string_view kWidthKeySuffix = "_ColW";
// The first form of the width key was "<tab>ColW", which is also the key of a tab whose
// name ends in ColW. A file written with it still loads: under such a key a width list is
// kept as it is (the movie reads it as the widths of <tab> while that tab has none in the
// new form), and any other value is checked as the column set of the tab with that key.
inline constexpr std::string_view kOldWidthKeySuffix = "ColW";

// True when text is tail with at least one character before it.
inline bool EndsWith(std::string_view text, std::string_view tail)
{
	return text.size() > tail.size() && text.compare(text.size() - tail.size(), tail.size(), tail) == 0;
}

// Purpose: check a saved width list. Inputs: up to kMaxColumns entries joined by commas,
//    each a column id, the letter w and a width in layout units ("massw90,valuew130").
// Outputs: true when every entry is letters and digits only, has an id of at most
//    kMaxColumnId characters and a width within kMinColumnWidth..kMaxColumnWidth.
// Dependencies: AlnumSpan. No allocation; the value comes from the movie or the user ini,
//    so anything else is dropped by the caller.
inline bool ValidWidthValue(std::string_view value)
{
	std::size_t count = 0;
	std::size_t at = 0;
	while (at <= value.size()) {
		const auto comma = value.find(',', at);
		const std::string_view entry = value.substr(at, comma == std::string_view::npos ? std::string_view::npos : comma - at);
		std::size_t digits = 0;
		int width = 0;
		while (digits < entry.size() && digits < 3) {
			const char c = entry[entry.size() - 1 - digits];
			if (c < '0' || c > '9') break;
			++digits;
		}
		if (digits == 0 || entry.size() < digits + 2 || entry[entry.size() - digits - 1] != 'w') return false;
		for (std::size_t i = entry.size() - digits; i < entry.size(); ++i) width = width * 10 + (entry[i] - '0');
		if (width < kMinColumnWidth || width > kMaxColumnWidth) return false;
		if (!AlnumSpan(entry.substr(0, entry.size() - digits - 1), kMaxColumnId)) return false;
		if (++count > kMaxColumns) return false;
		if (comma == std::string_view::npos) break;
		at = comma + 1;
	}
	return count > 0;
}

// Checks one setting against the whitelist and fills out with the canonical section, key
// and value. Returns false for anything the movie does not write; the caller drops it.
inline bool CheckSetting(std::string_view sectionIn, std::string_view keyIn, std::string_view valueIn, Setting& out)
{
	const std::string section = Trim(sectionIn);
	const std::string key = Trim(keyIn);
	const std::string value = Trim(valueIn);
	out = {};
	int n = 0;
	bool ok = false;
	if (EqualsFold(section, "Style")) {
		out.section = "Style";
		if (EqualsFold(key, "AccentColor")) {
			n = ParseInt(value, ok);
			if (!ok || n < -1 || n > 13) return false;
			out.key = "AccentColor";
			out.value = std::to_string(n);
			out.isDefault = n == kAccentDefault;
			return true;
		}
		if (EqualsFold(key, "AccentHex")) {
			out.key = "AccentHex";
			if (value.empty()) {
				out.isDefault = true;
				return true;
			}
			if (!ValidHex(value)) return false;
			out.value = CanonHex(value);
			return true;
		}
		if (EqualsFold(key, "CardOpacity")) {
			if (!ParseHundredths(value, n) || n < kOpacityMinHundredths || n > 100) return false;
			out.key = "CardOpacity";
			out.value = HundredthsText(n);
			out.isDefault = n == 100;
			return true;
		}
		if (EqualsFold(key, "Compact")) {
			if (!ParseFlag(value, out.value)) return false;
			out.key = "Compact";
			out.isDefault = out.value == "0";
			return true;
		}
		if (EqualsFold(key, "MatchHorizonFont")) {
			if (!ParseFlag(value, out.value)) return false;
			out.key = "MatchHorizonFont";
			out.isDefault = out.value == "1";
			return true;
		}
		if (EqualsFold(key, "Font")) {
			// Ship Builder's own face. Game is the built-in Starfield face.
			// The other tokens are the Horizon font families.
			std::string font;
			if (EqualsFold(value, "Game")) font = "Game";
			else if (EqualsFold(value, "Exo2") || EqualsFold(value, "Exo 2")) font = "Exo2";
			else if (EqualsFold(value, "Saira")) font = "Saira";
			else if (EqualsFold(value, "HorizonStellar") || EqualsFold(value, "Horizon Stellar")) font = "HorizonStellar";
			else if (EqualsFold(value, "Titillium") || EqualsFold(value, "TitilliumWeb") || EqualsFold(value, "Titillium Web")) font = "Titillium";
			else if (EqualsFold(value, "HorizonAerospace") || EqualsFold(value, "Horizon Aerospace")) font = "HorizonAerospace";
			else if (EqualsFold(value, "Roboto")) font = "Roboto";
			else if (EqualsFold(value, "Semi") || EqualsFold(value, "Semibold") || EqualsFold(value, "GameSemibold")) font = "Semi";
			else return false;
			out.key = "Font";
			out.value = font;
			out.isDefault = font == "Exo2";
			return true;
		}
		return false;
	}
	if (EqualsFold(section, "Layout")) {
		out.section = "Layout";
		if (EqualsFold(key, "ScreenMargin")) {
			n = ParseInt(value, ok);
			if (!ok || n < 0 || n > kMarginMax) return false;
			out.key = "ScreenMargin";
			out.value = std::to_string(n);
			out.isDefault = n == kMarginDefault;
			return true;
		}
		if (EqualsFold(key, "UiScale")) {
			if (!ParseHundredths(value, n) || n < kScaleMinHundredths || n > kScaleMaxHundredths) return false;
			out.key = "UiScale";
			out.value = HundredthsText(n);
			out.isDefault = n == 100;
			return true;
		}
		if (EqualsFold(key, "Density")) {
			if (!EqualsFold(value, "compact") && !EqualsFold(value, "detailed")) return false;
			out.key = "Density";
			out.value = EqualsFold(value, "compact") ? "compact" : "detailed";
			out.isDefault = out.value == "compact";
			return true;
		}
		if (EqualsFold(key, "GroupByMaker")) {
			// 0 and 1 stay valid so an older player file still loads. The movie
			// cycles off, maker, type, both, and tag (HorizonShipBuilder
			// GROUP_MODES). Grouping is applied when the list rebuilds, not on
			// a timer.
			std::string mode;
			if (value == "0" || EqualsFold(value, "off")) mode = "off";
			else if (value == "1" || EqualsFold(value, "maker")) mode = "maker";
			else if (EqualsFold(value, "type")) mode = "type";
			else if (EqualsFold(value, "both")) mode = "both";
			else if (EqualsFold(value, "tag")) mode = "tag";
			else return false;
			out.key = "GroupByMaker";
			out.value = std::move(mode);
			out.isDefault = out.value == "both";
			return true;
		}
		if (EqualsFold(key, "BrowserWidth")) {
			// 0 means the built-in width. A wider choice is kept. The movie
			// also clamps it to the screen when it paints.
			n = ParseInt(value, ok);
			if (!ok || (n != 0 && (n < kBrowserWidthMin || n > kBrowserWidthMax))) return false;
			out.key = "BrowserWidth";
			out.value = std::to_string(n);
			out.isDefault = n == 0;
			return true;
		}
		if (EqualsFold(key, "BrowserHeight")) {
			// 0 means the built-in height. A taller choice is kept. The movie
			// also keeps it above the prompt bar when it paints.
			n = ParseInt(value, ok);
			if (!ok || (n != 0 && (n < kBrowserHeightMin || n > kBrowserHeightMax))) return false;
			out.key = "BrowserHeight";
			out.value = std::to_string(n);
			out.isDefault = n == 0;
			return true;
		}
		if (EqualsFold(key, "RememberLayout")) {
			if (!ParseFlag(value, out.value)) return false;
			out.key = "RememberLayout";
			out.isDefault = out.value == "1";
			return true;
		}
		if (EqualsFold(key, "PartMenu")) {
			// 1: a press or Accept on a part of the parts list opens the part menu
			// (Place part, Assign, Reset part). 0: it places the part at once, as the
			// game does. On by default; a switch on the LIST page of Settings.
			if (!ParseFlag(value, out.value)) return false;
			out.key = "PartMenu";
			out.isDefault = out.value == kPartMenuDefault;
			return true;
		}
		if (EqualsFold(key, "HangarRestyle")) {
			// 1 draws the hangar page (the first Ship Services screen) in the Horizon
			// style, 0 leaves it to the game. Set by hand in the player file; Settings
			// has no switch for it.
			if (!ParseFlag(value, out.value)) return false;
			out.key = "HangarRestyle";
			out.isDefault = out.value == kHangarRestyleDefault;
			return true;
		}
		return false;
	}
	if (EqualsFold(section, "Panels")) {
		out.section = "Panels";
		if (CanonCompactPanelId(key, out.key)) {
			if (!ParseCompactChoice(value, out.value)) return false;
			out.isDefault = out.value == "-1";
			return true;
		}
		if (!CanonPanelId(key, out.key) || !ParseFlag(value, out.value)) return false;
		out.isDefault = out.value == "1";
		return true;
	}
	if (EqualsFold(section, "Notices")) {
		out.section = "Notices";
		if (!EqualsFold(key, "ShowConflictNotice") || !ParseFlag(value, out.value)) return false;
		out.key = "ShowConflictNotice";
		out.isDefault = out.value == "1";
		return true;
	}
	if (EqualsFold(section, "Keys")) {
		out.section = "Keys";
		std::string v = value;
		if (v.size() == 1 && v[0] >= 'a' && v[0] <= 'z') v[0] = static_cast<char>(v[0] - 'a' + 'A');
		if (EqualsFold(key, "Arrange")) {
			if (v != "L" && v != "0") return false;
			out.key = "Arrange";
			out.value = v;
			out.isDefault = v == "L";
			return true;
		}
		if (EqualsFold(key, "HideAll") || EqualsFold(key, "Find") || EqualsFold(key, "Assign")) {
			if (v.size() != 1 || (v != "0" && kBindableKeys.find(v[0]) == std::string_view::npos)) return false;
			out.key = EqualsFold(key, "HideAll") ? "HideAll" : (EqualsFold(key, "Find") ? "Find" : "Assign");
			out.value = v;
			out.isDefault = v == (out.key == "HideAll" ? "H" : (out.key == "Find" ? "/" : kAssignKeyDefault));
			return true;
		}
		if (EqualsFold(key, "AssignPad")) {
			// The controller event that opens Assign from the prompt bar: "auto" (the
			// movie picks a free one), "0" (off), or a user event name the player
			// chose. Set by hand in the player file; Settings has no row for it. A
			// name is letters, digits and underscores only, so it can never carry an
			// ini comment or a line break into the file or the log.
			if (EqualsFold(value, "auto")) {
				out.value = "auto";
			} else {
				if (value.empty() || value.size() > kPadEventMax) return false;
				for (const char c : value) {
					const bool word = (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_';
					if (!word) return false;
				}
				out.value = value;
			}
			out.key = "AssignPad";
			out.isDefault = out.value == kAssignPadDefault;
			return true;
		}
		return false;
	}
	if (EqualsFold(section, "Columns")) {
		out.section = "Columns";
		// Three kinds of key: "<tab>_ColW" (widths), "<tab>Sort" (a sort) and "<tab>" (a
		// column set). Only the width key has a character a tab key cannot have.
		const bool widths = EndsWith(key, kWidthKeySuffix);
		const std::string_view tab = widths ? std::string_view(key).substr(0, key.size() - kWidthKeySuffix.size()) : std::string_view(key);
		if (!AlnumSpan(tab, widths ? kMaxTabKey : kMaxColumnKey) || ObjectMemberName(tab)) return false;
		out.key = key;
		if (value.empty()) {
			out.isDefault = true;
			return true;
		}
		if (widths) {
			if (!ValidWidthValue(value)) return false;
		} else {
			const bool sort = EndsWith(key, "Sort");
			const bool oldWidths = !sort && EndsWith(key, kOldWidthKeySuffix);
			if (!ValidColumnValue(sort, value) && !(oldWidths && ValidWidthValue(value))) return false;
		}
		out.value = value;
		return true;
	}
	if (EqualsFold(section, "Debug")) {
		out.section = "Debug";
		if (!EqualsFold(key, "Probe") && !EqualsFold(key, "FontStrip") && !EqualsFold(key, "ProbeOverlay")) return false;
		if (!ParseFlag(value, out.value)) return false;
		out.key = EqualsFold(key, "Probe") ? "Probe" : (EqualsFold(key, "FontStrip") ? "FontStrip" : "ProbeOverlay");
		out.isDefault = out.value == "0";
		return true;
	}
	if (EqualsFold(section, "Categories")) {
		// Pin1..Pin4: the ALL CATEGORIES pinned categories, by name, in pin order. The
		// movie percent-encodes "%", ";" and outer spaces, so a name is never cut at an
		// ini comment. An empty value removes the key.
		out.section = "Categories";
		if (key.size() != 4 || !EqualsFold(key.substr(0, 3), "Pin") || key[3] < '1' || key[3] > '4') return false;
		out.key = std::string("Pin") + key[3];
		if (value.size() > kMaxCategoryPin) return false;
		for (const unsigned char c : value) {
			if (c < 0x20 || c == 0x7F || c == ';') return false;
		}
		out.value = value;
		out.isDefault = value.empty();
		return true;
	}
	if (EqualsFold(section, "Arrange")) {
		out.section = "Arrange";
		if (!ValidArrangeValue(key, value)) return false;
		const std::string line = CanonArrange(key, value);
		const auto eq = line.find('=');
		out.key = line.substr(0, eq);
		out.value = line.substr(eq + 1);
		out.isDefault = IsDefaultArrange(out.key, out.value);
		return true;
	}
	return false;
}

// "Section.Key=value" from a SET line. The value may be empty.
inline bool ParseSetBody(std::string_view body, Setting& out)
{
	const auto dot = body.find('.');
	const auto eq = body.find('=');
	if (dot == std::string_view::npos || eq == std::string_view::npos || dot == 0 || eq < dot + 2) return false;
	return CheckSetting(body.substr(0, dot), body.substr(dot + 1, eq - dot - 1), body.substr(eq + 1), out);
}

// "Key=value" from an ARRANGE line.
inline bool ParseArrangeBody(std::string_view body, Setting& out)
{
	const auto eq = body.find('=');
	if (eq == std::string_view::npos || eq == 0) return false;
	return CheckSetting("Arrange", body.substr(0, eq), body.substr(eq + 1), out);
}

inline std::vector<std::string> SplitLines(std::string_view text)
{
	std::vector<std::string> lines;
	std::size_t at = 0;
	while (at < text.size()) {
		const auto next = text.find('\n', at);
		std::string line(text.substr(at, next == std::string_view::npos ? std::string_view::npos : next - at));
		if (!line.empty() && line.back() == '\r') line.pop_back();
		lines.push_back(std::move(line));
		if (next == std::string_view::npos) break;
		at = next + 1;
	}
	return lines;
}

// Applies the updates in order, so a later value for the same key wins. Each key is edited
// in place inside its section; a missing key is added after the section's last entry; a
// missing section is added at the end. A default value removes the key.
inline std::string MergeSettings(std::string_view existing, const std::vector<Setting>& updates)
{
	std::vector<std::string> lines = SplitLines(existing);
	for (const Setting& u : updates) {
		std::size_t sectionAt = lines.size();
		std::size_t sectionEnd = lines.size();
		std::vector<std::size_t> keyAt;
		std::string current;
		for (std::size_t i = 0; i < lines.size(); ++i) {
			const std::string name = SectionName(lines[i]);
			if (!name.empty()) {
				current = name;
				if (sectionAt == lines.size() && EqualsFold(name, u.section)) sectionAt = i;
				continue;
			}
			std::string k, v;
			if (EqualsFold(current, u.section) && SplitKey(lines[i], k, v) && EqualsFold(k, u.key)) keyAt.push_back(i);
		}
		if (sectionAt < lines.size()) {
			for (std::size_t i = sectionAt + 1; i < lines.size(); ++i) {
				if (!SectionName(lines[i]).empty()) {
					sectionEnd = i;
					break;
				}
			}
		}
		const std::string line = u.key + "=" + u.value;
		if (!keyAt.empty()) {
			// A key listed twice (or in a repeated section) is kept once, at its first spot.
			for (std::size_t j = keyAt.size(); j-- > 1;) lines.erase(lines.begin() + static_cast<std::ptrdiff_t>(keyAt[j]));
			if (u.isDefault) lines.erase(lines.begin() + static_cast<std::ptrdiff_t>(keyAt[0]));
			else lines[keyAt[0]] = line;
			continue;
		}
		if (u.isDefault) continue;
		if (sectionAt < lines.size()) {
			std::size_t insertAt = sectionAt + 1;
			for (std::size_t i = sectionAt + 1; i < sectionEnd; ++i)
				if (!Trim(lines[i]).empty()) insertAt = i + 1;
			lines.insert(lines.begin() + static_cast<std::ptrdiff_t>(insertAt), line);
			continue;
		}
		while (!lines.empty() && Trim(lines.back()).empty()) lines.pop_back();
		if (!lines.empty()) lines.emplace_back();
		lines.push_back("[" + u.section + "]");
		lines.push_back(line);
	}
	while (!lines.empty() && Trim(lines.back()).empty()) lines.pop_back();
	std::string out;
	for (const auto& l : lines) {
		out += l;
		out += "\n";
	}
	return out;
}

// The value of Section.Key in the file, or found=false. The first match wins.
inline std::string IniValue(std::string_view ini, std::string_view section, std::string_view key, bool& found)
{
	found = false;
	std::string current;
	for (const auto& line : SplitLines(ini)) {
		const std::string name = SectionName(line);
		if (!name.empty()) {
			current = name;
			continue;
		}
		std::string k, v;
		if (EqualsFold(current, section) && SplitKey(line, k, v) && EqualsFold(k, key)) {
			found = true;
			return v;
		}
	}
	return {};
}

// Every whitelisted key in one section, canonical, in file order. Used for [Panels] and
// [Columns], whose keys are not a fixed list.
inline std::vector<Setting> SectionSettings(std::string_view ini, std::string_view section)
{
	std::vector<Setting> rows;
	std::string current;
	for (const auto& line : SplitLines(ini)) {
		const std::string name = SectionName(line);
		if (!name.empty()) {
			current = name;
			continue;
		}
		std::string k, v;
		Setting s;
		if (EqualsFold(current, section) && SplitKey(line, k, v) && CheckSetting(section, k, v, s) && !s.isDefault)
			rows.push_back(s);
		if (rows.size() >= kMaxSettingUpdates) break;
	}
	return rows;
}

// A whitelisted value from the file, or the fallback when the key is missing or invalid.
inline std::string SettingOr(std::string_view ini, std::string_view section, std::string_view key, std::string_view fallback)
{
	bool found = false;
	const std::string raw = IniValue(ini, section, key, found);
	Setting s;
	if (!found || !CheckSetting(section, key, raw, s)) return std::string(fallback);
	return s.isDefault && s.value.empty() ? std::string(fallback) : s.value;
}

// Purpose: decide whether a settings save may write the user ini. Inputs: whether the file
//    exists, and whether it was read in full. Outputs: true when a merge cannot lose lines.
// Rule (the HUD's, commit 7850269): an existing file that could not be read, or was too large
//    to read, is never treated as empty; merging into "" would drop every other line in it.
inline bool UserReadAllowsWrite(bool exists, bool readOk)
{
	return !exists || readOk;
}

// Purpose: put settings that could not be written back in front of the queue, so the next
//    SET END tries again. Inputs: the live queue and the failed batch. Outputs: the queue,
//    in the failed batch's order first. A value queued since the failure is newer and wins
//    over the failed one for the same key. The queue stays within kMaxSettingUpdates.
inline void RequeueSettings(std::vector<Setting>& queue, const std::vector<Setting>& failed)
{
	std::vector<Setting> out;
	out.reserve(failed.size() + queue.size());
	for (const auto& s : failed) {
		bool newer = false;
		for (const auto& q : queue) newer = newer || (EqualsFold(q.section, s.section) && EqualsFold(q.key, s.key));
		if (!newer && out.size() < kMaxSettingUpdates) out.push_back(s);
	}
	for (const auto& q : queue) {
		if (out.size() < kMaxSettingUpdates) out.push_back(q);
	}
	queue.swap(out);
}

// The HUD's own AccentColor default (HorizonUI.default.ini: 0, cyan).
inline constexpr int kHudAccentDefault = 0;

struct HudAccent {
	int color = kHudAccentDefault;
	std::string hex;
};

// Purpose: the mapped face Horizon UI is using, from its two ini files.
// Inputs: HorizonUI.user.ini and HorizonUI.default.ini. Either may be empty.
// Outputs: a fontconfig name the ship movie can ask for. FontFace 0 is the
//    game face, 2 is Roboto, 3 is the game semibold face, and 1 is the
//    family in Font=. A missing key uses Horizon's own default (Exo 2).
//    This does not open a file. The caller reads the two ini files once.
// Author: Moragar. Last modified: 2026-12-28.
inline std::string HorizonMappedFace(std::string_view user, std::string_view def)
{
	bool found = false;
	std::string faceText = IniValue(user, "Style", "FontFace", found);
	if (!found) faceText = IniValue(def, "Style", "FontFace", found);
	int face = 1;
	if (found) {
		bool ok = false;
		const int n = ParseInt(faceText, ok);
		if (ok && n >= 0 && n <= 3) face = n;
	}
	if (face == 0) return "$MAIN_Font";
	if (face == 2) return "$Horizon_Font_Alt";
	if (face == 3) return "$NB_Grotesk_Semibold";
	std::string font = IniValue(user, "Style", "Font", found);
	if (!found) font = IniValue(def, "Style", "Font", found);
	std::string token;
	for (const char c : font) {
		if (c == ' ' || c == '\t' || c == '-' || c == '_') continue;
		token.push_back(static_cast<char>(c >= 'A' && c <= 'Z' ? c - 'A' + 'a' : c));
	}
	if (token == "saira") return "$Horizon_Font_Saira";
	if (token == "horizonstellar" || token == "orbitron") return "$Horizon_Font_Stellar";
	if (token == "titillium" || token == "titilliumweb") return "$Horizon_Font_Titillium";
	if (token == "horizonaerospace" || token == "aerospace") return "$Horizon_Font_Aerospace";
	if (token == "roboto") return "$Horizon_Font_Alt";
	return "$Horizon_Font";
}

// Purpose: the HUD's accent as the HUD resolves it. Inputs: the text of HorizonUI.user.ini and
//    HorizonUI.default.ini (either may be empty). Outputs: AccentColor and a valid AccentHex.
// Rule: [Style] only; the user file holds only what differs from the defaults, so it wins key
//    by key over the default file, and with neither key the HUD's own default applies.
inline HudAccent LayerHudAccent(std::string_view user, std::string_view def)
{
	HudAccent out;
	bool found = false;
	std::string color = IniValue(user, "Style", "AccentColor", found);
	if (!found) color = IniValue(def, "Style", "AccentColor", found);
	if (found) {
		bool ok = false;
		const int n = ParseInt(color, ok);
		if (ok) out.color = n;
	}
	std::string hex = IniValue(user, "Style", "AccentHex", found);
	if (!found) hex = IniValue(def, "Style", "AccentHex", found);
	if (found && ValidHex(hex)) out.hex = CanonHex(hex);
	return out;
}

// Purpose: the only files outside shipbuilder\ the plugin opens are the HUD's two ini files,
//    read-only, at the exact folder the HUD itself uses (<game>\Data\Interface\HorizonUI\).
// Inputs: the full path and that folder (with its trailing separator).
inline bool HudIniMayRead(std::string_view path, std::string_view hudDir)
{
	if (path.empty() || hudDir.empty() || HasDotDot(path) || HasDotDot(hudDir)) return false;
	if (!EndsWithFold(hudDir, "\\Data\\Interface\\HorizonUI\\")) return false;
	if (path.size() <= hudDir.size() || !EqualsFold(path.substr(0, hudDir.size()), hudDir)) return false;
	const std::string_view name = path.substr(hudDir.size());
	return EqualsFold(name, "HorizonUI.user.ini") || EqualsFold(name, "HorizonUI.default.ini");
}

}  // namespace hsb
