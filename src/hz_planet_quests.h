#pragma once

// Planet Quests snapshot (Horizon UI 0.45.0).
// Purpose: build the local quest list for the current planet, moon, or station
// from verified Starfield 1.16.244 engine reads, and push it to the HUD only
// when the snapshot changes.
// Inputs: HUD AdvanceFrame after the existing 3 s ready gate; dirty flags from
// save load, HUD ready, DataMenu close, ActorCellChangeEvent, and the verified
// quest event sources. TESQuestEvent fires when the active quest flag changes.
// Outputs: one HUD Invoke of hzPlanetQuests when the snapshot text changes.
// Dependencies: Address Library IDs verified against Starfield.exe 1.16.244.
// Author: Moragar. Last modified: 2026-12-24.
// Singleton IDs 922868 and 937572 are storage slots, not getter functions.

#include <cstdint>
#include <string>

namespace hzpq
{
	// Purpose: mark the snapshot stale. Safe from event sinks.
	// Inputs: none. Outputs: dirty flag set. Dependencies: none.
	void MarkDirty() noexcept;

	// Purpose: register the verified cell and quest event sinks once.
	// Inputs: none. Outputs: sinks registered or a log line on failure.
	// Dependencies: Address Library IDs 64106, 64160, 64162, 68395, 68396.
	void RegisterCellSink();

	// Purpose: rebuild when dirty. Returns the snapshot text only when it changed
	// or when a previous HUD invoke has not been acknowledged yet.
	// Call only from the HUD AdvanceFrame after the 3 s ready gate.
	// Inputs: none. Outputs: snapshot to send, or empty when nothing should be sent.
	// Dependencies: verified 1.16.244 reads.
	std::string TakePush();

	// Purpose: record that HudInvoke("hzPlanetQuests") accepted the last TakePush text.
	// Inputs: none. Outputs: last-sent snapshot committed. A failed invoke must not call this.
	// Dependencies: TakePush.
	void NoteSent();

	// Purpose: last Mission Log location index from the same Planet Quests walk.
	// Inputs: none. Outputs: ml1 payload, or empty when no successful walk has finished.
	// Dependencies: TakePush / Build. Does not start a second TESQuest walk.
	std::string MissionLogPayload();

	// Purpose: revision of MissionLogPayload. Increments when the ml1 text changes.
	// Inputs: none. Outputs: generation counter. Dependencies: TakePush / Build.
	std::uint32_t MissionLogRev() noexcept;
}
