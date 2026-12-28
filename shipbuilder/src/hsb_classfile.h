#pragma once

// Purpose: read reactor class letters from ship-module records in a plugin file.
//    On 1.16.244 the runtime keyword component lookup returns nothing for a
//    generic base form, so the Class column cannot wait on that read. The
//    plugin file still stores BGSKeywordForm_Component / KWDA. Starfield.esm
//    keyword ids 0x0026FE57/56/55/54 are ShipModuleClassA/B/C/M. Mods reference
//    those same records, so one file read covers vanilla and modded parts.
// Inputs: a plugin path and the plugin's own file name.
// Outputs: one hit per GBFM record. letter is A, B, C, M, or 0 when the record
//    has no single class keyword. A later plugin's hit replaces an earlier one.
// Dependencies: puff (zlib/deflate). Read only. Called once, not per frame.
// Author: Moragar. Last modified: 2026-12-28.

extern "C" {
#include "puff.h"
}

#include <cstdint>
#include <cstring>
#include <fstream>
#include <string>
#include <vector>

namespace hsb
{
	struct ClassFileHit
	{
		std::string owner;
		std::uint32_t localId = 0;
		char letter = 0;
	};

	inline bool ClassFileNameOk(const char* name)
	{
		if (!name || !name[0]) return false;
		for (const char* p = name; *p; ++p) {
			if (*p == '\\' || *p == '/' || *p == ':') return false;
		}
		return true;
	}

	inline bool ClassSameName(const std::string& left, const char* right)
	{
		if (!right) return false;
		std::size_t i = 0;
		for (; i < left.size() && right[i]; ++i) {
			char a = left[i];
			char b = right[i];
			if (a >= 'A' && a <= 'Z') a = static_cast<char>(a - 'A' + 'a');
			if (b >= 'A' && b <= 'Z') b = static_cast<char>(b - 'A' + 'a');
			if (a != b) return false;
		}
		return i == left.size() && right[i] == '\0';
	}

	inline char ClassLetterFromLocal(std::uint32_t localId)
	{
		if (localId == 0x0026FE57) return 'A';
		if (localId == 0x0026FE56) return 'B';
		if (localId == 0x0026FE55) return 'C';
		if (localId == 0x0026FE54) return 'M';
		return 0;
	}

	// Bethesda compressed records are a zlib stream after the unpacked size.
	// puff inflates the raw deflate payload. A preset dictionary is refused.
	inline bool InflateRecord(const std::string& packed, std::uint32_t rawSize, std::string& out)
	{
		if (packed.size() < 6 || rawSize == 0 || rawSize > 1u << 20) return false;
		const auto cmf = static_cast<unsigned char>(packed[0]);
		const auto flg = static_cast<unsigned char>(packed[1]);
		if ((cmf & 0x0F) != 8 || (flg & 0x20) != 0) return false;
		out.assign(rawSize, '\0');
		unsigned long destLen = rawSize;
		unsigned long srcLen = static_cast<unsigned long>(packed.size() - 2);
		const int err = puff(reinterpret_cast<unsigned char*>(out.data()), &destLen,
			reinterpret_cast<const unsigned char*>(packed.data() + 2), &srcLen);
		if (err != 0 || destLen != rawSize) {
			out.clear();
			return false;
		}
		return true;
	}

	inline bool ReadExact(std::ifstream& in, char* dest, std::streamsize n)
	{
		in.read(dest, n);
		return in.good() || (in.eof() && in.gcount() == n);
	}

