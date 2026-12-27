#pragma once

// Crew Phase 1 snapshot (Horizon UI 0.45.0).
// Purpose: one menu-open snapshot for the Horizon crew roster.
// The native destination builder is not called. Live 1.16.244 checks showed
// ShipCrewAssignData unconstructed until the native assign path runs, and the
// builder mutates native assign state. Capacities stay omitted.
// Inputs: ShipCrewMenu AdvanceFrame after the menu opens.
// Outputs: #crew1 text for hzcrSnapshot. Empty when nothing should be sent.
// Dependencies: TESForm LookupByID for identity keys. No poll, no HUD-frame walk.
// Author: Moragar. Last modified: 2026-12-26.

#include <cstdint>
#include <string>

namespace hzcr
{
	// Purpose: identity key for later presets. Never uses a display name.
	// Plugin forms: plugin filename + local FormID. Created refs: FF + FormID.
	// Inputs: form id. Outputs: key, or empty when the form cannot be resolved.
	std::string IdentityKey(std::uint32_t a_formId);

	// Purpose: build the fail-safe Phase 1 snapshot once per menu open.
	// Does not walk actors, does not call the assign builder, does not invent slot cost.
	// Inputs: none. Outputs: snapshot text. Dependencies: none on the HUD path.
	std::string BuildSnapshot();
}
