#pragma once

// Purpose: names for the ship builder's read-only module index.
// The plugin walks the game's forms once per visit (see probe.cpp) and calls
// these rules. Nothing here reads or writes a form.
//
// Manufacturer is not a field on the part row the menu sends, and a raw form
// lookup only exposes an editor id and a type. Vanilla identifies a maker in
// two places this table follows:
//   - the selected card's logo frame, ShipModuleManufacturer plus a token
//   - the editor id, SMS_<type>_<maker>_... or a mod's _Mfr_<token>
// Category labels come from the same editor ids. Category_ShipMod_* is the
// vanilla keyword. A trailing maker token, or _Mfr_<token>, is the Ship
// Builder Categories pattern. An unknown maker token is kept whole so
// HopeTech is not split into two words.
// Author: Moragar. Last modified: 2026-12-05.

#include <cctype>
#include <cstdint>
#include <initializer_list>
#include <string>
#include <string_view>
#include <vector>

namespace hsb {

inline constexpr const char* kRecipeListEditorId = "ShipModuleRecipeCategories";
inline constexpr const char* kWorkbenchEditorId = "WorkbenchShipBuildingKeyword";
// Published id of ShipModuleRecipeCategories. The form-type arrays are empty on
// 1.16.244, so an editor-id scan misses the list. LookupByID still returns it,
// including another mod's override of the same record.
inline constexpr std::uint32_t kRecipeListFormId = 0x002C2E94;
// A shared category plugin can put about 300 keywords on that list. 256 dropped the tail.
inline constexpr std::size_t kIndexCatCap = 512;
// Parts past this cap are omitted. The plugin logs partsCap=1 when that happens.
inline constexpr std::size_t kIndexPartCap = 4096;

struct MakerName
{
	std::string_view key;
	std::string_view display;
};

struct TypeName
{
	std::string_view key;
	std::string_view display;
};

struct IndexCategory
{
	std::uint32_t formId = 0;
	std::string editorId;
	std::string name;
	int count = 0;
};

struct IndexPart
{
	std::uint32_t formId = 0;
	std::string maker;
	std::uint32_t categoryFormId = 0;
	// Reactor class letter from the ShipModuleClass keyword, or 0 when that
	// keyword is absent. 0 is not "no class": the movie leaves the part unchecked.
	char cls = 0;
};

// Purpose: the class letter named by one keyword editor id.
// Inputs: a keyword editor id read through the keyword component. Outputs: A, B,
//    C or M for ShipModuleClassA/B/C/M, otherwise 0. No other editor id is a class.
// Dependencies: none. Read only.
// Author: Moragar. Last modified: 2026-12-28.
inline char ClassLetter(std::string_view editor)
{
	if (editor == "ShipModuleClassA") return 'A';
	if (editor == "ShipModuleClassB") return 'B';
	if (editor == "ShipModuleClassC") return 'C';
	if (editor == "ShipModuleClassM") return 'M';
	return 0;
}

// Logo-frame tokens and the short tokens used in SMS_ editor ids.
// Display text matches the card, so an indexed part and a previewed part group together.
inline constexpr MakerName kMakers[] = {
	{ "AmunDunn", "Amun Dunn" },
	{ "Ballistic", "Ballistic Solutions" },
	{ "DeepCore", "Deep Core" },
	{ "Deimos", "Deimos" },
	{ "Dogstar", "Dogstar" },
	{ "HopeTech", "HopeTech" },
	{ "Hopetech", "HopeTech" },
	{ "HorizonDefense", "Horizon Defense" },
	{ "LightScythe", "Light Scythe" },
	{ "Nautilus", "Nautilus" },
	{ "Nova", "Nova Galactic" },
	{ "NovaGalactic", "Nova Galactic" },
	{ "Panoptes", "Panoptes" },
	{ "Protectorate", "Protectorate Systems" },
	{ "Reladyne", "Reladyne" },
	{ "Sextant", "Sextant" },
	{ "Shinigami", "Shinigami" },
	{ "Slayton", "Slayton Aerospace" },
	{ "Starborn", "Starborn" },
	{ "Stroud", "Stroud-Eklund" },
	{ "StroudEklund", "Stroud-Eklund" },
	{ "Taiyo", "Taiyo Astroneering" },
	{ "Trident", "Trident" },
	{ "Xiang", "Xiang" },
};

// Last token of a Category_ShipMod_* keyword, and the name the menu shows.
inline constexpr TypeName kTypes[] = {
	{ "Bay", "Bays" },
	{ "Cargo", "Cargo" },
	{ "Cockpit", "Cockpits" },
	{ "Docker", "Dockers" },
	{ "Engine", "Engines" },
	{ "Equipment", "Equipment" },
	{ "FuelTank", "Fuel Tanks" },
	{ "Gear", "Landing Gear" },
	{ "LandingGear", "Landing Gear" },
	{ "GravDrive", "Grav Drives" },
	{ "Hab", "Habs" },
	{ "NoPlayer", "Not Player Facing Misc" },
	{ "NonModular", "Non Modular Ships" },
	{ "Reactor", "Reactors" },
	{ "Shield", "Shields" },
	{ "Shields", "Shields" },
	{ "Structure", "Structural" },
	{ "Thruster", "Thrusters" },
	{ "Weapon", "Weapons" },
	{ "Weapons", "Weapons" },
};

inline bool EqFold(std::string_view a, std::string_view b)
{
	if (a.size() != b.size()) return false;
	for (std::size_t i = 0; i < a.size(); ++i) {
		const auto ca = static_cast<unsigned char>(a[i]);
		const auto cb = static_cast<unsigned char>(b[i]);
		if (std::tolower(ca) != std::tolower(cb)) return false;
	}
	return true;
}

inline std::string_view AfterMark(std::string_view text, std::string_view mark)
{
	const auto at = text.find(mark);
	if (at == std::string_view::npos) return {};
	auto rest = text.substr(at + mark.size());
	const auto cut = rest.find('_');
	if (cut != std::string_view::npos) rest = rest.substr(0, cut);
	return rest;
}

inline std::string KnownMaker(std::string_view token)
{
	if (token.empty()) return {};
	for (const auto& row : kMakers) {
		if (EqFold(row.key, token)) return std::string(row.display);
	}
	return {};
}

inline bool KnownType(std::string_view token)
{
	for (const auto& row : kTypes) {
		if (EqFold(row.key, token)) return true;
	}
	return false;
}

inline std::string SplitCapitals(std::string_view text)
{
	std::string out;
	out.reserve(text.size() + 4);
	for (std::size_t i = 0; i < text.size(); ++i) {
		const auto c = static_cast<unsigned char>(text[i]);
		if (i > 0 && std::isupper(c) && std::islower(static_cast<unsigned char>(text[i - 1]))) out.push_back(' ');
		out.push_back(static_cast<char>(c));
	}
	return out;
}

inline std::string TypeDisplay(std::string_view token)
{
	for (const auto& row : kTypes) {
		if (EqFold(row.key, token)) return std::string(row.display);
	}
	if (token.empty()) return {};
	return SplitCapitals(token);
}

// A known token uses the card's display name. Anything after _Mfr_ or a logo
// prefix that we do not know is returned unchanged.
inline std::string MakerToken(std::string_view token, bool unknownWhole)
{
	if (token.empty()) return {};
	if (auto known = KnownMaker(token); !known.empty()) return known;
	return unknownWhole ? std::string(token) : std::string();
}

// Purpose: manufacturer display name from one editor id.
// Inputs: a form editor id (module, recipe, or category keyword). Empty when
//    the id carries no maker token.
// Outputs: the display name, or empty.
inline std::string MakerOf(std::string_view editor)
{
	if (editor.empty()) return {};
	if (const auto marked = AfterMark(editor, "_Mfr_"); !marked.empty()) return MakerToken(marked, true);
	if (const auto logo = AfterMark(editor, "ShipModuleManufacturer"); !logo.empty()) return MakerToken(logo, true);
	std::size_t i = 0;
	while (i < editor.size()) {
		const auto j = editor.find('_', i);
		const auto token = editor.substr(i, j == std::string_view::npos ? std::string_view::npos : j - i);
		if (auto known = KnownMaker(token); !known.empty()) return known;
		if (j == std::string_view::npos) break;
		i = j + 1;
	}
	return {};
}

// First editor id that names a maker wins. Pass the created object, then the
// recipe, then the category keyword.
inline std::string MakerFromEditors(std::initializer_list<std::string_view> editors)
{
	for (const auto editor : editors) {
		auto maker = MakerOf(editor);
		if (!maker.empty()) return maker;
	}
	return {};
}

// A weapon class is its own tab ("Ballistic", "Energy"), not "Weapons (Laser)".
inline std::string WeaponClassLabel(std::string_view token)
{
	if (EqFold(token, "Ballistic")) return "Ballistic";
	if (EqFold(token, "Laser")) return "Energy";
	if (EqFold(token, "EM")) return "Electromagnetic";
	if (EqFold(token, "Particle")) return "Particle";
	if (EqFold(token, "Missile")) return "Missiles";
	return {};
}

// Purpose: the category name reconstructed from a keyword editor id.
// Inputs: Category_ShipMod_*, or a mod keyword with _Typ_ and _Mfr_ tokens.
// Outputs: the menu-style name ("Bays", "Habs [Deimos]", "Fuel Tanks (Booster)",
//    "Ballistic"). Empty when the id is empty.
inline std::string CategoryLabel(std::string_view editor)
{
	if (editor.empty()) return {};
	const auto shipMod = editor.find("ShipMod_");
	if (shipMod != std::string_view::npos) {
		std::vector<std::string_view> tokens;
		auto rest = editor.substr(shipMod + 8);
		std::size_t i = 0;
		while (i < rest.size()) {
			const auto j = rest.find('_', i);
			tokens.push_back(rest.substr(i, j == std::string_view::npos ? std::string_view::npos : j - i));
			if (j == std::string_view::npos) break;
			i = j + 1;
		}
		std::string typeTok;
		std::string subTok;
		std::string maker;
		for (std::size_t t = 0; t < tokens.size(); ++t) {
			if (EqFold(tokens[t], "Typ") && t + 1 < tokens.size()) {
				subTok = std::string(tokens[++t]);
				continue;
			}
			if (EqFold(tokens[t], "Mfr") && t + 1 < tokens.size()) {
				maker = MakerToken(tokens[++t], true);
				continue;
			}
			if (typeTok.empty()) typeTok = std::string(tokens[t]);
			else if (maker.empty()) {
				if (auto known = KnownMaker(tokens[t]); !known.empty()) maker = std::move(known);
			}
		}
		const auto weapon = EqFold(typeTok, "Weapon") ? WeaponClassLabel(subTok) : std::string();
		if (!weapon.empty()) return maker.empty() ? weapon : weapon + " [" + maker + "]";
		auto name = TypeDisplay(typeTok);
		// The menu and the shared category keywords both name Typ_Shell as "Habs (Shells)".
		if (EqFold(subTok, "Shell")) subTok = "Shells";
		if (!subTok.empty() && weapon.empty()) name += " (" + SplitCapitals(subTok) + ")";
		if (!maker.empty()) {
			if (name.empty()) return maker;
			name += " [" + maker + "]";
		}
		if (!name.empty()) return name;
	}
	const auto marked = editor.find("_Mfr_");
	if (marked != std::string_view::npos) {
		const auto maker = MakerToken(AfterMark(editor, "_Mfr_"), true);
		const auto prefix = editor.substr(0, marked);
		const auto us = prefix.rfind('_');
		const auto typeTok = us == std::string_view::npos ? prefix : prefix.substr(us + 1);
		const auto type = TypeDisplay(typeTok);
		if (type.empty()) return maker;
		if (maker.empty()) return type;
		return type + " [" + maker + "]";
	}
	std::vector<std::string_view> tokens;
	std::size_t i = 0;
	while (i < editor.size()) {
		const auto j = editor.find('_', i);
		tokens.push_back(editor.substr(i, j == std::string_view::npos ? std::string_view::npos : j - i));
		if (j == std::string_view::npos) break;
		i = j + 1;
	}
	if (tokens.empty()) return {};
	if (tokens.size() >= 2 && KnownType(tokens[tokens.size() - 2])) {
		if (auto maker = KnownMaker(tokens.back()); !maker.empty())
			return TypeDisplay(tokens[tokens.size() - 2]) + " [" + maker + "]";
	}
	return TypeDisplay(tokens.back());
}

// Purpose: whether one recipe-list keyword is a tile in the category grid.
// The ship builder menu does not tab every keyword on ShipModuleRecipeCategories.
// A module is filed under the first recipe-filter keyword (the shared category
// keywords' own how-to). The menu's own carousel, read by stepping ChangeModuleCategory once
// around, stopped at 28 names and never showed a station piece, "Not Player
// Facing", "Non Modular", or a "Base [Maker]" split. The unfiltered read of the
// same list logged cats=336 and the grid drew 338, because those keywords are
// on the list so another mod can use them. This build's constructible array is
// empty, so a recipe count cannot be the filter. The rule is the menu's:
// a ship-module keyword, not a station or outpost keyword, not a not-player
// or non-modular keyword, and not a manufacturer split. A "Base [Maker]" label
// is the maker, and the base keyword is the tile. Duplicate labels collapse
// in the caller.
// Inputs: a keyword editor id. Outputs: true when the grid should show it.
// Dependencies: CategoryLabel. Does not read a form.
inline bool ShowOnGrid(std::string_view editor)
{
	if (editor.empty()) return false;
	if (editor.find("StnMod_") != std::string_view::npos) return false;
	if (editor.find("NoPlayer") != std::string_view::npos) return false;
	if (editor.find("NonModular") != std::string_view::npos) return false;
	if (editor.find("Outpost") != std::string_view::npos) return false;
	if (editor.find("Vehicle") != std::string_view::npos) return false;
	if (editor.find("_Mfr_") != std::string_view::npos) return false;
	const auto name = CategoryLabel(editor);
	if (name.empty() || name.find(" [") != std::string::npos) return false;
	if (EqFold(name, "Pipe") || EqFold(name, "Sign") || EqFold(name, "Struct") || EqFold(name, "Truss") ||
		EqFold(name, "Wall") || EqFold(name, "Outpost") || EqFold(name, "Vehicle"))
		return false;
	if (name.size() >= 11 && EqFold(name.substr(0, 11), "Not Player ")) return false;
	if (name.size() >= 12 && EqFold(name.substr(0, 12), "Non Modular ")) return false;
	if (name.size() >= 8 && EqFold(name.substr(0, 8), "Station ")) return false;
	return true;
}

inline std::string SanitizeIndex(std::string_view text)
{
	std::string out;
	const std::size_t cap = text.size() < 96 ? text.size() : 96;
	out.reserve(cap);
	for (std::size_t i = 0; i < text.size() && out.size() < 96; ++i) {
		const auto c = static_cast<unsigned char>(text[i]);
		out.push_back(c == '\t' || c == '\n' || c == '\r' ? ' ' : static_cast<char>(c));
	}
	return out;
}

// One cached payload. C rows are categories in menu order. P rows map a form
// id (decimal, matching the movie's String(uFormID)) to a maker.
inline std::string FormatIndex(const std::vector<IndexCategory>& cats, const std::vector<IndexPart>& parts)
{
	std::string out;
	out.reserve((cats.size() + parts.size()) * 48);
	std::uint32_t index = 0;
	for (const auto& cat : cats) {
		if (index >= kIndexCatCap) break;
		if (cat.editorId.empty() || cat.name.empty()) continue;
		out += "C\t";
		out += std::to_string(index);
		out += '\t';
		out += std::to_string(cat.formId);
		out += '\t';
		out += SanitizeIndex(cat.editorId);
		out += '\t';
		out += SanitizeIndex(cat.name);
		out += '\t';
		out += std::to_string(cat.count);
		out += '\n';
		++index;
	}
	std::size_t n = 0;
	for (const auto& part : parts) {
		if (n >= kIndexPartCap) break;
		if (part.formId == 0 || part.maker.empty()) continue;
		out += "P\t";
		out += std::to_string(part.formId);
		out += '\t';
		out += SanitizeIndex(part.maker);
		out += '\t';
		out += std::to_string(part.categoryFormId);
		// A fifth field is the class letter. It is omitted when the keyword read
		// found none, so an older reader that stops at the category still works
		// and a missing letter stays unchecked rather than "no class".
		if (part.cls == 'A' || part.cls == 'B' || part.cls == 'C' || part.cls == 'M') {
			out += '\t';
			out += part.cls;
		}
		out += '\n';
		++n;
	}
	return out;
}

}
