#pragma once

// Purpose: the hand-edited maker list. One file ships with the mod and an optional
//    file beside it replaces entries. Each entry has a manufacturer and may have a
//    part type and a subtype. This header only parses text. It does not open a file,
//    and it does not read a game form. The plugin loads both files once.
// Inputs: the JSON text. Outputs: a form map and a name map.
//    FindPartMaker is the lookup the part list uses: the owner file's row, then the
//    row of the plugin that defines the form.
//    A part is stored under its plugin file and local form id. A part that has no
//    such key (the game gives no usable form id, the form cannot be read, or its
//    file name cannot be stored) is stored under its exact name instead, as a row
//    marked "key": "name" (StoreNameKey, ParseAssignId).
// Dependencies: none. Author: Moragar. Last modified: 2026-12-10.

#include <algorithm>
#include <cctype>
#include <cstdint>
#include <cstdio>
#include <mutex>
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
// Characters (Unicode code points), matching the movie's MAKER_NAME_CAP.
inline constexpr std::size_t kMakerLabelCap = 64;
// ParseString counts bytes, so a name of kMakerLabelCap characters fits in this.
inline constexpr std::size_t kMakerLabelBytes = kMakerLabelCap * 4;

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
	// The row's own form id without the load-order byte, when the file gave one. A
	// name match is taken for a form the game could read only when this is that
	// form's local id, so a part never gets the data of another part of the same name.
	std::uint32_t localId = 0;
	bool hasLocal = false;
	// True for a row the player saved under the part's name because the part had no
	// plugin and form id to save under ("key": "name" in the user file). Such a row
	// is written back without a plugin, and is found by name for a part that still
	// has no key (FindDefinedRecord).
	bool nameKey = false;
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
	// The player's own maker names, in the order they were made. Only the user
	// file carries them ("makers": [...]). No count cap; the file cap holds them.
	std::vector<std::string> makers;
};

// Purpose: the byte length of one UTF-8 code point at i, or 0 when it is not valid.
// Inputs: the text and a starting index. Outputs: 1..4, or 0. Dependencies: none.
// Author: Moragar. Last modified: 2026-12-07.
inline std::size_t Utf8CharBytes(std::string_view text, std::size_t i)
{
	if (i >= text.size()) return 0;
	const unsigned char c = static_cast<unsigned char>(text[i]);
	std::size_t n = 0;
	if (c < 0x80) n = 1;
	else if ((c & 0xE0) == 0xC0) n = 2;
	else if ((c & 0xF0) == 0xE0) n = 3;
	else if ((c & 0xF8) == 0xF0) n = 4;
	else return 0;
	if (i + n > text.size()) return 0;
	for (std::size_t k = 1; k < n; ++k) {
		if ((static_cast<unsigned char>(text[i + k]) & 0xC0) != 0x80) return 0;
	}
	return n;
}

// Purpose: one maker name as the player may store it.
// Inputs: raw UTF-8 text. Outputs: no ASCII control characters, no outer
//    spaces, at most kMakerLabelCap characters (code points), cut only at a
//    code-point boundary, or empty. The movie uses the same character cap.
//    Non-ASCII is kept; the name dialog types printable ASCII.
// Dependencies: Utf8CharBytes.
// Author: Moragar. Last modified: 2026-12-07.
inline std::string CleanMakerLabel(std::string_view text)
{
	std::string out;
	std::size_t chars = 0;
	for (std::size_t i = 0; i < text.size();) {
		const unsigned char ch = static_cast<unsigned char>(text[i]);
		if (ch < 0x20 || ch == 0x7F) { ++i; continue; }
		const std::size_t n = Utf8CharBytes(text, i);
		if (n == 0) { ++i; continue; }
		if (chars >= kMakerLabelCap) break;
		out.append(text.data() + i, n);
		++chars;
		i += n;
	}
	std::size_t start = 0;
	while (start < out.size() && out[start] == ' ') ++start;
	while (!out.empty() && out.back() == ' ') out.pop_back();
	if (start > 0 && start <= out.size()) out = out.substr(start);
	return out;
}

// Purpose: true when two maker names differ only in ASCII case.
// Inputs: two names. Outputs: a Boolean. Dependencies: none.
// Author: Moragar. Last modified: 2026-12-07.
inline bool SameMakerName(std::string_view a, std::string_view b)
{
	if (a.size() != b.size()) return false;
	for (std::size_t i = 0; i < a.size(); ++i) {
		if (std::tolower(static_cast<unsigned char>(a[i])) != std::tolower(static_cast<unsigned char>(b[i]))) return false;
	}
	return true;
}

// Purpose: add a maker name once. Inputs: the list and a raw name.
// Outputs: true when the cleaned name was new and was appended.
// Dependencies: CleanMakerLabel, SameMakerName.
// Author: Moragar. Last modified: 2026-12-07.
inline bool AddMakerName(std::vector<std::string>& list, std::string_view raw)
{
	const std::string name = CleanMakerLabel(raw);
	if (name.empty() || name == "Unsorted") return false;
	for (const std::string& have : list) {
		if (SameMakerName(have, name)) return false;
	}
	list.push_back(name);
	return true;
}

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

// The label the user file stores for a part that was given a type, a tag or a
// category but no maker (every row of that file needs a maker). It is the name
// of the list's group for "no maker" and never a maker, so it is read as empty.
inline constexpr std::string_view kNoMakerLabel = "Unsorted";

