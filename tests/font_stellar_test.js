// Purpose: Horizon Stellar, the SIL OFL 1.1 derivative of Orbitron. Proves the
// upstream Orbitron file is byte-for-byte unchanged, the derivative is rebuilt
// exactly by tools/build_horizon_stellar.py, no font-name record uses the
// Reserved Font Name "Orbitron", the weight axis and the Regular / SemiBold /
// Bold instances (SWF ids 10-12) are intact, no existing glyph or advance
// changed, and every non-CJK character of the 10 languages, Polish included,
// has a native glyph in each embedded weight.
// Inputs: repo files; Python 3 with fontTools (HORIZON_PYTHON, py, python3, or
// python). Writes nothing.
// Run: node tests/font_stellar_test.js
// Author: Moragar. Last modified: 2026-12-15.
"use strict";
const fs = require("fs");
const path = require("path");
const crypto = require("crypto");
const { spawnSync } = require("child_process");
const sfnt = require("./lib/sfnt_names");
const fc = require("./lib/font_cover");
const root = path.join(__dirname, "..");

let failed = 0, passed = 0;
function expect(cond, msg) {
	if (cond) { passed++; console.log("ok  " + msg); return; }
	failed++;
	console.error("FAIL " + msg);
}
function rd(rel) { return fs.readFileSync(path.join(root, rel), "utf8").replace(/\r\n/g, "\n"); }
function sha(rel) { return crypto.createHash("sha256").update(fs.readFileSync(path.join(root, rel))).digest("hex"); }
function findPython() {
	const tries = [];
	if (process.env.HORIZON_PYTHON) tries.push([process.env.HORIZON_PYTHON, []]);
	tries.push(["py", ["-3"]], ["python3", []], ["python", []]);
	for (const [exe, pre] of tries) {
		const r = spawnSync(exe, pre.concat(["-c", "import fontTools"]), { encoding: "utf8" });
		if (r.status === 0) return [exe, pre];
	}
	return null;
}

const ORB = "Interface/HorizonUI/fonts/orbitron/Orbitron-Variable.ttf";
const HS = "Interface/HorizonUI/fonts/horizon-stellar/HorizonStellar-Variable.ttf";
const UP_COPY = "Copyright 2018 The Orbitron Project Authors (https://github.com/theleagueof/orbitron), with Reserved Font Name: \"Orbitron\"";

expect(sha(ORB) === "f42db2dd16e642258e35782916eceb1dcdbea06fb958d77ad71dc5963587e8fd",
	"Orbitron-Variable.ttf is the unmodified upstream file (SHA-256)");
expect(/ORBITRON_SHA256 = "f42db2dd16e642258e35782916eceb1dcdbea06fb958d77ad71dc5963587e8fd"/.test(rd("tools/build_horizon_stellar.py")),
	"the build script pins the same source SHA-256");

// ---- Reserved Font Name ----
const buf = fs.readFileSync(path.join(root, HS));
const recs = sfnt.names(buf);
const rfn = recs.filter((r) => r.nameID !== 0 && /orbitron/i.test(r.text));
expect(rfn.length === 0, "no name record other than the copyright uses \"Orbitron\"" + (rfn.length ? ": IDs " + rfn.map((r) => r.nameID).join(",") : ""));
for (const [id, want] of [[1, "Horizon Stellar"], [2, "Regular"], [3, "1.000;NONE;HorizonStellar-Regular"],
	[4, "Horizon Stellar Regular"], [6, "HorizonStellar-Regular"], [25, "HorizonStellar"]]) {
	const r = recs.filter((x) => x.nameID === id);
	expect(r.length > 0 && r.every((x) => x.text === want), "name ID " + id + " is '" + want + "'");
}
const id0 = recs.filter((r) => r.nameID === 0);
expect(id0.length > 0 && id0.every((r) => r.text.startsWith(UP_COPY) && /Moragar/.test(r.text)),
	"name ID 0 keeps the upstream copyright word for word and adds the modification line");
const id13 = recs.filter((r) => r.nameID === 13);
const id14 = recs.filter((r) => r.nameID === 14);
expect(id13.length > 0 && id13.every((r) => /SIL Open Font License, Version 1\.1/.test(r.text))
	&& id14.length > 0 && id14.every((r) => /openfontlicense\.org/i.test(r.text) || /scripts\.sil\.org\/OFL/i.test(r.text)),
	"name IDs 13 / 14 keep the OFL 1.1 license and URL");
expect(recs.some((r) => r.nameID === 9 && /Matt McInerney/.test(r.text)), "name ID 9 credits Matt McInerney");
expect(recs.filter((r) => r.nameID >= 256).length > 0 && recs.filter((r) => r.nameID >= 256).every((r) => !/orbitron/i.test(r.text)),
	"fvar / STAT instance names (256+) are renamed too");
expect(!sfnt.tables(buf).DSIG, "the upstream DSIG is dropped (it cannot sign a modified file)");
const m = sfnt.metrics(buf);
const om = sfnt.metrics(fs.readFileSync(path.join(root, ORB)));
expect(m.hheaAscent === om.hheaAscent && m.hheaDescent === om.hheaDescent && m.typoAscent === om.typoAscent
	&& m.typoDescent === om.typoDescent && m.winAscent === om.winAscent && m.winDescent === om.winDescent && m.upm === om.upm,
	"vertical metrics are Orbitron's, unchanged");

