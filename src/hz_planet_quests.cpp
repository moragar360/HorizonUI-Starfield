// Planet Quests snapshot builder for Starfield 1.16.244.
// Every native offset and Address Library ID used here was checked against
// Starfield.exe 1.16.244 before this file was written. CommonLibSF struct
// layouts for TESQuest, BGSLocation, PlayerCharacter, and TESDataHandler are
// not trusted. Calls go through verified engine functions, with null checks
// and SEH around each engine call.
// Author: Moragar. Last modified: 2026-12-26.

#include "pch.h"
#include "hz_planet_quests.h"

#include <Windows.h>
#include <atomic>
#include <cstdint>
#include <cstring>
#include <string>
#include <unordered_map>
#include <vector>

namespace hzpq
{
	namespace
	{
		// Verified 1.16.244 Address Library IDs.
		constexpr std::uint64_t kIdGetCurrentLocation = 63412;
		constexpr std::uint64_t kIdPlayerSingleton = 922868;
		constexpr std::uint64_t kIdDataHandlerSingleton = 937572;
		constexpr std::uint64_t kIdGetForms = 46349;
		constexpr std::uint64_t kIdQuestFullName = 47496;
		// 47393 returns the TESFullName object. 47496 calls it, then falls back to the
		// editor id when that object is null. Planet Quests uses 47393 only.
		constexpr std::uint64_t kIdQuestFullNameObj = 47393;
		constexpr std::uint64_t kIdQuestNameCtx = 47492;
		constexpr std::uint64_t kIdQuestNameWord = 937685;
		constexpr std::uint64_t kIdBsStringRelease = 37938;
		constexpr std::uint64_t kIdLocFullName = 62141;
		constexpr std::uint64_t kIdLocCStr = 48608;
		constexpr std::uint64_t kIdHandleLookup = 139363;
		constexpr std::uint64_t kIdHandleRelease = 38742;
		constexpr std::uint64_t kIdGetAlias = 68432;
		constexpr std::uint64_t kIdAliasFill = 68421;
		constexpr std::uint64_t kIdAliasSubst = 67657;
		constexpr std::uint64_t kIdCellChangeSource = 64106;
		constexpr std::uint64_t kIdQuestStageSource = 64160;
		constexpr std::uint64_t kIdQuestStartStopSource = 64162;
		constexpr std::uint64_t kIdQuestStatusSource = 68395;
		constexpr std::uint64_t kIdQuestEventSource = 68396;
		// Verified 1.16.244 data RVAs. These are globals, not Address Library IDs.
		constexpr std::uintptr_t kRvaQuestTypeMisc = 0x5ED54F0;
		constexpr std::uintptr_t kRvaQuestTypeMission = 0x5ED5548;
		constexpr std::uintptr_t kRvaQuestTypeMain = 0x5ED55A0;
		// QuestData iType is the index of the quest-type keyword in runtime table 0x1A.
		// Verified on the running 1.16.244 process: count 5, order Activities, Main,
		// Factions, SideQuest, Mission. Misc quests substitute MiscQuestSortTypeKeyword
		// before that lookup. These RVAs are game globals, not Mission Log caches, so
		// the Quest Card can classify before the Mission Log has ever opened.
		constexpr std::uintptr_t kRvaQuestTypeTableCount = 0x5ED2CA0;
		constexpr std::uintptr_t kRvaQuestTypeTablePtrs = 0x5ED2CA8;
		constexpr std::uintptr_t kRvaMiscSortKeyword = 0x5EFF358;
		constexpr std::uint32_t kFormQuestTypeActivities = 0x475F8;
		constexpr std::uint32_t kFormQuestTypeMisc = 0x475F9;
		constexpr std::uint32_t kFormQuestTypeMain = 0x475FA;
		constexpr std::uint32_t kFormQuestTypeFactions = 0x475FD;
		constexpr std::uint32_t kFormQuestTypeSideQuest = 0x47600;
		constexpr std::uint32_t kFormQuestTypeMission = 0x1E2D30;
		constexpr int kGroupUnclassified = 5;
		constexpr std::uintptr_t kRvaLocTypePlanet = 0x5F00C78;
		constexpr std::uintptr_t kRvaLocTypeMoon = 0x5F00CD0;
		// AutoGenMajorOrbitalLocKeyword. Init at 0x1400500E0 constructs the keyword
		// object at 0x5E8FAC8. The live keyword pointer sits at object+0x48, the same
		// slot layout as LocTypePlanet (object 0x5F00C30, pointer 0x5F00C78).
		constexpr std::uintptr_t kRvaOrbitalLocKeyword = 0x5E8FB10;
		constexpr std::uintptr_t kRvaHandleMgr = 0x5E60380;
		constexpr std::uintptr_t kRvaHandleLookupVt = 0x4AF3D50;

		constexpr std::uint8_t kFormQuest = 0x5B;
		constexpr std::uint8_t kFormKeyword = 0x04;
		constexpr std::uint8_t kFormRefr = 0x4A;
		constexpr std::uint8_t kFormActor = 0x4B;
		constexpr std::uint8_t kFormLocation = 0x75;

		constexpr std::size_t kQuestFlags = 0x114;
		// Quest type keyword. QuestData fill 0x1414F5E23 reads this pointer. +0x111 is
		// not the Mission Log category: its getter has no QuestData caller.
		constexpr std::size_t kQuestType = 0x120;
		constexpr std::size_t kQuestRunBlock = 0x338;
		constexpr std::size_t kQuestRunByte = 0x32C;
		constexpr std::size_t kQuestObjCount = 0x148;
		constexpr std::size_t kQuestObjArray = 0x150;
		constexpr std::size_t kObjTargetCount = 0x08;
		constexpr std::size_t kObjTargetArray = 0x10;
		constexpr std::size_t kObjState = 0x28;
		constexpr std::size_t kTargetCount = 0x00;
		constexpr std::size_t kTargetArray = 0x08;
		constexpr std::size_t kResolvedHandle = 0x40;
		constexpr std::size_t kResolvedHandleAlt = 0x44;
		constexpr std::size_t kResolvedGate = 0x48;
		constexpr std::size_t kTargetAlias = 0x30;
		constexpr std::size_t kAliasId = 0x20;
		constexpr std::size_t kLocAliasFill = 0x48;
		constexpr std::size_t kQuestTextId = 0x70;
		constexpr std::size_t kLocParent = 0xC0;
		constexpr std::size_t kLocFullNameThis = 0x38;
		constexpr std::size_t kFormId = 0x28;
		constexpr std::size_t kFormType = 0x2E;
		constexpr std::uint32_t kPlayerFormId = 0x14;
		constexpr int kMaxParentWalk = 24;
		constexpr int kMaxQuests = 64;
		constexpr int kMaxObjectives = 16;
		constexpr int kMaxTargets = 8;

		std::atomic<bool> g_dirty{ true };
		std::string g_last;
		std::string g_pending;
		bool g_havePending = false;
		bool g_sinkOnce = false;
		bool g_sehFault = false;
		const char* g_lastSkip = nullptr;
		std::string g_lastLog;
		std::string g_mlLast;
		std::atomic<std::uint32_t> g_mlRev{ 0 };

		struct QuestRow
		{
			std::uint32_t id = 0;
			int group = 2;
			bool tracked = false;
			bool local = false;
			bool orbital = false;
			bool surface = false;
			std::string name;
			std::string objective;
			std::string poi;
			std::string matchSrc;
			std::vector<std::uint32_t> locIds;
			// Destination of the first active objective target. Empty when the walk
			// cannot name the place, planet/moon, or parent system.
			std::string destPlace;
			std::string destBody;
			std::string destSystem;
		};

