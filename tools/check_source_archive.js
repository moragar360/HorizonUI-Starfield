// Purpose: open a finished source zip and refuse it when the pinned libraries
// or spdlog are missing, or when a .pdb is packed.
// Inputs: path to the zip.
// Outputs: exit 0 when the archive records the pinned commits and contains those
// trees, exit 1 otherwise.
// Dependencies: Node.js. Compares CommonLibSF and commonlib-shared license bytes
// to the copies committed under packaging/notices and the repo root.
// Author: Moragar. Last modified: 2026-12-02.
"use strict";

const fs = require("fs");
const path = require("path");
const { readZip } = require("./check_fomod_notices");

const repoRoot = path.resolve(__dirname, "..");
const commonLib = "9d090c4c521f4f2c1aa00bb05923c380d47ae596";
const shared = "9fbb74d628134ab4ea3a3cf5c0ed3f7eeabbd01d";
const spdlogSha = "3d25808d2fc4db86621a46855800c99ab5734999b61c4cbf9470edf631555397";

function sameFile(entries, zipName, diskPath, failures) {
	const got = entries.get(zipName);
	if (!got) { failures.push("missing " + zipName); return; }
	const want = fs.readFileSync(diskPath);
	if (!got.equals(want)) failures.push("bytes differ: " + zipName);
}

function checkSource(entries) {
	const failures = [];
	sameFile(entries, "lib/commonlibsf/COPYING", path.join(repoRoot, "packaging/notices/COMMONLIBSF-COPYING"), failures);
	sameFile(entries, "lib/commonlibsf/EXCEPTIONS", path.join(repoRoot, "packaging/notices/COMMONLIBSF-EXCEPTIONS"), failures);
	sameFile(entries, "lib/commonlibsf/lib/commonlib-shared/LICENSE", path.join(repoRoot, "LICENSE"), failures);
	sameFile(entries, "lib/commonlibsf/lib/commonlib-shared/EXCEPTIONS", path.join(repoRoot, "EXCEPTIONS"), failures);
	sameFile(entries, "LICENSE", path.join(repoRoot, "LICENSE"), failures);

	const xmake = entries.get("lib/commonlibsf/lib/commonlib-shared/xmake.lua");
	if (!xmake) failures.push("missing commonlib-shared xmake.lua");
	else if (!/spdlog/.test(xmake.toString("utf8")) || !/1\.16\.0/.test(xmake.toString("utf8"))) {
		failures.push("commonlib-shared xmake.lua does not name spdlog 1.16.0");
	}

	const spdLicense = entries.get("third-party/spdlog-1.16.0/LICENSE");
	if (!spdLicense) failures.push("missing spdlog LICENSE");
	else {
		const text = spdLicense.toString("utf8");
		if (!text.includes("Copyright (c) 2016 Gabi Melman")) failures.push("spdlog LICENSE is missing its copyright line");
		if (!text.includes("MIT")) failures.push("spdlog LICENSE is missing the MIT heading");
	}
	if (!entries.get("third-party/spdlog-1.16.0/include/spdlog/spdlog.h")) {
		failures.push("missing spdlog headers");
	}
	if (!entries.get("src/hz_version.h")) failures.push("missing src/hz_version.h");

	const note = entries.get("SOURCE-REVISION.txt");
	if (!note) failures.push("missing SOURCE-REVISION.txt");
	else {
		const text = note.toString("utf8");
		if (!text.includes(commonLib)) failures.push("SOURCE-REVISION.txt is missing the CommonLibSF commit");
		if (!text.includes(shared)) failures.push("SOURCE-REVISION.txt is missing the commonlib-shared commit");
		if (!text.includes(spdlogSha)) failures.push("SOURCE-REVISION.txt is missing the spdlog SHA256");
		if (!/[0-9a-f]{40}/.test(text)) failures.push("SOURCE-REVISION.txt has no 40-hex commit");
	}

	for (const name of entries.keys()) {
		if (name.toLowerCase().endsWith(".pdb")) failures.push("packed .pdb: " + name);
	}
	return failures;
}

function main(argv) {
	const zipPath = argv[2];
	if (!zipPath) {
		console.error("usage: node tools/check_source_archive.js <zip>");
		process.exit(1);
	}
	let failures;
	try {
		failures = checkSource(readZip(fs.readFileSync(zipPath)));
	} catch (err) {
		console.error("source check: " + err.message);
		process.exit(1);
	}
	if (failures.length) {
		for (const line of failures) console.error("source check: " + line);
		process.exit(1);
	}
	console.log("source check: ok");
}

if (require.main === module) main(process.argv);

module.exports = { checkSource };
