// Text opacity is a percent on the words, separate from the card fill.
// Missing or non-numeric stays 100. The walk runs only when the value changes.
// Run: node tests/text_opacity_test.js
// Author: Moragar. Last modified: 2026-11-30.
"use strict";
const fs = require("fs");
const path = require("path");
const root = path.resolve(__dirname, "..");
function rd(rel) { return fs.readFileSync(path.join(root, rel), "utf8").replace(/\r\n/g, "\n"); }
const as = rd("actionscript/horizon_block.as");
const insert = rd("actionscript/hz51_insert.as");
const draw = rd("actionscript/hz51_draw.as");
const scan = rd("actionscript/scanner/hzs_block.as");
const ini = rd("Interface/HorizonUI/HorizonUI.default.ini");
const langs = ["en", "de", "fr", "es", "es-mx", "it", "ja", "pl", "pt-br", "zh-cn"];

let failed = 0, passed = 0;
function expect(cond, msg) {
	if (cond) { passed++; return; }
	failed++;
	console.error("FAIL " + msg);
}
function fnText(src, name) {
	const re = new RegExp("(?:private|public) function " + name + "\\(([^)]*)\\)[^{]*\\{");
	const m = re.exec(src);
	if (!m) throw new Error("missing " + name);
	const brace = m.index + m[0].length - 1;
	let depth = 0;
	for (let p = brace; p < src.length; p++) {
		if (src[p] === "{") depth++;
		else if (src[p] === "}") { depth--; if (depth === 0) return { params: m[1], body: src.slice(brace + 1, p) }; }
	}
	throw new Error("unbalanced " + name);
}
function asToJs(body) {
	return body
		.replace(/for each\s*\(\s*var\s+(\w+)\s*:\s*[\w.*]+\s+in\s+/g, "for (let $1 of ")
		.replace(/var (\w+):[\w.*]+/g, "let $1")
		.replace(/catch\s*\(\s*([A-Za-z_]\w*)\s*:\s*[\w.*]+\s*\)/g, "catch($1)")
		.replace(/ as [A-Za-z0-9_.]+/g, "")
		.replace(/\bTextField\(/g, "(");
}
function compile(src, name) {
	const f = fnText(src, name);
	const params = [];
	for (const raw of f.params.split(",")) {
		const p = raw.trim();
		if (!p) continue;
		params.push(p.split(":")[0].split("=")[0].trim());
	}
	return new Function(...params, asToJs(f.body));
}

const row = '{"k":"TextOpacity","l":"TEXT OPACITY","t":"n","mn":20,"mx":100,"st":1,"pct":1}';
expect(as.indexOf(row) > as.indexOf('{"k":"TextScale"') && as.indexOf(row) < as.indexOf('{"k":"TextTone"'), "the slider sits under Text size");
expect(insert.indexOf(row) > insert.indexOf('{"k":"TextScale"') && insert.indexOf(row) < insert.indexOf('{"k":"TextTone"'), "the insert catalog has the same slider");
const help = "How see-through the words on Horizon cards are, from light at 20 to solid at 100. 100 is the same as today. This does not change the card fill.";
expect(fnText(as, "hz51Help").body.indexOf(help) >= 0 && fnText(insert, "hz51Help").body.indexOf(help) >= 0, "English details fallback matches both help tables");

const theme = 'k == "TextScale" || k == "TextOpacity" || k == "TextTone"';
expect(fnText(as, "hz51PvKind").body.indexOf(theme) >= 0, "a theme preset keeps TextOpacity");
expect(fnText(draw, "hz51PvKind").body.indexOf(theme) >= 0, "the draw source keeps TextOpacity in the theme list");

const defAt = as.indexOf("private static const HZ_SET_DEF");
expect(defAt >= 0 && as.slice(defAt, defAt + 4000).indexOf('"TextOpacity":100') >= 0, "a missing saved value starts at 100");
const curAt = as.indexOf("var cur:Object = {");
expect(curAt >= 0 && as.slice(curAt, curAt + 4000).indexOf('"TextOpacity":this.hzTextOpacity') >= 0, "the live settings object carries the percent");
expect(as.indexOf('HZ_VERSION:String = "0.43.5.0"') >= 0, "the settings schema stays 0.43.5.0");

const comment = "; Text opacity 20 - 100. Linear alpha of the words on Horizon cards. 100 is solid, the same as today. 20 is the lightest. Empty or non-numeric = 100. This does not change the card fill.";
expect(ini.indexOf(comment + "\nTextOpacity=100") >= 0, "the default INI has the neighbor-style comment and TextOpacity=100");
expect(as.indexOf(comment) >= 0 && as.indexOf('a.push("TextOpacity="') >= 0, "F11 writes the same comment and key");

const fmt = fnText(as, "hzApplyFmt").body;
const fmt19 = fnText(as, "hzApplyFmt19").body;
expect(fmt.indexOf("tf.alpha = this.hzTextA()") >= 0 && fmt.indexOf("tf.alpha = al") < 0 && fmt.indexOf("hzLetterA") < 0, "old roles use the text alpha and no longer force 1");
expect(fmt.indexOf("hzMix") >= 0, "muted roles still mix their color toward the panel");
expect(fmt19.indexOf("if(!o.cmpL) { tf.alpha = this.hzTextA(); }") >= 0 && fmt19.indexOf("hzLetterA") < 0, "current cards set the text alpha, and a compass letter is skipped");
expect(fnText(as, "hzSText").body.indexOf("hzTextA") < 0, "F11 and arrange ghost text stays solid");

const walk = fnText(as, "hzApplyTextAlpha").body;
expect(walk.indexOf("ENTER_FRAME") < 0 && walk.indexOf("setInterval") < 0 && walk.indexOf("new TextField") < 0, "the walk is not a poll and creates no fields");
expect(walk.indexOf("var fa:Number = this.hzTextA()") >= 0 && walk.indexOf("if(o.cmpL) { continue; }") >= 0 && walk.indexOf("tf.alpha != fa") >= 0 && walk.indexOf("hzLetterA") < 0 && walk.indexOf("HZ_CARD") < 0, "the walk reads the percent once and skips a compass letter by its flag");
const take = fnText(as, "hzTakeTextOpacity").body;
expect(take.indexOf("hzPctOr(v,100,20)") >= 0 && take.indexOf("0.001") >= 0 && take.indexOf("hzApplyTextAlpha") >= 0, "empty stays 100 and an unchanged value does not walk");
const live = fnText(as, "hzSetLive").body;
expect(live.indexOf("hzTakeTextOpacity") >= 0, "the slider and OK apply the percent");
expect(fnText(as, "hzOnIni").body.indexOf('case "textopacity"') >= 0, "the INI reader uses the same apply");
expect(as.indexOf("var mlA:Number = this.hzTextA()") >= 0 && as.indexOf("var aMul:Number = (later ? 0.45 : 1) * mlA") >= 0, "the message log reads the percent once per paint and multiplies its 0.45 and 1");

expect(scan.indexOf('"TextOpacity":100') >= 0, "the scanner default is 100");
expect(scan.indexOf('k == "textopacity" && v.length > 0 && !isNaN(nv)') >= 0, "the scanner reads TextOpacity in the existing style parse");
expect(scan.indexOf("this.hzsTextA = Math.max(20,Math.min(100,opA)) / 100") >= 0 && scan.indexOf("t.alpha = a * this.hzsTextA") >= 0, "scanner words multiply a multiplier cached at parse");
expect(fnText(scan, "hzsTick").body.indexOf("TextOpacity") < 0 && fnText(scan, "hzsTick").body.indexOf("hzsTextA") < 0, "the scanner tick does not read text opacity");
for (const movie of ["actionscript/imp/simp_monoclemenu/MonocleMenu.as", "actionscript/imp/simp_monoclemenu_lrg/MonocleMenu.as"]) {
	const src = rd(movie);
	expect(src.indexOf("t.alpha = a * this.hzsTextA") >= 0 && src.indexOf("this.hzsTextA = Math.max(20,Math.min(100,opA)) / 100") >= 0, movie + " uses the cached scanner multiplier");
}

const host = { hzTextOpacity: 100, walks: 0, hzApplyTextAlpha: function () { this.walks++; } };
host.hzPctOr = compile(as, "hzPctOr").bind(host);
host.hzTextA = compile(as, "hzTextA").bind(host);
host.hzTakeTextOpacity = compile(as, "hzTakeTextOpacity").bind(host);
expect(host.hzPctOr("", 100, 20) === 100 && host.hzPctOr(null, 100, 20) === 100 && host.hzPctOr("nope", 100, 20) === 100, "missing, empty, and non-numeric stay 100");
expect(host.hzPctOr("15", 100, 20) === 20 && host.hzPctOr("140", 100, 20) === 100 && host.hzPctOr("55", 100, 20) === 55, "the percent clamps from 20 to 100");
expect(host.hzTextA() === 1, "100 percent is solid");
host.hzTakeTextOpacity("100");
expect(host.walks === 0 && host.hzTextOpacity === 100, "setting the same percent does not walk");
host.hzTakeTextOpacity("50");
expect(host.walks === 1 && host.hzTextOpacity === 50 && host.hzTextA() === 0.5, "a real change walks once and halves the words");
host.hzTextOpacity = NaN;
expect(host.hzTextA() === 1, "a missing number draws solid");

// Compass strip letters are excluded from text opacity. The tick owns their alpha.
// At any percent the fade matches the formula from before text opacity. The walk does not touch it.
function GStub() {}
GStub.prototype.clear = function () {};
GStub.prototype.lineStyle = function () {};
GStub.prototype.moveTo = function () {};
GStub.prototype.lineTo = function () {};
function distFade(i, deg, W) {
	let dd = i * 45 - deg;
	while (dd > 180) dd -= 360;
	while (dd < -180) dd += 360;
	const cx = W / 2;
	const ppd = (W - 40) / 180;
	const lx = cx + dd * ppd;
	return Math.pow(Math.max(0, 1 - Math.abs(lx - cx) / (cx - 16)), 0.6);
}
const cmp = {
	hzTextOpacity: 20, hzCmpDeg: 12, hzCmpW19: 640, hzCmpC: 0,
	hzCmpTicks19: { graphics: new GStub() }, hzCmpHead19: { text: "" }, hzCmpHeadIn: { text: "" },
	hzCmpHdI: -1, hzCmpHdC: -2, hzCmpLbl19: [], hzTexts: [],
	int: function (n) { return Math.trunc(Number(n)); },
	hzMainCol: function () { return 0xF2F7F9; }
};
for (let i = 0; i < 8; i++) {
	const tf = { alpha: 1, visible: true, x: 0, width: 40 };
	cmp.hzCmpLbl19.push(tf);
	cmp.hzTexts.push({ tf: tf, cmpL: true });
}
const plain = { tf: { alpha: 1 }, cmpL: false };
cmp.hzTexts.push(plain);
global.int = function (n) { return Math.trunc(Number(n)); };
cmp.hzTextA = compile(as, "hzTextA").bind(cmp);
cmp.hzCmpTick19 = compile(as, "hzCmpTick19").bind(cmp);
cmp.hzApplyTextAlpha = compile(as, "hzApplyTextAlpha").bind(cmp);
cmp.hzCmpTick19();
let fadeOk = true;
for (let i = 0; i < 8; i++) {
	if (Math.abs(cmp.hzCmpLbl19[i].alpha - distFade(i, 12, 640)) > 1e-9) fadeOk = false;
}
expect(fadeOk, "at 20 the compass tick still uses the old distance fade");
cmp.hzApplyTextAlpha();
let kept = true;
for (let i = 0; i < 8; i++) {
	if (Math.abs(cmp.hzCmpLbl19[i].alpha - distFade(i, 12, 640)) > 1e-9) kept = false;
}
expect(kept && plain.tf.alpha === 0.2, "the opacity walk skips compass letters and writes the percent on other words");
const tickBody = fnText(as, "hzCmpTick19").body;
expect(tickBody.indexOf("ENTER_FRAME") < 0 && tickBody.indexOf("hzTextA") < 0 && tickBody.indexOf("hzLetterA") < 0, "the compass tick does not read text opacity");
expect(fnText(as, "hzBuildCmp19").body.indexOf('0,"center",0xFFFFFF,true)') >= 0, "the eight strip letters are flagged when they are built");
expect(as.indexOf("function hzLetterA") < 0, "letter alpha is not a second formula");

const labels = {
	en: "TEXT OPACITY", de: "TEXTDECKKRAFT", fr: "OPACITÉ TEXTE", es: "OPACIDAD DEL TEXTO",
	"es-mx": "OPACIDAD DEL TEXTO", it: "OPACITÀ TESTO", ja: "文字の不透明度", pl: "KRYCIE TEKSTU",
	"pt-br": "OPACIDADE DO TEXTO", "zh-cn": "文字不透明度"
};
for (const stem of langs) {
	const j = JSON.parse(rd("Data/SFSE/Plugins/HorizonUI/Localization/" + stem + ".json"));
	expect(j.hud.hud_label.text_opacity === labels[stem], stem + " label");
	expect(j.settings.details.TextOpacity && j.settings.details.TextOpacity.length > 20, stem + " details");
	expect(j.settings.line.TextOpacity && j.settings.line.TextOpacity.length > 10, stem + " line");
	expect(j.settings.details.TextOpacity.indexOf("20") >= 0 && j.settings.line.TextOpacity.indexOf("100") >= 0, stem + " states the range");
}
expect(JSON.parse(rd("Data/SFSE/Plugins/HorizonUI/Localization/en.json")).settings.details.TextOpacity === help, "English details match the help fallback");

if (failed) { console.error(failed + " FAILED"); process.exit(1); }
console.log("text_opacity_test passed (" + passed + ")");
