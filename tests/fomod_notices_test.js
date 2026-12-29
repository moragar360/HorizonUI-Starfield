// Purpose: pack a tiny staging tree with tools/pack_fomod.ps1 and prove the notice
// check accepts that zip and rejects a zip that drops a license, adds a .pdb, or
// loses the Horizon Commit line. A submodule hash does not satisfy that line.
// A font module without fonts_horizon.swf is refused, and a staging folder
// without 01 Horizon Font does not grow that folder. Also proves a second pack
// into the same folder is refused, a release pack is refused while the work
// tree is dirty, and a release pack is refused when CommonLibSF is not the pin.
// Inputs: none. Scratch files stay under build/license-pack-test (gitignored).
// Outputs: exit 0 when every check agrees.
// Dependencies: Node.js, PowerShell 7, git, tools/pack_fomod.ps1.
// Author: Moragar. Last modified: 2026-12-02.
"use strict";

const fs = require("fs");
const path = require("path");
const zlib = require("zlib");
const { spawnSync } = require("child_process");
const { root, expect, finish } = require("./lib/r3");
const { readZip, checkEntries } = require("../tools/check_fomod_notices");

const work = path.join(root, "build", "license-pack-test");
const dirtyName = "ZZ-license-pack-dirty.txt";

function findPwsh() {
	for (const cmd of ["pwsh", "powershell"]) {
		const found = spawnSync(cmd, ["-NoProfile", "-Command", "Write-Output ready"], { encoding: "utf8" });
		if (found.status === 0 && /ready/.test(found.stdout || "")) return cmd;
	}
	const local = path.join(root, "build", "pwsh", "pwsh");
	if (fs.existsSync(local)) return local;
	return null;
}

function runPack(pwsh, args) {
	return spawnSync(pwsh, ["-NoProfile", "-File", path.join(root, "tools", "pack_fomod.ps1"), ...args], {
		cwd: root,
		encoding: "utf8",
	});
}

function writeStoredZip(file, entries) {
	const parts = [];
	const centrals = [];
	let offset = 0;
	for (const [name, data] of entries) {
		const nameBuf = Buffer.from(name, "utf8");
		const crc = zlib.crc32(data) >>> 0;
		const local = Buffer.alloc(30);
		local.writeUInt32LE(0x04034b50, 0);
		local.writeUInt16LE(20, 4);
		local.writeUInt16LE(20, 6);
		local.writeUInt16LE(0, 8);
		local.writeUInt16LE(0, 10);
		local.writeUInt32LE(crc, 14);
		local.writeUInt32LE(data.length, 18);
		local.writeUInt32LE(data.length, 22);
		local.writeUInt16LE(nameBuf.length, 26);
		parts.push(local, nameBuf, data);
		const central = Buffer.alloc(46);
		central.writeUInt32LE(0x02014b50, 0);
		central.writeUInt16LE(20, 4);
		central.writeUInt16LE(20, 6);
		central.writeUInt16LE(0, 8);
		central.writeUInt16LE(0, 10);
		central.writeUInt32LE(crc, 16);
		central.writeUInt32LE(data.length, 20);
		central.writeUInt32LE(data.length, 24);
		central.writeUInt16LE(nameBuf.length, 28);
		central.writeUInt32LE(offset, 42);
		centrals.push(central, nameBuf);
		offset += local.length + nameBuf.length + data.length;
	}
	const centralBuf = Buffer.concat(centrals);
	const eocd = Buffer.alloc(22);
	eocd.writeUInt32LE(0x06054b50, 0);
	eocd.writeUInt16LE(entries.size, 8);
	eocd.writeUInt16LE(entries.size, 10);
	eocd.writeUInt32LE(centralBuf.length, 12);
	eocd.writeUInt32LE(offset, 16);
	fs.writeFileSync(file, Buffer.concat([...parts, centralBuf, eocd]));
}

function makeStage(dir) {
	fs.mkdirSync(path.join(dir, "00 Core", "SFSE", "Plugins"), { recursive: true });
	fs.mkdirSync(path.join(dir, "00 Core", "Interface"), { recursive: true });
	fs.mkdirSync(path.join(dir, "01 Horizon Font", "Interface"), { recursive: true });
	fs.writeFileSync(path.join(dir, "00 Core", "SFSE", "Plugins", "HorizonUI.dll"), "dll-bytes");
	fs.writeFileSync(path.join(dir, "00 Core", "Interface", "hudmenu.gfx"), "hud");
	fs.writeFileSync(path.join(dir, "00 Core", "Interface", "hudmenu_lrg.gfx"), "hud-lrg");
	fs.writeFileSync(path.join(dir, "01 Horizon Font", "Interface", "fonts_horizon.swf"), "swf");
	fs.cpSync(path.join(root, "fomod"), path.join(dir, "fomod"), { recursive: true });
}