		struct Snap
		{
			int bodyKind = 0;  // 0 none, 1 planet, 2 moon
			std::uint32_t bodyId = 0;
			std::uint32_t stationId = 0;
			std::string bodyName;
			std::string stationName;
			std::string systemName;
			std::vector<std::uint32_t> chain;
			std::vector<QuestRow> quests;
			std::vector<QuestRow> mlQuests;
			int scanned = 0;
			int localN = 0;
			bool trackedOff = false;
			bool trackedLocal = false;
			std::string trackedName;
			std::uint32_t trackedId = 0;
			std::string trackedObj;
			std::string trackedDest;
			const char* skip = nullptr;
		};

		std::uintptr_t ModuleBase()
		{
			return reinterpret_cast<std::uintptr_t>(::GetModuleHandleW(nullptr));
		}

		bool IdReady(std::uint64_t a_id)
		{
			if (a_id == 0) return false;
			REL::Relocation<std::uintptr_t> rel{ REL::ID(a_id) };
			return rel.address() != 0;
		}

		template <class Fn>
		Fn FnOf(std::uint64_t a_id)
		{
			REL::Relocation<Fn> rel{ REL::ID(a_id) };
			return rel.get();
		}

		// Purpose: guarded pointer read. A bad game pointer returns null instead of crashing the HUD frame.
		void* ReadPtr(const void* a_base, std::size_t a_off)
		{
			if (!a_base) return nullptr;
#if defined(_MSC_VER)
			__try {
				return *reinterpret_cast<void* const*>(static_cast<const std::uint8_t*>(a_base) + a_off);
			} __except (EXCEPTION_EXECUTE_HANDLER) {
				return nullptr;
			}
#else
			return *reinterpret_cast<void* const*>(static_cast<const std::uint8_t*>(a_base) + a_off);
#endif
		}

		std::uint32_t ReadU32(const void* a_base, std::size_t a_off)
		{
			if (!a_base) return 0;
#if defined(_MSC_VER)
			__try {
				return *reinterpret_cast<const std::uint32_t*>(static_cast<const std::uint8_t*>(a_base) + a_off);
			} __except (EXCEPTION_EXECUTE_HANDLER) {
				return 0;
			}
#else
			return *reinterpret_cast<const std::uint32_t*>(static_cast<const std::uint8_t*>(a_base) + a_off);
#endif
		}

		std::uint8_t ReadU8(const void* a_base, std::size_t a_off)
		{
			if (!a_base) return 0;
#if defined(_MSC_VER)
			__try {
				return *(static_cast<const std::uint8_t*>(a_base) + a_off);
			} __except (EXCEPTION_EXECUTE_HANDLER) {
				return 0;
			}
#else
			return *(static_cast<const std::uint8_t*>(a_base) + a_off);
#endif
		}

		void* ReadSlot(void* const* a_arr, std::uint32_t a_i)
		{
			if (!a_arr) return nullptr;
#if defined(_MSC_VER)
			__try {
				return const_cast<void*>(a_arr[a_i]);
			} __except (EXCEPTION_EXECUTE_HANDLER) {
				return nullptr;
			}
#else
			return const_cast<void*>(a_arr[a_i]);
#endif
		}

		void* GlobalPtr(std::uintptr_t a_rva)
		{
			const auto base = ModuleBase();
			if (!base) return nullptr;
#if defined(_MSC_VER)
			__try {
				return *reinterpret_cast<void**>(base + a_rva);
			} __except (EXCEPTION_EXECUTE_HANDLER) {
				return nullptr;
			}
#else
			return *reinterpret_cast<void**>(base + a_rva);
#endif
		}

		void CopyText(char* a_dst, std::size_t a_cap, const char* a_src)
		{
			if (!a_dst || a_cap == 0) return;
			a_dst[0] = '\0';
			if (!a_src) return;
			std::size_t n = 0;
			while (n + 1 < a_cap && a_src[n]) {
				const unsigned char c = static_cast<unsigned char>(a_src[n]);
				if (c < 0x20 && c != '\t') break;
				a_dst[n] = a_src[n];
				++n;
			}
			a_dst[n] = '\0';
		}

#if defined(_MSC_VER)
		// Purpose: player-facing TESFullName only. Inputs: quest form. Outputs: display
		// string, or null when the quest has no FULL name. The engine getter 47496 falls
		// back to the editor id (the "<ID=...>" path), which is how "Misc pointer to ..."
		// and "Companion - Sarah Morgan" reached the card. This call stops at 47393 and
		// copies the string before releasing the holder. No editor-id fallback.
		// The official caller at RVA 0x5E3E30 zero-extends the name word into r8 and
		// releases holder+8 with 0x34ABA0. TESQuest vtable slot +0x2C0 returns null,
		// so 47393 fills the holder from the localization fallback: holder+0 is the
		// name object used for c_str, and holder+8 is the refcounted string.
		// Releasing holder+0 treats that object pointer as a string and decrements
		// object-0x20. The planet walk does this for every running quest, which
		// corrupts the heap MQ_TutorialQuest uses. GetStageDone(ScannerTutorialStage)
		// then returns false, and the scanner script shows the tutorial on every open.
		const char* CallQuestName(void* a_quest)
		{
			using CtxFn = void* (*)();
			using ObjFn = void* (*)(void*, void*, std::uint32_t, void*);
			using RelFn = void (*)(void*);
			const CtxFn ctxFn = FnOf<CtxFn>(kIdQuestNameCtx);
			const ObjFn objFn = FnOf<ObjFn>(kIdQuestFullNameObj);
			const RelFn relFn = FnOf<RelFn>(kIdBsStringRelease);
			if (!ctxFn || !objFn || !relFn || !a_quest) return nullptr;
			static char buf[160];
			buf[0] = '\0';
			void* holder[2] = { nullptr, nullptr };
			__try {
				void* ctx = ctxFn();
				REL::Relocation<std::uint16_t*> word{ REL::ID(kIdQuestNameWord) };
				objFn(a_quest, holder, static_cast<std::uint32_t>(*word), ctx);
				void* nameObj = holder[0];
				if (nameObj) {
					void** vtbl = *reinterpret_cast<void***>(nameObj);
					using CStrFn = const char* (*)(void*);
					const auto cstr = vtbl ? reinterpret_cast<CStrFn>(vtbl[0x60 / sizeof(void*)]) : nullptr;
					const char* text = cstr ? cstr(nameObj) : nullptr;
					CopyText(buf, sizeof buf, text);
				}
			} __except (EXCEPTION_EXECUTE_HANDLER) {
				buf[0] = '\0';
			}
			__try {
				relFn(holder + 1);
			} __except (EXCEPTION_EXECUTE_HANDLER) {
			}
			return buf[0] ? buf : nullptr;
		}

		bool SameText(const char* a_left, const char* a_right)
		{
			if (!a_left || !a_right) return false;
			while (*a_left && *a_right) {
				const auto l = static_cast<unsigned char>(*a_left);
				const auto r = static_cast<unsigned char>(*a_right);
				const auto lc = l >= 'A' && l <= 'Z' ? l + 32 : l;
				const auto rc = r >= 'A' && r <= 'Z' ? r + 32 : r;
				if (lc != rc) return false;
				++a_left;
				++a_right;
			}
			return *a_left == '\0' && *a_right == '\0';
		}

		bool StartsWithI(const std::string& a_text, const char* a_prefix)
		{
			std::size_t i = 0;
			while (a_prefix[i]) {
				if (i >= a_text.size()) return false;
				const auto l = static_cast<unsigned char>(a_text[i]);
				const auto r = static_cast<unsigned char>(a_prefix[i]);
				const auto lc = l >= 'A' && l <= 'Z' ? l + 32 : l;
				const auto rc = r >= 'A' && r <= 'Z' ? r + 32 : r;
				if (lc != rc) return false;
				++i;
			}
			return true;
		}

