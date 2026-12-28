// Horizon Ship Builder optional module pins for the 0.45.0 installer.
// Run: node tests/fomod_shipbuilder_test.js
// Author: Moragar. Last modified: 2026-12-27.
"use strict";
const fs = require("fs");
const path = require("path");
const { root, expect, finish } = require("./lib/r3");

const cfg = fs.readFileSync(path.join(root, "fomod", "ModuleConfig.xml"), "utf8");
const opt = /<installStep name="Optional Modules">([\s\S]*?)<\/installStep>/.exec(cfg);
expect(!!opt, "Optional Modules install step exists");
const body = opt ? opt[1] : "";
const crew = body.indexOf('<plugin name="Crew Roster">');
const mission = body.indexOf('<plugin name="Mission Log">');
const ship = body.indexOf('<plugin name="Horizon Ship Builder">');
expect(crew >= 0 && mission > crew && ship > mission, "Ship Builder sits with Crew Roster and Mission Log in Optional Modules");
const plug = /<plugin name="Horizon Ship Builder">([\s\S]*?)<\/plugin>/.exec(body);
const plugBody = plug ? plug[1] : "";
expect(/<folder\s+source="70 Ship Builder"\s+destination=""\s+priority="0"\s*\/>/.test(plugBody), "Ship Builder installs the folder 70 Ship Builder");
expect(/<defaultType name="Recommended"\s*\/>/.test(plugBody), "Ship Builder is Recommended and ticked by default");
expect(/spaceshipeditormenu\.swf/.test(plugBody) && /HorizonShipBuilder\.dll/.test(plugBody) && /CouldBeUsable/.test(plugBody), "an existing ship builder install starts unticked");
expect(/<plugin name="Crew Roster">[\s\S]*?<defaultType name="Recommended"\s*\/>/.test(body), "Crew Roster stays Recommended");

finish();
