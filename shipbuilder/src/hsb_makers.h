#pragma once

// Purpose: the hand-edited maker list. One file ships with the mod and an optional
//    file beside it replaces entries. Each entry has a manufacturer and may have a
//    part type and a subtype. This header only parses text. It does not open a file,
//    and it does not read a game form. The plugin loads both files once.
// Inputs: the JSON text. Outputs: a form map and a name map.
// Dependencies: none. Author: Moragar. Last modified: 2026-12-06.

#include <algorithm>
#include <cctype>
#include <cstdint>
#include <cstdio>
#include <string>
#include <string_view>
#include <unordered_map>
#include <unordered_set>
#include <utility>
#include <vector>

namespace hsb {

// A hand edit larger than this is ignored. The shipped list is far smaller.
inline constexpr std::size_t kMakerFileCap = 1024 * 1024;
inline constexpr std::size_t kMakerNameCap = 96;
inline constexpr std::size_t kMakerLabelCap = 64;

struct MakerRecord
{
	std::string maker;
	std::string group;
	std::string type;
	std::string subtype;
	// Horizon's own group name. It does not move the part to another game tab.
	std::string category;
	// The game tab this part is filed under. Search uses it. It is not a move.
	std::string tab;
	// The English name, kept so a rewritten user file does not drop it.
	std::string partName;
	// True when that field was in the object, including an empty value that clears it.
	bool hasGroup = false;
	bool hasType = false;
	bool hasSubtype = false;
	bool hasCategory = false;
	bool hasTab = false;
};

struct MakerHit
{
	std::string label;
	std::string type;
	std::string subtype;
	std::string category;
	bool found = false;
};

struct MakerTable
{
	// Lowercase plugin name, a bar, and eight uppercase hex digits of the local id.
	std::unordered_map<std::string, MakerRecord> byForm;
	// Exact part name. A name shared by two makers in one file is left out.
	std::unordered_map<std::string, MakerRecord> byName;
};

struct MakerMerge
{
	bool parsed = false;
	int kept = 0;
	int skipped = 0;
};

// The id with the load-order byte cleared. A light plugin (high byte 0xFE) keeps
// 12 bits. A medium plugin (0xFD) keeps 16. A full master keeps 24.
inline std::uint32_t LocalFormId(std::uint32_t formId)
{
	const std::uint32_t hi = formId >> 24;
	if (hi == 0xFEu) return formId & 0xFFFu;
	if (hi == 0xFDu) return formId & 0xFFFFu;
	return formId & 0x00FFFFFFu;
}

inline std::string FormKey(std::string_view plugin, std::uint32_t localId)
{
	std::string key;
	key.reserve(plugin.size() + 9);
	for (unsigned char ch : plugin) {
		if (ch >= 'A' && ch <= 'Z') ch = static_cast<unsigned char>(ch - 'A' + 'a');
		key.push_back(static_cast<char>(ch));
	}
	key.push_back('|');
	char hex[9];
	std::snprintf(hex, sizeof(hex), "%08X", localId);
	key.append(hex);
	return key;
}

inline std::string LabelOf(const MakerRecord& row)
{
	return row.group.empty() ? row.maker : row.group;
}

// Form key first, then the exact name. An empty plugin skips the form key.
inline const MakerRecord* FindRecord(const MakerTable& table, std::string_view plugin, std::uint32_t formId, std::string_view name)
{
	if (!plugin.empty()) {
		const auto key = FormKey(plugin, LocalFormId(formId));
		const auto it = table.byForm.find(key);
		if (it != table.byForm.end()) return &it->second;
	}
	if (!name.empty()) {
		const auto it = table.byName.find(std::string(name));
		if (it != table.byName.end()) return &it->second;
	}
	return nullptr;
}

inline MakerHit FindMaker(const MakerTable& table, std::string_view plugin, std::uint32_t formId, std::string_view name)
{
	MakerHit hit;
	const MakerRecord* row = FindRecord(table, plugin, formId, name);
	if (!row) return hit;
	hit.found = true;
	hit.label = LabelOf(*row);
	hit.type = row->type;
	hit.subtype = row->subtype;
	hit.category = row->category;
	return hit;
}

inline std::string LookupMaker(const MakerTable& table, std::string_view plugin, std::uint32_t formId, std::string_view name)
{
	return FindMaker(table, plugin, formId, name).label;
}

namespace maker_detail {

struct Cur
{
	std::string_view s;
	std::size_t i = 0;

