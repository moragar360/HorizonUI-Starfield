// Purpose: pack a tiny staging tree with tools/pack_fomod.ps1 and prove the notice
// check accepts that zip and rejects a zip that drops a license, adds a .pdb, or
// loses the commit line. Also proves a second pack into the same folder is refused,
// and a release pack is refused while the work tree is dirty.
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

const zipName = "HorizonUI-0.44.0.0-TESTONLY-FOMOD.zip";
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
	expect(noCommitRun.status !== 0 && /40-hex/.test(noCommitRun.stderr || ""), "SOURCE.txt without a 40-hex commit fails the notice check");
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