	// Purpose: owner plugin and 24-bit local id for one form id stored in a plugin.
	// Inputs: the plugin's master list, the plugin name, and the stored form id.
	// Outputs: false when the index does not name this plugin or a master.
	inline bool ClassOwnerOf(const std::vector<std::string>& masters, const std::string& plugin,
		std::uint32_t formId, std::string& owner, std::uint32_t& localId)
	{
		const auto index = formId >> 24;
		// Medium plugins store their own records with 0xFD, light plugins with 0xFE.
		// Those bytes are not master indexes. The local id is the low 16 or 12 bits.
		if (index == 0xFDu) {
			localId = formId & 0xFFFFu;
			if (localId == 0) return false;
			owner = plugin;
			return !owner.empty();
		}
		if (index == 0xFEu) {
			localId = formId & 0xFFFu;
			if (localId == 0) return false;
			owner = plugin;
			return !owner.empty();
		}
		localId = formId & 0x00FFFFFFu;
		if (localId == 0) return false;
		if (index < masters.size()) {
			owner = masters[index];
			return !owner.empty();
		}
		if (index == masters.size()) {
			owner = plugin;
			return !owner.empty();
		}
		return false;
	}

	inline char ClassFromKeywords(const std::vector<std::string>& masters, const std::string& plugin,
		const std::vector<std::uint32_t>& keywords)
	{
		char found = 0;
		for (const auto id : keywords) {
			std::string owner;
			std::uint32_t local = 0;
			if (!ClassOwnerOf(masters, plugin, id, owner, local)) continue;
			if (!ClassSameName(owner, "Starfield.esm")) continue;
			const char letter = ClassLetterFromLocal(local);
			if (!letter) continue;
			if (found && found != letter) return 0;
			found = letter;
		}
		return found;
	}

	// Purpose: read the next subrecord, including an XXXX size prefix.
	// Inputs: the record body and the current offset. Outputs: signature, payload
	//    size, and the offset of the payload. False when the record is truncated.
	//    XXXX stores a 32-bit size for the following subrecord, whose own 16-bit
	//    size is then ignored. Author: Moragar. Last modified: 2026-12-28.
	inline bool ReadSubrecord(const std::string& body, std::size_t& pos, const char*& sig, std::uint32_t& size)
	{
		if (pos + 6 > body.size()) return false;
		sig = body.data() + pos;
		size = static_cast<unsigned char>(body[pos + 4]) |
			(static_cast<unsigned>(static_cast<unsigned char>(body[pos + 5])) << 8);
		pos += 6;
		if (std::memcmp(sig, "XXXX", 4) == 0) {
			if (size != 4 || pos + 4 > body.size()) return false;
			std::memcpy(&size, body.data() + pos, 4);
			pos += 4;
			if (pos + 6 > body.size()) return false;
			sig = body.data() + pos;
			pos += 6;
		}
		return pos + size <= body.size();
	}

	inline void CollectKeywords(const std::string& body, std::vector<std::uint32_t>& keywords)
	{
		std::size_t pos = 0;
		std::string component;
		while (pos + 6 <= body.size()) {
			const char* sig = nullptr;
			std::uint32_t size = 0;
			if (!ReadSubrecord(body, pos, sig, size)) return;
			if (std::memcmp(sig, "BFCB", 4) == 0) {
				component.assign(body.data() + pos, size);
				if (!component.empty() && component.back() == '\0') component.pop_back();
			} else if (std::memcmp(sig, "BFCE", 4) == 0) {
				component.clear();
			} else if (std::memcmp(sig, "KWDA", 4) == 0 &&
				(component.empty() || component == "BGSKeywordForm_Component")) {
				for (unsigned i = 0; i + 4 <= size; i += 4) {
					std::uint32_t id = 0;
					std::memcpy(&id, body.data() + pos + i, 4);
					keywords.push_back(id);
				}
			}
			pos += size;
		}
	}

