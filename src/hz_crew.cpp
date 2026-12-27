// Crew Phase 1 snapshot for Starfield 1.16.244.
// Destination builder is not called. See CREW Phase 1 live checks.
// Author: Moragar. Last modified: 2026-12-26.

#include "pch.h"
#include "hz_crew.h"

#include <Windows.h>
#include <cstdio>
#include <string>

namespace hzcr
{
	namespace
	{
		// Purpose: created / player-placed refs use the FF load-order prefix.
		bool IsCreatedId(std::uint32_t a_formId) noexcept
		{
			return (a_formId >> 24) == 0xFFu;
		}

		// Purpose: copy a TESFile name without logging it as player identity.
		std::string FileNameOf(RE::TESFile* a_file)
		{
			if (!a_file) return {};
			std::string out;
			for (std::size_t i = 0; i < sizeof(a_file->fileName) && a_file->fileName[i]; ++i)
				out.push_back(a_file->fileName[i]);
			return out;
		}
	}

	std::string IdentityKey(std::uint32_t a_formId)
	{
		if (a_formId == 0) return {};
		if (IsCreatedId(a_formId)) {
			char buf[32]{};
			std::snprintf(buf, sizeof(buf), "FF|%08X", a_formId);
			return buf;
		}
		RE::TESForm* form = nullptr;
		try {
			form = RE::TESForm::LookupByID(a_formId);
		} catch (...) {
			return {};
		}
		if (!form) return {};
		RE::TESFile* file = nullptr;
		try {
			file = form->GetRevertFile();
		} catch (...) {
			file = nullptr;
		}
		const std::string plugin = FileNameOf(file);
		if (plugin.empty()) return {};
		char buf[48]{};
		std::snprintf(buf, sizeof(buf), "%s|%06X", plugin.c_str(), a_formId & 0x00FFFFFFu);
		return buf;
	}

	std::string BuildSnapshot()
	{
		// Fail-safe: destinations, slot costs, follower flags, and numeric skill
		// bonuses stay omitted until a later live cross-check proves them.
		std::string out = "#crew1\n";
		out += "safeDest\t0\n";
		out += "slotCost\tpayload\n";
		out += "follower\t0\n";
		out += "bonus\trank\n";
		out += "idRule\tplugin|local or FF|id; never name; per character and universe\n";
		return out;
	}
}