const pwsh = findPwsh();
expect(!!pwsh, "PowerShell is available for the pack script");
if (!pwsh) finish("fomod_notices_test");

fs.rmSync(work, { recursive: true, force: true });
const stage = path.join(work, "stage");
makeStage(stage);
const out = path.join(work, "out-ok");
const packed = runPack(pwsh, ["-StagingDir", stage, "-OutDir", out, "-TestOnly"]);
expect(packed.status === 0, "TestOnly pack writes a zip and the notice check passes");
if (packed.status !== 0) {
	console.error(packed.stdout || "");
	console.error(packed.stderr || "");
}

const zipName = "HorizonUI-0.44.4.0-TESTONLY-FOMOD.zip";
const zipPath = path.join(out, zipName);
expect(fs.existsSync(zipPath), "the zip name uses the file version and the TESTONLY marker");
expect(fs.existsSync(path.join(stage, "00 Core", "SFSE", "Plugins", "HorizonUI.dll")), "packing does not remove the staging DLL");

if (fs.existsSync(zipPath)) {
	const entries = readZip(fs.readFileSync(zipPath));
	expect(checkEntries(entries).length === 0, "the packed zip satisfies the notice check");
	const source = entries.get("00 Core/SFSE/Plugins/HorizonUI/SOURCE.txt").toString("utf8");
	const head = spawnSync("git", ["rev-parse", "HEAD"], { cwd: root, encoding: "utf8" });
	const commit = (head.stdout || "").trim();
	expect(source.startsWith("TESTONLY, not a release\n"), "TestOnly SOURCE.txt starts with the not-a-release line");
	expect(source.includes(commit) && /^[0-9a-f]{40}$/.test(commit), "SOURCE.txt names the current commit");
	expect(source.includes("9d090c4c521f4f2c1aa00bb05923c380d47ae596"), "SOURCE.txt names the CommonLibSF commit");
	expect(source.includes("9fbb74d628134ab4ea3a3cf5c0ed3f7eeabbd01d"), "SOURCE.txt names the commonlib-shared commit");
	const origin = spawnSync("git", ["remote", "get-url", "origin"], { cwd: root, encoding: "utf8" });
	let originUrl = (origin.stdout || "").trim().replace(/\.git$/, "");
	if (originUrl.startsWith("git@")) originUrl = originUrl.replace(/^git@([^:]+):/, "https://$1/");
	expect(originUrl.startsWith("https://") && source.includes(originUrl), "SOURCE.txt names the origin remote");
	expect(source.includes("Release: not a release"), "TestOnly SOURCE.txt does not claim a release URL");

	const again = runPack(pwsh, ["-StagingDir", stage, "-OutDir", out, "-TestOnly"]);
	expect(again.status !== 0, "a second pack into the same folder is refused");
	expect(/existing folder or zip/i.test((again.stdout || "") + (again.stderr || "")), "the refusal says the folder already exists");

	const bad = new Map(entries);
	bad.delete("00 Core/SFSE/Plugins/HorizonUI/LICENSE");
	const badZip = path.join(work, "missing-license.zip");
	writeStoredZip(badZip, bad);
	const badRun = spawnSync(process.execPath, [path.join(root, "tools", "check_fomod_notices.js"), badZip], { encoding: "utf8" });
	expect(badRun.status !== 0 && /LICENSE/.test(badRun.stderr || ""), "a zip missing LICENSE fails the notice check");

	const pdb = new Map(entries);
	pdb.set("00 Core/debug.pdb", Buffer.from("pdb"));
	const pdbZip = path.join(work, "has-pdb.zip");
	writeStoredZip(pdbZip, pdb);
	const pdbRun = spawnSync(process.execPath, [path.join(root, "tools", "check_fomod_notices.js"), pdbZip], { encoding: "utf8" });
	expect(pdbRun.status !== 0 && /pdb/i.test(pdbRun.stderr || ""), "a zip that contains a .pdb fails the notice check");

	const noCommit = new Map(entries);
	noCommit.set("00 Core/SFSE/Plugins/HorizonUI/SOURCE.txt", Buffer.from("Horizon UI corresponding source\nCommit: none\n"));
	const noCommitZip = path.join(work, "no-commit.zip");
	writeStoredZip(noCommitZip, noCommit);
	const noCommitRun = spawnSync(process.execPath, [path.join(root, "tools", "check_fomod_notices.js"), noCommitZip], { encoding: "utf8" });
	expect(noCommitRun.status !== 0 && /Horizon commit/.test(noCommitRun.stderr || ""), "SOURCE.txt without the Horizon Commit line fails the notice check");

	const onlySub = source.replace(/^Commit: [0-9a-f]{40}\r?\n/m, "");
	expect(/CommonLibSF commit: [0-9a-f]{40}/.test(onlySub), "the fixture still has the submodule hash");
	expect(!/^Commit: [0-9a-f]{40}$/m.test(onlySub), "the fixture has no Horizon Commit line");
	const subOnly = new Map(entries);
	subOnly.set("00 Core/SFSE/Plugins/HorizonUI/SOURCE.txt", Buffer.from(onlySub));
	const subOnlyZip = path.join(work, "submodule-sha-only.zip");
	writeStoredZip(subOnlyZip, subOnly);
	const subOnlyRun = spawnSync(process.execPath, [path.join(root, "tools", "check_fomod_notices.js"), subOnlyZip], { encoding: "utf8" });
	expect(subOnlyRun.status !== 0 && /Horizon commit/.test(subOnlyRun.stderr || ""), "a 40-hex submodule hash does not satisfy the Horizon Commit line");

	const noSwf = new Map(entries);
	noSwf.delete("01 Horizon Font/Interface/fonts_horizon.swf");
	const noSwfZip = path.join(work, "font-mod-no-swf.zip");
	writeStoredZip(noSwfZip, noSwf);
	const noSwfRun = spawnSync(process.execPath, [path.join(root, "tools", "check_fomod_notices.js"), noSwfZip], { encoding: "utf8" });
	expect(noSwfRun.status !== 0 && /fonts_horizon\.swf/.test(noSwfRun.stderr || ""), "a font module without fonts_horizon.swf fails the notice check");

	const fontReadmes = [
		"README-Exo2.md",
		"README-HorizonAerospace.md",
		"README-HorizonStellar.md",
		"README-Nasal.md",
		"README-Roboto.md",
		"README-Saira.md",
		"README-TitilliumWeb.md",
	];
	expect(fontReadmes.every((name) => entries.has("01 Horizon Font/Interface/HorizonUI/" + name)), "the font module ships one attribution README per face");
	const noReadme = new Map(entries);
	noReadme.delete("01 Horizon Font/Interface/HorizonUI/README-HorizonAerospace.md");
	const noReadmeZip = path.join(work, "font-mod-no-readme.zip");
	writeStoredZip(noReadmeZip, noReadme);
	const noReadmeRun = spawnSync(process.execPath, [path.join(root, "tools", "check_fomod_notices.js"), noReadmeZip], { encoding: "utf8" });
	expect(noReadmeRun.status !== 0 && /README-HorizonAerospace\.md/.test(noReadmeRun.stderr || ""), "a font module missing an attribution README fails the notice check");

	const noOfl = new Map(entries);
	noOfl.delete("01 Horizon Font/Interface/HorizonUI/OFL-Exo2.txt");
	const noOflZip = path.join(work, "font-mod-no-ofl.zip");
	writeStoredZip(noOflZip, noOfl);
	const noOflRun = spawnSync(process.execPath, [path.join(root, "tools", "check_fomod_notices.js"), noOflZip], { encoding: "utf8" });
	expect(noOflRun.status !== 0 && /OFL-Exo2\.txt/.test(noOflRun.stderr || ""), "a font module missing an OFL file fails the notice check");

	const noNotes = new Map(entries);
	noNotes.delete("01 Horizon Font/Interface/HorizonUI/THIRD-PARTY-NOTICES.txt");
	const noNotesZip = path.join(work, "font-mod-no-notices.zip");
	writeStoredZip(noNotesZip, noNotes);
	const noNotesRun = spawnSync(process.execPath, [path.join(root, "tools", "check_fomod_notices.js"), noNotesZip], { encoding: "utf8" });
	expect(noNotesRun.status !== 0 && /THIRD-PARTY-NOTICES\.txt/.test(noNotesRun.stderr || ""), "a font module missing THIRD-PARTY-NOTICES.txt fails the notice check");
}