		// Internal editor titles the Mission Log does not show as quest names.
		bool InternalQuestName(const std::string& a_name)
		{
			return StartsWithI(a_name, "misc pointer") || StartsWithI(a_name, "companion -");
		}

		bool WrapperQuestName(const std::string& a_name)
		{
			return StartsWithI(a_name, "wrapper for ");
		}

		// Player-facing text only. Wrapper titles, editor ids, and raw $TOKEN strings stay hidden.
		bool PlayerFacingText(const std::string& a_text)
		{
			if (a_text.empty() || a_text[0] == '$') return false;
			if (WrapperQuestName(a_text) || InternalQuestName(a_text)) return false;
			return true;
		}

		const char* CallQuestEditorId(void* a_quest)
		{
			if (!a_quest) return nullptr;
			__try {
				return reinterpret_cast<RE::TESForm*>(a_quest)->GetFormEditorID();
			} __except (EXCEPTION_EXECUTE_HANDLER) {
				return nullptr;
			}
		}

		const char* CallLocName(void* a_loc)
		{
			using NameFn = void* (*)(void*);
			using CStrFn = const char* (*)(void*);
			const NameFn nameFn = FnOf<NameFn>(kIdLocFullName);
			const CStrFn cstr = FnOf<CStrFn>(kIdLocCStr);
			if (!nameFn || !cstr || !a_loc) return nullptr;
			__try {
				void* slot = nameFn(static_cast<std::uint8_t*>(a_loc) + kLocFullNameThis);
				if (!slot) return nullptr;
				return cstr(slot);
			} __except (EXCEPTION_EXECUTE_HANDLER) {
				return nullptr;
			}
		}

		const char* CallObjText(void* a_obj)
		{
			using CStrFn = const char* (*)(void*);
			const CStrFn cstr = FnOf<CStrFn>(kIdLocCStr);
			if (!cstr || !a_obj) return nullptr;
			__try {
				// UI builder 0x15C0640 calls c_str on the raw objective. The objective
				// starts with the display BSFixedString, so this returns the template,
				// including unresolved <Alias=...> tokens.
				return cstr(a_obj);
			} __except (EXCEPTION_EXECUTE_HANDLER) {
				return nullptr;
			}
		}

		// Purpose: run the same alias substitution the quest UI uses.
		// Inputs: BSString template, quest, quest text id at +0x70. Outputs: true when the call returned.
		bool CallAliasSubst(void* a_text, void* a_quest, std::uint32_t a_id)
		{
			using Fn = void (*)(void*, void*, std::uint32_t);
			const Fn fn = FnOf<Fn>(kIdAliasSubst);
			if (!fn || !a_text || !a_quest) return false;
			__try {
				fn(a_text, a_quest, a_id);
				return true;
			} __except (EXCEPTION_EXECUTE_HANDLER) {
				g_sehFault = true;
				return false;
			}
		}

		void* CallGetAlias(void* a_quest, std::uint32_t a_aliasId)
		{
			using Fn = void* (*)(void*, std::uint32_t);
			const Fn fn = FnOf<Fn>(kIdGetAlias);
			if (!fn || !a_quest) return nullptr;
			__try {
				return fn(a_quest, a_aliasId);
			} __except (EXCEPTION_EXECUTE_HANDLER) {
				g_sehFault = true;
				return nullptr;
			}
		}

		std::uint32_t CallAliasFill(void* a_quest, std::uint32_t a_aliasId)
		{
			using Fn = void* (*)(void*, std::uint32_t*, std::uint32_t);
			const Fn fn = FnOf<Fn>(kIdAliasFill);
			if (!fn || !a_quest) return 0;
			std::uint32_t handle = 0;
			__try {
				fn(a_quest, &handle, a_aliasId);
			} __except (EXCEPTION_EXECUTE_HANDLER) {
				g_sehFault = true;
				return 0;
			}
			return handle;
		}

		std::uint8_t AliasKind(void* a_alias)
		{
			if (!a_alias) return 0xFF;
			__try {
				void** vt = *reinterpret_cast<void***>(a_alias);
				if (!vt || !vt[5]) return 0xFF;
				using Fn = std::uint8_t (*)(void*);
				return reinterpret_cast<Fn>(vt[5])(a_alias);
			} __except (EXCEPTION_EXECUTE_HANDLER) {
				return 0xFF;
			}
		}

		void* CallPlayerLoc(void* a_player)
		{
			using Fn = void* (*)(void*);
			const Fn fn = FnOf<Fn>(kIdGetCurrentLocation);
			if (!fn || !a_player) return nullptr;
			__try {
				return fn(a_player);
			} __except (EXCEPTION_EXECUTE_HANDLER) {
				g_sehFault = true;
				return nullptr;
			}
		}

		// Purpose: same checks as Papyrus IsRunning (ID 119068). That native reads the
		// quest from r8, so it is not called. Flags and the two run fields are read directly.
		bool QuestRunning(void* a_quest)
		{
			if (!a_quest) return false;
			__try {
				const auto flags = *reinterpret_cast<const std::uint32_t*>(static_cast<const std::uint8_t*>(a_quest) + kQuestFlags);
				if ((flags & 1u) == 0) return false;
				if ((flags & 0x80u) != 0) return false;
				if (*reinterpret_cast<void* const*>(static_cast<const std::uint8_t*>(a_quest) + kQuestRunBlock)) return false;
				if (*(static_cast<const std::uint8_t*>(a_quest) + kQuestRunByte) != 0) return false;
				return true;
			} __except (EXCEPTION_EXECUTE_HANDLER) {
				return false;
			}
		}

		// Purpose: keyword test for one location only. The engine helper ID 62095
		// walks parents, which would treat a station or city as its planet.
		// Re-verified on Starfield.exe 1.16.244.0: the BGSLocation constructor stores
		// vtable RVA 0x4B8FCB8 at location+0x50. Slot +8 is 0xABD3F0, which forwards
		// the third argument to 0x5C8ED0. That callee reads [r8], so the third
		// argument is a pointer and must not be nullptr. Helper 0xABBEE0 passes
		// &out (out starts null) and releases a written ref at +8. This call uses
		// the same shape. The current HasKeyword body does not write the out slot,
		// so the release stays a no-op unless a later path fills it.
		bool LocHasKeywordSelf(void* a_loc, void* a_kw)
		{
			if (!a_loc || !a_kw) return false;
			__try {
				auto* iface = static_cast<std::uint8_t*>(a_loc) + 0x50;
				void** vt = *reinterpret_cast<void***>(iface);
				if (!vt || !vt[1]) return false;
				using Fn = bool (*)(void*, void*, void*);
				void* out = nullptr;
				const bool hit = reinterpret_cast<Fn>(vt[1])(iface, a_kw, &out);
				if (out) {
					auto* refs = reinterpret_cast<volatile long*>(static_cast<std::uint8_t*>(out) + 8);
					if (_InterlockedExchangeAdd(refs, -1) == 1) {
						void** ovt = *reinterpret_cast<void***>(out);
						if (ovt && ovt[0]) reinterpret_cast<void (*)(void*)>(ovt[0])(out);
					}
				}
				return hit;
			} __except (EXCEPTION_EXECUTE_HANDLER) {
				return false;
			}
		}

		// Purpose: read a singleton object. IDs 922868 and 937572 name the storage
		// slot, the same slots CommonLib dereferences. They are not getter functions.
		// Calling the slot as code faults, SEH returns null, and Build never runs.
		void* SingPtr(std::uint64_t a_id)
		{
			if (!IdReady(a_id)) return nullptr;
			REL::Relocation<void**> slot{ REL::ID(a_id) };
			void** stored = slot.get();
			if (!stored) return nullptr;
			__try {
				return *stored;
			} __except (EXCEPTION_EXECUTE_HANDLER) {
				g_sehFault = true;
				return nullptr;
			}
		}

