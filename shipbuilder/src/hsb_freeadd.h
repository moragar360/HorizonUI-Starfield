#pragma once

// Purpose: Free Add snap gate for the ship builder. After a Free Add select, native
//    select recenters the cursor over the ship. The first follow from that recentered
//    point can set the snap byte and attach a part the player meant to leave loose.
//    This gate ignores that snap until the player moves the mouse. Attach mode, where
//    Add opened on a snap and the attach target is not -1, is left alone.
// Inputs: the attach target and snap byte read from the editor view, and raw mouse
//    motion. Outputs: whether the snap byte should be cleared.
// Dependencies: none. No timer, no poll, no per-frame Horizon work. The game's own
//    select and follow calls are the only times the gate runs.
// Author: Moragar. Last modified: 2026-12-23.

#include <atomic>
#include <cstddef>
#include <cstdint>

namespace hsb {

// 3D view fields from the 1.16.244 findings. Editor +0x48F4 is the same attach target.
inline constexpr std::uintptr_t kViewFromEditor = 0x3E10;
inline constexpr std::uintptr_t kViewModule = 0xAD0;
inline constexpr std::uintptr_t kViewAttach = 0xAE4;
inline constexpr std::uintptr_t kViewSnap = 0xB10;
inline constexpr int kViewIndexCap = 4096;

// Starfield.exe 1.16.244.0 RVAs. The hook installs only when the recenter call site
// at kSelectRecenterCall is a near call to kRecenter.
inline constexpr std::uintptr_t kSelectRva = 0x4B8980;
inline constexpr std::uintptr_t kSelectRecenterCall = 0x4B8ACD;
inline constexpr std::uintptr_t kRecenterRva = 0x25561B0;
inline constexpr std::uintptr_t kFollowRva = 0x4C86C0;
inline constexpr std::uintptr_t kSnapRva = 0x488C10;

// Exact 1.16.244.0 bytes. Select is stolen through push r14 (14 bytes). Follow's
// first four instructions are only 13 bytes, short of the 14-byte jump, so the
// steal runs through cmp dword ptr [rcx+0xAD0], -1 (20 bytes). Neither span has
// a RIP-relative instruction.
inline constexpr std::uint8_t kSelectPrologue[] = {
	0x48, 0x89, 0x5C, 0x24, 0x08, 0x48, 0x89, 0x6C, 0x24, 0x18, 0x56, 0x57, 0x41, 0x56
};
inline constexpr std::size_t kSelectSteal = 14;
inline constexpr std::uint8_t kFollowPrologue[] = {
	0x48, 0x89, 0x5C, 0x24, 0x18, 0x57, 0x48, 0x83, 0xEC, 0x30, 0x48, 0x8B, 0xD9,
	0x83, 0xB9, 0xD0, 0x0A, 0x00, 0x00, 0xFF
};
inline constexpr std::size_t kFollowSteal = 20;
inline constexpr std::uint8_t kRecenterCallBytes[] = { 0xE8, 0xDE, 0xD6, 0x09, 0x02 };

struct FreeAddGate
{
	// Select and follow run on the game thread. Raw motion clears the gate on the
	// window thread, so the flag is atomic. No lock and no wait.
	std::atomic<bool> suppress{ false };

	// Purpose: a select just finished. Free Add (attach target -1) ignores the snap
	//    that the recenter can raise. Any other attach target is Attach mode and
	//    leaves the snap alone.
	void OnSelectEnd(int attachTarget)
	{
		suppress.store(attachTarget < 0, std::memory_order_release);
	}

	// Purpose: the player moved the mouse. The next snap is theirs.
	void OnPlayerMove()
	{
		suppress.store(false, std::memory_order_release);
	}