	void Skip()
	{
		while (i < s.size()) {
			const unsigned char ch = static_cast<unsigned char>(s[i]);
			if (ch != ' ' && ch != '\t' && ch != '\n' && ch != '\r') break;
			++i;
		}
	}

	bool Eat(char want)
	{
		Skip();
		if (i < s.size() && s[i] == want) {
			++i;
			return true;
		}
		return false;
	}
};

inline void Trim(std::string& text)
{
	std::size_t begin = 0;
	while (begin < text.size() && (text[begin] == ' ' || text[begin] == '\t')) ++begin;
	std::size_t end = text.size();
	while (end > begin && (text[end - 1] == ' ' || text[end - 1] == '\t')) --end;
	if (begin == 0 && end == text.size()) return;
	text = text.substr(begin, end - begin);
}

inline bool PlainPlugin(std::string_view name)
{
	if (name.empty() || name.size() > 80) return false;
	if (name == "." || name == "..") return false;
	for (unsigned char ch : name) {
		const bool ok = (ch >= 'A' && ch <= 'Z') || (ch >= 'a' && ch <= 'z') ||
			(ch >= '0' && ch <= '9') || ch == '_' || ch == '.' || ch == '-' || ch == ' ';
		if (!ok) return false;
	}
	return true;
}

inline bool ParseHex(std::string_view text, std::uint32_t& out)
{
	if (text.empty() || text.size() > 8) return false;
	out = 0;
	for (unsigned char ch : text) {
		unsigned digit = 0;
		if (ch >= '0' && ch <= '9') digit = ch - '0';
		else if (ch >= 'a' && ch <= 'f') digit = ch - 'a' + 10;
		else if (ch >= 'A' && ch <= 'F') digit = ch - 'A' + 10;
		else return false;
		out = (out << 4) | digit;
	}
	return true;
}

// A string longer than cap is consumed and returned empty, so one long name
// does not reject the rest of the file. The form id on that object still counts.
inline bool ParseString(Cur& cur, std::string& out, std::size_t cap)
{
	cur.Skip();
	if (cur.i >= cur.s.size() || cur.s[cur.i] != '"') return false;
	++cur.i;
	out.clear();
	bool over = false;
	while (cur.i < cur.s.size()) {
		const unsigned char ch = static_cast<unsigned char>(cur.s[cur.i]);
		++cur.i;
		if (ch == '"') {
			if (over) out.clear();
			return true;
		}
		if (ch == '\\') {
			if (cur.i >= cur.s.size()) return false;
			const char esc = cur.s[cur.i];
			++cur.i;
			char put = 0;
			if (esc == '"' || esc == '\\' || esc == '/') put = esc;
			else if (esc == 'n') put = '\n';
			else if (esc == 'r') put = '\r';
			else if (esc == 't') put = '\t';
			else if (esc == 'u') {
				if (cur.i + 4 > cur.s.size()) return false;
				unsigned code = 0;
				for (int n = 0; n < 4; ++n) {
					const unsigned char h = static_cast<unsigned char>(cur.s[cur.i + static_cast<std::size_t>(n)]);
					unsigned digit = 0;
					if (h >= '0' && h <= '9') digit = h - '0';
					else if (h >= 'a' && h <= 'f') digit = h - 'a' + 10;
					else if (h >= 'A' && h <= 'F') digit = h - 'A' + 10;
					else return false;
					code = (code << 4) | digit;
				}
				cur.i += 4;
				if (code >= 0x80) {
					over = true;
					continue;
				}
				put = static_cast<char>(code);
			} else {
				return false;
			}
			if (out.size() >= cap) over = true;
			else out.push_back(put);
			continue;
		}
		if (ch < 0x20) return false;
		if (out.size() >= cap) over = true;
		else out.push_back(static_cast<char>(ch));
	}
	return false;
}

inline bool SkipValue(Cur& cur, int depth);

inline bool SkipObject(Cur& cur, int depth)
{
	if (!cur.Eat('{')) return false;
	cur.Skip();
	if (cur.Eat('}')) return true;
	while (cur.i < cur.s.size()) {
		std::string key;
		if (!ParseString(cur, key, 64)) return false;
		if (!cur.Eat(':')) return false;
		if (!SkipValue(cur, depth + 1)) return false;
		cur.Skip();
		if (cur.Eat('}')) return true;
		if (!cur.Eat(',')) return false;
		cur.Skip();
		if (cur.Eat('}')) return true;
	}
	return false;
}

inline bool SkipArray(Cur& cur, int depth)
{
	if (!cur.Eat('[')) return false;
	cur.Skip();
	if (cur.Eat(']')) return true;
	while (cur.i < cur.s.size()) {
		if (!SkipValue(cur, depth + 1)) return false;
		cur.Skip();
		if (cur.Eat(']')) return true;
		if (!cur.Eat(',')) return false;
		cur.Skip();
		if (cur.Eat(']')) return true;
	}
	return false;
}

inline bool SkipValue(Cur& cur, int depth)
{
	cur.Skip();
	if (cur.i >= cur.s.size() || depth > 8) return false;
	const char ch = cur.s[cur.i];
	if (ch == '"') {
		std::string ignored;
		return ParseString(cur, ignored, 4096);
	}
	if (ch == '{') return SkipObject(cur, depth);
	if (ch == '[') return SkipArray(cur, depth);
	if (ch == 't' || ch == 'f' || ch == 'n') {
		while (cur.i < cur.s.size() && std::isalpha(static_cast<unsigned char>(cur.s[cur.i])) != 0) ++cur.i;
		return true;
	}
	if (ch == '-' || (ch >= '0' && ch <= '9')) {
		++cur.i;
		while (cur.i < cur.s.size()) {
			const char d = cur.s[cur.i];
			if ((d >= '0' && d <= '9') || d == '.' || d == 'e' || d == 'E' || d == '+' || d == '-') ++cur.i;
			else break;
		}
		return true;
	}
	return false;
}

inline void KeepName(MakerTable& table, std::unordered_map<std::string, std::string>& seen,
	std::unordered_set<std::string>& ambiguous, const std::string& name, const MakerRecord& row)
{
	if (name.empty() || ambiguous.find(name) != ambiguous.end()) return;
	const auto it = seen.find(name);
	if (it != seen.end() && it->second != row.maker) {
		ambiguous.insert(name);
		seen.erase(name);
		table.byName.erase(name);
		return;
	}
	seen[name] = row.maker;
	table.byName[name] = row;
}

inline bool ParsePart(Cur& cur, MakerTable& table, std::unordered_map<std::string, std::string>& seen,
	std::unordered_set<std::string>& ambiguous, int& kept, int& skipped)
{
	if (!cur.Eat('{')) return false;
	std::string plugin;
	std::string formText;
	std::string name;
	std::string maker;
	std::string group;
	std::string type;
	std::string subtype;
	std::string category;
	std::string tab;
	bool hasGroup = false;
	bool hasType = false;
	bool hasSubtype = false;
	bool hasCategory = false;
	bool hasTab = false;
	cur.Skip();
	if (!cur.Eat('}')) {
		while (cur.i < cur.s.size()) {
			std::string key;
			if (!ParseString(cur, key, 32)) return false;
			if (!cur.Eat(':')) return false;
			cur.Skip();
			if (cur.i < cur.s.size() && cur.s[cur.i] == '"') {
				std::string value;
				const std::size_t cap = key == "name" ? kMakerNameCap : (key == "plugin" ? 80 : kMakerLabelCap);
				if (!ParseString(cur, value, cap)) return false;
				if (key == "plugin") plugin = std::move(value);
				else if (key == "form") formText = std::move(value);
				else if (key == "name") name = std::move(value);
				else if (key == "maker") maker = std::move(value);
				else if (key == "group") { group = std::move(value); hasGroup = true; }
				else if (key == "type") { type = std::move(value); hasType = true; }
				else if (key == "subtype") { subtype = std::move(value); hasSubtype = true; }
				else if (key == "category") { category = std::move(value); hasCategory = true; }
				else if (key == "tab") { tab = std::move(value); hasTab = true; }
			} else if (!SkipValue(cur, 1)) {
				return false;
			}
			cur.Skip();
			if (cur.Eat('}')) break;
			if (!cur.Eat(',')) return false;
			cur.Skip();
			if (cur.Eat('}')) break;
		}
	}
	Trim(plugin);
	Trim(formText);
	Trim(name);
	Trim(maker);
	Trim(group);
	Trim(type);
	Trim(subtype);
	Trim(category);
	Trim(tab);
	if (maker.empty() || maker.size() > kMakerLabelCap) {
		++skipped;
		return true;
	}
	// A label with a control character, or one past the cap, is ignored. The
	// rest of the object still counts, so one bad type does not drop the maker.
	auto usable = [](const std::string& text) {
		if (text.size() > kMakerLabelCap) return false;
		for (unsigned char ch : text) {
			if (ch < 0x20) return false;
		}
		return true;
	};
	if (!usable(group)) hasGroup = false;
	if (!usable(type)) hasType = false;
	if (!usable(subtype)) hasSubtype = false;
	if (!usable(category)) hasCategory = false;
	if (!usable(tab)) hasTab = false;
	// A plugin name is a file name. A path is refused, and that object adds nothing.
	if (!plugin.empty() && !PlainPlugin(plugin)) {
		++skipped;
		return true;
	}
	for (unsigned char ch : name) {
		if (ch < 0x20) {
			name.clear();
			break;
		}
	}
	MakerRecord row;
	row.maker = maker;
	if (hasGroup) {
		row.group = group;
		row.hasGroup = true;
	}
	if (hasType) {
		row.type = std::move(type);
		row.hasType = true;
	}
	if (hasSubtype) {
		row.subtype = std::move(subtype);
		row.hasSubtype = true;
	}
	if (hasCategory) {
		row.category = std::move(category);
		row.hasCategory = true;
	}
	if (hasTab) {
		row.tab = std::move(tab);
		row.hasTab = true;
	}
	if (!name.empty() && name.size() <= kMakerNameCap) row.partName = name;
	bool stored = false;
	std::uint32_t form = 0;
	if (PlainPlugin(plugin) && ParseHex(formText, form)) {
		table.byForm[FormKey(plugin, LocalFormId(form))] = row;
		stored = true;
	}
	if (!name.empty() && name.size() <= kMakerNameCap) {
		KeepName(table, seen, ambiguous, name, row);
		stored = true;
	}
	if (stored) ++kept;
	else ++skipped;
	return true;
}

inline bool ParseParts(Cur& cur, MakerTable& table, int& kept, int& skipped)
{
	if (!cur.Eat('[')) return false;
	std::unordered_map<std::string, std::string> seen;
	std::unordered_set<std::string> ambiguous;
	cur.Skip();
	if (cur.Eat(']')) return true;
	while (cur.i < cur.s.size()) {
		if (!ParsePart(cur, table, seen, ambiguous, kept, skipped)) return false;
		cur.Skip();
		if (cur.Eat(']')) return true;
		if (!cur.Eat(',')) return false;
		cur.Skip();
		if (cur.Eat(']')) return true;
	}
	return false;
}

inline bool ParseDocument(Cur& cur, MakerTable& table, int& kept, int& skipped)
{
	if (cur.s.size() >= 3 && static_cast<unsigned char>(cur.s[0]) == 0xEF) cur.i = 3;
	if (!cur.Eat('{')) return false;
	cur.Skip();
	if (cur.Eat('}')) return true;
	while (cur.i < cur.s.size()) {
		std::string key;
		if (!ParseString(cur, key, 32)) return false;
		if (!cur.Eat(':')) return false;
		if (key == "parts") {
			if (!ParseParts(cur, table, kept, skipped)) return false;
		} else if (!SkipValue(cur, 1)) {
			return false;
		}
		cur.Skip();
		if (cur.Eat('}')) return true;
		if (!cur.Eat(',')) return false;
		cur.Skip();
		if (cur.Eat('}')) return true;
	}
	return false;
}

}  // namespace maker_detail

// A later file replaces maker. group, type and subtype replace only when that
// object includes the field, so a hand edit of the maker keeps the shipped type.
// A field set equal to the maker is not a separate group label.
inline void OverlayRecord(MakerRecord& dest, const MakerRecord& src, bool existed)
{
	dest.maker = src.maker;
	if (src.hasGroup) dest.group = src.group;
	else if (!existed) dest.group.clear();
	if (src.hasType) dest.type = src.type;
	else if (!existed) dest.type.clear();
	if (src.hasSubtype) dest.subtype = src.subtype;
	else if (!existed) dest.subtype.clear();
	if (src.hasCategory) dest.category = src.category;
	else if (!existed) dest.category.clear();
	if (src.hasTab) dest.tab = src.tab;
	else if (!existed) dest.tab.clear();
	if (!src.partName.empty()) dest.partName = src.partName;
	else if (!existed) dest.partName.clear();
	if (dest.group == dest.maker) dest.group.clear();
	dest.hasGroup = src.hasGroup || (existed && dest.hasGroup);
	dest.hasType = src.hasType || (existed && dest.hasType);
	dest.hasSubtype = src.hasSubtype || (existed && dest.hasSubtype);
	dest.hasCategory = src.hasCategory || (existed && dest.hasCategory);
	dest.hasTab = src.hasTab || (existed && dest.hasTab);
}

// Purpose: drop one part's user overrides so the shipped record shows again.
// Inputs: the user table, the merged table, the shipped table, the form key,
//    and the part name. Outputs: the shipped record. A part the shipped list
//    does not name comes back empty, and the list then uses the open tab.
//    Maker, type, hab subtype and category are all removed together.
// Dependencies: none. Does not open a file.
// Author: Moragar. Last modified: 2026-12-06.
inline MakerRecord ClearUserOverride(MakerTable& user, MakerTable& merged, const MakerTable& base,
	const std::string& key, const std::string& name)
{
	user.byForm.erase(key);
	if (!name.empty()) user.byName.erase(name);
	MakerRecord shown;
	const auto form = base.byForm.find(key);
	if (form != base.byForm.end()) {
		shown = form->second;
		merged.byForm[key] = shown;
	} else {
		merged.byForm.erase(key);
	}
	if (!name.empty()) {
		const auto named = base.byName.find(name);
		if (named != base.byName.end()) merged.byName[name] = named->second;
		else merged.byName.erase(name);
	}
	return shown;
}

// Fold one document into the table. A form key overlays the same key. A name
// overlays the same name. A document that gives one name two makers drops that
// name and leaves whatever was already stored. False leaves the table unchanged.
inline MakerMerge MergeMakerText(std::string_view text, MakerTable& table)
{
	MakerMerge result;
	MakerTable added;
	int kept = 0;
	int skipped = 0;
	maker_detail::Cur cur{ text, 0 };
	if (!maker_detail::ParseDocument(cur, added, kept, skipped)) return result;
	for (auto& item : added.byForm) {
		const auto it = table.byForm.find(item.first);
		if (it == table.byForm.end()) {
			MakerRecord row;
			OverlayRecord(row, item.second, false);
			table.byForm.emplace(item.first, std::move(row));
		} else {
			OverlayRecord(it->second, item.second, true);
		}
	}
	for (auto& item : added.byName) {
		const auto it = table.byName.find(item.first);
		if (it == table.byName.end()) {
			MakerRecord row;
			OverlayRecord(row, item.second, false);
			table.byName.emplace(item.first, std::move(row));
		} else {
			OverlayRecord(it->second, item.second, true);
		}
	}
	result.parsed = true;
	result.kept = kept;
	result.skipped = skipped;
	return result;
}

inline void AppendJson(std::string& out, std::string_view text)
{
	out.push_back('"');
	for (unsigned char ch : text) {
		if (ch == '\\' || ch == '"') {
			out.push_back('\\');
			out.push_back(static_cast<char>(ch));
		} else if (ch >= 0x20) {
			out.push_back(static_cast<char>(ch));
		}
	}
	out.push_back('"');
}

inline void AppendField(std::string& out, bool& comma, const char* key, std::string_view value, bool force)
{
	if (!force && value.empty()) return;
	if (comma) out += ",\n";
	comma = true;
	out += "      \"";
	out += key;
	out += "\": ";
	AppendJson(out, value);
}

// Purpose: write the user override as JSON. Inputs: the user table, not the merged
//    shipped list. Outputs: UTF-8 JSON. A field that was set, even to empty, is written
//    so a cleared category stays cleared. Dependencies: none. Does not open a file.
inline std::string WriteMakerText(const MakerTable& table)
{
	std::vector<std::string> keys;
	keys.reserve(table.byForm.size());
	for (const auto& item : table.byForm) keys.push_back(item.first);
	std::sort(keys.begin(), keys.end());
	std::string out;
	out += "{\n  \"version\": 2,\n  \"parts\": [";
	bool any = false;
	for (const std::string& key : keys) {
		const auto it = table.byForm.find(key);
		if (it == table.byForm.end() || it->second.maker.empty()) continue;
		const auto bar = key.rfind('|');
		if (bar == std::string::npos || bar + 9 != key.size()) continue;
		if (any) out += ",";
		any = true;
		out += "\n    {\n";
		bool comma = false;
		const MakerRecord& row = it->second;
		AppendField(out, comma, "plugin", key.substr(0, bar), true);
		AppendField(out, comma, "form", key.substr(bar + 1), true);
		AppendField(out, comma, "maker", row.maker, true);
		AppendField(out, comma, "name", row.partName, false);
		AppendField(out, comma, "type", row.type, row.hasType);
		AppendField(out, comma, "subtype", row.subtype, row.hasSubtype);
		AppendField(out, comma, "category", row.category, row.hasCategory);
		AppendField(out, comma, "tab", row.tab, row.hasTab);
		AppendField(out, comma, "group", row.group, row.hasGroup);
		out += "\n    }";
	}
	out += "\n  ]\n}\n";
	return out;
}

// Learned game tabs and the player's own categories. This is a sibling of the
// maker user file. It is never written into the shipped maker list.
// A line is "T<tab>name" (a game tab) or "C<tab>name" (a custom category).
// At most 64 tabs and 24 custom names. A name is 1 to 96 characters and has
// no control characters. Inputs: the file text. Outputs: canonical text.
// An empty input is valid. A bad line rejects the whole text.
inline constexpr int kCategoryTabCap = 64;
inline constexpr int kCategoryCustomCap = 24;
inline constexpr std::size_t kCategoryTextCap = 16 * 1024;

// Purpose: drop controls and extra spaces from a category name.
// Inputs: raw text. Outputs: a name of at most kMakerNameCap, or empty.
// Dependencies: none. Author: Moragar. Last modified: 2026-12-06.
inline std::string CleanCategoryName(std::string_view text)
{
	std::string out;
	for (unsigned char ch : text) {
		if (ch < 0x20 || ch == 0x7F) continue;
		if (out.size() >= kMakerNameCap) break;
		out.push_back(static_cast<char>(ch));
	}
	std::size_t start = 0;
	while (start < out.size() && out[start] == ' ') ++start;
	while (!out.empty() && out.back() == ' ') out.pop_back();
	if (start > 0 && start <= out.size()) out.erase(0, start);
	return out;
}

// Purpose: accept a category cache or reject it.
// Inputs: the file text. Outputs: canonical lines in out, true when every
//    line is a tab or a custom category inside the caps. Dependencies: none.
// Author: Moragar. Last modified: 2026-12-06.
inline bool AcceptCategoryText(std::string_view text, std::string& out)
{
	out.clear();
	if (text.size() > kCategoryTextCap) return false;
	int tabs = 0;
	int customs = 0;
	std::size_t at = 0;
	while (at < text.size()) {
		while (at < text.size() && (text[at] == '\n' || text[at] == '\r')) ++at;
		if (at >= text.size()) break;
		const std::size_t start = at;
		while (at < text.size() && text[at] != '\n' && text[at] != '\r') ++at;
		const std::string_view line = text.substr(start, at - start);
		if (line.empty()) continue;
		if (line.size() < 3 || line[1] != '\t') return false;
		const char kind = static_cast<char>(line[0]);
		if (kind != 'T' && kind != 'C') return false;
		const std::string name = CleanCategoryName(line.substr(2));
		if (name.empty()) return false;
		if (kind == 'T') {
			if (tabs >= kCategoryTabCap) return false;
			++tabs;
		} else {
			if (customs >= kCategoryCustomCap) return false;
			++customs;
		}
		if (!out.empty()) out.push_back('\n');
		out.push_back(kind);
		out.push_back('\t');
		out += name;
	}
	return true;
}

// Purpose: keep a longer learned tab list when a later walk only saw a nested
//    group. Ship Builder Categories returns to Weapons after the weapon group,
//    and that short list must not replace the full ring.
// Inputs: the text already stored, and the text just walked. Both are
//    canonical. Outputs: the stored tabs when every new tab is already in
//    them and there are fewer new tabs; otherwise the new text. Custom lines
//    stay as stored when the new text has none, and otherwise come from the
//    new text, so a renamed category is kept.
// Dependencies: none. Does not open a file.
// Author: Moragar. Last modified: 2026-12-06.
inline std::string PreferCategoryCache(std::string_view current, std::string_view incoming)
{
	auto countTabs = [](std::string_view text) {
		int n = 0;
		std::size_t at = 0;
		while (at + 1 < text.size()) {
			if ((at == 0 || text[at - 1] == '\n') && text[at] == 'T' && text[at + 1] == '\t') ++n;
			++at;
		}
		return n;
	};
	auto hasTab = [](std::string_view text, std::string_view name) {
		const std::string line = std::string("T\t") + std::string(name);
		std::size_t at = 0;
		while (at < text.size()) {
			const auto end = text.find('\n', at);
			const auto row = text.substr(at, end == std::string_view::npos ? text.size() - at : end - at);
			if (row == line) return true;
			if (end == std::string_view::npos) break;
			at = end + 1;
		}
		return false;
	};
	const int curN = countTabs(current);
	const int newN = countTabs(incoming);
	if (curN == 0 || newN >= curN) return std::string(incoming);
	std::size_t at = 0;
	while (at < incoming.size()) {
		const auto end = incoming.find('\n', at);
		const auto row = incoming.substr(at, end == std::string_view::npos ? incoming.size() - at : end - at);
		if (row.size() >= 2 && row[0] == 'T' && row[1] == '\t' && !hasTab(current, row.substr(2)))
			return std::string(incoming);
		if (end == std::string_view::npos) break;
		at = end + 1;
	}
	std::string out(current);
	while (!out.empty() && out.back() == '\n') out.pop_back();
	// A nested walk that only repeated tabs must not drop a custom category.
	// A walk that names customs replaces the stored ones.
	bool incomingCustom = false;
	at = 0;
	while (at < incoming.size()) {
		const auto end = incoming.find('\n', at);
		const auto row = incoming.substr(at, end == std::string_view::npos ? incoming.size() - at : end - at);
		if (row.size() >= 2 && row[0] == 'C') incomingCustom = true;
		if (end == std::string_view::npos) break;
		at = end + 1;
	}
	if (!incomingCustom) return out;
	std::string tabs;
	at = 0;
	while (at < out.size()) {
		const auto end = out.find('\n', at);
		const auto row = out.substr(at, end == std::string::npos ? out.size() - at : end - at);
		if (row.size() < 2 || row[0] != 'C') {
			if (!tabs.empty()) tabs.push_back('\n');
			tabs += row;
		}
		if (end == std::string::npos) break;
		at = end + 1;
	}
	at = 0;
	while (at < incoming.size()) {
		const auto end = incoming.find('\n', at);
		const auto row = incoming.substr(at, end == std::string_view::npos ? incoming.size() - at : end - at);
		if (row.size() >= 2 && row[0] == 'C') {
			if (!tabs.empty()) tabs.push_back('\n');
			tabs.append(row);
		}
		if (end == std::string_view::npos) break;
		at = end + 1;
	}
	return tabs;
}

// Purpose: whether two category labels are the same tab.
// Inputs: menu text such as "Habs", "Habs [Deimos]", "Habs (Misc)", or "Hab".
// Outputs: true when the base name agrees, including a trailing plural s.
//    "Habs" does not agree with "Weapons". An empty name agrees with nothing.
//    "Gear" agrees with "Landing Gear".
// Dependencies: none.
// Author: Moragar. Last modified: 2026-12-06.
inline bool SameCategory(std::string_view left, std::string_view right)
{
	auto base = [](std::string_view name) {
		const auto paren = name.find(" (");
		const auto bracket = name.find(" [");
		auto cut = name.size();
		if (paren != std::string_view::npos && paren > 0 && paren < cut) cut = paren;
		if (bracket != std::string_view::npos && bracket > 0 && bracket < cut) cut = bracket;
		return name.substr(0, cut);
	};
	auto tokens = [](std::string_view text) {
		std::vector<std::string> out;
		std::string word;
		for (std::size_t i = 0; i <= text.size(); ++i) {
			const unsigned char ch = i < text.size() ? static_cast<unsigned char>(text[i]) : ' ';
			const bool letter = (ch >= 'A' && ch <= 'Z') || (ch >= 'a' && ch <= 'z') || (ch >= '0' && ch <= '9');
			if (letter) {
				word.push_back(ch >= 'A' && ch <= 'Z' ? static_cast<char>(ch - 'A' + 'a') : static_cast<char>(ch));
			} else if (!word.empty()) {
				if (word.size() > 3 && word.back() == 's') word.pop_back();
				out.push_back(word);
				word.clear();
			}
		}
		return out;
	};
	const auto a = base(left);
	const auto b = base(right);
	if (a.empty() || b.empty()) return false;
	const auto x = tokens(a);
	const auto y = tokens(b);
	if (!x.empty() && x.size() == y.size()) {
		bool same = true;
		for (std::size_t i = 0; i < x.size(); ++i) {
			if (x[i] != y[i]) same = false;
		}
		if (same) return true;
	}
	auto lower = [](std::string_view text) {
		std::string out;
		for (unsigned char ch : text) {
			out.push_back(ch >= 'A' && ch <= 'Z' ? static_cast<char>(ch - 'A' + 'a') : static_cast<char>(ch));
		}
		return out;
	};
	const auto ls = lower(a);
	const auto rs = lower(b);
	return (ls == "gear" && rs == "landing gear") || (ls == "landing gear" && rs == "gear");
}

}  // namespace hsb