		int CallGetForms(void* a_handler, void* a_visit)
		{
			using FormsFn = int (*)(void*, std::uint8_t, void*);
			const FormsFn forms = FnOf<FormsFn>(kIdGetForms);
			if (!forms || !a_handler || !a_visit) return 0;
			__try {
				return forms(a_handler, kFormQuest, a_visit);
			} __except (EXCEPTION_EXECUTE_HANDLER) {
				g_sehFault = true;
				return 0;
			}
		}

		void ReleaseHandle(void* a_form);

		void* LookupHandle(std::uint32_t a_handle)
		{
			using Fn = void (*)(void*, std::uint32_t, void*);
			using Rel = void (*)(void*);
			const Fn lookup = FnOf<Fn>(kIdHandleLookup);
			const Rel release = FnOf<Rel>(kIdHandleRelease);
			void* mgr = GlobalPtr(kRvaHandleMgr);
			if (!lookup || !mgr || a_handle == 0) return nullptr;
			void* form = nullptr;
			void* mid = &form;
			void* pack[2] = { reinterpret_cast<void*>(ModuleBase() + kRvaHandleLookupVt), &mid };
			__try {
				lookup(mgr, a_handle, pack);
			} __except (EXCEPTION_EXECUTE_HANDLER) {
				// A fault after the lookup wrote the form would otherwise leak the handle ref.
				if (form) ReleaseHandle(form);
				return nullptr;
			}
			(void)release;
			return form;
		}

		void ReleaseHandle(void* a_form)
		{
			using Rel = void (*)(void*);
			const Rel release = FnOf<Rel>(kIdHandleRelease);
			if (!a_form || !release) return;
			__try {
				release(a_form);
			} __except (EXCEPTION_EXECUTE_HANDLER) {
			}
		}
#else
		const char* CallQuestName(void*) { return nullptr; }
		bool InternalQuestName(const std::string&) { return false; }
		bool WrapperQuestName(const std::string&) { return false; }
		const char* CallQuestEditorId(void*) { return nullptr; }
		bool SameText(const char*, const char*) { return false; }
		const char* CallLocName(void*) { return nullptr; }
		const char* CallObjText(void*) { return nullptr; }
		bool CallAliasSubst(void*, void*, std::uint32_t) { return false; }
		void* CallGetAlias(void*, std::uint32_t) { return nullptr; }
		std::uint32_t CallAliasFill(void*, std::uint32_t) { return 0; }
		std::uint8_t AliasKind(void*) { return 0xFF; }
		void* CallPlayerLoc(void*) { return nullptr; }
		bool QuestRunning(void*) { return false; }
		bool LocHasKeywordSelf(void*, void*) { return false; }
		void* SingPtr(std::uint64_t) { return nullptr; }
		int CallGetForms(void*, void*) { return 0; }
		void* LookupHandle(std::uint32_t) { return nullptr; }
		void ReleaseHandle(void*) {}
#endif

		bool KeywordForm(void* a_form)
		{
			return a_form && ReadU8(a_form, kFormType) == kFormKeyword;
		}

		void* KeywordOf(std::uintptr_t a_rva)
		{
			void* kw = GlobalPtr(a_rva);
			return KeywordForm(kw) ? kw : nullptr;
		}

		// Purpose: walk parentLocation and cache the chain for this snapshot.
		// Inputs: start location, cache. Outputs: form IDs from self to root.
		void WalkChain(void* a_loc, std::unordered_map<std::uint32_t, std::vector<void*>>& a_cache,
			std::vector<void*>& a_nodes)
		{
			a_nodes.clear();
			if (!a_loc) return;
			const auto startId = ReadU32(a_loc, kFormId);
			const auto cached = a_cache.find(startId);
			if (startId != 0 && cached != a_cache.end()) {
				a_nodes = cached->second;
				return;
			}
			void* cur = a_loc;
			int guard = 0;
			while (cur && guard < kMaxParentWalk) {
				++guard;
				if (ReadU8(cur, kFormType) != kFormLocation) break;
				const auto id = ReadU32(cur, kFormId);
				if (id == 0) break;
				bool seen = false;
				for (void* n : a_nodes) {
					if (ReadU32(n, kFormId) == id) { seen = true; break; }
				}
				if (seen) break;
				a_nodes.push_back(cur);
				cur = ReadPtr(cur, kLocParent);
			}
			if (startId != 0 && !a_nodes.empty()) a_cache[startId] = a_nodes;
		}

		bool ChainHas(const std::vector<std::uint32_t>& a_chain, std::uint32_t a_id)
		{
			if (a_id == 0) return false;
			for (auto id : a_chain) {
				if (id == a_id) return true;
			}
			return false;
		}

		// Purpose: map one keyword-table entry to the HUD group.
		// Inputs: keyword form. Outputs: 0 Main, 1 Misc, 2 Activities, 3 Faction,
		// 4 Mission, or 5 Unclassified. Unknown forms never become Activities.
		int GroupFromKeyword(void* a_kw)
		{
			if (!KeywordForm(a_kw)) return kGroupUnclassified;
			const auto fid = ReadU32(a_kw, kFormId);
			if (fid == kFormQuestTypeMain) return 0;
			if (fid == kFormQuestTypeSideQuest || fid == kFormQuestTypeMisc) return 1;
			if (fid == kFormQuestTypeActivities) return 2;
			if (fid == kFormQuestTypeFactions) return 3;
			if (fid == kFormQuestTypeMission) return 4;
			return kGroupUnclassified;
		}

		// Purpose: Planet Quests group from the same keyword-table lookup QuestData uses.
		// Inputs: quest form. Outputs: HUD group. Missing table, missing keyword, or an
		// index the table does not name returns Unclassified. Does not read +0x111.
		// Independent of Mission Log: the table is a game global filled with the forms.
		int GroupOf(void* a_quest)
		{
			if (!a_quest) return kGroupUnclassified;
			void* kw = ReadPtr(a_quest, kQuestType);
			void* misc = KeywordOf(kRvaQuestTypeMisc);
			if (kw && misc && kw == misc) {
				void* sortKw = KeywordOf(kRvaMiscSortKeyword);
				if (sortKw) kw = sortKw;
			}
			if (!kw) return kGroupUnclassified;
			const auto base = ModuleBase();
			if (!base) return kGroupUnclassified;
			const auto count = ReadU32(reinterpret_cast<const void*>(base), kRvaQuestTypeTableCount);
			void* table = GlobalPtr(kRvaQuestTypeTablePtrs);
			if (!table || count == 0 || count > 16) return kGroupUnclassified;
			static bool logged = false;
			if (!logged) {
				logged = true;
				std::string forms;
				for (std::uint32_t i = 0; i < count; ++i) {
					void* entry = ReadPtr(table, static_cast<std::size_t>(i) * 8);
					if (i) forms += ",";
					forms += std::to_string(KeywordForm(entry) ? ReadU32(entry, kFormId) : 0);
				}
				REX::INFO("planet quests: type table count={} forms={}", count, forms);
			}
			for (std::uint32_t i = 0; i < count; ++i) {
				void* entry = ReadPtr(table, static_cast<std::size_t>(i) * 8);
				if (entry == kw) return GroupFromKeyword(entry);
			}
			return kGroupUnclassified;
		}

		bool IsPlayerRef(void* a_ref)
		{
			if (!a_ref) return false;
			if (ReadU32(a_ref, kFormId) == kPlayerFormId) return true;
			void* player = SingPtr(kIdPlayerSingleton);
			return player && a_ref == player;
		}

