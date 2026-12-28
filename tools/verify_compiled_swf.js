// Purpose: prove every packed Horizon movie is valid Scaleform ABC after compile.
// Decompiles the host class with JPEXS, checks DoABC traits for slot/method
// collisions, requires the host class and Horizon methods, and fails on any
// decompiler error. A colliding trait is the Mission Log / Crew wipe where
// var hzmPanel / hzcrPanel shadowed the glass-card painter and movie init died.
// Inputs: --dir <folder of compiled movies>. Optional FFDEC path in env FFDEC.
// Outputs: one OK line per movie; exit 1 on any failure. Does not modify movies.
// Author: Moragar. Last modified: 2026-12-27.
"use strict";
const fs = require("fs");
const os = require("os");
const path = require("path");
const { spawnSync } = require("child_process");
const { collisionsOf } = require("../tests/as_trait_collision_test.js");

const root = path.join(__dirname, "..");
const FFDEC = process.env.FFDEC || "C:\\HorizonUI\\tools\\ffdec_26.3.0\\ffdec-cli.exe";

const MOVIES = [
	{ file: "hudmenu.gfx", className: "HUDMenu", need: ["function hzBuildId", "HZ_BUILD", "hzPlanetQuests", "hzPqInternalTitle"] },
	{ file: "hudmenu_lrg.gfx", className: "HUDMenu", need: ["function hzBuildId", "HZ_BUILD", "hzPlanetQuests", "hzPqInternalTitle"] },
	{ file: "favoritesmenu.swf", className: "FavoritesMenu", need: [] },
	{ file: "favoritesmenu_lrg.swf", className: "FavoritesMenu", need: [] },
	{ file: "monoclemenu.swf", className: "MonocleMenu", need: [] },
	{ file: "monoclemenu_lrg.swf", className: "MonocleMenu", need: [] },
	{ file: "hudmessagesmenu.gfx", className: "HUDMessagesMenu", need: [] },
	{ file: "hudmessagesmenu_lrg.gfx", className: "HUDMessagesMenu", need: [] },
	{ file: "dialoguemenu.swf", className: "DialogueMenu", need: [] },
	{ file: "dialoguemenu_lrg.swf", className: "DialogueMenu", need: [] },
	{ file: "scopemenu.swf", className: "ScopeMenu", need: [] },
	{ file: "scopemenu_lrg.swf", className: "ScopeMenu", need: [] },
	{ file: "missionmenu.swf", className: "MissionMenu", need: ["function hzmGlass", "hzmActivatePress", "HZM_BUILD", "private var hzmPanel"] },
	{ file: "missionmenu_lrg.swf", className: "MissionMenu", need: ["function hzmGlass", "hzmActivatePress", "HZM_BUILD", "private var hzmPanel"] },
	{ file: "shipcrewmenu.swf", className: "ShipCrewMenu", need: ["function hzcrGlass", "hzcrActivatePress", "HZCR_BUILD", "private var hzcrPanel", "hzcrBindHover"] },
	{ file: "shipcrewmenu_lrg.swf", className: "ShipCrewMenu", need: ["function hzcrGlass", "hzcrActivatePress", "HZCR_BUILD", "private var hzcrPanel", "hzcrBindHover"] },
	{ file: "shipcrewassignmenu.swf", className: "ShipCrewAssignMenu", need: ["hzcaConfirmBtn"] },
	{ file: "shipcrewassignmenu_lrg.swf", className: "ShipCrewAssignMenu", need: ["hzcaConfirmBtn"] }
];

function fail(msg) {
	console.error("FAIL " + msg);
	process.exitCode = 1;
}

function run(cmd, args) {
	return spawnSync(cmd, args, { encoding: "utf8", maxBuffer: 32 * 1024 * 1024 });
}

function findAs(dir, className) {
	const stack = [dir];
	while (stack.length) {
		const cur = stack.pop();
		if (!fs.existsSync(cur)) continue;
		for (const ent of fs.readdirSync(cur, { withFileTypes: true })) {
			const p = path.join(cur, ent.name);
			if (ent.isDirectory()) stack.push(p);
			else if (ent.name === className + ".as") return p;
		}
	}
	return "";
}