// ---- fontTools checks ----
const py = findPython();
expect(!!py, "Python 3 with fontTools is available for the font checks");
if (py) {
	const env = Object.assign({}, process.env, { PYTHONDONTWRITEBYTECODE: "1" });
	const chk = spawnSync(py[0], py[1].concat([path.join(root, "tools", "build_horizon_stellar.py"), "--check"]), { cwd: root, encoding: "utf8", env });
	expect(chk.status === 0, "build_horizon_stellar.py --check rebuilds the committed TTF exactly" + (chk.status ? ": " + (chk.stderr || chk.stdout).slice(-300) : ""));
	const deep = spawnSync(py[0], py[1].concat([path.join(__dirname, "lib", "font_derivative_check.py"), "stellar", root]), { cwd: root, encoding: "utf8", env, maxBuffer: 1 << 24 });
	let d = null;
	try { d = JSON.parse(deep.stdout); } catch (e) { d = null; }
	expect(!!d, "derivative check ran" + (d ? "" : ": " + String(deep.stderr).slice(-300)));
	if (d) {
		expect(d.axes.length === 1 && d.axes[0][0] === "wght" && d.axes[0][1] === 400 && d.axes[0][2] === 400 && d.axes[0][3] === 900,
			"one wght axis, 400-900, default 400 (as upstream)");
		expect(["Regular", "SemiBold", "Bold"].every((n) => d.instances.indexOf(n) >= 0), "Regular, SemiBold, and Bold instances are named");
		expect(d.has_gvar && d.has_hvar, "gvar and HVAR are present");
		for (const w of ["400", "600", "700", "900"]) {
			const x = d.weights[w];
			expect(x.changed_outline.length === 0 && x.changed_adv.length === 0,
				"wght " + w + ": every Orbitron glyph keeps its outline and advance");
			expect(x.missing.length === 0 && x.empty.length === 0,
				"wght " + w + ": every new character has an outline");
		}
		expect(d.same_400_700.length === 0, "every new glyph follows the weight (Regular and Bold outlines differ)");
	}
}

// ---- coverage from the derivative (the packed SWF is rebuilt by the approved pack) ----
const { cmap } = fc.loadCmaps(root);
const loc = fc.loadLangLatin(root);
for (const code of fc.LANGS) {
	const miss = fc.missingAfter(cmap.HorizonStellar, loc[code].latin, null);
	expect(miss.length === 0, code + ": Horizon Stellar has every non-CJK character with no substitution" + (miss.length ? " (missing " + fc.show(miss) + ")" : ""));
}
const ov = Object.assign({}, fc.loadEmbed(root).embed, { HorizonStellar: cmap.HorizonStellar });
const predicted = fc.compute(root, ov);
expect(predicted.cover.pl.offer.indexOf("HorizonStellar") >= 0,
	"Polish offers Horizon Stellar once the pack embeds the derivative (normal coverage rule, no special case)");

// ---- pack and docs ----
const inst = rd("tools/instantiate_ofl_fonts.py");
expect(/"horizon-stellar", "HorizonStellar-Variable\.ttf"\), "Horizon Stellar"/.test(inst) && !/"orbitron", "Orbitron-Variable\.ttf"/.test(inst),
	"the pack instances the derivative, not the upstream Orbitron file");
const pack = rd("tools/build_fonts_horizon.ps1");
expect(/"10", \(Join-Path \$ttfDir "HorizonStellar-Regular\.ttf"\)/.test(pack) && /"11", \(Join-Path \$ttfDir "HorizonStellar-SemiBold\.ttf"\)/.test(pack)
	&& /"12", \(Join-Path \$ttfDir "HorizonStellar-Bold\.ttf"\)/.test(pack),
	"the font pack replaces ids 10 / 11 / 12 with Regular / SemiBold / Bold");
expect(/build_horizon_stellar\.py"\), "--check"/.test(pack) && /build_horizon_aerospace\.py"\), "--check"/.test(pack),
	"the font pack refuses a stale derivative");
const readme = rd("Interface/HorizonUI/fonts/horizon-stellar/README.md");
expect(/Matt McInerney/.test(readme) && /Reserved Font Name/.test(readme) && /Font=Orbitron/.test(readme) && /Eli Heuer/.test(readme),
	"horizon-stellar README credits the authors, covers the RFN, and explains Font=Orbitron");
expect(/Horizon Stellar[^\n]*SIL Open Font License/.test(rd("packaging/notices/THIRD-PARTY-NOTICES.txt")) || /OFL-HorizonStellar\.txt/.test(rd("packaging/notices/THIRD-PARTY-NOTICES.txt")),
	"THIRD-PARTY-NOTICES keeps Horizon Stellar under the OFL");
expect(/Horizon Stellar \(a modified\nversion of Orbitron\) remain under the SIL Open Font License 1\.1/.test(rd("EXCEPTIONS")),
	"EXCEPTIONS keeps Horizon Stellar under the OFL, not CC0");

if (failed) {
	console.error("\n" + failed + " failed, " + passed + " passed");
	process.exit(1);
}
console.log("\n" + passed + " passed");