		// Purpose: location of a non-player ref. The player is rejected because
		// GetCurrentLocation returns player+0xF38 for form 0x14, which is the city
		// the player is standing in and is not the quest target.
		void* RefLocation(void* a_ref)
		{
			if (!a_ref || IsPlayerRef(a_ref)) return nullptr;
			const auto ft = ReadU8(a_ref, kFormType);
			if (ft == kFormLocation) return a_ref;
			if (ft != kFormRefr && ft != kFormActor) return nullptr;
			void* loc = CallPlayerLoc(a_ref);
			if (!loc || ReadU8(loc, kFormType) != kFormLocation) return nullptr;
			return loc;
		}

		bool ChainHasOrbital(const std::vector<void*>& a_nodes, void* a_orbitalKw)
		{
			if (!a_orbitalKw) return false;
			for (void* node : a_nodes) {
				if (LocHasKeywordSelf(node, a_orbitalKw)) return true;
			}
			return false;
		}

		void AddLoc(void* a_loc, std::unordered_map<std::uint32_t, std::vector<void*>>& a_cache,
			std::vector<std::uint32_t>& a_ids, std::string& a_poi, const std::string& a_body, const std::string& a_station,
			std::uint32_t a_bodyId, std::uint32_t a_stationId, void* a_orbitalKw, bool& a_orbital, bool& a_surface)
		{
			if (!a_loc || ReadU8(a_loc, kFormType) != kFormLocation) return;
			std::vector<void*> nodes;
			WalkChain(a_loc, a_cache, nodes);
			const bool orbital = ChainHasOrbital(nodes, a_orbitalKw);
			if (orbital) a_orbital = true;
			bool onBody = false;
			for (void* node : nodes) {
				const auto id = ReadU32(node, kFormId);
				if (id && !ChainHas(a_ids, id)) a_ids.push_back(id);
				if (id != 0 && (id == a_bodyId || (a_stationId != 0 && id == a_stationId))) onBody = true;
			}
			// A surface hit is a target on this planet or moon whose chain is not an orbital station.
			if (onBody && !orbital) a_surface = true;
			// The district label comes only from a target that is actually on this body.
			// An off-world target such as Neon must not label a Jemison row.
			if (onBody && a_poi.empty()) {
				char buf[96]{};
				CopyText(buf, sizeof buf, CallLocName(a_loc));
				if (buf[0] && a_body != buf && a_station != buf) a_poi = buf;
			}
		}

		bool ResolveAliasLoc(void* a_quest, std::uint32_t a_aliasId, void*& a_loc)
		{
			a_loc = nullptr;
			void* alias = CallGetAlias(a_quest, a_aliasId);
			if (!alias) return false;
			const auto kind = AliasKind(alias);
			if (kind == 2) {
				void* loc = ReadPtr(alias, kLocAliasFill);
				if (loc && ReadU8(loc, kFormType) == kFormLocation) {
					a_loc = loc;
					return true;
				}
				return false;
			}
			// Ref alias type is 0 on this build. Any other kind is not a placed target.
			if (kind != 0) return false;
			const auto aliasId = ReadU32(alias, kAliasId);
			const auto handle = CallAliasFill(a_quest, aliasId ? aliasId : a_aliasId);
			void* ref = LookupHandle(handle);
			if (!ref) return false;
			a_loc = RefLocation(ref);
			ReleaseHandle(ref);
			return a_loc != nullptr;
		}

		void StripMarkup(std::string& a_text)
		{
			std::string out;
			out.reserve(a_text.size());
			for (std::size_t i = 0; i < a_text.size();) {
				if (a_text[i] == '<') {
					const auto end = a_text.find('>', i + 1);
					if (end == std::string::npos) break;
					i = end + 1;
					continue;
				}
				out.push_back(a_text[i++]);
			}
			std::string clean;
			clean.reserve(out.size());
			bool space = false;
			for (char c : out) {
				if (c == ' ' || c == '\t') {
					if (!clean.empty() && !space) clean.push_back(' ');
					space = true;
				} else {
					clean.push_back(c);
					space = false;
				}
			}
			while (!clean.empty() && clean.back() == ' ') clean.pop_back();
			a_text.swap(clean);
		}

		std::string ObjectiveText(void* a_quest, void* a_obj)
		{
			char raw[192]{};
			CopyText(raw, sizeof raw, CallObjText(a_obj));
			std::string text = raw;
			if (text.empty() || !a_quest) {
				StripMarkup(text);
				return text;
			}
			RE::BSString subst(text.c_str());
			const auto textId = ReadU32(a_quest, kQuestTextId);
			if (CallAliasSubst(&subst, a_quest, textId) && subst.c_str()) text = subst.c_str();
			StripMarkup(text);
			return text;
		}

		bool ActiveDisplayedState(std::uint32_t a_state)
		{
			// Verified on Starfield.exe 1.16.244.0:
			// IsObjectiveDisplayed accepts states 1, 3, and 5.
			// IsObjectiveCompleted accepts states 2 and 3.
			// IsObjectiveFailed accepts states 4 and 5.
			// Completed and failed objectives keep the displayed bit, so the Mission Log's
			// current objective is state 1 only.
			return a_state == 1;
		}

		// IsObjectiveDisplayed on 1.16.244 accepts the active state and the completed
		// or failed states that are still displayed. Normal rows stay on state 1.
		// A tracked wrapper can have no state-1 objective, and its player-facing
		// activity text then lives on the displayed objective.
		bool DisplayedObjectiveState(std::uint32_t a_state)
		{
			return a_state == 1 || a_state == 3 || a_state == 5;
		}

		// Purpose: name the objective destination from one resolved target location.
		// Inputs: target location, parent-chain cache, planet and moon keywords.
		// Outputs: destPlace, destBody, and destSystem on the first successful target.
		// A later target does not replace a destination that is already named.
		// Dependencies: WalkChain, CallLocName, LocHasKeywordSelf. Does not use the player location.
		void NoteDest(void* a_loc, std::unordered_map<std::uint32_t, std::vector<void*>>& a_cache,
			void* a_planetKw, void* a_moonKw, std::string& a_place, std::string& a_body, std::string& a_system)
		{
			if (!a_loc || !a_place.empty()) return;
			char place[96]{};
			CopyText(place, sizeof place, CallLocName(a_loc));
			if (!place[0]) return;
			a_place = place;
			std::vector<void*> nodes;
			WalkChain(a_loc, a_cache, nodes);
			void* body = nullptr;
			for (void* node : nodes) {
				if (a_moonKw && LocHasKeywordSelf(node, a_moonKw)) {
					body = node;
					break;
				}
				if (a_planetKw && LocHasKeywordSelf(node, a_planetKw)) {
					body = node;
					break;
				}
			}
			if (!body) return;
			char bodyName[96]{};
			CopyText(bodyName, sizeof bodyName, CallLocName(body));
			if (bodyName[0]) a_body = bodyName;
			void* sys = ReadPtr(body, kLocParent);
			if (sys && ReadU8(sys, kFormType) == kFormLocation) {
				char sysName[96]{};
				CopyText(sysName, sizeof sysName, CallLocName(sys));
				if (sysName[0]) a_system = sysName;
			}
		}