const coreStage = path.join(work, "stage-core");
function makeCoreStage(dir) {
	fs.mkdirSync(path.join(dir, "00 Core", "SFSE", "Plugins"), { recursive: true });
	fs.mkdirSync(path.join(dir, "00 Core", "Interface"), { recursive: true });
	fs.writeFileSync(path.join(dir, "00 Core", "SFSE", "Plugins", "HorizonUI.dll"), "dll-bytes");
	fs.writeFileSync(path.join(dir, "00 Core", "Interface", "hudmenu.gfx"), "hud");
	fs.writeFileSync(path.join(dir, "00 Core", "Interface", "hudmenu_lrg.gfx"), "hud-lrg");
	fs.cpSync(path.join(root, "fomod"), path.join(dir, "fomod"), { recursive: true });
}
makeCoreStage(coreStage);
const coreOut = path.join(work, "out-core");
const corePacked = runPack(pwsh, ["-StagingDir", coreStage, "-OutDir", coreOut, "-TestOnly"]);
expect(corePacked.status === 0, "a staging folder without 01 Horizon Font still packs");
if (corePacked.status !== 0) {
	console.error(corePacked.stdout || "");
	console.error(corePacked.stderr || "");
}
const coreZip = path.join(coreOut, zipName);
if (fs.existsSync(coreZip)) {
	const coreEntries = readZip(fs.readFileSync(coreZip));
	const fontPaths = [...coreEntries.keys()].filter((name) => name.startsWith("01 Horizon Font/"));
	expect(fontPaths.length === 0, "packing does not create 01 Horizon Font when staging lacks it");
	expect(checkEntries(coreEntries).length === 0, "a core-only zip passes the notice check");
}