	// Purpose: walk one plugin and collect the class letter of every GBFM record.
	// Inputs: the file path and the plugin file name. Outputs: hits appended.
	//    A missing file, a bad header, or a truncated group returns false and
	//    leaves earlier hits unchanged. Nested groups inside the GBFM group are walked.
	inline bool ReadPluginClasses(const std::wstring& path, const std::string& plugin, std::vector<ClassFileHit>& hits)
	{
		if (plugin.empty() || !ClassFileNameOk(plugin.c_str())) return false;
		std::ifstream in(path, std::ios::binary);
		if (!in) return false;
		char head[24]{};
		if (!ReadExact(in, head, 24) || std::memcmp(head, "TES4", 4) != 0) return false;
		std::uint32_t tes4Size = 0;
		std::memcpy(&tes4Size, head + 4, 4);
		// Some patch plugins store a TES4 header larger than 1 MB. The group cap
		// stays 256 MB and the inflate cap stays 1 MB. 8 MB covers the known
		// 2.61 MB header without loading a whole master.
		if (tes4Size > 8u << 20) return false;
		std::string tes4(tes4Size, '\0');
		if (tes4Size && !ReadExact(in, tes4.data(), tes4Size)) return false;
		std::vector<std::string> masters;
		{
			std::size_t pos = 0;
			while (pos + 6 <= tes4.size()) {
				const char* sig = nullptr;
				std::uint32_t size = 0;
				if (!ReadSubrecord(tes4, pos, sig, size)) return false;
				if (std::memcmp(sig, "MAST", 4) == 0 && masters.size() < 256) {
					std::string name(tes4.data() + pos, size);
					if (!name.empty() && name.back() == '\0') name.pop_back();
					masters.push_back(std::move(name));
				}
				pos += size;
			}
		}

		const auto startHits = hits.size();
		// Top-level groups are skipped by size until the GBFM group. Only that
		// group is read, so a 1.4 GB master is not loaded whole.
		while (in) {
			char group[24]{};
			if (!ReadExact(in, group, 24)) break;
			if (std::memcmp(group, "GRUP", 4) != 0) break;
			std::uint32_t groupSize = 0;
			std::memcpy(&groupSize, group + 4, 4);
			if (groupSize < 24 || groupSize > (256u << 20)) return false;
			const auto groupEnd = static_cast<std::uint64_t>(in.tellg()) + (groupSize - 24);
			if (std::memcmp(group + 8, "GBFM", 4) != 0) {
				in.seekg(static_cast<std::streamoff>(groupEnd));
				continue;
			}
			std::vector<std::uint64_t> ends{ groupEnd };
			while (!ends.empty() && in) {
				const auto here = static_cast<std::uint64_t>(in.tellg());
				if (here >= ends.back()) {
					ends.pop_back();
					continue;
				}
				char rec[24]{};
				if (!ReadExact(in, rec, 24)) return false;
				std::uint32_t recSize = 0;
				std::memcpy(&recSize, rec + 4, 4);
				if (std::memcmp(rec, "GRUP", 4) == 0) {
					if (recSize < 24 || here + recSize > ends.back()) return false;
					ends.push_back(here + recSize);
					continue;
				}
				if (recSize > (1u << 20) || here + 24 + recSize > ends.back()) return false;
				std::uint32_t flags = 0;
				std::uint32_t formId = 0;
				std::memcpy(&flags, rec + 8, 4);
				std::memcpy(&formId, rec + 12, 4);
				std::string body(recSize, '\0');
				if (recSize && !ReadExact(in, body.data(), recSize)) return false;
				if (std::memcmp(rec, "GBFM", 4) != 0) continue;
				if (flags & 0x00000020u) {
					// A deleted override clears a class an earlier plugin stored.
					std::string owner;
					std::uint32_t local = 0;
					if (ClassOwnerOf(masters, plugin, formId, owner, local))
						hits.push_back(ClassFileHit{ owner, local, 0 });
					continue;
				}
				if (flags & 0x00040000u) {
					if (body.size() < 4) return false;
					std::uint32_t raw = 0;
					std::memcpy(&raw, body.data(), 4);
					std::string plain;
					if (!InflateRecord(body.substr(4), raw, plain)) return false;
					body.swap(plain);
				}
				std::vector<std::uint32_t> keywords;
				CollectKeywords(body, keywords);
				std::string owner;
				std::uint32_t local = 0;
				if (!ClassOwnerOf(masters, plugin, formId, owner, local)) continue;
				hits.push_back(ClassFileHit{ owner, local, ClassFromKeywords(masters, plugin, keywords) });
			}
			break;
		}
		return hits.size() >= startHits;
	}
}