		void CollectTargetLocs(void* a_quest, void* a_obj,
			std::unordered_map<std::uint32_t, std::vector<void*>>& a_cache,
			std::vector<std::uint32_t>& a_ids, std::string& a_poi, std::string& a_src,
			const std::string& a_body, const std::string& a_station,
			std::uint32_t a_bodyId, std::uint32_t a_stationId, void* a_orbitalKw, bool& a_orbital, bool& a_surface,
			void* a_planetKw, void* a_moonKw, std::string& a_destPlace, std::string& a_destBody, std::string& a_destSystem)
		{
			const auto n = ReadU32(a_obj, kObjTargetCount);
			void** targets = static_cast<void**>(ReadPtr(a_obj, kObjTargetArray));
			if (!targets || n == 0 || n > 32) return;
			const auto use = n < static_cast<std::uint32_t>(kMaxTargets) ? n : static_cast<std::uint32_t>(kMaxTargets);
			for (std::uint32_t i = 0; i < use; ++i) {
				void* target = ReadSlot(targets, i);
				if (!target) continue;
				// Objective target +0x30 is the alias id. Resolve that alias first.
				// The player's own ref is never a local match.
				const auto aliasId = ReadU32(target, kTargetAlias);
				void* aliasLoc = nullptr;
				if (ResolveAliasLoc(a_quest, aliasId, aliasLoc)) {
					AddLoc(aliasLoc, a_cache, a_ids, a_poi, a_body, a_station, a_bodyId, a_stationId, a_orbitalKw, a_orbital, a_surface);
					NoteDest(aliasLoc, a_cache, a_planetKw, a_moonKw, a_destPlace, a_destBody, a_destSystem);
					if (a_src.empty()) a_src = "alias";
					continue;
				}
				// Verified by D2DF70: target+0 is the resolved count, target+8 is the entry array.
				// +0x40 is a ref handle only when entry+0x48 is null. Otherwise +0x40 is not a handle.
				const auto rn = ReadU32(target, kTargetCount);
				void** resolved = static_cast<void**>(ReadPtr(target, kTargetArray));
				if (!resolved || rn == 0 || rn > 16) continue;
				for (std::uint32_t r = 0; r < rn; ++r) {
					void* obj = ReadSlot(resolved, r);
					if (!obj) continue;
					if (ReadPtr(obj, kResolvedGate)) continue;
					auto handle = ReadU32(obj, kResolvedHandle);
					if (handle == 0) handle = ReadU32(obj, kResolvedHandleAlt);
					void* ref = LookupHandle(handle);
					if (!ref) continue;
					void* loc = RefLocation(ref);
					ReleaseHandle(ref);
					if (!loc) continue;
					AddLoc(loc, a_cache, a_ids, a_poi, a_body, a_station, a_bodyId, a_stationId, a_orbitalKw, a_orbital, a_surface);
					NoteDest(loc, a_cache, a_planetKw, a_moonKw, a_destPlace, a_destBody, a_destSystem);
					if (a_src.empty()) a_src = "resolved";
				}
			}
		}

		struct FormVisit
		{
			void** vtbl;
			std::vector<void*>* out;
		};

		int VisitQuest(FormVisit* a_self, void* a_form)
		{
			if (a_self && a_self->out && a_form) a_self->out->push_back(a_form);
			return 1;
		}

		void CollectQuests(std::vector<void*>& a_out)
		{
			a_out.clear();
			if (!IdReady(kIdDataHandlerSingleton) || !IdReady(kIdGetForms)) return;
			void* handler = SingPtr(kIdDataHandlerSingleton);
			if (!handler) return;
			void* vtbl[3] = { nullptr, nullptr, reinterpret_cast<void*>(&VisitQuest) };
			FormVisit visit{ vtbl, &a_out };
			if (!CallGetForms(handler, &visit)) a_out.clear();
		}

		void AppendEsc(std::string& a_out, const std::string& a_in)
		{
			for (char c : a_in) {
				if (c == '|' || c == '\n' || c == '\r') a_out.push_back(' ');
				else a_out.push_back(c);
			}
		}

		std::string Encode(const Snap& a_snap)
		{
			std::string out;
			out += "v1|";
			out += std::to_string(a_snap.bodyKind);
			out += "|";
			out += std::to_string(a_snap.bodyId);
			out += "|";
			out += std::to_string(a_snap.stationId);
			out += "|";
			AppendEsc(out, a_snap.bodyName);
			out += "|";
			for (std::size_t i = 0; i < a_snap.chain.size(); ++i) {
				if (i) out += ",";
				out += std::to_string(a_snap.chain[i]);
			}
			for (const auto& q : a_snap.quests) {
				out += "\n";
				out += std::to_string(q.id);
				out += "|";
				out += std::to_string(q.group);
				out += "|";
				out += q.tracked ? "1" : "0";
				out += "|";
				out += q.local ? "1" : "0";
				out += "|";
				AppendEsc(out, q.name);
				out += "|";
				AppendEsc(out, q.objective);
				out += "|";
				AppendEsc(out, q.poi);
				out += "|";
				for (std::size_t i = 0; i < q.locIds.size(); ++i) {
					if (i) out += ",";
					out += std::to_string(q.locIds[i]);
				}
				// Destination of the active objective target. Empty fields stay empty.
				// The HUD shows the planet name when destBody or destPlace is present.
				out += "|";
				AppendEsc(out, q.destPlace);
				out += "|";
				AppendEsc(out, q.destBody);
				out += "|";
				AppendEsc(out, q.destSystem);
			}
			return out;
		}

		// Purpose: Mission Log location index from the walk Build already did.
		// Inputs: the finished snapshot. Outputs: ml1 text. Does not walk quests again.
		// Each quest row is id|local|poi|locIds|destPlace|destBody|destSystem.
		// Destination fields come from the active objective target, not the player's current system.
		std::string EncodeMissionLog(const Snap& a_snap)
		{
			std::string out;
			out += "ml1|";
			out += std::to_string(a_snap.bodyKind);
			out += "|";
			out += std::to_string(a_snap.bodyId);
			out += "|";
			out += std::to_string(a_snap.stationId);
			out += "|";
			AppendEsc(out, a_snap.bodyName);
			out += "|";
			AppendEsc(out, a_snap.systemName);
			out += "|";
			for (std::size_t i = 0; i < a_snap.chain.size(); ++i) {
				if (i) out += ",";
				out += std::to_string(a_snap.chain[i]);
			}
			for (const auto& q : a_snap.mlQuests) {
				out += "\n";
				out += std::to_string(q.id);
				out += "|";
				out += q.local ? "1" : "0";
				out += "|";
				AppendEsc(out, q.poi);
				out += "|";
				for (std::size_t i = 0; i < q.locIds.size(); ++i) {
					if (i) out += ",";
					out += std::to_string(q.locIds[i]);
				}
				out += "|";
				AppendEsc(out, q.destPlace);
				out += "|";
				AppendEsc(out, q.destBody);
				out += "|";
				AppendEsc(out, q.destSystem);
			}
			return out;
		}