inline bool IsNoMaker(std::string_view label)
{
	return label.empty() || label == kNoMakerLabel;
}

// The plugin that defines every form whose load-order byte is 00.
inline constexpr std::string_view kBasePlugin = "Starfield.esm";

// Purpose: the row of the plugin that defines a part, for a form another plugin
//    overrides. The game names the last plugin that touched the form (the owner
//    file), and the shipped list is keyed by the plugin that defined it.
// Inputs: the table, the form id, the cleaned part name, and whether the game
//    could read the form.
// Outputs: the row, or nullptr. Tried in this order:
//    1. the base game's key, when the load-order byte is 00;
//    2. the exact name. For a form the game could read, only a row whose own local
//       form id is this form's, so a mod part with the name of a shipped part, or
//       the port part of a port and starboard pair, does not take the other's
//       data. For a form the game could not read, the name alone, as before.
// Known gap: only the base game's load-order byte (00) is turned into a plugin
//    name. A part defined by another master (a DLC) and overridden by a patch is
//    found by its name alone, so such a part is not found when the patch also
//    renames it. Closing the gap needs the name of the plugin that defines the
//    form: from the game's list of loaded files, or from the form's first source
//    file. Neither read is verified on the supported game version, and a wrong
//    file name would give a part another part's row, so nothing is guessed. A row
//    saved with Assign is stored under the owner file and always found
//    (FindPartMaker).
// Dependencies: FormKey, LocalFormId. Reads two map entries. Opens no file.
// Author: Moragar. Last modified: 2026-12-08.
inline const MakerRecord* FindDefinedRecord(const MakerTable& table, std::uint32_t formId, std::string_view name, bool formRead,
	bool keyless = false)
{
	// Form id 0 is "no form id" (a part asked for by name); it is no base game form.
	if (formId != 0u && (formId >> 24) == 0u) {
		const auto it = table.byForm.find(FormKey(kBasePlugin, LocalFormId(formId)));
		if (it != table.byForm.end()) return &it->second;
	}
	if (!name.empty()) {
		const auto it = table.byName.find(std::string(name));
		if (it != table.byName.end()) {
			const MakerRecord& row = it->second;
			// keyless: the part has no plugin file name to make a form key from, so the
			// player's edits of it can only have been saved under its name (nameKey).
			if (!formRead || (keyless && row.nameKey) || (row.hasLocal && row.localId == LocalFormId(formId))) return &row;
		}
	}
	return nullptr;
}

// Purpose: the maker, type, tag and category of one part, for the reply to the movie.
// Inputs: as FindDefinedRecord, plus the owner file's name ("" when the game gave
//    none). Outputs: found is true when any row names the part.
//    The owner-file row comes first. What it leaves open is filled from the
//    defining plugin's row: the maker when it has none (or the "Unsorted"
//    placeholder), the type when it is empty, the tag and the category when the
//    row never set them. A category the player cleared stays cleared. The label is
//    empty for a part with no maker; "Unsorted" is never returned.
//    With an empty owner file name the part has no form key, and a row the player
//    saved under its name is taken even for a form the game could read.
// Dependencies: FindDefinedRecord, LabelOf, IsNoMaker. Opens no file.
// Author: Moragar. Last modified: 2026-12-10.
inline MakerHit FindPartMaker(const MakerTable& table, std::string_view ownerPlugin, std::uint32_t formId,
	std::string_view name, bool formRead)
{
	MakerHit hit;
	const MakerRecord* own = nullptr;
	if (!ownerPlugin.empty()) {
		const auto it = table.byForm.find(FormKey(ownerPlugin, LocalFormId(formId)));
		if (it != table.byForm.end()) own = &it->second;
	}
	const MakerRecord* defined = FindDefinedRecord(table, formId, name, formRead, ownerPlugin.empty());
	if (!own && !defined) return hit;
	const MakerRecord& first = own ? *own : *defined;
	hit.found = true;
	hit.label = LabelOf(first);
	hit.type = first.type;
	hit.subtype = first.subtype;
	hit.category = first.category;
	if (own && defined) {
		if (IsNoMaker(hit.label)) hit.label = LabelOf(*defined);
		if (hit.type.empty()) hit.type = defined->type;
		if (!own->hasSubtype) hit.subtype = defined->subtype;
		if (!own->hasCategory) hit.category = defined->category;
	}
	if (IsNoMaker(hit.label)) hit.label.clear();
	return hit;
}

// Purpose: stop reading module keywords for the rest of a visit once the read has
//    proven empty. On a game version where the keyword component cannot be read,
//    every read returns no keyword, and each one costs a form lookup.
// Inputs: how many modules were read this visit and how many of them had any
//    keyword. Outputs: true while a read is still worth making.
// Dependencies: none. Author: Moragar. Last modified: 2026-12-08.
inline constexpr int kKeywordDeadAfter = 32;

inline bool KeywordReadWorth(int tried, int withKeywords)
{
	return withKeywords > 0 || tried < kKeywordDeadAfter;
}

// Purpose: the form ids whose keyword read faulted in this visit. Such a form is
//    answered without its keywords and is not read again until the builder
//    closes, so a form that always faults costs one read per visit.
// Inputs: form ids. Outputs: Has is true for an id added since the last Clear.
//    At kFaultedFormsCap ids no more are added; the set cannot grow without
//    bound. Its own lock: the part list adds on the movie's thread and the
//    visit's end clears.
// Dependencies: none. Opens no file. Author: Moragar. Last modified: 2026-12-08.
inline constexpr std::size_t kFaultedFormsCap = 4096;