const pin = "9d090c4c521f4f2c1aa00bb05923c380d47ae596";
const sharedPin = "9fbb74d628134ab4ea3a3cf5c0ed3f7eeabbd01d";
const clib = path.join(root, "lib", "commonlibsf");
const previous = spawnSync("git", ["rev-parse", "HEAD"], { cwd: clib, encoding: "utf8" });
const previousSha = (previous.stdout || "").trim();
const parent = spawnSync("git", ["rev-parse", "HEAD~1"], { cwd: clib, encoding: "utf8" });
const parentSha = (parent.stdout || "").trim();
expect(/^[0-9a-f]{40}$/.test(parentSha) && parentSha !== pin, "the submodule has a parent commit other than the pin");
const mismatchOut = path.join(work, "out-mismatch");
let detached = false;
try {
	if (/^[0-9a-f]{40}$/.test(parentSha)) {
		const moved = spawnSync("git", ["checkout", "--detach", parentSha], { cwd: clib, encoding: "utf8" });
		detached = moved.status === 0;
		expect(detached, "the test can check out another CommonLibSF commit");
		const mismatch = runPack(pwsh, ["-StagingDir", stage, "-OutDir", mismatchOut, "-Tag", "v0.44.0.0"]);
		const mismatchText = (mismatch.stdout || "") + (mismatch.stderr || "");
		expect(mismatch.status !== 0 && /Submodule commit mismatch/.test(mismatchText), "a submodule that is not the pin is refused");
		expect(!/work tree is dirty/i.test(mismatchText), "the submodule refusal is not reported as a dirty tree");
		expect(!fs.existsSync(mismatchOut), "a refused submodule pack does not create the output folder");
	}
} finally {
	if (detached) {
		spawnSync("git", ["checkout", "--detach", previousSha || pin], { cwd: clib, encoding: "utf8" });
		spawnSync("git", ["submodule", "update", "--init", "lib/commonlib-shared"], { cwd: clib, encoding: "utf8" });
		const restored = spawnSync("git", ["rev-parse", "HEAD"], { cwd: clib, encoding: "utf8" });
		const shared = spawnSync("git", ["rev-parse", "HEAD"], { cwd: path.join(clib, "lib", "commonlib-shared"), encoding: "utf8" });
		expect((restored.stdout || "").trim() === pin, "CommonLibSF is restored to the pin");
		expect((shared.stdout || "").trim() === sharedPin, "commonlib-shared is restored to the pin");
	}
}

const dirtyPath = path.join(root, dirtyName);
const dirtyOut = path.join(work, "out-dirty");
let dirtyCreated = false;
try {
	if (!fs.existsSync(dirtyPath)) {
		fs.writeFileSync(dirtyPath, "dirty\n");
		dirtyCreated = true;
	}
	const dirty = runPack(pwsh, ["-StagingDir", stage, "-OutDir", dirtyOut, "-Tag", "v0.44.0.0"]);
	expect(dirty.status !== 0, "a release pack is refused while the work tree is dirty");
	expect(/dirty/i.test((dirty.stdout || "") + (dirty.stderr || "")), "the refusal names the dirty work tree");
	expect(!fs.existsSync(dirtyOut), "a refused pack does not create the output folder");
} finally {
	if (dirtyCreated) fs.rmSync(dirtyPath, { force: true });
}

finish("fomod_notices_test");