		bool Build(Snap& a_snap)
		{
			a_snap = Snap{};
			if (!IdReady(kIdGetCurrentLocation) || !IdReady(kIdPlayerSingleton) || !IdReady(kIdQuestFullNameObj)) {
				a_snap.skip = "address id missing";
				return false;
			}
			void* player = SingPtr(kIdPlayerSingleton);
			if (!player) {
				a_snap.skip = g_sehFault ? "player singleton SEH fault" : "player singleton is null";
				return false;
			}
			void* loc = CallPlayerLoc(player);
			if (!loc || ReadU8(loc, kFormType) != kFormLocation) {
				a_snap.skip = g_sehFault ? "current location SEH fault" : "no current location";
				return true;
			}

			std::unordered_map<std::uint32_t, std::vector<void*>> cache;
			std::vector<void*> nodes;
			WalkChain(loc, cache, nodes);
			for (void* n : nodes) a_snap.chain.push_back(ReadU32(n, kFormId));

			void* planetKw = KeywordOf(kRvaLocTypePlanet);
			void* moonKw = KeywordOf(kRvaLocTypeMoon);
			void* orbitalKw = KeywordOf(kRvaOrbitalLocKeyword);
			const bool playerOrbital = ChainHasOrbital(nodes, orbitalKw);
			void* body = nullptr;
			for (void* n : nodes) {
				if (moonKw && LocHasKeywordSelf(n, moonKw)) {
					body = n;
					a_snap.bodyKind = 2;
					break;
				}
				if (planetKw && LocHasKeywordSelf(n, planetKw)) {
					body = n;
					a_snap.bodyKind = 1;
					break;
				}
			}
			if (body) {
				a_snap.bodyId = ReadU32(body, kFormId);
				char name[96]{};
				CopyText(name, sizeof name, CallLocName(body));
				a_snap.bodyName = name;
				void* sys = ReadPtr(body, kLocParent);
				if (sys && ReadU8(sys, kFormType) == kFormLocation) {
					char sysName[96]{};
					CopyText(sysName, sizeof sysName, CallLocName(sys));
					a_snap.systemName = sysName;
				}
				// Station candidate: the chain node whose parent is the planet or moon.
				for (std::size_t i = 0; i + 0 < nodes.size(); ++i) {
					void* parent = ReadPtr(nodes[i], kLocParent);
					if (parent == body) {
						a_snap.stationId = ReadU32(nodes[i], kFormId);
						char station[96]{};
						CopyText(station, sizeof station, CallLocName(nodes[i]));
						a_snap.stationName = station;
						break;
					}
				}
			}

			std::vector<void*> quests;
			CollectQuests(quests);
			if (g_sehFault && quests.empty())
				a_snap.skip = "quest scan SEH fault";
			int kept = 0;
			for (void* quest : quests) {
				if (!quest || ReadU8(quest, kFormType) != kFormQuest) continue;
				if (!QuestRunning(quest)) continue;
				++a_snap.scanned;
				const auto flags = ReadU32(quest, kQuestFlags);
				// Bit 11 is Quest.IsActive. A tracked quest stays in the walk even when
				// the completed bit or a missing displayed objective would drop a normal row.
				// Otherwise the HUD pin has no snapshot row and disappears whenever the
				// live QuestData title is empty.
				const bool tracked = (flags & (1u << 11)) != 0;
				if ((flags & 0x2u) != 0 && !tracked) continue;
				QuestRow row;
				row.id = ReadU32(quest, kFormId);
				row.group = GroupOf(quest);
				row.tracked = tracked;
				char name[128]{};
				CopyText(name, sizeof name, CallQuestName(quest));
				row.name = name;
				// A FULL name that is only the editor id is not a Mission Log title.
				if (!row.name.empty() && SameText(row.name.c_str(), CallQuestEditorId(quest))) row.name.clear();
				if (InternalQuestName(row.name)) row.name.clear();
				const bool wrapper = WrapperQuestName(row.name);

				const auto oc = ReadU32(quest, kQuestObjCount);
				void** objs = static_cast<void**>(ReadPtr(quest, kQuestObjArray));
				bool displayed = false;
				if (objs && oc > 0 && oc < 256) {
					const auto use = oc < static_cast<std::uint32_t>(kMaxObjectives) ? oc : static_cast<std::uint32_t>(kMaxObjectives);
					for (std::uint32_t i = 0; i < use; ++i) {
						void* obj = ReadSlot(objs, i);
						if (!obj) continue;
						const auto state = ReadU32(obj, kObjState);
						if (!ActiveDisplayedState(state)) continue;
						// Completed objectives stay displayed. Matching, the row text, and the
						// district label use only objectives that are still active.
						if (!displayed) row.objective = ObjectiveText(quest, obj);
						else if (!PlayerFacingText(row.objective)) {
							// The first active objective can be blank. Keep looking so a
							// later active objective can supply the player-facing line.
							const std::string later = ObjectiveText(quest, obj);
							if (PlayerFacingText(later)) row.objective = later;
						}
						displayed = true;
						CollectTargetLocs(quest, obj, cache, row.locIds, row.poi, row.matchSrc, a_snap.bodyName, a_snap.stationName, a_snap.bodyId, a_snap.stationId, orbitalKw, row.orbital, row.surface, planetKw, moonKw, row.destPlace, row.destBody, row.destSystem);
					}
				}
				if (!displayed && !row.tracked) continue;
				// Wrapper for Viewport Quest Line is City_NA_GuardPointer_Viewport. Its FULL
				// name is the internal wrapper title, and the walk can find no state-1
				// objective, so the old replacement never ran and the HUD published the
				// wrapper. The player-facing line is the displayed objective, such as
				// "Talk to the bartender at Viewport". Targets come from that same
				// objective so destination and OFF PLANET follow the activity.
				if ((row.tracked || wrapper) && (!PlayerFacingText(row.objective) || row.locIds.empty()) && objs && oc > 0 && oc < 256) {
					const auto use = oc < static_cast<std::uint32_t>(kMaxObjectives) ? oc : static_cast<std::uint32_t>(kMaxObjectives);
					void* best = nullptr;
					std::string bestText;
					int bestRank = 99;
					for (std::uint32_t i = 0; i < use; ++i) {
						void* obj = ReadSlot(objs, i);
						if (!obj) continue;
						const auto shown = ReadU32(obj, kObjState);
						if (!DisplayedObjectiveState(shown)) continue;
						const int rank = ActiveDisplayedState(shown) ? 0 : 1;
						if (rank > bestRank) continue;
						std::string text = ObjectiveText(quest, obj);
						if (!PlayerFacingText(text)) continue;
						best = obj;
						bestText = std::move(text);
						bestRank = rank;
						if (rank == 0) break;
					}
					if (best && !bestText.empty()) {
						if (!PlayerFacingText(row.objective)) row.objective = bestText;
						// Only fill locations when the active walk found none. A completed
						// displayed objective must not replace an active destination.
						if (row.locIds.empty()) {
							CollectTargetLocs(quest, best, cache, row.locIds, row.poi, row.matchSrc, a_snap.bodyName, a_snap.stationName, a_snap.bodyId, a_snap.stationId, orbitalKw, row.orbital, row.surface, planetKw, moonKw, row.destPlace, row.destBody, row.destSystem);
						}
					}
				}
				// Mission Log hides "Wrapper for ..." and lists the objective under Activities.
				if (wrapper) {
					row.group = 2;
					if (PlayerFacingText(row.objective)) row.name = row.objective;
					else row.name.clear();
				}
				if (!PlayerFacingText(row.name)) row.name.clear();
				// Activities with no FULL name are listed in the Mission Log by objective text.
				// A tracked quest with no FULL name still needs a player-facing line on the pin.
				if (row.name.empty()) {
					if ((row.group == 2 || row.tracked) && PlayerFacingText(row.objective)) row.name = row.objective;
					else if (!row.tracked) continue;
				}
				// Never publish an internal wrapper title, even for the tracked pin.
				if (row.name.empty() || !PlayerFacingText(row.name)) continue;
				if (playerOrbital && a_snap.stationId != 0) row.local = ChainHas(row.locIds, a_snap.stationId);
				else row.local = row.surface;
				// On a planet or moon surface, an orbital station such as The Eye is not local
				// even though its parent chain still contains the planet.
				if (row.local) ++a_snap.localN;
				a_snap.mlQuests.push_back(row);
				if (row.tracked && !row.local) {
					a_snap.trackedOff = true;
					a_snap.trackedName = row.name;
					a_snap.trackedLocal = false;
					a_snap.trackedId = row.id;
					a_snap.trackedObj = row.objective;
					a_snap.trackedDest = !row.destBody.empty() ? row.destBody : row.destPlace;
				} else if (row.tracked && a_snap.trackedName.empty()) {
					a_snap.trackedName = row.name;
					a_snap.trackedLocal = row.local;
					a_snap.trackedId = row.id;
					a_snap.trackedObj = row.objective;
					a_snap.trackedDest = !row.destBody.empty() ? row.destBody : row.destPlace;
				}
				if (!row.local && !row.tracked) continue;
				// HUD card stays capped. Mission Log already copied this row, so the
				// walk continues after the HUD list is full.
				if (kept < kMaxQuests) {
					a_snap.quests.push_back(row);
					++kept;
				} else if (row.tracked) {
					// The HUD list is capped, but the tracked quest must stay on it
					// or the pin has no snapshot row when the provider title is empty.
					bool placed = false;
					for (auto it = a_snap.quests.rbegin(); it != a_snap.quests.rend(); ++it) {
						if (!it->tracked) {
							*it = row;
							placed = true;
							break;
						}
					}
					if (!placed && !a_snap.quests.empty()) a_snap.quests.back() = row;
				}
			}
			return true;
		}

