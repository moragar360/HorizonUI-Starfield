// Purpose: open a finished FOMOD zip and refuse it when the license notices are
// missing, different from the repo copies, or when a .pdb is packed.
// Inputs: path to the zip.
// Outputs: exit 0 when the zip matches, exit 1 with one line per failure.
// Dependencies: Node.js. Reads LICENSE, EXCEPTIONS, packaging/notices, and the
// font OFL files from the repo that contains this script. Does not extract to disk.
// Author: Moragar. Last modified: 2026-12-28.
"use strict";

const fs = require("fs");
const path = require("path");
const zlib = require("zlib");

const repoRoot = path.resolve(__dirname, "..");

function readZip(buf) {
	let eocd = -1;
	const min = Math.max(0, buf.length - 22 - 65535);
	for (let i = buf.length - 22; i >= min; i--) {
		if (buf.readUInt32LE(i) === 0x06054b50) { eocd = i; break; }
	}
	if (eocd < 0) throw new Error("not a zip");
	if (buf.readUInt16LE(eocd + 4) !== 0 || buf.readUInt16LE(eocd + 6) !== 0) {
		throw new Error("zip spans multiple disks");
	}
	const count = buf.readUInt16LE(eocd + 10);
	if (count === 0xffff) throw new Error("zip64 is not supported");
	let pos = buf.readUInt32LE(eocd + 16);
	const entries = new Map();
	for (let n = 0; n < count; n++) {
		if (buf.readUInt32LE(pos) !== 0x02014b50) throw new Error("bad central directory");
		const method = buf.readUInt16LE(pos + 10);
		const compSize = buf.readUInt32LE(pos + 20);
		const nameLen = buf.readUInt16LE(pos + 28);
		const extraLen = buf.readUInt16LE(pos + 30);
		const commentLen = buf.readUInt16LE(pos + 32);
		const localOff = buf.readUInt32LE(pos + 42);
		if (compSize === 0xffffffff || localOff === 0xffffffff) throw new Error("zip64 is not supported");
		const name = buf.slice(pos + 46, pos + 46 + nameLen).toString("utf8").replace(/\\/g, "/");
		if (buf.readUInt32LE(localOff) !== 0x04034b50) throw new Error("bad local header for " + name);
		const localNameLen = buf.readUInt16LE(localOff + 26);
		const localExtraLen = buf.readUInt16LE(localOff + 28);
		const dataOff = localOff + 30 + localNameLen + localExtraLen;
		const comp = buf.slice(dataOff, dataOff + compSize);
		let data;
		if (method === 0) data = Buffer.from(comp);
		else if (method === 8) data = zlib.inflateRawSync(comp);
		else throw new Error("unsupported zip method " + method);
		entries.set(name, data);
		pos += 46 + nameLen + extraLen + commentLen;
	}
	return entries;
}

function sameFile(entries, zipName, diskPath, failures) {
	const got = entries.get(zipName);
	if (!got) { failures.push("missing " + zipName); return; }
	const want = fs.readFileSync(diskPath);
	if (!got.equals(want)) failures.push("bytes differ: " + zipName);
}

