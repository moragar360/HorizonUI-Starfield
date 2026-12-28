#pragma once

// Single source for the HorizonUI.dll file version and product version.
// res/HorizonUI.rc.in includes this header, and the plugin logs and sends the same
// string (or the version resource that this header produced). Do not copy the
// numbers into the resource script or into a log line.
// Product version matches the file version (0.44.4.0). The settings-schema string
// in the plugin (HZF::kVersion, "0.43.5.0" since 2026-11-23 for the new [Scanner] ScanReach; "0.43.3.0" from 2026-11-19, was "0.42.0") is a separate value: preset age and the
// update backup compare against that, not against this file version.
// 2026-12-27: file, product, movie stamps, F11 header, FOMOD and the default.ini header read 0.44.4.0.
// 2026-12-24: file, product, movie stamps, F11 header, FOMOD and the default.ini header read 0.44.3.2.
// 2026-12-23: file, product, movie stamps, F11 header, FOMOD and the default.ini header read 0.44.3.1.
// 2026-12-23: file, product, movie stamps, F11 header, FOMOD and the default.ini header read 0.44.3.0.
// 2026-12-13: file, product, movie stamps, F11 header, FOMOD and the default.ini header read 0.44.2.0.
// 2026-12-04: file, product, movie stamps, F11 header, FOMOD and the default.ini header read 0.44.1.0.
// 2026-11-28: those same labels read 0.44.0.0.
// The settings schema stays 0.43.5.0, so presets and user.ini are not marked older.
// Keys added after that schema still default when they are missing: TargetAnchor value 2 is Line End
// (0 is Crosshair, 1 is Follow target). Only Line End places the card on that point.
// Crosshair and Follow Target keep their own points. When the vanilla circle is showing for those two, the leader line is hidden so it does not end away from the card. ObjectRingColor 0 is vanilla, 1 is the HUD accent.
// Values after 1 are the Accent Color swatches in that same order, with Custom last.
// ObjectRingCustomColor is the #RRGGBB used when that Custom swatch is selected.
// Empty after trim clears a color that was already accepted (built-in accent, not AccentHex).
// An invalid value such as #GG0000 keeps the last good color.
// The ring is recolored when the choice or the hex changes, or when the ring appears, not every frame.
// 2026-11-25: TESTONLY 0.43.5.0 on test/0.43.5-all (Quick Menu, message card, scanner). File, product, movie stamps, F11 header, default.ini and
// preset Version read 0.43.5.0. The settings schema is 0.43.5.0 because of SCAN REACH (presets saved before show "Made for an older version"; every
// setting still carries over). New Quick Menu keys default with Extended Mode off.
// 2026-11-22: every version label was bumped to 0.43.4.0 for the 0.43.4 release (user request): file and product
// version, movie build stamps (HUD, scanner, Comms, scope), F11 header, default ini header, preset Version. The settings
// schema stays 0.43.3.0 (no new settings), so presets saved in 0.43.3 are not marked as older and user.ini is not re-backed up.
// 2026-11-18: every version label was aligned to 0.43.3.0 at the user's request (file and product version,
// movie build stamps, F11 header, FOMOD, docs). That is lower than the earlier internal test labels
// 0.43.3.1 / 0.43.3.2; the history below keeps those labels.
// 0.43.3.1-alpha (internal label) is unreleased. It adds the scanner highlight area setting (ScanHighlightArea),
// the hazard card soak-direction green, remapped controller keycaps and the lock level on prompt labels,
// on top of the unreleased 0.43.3.0 work: the Hazard Status card, quest log text wrap (QuestsWidth,
// QuestsMaxHeight, QuestsWrap), two-line weapon names, and the loot-card red bar fix.
// 0.43.2.0-alpha added Hide watch while scanning and the moved-watch fixes.
// 0.43.1.0-alpha added the lower-left watch and the center-reticle rule.
// The default name hover changed to Compact (one line). Full is in F11, CARDS.
// VitalsBars compact uses the COMPACT MODE card (boost, health, and oxygen). Full stays the default.
// ARRANGE lists that merged card whenever COMPACT MODE or VitalsBars compact is on.
// The merged card follows JetpackRule, VitalsRule, and JetpackAutoHide.
// [UI] StartupIntro=1 plays the welcome splash after a save load only. 0 turns it off.
// F11 > EFFECTS > WELCOME INTRO writes that same key. The ini key still works.
// The wordmark is measured and centered, the preset line uses the loaded preset, and a hidden boost row closes up.
// The compact name pill draws the name in the text accent. A steal prompt draws that name in red. Verbs on that pill stay whole.
// SCANNER and COMMS start with the module card folded every time F11 opens. The chevron still opens it.
// The splash shows the wordmark, one star sweep of about 2 seconds, then the preset line, and ends at about 6 seconds.
// A listed session clear that matches nothing leaves every stored row intact.
// Moragar's Choice is preset/HorizonUI.moragars-choice.ini. [Comms] HzRev stays 0.
// Last modified: 2026-11-14.
// Performance diagnostics (off by default) live under [Debug] PerfDiag / PerfMode / PerfDump / PerfDumpWait / PerfSettleMs / PerfScan.
// They do not change the file version or the settings schema.

#define HZ_FILE_VERSION_MAJOR 0
#define HZ_FILE_VERSION_MINOR 44
#define HZ_FILE_VERSION_PATCH 4
#define HZ_FILE_VERSION_BUILD 0
#define HZ_FILE_VERSION_STR "0.44.4.0"

// 0.43.2.0: 0 is the release state. 1 writes the verbose HUD-message trace (the
// "hud message:" line and the Comms movie queue as "comms msg:" lines). The card
// backup (the queue, Poll, hzcCardPush, and the one-line "comms reaction:" status)
// stays compiled either way. The settings schema above is not this switch.
#define HZ_COMMS_MSG_LOG 0

// 0.43.2.0: 0 is the release state. 1 logs every ShowHUDMessageEvent as
// "hud capture:" with no text filter. It is independent of HZ_COMMS_MSG_LOG.
#define HZ_HUD_MSG_CAPTURE 0

// The resource compiler defines RC_INVOKED. Keep this header free of C++ there.
#if !defined(RC_INVOKED) && defined(__cplusplus)
#include <string>

// Purpose: accept a 4-part numeric file version (major.minor.patch.build).
// Inputs: a version string with no leading v. Outputs: true when it is four
// numeric parts. Dependencies: none.
// Last modified: 2026-10-24.
inline bool HzFileVersionOk(const std::string& a_s)
{
	if (a_s.size() < 7 || a_s.size() > 32) return false;
	int dots = 0;
	bool digit = false;
	for (unsigned char c : a_s) {
		if (c >= '0' && c <= '9') { digit = true; continue; }
		if (c == '.' && digit) { ++dots; digit = false; continue; }
		return false;
	}
	return digit && dots == 3;
}
#endif
