// Purpose: build a TestOnly source archive and prove it contains the pinned
// CommonLibSF tree, commonlib-shared, and spdlog 1.16.0, and that the checker
// rejects an archive that drops SOURCE-REVISION.txt.
// Inputs: none. Scratch files stay under build/license-source-test (gitignored).
// Outputs: exit 0 when the archive check agrees.
// Dependencies: Node.js, PowerShell 7, git, tar, and network access for the spdlog tag.
// Author: Moragar. Last modified: 2026-12-02.
"use strict";

const fs = require("fs");
const path = require("path");
const { spawnSync } = require("child_process");
const { root, expect, finish } = require("./lib/r3");
const { readZip } = require("../tools/check_fomod_notices");
const { checkSource } = require("../tools/check_source_archive");

function findPwsh() {
	for (const cmd of ["pwsh", "powershell"]) {
		const found = spawnSync(cmd, ["-NoProfile", "-Command", "Write-Output ready"], { encoding: "utf8" });
		if (found.status === 0 && /ready/.test(found.stdout || "")) return cmd;
	}
	const local = path.join(root, "build", "pwsh", "pwsh");
	if (fs.existsSync(local)) return local;
	return null;
}

const pwsh = findPwsh();
expect(!!pwsh, "PowerShell is available for the source archive");
if (!pwsh) finish("source_archive_test");

const out = path.join(root, "build", "license-source-test");
fs.rmSync(out, { recursive: true, force: true });
const packed = spawnSync(pwsh, ["-NoProfile", "-File", path.join(root, "tools", "pack_source.ps1"), "-OutDir", out, "-TestOnly"], {
	cwd: root,
	encoding: "utf8",
});
expect(packed.status === 0, "TestOnly source archive is written and checked");
if (packed.status !== 0) {
	console.error(packed.stdout || "");
	console.error(packed.stderr || "");
}

const zipPath = path.join(out, "HorizonUI-0.44.0.0-TESTONLY-source.zip");
expect(fs.existsSync(zipPath), "the source zip uses the file version and the TESTONLY marker");
if (fs.existsSync(zipPath)) {
	const entries = readZip(fs.readFileSync(zipPath));
	expect(checkSource(entries).length === 0, "the archive contains the pinned trees and spdlog");
	const note = entries.get("SOURCE-REVISION.txt").toString("utf8");
	expect(note.startsWith("TESTONLY, not a release\n"), "TestOnly SOURCE-REVISION.txt starts with the not-a-release line");
	const head = spawnSync("git", ["rev-parse", "HEAD"], { cwd: root, encoding: "utf8" });
	expect(note.includes((head.stdout || "").trim()), "SOURCE-REVISION.txt names the current commit");
	entries.delete("SOURCE-REVISION.txt");
	expect(checkSource(entries).some((line) => /SOURCE-REVISION/.test(line)), "an archive without SOURCE-REVISION.txt fails the check");
}

const again = spawnSync(pwsh, ["-NoProfile", "-File", path.join(root, "tools", "pack_source.ps1"), "-OutDir", out, "-TestOnly"], {
	cwd: root,
	encoding: "utf8",
});
expect(again.status !== 0 && /existing folder or zip/i.test((again.stdout || "") + (again.stderr || "")), "a second archive into the same folder is refused");

finish("source_archive_test");