		// Purpose: true only for the player. NPC cell traffic must not dirty the snapshot.
		// Inputs: actor pointer from ActorCellChangeEvent. Outputs: true for form 0x14 or the player singleton.
		bool IsPlayerActor(void* a_actor)
		{
			if (!a_actor) return false;
			void* player = SingPtr(kIdPlayerSingleton);
			if (player && a_actor == player) return true;
			return ReadU32(a_actor, kFormId) == kPlayerFormId;
		}

		class CellSink final : public RE::BSTEventSink<RE::ActorCellChangeEvent::Event>
		{
		public:
			RE::BSEventNotifyControl ProcessEvent(const RE::ActorCellChangeEvent::Event& a_event,
				RE::BSTEventSource<RE::ActorCellChangeEvent::Event>*) override
			{
				void* actor = nullptr;
#if defined(_MSC_VER)
				__try {
					actor = a_event.actor.get();
				} __except (EXCEPTION_EXECUTE_HANDLER) {
					actor = nullptr;
				}
#else
				actor = a_event.actor.get();
#endif
				if (IsPlayerActor(actor)) MarkDirty();
				return RE::BSEventNotifyControl::kContinue;
			}
		};

		// Quest events only mark the snapshot dirty. The payload is not read.
		struct QuestNote {};
		class QuestSink final : public RE::BSTEventSink<QuestNote>
		{
		public:
			RE::BSEventNotifyControl ProcessEvent(const QuestNote&, RE::BSTEventSource<QuestNote>*) override
			{
				MarkDirty();
				return RE::BSEventNotifyControl::kContinue;
			}
		};

		void* CallEventSource(std::uint64_t a_id)
		{
			using Fn = void* (*)();
			const Fn fn = FnOf<Fn>(a_id);
			if (!fn) return nullptr;
#if defined(_MSC_VER)
			__try {
				return fn();
			} __except (EXCEPTION_EXECUTE_HANDLER) {
				return nullptr;
			}
#else
			return nullptr;
#endif
		}

		void RegisterQuestSource(std::uint64_t a_id, QuestSink* a_sink, const char* a_name)
		{
			if (!IdReady(a_id)) {
				REX::WARN("planet quests: {} source id missing", a_name);
				return;
			}
			void* raw = CallEventSource(a_id);
			if (!raw) {
				REX::WARN("planet quests: {} source is null", a_name);
				return;
			}
			reinterpret_cast<RE::BSTEventSource<QuestNote>*>(raw)->RegisterSink(a_sink);
			REX::INFO("planet quests: {} sink registered", a_name);
		}
	}

	void MarkDirty() noexcept
	{
		g_dirty.store(true, std::memory_order_release);
	}

	void RegisterCellSink()
	{
		if (g_sinkOnce) return;
		try {
			if (!IdReady(kIdCellChangeSource)) {
				REX::WARN("planet quests: ActorCellChangeEvent source id missing");
				return;
			}
			auto* src = RE::ActorCellChangeEvent::Event::GetEventSource();
			if (!src) {
				REX::WARN("planet quests: ActorCellChangeEvent source is null");
				return;
			}
			static CellSink sink;
			src->RegisterSink(&sink);
			REX::INFO("planet quests: ActorCellChangeEvent sink registered");
			static QuestSink questSink;
			RegisterQuestSource(kIdQuestStageSource, &questSink, "TESQuestStageEvent");
			RegisterQuestSource(kIdQuestStartStopSource, &questSink, "TESQuestStartStopEvent");
			// Verified on Starfield.exe 1.16.244: Papyrus Quest.IsActive reads bit 11
			// of the flags at quest+0x114. Quest.SetActive writes that bit and then
			// calls the TESQuestEvent notify at RVA 0xCF2750. QuestStatus is not on
			// that path. Both sinks stay registered. DataMenu close also marks dirty
			// in case the menu toggle reaches the HUD before this event is delivered.
			RegisterQuestSource(kIdQuestStatusSource, &questSink, "QuestStatus");
			RegisterQuestSource(kIdQuestEventSource, &questSink, "TESQuestEvent");
			// Set only after the cell sink is registered, so a failed first attempt can retry.
			g_sinkOnce = true;
		} catch (...) {
			REX::WARN("planet quests: event sink registration failed");
		}
	}

	std::string TakePush()
	{
		const bool dirty = g_dirty.exchange(false, std::memory_order_acq_rel);
		if (!dirty) return g_havePending ? g_pending : std::string{};
		g_sehFault = false;
		Snap snap;
		if (!Build(snap)) {
			// Missing player or ids: wait for the next real event. Do not re-dirty every HUD frame.
			const char* why = snap.skip ? snap.skip : "build failed";
			if (!g_lastSkip || std::strcmp(g_lastSkip, why) != 0) {
				g_lastSkip = why;
				REX::WARN("planet quests: skipped ({})", why);
			}
			return g_havePending ? g_pending : std::string{};
		}
		g_lastSkip = nullptr;
		{
			const std::string ml = EncodeMissionLog(snap);
			if (ml != g_mlLast) {
				g_mlLast = ml;
				g_mlRev.fetch_add(1, std::memory_order_acq_rel);
			}
		}
		const std::string text = Encode(snap);
		if (text == g_last) {
			g_pending.clear();
			g_havePending = false;
			return {};
		}
		g_pending = text;
		g_havePending = true;
		const char* place = !snap.stationName.empty() ? snap.stationName.c_str()
			: (!snap.bodyName.empty() ? snap.bodyName.c_str() : "(none)");
		std::string line = place;
		line += " scanned=";
		line += std::to_string(snap.scanned);
		line += " local=";
		line += std::to_string(snap.localN);
		line += " trackedOff=";
		line += snap.trackedOff ? "1" : "0";
		if (!snap.trackedName.empty()) {
			line += " tracked=";
			line += snap.trackedName;
			line += snap.trackedLocal ? " local=1" : " local=0";
			// Temporary activation diagnosis. One line when the tracked summary changes.
			line += " id=";
			line += std::to_string(snap.trackedId);
			line += " obj=";
			line += snap.trackedObj;
			line += " dest=";
			line += snap.trackedDest.empty() ? "-" : snap.trackedDest;
		}
		if (snap.skip) {
			line += " note=";
			line += snap.skip;
		}
		if (line != g_lastLog) {
			g_lastLog = line;
			REX::INFO("planet quests: {}", line);
			std::string matched = "matched";
			int shown = 0;
			for (const auto& q : snap.quests) {
				if (!q.local) continue;
				if (shown >= 10) {
					matched += " ...";
					break;
				}
				matched += shown ? "; " : " ";
				matched += q.name;
				matched += " (";
				matched += q.matchSrc.empty() ? "none" : q.matchSrc;
				matched += ")";
				++shown;
			}
			if (shown == 0) matched += " none";
			REX::INFO("planet quests: {}", matched);
		}
		return g_pending;
	}

	void NoteSent()
	{
		if (!g_havePending) return;
		g_last = g_pending;
		g_pending.clear();
		g_havePending = false;
	}

	std::string MissionLogPayload()
	{
		return g_mlLast;
	}

	std::uint32_t MissionLogRev() noexcept
	{
		return g_mlRev.load(std::memory_order_acquire);
	}
}