function verifyMovie(dir, movie, workRoot) {
	const file = path.join(dir, movie.file);
	if (!fs.existsSync(file)) {
		fail(movie.file + " missing");
		return;
	}
	const abc = run(process.execPath, [path.join(root, "tools", "dump_abc_traits.cjs"), file, movie.className]);
	if (abc.status !== 0) {
		fail(movie.file + " ABC trait check failed\n" + (abc.stderr || abc.stdout || ""));
		return;
	}
	let report;
	try { report = JSON.parse(abc.stdout); }
	catch (err) {
		fail(movie.file + " ABC report was not JSON");
		return;
	}
	if (!report || report.className !== movie.className) {
		fail(movie.file + " ABC missing class " + movie.className);
		return;
	}
	if (report.collisions && report.collisions.length) {
		fail(movie.file + " ABC trait collision: " + report.collisions.map((c) => c.name).join(", "));
		return;
	}

	const dump = run(FFDEC, ["-dumpAS3", file]);
	const dumpText = String(dump.stdout || "") + String(dump.stderr || "");
	if (dump.status !== 0 || /SEVERE/.test(dumpText)) {
		fail(movie.file + " JPEXS dumpAS3 failed\n" + dumpText.slice(0, 800));
		return;
	}
	if (dumpText.indexOf(movie.className) < 0) {
		fail(movie.file + " JPEXS dumpAS3 missing class " + movie.className);
		return;
	}

	const outDir = path.join(workRoot, movie.file.replace(/\./g, "_"));
	fs.mkdirSync(outDir, { recursive: true });
	const exp = run(FFDEC, ["-selectclass", movie.className, "-export", "script", outDir, file]);
	const expText = String(exp.stdout || "") + String(exp.stderr || "");
	if (exp.status !== 0 || /SEVERE/.test(expText)) {
		fail(movie.file + " JPEXS decompile failed\n" + expText.slice(0, 800));
		return;
	}
	const asPath = findAs(outDir, movie.className);
	if (!asPath) {
		fail(movie.file + " decompile wrote no " + movie.className + ".as");
		return;
	}
	const src = fs.readFileSync(asPath, "utf8");
	if (/\/\*Error|\/\* Error|#ERROR#|Illegal instruction|VerifyError/.test(src)) {
		fail(movie.file + " decompiled AS3 contains an error marker");
		return;
	}
	const hits = collisionsOf(src);
	if (hits.length) {
		fail(movie.file + " decompiled class has var/function collision: " + hits.map((h) => h.name).join(", "));
		return;
	}
	for (const token of movie.need) {
		if (src.indexOf(token) < 0) {
			fail(movie.file + " decompiled " + movie.className + " missing " + token);
			return;
		}
	}
	if (movie.className === "MissionMenu" && /function hzmPanel\s*\(/.test(src)) {
		fail(movie.file + " still declares function hzmPanel beside the hzmPanel color slot");
		return;
	}
	if (movie.className === "ShipCrewMenu" && /function hzcrPanel\s*\(/.test(src)) {
		fail(movie.file + " still declares function hzcrPanel beside the hzcrPanel color slot");
		return;
	}
	console.log("ok  " + movie.file + " class=" + movie.className + " slots=" + report.slotCount + " methods=" + report.methodCount + " collisions=0 decompile=clean");
}

const argv = process.argv.slice(2);
if (argv[0] !== "--dir" || !argv[1]) {
	console.error("usage: node tools/verify_compiled_swf.js --dir <compiled-movie-dir>");
	process.exit(2);
}
if (!fs.existsSync(FFDEC)) {
	console.error("JPEXS ffdec-cli.exe missing: " + FFDEC);
	process.exit(1);
}
const dir = argv[1];
const workRoot = fs.mkdtempSync(path.join(os.tmpdir(), "horizon-swf-verify-"));
for (const movie of MOVIES) verifyMovie(dir, movie, workRoot);
if (process.exitCode) {
	console.error("compiled SWF verification failed");
	process.exit(1);
}
console.log("SWF VERIFY OK " + MOVIES.length + " movies");