class FaultedForms
{
public:
	bool Has(std::uint32_t formId) const
	{
		std::lock_guard<std::mutex> lock(mu_);
		return ids_.find(formId) != ids_.end();
	}

	void Add(std::uint32_t formId)
	{
		std::lock_guard<std::mutex> lock(mu_);
		if (ids_.size() < kFaultedFormsCap) ids_.insert(formId);
	}

	void Clear()
	{
		std::lock_guard<std::mutex> lock(mu_);
		ids_.clear();
	}

	std::size_t Size() const
	{
		std::lock_guard<std::mutex> lock(mu_);
		return ids_.size();
	}

private:
	mutable std::mutex mu_;
	std::unordered_set<std::uint32_t> ids_;
};

// Why a batch of assignments was not stored. The movie shows the player a sentence for
// each (HsbBrowser.assignFailText) and the probe log gets the word.
enum class AssignFail
{
	Closed,	 // the plugin does not see the ship builder menu as open
	Files,	 // the maker files have not been read yet
	Line,	 // no line of the batch could be read (fields, form id or flags)
	Form,	 // the game has no form for any id of the batch
	Plugin,	 // the form's file name is missing or is not a plain file name
	Store	 // nothing could be put in the table (a maker name the file cannot hold)
};

inline std::string_view AssignFailWord(AssignFail why)
{
	switch (why) {
	case AssignFail::Closed: return "closed";
	case AssignFail::Files: return "files";
	case AssignFail::Line: return "line";
	case AssignFail::Form: return "form";
	case AssignFail::Plugin: return "plugin";
	case AssignFail::Store: return "store";
	}
	return "store";
}

