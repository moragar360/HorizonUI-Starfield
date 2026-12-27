#pragma once

// Purpose: the saved part list. The game builds a category's parts only when that
//    category is opened, so Horizon keeps every list it has been shown: one block per
//    game tab, one line per part. The list and Find read it, so a category opens with
//    no game call. This header only parses and writes text. It does not open a file
//    and does not read a game form; the plugin checks each row against the loaded
//    forms on its job tick, a few hundred rows per tick, before the movie sees it.
// Inputs: the file text, or one tab sent by the movie.
// Outputs: a table keyed by tab, and the file or reply text.
// Dependencies: none. Author: Moragar. Last modified: 2026-12-07.

#include <cstddef>
#include <cstdint>
#include <cstdlib>
#include <string>
#include <string_view>
#include <unordered_map>
#include <unordered_set>
#include <utility>
#include <vector>

namespace hsb {

// The whole file. The writer leaves out the least recently shown tabs to stay under it;
// a larger file, or one without its end line, is not read and is rebuilt from new lists.
inline constexpr std::size_t kPartCacheTextCap = 4 * 1024 * 1024;
inline constexpr std::size_t kPartCacheTabs = 256;
inline constexpr std::size_t kPartCacheRowsPerTab = 2048;
// Bytes per text field (a tab name, a part name, a plugin file name).
inline constexpr std::size_t kPartCacheFieldBytes = 192;
inline constexpr std::string_view kPartCacheHeader = "HSBPARTS 1";
// Rows checked against the loaded game per job tick, so no one tick or click pays for all.
inline constexpr std::size_t kPartChecksPerTick = 256;

struct CachedPart
{
	std::uint32_t formId = 0;
	std::string plugin;
	std::string name;
	std::string stat1;
	int variants = 0;
	bool disabled = false;
};

struct CachedTab
{
	std::string tab;
	std::string stat;
	std::vector<CachedPart> parts;
};

struct PartCache
{
	// Least recently shown first: a tab the game shows with changed rows moves to the
	// end, and the size caps leave out tabs from the front.
	std::vector<CachedTab> tabs;
};

// Where the job tick's row check stopped. It restarts when the table is reordered.
struct PartCheckCursor
{
	std::size_t tab = 0;
	std::size_t row = 0;
};

// Purpose: one field with tabs, line breaks and other control bytes dropped, cut on a
//    UTF-8 boundary. Inputs: any text. Outputs: the clean text. Dependencies: none.
inline std::string CleanPartField(std::string_view text)
{
	std::string out;
	out.reserve(text.size() < kPartCacheFieldBytes ? text.size() : kPartCacheFieldBytes);
	for (std::size_t i = 0; i < text.size(); ++i) {
		const unsigned char ch = static_cast<unsigned char>(text[i]);
		if (ch < 0x20 || ch == 0x7F) continue;
		out.push_back(static_cast<char>(ch));
	}
	if (out.size() > kPartCacheFieldBytes) {
		std::size_t cut = kPartCacheFieldBytes;
		// Back up to the first byte of a UTF-8 sequence.
		while (cut > 0 && (static_cast<unsigned char>(out[cut]) & 0xC0) == 0x80) --cut;
		out.resize(cut);
	}
	return out;
}

// Purpose: a decimal form id. Inputs: text. Outputs: the id, or 0 when it is not a
//    plain number in range. Dependencies: none.
inline std::uint32_t ParsePartFormId(std::string_view text)
{
	if (text.empty() || text.size() > 10) return 0;
	std::uint64_t value = 0;
	for (char ch : text) {
		if (ch < '0' || ch > '9') return 0;
		value = value * 10 + static_cast<std::uint64_t>(ch - '0');
	}
	if (value == 0 || value > 0xFFFFFFFFull) return 0;
	return static_cast<std::uint32_t>(value);
}

// Purpose: a stat value as the movie sent it: a number, or empty.
// Inputs: text. Outputs: the text when it is a plain number, else "".
inline std::string CleanPartStat(std::string_view text)
{
	if (text.empty() || text.size() > 24) return {};
	bool digit = false;
	for (std::size_t i = 0; i < text.size(); ++i) {
		const char ch = text[i];
		if (ch >= '0' && ch <= '9') { digit = true; continue; }
		if (ch == '.' || ((ch == '-' || ch == '+') && i == 0) || ch == 'e' || ch == 'E') continue;
		return {};
	}
	return digit ? std::string(text) : std::string();
}

inline std::vector<std::string_view> SplitPartLine(std::string_view line)
{
	std::vector<std::string_view> out;
	std::size_t start = 0;
	while (true) {
		const auto tab = line.find('\t', start);
		if (tab == std::string_view::npos) {
			out.push_back(line.substr(start));
			break;
		}
		out.push_back(line.substr(start, tab - start));
		start = tab + 1;
		if (out.size() > 16) break;
	}
	return out;
}

inline int ClampVariants(std::string_view text)
{
	if (text.empty() || text.size() > 4) return 0;
	int value = 0;
	for (char ch : text) {
		if (ch < '0' || ch > '9') return 0;
		value = value * 10 + (ch - '0');
	}
	return value;
}

// Purpose: find or add a tab block. Inputs: the table and a clean tab name.
// Outputs: the block. At the tab cap the least recently shown tab is left out first.
inline CachedTab* PartCacheTab(PartCache& cache, const std::string& tab)
{
	for (auto& block : cache.tabs) {
		if (block.tab == tab) return &block;
	}
	if (cache.tabs.size() >= kPartCacheTabs) cache.tabs.erase(cache.tabs.begin());
	cache.tabs.push_back(CachedTab{ tab, {}, {} });
	return &cache.tabs.back();
}

// Purpose: one tab's lines, as the file writes them. Inputs: the block.
// Outputs: "T" and "P" lines, or "" for an empty tab. Dependencies: none.
inline std::string PartCacheBlockText(const CachedTab& block)
{
	if (block.parts.empty()) return {};
	std::string out = "T\t" + block.tab + "\t" + block.stat + "\n";
	for (const auto& part : block.parts) {
		out += "P\t" + std::to_string(part.formId) + "\t" + part.plugin + "\t" + part.name + "\t" + part.stat1 + "\t" + std::to_string(part.variants) + "\t" + (part.disabled ? "1" : "0") + "\n";
	}
	return out;
}

// Purpose: read the saved file. Lines: the header, then "T<tab>tab<tab>stat" opens a
//    block, "P<tab>id<tab>plugin<tab>name<tab>stat1<tab>variants<tab>disabled" adds a
//    part to it, and "E<tab>count" closes the file with its tab count. A bad line is
//    skipped. A missing header, a missing or wrong end line (a cut file), or an
//    oversized text reads as empty, so the file is rebuilt from new lists. A form id
//    is kept once per tab; a row with no plugin name is skipped, since it cannot be
//    checked against the load order.
// Inputs: the file text. Outputs: the table. Dependencies: none.
inline PartCache ParsePartCacheText(std::string_view text)
{
	PartCache cache;
	if (text.size() > kPartCacheTextCap) return cache;
	std::size_t pos = 0;
	bool header = false;
	bool ended = false;
	std::size_t blocks = 0;
	CachedTab* block = nullptr;
	std::unordered_set<std::uint32_t> ids;
	while (pos < text.size()) {
		auto end = text.find('\n', pos);
		if (end == std::string_view::npos) end = text.size();
		std::string_view line = text.substr(pos, end - pos);
		pos = end + 1;
		if (!line.empty() && line.back() == '\r') line.remove_suffix(1);
		if (!header) {
			if (line != kPartCacheHeader) return cache;
			header = true;
			continue;
		}
		if (ended) {
			if (!line.empty()) return PartCache{};
			continue;
		}
		const auto bits = SplitPartLine(line);
		if (bits.size() == 2 && bits[0] == "E") {
			if (ParsePartFormId(bits[1]) != blocks && !(blocks == 0 && bits[1] == "0")) return PartCache{};
			ended = true;
			continue;
		}
		if (bits.size() >= 2 && bits[0] == "T") {
			++blocks;
			const std::string tab = CleanPartField(bits[1]);
			block = tab.empty() ? nullptr : PartCacheTab(cache, tab);
			if (block) {
				block->stat = bits.size() >= 3 ? CleanPartField(bits[2]) : std::string();
				ids.clear();
				for (const auto& part : block->parts) ids.insert(part.formId);
			}
			continue;
		}
		if (bits.size() >= 4 && bits[0] == "P" && block) {
			if (block->parts.size() >= kPartCacheRowsPerTab) continue;
			CachedPart part;
			part.formId = ParsePartFormId(bits[1]);
			part.plugin = CleanPartField(bits[2]);
			part.name = CleanPartField(bits[3]);
			if (part.formId == 0 || part.plugin.empty() || part.name.empty() || ids.count(part.formId)) continue;
			part.stat1 = bits.size() >= 5 ? CleanPartStat(bits[4]) : std::string();
			part.variants = bits.size() >= 6 ? ClampVariants(bits[5]) : 0;
			part.disabled = bits.size() >= 7 && bits[6] == "1";
			ids.insert(part.formId);
			block->parts.push_back(std::move(part));
		}
	}
	if (!ended) return PartCache{};
	return cache;
}

// Purpose: how many tabs, from the front (least recently shown), must be left out so
//    the file fits the cap. Whole tabs only; a tab is never cut. Inputs: the table and
//    the cap. Outputs: the count. Dependencies: PartCacheBlockText.
inline std::size_t PartCacheOverCap(const PartCache& cache, std::size_t cap = kPartCacheTextCap)
{
	std::vector<std::size_t> sizes;
	sizes.reserve(cache.tabs.size());
	std::size_t body = 0;
	for (const auto& block : cache.tabs) {
		const std::size_t n = PartCacheBlockText(block).size();
		sizes.push_back(n);
		body += n;
	}
	// The header line, and the end line with up to ten digits.
	const std::size_t frame = kPartCacheHeader.size() + 1 + 13;
	std::size_t skip = 0;
	while (skip < sizes.size() && frame + body > cap) {
		body -= sizes[skip];
		++skip;
	}
	return skip;
}

// Purpose: leave out the least recently shown tabs until the file fits the cap, so the
//    table in memory matches what the next visit reads. Inputs: the table and the cap.
// Outputs: the number of tabs left out. Dependencies: PartCacheOverCap.
inline std::size_t FitPartCache(PartCache& cache, std::size_t cap = kPartCacheTextCap)
{
	const std::size_t skip = PartCacheOverCap(cache, cap);
	if (skip > 0) cache.tabs.erase(cache.tabs.begin(), cache.tabs.begin() + static_cast<std::ptrdiff_t>(skip));
	return skip;
}

// Purpose: the file text for the table. Inputs: the table and the cap. Outputs: the
//    header, one line per tab and part, and the end line with the tab count. An empty
//    tab is left out. When the table is over the cap, whole tabs are left out from the
//    least recently shown, never part of a tab. Dependencies: PartCacheOverCap.
inline std::string WritePartCacheText(const PartCache& cache, std::size_t cap = kPartCacheTextCap)
{
	const std::size_t skip = PartCacheOverCap(cache, cap);
	std::string out(kPartCacheHeader);
	out.push_back('\n');
	std::size_t blocks = 0;
	for (std::size_t i = skip; i < cache.tabs.size(); ++i) {
		const std::string text = PartCacheBlockText(cache.tabs[i]);
		if (text.empty()) continue;
		out += text;
		++blocks;
	}
	out += "E\t" + std::to_string(blocks) + "\n";
	return out;
}

// One tab the movie sent: its first line names the tab and stat, then one part per line.
struct PartSave
{
	bool ok = false;
	CachedTab block;
};

// Purpose: parse one tab from the movie. First line "T<tab>tab<tab>stat"; then
//    "id<tab>name<tab>stat1<tab>variants<tab>disabled". The plugin name is not sent; the
//    plugin fills it from the form. Inputs: the text. Outputs: ok and the rows; a bad
//    part line is skipped, a bad first line fails the whole call.
inline PartSave ParsePartSaveText(std::string_view text)
{
	PartSave save;
	if (text.empty() || text.size() > kPartCacheTextCap) return save;
	std::size_t pos = 0;
	bool first = true;
	std::unordered_set<std::uint32_t> ids;
	while (pos < text.size()) {
		auto end = text.find('\n', pos);
		if (end == std::string_view::npos) end = text.size();
		std::string_view line = text.substr(pos, end - pos);
		pos = end + 1;
		if (!line.empty() && line.back() == '\r') line.remove_suffix(1);
		const auto bits = SplitPartLine(line);
		if (first) {
			first = false;
			if (bits.size() < 2 || bits[0] != "T") return save;
			save.block.tab = CleanPartField(bits[1]);
			if (save.block.tab.empty()) return save;
			save.block.stat = bits.size() >= 3 ? CleanPartField(bits[2]) : std::string();
			continue;
		}
		if (bits.size() < 2 || save.block.parts.size() >= kPartCacheRowsPerTab) continue;
		CachedPart part;
		part.formId = ParsePartFormId(bits[0]);
		part.name = CleanPartField(bits[1]);
		if (part.formId == 0 || part.name.empty() || ids.count(part.formId)) continue;
		part.stat1 = bits.size() >= 3 ? CleanPartStat(bits[2]) : std::string();
		part.variants = bits.size() >= 4 ? ClampVariants(bits[3]) : 0;
		part.disabled = bits.size() >= 5 && bits[4] == "1";
		ids.insert(part.formId);
		save.block.parts.push_back(std::move(part));
	}
	save.ok = !first;
	return save;
}

// Purpose: put one tab into the table. The rows replace that tab's rows; the movie has
//    already merged them with what it was given, so a part that only shows for another
//    selection is kept by the movie, not here. A changed tab moves to the end, as the
//    most recently shown. Inputs: the table and a parsed tab.
// Outputs: true when the table changed. Dependencies: PartCacheTab.
inline bool StorePartTab(PartCache& cache, CachedTab block)
{
	CachedTab* slot = PartCacheTab(cache, block.tab);
	if (!slot) return false;
	bool same = slot->stat == block.stat && slot->parts.size() == block.parts.size();
	for (std::size_t i = 0; same && i < block.parts.size(); ++i) {
		const auto& a = slot->parts[i];
		const auto& b = block.parts[i];
		same = a.formId == b.formId && a.plugin == b.plugin && a.name == b.name && a.stat1 == b.stat1 && a.variants == b.variants && a.disabled == b.disabled;
	}
	if (same) return false;
	slot->stat = std::move(block.stat);
	slot->parts = std::move(block.parts);
	const auto at = static_cast<std::size_t>(slot - cache.tabs.data());
	if (at + 1 < cache.tabs.size()) {
		CachedTab moved = std::move(cache.tabs[at]);
		cache.tabs.erase(cache.tabs.begin() + static_cast<std::ptrdiff_t>(at));
		cache.tabs.push_back(std::move(moved));
	}
	return true;
}

// Purpose: check up to budget saved rows from the cursor against the loaded game. A row
//    with no plugin name, a form that is gone, or a form that now comes from another
//    plugin is dropped and counted. Inputs: the table, the cursor, the row budget, and
//    check(formId, plugin), true when the row still holds. Outputs: true when the
//    cursor reached the end of the table. Dependencies: none.
template <class Check>
inline bool CheckPartRows(PartCache& cache, PartCheckCursor& at, std::size_t budget, Check check, int& dropped)
{
	while (budget > 0 && at.tab < cache.tabs.size()) {
		auto& parts = cache.tabs[at.tab].parts;
		if (at.row >= parts.size()) {
			++at.tab;
			at.row = 0;
			continue;
		}
		--budget;
		const CachedPart& part = parts[at.row];
		if (!part.plugin.empty() && check(part.formId, part.plugin)) {
			++at.row;
			continue;
		}
		parts.erase(parts.begin() + static_cast<std::ptrdiff_t>(at.row));
		++dropped;
	}
	return at.tab >= cache.tabs.size();
}

// Purpose: the reply for the movie from rows already checked. No form is read here.
// Inputs: the table. Outputs: "T<tab>tab<tab>stat" and
//    "id<tab>name<tab>stat1<tab>variants<tab>disabled" lines. Dependencies: none.
inline std::string PartCacheReplyText(const PartCache& cache)
{
	std::string out;
	for (const auto& block : cache.tabs) {
		if (block.parts.empty()) continue;
		out += "T\t" + block.tab + "\t" + block.stat + "\n";
		for (const auto& part : block.parts) {
			out += std::to_string(part.formId) + "\t" + part.name + "\t" + part.stat1 + "\t" + std::to_string(part.variants) + "\t" + (part.disabled ? "1" : "0") + "\n";
		}
	}
	return out;
}

// Purpose: the reply for the movie, with every row checked against the loaded game.
//    A row whose form is gone, or now comes from another plugin, is left out and
//    counted, so a load-order change shows as a smaller list, not a wrong part.
// Inputs: the table; check(formId, plugin) returns true when the row still holds.
// Outputs: "T<tab>tab<tab>stat" and "id<tab>name<tab>stat1<tab>variants<tab>disabled"
//    lines; dropped is the number of rows left out. Dependencies: none.
//    The plugin runs the check in slices on its job tick (CheckPartRows); this whole
//    pass is kept for the tests.
template <class Check>
inline std::string PartCacheReply(PartCache& cache, Check check, int& dropped)
{
	dropped = 0;
	PartCheckCursor at;
	CheckPartRows(cache, at, static_cast<std::size_t>(-1), check, dropped);
	return PartCacheReplyText(cache);
}

}  // namespace hsb