	[[nodiscard]] bool IgnoreSnap() const
	{
		return suppress.load(std::memory_order_acquire);
	}
};

// Purpose: true when value is -1 or a module index the view can hold.
inline bool ViewIndexOk(int value)
{
	return value == -1 || (value >= 0 && value < kViewIndexCap);
}

// Purpose: read a little-endian int32 from a byte view. Inputs: bytes and offset.
// Outputs: the int, or 0 when the span is short. Used by the host test and the hook.
inline int ReadI32(const std::uint8_t* bytes, std::size_t n, std::uintptr_t at)
{
	if (!bytes || at + 4 > n) return 0;
	return static_cast<int>(static_cast<std::uint32_t>(bytes[at]) |
		(static_cast<std::uint32_t>(bytes[at + 1]) << 8) |
		(static_cast<std::uint32_t>(bytes[at + 2]) << 16) |
		(static_cast<std::uint32_t>(bytes[at + 3]) << 24));
}

// Purpose: true when bytes look like the editor's 3D view: module index, attach
//    target, and snap byte all in range.
inline bool LooksLikeView(const std::uint8_t* bytes, std::size_t n)
{
	if (!bytes || n < kViewSnap + 1) return false;
	const int module = ReadI32(bytes, n, kViewModule);
	const int attach = ReadI32(bytes, n, kViewAttach);
	const auto snap = bytes[kViewSnap];
	return ViewIndexOk(module) && ViewIndexOk(attach) && (snap == 0 || snap == 1);
}

// Purpose: true when bytes look like the ship editor object that owns the view.
inline bool LooksLikeEditor(const std::uint8_t* bytes, std::size_t n)
{
	if (!bytes || n < kViewFromEditor + kViewSnap + 1) return false;
	if (!LooksLikeView(bytes + kViewFromEditor, n - kViewFromEditor)) return false;
	const int editorAttach = ReadI32(bytes, n, 0x48F4);
	const int viewAttach = ReadI32(bytes, n, kViewFromEditor + kViewAttach);
	return editorAttach == viewAttach;
}

// Purpose: length of one simple x64 prologue instruction, or 0 when the bytes are
//    not a form this hook will steal. Relative calls and jumps are refused: moving
//    them needs a relocation this installer does not do.
// Inputs: code bytes and how many remain. Outputs: instruction length, or 0.
inline std::size_t PrologueLen(const std::uint8_t* code, std::size_t n)
{
	if (!code || n < 1) return 0;
	const std::uint8_t b0 = code[0];
	// push rbx/rbp/rsi/rdi, or rex push r12-r15
	if (b0 == 0x53 || b0 == 0x55 || b0 == 0x56 || b0 == 0x57) return 1;
	if (n >= 2 && b0 == 0x41 && code[1] >= 0x54 && code[1] <= 0x57) return 2;
	// mov [rsp+disp8], rbx/rbp/rsi/rdi
	if (n >= 5 && b0 == 0x48 && code[1] == 0x89 && (code[2] & 0xC7) == 0x44 && code[3] == 0x24) return 5;
	// sub rsp, imm8
	if (n >= 4 && b0 == 0x48 && code[1] == 0x83 && code[2] == 0xEC) return 4;
	// sub rsp, imm32
	if (n >= 7 && b0 == 0x48 && code[1] == 0x81 && code[2] == 0xEC) return 7;
	// mov rax, rsp / mov r11, rsp
	if (n >= 3 && b0 == 0x48 && code[1] == 0x8B && code[2] == 0xC4) return 3;
	if (n >= 3 && b0 == 0x4C && code[1] == 0x8B && code[2] == 0xDC) return 3;
	// mov r64, r64. A memory form can be RIP-relative, so only mod=11 is stolen.
	if (n >= 3 && b0 == 0x48 && code[1] == 0x8B && (code[2] >> 6) == 3) return 3;
	// cmp dword ptr [reg+disp32], imm8. Follow uses this for [rcx+0xAD0].
	if (n >= 7 && b0 == 0x83 && (code[1] >> 6) == 2 && ((code[1] >> 3) & 7) == 7 && (code[1] & 7) != 4) return 7;
	return 0;
}

// Purpose: true when the bytes at code match the verified prologue.
inline bool BytesEqual(const std::uint8_t* got, const std::uint8_t* want, std::size_t n)
{
	if (!got || !want) return false;
	for (std::size_t i = 0; i < n; ++i) {
		if (got[i] != want[i]) return false;
	}
	return true;
}

// Purpose: the view Add select acts on. rdx is editor**, so the editor is *rdx
//    and the view is editor+0x3E10. Inputs: rdx and the editor pointer read from
//    it. Outputs: the view, or 0 when either pointer is null.
inline std::uintptr_t ViewFromSelect(const void* editorSlot, std::uintptr_t editor)
{
	if (!editorSlot || !editor) return 0;
	return editor + kViewFromEditor;
}

// Purpose: arm the Free Add gate only after a successful select whose attach
//    target is still unset. A false return, or Attach mode, leaves the snap alone.
inline bool FreeAddSelectArms(bool selectReturned, int attachTarget)
{
	return selectReturned && attachTarget < 0;
}

// Purpose: how many prologue bytes to steal so a 14-byte jump fits, or 0 when the
//    opening is not a straight prologue.
inline std::size_t StealLen(const std::uint8_t* code, std::size_t n)
{
	std::size_t got = 0;
	while (got < 14) {
		const std::size_t one = PrologueLen(code + got, n - got);
		if (one == 0 || got + one > n) return 0;
		got += one;
	}
	return got;
}

// Purpose: true when a near call at `at` targets `want`.
// Inputs: module bytes, size, call RVA, target RVA. Outputs: true on E8 rel32 match.
inline bool CallTargets(const std::uint8_t* image, std::size_t n, std::uintptr_t at, std::uintptr_t want)
{
	if (!image || at + 5 > n || image[at] != 0xE8) return false;
	const auto rel = ReadI32(image, n, at + 1);
	const auto dest = static_cast<std::intptr_t>(at + 5) + rel;
	return dest >= 0 && static_cast<std::uintptr_t>(dest) == want;
}

}  // namespace hsb