// Purpose: the plugin's answer to an assign call that stored nothing.
// Inputs: the reason. Outputs: "fail <word>". The movie takes any answer that does not
//    start with "ok" as a failure, so a movie that knows only "fail" still reads it.
inline std::string AssignFailReply(AssignFail why)
{
	std::string out = "fail ";
	out += AssignFailWord(why);
	return out;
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

// Purpose: tell whether a text is a plugin file name the maker files can key a part by.
// Inputs: the name the game gives for a form's file, or the "plugin" field of a maker file.
// Outputs: true for a plain file name of 1 to 80 printable ASCII characters. A path is
//    refused: no slash, backslash, colon or other character Windows forbids in a file
//    name, and not "." or "..". The bar is refused too, because it ends the plugin in a
//    form key ("plugin|0000ABCD").
//    Every other printable character is allowed. A mod's file may be named with an
//    apostrophe, parentheses, an ampersand, a plus or a comma; while only letters,
//    digits, space, "_", "." and "-" passed, no part of such a mod could be assigned a
//    maker, tag or category, and its rows in a maker file were dropped.
// Dependencies: none. The name is only compared and written as a JSON string
//    (WriteMakerText escapes it); it is never used to build a path.
inline bool PlainPlugin(std::string_view name)
{
	if (name.empty() || name.size() > 80) return false;
	if (name == "." || name == "..") return false;
	for (unsigned char ch : name) {
		if (ch < 0x20 || ch > 0x7E) return false;
		for (const char banned : std::string_view("\\/:*?\"<>|")) {
			if (ch == static_cast<unsigned char>(banned)) return false;
		}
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
	std::string keyKind;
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
				const std::size_t cap = key == "name" ? kMakerNameCap : (key == "plugin" ? 80 : (key == "maker" ? kMakerLabelBytes : kMakerLabelCap));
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
				else if (key == "key") keyKind = std::move(value);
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
	maker = CleanMakerLabel(maker);
	if (maker.empty()) {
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
		row.localId = LocalFormId(form);
		row.hasLocal = true;
		table.byForm[FormKey(plugin, LocalFormId(form))] = row;
		stored = true;
	}
	if (!stored && keyKind == "name" && !row.partName.empty()) {
		// A row the player saved under the part's name. It owns the name: a form row
		// that carries the same name, before or after it in the file, does not replace
		// it and does not make the name count as shared by two makers. The name goes
		// into the set KeepName skips, which is all that set is used for.
		row.nameKey = true;
		ambiguous.insert(name);
		seen.erase(name);
		table.byName[name] = row;
		++kept;
		return true;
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

// Purpose: the user file's "makers" array. Inputs: the cursor at '['.
// Outputs: each string added once to names. A non-string entry rejects the
//    file, as a bad part does. Dependencies: ParseString, AddMakerName.
// Author: Moragar. Last modified: 2026-12-07.
inline bool ParseMakerNames(Cur& cur, std::vector<std::string>& names)
{
	if (!cur.Eat('[')) return false;
	cur.Skip();
	if (cur.Eat(']')) return true;
	while (cur.i < cur.s.size()) {
		std::string name;
		if (!ParseString(cur, name, kMakerLabelBytes)) return false;
		AddMakerName(names, name);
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
		} else if (key == "makers") {
			if (!ParseMakerNames(cur, table.makers)) return false;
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
	if (src.hasLocal) {
		dest.localId = src.localId;
		dest.hasLocal = true;
	}
	// A row saved under the name stands for parts with no form id of their own, so
	// the local id of a row it overlays is not kept.
	if (src.nameKey) {
		dest.nameKey = true;
		dest.hasLocal = false;
		dest.localId = 0;
	}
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
	// A row saved under this name belongs to the parts that have no form key
	// (nameKey); a reset of a part that has one leaves it alone.
	const auto mine = user.byName.find(name);
	const bool owned = mine != user.byName.end() && mine->second.nameKey;
	if (!name.empty() && !owned) user.byName.erase(name);
	MakerRecord shown;
	const auto form = base.byForm.find(key);
	if (form != base.byForm.end()) {
		shown = form->second;
		merged.byForm[key] = shown;
	} else {
		merged.byForm.erase(key);
	}
	if (!name.empty() && !owned) {
		const auto named = base.byName.find(name);
		if (named != base.byName.end()) merged.byName[name] = named->second;
		else merged.byName.erase(name);
	}
	return shown;
}

// Purpose: the form id in the first field of a line from the movie.
// Inputs: the field. Outputs: the id, or 0 when the field is not a form id.
//    A plain decimal number up to 4294967295 is the id. A negative decimal number
//    down to -2147483648 is the same 32 bits read as a signed number (an id at or
//    above 0x80000000, such as one of a light or medium plugin, handed over as a
//    signed value) and gives the unsigned id. Anything else gives 0: the caller
//    then has only the part's name to go by.
// Dependencies: none. Author: Moragar. Last modified: 2026-12-10.
inline std::uint32_t ParseAssignId(std::string_view text)
{
	const bool negative = !text.empty() && text[0] == '-';
	if (negative) text.remove_prefix(1);
	if (text.empty() || text.size() > 10) return 0;
	std::uint64_t value = 0;
	for (const char ch : text) {
		if (ch < '0' || ch > '9') return 0;
		value = value * 10 + static_cast<std::uint64_t>(ch - '0');
	}
	if (negative) {
		if (value == 0 || value > 0x80000000ull) return 0;
		return static_cast<std::uint32_t>(0x100000000ull - value);
	}
	if (value > 0xFFFFFFFFull) return 0;
	return static_cast<std::uint32_t>(value);
}

// Purpose: the first field of a line as the answer repeats it, so the movie finds
//    its own row again whatever that field was (a number or a name key).
// Inputs: the field. Outputs: the field without control characters, or "" when it
//    is empty or longer than kAssignKeyCap bytes (such a line is not answered).
// Dependencies: none. Author: Moragar. Last modified: 2026-12-10.
inline constexpr std::size_t kAssignKeyCap = 2 + kMakerNameCap * 4;

inline std::string AssignKeyEcho(std::string_view text)
{
	if (text.empty() || text.size() > kAssignKeyCap) return {};
	std::string out;
	out.reserve(text.size());
	for (const unsigned char ch : text) {
		if (ch < 0x20 || ch == 0x7F) continue;
		out.push_back(static_cast<char>(ch));
	}
	return out;
}

// Purpose: keep a form row's name in a name map, unless the player saved a row
//    under that name (nameKey), which then stays. Inputs: the map's table and the
//    form row. Outputs: the name entry. Dependencies: none.
// Author: Moragar. Last modified: 2026-12-10.
inline void KeepFormName(MakerTable& table, const MakerRecord& row)
{
	if (row.partName.empty()) return;
	const auto it = table.byName.find(row.partName);
	if (it != table.byName.end() && it->second.nameKey) return;
	table.byName[row.partName] = row;
}

// Purpose: the row an edit of a part with no form key starts from.
// Inputs: the merged table, the part's form id (0 for none), its exact name, and
//    whether the game could read the form. Outputs: the row the list shows for
//    that part now (the player's row for the name, or a shipped row the lookup
//    takes for it; FindDefinedRecord for a part with no key), else an empty row,
//    so an edit of one field keeps the others. The result is marked as saved
//    under the name and carries no local form id. Dependencies: FindDefinedRecord.
// Author: Moragar. Last modified: 2026-12-10.
inline MakerRecord NameKeyStart(const MakerTable& merged, std::uint32_t formId, const std::string& name, bool formRead)
{
	MakerRecord row;
	const MakerRecord* shown = FindDefinedRecord(merged, formId, name, formRead, true);
	if (shown) row = *shown;
	row.partName = name;
	row.nameKey = true;
	row.hasLocal = false;
	row.localId = 0;
	return row;
}

// Purpose: store a part under its exact name, for a part with no plugin and form
//    id to store it under. Inputs: both tables, the name, the finished row.
// Outputs: false for an empty name, a name past kMakerNameCap or a row with no
//    maker (every row of the user file needs one); else the row in both name maps.
//    Every part with that exact name and no form key of its own shares the row.
// Dependencies: none. Opens no file. Author: Moragar. Last modified: 2026-12-10.
inline bool StoreNameKey(MakerTable& user, MakerTable& merged, const std::string& name, MakerRecord row)
{
	if (name.empty() || name.size() > kMakerNameCap || row.maker.empty()) return false;
	row.partName = name;
	row.nameKey = true;
	row.hasLocal = false;
	row.localId = 0;
	merged.byName[name] = row;
	user.byName[name] = std::move(row);
	return true;
}

// Purpose: drop the row the player saved under a name, so the shipped row of that
//    name (or nothing) shows again. Inputs: the user table, the merged table, the
//    shipped table, the name. Outputs: both name maps. Dependencies: none.
// Author: Moragar. Last modified: 2026-12-10.
inline void ClearNameKey(MakerTable& user, MakerTable& merged, const MakerTable& base, const std::string& name)
{
	if (name.empty()) return;
	user.byName.erase(name);
	const auto named = base.byName.find(name);
	if (named != base.byName.end()) merged.byName[name] = named->second;
	else merged.byName.erase(name);
}

// One part the movie asks the maker of: "key" or "key<tab>name".
struct MakerAsk
{
	// The form id, or 0 for a part asked for by its name alone.
	std::uint32_t id = 0;
	// The first field, repeated in the answer.
	std::string key;
	std::string name;
};

// Purpose: read the lines of a maker request.
// Inputs: the body, one part per line, and the most parts to take. A line is
//    "key" or "key<tab>name". The key is a form id (ParseAssignId), or any other
//    text for a part the game gave no usable form id; such a line needs a name.
//    The name loses control characters and trailing spaces and is cut at
//    kMakerNameCap bytes. A line with neither a form id nor a name is skipped.
// Outputs: the parts, in order. Dependencies: ParseAssignId, AssignKeyEcho.
// Author: Moragar. Last modified: 2026-12-10.
inline std::vector<MakerAsk> ParseMakerAsks(std::string_view body, std::size_t maxAsks)
{
	std::vector<MakerAsk> asked;
	asked.reserve(64);
	std::size_t at = 0;
	while (at < body.size() && asked.size() < maxAsks) {
		auto end = body.find('\n', at);
		if (end == std::string_view::npos) end = body.size();
		const std::string_view line = body.substr(at, end - at);
		at = end + 1;
		const auto tab = line.find('\t');
		MakerAsk part;
		part.key = AssignKeyEcho(tab == std::string_view::npos ? line : line.substr(0, tab));
		if (part.key.empty()) continue;
		part.id = ParseAssignId(part.key);
		if (tab != std::string_view::npos) {
			for (const unsigned char ch : line.substr(tab + 1)) {
				if (part.name.size() >= kMakerNameCap) break;
				if (ch >= 0x20) part.name.push_back(static_cast<char>(ch));
			}
			while (!part.name.empty() && part.name.back() == ' ') part.name.pop_back();
		}
		if (part.id == 0 && part.name.empty()) continue;
		asked.push_back(std::move(part));
	}
	return asked;
}

// One assignment line from the movie, read by ParseAssignLine.
struct UserEdit
{
	// The form id, or 0 when the first field is not one: the part is then known
	// by its name alone.
	std::uint32_t id = 0;
	// The first field, repeated in the answer.
	std::string key;
	std::string maker;
	std::string type;
	std::string subtype;
	std::string category;
	std::string name;
	bool setMaker = false;
	bool setType = false;
	bool setSubtype = false;
	bool setCategory = false;
	// Drop the user override and show the shipped maker, type, subtype and category.
	bool reset = false;
};

// A field of an assignment line: no control characters, at most cap bytes, no
// trailing spaces.
inline std::string CleanAssignField(std::string_view text, std::size_t cap)
{
	std::string out;
	for (unsigned char ch : text) {
		if (ch < 0x20) continue;
		if (out.size() >= cap) break;
		out.push_back(static_cast<char>(ch));
	}
	while (!out.empty() && out.back() == ' ') out.pop_back();
	return out;
}

// Why a line of an assignment batch was not taken. The plugin counts each in its
// log line for a batch with no usable line (the "line" refusal).
enum class AssignLineFault
{
	None,
	Fields,	 // fewer than seven fields
	Key,	 // neither a form id nor a part name to store under
	Flags,	 // no M, T, S, C or R flag
	Maker	 // flag M with an empty maker
};

// Purpose: read one assignment line.
// Inputs: one line without its line feed:
//    "key<tab>maker<tab>type<tab>subtype<tab>category<tab>name<tab>flags".
//    The key is a form id (ParseAssignId) or any other text; without a form id
//    the line needs a name. A control character inside a field is dropped, a
//    carriage return included, so it never ends the line early.
// Outputs: the edit, and None when it can be stored. Dependencies: ParseAssignId,
//    AssignKeyEcho, CleanAssignField. Author: Moragar. Last modified: 2026-12-10.
inline AssignLineFault ParseAssignLine(std::string_view line, UserEdit& edit)
{
	std::string_view fields[7];
	int n = 0;
	std::size_t at = 0;
	while (n < 7) {
		const auto tab = line.find('\t', at);
		if (tab == std::string_view::npos) {
			fields[n++] = line.substr(at);
			break;
		}
		fields[n++] = line.substr(at, tab - at);
		at = tab + 1;
	}
	if (n < 7) return AssignLineFault::Fields;
	edit = UserEdit{};
	edit.key = AssignKeyEcho(fields[0]);
	edit.id = ParseAssignId(edit.key);
	edit.name = CleanAssignField(fields[5], kMakerNameCap);
	if (edit.key.empty() || (edit.id == 0 && edit.name.empty())) return AssignLineFault::Key;
	const std::string_view flags = fields[6];
	edit.setMaker = flags.find('M') != std::string_view::npos;
	edit.setType = flags.find('T') != std::string_view::npos;
	edit.setSubtype = flags.find('S') != std::string_view::npos;
	edit.setCategory = flags.find('C') != std::string_view::npos;
	edit.reset = flags.find('R') != std::string_view::npos;
	if (!edit.reset && !edit.setMaker && !edit.setType && !edit.setSubtype && !edit.setCategory) return AssignLineFault::Flags;
	edit.maker = CleanAssignField(fields[1], kMakerLabelCap);
	edit.type = CleanAssignField(fields[2], kMakerLabelCap);
	edit.subtype = CleanAssignField(fields[3], kMakerLabelCap);
	edit.category = CleanAssignField(fields[4], kMakerLabelCap);
	if (!edit.reset && edit.setMaker && edit.maker.empty()) return AssignLineFault::Maker;
	return AssignLineFault::None;
}

// Puts the fields an edit sets into a row. The name is kept so a rewritten user
// file does not drop it.
inline void ApplyUserEdit(MakerRecord& row, const UserEdit& edit)
{
	if (edit.setMaker) row.maker = edit.maker;
	if (edit.setType) {
		row.type = edit.type;
		row.hasType = true;
	}
	if (edit.setSubtype) {
		row.subtype = edit.subtype;
		row.hasSubtype = true;
	}
	if (edit.setCategory) {
		row.category = edit.category;
		row.hasCategory = true;
	}
	if (!edit.name.empty()) row.partName = edit.name;
	if (row.group == row.maker) row.group.clear();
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
	for (const std::string& name : added.makers) AddMakerName(table.makers, name);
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
//    so a cleared category stays cleared. Rows saved under a plugin and form id come
//    first, sorted by key; rows saved under a part name (nameKey) follow, sorted by
//    name, each with "key": "name" and no plugin or form. Dependencies: none. Does
//    not open a file. Author: Moragar. Last modified: 2026-12-10.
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
	std::vector<std::string> names;
	for (const auto& item : table.byName) {
		if (item.second.nameKey && !item.second.maker.empty()) names.push_back(item.first);
	}
	std::sort(names.begin(), names.end());
	for (const std::string& name : names) {
		const MakerRecord& row = table.byName.find(name)->second;
		if (any) out += ",";
		any = true;
		out += "\n    {\n";
		bool comma = false;
		AppendField(out, comma, "key", "name", true);
		AppendField(out, comma, "name", name, true);
		AppendField(out, comma, "maker", row.maker, true);
		AppendField(out, comma, "type", row.type, row.hasType);
		AppendField(out, comma, "subtype", row.subtype, row.hasSubtype);
		AppendField(out, comma, "category", row.category, row.hasCategory);
		AppendField(out, comma, "tab", row.tab, row.hasTab);
		AppendField(out, comma, "group", row.group, row.hasGroup);
		out += "\n    }";
	}
	out += "\n  ]";
	if (!table.makers.empty()) {
		out += ",\n  \"makers\": [";
		for (std::size_t i = 0; i < table.makers.size(); ++i) {
			out += i == 0 ? "\n    " : ",\n    ";
			AppendJson(out, table.makers[i]);
		}
		out += "\n  ]";
	}
	out += "\n}\n";
	return out;
}

// Purpose: read one maker-list save from the movie.
// Inputs: lines "M<tab>name" (the whole list, in order) and at most one
//    "R<tab>old<tab>new" (a rename). Outputs: ok, the cleaned names, and the
//    rename. Any other line rejects the text. Dependencies: AddMakerName.
// Author: Moragar. Last modified: 2026-12-07.
struct MakerListEdit
{
	bool ok = false;
	std::vector<std::string> names;
	std::string renameFrom;
	std::string renameTo;
};

inline MakerListEdit ParseMakerListText(std::string_view text)
{
	MakerListEdit edit;
	if (text.size() > kMakerFileCap) return edit;
	std::size_t at = 0;
	while (at < text.size()) {
		while (at < text.size() && (text[at] == '\n' || text[at] == '\r')) ++at;
		if (at >= text.size()) break;
		const std::size_t start = at;
		while (at < text.size() && text[at] != '\n' && text[at] != '\r') ++at;
		const std::string_view line = text.substr(start, at - start);
		if (line.size() < 2 || line[1] != '\t') return edit;
		const std::string_view rest = line.substr(2);
		if (line[0] == 'M') {
			AddMakerName(edit.names, rest);
		} else if (line[0] == 'R' && edit.renameFrom.empty()) {
			const auto tab = rest.find('\t');
			if (tab == std::string_view::npos) return edit;
			edit.renameFrom = CleanMakerLabel(rest.substr(0, tab));
			edit.renameTo = CleanMakerLabel(rest.substr(tab + 1));
			if (edit.renameFrom.empty() || edit.renameTo.empty()) return edit;
		} else {
			return edit;
		}
	}
	edit.ok = true;
	return edit;
}

// Purpose: move every part stored with one maker to another maker name.
// Inputs: a table, the old and new names. Outputs: the number of rows changed
//    in the form map and the name map. Dependencies: none. No file.
// Author: Moragar. Last modified: 2026-12-07.
inline int RenameMakerRows(MakerTable& table, const std::string& from, const std::string& to)
{
	if (from.empty() || to.empty() || from == to) return 0;
	int changed = 0;
	for (auto& item : table.byForm) {
		if (item.second.maker == from) { item.second.maker = to; ++changed; }
	}
	for (auto& item : table.byName) {
		if (item.second.maker == from) { item.second.maker = to; ++changed; }
	}
	return changed;
}

// Learned game tabs and the player's own categories. This is a sibling of the
// maker user file. It is never written into the shipped maker list.
// A line is "T<tab>name" (a game tab) or "C<tab>name" (a custom category).
// At most 64 tabs. Custom names have no count cap; the whole text is held to
// the maker file's size cap. A name is 1 to 96 characters and has no control
// characters. Inputs: the file text. Outputs: canonical text.
// An empty input is valid. A bad line rejects the whole text.
inline constexpr int kCategoryTabCap = 64;
inline constexpr std::size_t kCategoryTextCap = kMakerFileCap;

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
		}
		if (!out.empty()) out.push_back('\n');
		out.push_back(kind);
		out.push_back('\t');
		out += name;
	}
	return true;
}

// Purpose: keep a longer learned tab list when a later walk only saw a nested
//    group. A walk taken while a weapon is selected only sees the weapon
//    group's ring, and that short list must not replace the full ring.
// Inputs: the text already stored, and the text just walked. Both are
//    canonical. Outputs: the stored tabs when every new tab is already in
//    them and there are fewer new tabs; otherwise the new text. Custom lines
//    always come from the new text, even when it has none, because every save
//    carries the whole custom list: a renamed category is kept and a deleted
//    one stays deleted.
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
	// Every save carries the whole custom list, so the custom lines always come
	// from the incoming text, even when it has none: a deleted category stays deleted.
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

// A weapon class is a child of Weapons. The vanilla category clip only
// ever steps -1, 0, or +1, and that one offset is applied to whichever
// array the game built. PartEntries names the open tab plus the previous
// and next names. When a settled Weapons tab's next is Ballistic, that
// array is the weapon group. The parent list is a different array, and an
// offset computed on it wraps inside the group. Plural-tolerant
// SameCategory is for pills and display grouping. A jump compares the
// full name, so "Habs [Deimos]" and "Habs (Misc)" stay apart.
inline bool IsWeaponChildName(std::string_view name)
{
	return name == "Ballistic" || name == "Energy" || name == "Electromagnetic" || name == "Particle" || name == "Missiles";
}

// Purpose: the 8-name weapon group is not the menu.
// Inputs: category names in walk order. Outputs: true when every name is
//    Weapons, a weapon child, Equipment, or Structural. A cache of only
//    those names must not hide Habs.
// Dependencies: IsWeaponChildName. Does not read a form.
// Author: Moragar. Last modified: 2026-12-06.
inline bool IsWeaponGroupOnly(const std::vector<std::string>& names)
{
	if (names.size() < 2) return false;
	for (const auto& name : names) {
		if (name == "Weapons" || name == "Equipment" || name == "Structural") continue;
		if (IsWeaponChildName(name)) continue;
		return false;
	}
	return true;
}

// One category tile. id is unique (an editor id, or "name:" plus the exact
// label). parent is "Weapons" for a weapon class and empty for a parent tab.
struct CategoryTile {
	std::string id;
	std::string name;
	std::string parent;
};

struct CategoryLevels {
	std::vector<CategoryTile> tiles;
	std::vector<std::string> parent;
	std::vector<std::string> child;
};

// Purpose: parent and child levels from category rows, with no walk.
// Inputs: tiles in data order. id and name are required. A weapon-class
//    name is parented to Weapons even when the caller left parent empty.
//    "Habs [Deimos]" and "Habs (Misc)" stay two tiles. Outputs: every
//    input tile, the main-list names in that order (the weapon classes
//    are on it too, as the game's category list has them in order), and
//    the 8-name group order Weapons, Ballistic, Energy, Electromagnetic, Particle,
//    Missiles, Equipment, Structural.
// Dependencies: IsWeaponChildName. Does not read a form or a file.
// Author: Moragar. Last modified: 2026-12-06.
inline CategoryLevels BuildCategoryLevels(const std::vector<CategoryTile>& rows)
{
	CategoryLevels out;
	bool weapons = false;
	bool anyChild = false;
	for (const auto& row : rows) {
		if (row.id.empty() || row.name.empty()) continue;
		CategoryTile tile = row;
		if (IsWeaponChildName(tile.name)) tile.parent = "Weapons";
		else if (tile.parent == "Weapons") tile.parent.clear();
		out.tiles.push_back(tile);
		if (tile.name == "Weapons") weapons = true;
		if (!tile.parent.empty()) anyChild = true;
		bool seen = false;
		for (const auto& name : out.parent) {
			if (name == tile.name) seen = true;
		}
		if (!seen) out.parent.push_back(tile.name);
	}
	if (weapons || anyChild) {
		static const char* kOrder[] = {"Weapons", "Ballistic", "Energy", "Electromagnetic", "Particle", "Missiles", "Equipment", "Structural"};
		for (const char* name : kOrder) out.child.push_back(name);
	}
	return out;
}

// Purpose: the signed step along one level, by exact name.
// Inputs: the level's names, the open name, the target name. Outputs: the
//    short signed offset, or 0 when either name is absent. 0 is not sent.
//    The first exact match wins, so two different names never share a step.
// Dependencies: none.
// Author: Moragar. Last modified: 2026-12-06.
inline int ExactCategoryOffset(const std::vector<std::string>& ring, std::string_view from, std::string_view to)
{
	const int n = static_cast<int>(ring.size());
	int fromAt = -1;
	int toAt = -1;
	for (int i = 0; i < n; ++i) {
		if (fromAt < 0 && ring[static_cast<std::size_t>(i)] == from) fromAt = i;
		if (toAt < 0 && ring[static_cast<std::size_t>(i)] == to) toAt = i;
	}
	if (fromAt < 0 || toAt < 0 || n == 0) return 0;
	const int fwd = (toAt - fromAt + n) % n;
	if (fwd == 0) return 0;
	return fwd <= n / 2 ? fwd : fwd - n;
}

inline std::string CategoryRingNext(const std::vector<std::string>& ring, std::string_view name)
{
	const int n = static_cast<int>(ring.size());
	for (int i = 0; i < n; ++i) {
		if (ring[static_cast<std::size_t>(i)] == name) return ring[static_cast<std::size_t>((i + 1) % n)];
	}
	return {};
}

// Purpose: true when the open tab has the weapon group's neighbors.
// Inputs: the group order, the open name, and the live next and previous
//    names ("" when unknown). Outputs: true when the name is in the group and
//    each known neighbor is the group's. Weapons, Equipment and Structural are
//    on both arrays; in the group Structural follows Equipment, on the main
//    list it follows another tab.
// Dependencies: none.
// Author: Moragar. Last modified: 2026-12-06.
inline bool StillInWeaponGroup(const std::vector<std::string>& child, std::string_view name, std::string_view next, std::string_view prev)
{
	const int n = static_cast<int>(child.size());
	for (int i = 0; i < n; ++i) {
		if (child[static_cast<std::size_t>(i)] != name) continue;
		const auto& groupNext = child[static_cast<std::size_t>((i + 1) % n)];
		const auto& groupPrev = child[static_cast<std::size_t>((i - 1 + n) % n)];
		return (next.empty() || next == groupNext) && (prev.empty() || prev == groupPrev);
	}
	return false;
}

// Purpose: which array the game is stepping through.
// Inputs: the open name, the next name PartEntries reported, both levels,
//    and the level already observed this open ("" when none). A Weapons
//    next of Ballistic is the child array, because the parent list's next
//    is a different name. When both lists agree on the next, the observed
//    level wins. Otherwise a weapon class stays on the parent list, which
//    is the array that also contains Habs. Weapons, Equipment and Structural
//    are on both arrays, so the previous name decides them first
//    (StillInWeaponGroup).
// Outputs: "child" or "parent".
// Dependencies: CategoryRingNext, IsWeaponChildName.
// Author: Moragar. Last modified: 2026-12-06.
inline std::string ActiveCategoryLevel(std::string_view current, std::string_view next, const std::vector<std::string>& parent,
	const std::vector<std::string>& child, std::string_view session, std::string_view prev = {})
{
	if ((current == "Weapons" || current == "Equipment" || current == "Structural") && (!next.empty() || !prev.empty()))
		return StillInWeaponGroup(child, current, next, prev) ? "child" : "parent";
	const auto childNext = CategoryRingNext(child, current);
	const auto parentNext = CategoryRingNext(parent, current);
	if (!next.empty() && !childNext.empty() && next == childNext && next != parentNext) return "child";
	if (!next.empty() && !parentNext.empty() && next == parentNext && next != childNext) return "parent";
	if (session == "child" || session == "parent") return std::string(session);
	if (!parentNext.empty() && (childNext.empty() || next == parentNext)) {
		if (!IsWeaponChildName(current) || next == parentNext) return "parent";
	}
	if (!childNext.empty() && parentNext.empty()) return "child";
	if (IsWeaponChildName(current)) return "child";
	return "parent";
}

// The scan card in panel-local pixels. y is below the category header, so
// the card stays inside the view. The parts panel's top is 37px from the
// view (HorizonShipBuilder.place), and a negative y is clipped.
struct BannerBox {
	int x = 0;
	int y = 0;
	int w = 0;
	int h = 0;
};

// Purpose: place the scan card inside the view, above the parts list.
// Inputs: the view size, the panel's view position and width, the header's
//    bottom in panel-local pixels, and the wrapped text height. Outputs:
//    the card. y is never negative. The card is pulled up only when it
//    would pass the bottom of the view, and not above the panel.
// Dependencies: none. Does not draw.
// Author: Moragar. Last modified: 2026-12-06.
inline BannerBox ScanBannerBox(int viewW, int viewH, int panelX, int panelTop, int panelW, int headerBottom, int textH)
{
	BannerBox box;
	box.h = textH + 16;
	if (box.h < 32) box.h = 32;
	box.y = headerBottom > 0 ? headerBottom : 0;
	if (panelTop + box.y < 0) box.y = panelTop < 0 ? -panelTop : 0;
	if (viewH > 0 && panelTop + box.y + box.h > viewH) {
		int y = viewH - panelTop - box.h;
		if (y < 0) y = 0;
		box.y = y;
	}
	box.x = 16;
	int room = panelW - 32;
	if (room < 80) room = panelW > 80 ? panelW - 16 : 80;
	box.w = room > 420 ? 420 : room;
	if (panelW > 0 && box.x + box.w > panelW) box.w = panelW - box.x;
	if (viewW > 0 && panelX + box.x + box.w > viewW) {
		int w = viewW - panelX - box.x;
		if (w < 80) w = 80;
		box.w = w;
	}
	return box;
}

// Purpose: whether the scan card is fully inside the view.
// Inputs: the view size, the panel's view position, and the card.
// Outputs: true when the card's edges sit inside the view.
// Dependencies: none.
// Author: Moragar. Last modified: 2026-12-06.
inline bool BannerInsideView(int viewW, int viewH, int panelX, int panelTop, const BannerBox& box)
{
	if (box.y < 0 || box.w <= 0 || box.h <= 0) return false;
	if (panelTop + box.y < 0) return false;
	if (viewH > 0 && panelTop + box.y + box.h > viewH) return false;
	if (panelX + box.x < 0) return false;
	if (viewW > 0 && panelX + box.x + box.w > viewW) return false;
	return true;
}

}  // namespace hsb
