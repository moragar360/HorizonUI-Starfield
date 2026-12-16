// Purpose: node-only check of tools/check_fomod_notices.js for the font
// notices (no PowerShell, no pack). Builds an in-memory zip listing from the
// repo notice files and proves the check needs CC0-HorizonAerospace.txt and
// OFL-HorizonStellar.txt in Core and in the Font module, refuses changed
// bytes, and refuses a packed font source file or any Nasalization file.
// Inputs: repo files. Writes nothing.
// Run: node tests/font_notices_test.js
// Author: Moragar. Last modified: 2026-12-15.
"use strict";
const fs = require("fs");
const path = require("path");
const { checkEntries } = require("../tools/check_fomod_notices");
const root = path.join(__dirname, "..");

let failed = 0, passed = 0;
function expect(cond, msg) {
	if (cond) { passed++; console.log("ok  " + msg); return; }
	failed++;
	console.error("FAIL " + msg);
}
const file = (rel) => fs.readFileSync(path.join(root, rel));
const fonts = "Interface/HorizonUI/fonts/";
function goodEntries() {
	const e = new Map();
	const plug = "00 Core/SFSE/Plugins/HorizonUI/";
	e.set(plug + "LICENSE", file("LICENSE"));
	e.set(plug + "EXCEPTIONS", file("EXCEPTIONS"));
	e.set(plug + "COMMONLIBSF-COPYING", file("packaging/notices/COMMONLIBSF-COPYING"));
	e.set(plug + "COMMONLIBSF-EXCEPTIONS", file("packaging/notices/COMMONLIBSF-EXCEPTIONS"));
	e.set(plug + "THIRD-PARTY-NOTICES.txt", file("packaging/notices/THIRD-PARTY-NOTICES.txt"));
	e.set(plug + "SOURCE.txt", Buffer.from("Commit: " + "a".repeat(40) + "\n"));
	const notices = {
		"OFL-Exo2.txt": fonts + "exo2/OFL.txt",
		"OFL-Roboto.txt": "packaging/notices/OFL-Roboto.txt",
		"OFL-Saira.txt": fonts + "saira/OFL.txt",
		"OFL-HorizonStellar.txt": "packaging/notices/OFL-HorizonStellar.txt",
		"OFL-TitilliumWeb.txt": fonts + "titilliumweb/OFL.txt",
		"CC0-HorizonAerospace.txt": "packaging/notices/CC0-HorizonAerospace.txt",
	};
	for (const [n, rel] of Object.entries(notices)) e.set("00 Core/Interface/HorizonUI/" + n, file(rel));
	for (const n of ["OFL-Saira.txt", "OFL-HorizonStellar.txt", "OFL-TitilliumWeb.txt", "CC0-HorizonAerospace.txt"]) {
		e.set("01 Horizon Font/Interface/HorizonUI/" + n, file(notices[n]));
	}
	e.set("01 Horizon Font/Interface/fonts_horizon.swf", file(fonts + "fonts_horizon.swf"));
	for (const n of ["00 Core/SFSE/Plugins/HorizonUI.dll", "00 Core/Interface/hudmenu.gfx", "00 Core/Interface/hudmenu_lrg.gfx"]) {
		e.set(n, Buffer.from("x"));
	}
	e.set("fomod/ModuleConfig.xml", file("fomod/ModuleConfig.xml"));
	return e;
}

const base = checkEntries(goodEntries());
expect(base.length === 0, "a zip with every notice passes" + (base.length ? ": " + base.join("; ") : ""));
for (const where of ["00 Core", "01 Horizon Font"]) {
	for (const n of ["CC0-HorizonAerospace.txt", "OFL-HorizonStellar.txt"]) {
		const e = goodEntries();
		e.delete(where + "/Interface/HorizonUI/" + n);
		const f = checkEntries(e);
		expect(f.some((x) => x === "missing " + where + "/Interface/HorizonUI/" + n), where + " without " + n + " is refused");
		const e2 = goodEntries();
		e2.set(where + "/Interface/HorizonUI/" + n, Buffer.concat([file(n.startsWith("CC0") ? "packaging/notices/CC0-HorizonAerospace.txt" : "packaging/notices/OFL-HorizonStellar.txt"), Buffer.from("x")]));
		expect(checkEntries(e2).some((x) => x === "bytes differ: " + where + "/Interface/HorizonUI/" + n), where + " with a changed " + n + " is refused");
	}
}
for (const bad of [
	"01 Horizon Font/Interface/HorizonUI/fonts/nasal/Nasal.otf",
	"01 Horizon Font/Interface/HorizonUI/fonts/horizon-aerospace/HorizonAerospace.otf",
	"01 Horizon Font/Interface/HorizonUI/fonts/orbitron/Orbitron-Variable.ttf",
	"01 Horizon Font/Interface/HorizonUI/fonts/horizon-stellar/HorizonStellar-Variable.ttf",
	"00 Core/Interface/Nasalization-Rg.otf",
]) {
	const e = goodEntries();
	e.set(bad, Buffer.from("x"));
	expect(checkEntries(e).length > 0, "a packed " + path.basename(bad) + " is refused");
}
const cc0 = file("packaging/notices/CC0-HorizonAerospace.txt").toString("utf8");
expect(!/SIL Open Font License/.test(cc0.split("\n").slice(0, 12).join("\n")) && /CC0 1\.0 Universal/.test(cc0),
	"the CC0 notice is not an OFL text");
const ofl = file("packaging/notices/OFL-HorizonStellar.txt").toString("utf8").replace(/\r\n/g, "\n");
const up = file(fonts + "orbitron/OFL.txt").toString("utf8").replace(/\r\n/g, "\n");
expect(ofl.endsWith(up), "OFL-HorizonStellar.txt ends with the upstream Orbitron OFL, unchanged");
expect(/Matt McInerney/.test(ofl) && /Reserved Font Name/.test(ofl) && /not endorsed by the original author/.test(ofl),
	"OFL-HorizonStellar.txt credits Matt McInerney and keeps the RFN line");

if (failed) {
	console.error("\n" + failed + " failed, " + passed + " passed");
	process.exit(1);
}
console.log("\n" + passed + " passed");
