// Purpose: the pack entry builds the FontLib, checks coverage against the SWF
// it just wrote, and fails on a trait-collision or compiled-ABC hit. This test
// reads the scripts and proves a missing movie directory fails the ABC check.
// It does not zip a FOMOD and does not run ffdec.
// Run: node tests/pack_gate_test.js
// Author: Moragar. Last modified: 2026-11-28.
"use strict";
const fs = require("fs");
const os = require("os");
const path = require("path");
const { spawnSync } = require("child_process");

const root = path.join(__dirname, "..");
let failed = 0, passed = 0;
function expect(cond, msg) {
	if (cond) { passed++; console.log("ok  " + msg); return; }
	failed++;
	console.error("FAIL " + msg);
}
function rd(rel) {
	return fs.readFileSync(path.join(root, rel), "utf8").replace(/\r\n/g, "\n");
}

const pack = rd("tools/pack.ps1");
const build = rd("tools/build_fonts_horizon.ps1");
const gate = rd("tools/pack_gate.ps1");
const swf = rd("tests/lib/swf_font.js");
const trait = rd("tests/as_trait_collision_test.js");

expect(/build_fonts_horizon\.ps1/.test(pack) && /pack_gate\.ps1/.test(pack) && /-RequireMovies/.test(pack),
	"pack.ps1 builds the font SWF and requires the movie gate");
expect(/instantiate_ofl_fonts\.py/.test(build) && /subset_exo2\.py/.test(build),
	"font build instantiates OFL faces and subsets Exo 2");
expect(/-replace/.test(build) && !/"[123]", \(Join-Path \$ttfDir "Exo2-/.test(build) && /Find-FontFlags/.test(build),
	"font build ffdec-replaces FontLib ids 10 11 12 16 and keeps Exo 2 ids 1 2 3 unchanged");
expect(/build_font_coverage\.js/.test(build) && /--check/.test(build) && /-Update/.test(build),
	"font build checks the committed table against the SWF and can refresh it");
expect(/as_trait_collision_test\.js/.test(gate) && /dump_abc_traits\.cjs/.test(gate) && /verify_compiled_swf\.js/.test(gate) && /--dir/.test(gate),
	"pack gate runs the trait test, the compiled ABC check, and the JPEXS SWF verify");
expect(/indexOf\("\/imp\/"\)/.test(trait), "trait test scans imp/ hosts");
expect(!/C:\\Users\\/.test(swf) && !/l10n_g/.test(swf), "swf_font.js has no personal or l10n_g path");
expect(/HORIZON_FONT_SWF/.test(swf) && /fonts_horizon\.swf/.test(swf),
	"swf_font.js uses HORIZON_FONT_SWF or the repo-relative SWF");

const empty = fs.mkdtempSync(path.join(os.tmpdir(), "horizon-nomovies-"));
const abc = spawnSync(process.execPath, [path.join(root, "tools", "dump_abc_traits.cjs"), "--dir", empty], {
	cwd: root, encoding: "utf8"
});
expect(abc.status !== 0 && /packed movie missing/.test(abc.stderr || ""),
	"compiled ABC check fails when the packed movies are missing");

const none = spawnSync(process.execPath, [path.join(root, "tools", "dump_abc_traits.cjs")], {
	cwd: root, encoding: "utf8"
});
expect(none.status === 2, "compiled ABC check rejects a missing movie path");

if (failed) {
	console.error("\n" + failed + " failed, " + passed + " passed");
	process.exit(1);
}
console.log("\n" + passed + " passed");