function checkEntries(entries) {
	const failures = [];
	const plug = "00 Core/SFSE/Plugins/HorizonUI/";
	sameFile(entries, plug + "LICENSE", path.join(repoRoot, "LICENSE"), failures);
	sameFile(entries, plug + "EXCEPTIONS", path.join(repoRoot, "EXCEPTIONS"), failures);
	sameFile(entries, plug + "COMMONLIBSF-COPYING", path.join(repoRoot, "packaging/notices/COMMONLIBSF-COPYING"), failures);
	sameFile(entries, plug + "COMMONLIBSF-EXCEPTIONS", path.join(repoRoot, "packaging/notices/COMMONLIBSF-EXCEPTIONS"), failures);
	sameFile(entries, plug + "THIRD-PARTY-NOTICES.txt", path.join(repoRoot, "packaging/notices/THIRD-PARTY-NOTICES.txt"), failures);

	const source = entries.get(plug + "SOURCE.txt");
	if (!source) failures.push("missing " + plug + "SOURCE.txt");
	else if (!/^Commit: [0-9a-f]{40}$/m.test(source.toString("utf8"))) {
		failures.push("SOURCE.txt Commit line is not the Horizon commit");
	}

	const fonts = path.join(repoRoot, "Interface/HorizonUI/fonts");
	const ofl = [
		["00 Core/Interface/HorizonUI/OFL-Exo2.txt", path.join(fonts, "exo2/OFL.txt")],
		["00 Core/Interface/HorizonUI/OFL-Roboto.txt", path.join(repoRoot, "packaging/notices/OFL-Roboto.txt")],
		["00 Core/Interface/HorizonUI/OFL-Saira.txt", path.join(fonts, "saira/OFL.txt")],
		["00 Core/Interface/HorizonUI/OFL-HorizonStellar.txt", path.join(repoRoot, "packaging/notices/OFL-HorizonStellar.txt")],
		["00 Core/Interface/HorizonUI/OFL-TitilliumWeb.txt", path.join(fonts, "titilliumweb/OFL.txt")],
		// CC0, not OFL: Horizon Aerospace (from Nasal). Core always carries it.
		["00 Core/Interface/HorizonUI/CC0-HorizonAerospace.txt", path.join(repoRoot, "packaging/notices/CC0-HorizonAerospace.txt")],
	];
	const hasFontMod = [...entries.keys()].some((name) => name.startsWith("01 Horizon Font/"));
	if (hasFontMod) {
		const fontDir = "01 Horizon Font/Interface/HorizonUI/";
		ofl.push(
			[fontDir + "OFL-Exo2.txt", path.join(fonts, "exo2/OFL.txt")],
			[fontDir + "OFL-Roboto.txt", path.join(repoRoot, "packaging/notices/OFL-Roboto.txt")],
			[fontDir + "OFL-Saira.txt", path.join(fonts, "saira/OFL.txt")],
			[fontDir + "OFL-HorizonStellar.txt", path.join(repoRoot, "packaging/notices/OFL-HorizonStellar.txt")],
			[fontDir + "OFL-TitilliumWeb.txt", path.join(fonts, "titilliumweb/OFL.txt")],
			[fontDir + "CC0-HorizonAerospace.txt", path.join(repoRoot, "packaging/notices/CC0-HorizonAerospace.txt")],
			[fontDir + "THIRD-PARTY-NOTICES.txt", path.join(repoRoot, "packaging/notices/THIRD-PARTY-NOTICES.txt")],
			[fontDir + "README-HorizonStellar.md", path.join(fonts, "horizon-stellar/README.md")],
			[fontDir + "README-HorizonAerospace.md", path.join(fonts, "horizon-aerospace/README.md")],
			[fontDir + "README-Nasal.md", path.join(fonts, "nasal/README.md")]
		);
		const swf = entries.get("01 Horizon Font/Interface/fonts_horizon.swf");
		if (!swf || swf.length === 0) failures.push("missing 01 Horizon Font/Interface/fonts_horizon.swf");
		for (const name of ["README-Exo2.md", "README-Saira.md", "README-TitilliumWeb.md", "README-Roboto.md"]) {
			const body = entries.get(fontDir + name);
			if (!body || body.length === 0) failures.push("missing " + fontDir + name);
			else {
				const text = body.toString("utf8");
				if (!text.includes("SIL Open Font License 1.1") || !text.includes("not under the GNU GPL")) {
					failures.push(fontDir + name + " is not the font attribution note");
				}
			}
		}
	}
	for (const pair of ofl) sameFile(entries, pair[0], pair[1], failures);
	const roboto = entries.get("00 Core/Interface/HorizonUI/OFL-Roboto.txt");
	if (roboto) {
		const first = roboto.toString("utf8").split(/\r?\n/, 1)[0];
		if (first !== "Copyright 2011 The Roboto Project Authors (https://github.com/googlefonts/roboto-classic)") {
			failures.push("OFL-Roboto.txt does not start with the Roboto copyright line");
		}
	}

	for (const required of [
		"00 Core/SFSE/Plugins/HorizonUI.dll",
		"00 Core/Interface/hudmenu.gfx",
		"00 Core/Interface/hudmenu_lrg.gfx",
	]) {
		const body = entries.get(required);
		if (!body || body.length === 0) failures.push("missing " + required);
	}

	const xml = entries.get("fomod/ModuleConfig.xml");
	if (!xml) failures.push("missing fomod/ModuleConfig.xml");
	else {
		const block = xml.toString("utf8").match(/<requiredInstallFiles>([\s\S]*?)<\/requiredInstallFiles>/);
		const sources = block ? [...block[1].matchAll(/\bsource="([^"]*)"/g)].map((m) => m[1]) : [];
		if (sources.length !== 1 || sources[0] !== "00 Core") {
			failures.push("requiredInstallFiles must install only 00 Core");
		}
	}

	for (const name of entries.keys()) {
		if (name.toLowerCase().endsWith(".pdb")) failures.push("packed .pdb: " + name);
		// Never ship Nasalization or the upstream originals; only the derivatives
		// inside fonts_horizon.swf and their notices.
		if (/nasalization/i.test(name)) failures.push("packed Nasalization path: " + name);
		if (/(^|\/)(nasal\.otf|orbitron-variable\.ttf|horizonaerospace\.otf|horizonstellar-variable\.ttf|read-this\.html)$/i.test(name)) {
			failures.push("packed font source file: " + name);
		}
	}
	return failures;
}

function main(argv) {
	const zipPath = argv[2];
	if (!zipPath) {
		console.error("usage: node tools/check_fomod_notices.js <zip>");
		process.exit(1);
	}
	let failures;
	try {
		failures = checkEntries(readZip(fs.readFileSync(zipPath)));
	} catch (err) {
		console.error("notice check: " + err.message);
		process.exit(1);
	}
	if (failures.length) {
		for (const line of failures) console.error("notice check: " + line);
		process.exit(1);
	}
	console.log("notice check: ok");
}

if (require.main === module) main(process.argv);

module.exports = { readZip, checkEntries };
