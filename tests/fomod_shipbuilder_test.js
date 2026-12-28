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
const menu = /<group name="Menu Modules"[\s\S]*?<\/group>/.exec(body);
expect(!!menu, "Menu Modules group exists");
const menuBody = menu ? menu[0] : "";
const mission = menuBody.indexOf('<plugin name="Horizon Mission Log">');
const crew = menuBody.indexOf('<plugin name="Horizon Crew Roster">');
const ship = menuBody.indexOf('<plugin name="Horizon Ship Builder">');
expect(mission >= 0 && crew > mission && ship > crew, "Ship Builder sits with Horizon Mission Log and Horizon Crew Roster in Menu Modules");
const plug = /<plugin name="Horizon Ship Builder">([\s\S]*?)<\/plugin>/.exec(body);
const plugBody = plug ? plug[1] : "";
expect(/<folder\s+source="70 Ship Builder"\s+destination=""\s+priority="0"\s*\/>/.test(plugBody), "Ship Builder installs the folder 70 Ship Builder");
expect(/<defaultType name="Recommended"\s*\/>/.test(plugBody), "Ship Builder is Recommended and ticked by default");
expect(/spaceshipeditormenu\.swf/.test(plugBody) && /HorizonShipBuilder\.dll/.test(plugBody) && /CouldBeUsable/.test(plugBody), "an existing ship builder install starts unticked");
expect(/<plugin name="Horizon Crew Roster">[\s\S]*?<defaultType name="Recommended"\s*\/>/.test(menuBody), "Crew Roster stays Recommended");

finish();
