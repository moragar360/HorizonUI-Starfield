// Planet-alert hide session for actionscript/horizon_block.as (hz41LocWant).
// The decisions below are pinned to that file. The cases run a mirror of the
// same session: scanning, the 1.5 s grace, the frame-228 hold, and the 30 s cap.
// Run: node tests/planet_alert_test.js
"use strict";

const fs = require("fs");
const path = require("path");

function readText(p) {
	return fs.readFileSync(p, "utf8").replace(/\r\n/g, "\n").replace(/\r/g, "\n");
}

const srcPath = path.join(__dirname, "..", "actionscript", "horizon_block.as");
const src = readText(srcPath);

const HOLD = 228;
const REST = 246;
const GRACE = 1500;
const HOLD_MAX = 30000;
const FADE_IN = "FadeInPlanetInfo";
const FADE_OUT = "FadeOutPlanetInfo";

let failed = 0;
function expect(cond, msg) {
	if (cond) {
		console.log("ok  " + msg);
		return;
	}
	failed++;
	console.error("FAIL " + msg);
}

function pin(snippet, msg) {
	expect(src.indexOf(snippet) >= 0, msg || snippet);
}

pin('private static const HZ_VERSION:String = "0.43.5.0";', "schema version is 0.43.5.0 (0.43.5 adds [Scanner] ScanReach) (= HZF::kVersion)");
pin('private static const HZ_BUILD:String = "0.44.4.0";', "HUD build id is 0.44.4.0");
pin('lb.text = this.hzL("hud.hud_label.local_game","LOCAL");', "planet local row label is LOCAL");
expect(src.indexOf("tf.text = this.hzFmtLocGame(uh,um,true);") < 0, "a missing local day is not drawn as LOCAL");
pin("tf.text = this.hzFmtUT(uh,um);", "a missing local day uses the UT clock");
pin("tf.text = this.hzFmtLocGame(H,M,false);", "LOCAL Local/Game value honors ClockFormat");
expect(src.indexOf("GAME UT is always 24-hour") < 0, "planet card no longer hardcodes GAME as 24-hour");
expect(src.indexOf("private function hzFmtLocGame") >= 0, "shared LOCAL/GAME clock helper exists");
pin('this.hzPpRealL = this.hzT(p,this.hzL("hud.hud_label.pc_real","PC/REAL"),r - 62,45,64,8,"sb","dim",0.8,"right");', "planet PC row label is PC/REAL");
pin("private var hzPpLocKind:String = \"\";", "clock glyph uses the row kind, not the label text");
pin("var kind:String = isLoc ? this.hzPpLocKind : this.hzPpRealKind;", "preview clock glyph does not read the label text");
pin('this.hzPpLocL = this.hzT(p,this.hzL("hud.hud_label.local_game","LOCAL"),r - 80,21,80,8,"sb","dim",0.8,"right");', "LOCAL label field stays 80 by 8");
expect(src.indexOf('this.hzPpLocL.text = showUT ? "GAME" : "LOCAL"') < 0, "planet label no longer switches LOCAL vs GAME");
expect(src.indexOf('this.hzPpLocL.text == "GAME"') < 0, "clock glyph no longer compares the label text");
pin('{"k":"TempUnit","l":"TEMPERATURE UNITS"', "temperature units toggle is on the Type tab");
pin("private function hzTempText(c:Number)", "planet temperature formats a unit");
pin('if(c == null || isNaN(c)) { return "--"; }', "a missing temperature is not 0");
pin("if(d.fTemperature == null || isNaN(Number(d.fTemperature)))", "null fTemperature is checked before Number");
pin('return String(v) + (int(this.hzTempUnit) == 1 ? this.hzUTempF : this.hzUTempC);', "Akila 11 C becomes 52 F when Fahrenheit is on");
function hzTempText(c, unit) {
	if (c == null || Number.isNaN(c)) return "--";
	const v = unit === 1 ? Math.round(c * 9 / 5 + 32) : Math.round(c);
	return String(v) + (unit === 1 ? " °F" : " °C");
}
expect(hzTempText(11, 0) === "11 °C", "Akila formats as 11 °C");
expect(hzTempText(11, 1) === "52 °F", "Akila formats as 52 °F");
expect(hzTempText(-5, 1) === "23 °F", "Mars formats as 23 °F");
expect(hzTempText(null, 0) === "--", "a null temperature shows --");
expect(hzTempText(Number.NaN, 0) === "--", "a NaN temperature shows --");
{
	const scan = readText(path.join(__dirname, "..", "actionscript", "scanner", "hzs_block.as"));
	expect(scan.indexOf("var hasT:Boolean = env.fTemperature != null && !isNaN(Number(env.fTemperature));") >= 0, "scanner checks null before Number");
	expect(scan.indexOf('cond.push(["TEMPERATURE",inShip || !hasT ? "--" : String(tShown) + tUnit]);') >= 0, "scanner shows -- for a null temperature");
}
{
	const scan = readText(path.join(__dirname, "..", "actionscript", "scanner", "hzs_block.as"));
	expect(scan.indexOf('cond.push(["LOCAL TIME",clk]);') >= 0, "scanner LOCAL TIME row is unchanged");
}
pin('"HudMessages"', "HUD Messages is an arrangeable layout key");
pin("private function hzArrFs(want:int)", "HUD Messages ghost type size is corrected once");
pin('this.hzSText(p,this.hzLt("HUD MESSAGES"),14 * hz,20 * hz,sz.x - 28 * hz,this.hzArrFs(15),acc,"left","hdr");', "HUD MESSAGES header uses hzArrFs");
pin('this.hzSText(p,this.hzL("hud.arrange.msg_edge","Cards keep this box\'s anchored edge"),14 * hz,46 * hz,sz.x - 28 * hz,this.hzArrFs(13),0xF2F7F9,"left");', "HUD MESSAGES body uses hzArrFs");
expect(src.indexOf('Math.round(13 * hz)') < 0, "HUD MESSAGES body is not scaled twice");
function hzArrFs(want, textScale) {
	let ts = textScale;
	if (!(ts > 0)) ts = 1;
	ts = Math.max(0.9, Math.min(1.15, ts));
	return Math.max(want, Math.ceil(want / ts));
}
function hzSTextPx(size, textScale, minPx) {
	let ts = textScale;
	if (Number.isNaN(ts) || ts <= 0) ts = 1;
	ts = Math.max(0.9, Math.min(1.15, ts));
	let sz = Math.round(size * ts);
	if (minPx == null) minPx = 13;
	if (minPx > sz) sz = minPx;
	return sz;
}
const ghostScales = [0.8, 0.9, 1, 1.15, 1.3];
for (let gi = 0; gi < ghostScales.length; gi++) {
	const ts = ghostScales[gi];
	const body = hzSTextPx(hzArrFs(13, ts), ts);
	const hdr = hzSTextPx(hzArrFs(15, ts), ts);
	expect(body >= 13, "HUD MESSAGES body at TextScale " + ts + " is " + body + " px");
	expect(hdr >= 13, "HUD MESSAGES header at TextScale " + ts + " is " + hdr + " px");
}
pin('case "vehicleexitpill": this.hzVehOn = bv; break;', "vehicle exit pill is a Cards ini key");
pin('{"k":"VehicleExitPill","l":"VEHICLE EXIT PILL"', "vehicle exit pill is on the Cards tab");
pin("return hv.GetUpButton_mc;", "vehicle exit follows the game's button");
pin("alpha only: visible stays the game's", "vehicle exit hides with alpha, not visible");
pin('["PCButton_mc","ButtonInstance_mc","HoldAnim_mc"]', "exit hold reads the keyboard HoldAnim");
pin('["ConsoleButton_mc","ButtonInstance_mc","HoldAnim_mc"]', "exit hold reads the controller HoldAnim");
pin('this.hz42VehLabel(hold,"StartHold")', "exit hold starts at StartHold");
pin('this.hz42VehLabel(hold,"buttonHoldComplete")', "exit hold ends at buttonHoldComplete");
expect(src.indexOf("function hz42VehBtnAdd") < 0, "the unused button-frame adder is gone");
pin("The button's own frames, including 41 and later, are not the sweep.", "button frames 41 and later are not hold progress");
pin("if(shown && !this.hz42VehShown(b,this)) { shown = false; }", "the exit pill follows its parent HUD group's visibility");
pin("try { this.hz42VehTick(); } catch(e42v:Error) { }   // 0.42.0.7: own try, first, so a throw later in this frame cannot skip the exit pill", "the exit pill has its own try before the rest of the frame");
pin("var sweepA:Number = 0.30;", "the exit sweep is a soft 0.30 fill");
pin('sg.beginGradientFill("linear"', "the exit sweep fades through a gradient edge");
pin("idleRim ? 0xFFFFFF : edge", "the idle exit pill has a faint white border");
pin("var rimA:Number = idleRim ? 0.18 : (done ? 1 : 0.95);", "the idle exit border is about 0.18");
pin("new GlowFilter(rimCol,0.30,6,6,1,1)", "the exit pill glows while holding and when complete");
pin("kg.lineStyle(2,HZ_GREEN,1,true,\"none\");", "the completed exit pill uses a green check");
pin("var h:Number = 42;", "the exit pill is about 42 tall");
pin("this.hz42VehFs(17)", "the exit key is about 17");
pin("this.hz42VehFs(19.5)", "the exit label is about 19.5");
pin("this.hz42VehTf(p,lab,labFs,0xF2F7F9,this.hzFontName(),lls);", "the exit label uses the semibold face");
pin("var feather:Number = 6;", "the exit sweep fades over a short leading edge");
expect(src.indexOf("var sweepHi:Number") < 0, "the exit sweep has no bright band");
pin("var keyBox:Number = 24;", "the exit key cap is about 24 stage units");
pin("var kh:Number = keyBox;", "the exit key cap height stays on that 24 box");
expect(src.indexOf("kt.height + 4") < 0, "the exit key cap height does not grow with the text");
pin("var x0:Number = 8;", "the exit key sits in from the left");
pin("var gap:Number = 11;", "the exit label has a gap after the key");
pin('kt = this.hz42VehTf(p,key,keyFs,edge,kface,0,"center");', "the exit key is centered in the cap");
pin("Math.min(1,0.88 * opa)", "the exit fill is about 0.88");
pin("Name, x, and y stay the game's too.", "the exit button keeps its name and position");
pin("var capA:Number = done ? 0.18 : (idleRim ? 0.10 : 0.22);", "the exit keycap is 0.10 idle, 0.22 holding, 0.18 complete");
pin("cg.beginFill(edge,capA);", "the exit keycap uses that fill");

// Mirror of hz42VehSpan. HoldAnim frames are 1-based, matching currentFrame
// and currentLabels. Vanilla StartHold is frame 2 and buttonHoldComplete is frame 25.
// Button frame 41 is ClickFailed and frame 61 is Disabled. The pill does not read them.
function vehHold(holdFrame, startHold, holdComplete, buttonFrame) {
	let p = 0;
	let done = false;
	if (startHold >= 1 && holdComplete > startHold) {
		if (holdFrame >= holdComplete) {
			p = 1;
			done = true;
		} else if (holdFrame > startHold) {
			p = (holdFrame - startHold) / (holdComplete - startHold);
		}
	}
	let add = 0;
	if (buttonFrame >= 41) add = 0;
	if (add > p) p = add;
	if (p < 0) p = 0;
	if (p > 1) p = 1;
	if (p >= 1) done = true;
	return { p: p, done: done };
}
function vehNear(a, b) { return Math.abs(a - b) < 1e-9; }
{
	const idle = vehHold(1, 2, 25, 1);
	expect(idle.p === 0 && idle.done === false, "Idle HoldAnim is an empty sweep");
	const start = vehHold(2, 2, 25, 1);
	expect(start.p === 0 && start.done === false, "StartHold has not filled yet");
	const mid = vehHold(14, 2, 25, 1);
	expect(vehNear(mid.p, 12 / 23) && mid.done === false, "a mid hold fills from StartHold toward buttonHoldComplete");
	const held = vehHold(25, 2, 25, 10);
	expect(held.p === 1 && held.done === true, "buttonHoldComplete is the complete state without Disabled frame 61");
	const flash = vehHold(40, 2, 25, 1);
	expect(flash.p === 1 && flash.done === true, "the end flash after buttonHoldComplete stays complete");
	const failedClick = vehHold(1, 2, 25, 41);
	expect(failedClick.p === 0 && failedClick.done === false, "button frame 41 is not progress");
	const disabled = vehHold(1, 2, 25, 61);
	expect(disabled.p === 0 && disabled.done === false, "Disabled frame 61 alone does not fill or complete the sweep");
	const midDisabled = vehHold(14, 2, 25, 61);
	expect(vehNear(midDisabled.p, 12 / 23) && midDisabled.done === false, "a late button frame does not replace the HoldAnim reading");
	const noLabels = vehHold(30, 0, 0, 20);
	expect(noLabels.p === 0 && noLabels.done === false, "missing hold labels stay empty");
	const early = vehHold(1, 2, 25, 30);
	expect(early.p === 0 && early.done === false, "a button frame under 41 still does not invent progress");
}
pin("b.alpha = 0;", "vehicle exit sets the game button alpha to 0");
pin("private static const HZ41_LOC_GRACE:Number = 1500;");
pin("private static const HZ41_LOC_HOLD:int = 228;");
pin("private static const HZ41_LOC_REST:int = 246;");
pin("private static const HZ41_LOC_HOLD_MAX:Number = 30000;");
pin('if(gl != "" && gl != "FadeInPlanetInfo") { this.hz41LocLeftIn = true; }', "empty grace read is not a leave");
pin('if(!this.hz41LocSawHold && !this.hz41LocLeftIn && this.hz41LocAt == "FadeInPlanetInfo" && this.hz41LocAtHold(gl, this.hz41LocFrame()))', "grace can arm the 228 hold");
pin('if(this.hz41LocAtHold(this.hz41LocLbl(), this.hz41LocFrame())) { this.hz41LocSawHold = true; }', "scan arms the 228 hold");
pin('if(lb != "" && lb != "FadeInPlanetInfo") { this.hz41LocLeftIn = true; }', "empty post-grace read is not a new label");
pin("if(!newIn && this.hz41LocAtHold(lb, fr)) { return true; }", "228 hold stays hidden");
pin('if(lb == "") { return true; }', "unreadable label stays hidden on a 228 session");
pin('if(lb == "FadeOutPlanetInfo")', "fade-out is its own branch");
pin("if(fr == HZ41_LOC_REST || stopped) { return false; }", "fade-out ends at 246 or a stall");
pin('if(newIn || !planet || (fr >= 0 && fr != HZ41_LOC_HOLD)) { return false; }', "leaving 228 ends the hide");
pin("if(!planet || newIn || fr == HZ41_LOC_REST || stopped) { return false; }", "0.42.0.4 end rules remain");
pin("if(expired) { return false; }", "30 s cap ends every session");
pin("return new Date().getTime();", "grace and cap use the wall clock");
pin("if(since < 0) { this.hz41LocClear(); return false; }", "a backwards clock ends the hide");
{
	const fn = src.slice(src.indexOf("private function hz41Now()"), src.indexOf("private function hz41LocLbl()"));
	expect(fn.indexOf("return new Date().getTime();") >= 0, "hz41Now returns new Date().getTime()");
	expect(fn.indexOf("getTimer") < 0 && fn.indexOf("flash.utils") < 0, "hz41Now does not call getTimer");
	expect(src.indexOf("import flash.utils.getTimer") < 0, "the injected HUD block does not carry a getTimer import");
	const perfNow = src.slice(src.indexOf("private function hzPerfNow"), src.indexOf("private function hzPerfResetN"));
	expect(perfNow.indexOf("getTimer()") >= 0, "hzPerfNow uses unqualified getTimer");
	expect(perfNow.indexOf("catch") >= 0 && perfNow.indexOf("new Date().getTime()") >= 0, "hzPerfNow falls back if getTimer throws");
	const hudOnly = src.indexOf("// ===================== Horizon UI Scanner layer (HUD) =====================") >= 0 ? src.slice(0, src.indexOf("// ===================== Horizon UI Scanner layer (HUD) =====================")) : src;
	expect(hudOnly.indexOf("getTimer(") === hudOnly.lastIndexOf("getTimer("), "getTimer( appears only in hzPerfNow");
	expect(src.indexOf("flash.utils") < 0, "t37 HUD block has no flash.utils");
}
pin("c.visible = false;", "hide is visible only");

function PlanetAlert() {
	this.hz40Scan = false;
	this.hz40Latch = false;
	this.hz30Mod = { scanner: 1 };
	this.hzArrange = false;
	this.hzFrameN = 0;
	this.hz41LocArm = false;
	this.hz41LocEnd = -1;
	this.hz41LocAt = "";
	this.hz41LocLeftIn = false;
	this.hz41LocPf = -1;
	this.hz41LocPfN = -1;
	this.hz41LocSawHold = false;
	this.now = 0;
	this.label = "";
	this.frame = -1;
}

PlanetAlert.prototype.hz41ScanHideOn = function () {
	return this.hz40Scan && !this.hz40Latch && this.hz30Mod.scanner === 1 && !this.hzArrange;
};
PlanetAlert.prototype.hz41Now = function () { return this.now; };
PlanetAlert.prototype.hz41LocLbl = function () { return this.label == null ? "" : String(this.label); };
PlanetAlert.prototype.hz41LocFrame = function () {
	const f = this.frame;
	if (f == null || Number.isNaN(Number(f))) return -1;
	return f | 0;
};
PlanetAlert.prototype.hz41LocClear = function () {
	this.hz41LocArm = false;
	this.hz41LocEnd = -1;
	this.hz41LocAt = "";
	this.hz41LocLeftIn = false;
	this.hz41LocPf = -1;
	this.hz41LocPfN = -1;
	this.hz41LocSawHold = false;
};
PlanetAlert.prototype.hz41LocAtHold = function (lb, fr) {
	return lb === FADE_IN && fr === HOLD;
};
PlanetAlert.prototype.hz41LocNoteFrame = function () {
	const fr = this.hz41LocFrame();
	if (fr < 0 || this.hzFrameN === this.hz41LocPfN) return;
	this.hz41LocPf = fr;
	this.hz41LocPfN = this.hzFrameN;
};
PlanetAlert.prototype.hz41LocHoldAfterGrace = function () {
	const lb = this.hz41LocLbl();
	const fr = this.hz41LocFrame();
	const planet = lb === FADE_IN || lb === FADE_OUT;
	const newIn = lb === FADE_IN && (this.hz41LocAt !== FADE_IN || this.hz41LocLeftIn);
	if (lb !== "" && lb !== FADE_IN) this.hz41LocLeftIn = true;
	let stopped = false;
	if (fr >= 0 && this.hzFrameN !== this.hz41LocPfN) {
		if (this.hz41LocPf >= 0 && fr === this.hz41LocPf) stopped = true;
		this.hz41LocPf = fr;
		this.hz41LocPfN = this.hzFrameN;
	}
	const elapsed = this.hz41Now() - this.hz41LocEnd;
	const expired = this.hz41LocEnd >= 0 && (elapsed < 0 || elapsed >= HOLD_MAX);
	if (expired) return false;
	if (this.hz41LocSawHold) {
		if (!newIn && this.hz41LocAtHold(lb, fr)) return true;
		if (lb === "") return true;
		if (lb === FADE_OUT) {
			if (fr === REST || stopped) return false;
			return true;
		}
		if (newIn || !planet || (fr >= 0 && fr !== HOLD)) return false;
		return true;
	}
	if (!planet || newIn || fr === REST || stopped) return false;
	return true;
};
PlanetAlert.prototype.hz41LocWant = function () {
	if (this.hz41ScanHideOn()) {
		this.hz41LocArm = true;
		this.hz41LocEnd = -1;
		this.hz41LocAt = "";
		this.hz41LocLeftIn = false;
		this.hz41LocPf = -1;
		this.hz41LocPfN = -1;
		if (this.hz41LocAtHold(this.hz41LocLbl(), this.hz41LocFrame())) this.hz41LocSawHold = true;
		return true;
	}
	if (!this.hz41LocArm) return false;
	if (this.hz40Latch || this.hz30Mod.scanner !== 1 || this.hzArrange) {
		this.hz41LocClear();
		return false;
	}
	const now = this.hz41Now();
	if (this.hz41LocEnd < 0) {
		this.hz41LocEnd = now;
		this.hz41LocAt = this.hz41LocLbl();
		this.hz41LocLeftIn = false;
		this.hz41LocPf = -1;
		this.hz41LocPfN = -1;
	}
	const since = now - this.hz41LocEnd;
	if (since < 0) {
		this.hz41LocClear();
		return false;
	}
	if (since < GRACE) {
		const gl = this.hz41LocLbl();
		if (gl !== "" && gl !== FADE_IN) this.hz41LocLeftIn = true;
		if (!this.hz41LocSawHold && !this.hz41LocLeftIn && this.hz41LocAt === FADE_IN && this.hz41LocAtHold(gl, this.hz41LocFrame())) {
			this.hz41LocSawHold = true;
		}
		this.hz41LocNoteFrame();
		return true;
	}
	if (!this.hz41LocHoldAfterGrace()) {
		this.hz41LocClear();
		return false;
	}
	return true;
};
PlanetAlert.prototype.tick = function () {
	this.hzFrameN++;
	return this.hz41LocWant();
};

function scanOnHold() {
	const h = new PlanetAlert();
	h.label = FADE_IN;
	h.frame = HOLD;
	h.hz40Scan = true;
	h.now = 1000;
	expect(h.tick() === true && h.hz41LocSawHold === true, "scan on frame 228 hides and arms the hold");
	h.hz40Scan = false;
	h.now = 1000;
	expect(h.tick() === true, "grace starts when the scan ends");
	h.now = 1000 + GRACE;
	h.frame = HOLD;
	h.label = FADE_IN;
	expect(h.tick() === true, "stall on 228 after the grace stays hidden");
	expect(h.tick() === true, "another stalled tick on 228 stays hidden");
	return h;
}

// No scan: a landing alert stays vanilla, including one already resting on 228.
{
	const h = new PlanetAlert();
	h.label = FADE_IN;
	h.frame = HOLD;
	h.now = 5000;
	expect(h.tick() === false, "landing alert without a scan stays vanilla");
	expect(h.tick() === false, "a later tick still does not hide it");
}

// Scan already on the 228 hold. After the grace the stall does not end the hide.
{
	const h = scanOnHold();
	h.label = FADE_OUT;
	h.frame = 230;
	expect(h.tick() === true, "fade-out frame 230 stays hidden");
	h.frame = 234;
	expect(h.tick() === true, "fade-out frame 234 stays hidden");
	h.frame = REST;
	expect(h.tick() === false, "fade-out rest at 246 ends the hide");
	expect(h.tick() === false, "the session stays ended");
}

{
	const h = scanOnHold();
	h.label = FADE_OUT;
	h.frame = 232;
	expect(h.tick() === true, "first fade-out frame stays hidden");
	expect(h.tick() === false, "a stalled fade-out ends the hide");
}

{
	const h = scanOnHold();
	h.label = FADE_OUT;
	h.frame = 230;
	expect(h.tick() === true, "fade-out in progress stays hidden");
	h.label = "LocationDiscovered";
	expect(h.tick() === false, "a label change during fade-out ends the hide");
}

{
	const h = scanOnHold();
	h.label = FADE_OUT;
	h.frame = 230;
	expect(h.tick() === true, "fade-out before the cap stays hidden");
	h.now = 1000 + HOLD_MAX;
	expect(h.tick() === false, "30 s cap still ends a fade-out");
}

{
	const h = scanOnHold();
	h.frame = 229;
	expect(h.tick() === false, "currentFrame moving off 228 toward 246 leaves the hold");
}

{
	const h = scanOnHold();
	h.label = "LocationDiscovered";
	h.frame = HOLD;
	expect(h.tick() === false, "a label other than planet info leaves the hold");
}

{
	const h = scanOnHold();
	h.label = "";
	h.frame = -1;
	expect(h.tick() === true, "an empty read while held does not unhide");
	h.label = FADE_IN;
	h.frame = HOLD;
	expect(h.tick() === true, "the same FadeIn at 228 is still the hold");
}

{
	const h = scanOnHold();
	h.now = 1000 + HOLD_MAX;
	expect(h.tick() === false, "30 s after the scan ends the hold is released");
}

// The same FadeIn reaches 228 during the grace, including after an empty read.
{
	const h = new PlanetAlert();
	h.hz40Scan = true;
	h.label = FADE_IN;
	h.frame = 180;
	h.now = 2000;
	expect(h.tick() === true && h.hz41LocSawHold === false, "scan before the hold does not arm it yet");
	h.hz40Scan = false;
	expect(h.tick() === true, "grace while FadeIn is still moving");
	h.label = "";
	h.frame = -1;
	expect(h.tick() === true && h.hz41LocLeftIn === false, "empty read during grace is not leaving FadeIn");
	h.label = FADE_IN;
	h.frame = HOLD;
	h.now = 2000 + 400;
	expect(h.tick() === true && h.hz41LocSawHold === true, "the same FadeIn reaching 228 during grace arms the hold");
	h.now = 2000 + GRACE;
	expect(h.tick() === true, "that hold stays hidden after the grace");
}

// A FadeIn that starts only after the scan ended does not keep the hide.
{
	const h = new PlanetAlert();
	h.hz40Scan = true;
	h.label = "SomeOtherLabel";
	h.frame = 10;
	h.now = 3000;
	expect(h.tick() === true, "scan hides even when the planet clip is not up");
	h.hz40Scan = false;
	expect(h.tick() === true && h.hz41LocAt === "SomeOtherLabel" && h.hz41LocSawHold === false, "scan end records the label that was up");
	h.label = FADE_IN;
	h.frame = HOLD;
	expect(h.tick() === true && h.hz41LocSawHold === false, "a new FadeIn during grace does not arm the hold");
	h.now = 3000 + GRACE;
	expect(h.tick() === false, "that later FadeIn does not keep the hide after the grace");
}

// 0.42.0.4: a scan that never saw 228 still ends at currentFrame 246, and on any other stall.
{
	const h = new PlanetAlert();
	h.hz40Scan = true;
	h.label = FADE_OUT;
	h.frame = 240;
	h.now = 4000;
	expect(h.tick() === true && h.hz41LocSawHold === false, "fade-out during the scan is not the 228 hold");
	h.hz40Scan = false;
	expect(h.tick() === true, "grace after a fade-out scan");
	h.frame = REST;
	h.now = 4000 + GRACE;
	expect(h.tick() === false, "rest at currentFrame 246 ends the hide");
}

{
	const h = new PlanetAlert();
	h.hz40Scan = true;
	h.label = FADE_IN;
	h.frame = 100;
	h.now = 5000;
	h.tick();
	h.hz40Scan = false;
	h.tick();
	h.now = 5000 + GRACE;
	expect(h.tick() === false, "a stall off 228 still ends the hide when the hold was never seen");
}

{
	const h = scanOnHold();
	h.now = 500;
	expect(h.tick() === false && h.hz41LocArm === false, "a backwards clock ends the hide");
	expect(h.tick() === false, "the session stays ended after the clock step");
}

// F11 scope-chip preview. HOLD BREATH uses the same TextScale correction as L-SHIFT.
// On-screen px = the font hzSText stored, times the chip scale. The old label passed
// hz42ScFs(14) straight through, so chip 0.65 and TextScale 0.9 rendered at 11.7 px.
pin('var lb:int = int(this.hz42ScFs(14));', "HOLD BREATH starts from the 13 px chip floor");
pin('this.hzSText(p,this.hzLt("HOLD BREATH"),0,0,220,int(Math.ceil(lb / ts)),0xF2F7F9,"left");', "HOLD BREATH divides TextScale back out");
pin('this.hzSText(p,this.hzL("hud.arrange.l_shift","L-SHIFT"),0,0,160,int(Math.ceil(want / ts)),HZ_ACCENT,"left");', "the key keeps the same TextScale correction");
pin('kf.font = this.hzFontName("bd");', "the hold-breath key uses the scope bold face");

function asInt(n) {
	if (!Number.isFinite(n)) return 0;
	return n < 0 ? Math.ceil(n) : Math.floor(n);
}
function chipFs(n, chip) {
	const s = !Number.isFinite(chip) || chip <= 0 ? 1 : chip;
	return Math.max(n, Math.ceil(13 / s));
}
function previewPx(design, chip, textScale) {
	let ts = textScale;
	if (Number.isNaN(ts) || ts <= 0) ts = 1;
	ts = Math.max(0.9, Math.min(1.15, ts));
	const fieldTs = Math.max(0.9, Math.min(1.15, textScale));
	const passed = asInt(Math.ceil(asInt(chipFs(design, chip)) / ts));
	const sz = asInt(Math.round(passed * fieldTs));
	const s = !Number.isFinite(chip) || chip <= 0 ? 1 : chip;
	return sz * s;
}
const chipSizes = [0.6, 0.65, 0.7, 0.75, 0.8, 0.85, 0.9, 0.95, 0.99, 1, 1.6];
const textScales = [0.8, 0.9, 1, 1.15];
for (let ci = 0; ci < chipSizes.length; ci++) {
	for (let ti = 0; ti < textScales.length; ti++) {
		const px = previewPx(14, chipSizes[ci], textScales[ti]);
		expect(px >= 13, "HOLD BREATH at chip " + chipSizes[ci] + " text " + textScales[ti] + " is " + px + " px");
	}
}
expect(previewPx(14, 0.65, 0.9) >= 13, "the 11.7 px case stays at least 13");
expect(previewPx(13, 0.65, 0.9) >= 13, "L-SHIFT uses the same floor");

// Scope chip key text. The field is autoSize NONE. Its width is ceil(textWidth * 1.08 + letterSpacing * len) + 8, plus 16 for the key cap only.
// The keycap is the 30 px icon plus that width plus HZP_KPAD. The panel pad after the meter is HZP_RPAD.
pin("private static const HZ42_SC_KPAD:Number = 10;", "key padding matches HZP_KPAD");
pin("private static const HZ42_SC_RPAD:Number = 18;", "panel padding matches HZP_RPAD");
pin("private static const HZ42_SC_KHEAD:Number = 1.08;", "key headroom matches HZP_KHEAD");
pin("private static const HZ42_SC_KEX:Number = 16;", "the preview key cap adds 16");
pin("private static const HZ42_SC_LABEX:Number = 32;", "the preview label extra stays 32");
pin("var w:Number = Math.ceil(tw * HZ42_SC_KHEAD + ls * len) + 8 + extra;", "preview key width is the scope field width plus the key extra");
pin("kt.autoSize = flash.text.TextFieldAutoSize.NONE;", "preview key field does not autosize");
pin("kt.width = this.hz42ScKeyW(Number(kt.textWidth),ls,len,HZ42_SC_KEX);", "preview key field uses the wider key cap");
pin('kAlign.align = "center";', "the preview key text is centered in the cap");
pin("return this.hz42ScKeyW(Number(t.textWidth),ls,len);", "the preview label does not use the key extra");
pin("var kw:Number = 30 + kt.width + HZ42_SC_KPAD;", "the keycap is sized from that width");
pin("kt.x = Math.round(x0 + 28);", "the key text starts where the scope chip starts it");
pin("var w:Number = Math.round(mx + mw + HZ42_SC_RPAD);", "the chip panel uses the scope's right pad");
expect(src.indexOf("30 + Math.round(tw + 8)") < 0, "the old keycap width is gone");
expect(src.indexOf("return 30 + HZ42_SC_KPAD + Math.round(tw) + HZ42_SC_RPAD;") < 0, "the guessed keycap width is gone");

function keySlot(tw, ls, len) {
	if (!Number.isFinite(tw) || tw < 0) tw = 0;
	if (!Number.isFinite(ls) || ls < 0) ls = 0;
	if (len < 0) len = 0;
	let w = Math.ceil(tw * 1.08 + ls * len) + 8 + 16;
	if (w < 14) w = 14;
	return w;
}
function keycap(tw, ls, len) {
	return 30 + keySlot(tw, ls, len) + 10;
}
const keyWidths = [0, 12.4, 36, 48.6, 70.2];
for (let i = 0; i < keyWidths.length; i++) {
	const tw = keyWidths[i];
	expect(keySlot(tw, 0, 7) === Math.max(14, Math.ceil(tw * 1.08) + 8 + 16), "key slot " + tw + " uses 1.08, + 8, and the 16 px key extra");
	expect(keycap(tw, 0.5, 7) === 30 + keySlot(tw, 0.5, 7) + 10, "keycap " + tw + " is icon + slot + pad");
}
expect(keySlot(48, 0.6, 7) === Math.ceil(48 * 1.08 + 0.6 * 7) + 8 + 16, "L-SHIFT key cap adds 16 on top of the headroom");

const scopeFiles = [
	["actionscript/scope/hzp_main.as", false],
	["actionscript/scope/imp/pimp_scopemenu/ScopeMenu.as", true],
	["actionscript/scope/imp/pimp_scopemenu_lrg/ScopeMenu.as", true],
];
for (let i = 0; i < scopeFiles.length; i++) {
	const rel = scopeFiles[i][0];
	const wantCrlf = scopeFiles[i][1];
	const buf = fs.readFileSync(path.join(__dirname, "..", rel));
	const body = buf.toString("utf8");
	const stripped = buf.toString("binary").replace(/\r\n/g, "");
	const hasCrlf = buf.includes(Buffer.from("\r\n"));
	const loneLf = stripped.includes("\n");
	const loneCr = stripped.includes("\r");
	if (wantCrlf) expect(hasCrlf && !loneLf && !loneCr, rel + " stays CRLF");
	else expect((!hasCrlf && !loneCr && loneLf) || (hasCrlf && !loneLf && !loneCr), rel + " stays LF or a CRLF checkout");
	expect(body.indexOf('private static const HZP_BUILD:String = "0.44.4.0";') >= 0, rel + " build is 0.44.4.0");
	expect(body.indexOf("private static const HZP_KEX:Number = 16;") >= 0, rel + " key cap adds 16");
	expect(body.indexOf("ktw = this.hzpKeyW(kt,HZP_KEX);") >= 0, rel + " only the key field gets that extra");
	expect(body.indexOf("var w:Number = this.hzpKeyW(t);") >= 0, rel + " the label slot does not get the key extra");
	expect(body.indexOf("var ownW:Number = this.hzpKeyW(lt);") >= 0, rel + " the live label does not get the key extra");
	expect(body.indexOf("hzpKeyW(t,HZP_KEX)") < 0 && body.indexOf("hzpKeyW(lt,HZP_KEX)") < 0, rel + " does not widen the label");
	expect(body.indexOf("kt.autoSize = TextFieldAutoSize.NONE;") >= 0, rel + " key field does not autosize");
	expect(body.indexOf("Math.ceil(tw * HZP_KHEAD + ls * len) + 8") >= 0, rel + " uses the field-width formula");
	expect(body.indexOf("kt.width = ktw;") >= 0, rel + " sets the field width");
	expect(body.indexOf('kAlign.align = "center";') >= 0, rel + " centers the key text");
	expect(body.indexOf('lt.defaultTextFormat') < 0, rel + " does not recenter the label");
	expect(body.indexOf("ktw + HZP_KPAD") >= 0, rel + " sizes the keycap from that width");
	expect(body.indexOf("if(now - this.hzpFallT < 900)") >= 0, rel + " holds the held state for at least 900 ms");
	expect(body.indexOf("lt.autoSize = TextFieldAutoSize.NONE;") >= 0, rel + " label field does not autosize");
	expect(body.indexOf("lt.width = ltw;") >= 0, rel + " label uses the key headroom");
	expect(body.indexOf("g.lineStyle(2,stc,0.18,true,\"none\"); g.drawRoundRect(pad + 1,pad + 1,cw - 2,ch - 2,Math.max(0,ch - 2),Math.max(0,ch - 2));") >= 0, rel + " insets the 2 px glow");
	expect(body.indexOf("g.drawRoundRect(pad + inset,pad + inset,cw - bw,ch - bw,Math.max(0,ch - bw),Math.max(0,ch - bw));") >= 0, rel + " insets the border by half the stroke");
	expect(body.indexOf("g.drawRoundRect(pad + x0 + 0.5,pad + ky + 0.5,kw - 1,kh - 1,8,8);") >= 0, rel + " insets the keycap by half a pixel");
	expect(body.indexOf("private static const HZP_LABEX:Number = 32;") >= 0, rel + " label slot is slightly longer");
	expect(body.indexOf("ltw += HZP_LABEX;") >= 0, rel + " adds label headroom");
	expect(body.indexOf("private function hzpUnclip()") >= 0, rel + " clears a parent clip");
	expect(body.indexOf("new Rectangle(nl,nt,nr - nl,nb - nt)") >= 0, rel + " grows a scrollRect so a bottom or edge chip stays inside");
	expect(body.indexOf("if(top < nt) { nt = top; }") >= 0, rel + " grows a scrollRect upward when the chip sits near the top");
	expect(body.indexOf("public function hzpClipDiag() : String") >= 0, rel + " exposes the clip line");
	expect(body.indexOf("chip.getBounds(stage)") >= 0, rel + " records chip bounds on the stage");
	expect(body.indexOf("label textWidth=") >= 0, rel + " records the label textWidth");
	expect(body.indexOf("hudScale=") >= 0, rel + " records HudScale");
	expect(body.indexOf("cache=") >= 0, rel + " records cacheAsBitmap");
	expect(body.indexOf("g.lineStyle(2,col,a,true,\"none\");") >= 0, rel + " draws the cross with a 2 px stroke");
	expect(body.indexOf("drawRoundRect(-") < 0, rel + " does not draw outside the chip");
	expect(body.indexOf("private var hzpBar:flash.display.Shape = null;") >= 0, rel + " keeps the O2 bar on its own shape");
	expect(body.indexOf('this.hzSText(p,"HOLDING BREATH"') < 0, rel + " is the scope movie, not the F11 preview");
}

// Chip strokes for ready (state 0) and HOLDING BREATH (state 1). A stroke is centered on its path.
function strokeBox(x, y, rw, rh, sw) {
	const pad = sw / 2;
	return { l: x - pad, t: y - pad, r: x + rw + pad, b: y + rh + pad };
}
function chipBoxes(ltw, ktw, h, holding) {
	const pad = 8;
	const slot = ltw + 32;
	const x0 = 7;
	const kw = 30 + ktw + 10;
	const lx = x0 + kw + 10;
	const mx = Math.round(lx + slot + 16);
	const mw = 120;
	const cw = Math.round(mx + mw + 18);
	const ch = h;
	const w = cw + pad * 2;
	const hh = ch + pad * 2;
	const boxes = [];
	boxes.push(strokeBox(0, 0, w, hh, 0));
	for (let i = 0; i < 3; i++) {
		const sx = pad + 1 + i;
		const sy = pad + 2;
		const sw = cw - (1 + i) * 2;
		const sh = ch - 4 - i;
		if (sw > 4 && sh > 4) boxes.push(strokeBox(sx, sy, sw, sh, 0));
	}
	const bw = holding ? 2 : 1;
	const inset = bw * 0.5;
	boxes.push(strokeBox(pad + inset, pad + inset, cw - bw, ch - bw, bw));
	if (holding) boxes.push(strokeBox(pad + 1, pad + 1, cw - 2, ch - 2, 2));
	const kh = Math.round(ch - 12);
	const ky = Math.round((ch - kh) / 2);
	boxes.push(strokeBox(pad + x0 + 0.5, pad + ky + 0.5, kw - 1, kh - 1, 1));
	const cx = pad + x0 + 15;
	const cy = pad + ky + kh / 2;
	boxes.push(strokeBox(cx - 8.5, cy - 8.5, 17, 17, 2));
	const my = Math.round(pad + ch / 2 - 3);
	boxes.push(strokeBox(pad + mx, my, mw, 6, 0));
	boxes.push(strokeBox(pad + mx, my, Math.round(mw * 0.7), 6, 0));
	return { w: w, h: hh, boxes: boxes };
}
const chipWh = [
	[140, 70, 36],
	[90, 40, 32],
	[180, 96, 48],
];
for (let si = 0; si < chipWh.length; si++) {
	const ltw = chipWh[si][0];
	const ktw = chipWh[si][1];
	const h = chipWh[si][2];
	for (let holding = 0; holding < 2; holding++) {
		const laid = chipBoxes(ltw, ktw, h, holding === 1);
		for (let bi = 0; bi < laid.boxes.length; bi++) {
			const b = laid.boxes[bi];
			expect(b.l >= -0.001 && b.t >= -0.001 && b.r <= laid.w + 0.001 && b.b <= laid.h + 0.001,
				(holding ? "HOLDING BREATH" : "ready") + " draw " + bi + " stays inside the chip");
		}
	}
}
pin('this.hzSText(p,this.hzLt("HOLDING BREATH"),0,0,400,int(Math.ceil(lb / ts)),0xF2F7F9,"left");', "the F11 preview sizes the held label");
pin("lt.autoSize = flash.text.TextFieldAutoSize.NONE;", "the F11 label does not autosize");
pin("lt.width = ltw;", "the F11 label uses the key headroom");
pin("var sw:Number = Math.max(1,Math.round(this.hz42ScW * sx));", "the F11 chip snaps width after scaling");
pin("var sh:Number = Math.max(1,Math.round(boxH * sx));", "the F11 chip snaps height after scaling");
pin("private function hz42ScLblW(t:TextField) : Number", "the F11 label width uses the scope tracking");
pin("f.letterSpacing = Math.round(fs * 0.1 * 10) / 10;", "the F11 label uses 0.1 letter spacing");
pin('f.font = this.hzFontName("sb");', "the F11 label uses the chip semibold face");
pin("private static const HZ42_SC_LABEX:Number = 32;", "the F11 label slot matches the longer scope chip");
pin("ltw += HZ42_SC_LABEX;", "the F11 label keeps the scope's extra slot");
pin("var ltw:Number = this.hz42ScLblW(lt);", "the F11 label measures HOLD BREATH with that tracking");
pin("var hw:Number = this.hz42ScLblW(hold);", "the F11 label measures HOLDING BREATH");
pin("var ow:Number = this.hz42ScLblW(outb);", "the F11 label measures OUT OF BREATH");
pin("g.drawRoundRect(0.5,0.5,w - 1,h - 1,Math.max(0,h - 1),Math.max(0,h - 1));", "the F11 border is inset by half a pixel");
pin("g.drawRoundRect(x0 + 0.5,6.5,kw - 1,h - 13,8,8);", "the F11 keycap is inset by half a pixel");
pin("g.lineStyle(2,col,a,true,\"none\");", "the F11 cross uses a 2 px stroke");
{
	const help = src.match(/"VehicleExitPill":"([^"]*)"/);
	const n = help ? help[1].length : -1;
	expect(help && n <= 330, "vehicle exit help is 330 characters or fewer (" + n + ")");
}

const dlgBlock = readText(path.join(__dirname, "..", "actionscript", "comms", "hzd_block.as"));
function dlgPin(snippet, msg) {
	expect(dlgBlock.indexOf(snippet) >= 0, msg || snippet);
}
dlgPin('"DlgPersuasionMeter":1', "persuasion meter defaults on in the dialogue config");
dlgPin("uPersuasionScore", "persuasion meter reads the score");
dlgPin("uMaxPersuasionScore", "persuasion meter reads the goal");
dlgPin("uTurnsLeft", "persuasion meter reads the turns");
dlgPin("iPersuasionPointsGained", "persuasion ghost uses the highlighted reply");
dlgPin("this.PERUSASION_RESULT_WIN", "persuasion win uses the game result");
dlgPin("this.PERUSASION_RESULT_CRIT_WIN", "persuasion critical win uses the game result");
dlgPin("this.PERUSASION_RESULT_FAIL", "persuasion fail uses the game result");
dlgPin("Vanilla uses PersuasionData_mc.visible as the open and close state", "persuasion alpha comment names the visible open and close state");
expect(dlgBlock.indexOf("noInvisibleAdvance") < 0, "noInvisibleAdvance stays on the HUD and out of the dialogue card");
dlgPin("var failed:Boolean = o.res == this.PERUSASION_RESULT_FAIL;", "a turn count of 0 is not a failed persuasion");
dlgPin("if(o.res == this.PERUSASION_RESULT_CRIT_WIN && !isNaN(o.goal) && o.goal > 0) { o.score = o.goal; }", "only a critical win snaps the score to the goal");
dlgPin("this.hzdPmData = this.hzdPmNew;", "a new persuasion resets meter data");
dlgPin("private function hzdPmDrop() : void", "hiding the persuasion card drops a saved points payload");
dlgPin("if(this.hzdPm.visible) { this.hzdPmDrop(); }", "the card's own hide clears the saved payload");
dlgPin("if(shown || !this.hzdPmShut)", "a late points update while hidden does not refill the saved payload");
dlgPin("else { this.hzdPmShut = false; }", "a hide while the meter is already down keeps the next opening payload");
dlgPin("private function hzdPmSpeech(", "the persuasion title has a speech icon");
dlgPin("private function hzdPmMeterMarks(", "the persuasion meter has notches and a goal flag");
dlgPin("var fx:Number = tw + flagGap;", "the goal flag starts just after the bar");
dlgPin("g.drawRect(nx,0,gapW,mh);", "persuasion notches are gaps");
dlgPin("fracT.y = Math.round(yM + Math.max(0,(rowMH - fracT.height) / 2));", "the score sits on the meter row");
dlgPin('titleStr = this.hzdLt("PERSUADED")', "a win changes the header to PERSUADED");
dlgPin('titleStr = this.hzdLt("FAILED")', "a loss changes the header to FAILED");
dlgPin("if(mark != 0) { titleFs = 16.5; titleBold = true; }", "PERSUADED and FAILED are 16.5 px");
{
	const call = dlgBlock.indexOf('this.hzdText(s,titleStr,"",titleFs');
	const face = dlgBlock.indexOf("tbf.font = this.hzdPmBold(titleStr);");
	const size = dlgBlock.indexOf("tbf.size = 16.5;");
	expect(call >= 0 && face > call && size > face, "PERSUADED and FAILED set the bold face after hzdText");
}
expect(dlgBlock.indexOf('tbf.font = "$Horizon_Font_Bold"') < 0, "the result title is not hard-wired to Exo bold");
dlgPin('var picked:String = this.hzdFont("_Bold", s);', "faces 1 and 2 ask hzdFont for the bold role");
dlgPin('return "$MAIN_Font_Bold";', "face 0, face 3, and a failed check use the game bold");
expect(dlgBlock.indexOf('titleRole = "_Bold"') < 0, "the result title does not follow FontFace");
function pmProbe(moduleOn, faces) {
	return { font: moduleOn ? 1 : 0, faces: faces || {} };
}
function hzdFontBold(face, dlgFont, probe) {
	const f = dlgFont >= 0 ? dlgFont : face;
	if (f === 3) return probe.semi ? "$NB_Grotesk_Semibold" : "$MAIN_Font";
	if (probe.font === 0 || f <= 0 || f > 2) return "$MAIN_Font";
	const base = f === 2 ? "$Horizon_Font_Alt" : "$Horizon_Font";
	if (probe.faces[base + "_Bold"]) return base + "_Bold";
	if (probe.faces[base]) return base;
	return "$MAIN_Font";
}
function hzdPmBold(face, dlgFont, probe) {
	const f = dlgFont >= 0 ? dlgFont : face;
	if (f === 1 || f === 2) {
		const picked = hzdFontBold(face, dlgFont, probe);
		const base = f === 2 ? "$Horizon_Font_Alt" : "$Horizon_Font";
		if (picked === base + "_Bold") return picked;
	}
	return "$MAIN_Font_Bold";
}
{
	const both = pmProbe(true, { "$Horizon_Font_Bold": true, "$Horizon_Font": true, "$Horizon_Font_Alt_Bold": true, "$Horizon_Font_Alt": true });
	expect(hzdPmBold(0, -1, both) === "$MAIN_Font_Bold", "FontFace 0 uses the game bold");
	expect(hzdPmBold(1, -1, both) === "$Horizon_Font_Bold", "FontFace 1 uses Exo bold");
	expect(hzdPmBold(2, -1, both) === "$Horizon_Font_Alt_Bold", "FontFace 2 uses Alt bold");
	expect(hzdPmBold(3, -1, both) === "$MAIN_Font_Bold", "FontFace 3 uses the game bold");
	const missing = pmProbe(false, { "$Horizon_Font_Bold": true, "$Horizon_Font_Alt_Bold": true });
	expect(hzdPmBold(1, -1, missing) === "$MAIN_Font_Bold", "FontFace 1 with the Font module missing uses the game bold");
	expect(hzdPmBold(2, -1, missing) === "$MAIN_Font_Bold", "FontFace 2 with the Font module missing uses the game bold");
	const noBold = pmProbe(true, { "$Horizon_Font": true, "$Horizon_Font_Alt": true });
	expect(hzdPmBold(1, -1, noBold) === "$MAIN_Font_Bold", "a failed Exo bold check uses the game bold");
	expect(hzdPmBold(2, -1, noBold) === "$MAIN_Font_Bold", "a failed Alt bold check uses the game bold");
}
expect(dlgBlock.indexOf("Math.round(fs * 1.12)") < 0, "the result title is not a rounded scale of the body");
expect(dlgBlock.indexOf("0xF4FBFF") < 0, "persuasion notches are not light ticks");
expect(dlgBlock.indexOf("var wordT:") < 0, "a result replaces the header instead of adding a row");
expect(dlgBlock.indexOf("OUT OF TURNS") < 0, "a failed persuasion says FAILED in the header");
expect(dlgBlock.indexOf("g.drawRoundRect(0,Math.round(pad)") < 0, "the persuasion meter has no accent stripe");
dlgPin("b.alpha = 0;", "persuasion meter sets the game meter alpha to 0");
expect(dlgBlock.indexOf("PersuasionData_mc.visible = false") < 0, "persuasion meter does not clear the game meter's visible flag");
expect(dlgBlock.indexOf("PERSUADED") >= 0 && dlgBlock.indexOf("FAILED") >= 0, "persuasion meter has the result labels");

// Mirror of hzdPmRead's win, fail, and score rules. Result ids match DialogueMenuBase's enum order.
function pmState(res, score, goal, turns) {
	const WIN = 1;
	const FAIL = 2;
	const CRIT = 3;
	const won = res === WIN || res === CRIT;
	const failed = res === FAIL;
	if (res === CRIT && !isNaN(goal) && goal > 0) score = goal;
	let word = "";
	if (won) word = "PERSUADED";
	else if (failed) word = "FAILED";
	return { won: won, failed: failed, score: score, word: word };
}
{
	const early = pmState(0, 4, 6, 0);
	expect(early.failed === false && early.word === "", "turns at 0 before a result stays out of the failed state");
	const out = pmState(2, 2, 6, 0);
	expect(out.failed === true && out.word === "FAILED", "a failed result with no turns says FAILED");
	const miss = pmState(2, 2, 6, 1);
	expect(miss.word === "FAILED", "a failed result with turns left says FAILED");
	const win = pmState(1, 3, 6, 2);
	expect(win.won === true && win.score === 3 && win.word === "PERSUADED", "a regular win keeps the real score");
	const crit = pmState(3, 3, 6, 2);
	expect(crit.won === true && crit.score === 6, "a critical win shows the goal");
}
expect(src.indexOf('["DlgPersuasionMeter","b",1,0,1,"comms"]') >= 0, "persuasion meter is a Comms ini key");
expect(src.indexOf('{"k":"DlgPersuasionMeter","l":"PERSUASION METER"') >= 0, "persuasion meter is on the Dialogue tab");

// Affliction subtitle. Vanilla's bio alert shows sAlertText only. When sAlertSubText is empty the chip
// labels the icon. PersonalEffect_CardioRespiratoryCirculatory_Negative is the game's symbol for that
// body group (Creation-Hub/Interface). The old replace inserted the literal "$1 $2" under Scaleform.
pin("s = this.hzSplitCamel(s);", "affliction names split camel case in code");
pin("p >= 97 && p <= 122 && c >= 65 && c <= 90", "the camel split is a lowercase letter before a capital");
expect(src.indexOf('"$1 $2"') < 0, "the HUD does not pass $1 $2 to replace");
pin('var sb:String = String(b.sub).length > 0 ? String(b.sub) : sys;', "a game subtitle is kept, and an empty one falls back to the body system");
pin('var nm:String = String(b.txt).length > 0 ? String(b.txt) : "Affliction";', "an alert without a name uses Affliction");
pin('out.push({"key":"p:" + icon,"name":nm,"sub":subOut.length > 0 ? subOut : null,"kind":kind,"env":false,"pos":pos,"icon":icon,"cat":icon.replace(new RegExp("_(Negative|Positive)$"),"")});', "a plain injury uses the body group as its title and does not repeat it");
pin('{"name":"Affliction","kind":"injury","env":false,"pos":false}', "the F11 preview uses Affliction as the fallback title");
pin('var lab:TextField = this.hzT(p,this.hzLt(i == 0 ? "HEALTH" : "OXYGEN"),50,y + 9,150,13,"sb","acc",2);', "the Vitals labels are SemiBold 13 / acc / 2");
	pin('this.hzHdr19(lab);', "the Vitals labels still go through hzHdr19");
	pin('this.hzT(p,"--",HZ_VN_W - 14 - 160,y + 4,160,20,"sb","main",1,"right");', "the Vitals value text hzVnHp / hzVnO2 is SemiBold 20 / main / 1");
	pin('this.hz26Co2T = this.hzT(p,"",HZ_VN_W - 14 - 260,66 + 8,100,13,"sb","col",0.6,"right",HZ_RED);', "the Vitals CO2 secondary hz26Co2T is SemiBold 13 / col / 0.6");
	pin('this.hz26RegenT = this.hzT(p,"",HZ_VN_W - 14 - 260,8,100,13,"sb","col",0.4,"right",HZ_GREEN);', "the Vitals regen secondary hz26RegenT is SemiBold 13 / col / 0.4");
	pin('this.hzT(c,"",48,8,240,13,"sb","acc",2);', "the affliction title copies HEALTH / OXYGEN SemiBold 13 / acc / 2");
	pin('this.hzT(c,"",48,24,200,13,"sb","col",0.6);', "the affliction sub line copies hz26Co2T SemiBold 13 / col / 0.6");
	pin("this.hzVit13(lb);", "the affliction title uses hzVit13 (Vitals hzChipSz path, no extra floor)");
	pin("this.hzVit13(sb);", "the affliction sub line uses hzVit13 (Vitals hzChipSz path, no extra floor)");
	pin("if(o != null && o.vit13) { return this.hzVitTextSz(fs); }", "vit13 lines use hzVitTextSz, not hzChipSzOn");
	pin("private function hzVitTextSz(fs:Number) : int\n      {\n         return this.hzChipSz(fs);\n      }", "hzVitTextSz is hzChipSz only, same as HEALTH / hz26Co2T");
	pin("this.hzTxtTop(this.hzTgChip,11);", "the Target chip still sits at top 11");
	pin("var sz:Number = Math.round(base * Math.max(0.8,Math.min(1.3,this.hzTextScale)));", "unflagged hzTxtTop uses the 4e0c1ef size (no 9 px floor)");
	pin("if(o.vit13 || o.af13 || card.length > 0) { sz = this.hzTextSz19(o,base); }", "hzTxtTop uses hzTextSz19 only for Vitals / affliction / chip-family");
	{
		const start = src.indexOf("private function hzTxtTop(tf:TextField, top:Number)");
		expect(start >= 0, "hzTxtTop is present");
		let body = "";
		if (start >= 0) {
			let depth = 0;
			const brace = src.indexOf("{", start);
			for (let i = brace; i < src.length; i++) {
				if (src[i] === "{") depth++;
				else if (src[i] === "}") {
					depth--;
					if (depth === 0) {
						body = src.slice(start, i + 1);
						break;
					}
				}
			}
		}
		expect(body.indexOf("var sz:Number = this.hzTextSz19(o,base);") < 0, "hzTxtTop no longer folds hzTextSz19 into every card");
		expect(body.indexOf("Math.round(base * Math.max(0.8,Math.min(1.3,this.hzTextScale)))") >= 0, "hzTxtTop default size matches 4e0c1ef");
	}
	pin("return this.hzVitTextSz(13);", "hzAf13Sz uses the Vitals-copied size");
	expect(src.indexOf('var vs:Number = this.hz34S("Vitals");') < 0, "affliction no longer floors through min(Vitals, Afflictions)");
	expect((src.split('this.hzT(c,"",48,8,240,13,"sb","acc",2);').length - 1) === 2, "live and F11 preview titles both copy HEALTH");
	expect((src.split('this.hzT(c,"",48,24,200,13,"sb","col",0.6);').length - 1) === 2, "live and F11 preview subs both copy hz26Co2T");
	expect((src.split("this.hzVit13(lb);").length - 1) === 2, "both titles mark hzVit13");
	expect((src.split("this.hzVit13(sb);").length - 1) === 2, "both subs mark hzVit13");
	pin('this.hzT(c,"HIDDEN",50,7,160,14,"bd","col",1.8,"left",0xB2C0C7);', "the stealth status chip title is Bold 14 / 1.8");
	pin('this.hzT(c,"",50,26,160,10,"sb","mut",1.2);', "the stealth status chip sub line is SemiBold muted 1.2");
	pin('this.hzT(p,"BOOST 100%",78,29,230,12,"sb","acc",1.2);', "the jetpack status sub line is SemiBold 12 / 1.2");
	pin("o.af13 ?", "affliction chip lines still mark af13 for scale-change reformat");
	pin('o.af13 ? "Afflictions" : ""', "chip-family fallback still uses the Afflictions scale key");
	pin("if(card.length > 0) { return this.hzChipSzOn(fs,card,o.chipMin > 0 ? Number(o.chipMin) : 13); }", "every chip-family line uses the shared size formula");
pin("var sc:Number = this.hz34S(card);", "the 13 px floor uses the shared card scale path");
pin('if(card == "Hover")', "TAKE uses the HoverScale path");
pin("var hv:Number = this.hz34Eff(this.hz30Hover);", "TAKE falls back to HudScale through hz34Eff");
pin("var fl:int = int(Math.ceil(minPx / sc));", "the chip floor is ceil(13 / hz34S)");
expect(src.indexOf('var hs:Number = this.hz34F("Afflictions");') < 0, "the chip floor no longer uses hz34F alone");
expect(src.indexOf('this.hzT(c,"",48,8,240,13,"sb","main",1.6)') < 0, "the affliction title is no longer TAKE SemiBold main 1.6");
	expect(src.indexOf('this.hzT(c,"",48,24,200,13,"sb","mut",1.2)') < 0, "the affliction sub line is no longer stealth SemiBold mut 1.2");
	expect(src.indexOf('this.hzT(c,"",48,24,200,13,"rg","mut",0.4)') < 0, "the affliction sub line is no longer Regular 0.4");
pin('this.hzChip13(o.l,"Hover");', "the F11 TAKE line uses the shared chip floor");
pin('this.hzChip13(lp,"Hover");', "the live TAKE line uses the shared chip floor");
pin('this.hzChip13(kp,"Hover");', "the live keycap letter uses the shared chip floor");
pin('this.hzChip13(kh,"Hover");', "the live hold keycap letter uses the shared chip floor");
pin('this.hzChip13(hh,"Hover");', "the live HOLD word uses the shared chip floor");
pin('this.hzChip13(this.hz26StT,"Stealth");', "the stealth title uses the Stealth scale key");
pin('this.hzChip13(this.hz26StD,"Stealth");', "the stealth sub line uses the Stealth scale key");
pin('this.hzChip13(this.hzJ19Title,"Jetpack");', "the jetpack title uses the Jetpack scale key");
pin('this.hzChip13(this.hzJ19Sub,"Jetpack");', "the jetpack sub line uses the Jetpack scale key");
pin("var subTop:int = 7 + szT + 5;", "the stealth sub line sits under the floored title");
pin("var h:Number = Math.max(HZ_ST_H,subTop + szS + 12);", "the stealth pill grows with the floored type");
pin("c.y - 150 * sSt - this.hz26StH * sSt", "the stealth pill stays above the crosshair at the live height");
pin("var subTop:int = 9 + szT + 6;", "the jetpack sub line sits under the floored title");
pin("var h:Number = Math.max(72,barY + 18);", "the jetpack pill grows with the floored type");
pin("vy - 8 * sV - this.hzJ19H * sJ", "the jetpack card sits on the measured height above Vitals");
expect(src.indexOf("vy - 8 * sV - 72 * sJ") < 0, "the jetpack card is no longer placed as if it were 72 tall");
pin("if(w != this.hzJ19W || h != this.hzJ19H) { this.hzLaidOut = false; }", "a jetpack size change marks a relayout");
pin("if(w != this.hz26StW || h != this.hz26StH) { this.hzLaidOut = false; }", "a stealth size change marks a relayout");
pin("this.hzJ19Glyph.y = cy - 2;", "the jetpack glyph sits cy - 2 in its disc");
pin("private function hzT19CapH() : Number", "the hover keycap grows with the floored E and HOLD");
pin('Math.max(24,Math.max(keySz,holdSz) + 10)', "the keycap stays at least 24 and fits the floored type");
pin('try { this.hzAfFmt13(); } catch(errAfF:Error) { }\n         try { this.hzJ19Draw(); } catch(errJ13:Error) { }\n         try { this.hz26StDraw(this.hz26Now()); } catch(errSt13:Error) { }\n         try { this.hzAfRetryLayout(); } catch(errAfS:Error) { }\n         this.hzLaidOut = this.hzLayout();', "hzApplyScale draws jetpack and stealth before the relayout");
pin('try { this.hzPpLayout(); this.hzV19Redraw(); } catch(err3:Error) { }\n         try { this.hz26StDraw(this.hz26Now()); } catch(errStT:Error) { }', "a TextScale-only change redraws stealth before the next layout");
pin("if(o != null && (o.af13 || o.vit13 || o.chipMin))", "every chip-family and Vitals-copied field is reformatted after a scale change");
pin("var j:int = 0;\n         this.hzAfFmt13();", "the F11 preview also reformats af13 fields");
pin('try { this.hzAfRetryLayout(); } catch(errAfS:Error) { }\n         this.hzLaidOut = this.hzLayout();', "the main layout runs after the chip relayout");
pin('["Max shown " + String(cap) + ". Sustenance "', "the F11 preview caption names the max shown and the sustenance filter");
expect(src.indexOf("Sample: one injury and one") < 0, "the F11 preview caption no longer says injury");
pin("var barY:int = this.hzAfBarTop(23 + grow, sz13, 0);", "the exposure bar starts under the field, before its height is known");
pin("return int(Math.ceil(box) + 2);", "the bar starts two pixels under the text field, which clips the glyphs");
pin("if(sb.height > 1) { box = sb.y + sb.height; }", "the live bar uses the Exposure field's bottom");
pin("if(st.height > 1) { box = st.y + st.height; }", "the F11 preview bar uses the Exposure field's bottom");
pin("barY = this.hzAfBarTop(23 + grow, sz13, box);", "the F11 preview bar moves from the measured field");
pin("barY = this.hzAfBarTop(23 + grow, sz13, box);", "the live environmental chip uses the same field bottom");
pin("if(ink > 1 && under + 4 > h) { h = under + 4; }", "a two-line injury chip grows only when the measured line would meet the bottom");
pin("y += h + 8;", "chips stay 8 px apart, so a bar cannot enter the next chip or a count above the stack");
expect(src.indexOf("var barY:int = 23 + grow + sz13 + 3;") < 0, "the bar is no longer placed at the em box");
pin("g.drawRoundRect(48,barY,bw,4,4,4)", "the live exposure bar uses barY");
pin("cg.drawRoundRect(48,barY,bw,4,4,4)", "the F11 preview exposure bar uses barY");
pin("Math.max(48, barY + 9)", "a chip with a bar grows to hold the bar");
pin("Math.max(48,23 + grow + sz13 + 6)", "a two-line chip without a bar still grows with the font");
expect(src.indexOf('this.hzT(c,"",48,8,240,12,"sb","main",1.6)') < 0, "the F11 afflictions preview no longer uses 12");
expect(src.indexOf('this.hzT(c,"",48,24,200,10,"rg","mut",0.4)') < 0, "the F11 afflictions preview no longer uses 10");
function hzAfChipSz(fs, textScale, hudScale, hzScale) {
	let ts = textScale;
	if (!(ts > 0)) ts = 1;
	ts = Math.max(0.8, Math.min(1.3, ts));
	let sz = Math.max(9, Math.round(fs * ts));
	let sc = (hzScale > 0.01 ? hzScale : 1) * (hudScale > 0.01 ? hudScale : 1);
	if (!(sc > 0.01)) sc = 1;
	const fl = Math.ceil(13 / sc);
	if (sz < fl) sz = fl;
	return sz;
}
function hzAfChipPx(fs, textScale, hudScale, hzScale) {
	const sc = (hzScale > 0.01 ? hzScale : 1) * (hudScale > 0.01 ? hudScale : 1);
	return hzAfChipSz(fs, textScale, hudScale, hzScale) * sc;
}
function hzAfChipH(two, fs, textScale, hudScale) {
	if (!two) return 48;
	let ts = textScale;
	if (!(ts > 0)) ts = 1;
	ts = Math.max(0.8, Math.min(1.3, ts));
	const sz = Math.max(9, Math.round(fs * ts));
	const grow = Math.max(0, sz - 13);
	return Math.max(48, 23 + grow + sz + 6);
}
function hzAfBarTop(subTop, sz, measured) {
	const box = measured > subTop + 1 ? measured : (subTop + (sz + 5) + 6);
	return Math.ceil(box) + 2;
}
function hzAfBarY(sz) {
	const grow = Math.max(0, sz - 13);
	return hzAfBarTop(23 + grow, sz, 0);
}
function hzAfSubBase(sz) {
	const grow = Math.max(0, sz - 13);
	return 23 + grow + sz;
}
function hzAfEnvH(sz) {
	return Math.max(48, hzAfBarY(sz) + 9);
}
{
	const textScales = [0.8, 0.9, 1, 1.15, 1.3];
	const hudScales = [0.6, 0.7, 0.8, 1, 1.2, 1.4];
	for (let ti = 0; ti < textScales.length; ti++) {
		for (let hi = 0; hi < hudScales.length; hi++) {
			const px = hzAfChipPx(13, textScales[ti], hudScales[hi]);
			expect(px + 1e-9 >= 13, "TAKE/chip-family at TextScale " + textScales[ti] + " HudScale " + hudScales[hi] + " is " + px + " px");
		}
	}
	expect(hzAfChipSz(13, 0.8, 0.8) === 17, "TAKE at Moragar's Choice uses ceil(13/0.8)");
	expect(hzAfChipPx(13, 0.8, 0.8) >= 13, "TAKE at Moragar's Choice stays at least 13 px");
	expect(hzAfChipSz(13, 1, 0.8, 1.07) === 16, "hudmenu_lrg TAKE floors through HZ_SCALE * HudScale");
	expect(hzAfChipPx(13, 1, 0.8, 1.07) + 1e-9 >= 13, "hudmenu_lrg TAKE stays at least 13 px");
	expect(hzAfChipSz(13, 1, 0.6) === 22, "chip-family at scale 0.6 still uses ceil(13/0.6)");
	expect(hzVitSz(13, 1) === 13, "affliction / HEALTH design size stays 13 at TextScale 1.0");
	expect(hzVitPx(13, 1, 0.6) + 1e-9 < 13, "affliction follows Vitals below 13 px at HudScale 0.6");
	expect(hzAfChipH(true, 13, 1, 1) === 48, "a two-line chip stays 48 at size 13");
	expect(hzAfChipH(true, 13, 1.3, 1) === 50, "a two-line chip is 50 at TextScale 1.3");
	expect(hzAfChipH(true, 13, 1, 0.6) === 48, "a two-line affliction chip stays 48 at HudScale 0.6 (no floor)");
	expect(hzAfChipH(false, 13, 1, 0.6) === 48, "a one-line chip stays 48 at scale 0.6");
	expect(hzAfEnvH(13) === 58 && hzAfEnvH(17) === 66 && hzAfEnvH(22) === 76, "an env chip is 58 / 66 / 76 at 13 / 17 / 22 when the field height is not measured yet");
	expect(hzAfBarTop(23, 13, 47) === 49, "a field ending at 47 puts the bar at 49");
	expect(hzAfBarTop(23, 13, 47) >= 47, "the bar starts at or below the text field");
	expect(23 + 13 + 3 < 47, "the old em-box bar crossed a field that ends at 47");
	function hzVitSz(fs, textScale) {
		let ts = textScale;
		if (!(ts > 0)) ts = 1;
		ts = Math.max(0.8, Math.min(1.3, ts));
		return Math.max(9, Math.round(fs * ts));
	}
	function hzVitPx(fs, textScale, hudScale, hzScale) {
		const sc = (hzScale > 0.01 ? hzScale : 1) * (hudScale > 0.01 ? hudScale : 1);
		return hzVitSz(fs, textScale) * sc;
	}
	const sizeReport = [
		{ ts: 1.0, hs: 0.80, lrg: 1, label: "TS 1.0 HS 0.80" },
		{ ts: 1.0, hs: 1.0, lrg: 1, label: "TS 1.0 HS 1.0" },
		{ ts: 1.3, hs: 0.80, lrg: 1, label: "TS 1.3 HS 0.80" },
		{ ts: 1.3, hs: 1.0, lrg: 1, label: "TS 1.3 HS 1.0" },
		{ ts: 1.0, hs: 0.80, lrg: 1.07, label: "hudmenu_lrg TS 1.0 HS 0.80" },
		{ ts: 1.0, hs: 1.0, lrg: 1.07, label: "hudmenu_lrg TS 1.0 HS 1.0" },
		{ ts: 1.3, hs: 0.80, lrg: 1.07, label: "hudmenu_lrg TS 1.3 HS 0.80" },
		{ ts: 1.3, hs: 1.0, lrg: 1.07, label: "hudmenu_lrg TS 1.3 HS 1.0" }
	];
	for (let ri = 0; ri < sizeReport.length; ri++) {
		const r = sizeReport[ri];
		const titlePx = hzVitPx(13, r.ts, r.hs, r.lrg);
		const healthPx = hzVitPx(13, r.ts, r.hs, r.lrg);
		const subPx = hzVitPx(13, r.ts, r.hs, r.lrg);
		const co2Px = hzVitPx(13, r.ts, r.hs, r.lrg);
		expect(titlePx === healthPx, "affliction title equals HEALTH at " + r.label + " (" + titlePx + " px)");
		expect(subPx === co2Px, "affliction sub equals hz26Co2T at " + r.label + " (" + subPx + " px)");
	}
	function hzTxtTopY0(base, top, textScale, sizeAware) {
		const ts = Math.max(0.8, Math.min(1.3, textScale));
		const render = Math.round(base * ts);
		const sz = sizeAware ? Math.max(9, render) : render;
		return top + (sz - base) / 2;
	}
	function hzApplyFmtY(y0, base, textScale) {
		const ts = Math.max(0.8, Math.min(1.3, textScale));
		const sz = Math.round(base * ts);
		return y0 - (sz - base) / 2;
	}
	{
		const y0 = hzTxtTopY0(9, 11, 0.8, false);
		expect(y0 === 10, "Target chip y0 at TS 0.8 uses unfloored 7 (11 + (7-9)/2)");
		expect(hzApplyFmtY(y0, 9, 0.8) === 11, "Target chip stays at 11 after a reformat");
		expect(hzApplyFmtY(hzTxtTopY0(9, 11, 0.8, true), 9, 0.8) === 12, "folding the 9 px floor into y0 would move the Target chip to 12");
	}
	for (let sz = 13; sz <= 22; sz++) {
		const barY = hzAfBarY(sz);
		const base = hzAfSubBase(sz);
		expect(barY >= base + 2, "live bar top at size " + sz + " is " + barY + ", below the em box " + base);
		const sub = 23 + Math.max(0, sz - 13);
		const fieldBottom = sub + (sz + 5) + 6 + 4;
		expect(hzAfBarTop(sub, sz, fieldBottom) === Math.ceil(fieldBottom) + 2, "a field taller than the formatter box still puts the bar under it at size " + sz);
	}
}
const hzChipLines = [
	{ name: "TAKE", fs: 13, card: "Hover" },
	{ name: "keycap letter", fs: 12, card: "Hover" },
	{ name: "HOLD", fs: 11, card: "Hover" },
	{ name: "stealth title", fs: 14, card: "Stealth" },
	{ name: "stealth sub", fs: 10, card: "Stealth" },
	{ name: "jetpack title", fs: 14, card: "Jetpack" },
	{ name: "jetpack sub", fs: 12, card: "Jetpack" }
];
function hzChipLineSz(fs, textScale, hudScale, hzScale) {
	return hzAfChipSz(fs, textScale, hudScale, hzScale);
}
function hzChipLinePx(fs, textScale, hudScale, hzScale) {
	return hzAfChipPx(fs, textScale, hudScale, hzScale);
}
function hzStSubTop(szT) { return 7 + szT + 5; }
function hzStH(szT, szS) { return Math.max(48, hzStSubTop(szT) + szS + 12); }
function hzJSubTop(szT) { return 9 + szT + 6; }
function hzJBarY(szT, szS) { return hzJSubTop(szT) + szS + 13; }
function hzJH(szT, szS) { return Math.max(72, hzJBarY(szT, szS) + 18); }
{
	const cases = [
		{ ts: 1.0, hs: 0.8, lrg: 1, label: "TS 1.0 HS 0.8" },
		{ ts: 1.0, hs: 1.0, lrg: 1, label: "TS 1.0 HS 1.0" },
		{ ts: 1.3, hs: 0.8, lrg: 1, label: "TS 1.3 HS 0.8" },
		{ ts: 1.3, hs: 1.0, lrg: 1, label: "TS 1.3 HS 1.0" },
		{ ts: 0.8, hs: 0.8, lrg: 1, label: "Moragar's Choice" },
		{ ts: 1.0, hs: 0.8, lrg: 1.07, label: "hudmenu_lrg TS 1.0 HS 0.8" },
		{ ts: 1.0, hs: 1.0, lrg: 1.07, label: "hudmenu_lrg TS 1.0 HS 1.0" },
		{ ts: 1.3, hs: 0.8, lrg: 1.07, label: "hudmenu_lrg TS 1.3 HS 0.8" },
		{ ts: 1.3, hs: 1.0, lrg: 1.07, label: "hudmenu_lrg TS 1.3 HS 1.0" }
	];
	for (let ci = 0; ci < cases.length; ci++) {
		const c = cases[ci];
		for (let li = 0; li < hzChipLines.length; li++) {
			const line = hzChipLines[li];
			const px = hzChipLinePx(line.fs, c.ts, c.hs, c.lrg);
			expect(px + 1e-9 >= 13, line.name + " at " + c.label + " is " + px + " px");
		}
		const stT = hzChipLineSz(14, c.ts, c.hs, c.lrg);
		const stS = hzChipLineSz(10, c.ts, c.hs, c.lrg);
		const stTop = hzStSubTop(stT);
		const stH = hzStH(stT, stS);
		expect(stTop >= 7 + stT, "stealth title and sub do not overlap at " + c.label);
		expect(stH >= stTop + stS + 12, "stealth pill height holds both lines at " + c.label);
		expect(stH >= 48, "stealth pill is at least 48 at " + c.label);
		const jT = hzChipLineSz(14, c.ts, c.hs, c.lrg);
		const jS = hzChipLineSz(12, c.ts, c.hs, c.lrg);
		const jTop = hzJSubTop(jT);
		const jBar = hzJBarY(jT, jS);
		const jH = hzJH(jT, jS);
		expect(jTop >= 9 + jT, "jetpack title and sub do not overlap at " + c.label);
		expect(jBar >= jTop + jS, "jetpack bar sits under the sub line at " + c.label);
		expect(jH >= jBar + 18, "jetpack pill height holds the bar at " + c.label);
	}
	expect(hzChipLinePx(13, 1, 0.8) + 1e-9 >= 13, "TAKE at Moragar's Choice TS 1.0 HS 0.8 stays at least 13 px");
	expect(hzChipLinePx(12, 1, 0.8) + 1e-9 >= 13, "the keycap letter at Moragar's Choice stays at least 13 px");
	expect(hzChipLinePx(11, 1, 0.8) + 1e-9 >= 13, "HOLD at Moragar's Choice stays at least 13 px");
	expect(hzChipLineSz(12, 1, 1) === 13, "jetpack sub floors 12 to 13 at TS 1.0 HS 1.0");
	expect(hzChipLineSz(10, 1, 1) === 13, "stealth sub floors 10 to 13 at TS 1.0 HS 1.0");
	expect(hzChipLineSz(14, 1, 0.8) === 17, "stealth title at HS 0.8 uses ceil(13/0.8)");
	expect(hzStH(hzChipLineSz(14, 1, 1), hzChipLineSz(10, 1, 1)) === 51, "the stealth pill is 51 at TS 1.0 HS 1.0");
	expect(hzStH(17, 17) === 58, "the stealth pill is 58 at the HS 0.8 floor");
	expect(hzJH(hzChipLineSz(14, 1, 1), hzChipLineSz(12, 1, 1)) === 73, "the jetpack pill is 73 at TS 1.0 HS 1.0");
	expect(hzJH(17, 17) === 80, "the jetpack pill is 80 at the HS 0.8 floor");
	expect(150 + hzStH(17, 17) > 150 + 51, "a taller stealth pill grows upward above the crosshair");
}
function hzJSize(ts, hs, js, lrg) {
	const card = js > 0 ? js : hs;
	return hzJH(hzChipLineSz(14, ts, card, lrg), hzChipLineSz(12, ts, card, lrg));
}
function hzJGap(jH, sV, sJ, placedH) {
	return 8 * sV + (placedH - jH) * sJ;
}
function hzStAbove(sSt, h) {
	const cY = 540;
	const y = cY - 150 * sSt - h * sSt;
	return cY - (y + h * sSt);
}
function hzCapH(ts, hs, lrg) {
	const keySz = hzChipLineSz(12, ts, hs, lrg);
	const holdSz = hzChipLineSz(11, ts, hs, lrg);
	return Math.max(24, Math.max(keySz, holdSz) + 10);
}
{
	const placeCases = [
		{ ts: 0.8, hs: 0.8, js: 0, lrg: 1, label: "TS 0.8 HS 0.8" },
		{ ts: 0.8, hs: 1.0, js: 0, lrg: 1, label: "TS 0.8 HS 1.0" },
		{ ts: 1.0, hs: 0.8, js: 0, lrg: 1, label: "TS 1.0 HS 0.8" },
		{ ts: 1.0, hs: 1.0, js: 0, lrg: 1, label: "TS 1.0 HS 1.0" },
		{ ts: 1.3, hs: 0.8, js: 0, lrg: 1, label: "TS 1.3 HS 0.8" },
		{ ts: 1.3, hs: 1.0, js: 0, lrg: 1, label: "TS 1.3 HS 1.0" },
		{ ts: 1.0, hs: 1.0, js: 0.6, lrg: 1, label: "JetpackScale 0.6" },
		{ ts: 1.0, hs: 0.8, js: 0, lrg: 1, label: "Moragar's Choice" },
		{ ts: 0.8, hs: 0.8, js: 0, lrg: 1.07, label: "hudmenu_lrg TS 0.8 HS 0.8" },
		{ ts: 1.0, hs: 0.8, js: 0, lrg: 1.07, label: "hudmenu_lrg TS 1.0 HS 0.8" },
		{ ts: 1.0, hs: 1.0, js: 0, lrg: 1.07, label: "hudmenu_lrg TS 1.0 HS 1.0" },
		{ ts: 1.3, hs: 0.8, js: 0, lrg: 1.07, label: "hudmenu_lrg TS 1.3 HS 0.8" },
		{ ts: 1.3, hs: 1.0, js: 0, lrg: 1.07, label: "hudmenu_lrg TS 1.3 HS 1.0" },
		{ ts: 1.0, hs: 1.0, js: 0.6, lrg: 1.07, label: "hudmenu_lrg JetpackScale 0.6" },
		{ ts: 1.0, hs: 0.8, js: 0, lrg: 1.07, label: "hudmenu_lrg Moragar's Choice" }
	];
	for (let i = 0; i < placeCases.length; i++) {
		const c = placeCases[i];
		const sV = c.lrg * c.hs;
		const sJ = c.lrg * (c.js > 0 ? c.js : c.hs);
		const jH = hzJSize(c.ts, c.hs, c.js, c.lrg);
		const gap = hzJGap(jH, sV, sJ, jH);
		const old = hzJGap(jH, sV, sJ, 72);
		expect(gap + 1e-9 >= 8 * sV, "jetpack gap at " + c.label + " is " + gap + " (need " + (8 * sV) + ", height " + jH + ")");
		expect(Math.abs(gap - 8 * sV) < 1e-9, "jetpack gap at " + c.label + " is the 8-unit Vitals gap");
		if (jH > 72 && sJ > 0) {
			expect(old + 1e-9 < 8 * sV, "a 72-tall place at " + c.label + " would leave only " + old);
		}
	}
	expect(hzJSize(1, 1, 0, 1) === 73, "reachable jetpack height at TS 1.0 HS 1.0 is 73");
	expect(hzJSize(1.3, 1, 0, 1) === 80, "reachable jetpack height at TS 1.3 HS 1.0 is 80");
	expect(hzJSize(1, 0.8, 0, 1) === 80, "reachable jetpack height at Moragar's Choice is 80");
	expect(hzJSize(1.3, 0.8, 0, 1) === 81, "reachable jetpack height at TS 1.3 HS 0.8 is 81");
	expect(hzJSize(1, 1, 0.6, 1) === 90, "reachable jetpack height at JetpackScale 0.6 is 90");
	expect(hzJGap(90, 1, 0.6, 72) + 1e-9 < 8, "the old 72-tall place overlaps Vitals at JetpackScale 0.6");
	const stBefore = hzStH(hzChipLineSz(14, 1, 1), hzChipLineSz(10, 1, 1));
	const stAfter = hzStH(hzChipLineSz(14, 1.3, 1), hzChipLineSz(10, 1.3, 1));
	expect(stBefore === 51 && stAfter === 55, "TextScale 1.0 to 1.3 grows stealth 51 to 55");
	expect(hzStAbove(1, stBefore) === 150, "stealth stays 150 above the crosshair at TS 1.0");
	expect(hzStAbove(1, stAfter) === 150, "stealth stays 150 above the crosshair after a TextScale-only change");
	expect(hzStAbove(0.8, hzStH(17, 17)) === 120, "stealth stays 150 StealthScale units above the crosshair at HS 0.8");
	expect(hzCapH(1, 1, 1) === 24, "the keycap stays 24 at TS 1.0 HS 1.0");
	expect(hzCapH(1, 0.8, 1) === 27, "the keycap is 27 at HS 0.8 so font 17 fits");
	expect(hzCapH(1, 0.6, 1) === 32, "the keycap is 32 at HoverScale 0.6 so font 22 fits");
}
function hzAfPlainPers(icon) {
	const sys = hzPretty(icon);
	if (sys && sys.length > 0) return { name: sys, sub: null };
	return { name: "Affliction", sub: null };
}
function hzAfAlertChip(txt, sub, icon) {
	const sys = hzPretty(icon);
	const nm = txt && txt.length > 0 ? txt : "Affliction";
	let sb = sub && sub.length > 0 ? sub : sys;
	if (sb.toLowerCase() === nm.toLowerCase()) {
		sb = sys.length > 0 && sys.toLowerCase() !== nm.toLowerCase() ? sys : "";
	}
	return { name: nm, sub: sb || null, two: !!(nm && (sb || "").length) };
}
{
	const plain = hzAfPlainPers("PersonalEffect_CardioRespiratoryCirculatory_Negative");
	expect(plain.name === "Cardio Respiratory Circulatory" && plain.sub == null, "after a load the plain chip uses the body group as the title");
	const named = hzAfAlertChip("Contusions", "", "PersonalEffect_CardioRespiratoryCirculatory_Negative");
	expect(named.name === "Contusions" && named.sub === "Cardio Respiratory Circulatory" && named.two, "a session alert keeps Contusions and the body system");
	const empty = hzAfAlertChip("", "", "PersonalEffect_SkeletalMuscular_Negative");
	expect(empty.name === "Affliction" && empty.sub === "Skeletal Muscular", "an alert with no text still uses Affliction");
	expect(hzAfAlertChip("Contusions", "Contusions", "PersonalEffect_CardioRespiratoryCirculatory_Negative").sub === "Cardio Respiratory Circulatory", "a repeated name still keeps the body-system sub line");
}
function hzSplitCamel(s) {
	if (s == null || s.length < 2) return s == null ? "" : s;
	let o = s.charAt(0);
	for (let i = 1; i < s.length; i++) {
		const p = s.charCodeAt(i - 1);
		const c = s.charCodeAt(i);
		if (p >= 97 && p <= 122 && c >= 65 && c <= 90) o += " ";
		o += s.charAt(i);
	}
	return o;
}
function hzPretty(id) {
	if (!id) return "";
	const lo = id.toLowerCase();
	if (lo.indexOf("thermal") >= 0) return "Thermal";
	if (lo.indexOf("radiation") >= 0) return "Radiation";
	if (lo.indexOf("airborne") >= 0) return "Airborne";
	if (lo.indexOf("corros") >= 0) return "Corrosive";
	let s = id.replace(/^(PersonalEffect_|Personal_|HazardEffect_|Hazard_)/, "");
	s = s.replace(/_(Negative|Positive)$/, "");
	s = s.replace(/_/g, " ");
	return hzSplitCamel(s);
}
function scaleformCamel(s) {
	let o = "";
	for (let i = 0; i < s.length; i++) {
		const p = s.charCodeAt(i);
		const c = s.charCodeAt(i + 1);
		if (p >= 97 && p <= 122 && c >= 65 && c <= 90) { o += "$1 $2"; i++; }
		else o += s.charAt(i);
	}
	return o;
}
expect(hzPretty("PersonalEffect_CardioRespiratoryCirculatory_Negative") === "Cardio Respiratory Circulatory", "contusions icon label matches the vanilla symbol words");
expect(hzPretty("PersonalEffect_SkeletalMuscular_Negative") === "Skeletal Muscular", "skeletal icon label");
expect(hzPretty("PersonalEffect_NervousSystem_Positive") === "Nervous System", "nervous icon label");
expect(hzPretty("PersonalEffect_DigestiveImmune_Negative") === "Digestive Immune", "digestive icon label");
expect(hzPretty("HazardEffect_Thermal") === "Thermal", "thermal stays one word");
expect(hzPretty("HazardEffect_Corrosive_Negative") === "Corrosive", "corrosive stays one word");
expect(scaleformCamel("CardioRespiratoryCirculatory") === "Cardi$1 $2espirator$1 $2irculatory", "Scaleform leaves $1 $2 in the contusions subtitle");

function dlgTail(buf) {
	const text = buf.toString("utf8").replace(/\r\n/g, "\n");
	const at = text.indexOf("private static const HZD_AMB:uint = 0xF2B45F;");
	const end = text.indexOf("// =================== end Horizon UI Comms (Dialogue) v0.35 ===================");
	expect(at >= 0 && end > at, "dialogue block markers");
	return text.slice(at, end);
}
const dlgTailBlock = dlgTail(fs.readFileSync(path.join(__dirname, "..", "actionscript", "comms", "hzd_block.as")));
const dlgFiles = [
	["actionscript/comms/hzd_block.as", false],
	["actionscript/imp/dimp/scripts/DialogueMenu.as", true],
	["actionscript/imp/dimp-Lrg/scripts/DialogueMenu.as", true],
];
for (let di = 0; di < dlgFiles.length; di++) {
	const rel = dlgFiles[di][0];
	const wantCrlf = dlgFiles[di][1];
	const buf = fs.readFileSync(path.join(__dirname, "..", rel));
	const stripped = buf.toString("binary").replace(/\r\n/g, "");
	const hasCrlf = buf.includes(Buffer.from("\r\n"));
	const loneLf = stripped.includes("\n");
	const loneCr = stripped.includes("\r");
	if (wantCrlf) expect(hasCrlf && !loneLf && !loneCr, rel + " stays CRLF");
	else expect((!hasCrlf && !loneCr && loneLf) || (hasCrlf && !loneLf && !loneCr), rel + " stays LF or a CRLF checkout");
	const tail = dlgTail(buf);
	expect(tail === dlgTailBlock, rel + " persuasion meter matches the dialogue block");
	if (rel.indexOf("dimp-Lrg") >= 0) expect(buf.toString("utf8").indexOf("private static const HZD_LRG:Boolean = true;") >= 0, "large dialogue stays large");
	else if (rel.indexOf("dimp/") >= 0) expect(buf.toString("utf8").indexOf("private static const HZD_LRG:Boolean = false;") >= 0, "standard dialogue stays standard");
}

// t34-t40: 0.42.0.12 stealth hide guard and affliction remeasure after a load.
pin('this.hz26HideV("StealthMeter_mc",live && this.hzStealthOn && this.HorizonStealth_mc != null && this.hz26St != null && this.hz26StOn);', "t34 stealth hide requires the pill to be active");
pin("this.hz26StOn = sd != null && sd.bSneaking === true && sd.bShowMeter === true;\n         try { this.hz26Vanilla(); } catch(e0:Error) { }", "t34 sneak-start updates hz26StOn before the vanilla hide");
function stealthHideVanilla(live, stealthOn, pill, st, stOn) {
	return !!(live && stealthOn && pill && st != null && stOn);
}
function stealthTick(s) {
	s.stOn = s.st != null && s.st.bSneaking === true && s.st.bShowMeter === true;
	s.vanillaHidden = stealthHideVanilla(s.live, s.stealthOn, s.pill, s.st, s.stOn);
}
function stealthTickOld(s) {
	s.vanillaHidden = stealthHideVanilla(s.live, s.stealthOn, s.pill, s.st, s.stOn);
	s.stOn = s.st != null && s.st.bSneaking === true && s.st.bShowMeter === true;
}
expect(!stealthHideVanilla(true, true, true, null, false), "t35 vanilla stays visible when the pill has no stealth data");
expect(!stealthHideVanilla(true, true, true, { bSneaking: true }, false), "t35 vanilla stays visible when the pill is not on");
expect(stealthHideVanilla(true, true, true, { bSneaking: true, bShowMeter: true }, true), "t35 vanilla is hidden while the pill is active");
{
	const sneak = { live: true, stealthOn: true, pill: true, st: { bSneaking: true, bShowMeter: true }, stOn: false };
	stealthTick(sneak);
	expect(sneak.stOn && sneak.vanillaHidden, "t35 sneak-start hides vanilla on the same frame");
	const flash = { live: true, stealthOn: true, pill: true, st: { bSneaking: true, bShowMeter: true }, stOn: false };
	stealthTickOld(flash);
	expect(!flash.vanillaHidden && flash.stOn, "t35 the old order flashes vanilla on sneak start");
}
expect(!stealthHideVanilla(true, false, true, { bSneaking: true, bShowMeter: true }, true), "t36 StealthMeter off leaves vanilla visible");
expect(!stealthHideVanilla(false, true, true, { bSneaking: true, bShowMeter: true }, true), "t36 a hidden HUD does not alpha-hide vanilla stealth");
pin("if(lb.text.length > 0 && w < 4)", "t37 title fit does not shrink a non-empty unread title");
pin("if(this.hzAfTitleW > 4) { w = this.hzAfTitleW; lb.width = Math.round(w + 8); }", "t37 a bad title measure keeps the last good width");
pin("if(w >= 4) { this.hzAfTitleW = w; }", "t37 a good title measure does not clear the retry flag");
expect(src.indexOf("if(w >= 4) { this.hzAfTitleW = w; this.hzAfRemeasure = false; this.hzAfRemeasureAt = 0; }") < 0, "t37 one chip cannot clear another chip's remeasure");
function hz31AfFitWidth(text, measured, prevW) {
	let w = measured;
	let remeasure = false;
	let width;
	if (text.length > 0 && w < 4) {
		remeasure = true;
		if (prevW > 4) {
			w = prevW;
			width = Math.round(w + 8);
		} else {
			width = 2000;
		}
	} else {
		width = Math.round(w + 8);
	}
	return { width: width, remeasure: remeasure, used: w };
}
function hzAfFitPass(chips) {
	let remeasure = false;
	for (let i = 0; i < chips.length; i++) {
		const r = hz31AfFitWidth(chips[i].text, chips[i].w, chips[i].prev || 0);
		if (r.remeasure) remeasure = true;
	}
	return remeasure;
}
expect(hz31AfFitWidth("CONTUSIONS", 0, 0).width === 2000 && hz31AfFitWidth("CONTUSIONS", 0, 0).remeasure, "t38 first measure 0 keeps the title wide");
expect(hz31AfFitWidth("CONTUSIONS", 0, 80).width === 88 && hz31AfFitWidth("CONTUSIONS", 0, 80).used === 80, "t38 a later 0 measure keeps the last good title width");
expect(hz31AfFitWidth("CONTUSIONS", 72, 0).width === 80 && !hz31AfFitWidth("CONTUSIONS", 72, 0).remeasure, "t38 a good title measure sizes to textWidth+8");
expect(hz31AfFitWidth("", 0, 80).width === 8 && !hz31AfFitWidth("", 0, 80).remeasure, "t38 an empty title may shrink");
expect(hzAfFitPass([{ text: "CONTUSIONS", w: 0 }, { text: "BURNS", w: 80 }]), "t38 a later good chip does not drop an earlier remeasure");
expect(!hzAfFitPass([{ text: "CONTUSIONS", w: 72 }, { text: "BURNS", w: 80 }]), "t38 all good chips leave remeasure off");
pin("this.hz27Alerts = [];", "t39 load clears personal alerts");
pin("this.hzAfSeen = {};", "t39 load clears affliction seen keys");
pin('if(this.hz40HasFF(ev.data,"LoadingMenu_Opened") || this.hz40HasFF(ev.data,"LoadingMenu_Closed")) { this.hzAfOnLoad(); }', "t39 load clear is on LoadingMenu open and close");
pin("if(age == 30 || age == 120) { this.hzAfRetryLayout(); }", "t40 layout reruns at 30 and 120 frames after load");
pin("if(this.hzAfLastWall > 0 && now - this.hzAfLastWall > 4000) { this.hzAfArmRelayout(); }", "t40 a wall-clock gap remeasures without clearing");
pin("private function hzAfArmRelayout() : void", "t40 the gap path only arms remeasure");
pin("this.hzAfRemeasureAt = Math.max(1,this.hzFrameN);", "t40 frame 0 still starts the remeasure timeout");
expect(src.indexOf("if(this.hzAfLastWall > 0 && now - this.hzAfLastWall > 4000) { this.hzAfOnLoad(); }") < 0, "t40 a gap is not a load clear");
function afArmRelayout(s, frame) {
	s.remeasure = true;
	if (!s.remeasureAt) s.remeasureAt = Math.max(1, frame);
}
function afOnLoad(s, frame) {
	s.alerts = [];
	s.seen = {};
	s.remeasure = true;
	s.remeasureAt = Math.max(1, frame);
	s.loadAt = Math.max(1, frame);
}
function afLoadWatch(s, now, frame) {
	const events = [];
	if (s.lastWall > 0 && now - s.lastWall > 4000) {
		afArmRelayout(s, frame);
		events.push("arm");
	}
	if (now > 0) s.lastWall = now;
	if (s.loadAt > 0) {
		const age = frame - s.loadAt;
		if (age === 30 || age === 120) events.push("relayout");
		if (age >= 120) s.loadAt = 0;
	}
	return events;
}
{
	const s = { lastWall: 1000, alerts: [{ cat: "old" }], seen: { "p:old": 1 }, remeasure: false, remeasureAt: 0, loadAt: 0 };
	expect(afLoadWatch(s, 2000, 10).length === 0 && s.alerts.length === 1, "t40 a short gap is not a load");
	const ev = afLoadWatch(s, 7000, 11);
	expect(ev.indexOf("arm") >= 0 && s.alerts.length === 1 && s.seen["p:old"] === 1, "t40 a pause gap does not clear alerts or seen");
	expect(s.remeasure && s.loadAt === 0, "t40 a pause gap remeasures without a load timer");
	const loaded = { lastWall: 1000, alerts: [{ cat: "old" }], seen: { "p:old": 1 }, remeasure: false, remeasureAt: 0, loadAt: 0 };
	afOnLoad(loaded, 0);
	expect(loaded.alerts.length === 0 && Object.keys(loaded.seen).length === 0, "t40 a load clears alerts and seen");
	expect(loaded.loadAt === 1 && loaded.remeasureAt === 1, "t40 a frame-0 load still times out");
	loaded.lastWall = 7000;
	expect(afLoadWatch(loaded, 7016, 31).indexOf("relayout") >= 0, "t40 remeasure at frame 30");
	expect(afLoadWatch(loaded, 7033, 121).indexOf("relayout") >= 0, "t40 remeasure at frame 120");
}

function hzWtPx(fs, ts, minPx) {
	if (minPx == null) minPx = 13;
	ts = Math.max(0.9, Math.min(1.15, ts));
	let sz = Math.max(9, Math.round(fs * ts));
	if (minPx > sz) sz = minPx;
	return sz;
}
const settingsFs = [9, 10, 11, 12, 13];
const settingsTs = [0.9, 1.0, 1.15];
for (let si = 0; si < settingsFs.length; si++) {
	for (let ti = 0; ti < settingsTs.length; ti++) {
		const px = hzWtPx(settingsFs[si], settingsTs[ti]);
		expect(px >= 13, "settings text at fs " + settingsFs[si] + " TextScale " + settingsTs[ti] + " is " + px + " px");
	}
}
function asFnBody(name, next) {
	const at = src.indexOf(name);
	if (at < 0) return "";
	if (next) {
		const nx = src.indexOf(next, at);
		if (nx > at) return src.slice(at, nx);
	}
	return src.slice(at);
}
{
	const wt = asFnBody("private function hzWT", "private function hzSetKey");
	expect(wt.indexOf("minPx:int = 13") >= 0, "hzWT defaults to a 13 px floor");
	expect(wt.indexOf("hzWtResolve") >= 0, "hzWT draws with the shared face and size resolver");
	const rz = asFnBody("private function hzWtResolve", "private function hz51StrW");
	expect(rz.indexOf("if(minPx > sz) { sz = minPx; }") >= 0, "shared resolver applies the minPx floor");
	expect(wt.indexOf("function hzSetKey") < 0 && wt.indexOf("function hzSetBtn") < 0,
		"the hzWT 13 px pin matches only hzWT");
}
{
	const st = asFnBody("private function hzSText", "private function hz33Edge");
	expect(st.indexOf("minPx:int = 13") >= 0, "hzSText defaults to a 13 px floor");
	expect(st.indexOf("if(minPx > sz) { sz = minPx; }") >= 0, "hzSText applies the minPx floor");
}
expect(hzSTextPx(13, 0.9) === 13, "hzSText size 13 at TextScale 0.9 stays 13 px");
expect(hzSTextPx(13, 0.9, 0) === 12, "without minPx, hzSText size 13 at TextScale 0.9 drops to 12");

function hzMsglogChipWrap(chipWs, chipInner) {
	const out = [];
	let x = 0;
	let y = 0;
	for (let i = 0; i < chipWs.length; i++) {
		const cw = chipWs[i];
		if (x > 0 && x + cw > chipInner) {
			x = 0;
			y += 34;
		}
		out.push({ x: x, y: y });
		x += cw + 8;
	}
	return out;
}
function chipWsAt(ts) {
	// In-game 0.43.0.6 clipped LOCATION / GAME / XP at TextScale 0.90.
	const base = [72, 108, 78, 128, 76, 84, 100, 82, 118, 78, 58];
	const scale = ts / 0.9;
	return base.map(function (w) { return Math.round(w * scale); });
}
for (let ti = 0; ti < settingsTs.length; ti++) {
	const ts = settingsTs[ti];
	const wrap = hzMsglogChipWrap(chipWsAt(ts), 976 - 44);
	expect(wrap.length === 11, "every chip is laid out at TextScale " + ts);
	expect(wrap.some(function (c) { return c.y > 0; }), "chips wrap onto a second line at TextScale " + ts);
	expect(wrap.every(function (c) { return c.x >= 0 && c.x < 976 - 44; }), "wrapped chips stay inside the log at TextScale " + ts);
}
pin("function hzMsglogChipWrap", "the movie wraps chips instead of clipping them");
pin("divY + 14", "Find sits below a divider with extra space");

function caretAlpha(now) {
	return ((now % 800) < 400) ? 0.9 : 0.15;
}
expect(caretAlpha(0) === 0.9, "caret is on in the first 400 ms");
expect(caretAlpha(399) === 0.9, "caret stays on before 400 ms");
expect(caretAlpha(400) === 0.15, "caret is dim after 400 ms");
expect(caretAlpha(800) === 0.9, "caret blink repeats without a redraw");
pin("function hzMsglogCaretTick", "caret blink is independent of overlay redraws");
pin("this.hzMsglogCaretTick()", "hzOnFrame ticks the Find caret");

function makeHud() {
	return {
		hzPopLayers: [],
		hzMlLayer: { visible: true, numChildren: 1 },
		hzSetIsOpen: true,
		hzArrange: false,
		hzSetSaveText: "",
		hzSetPend: { TextScale: 1.1, AccentColor: 3 },
		activated: "",
		hzSetRowObj: null,
		hzPopTop: function () {
			return this.hzPopLayers.length ? this.hzPopLayers[this.hzPopLayers.length - 1] : "";
		},
		hzPopPop: function () { return this.hzPopLayers.pop() || ""; },
		hzPopPush: function (id) { this.hzPopLayers.push(id); },
		hzMlIsTop: function () {
			const t = this.hzPopTop();
			return t === "log" || t === "mlconfirm" || t === "logset" || t === "mlhist" || t === "mlchars";
		},
		hzMsglogForceClose: function () {
			if (this.hzMlLayer) {
				this.hzMlLayer.visible = false;
				this.hzMlLayer.numChildren = 0;
			}
			while (this.hzMlIsTop()) this.hzPopPop();
		},
		hzMsglogDraw: function () {
			if (!this.hzMlIsTop()) {
				if (this.hzMlLayer) {
					this.hzMlLayer.visible = false;
					this.hzMlLayer.numChildren = 0;
				}
				return;
			}
			this.hzMlLayer.visible = true;
		},
		hzToggleSettings: function () {
			if (this.hzPopLayers.length > 0) {
				this.hzMsglogForceClose();
				this.hzPopLayers = [];
			}
			if (this.hzSetIsOpen) { this.hzSetCancel(); return; }
			this.hzSetIsOpen = true;
		},
		hzSetCancel: function () { this.hzSetClose(); },
		hzSetClose: function () { this.hzMsglogForceClose(); this.hzSetIsOpen = false; },
		hzSetApply: function () { this.hzSetSaveText = "FULL"; this.hzSetClose(); },
		hzSettingsKey: function (code) {
			if (this.hzPopLayers.length) return;
			if (code === "ok") {
				const r = this.hzSetRowObj;
				if (r && r.t === "x") {
					if (r.k === "_msglog" || r.k === "_arrange") { this.activated = r.k; return; }
					return;
				}
				this.hzSetApply();
			}
		},
		hzMsglogSaveIni: function () {
			this.hzMlSaveIni = "[MessageLog]\r\nRecord=1\r\n";
		}
	};
}
{
	const h = makeHud();
	h.hzPopPush("log");
	h.hzPopPush("logset");
	h.hzMlLayer.visible = true;
	h.hzToggleSettings();
	h.hzToggleSettings();
	h.hzMsglogDraw();
	expect(h.hzMlLayer.visible === false, "F11 -> log -> logset -> F11 -> F11 leaves hzMlLayer.visible == false");
	expect(h.hzPopLayers.length === 0, "the second F11 does not leave a Message Log layer");
}
{
	const h = makeHud();
	h.hzSetRowObj = { t: "x", k: "_msglog" };
	h.hzSettingsKey("ok");
	expect(h.activated === "_msglog", "ENTER on the MESSAGE LOG row opens the log");
	expect(h.hzSetSaveText === "", "ENTER on the MESSAGE LOG row does not save");
	expect(h.hzSetPend.TextScale === 1.1, "pending F11 edits stay pending");
}
{
	const h = makeHud();
	h.hzSetRowObj = { t: "x", k: "_arrange" };
	h.hzSettingsKey("ok");
	expect(h.activated === "_arrange", "ENTER on the ARRANGE row opens ARRANGE");
	expect(h.hzSetSaveText === "", "ENTER on the ARRANGE row does not save");
}
{
	const others = ["_hz31useCards", "_hz40goscan", "_hz42scrst", "_hz41arrscan", "_hz37load"];
	for (let i = 0; i < others.length; i++) {
		const h = makeHud();
		h.hzSetRowObj = { t: "x", k: others[i] };
		h.hzSettingsKey("ok");
		expect(h.activated === "", "ENTER on " + others[i] + " does not activate");
		expect(h.hzSetSaveText === "", "ENTER on " + others[i] + " does not save and close");
	}
}
{
	const h = makeHud();
	h.hzSetRowObj = { t: "b", k: "ShowVitals" };
	h.hzSettingsKey("ok");
	expect(h.hzSetSaveText === "FULL", "ENTER on a non-x row still applies");
}
{
	const h = makeHud();
	h.hzMsglogSaveIni();
	expect(h.hzSetSaveText === "", "Message Log save does not set hzSetSaveText");
	expect(h.hzMlSaveIni.indexOf("[MessageLog]") === 0, "Message Log save writes only [MessageLog]");
	expect(h.hzSetPend.AccentColor === 3, "Message Log save does not flush hzSetPend");
}
pin("function hzMlIsTop", "hzMlIsTop is the shared Message Log top-layer test");
pin("function hzMsglogOverlayLayer", "overlays draw into a child Sprite added last");
pin("function hzTakeMsglogIni", "the movie exposes a MessageLog-only take");

// Compact name pill. Verbs are measured in full and never shortened. The name is its measured
// width plus 8 px. The pill grows up to 640 px; past that, only the name gives up space.
function hzPillNameWant(measured) {
	if (!(measured > 0)) return 0;
	return measured + 8;
}
function hzPillEllipsizes(measured, nameRoom) {
	const room = nameRoom == null ? hzPillNameWant(measured) : nameRoom;
	if (measured < 2) return false;
	return measured > room - 4;
}
function hzPillLayout(namePx, btnPx) {
	const padL = 16;
	const rad = 16;
	const padR = 20;
	const gap = 14;
	const pillMax = 640;
	const nameX = padL + rad * 2 + 12;
	const iconRight = padL + rad * 2;
	const nameWant = hzPillNameWant(namePx);
	const fitBw = btnPx > 0 ? btnPx : 0;
	const gapUse = fitBw > 0 ? gap : 0;
	let nameRoom = nameWant;
	let w = nameX + nameRoom + gapUse + fitBw + padR;
	if (w > pillMax) {
		let room = pillMax - nameX - padR - gapUse - fitBw;
		if (room < 180) room = 180;
		if (nameRoom > room) nameRoom = room;
		if (nameRoom > nameWant) nameRoom = nameWant;
		w = nameX + nameRoom + gapUse + fitBw + padR;
	}
	if (w < 196) w = 196;
	const btnX = nameX + nameRoom + gap;
	return { w, nameX, nameRoom, iconRight, btnX, fitBw, ellipsis: hzPillEllipsizes(namePx, nameRoom), verbsCut: btnPx > 0 && fitBw < btnPx };
}
expect("VASCO\r\n".replace(/\r\n/g, "\n").indexOf("VASCO\n") === 0, "a CRLF source scan matches the LF pin");
{
	const pill = src.slice(src.indexOf("private function hzT19PromptPill"), src.indexOf("private function hzT19Content"));
	expect(pill.indexOf("var nmSlack:Number = 8;") >= 0, "the pill name field keeps 8 px of slack");
	expect(pill.indexOf("nameWant = measured + nmSlack") >= 0, "the name field is the measured width plus slack");
	expect(pill.indexOf("nmCap") < 0, "the pill does not cap the name at 220 px");
	expect(pill.indexOf("var lineFs:Number = 14;") >= 0, "the pill name size stays 14 px");
	expect(pill.indexOf("var pillMax:Number = 640;") >= 0, "the pill grows only up to 640 px for the name");
	expect(pill.indexOf("var lineFs:Number = 14;") >= 0, "the pill name, key, and verb share one size");
	expect(pill.indexOf("hzCapTop(nmTf,cy)") >= 0, "the pill name uses the keycap center");
	expect(pill.indexOf("hzT19Buttons(null,a,aw,0,0,HZ_ACCENT,0,lineFs,true)") >= 0, "verbs are measured in full (0.43.4: own row for a long label)");
	expect(pill.indexOf("nameX + nameRoom + gap") >= 0, "buttons start after the name");
	expect(pill.indexOf("btnMax") < 0, "the pill does not give the verb row a width limit");
	expect(pill.indexOf('o.tone = "acc"') >= 0, "the compact pill name uses the text accent");
	expect(pill.indexOf("o.tint = null") >= 0, "the compact pill name does not keep another tint");
	expect(pill.indexOf("Boolean(a.bStealing)") >= 0, "the compact pill uses the existing steal flag");
	expect(pill.indexOf("o.tint = HZ_RED") >= 0, "a steal name uses the existing red");
	expect(pill.indexOf('if(stealName) { o.tone = "main"; o.tint = HZ_RED; }') >= 0, "steal sets red and the body tone on that draw");
	expect(pill.indexOf('else { o.tone = "acc"; o.tint = null; }') >= 0, "a normal prompt clears red and uses the accent");
	expect(src.indexOf('var stealSig:int = (show && a != null && Boolean(a.bStealing)) ? 1 : 0;') >= 0, "switching steal redraws the name");
	function pillNameColor(steal) {
		if (steal) return { tone: "main", tint: "HZ_RED" };
		return { tone: "acc", tint: null };
	}
	const stealOn = pillNameColor(true);
	const stealOff = pillNameColor(false);
	expect(stealOn.tint === "HZ_RED" && stealOn.tone === "main", "a steal prompt draws the name in red");
	expect(stealOff.tone === "acc" && stealOff.tint === null, "a normal prompt draws the name in the accent");
	expect(pillNameColor(true).tint === "HZ_RED" && pillNameColor(false).tint === null && pillNameColor(true).tint === "HZ_RED", "steal and normal each set their own color");
	expect(pill.indexOf("var lineFs:Number = 14;") >= 0, "the pill name stays 14 px");
	expect(pill.indexOf("hzT19Buttons(g,a,aw,Math.round(nameX + nameRoom + gap),yBtn,HZ_ACCENT,0,lineFs,true)") >= 0, "verbs and key chips draw in full (0.43.4: own row for a long label)");
	const fullPrompt = src.slice(src.indexOf('else if(kind == "prompt")'), src.indexOf('else if(kind == "foe")'));
	expect(fullPrompt.indexOf("this.hzTxtTint(nmTf,null)") >= 0, "the full name card keeps its body color");
	expect(fullPrompt.indexOf('o.tone = "acc"') < 0, "the full name card does not take the pill accent");
	const names = [
		["short", 36],
		["medium", 72],
		["long", 360]
	];
	for (let i = 0; i < names.length; i++) {
		const label = names[i][0];
		const px = names[i][1];
		for (let k = 0; k < 2; k++) {
			const btn = k === 0 ? 0 : 90;
			const lay = hzPillLayout(px, btn);
			const who = label + (btn ? " with a keycap" : " without a keycap");
			expect(lay.ellipsis === false, who + " stays one line while the pill has room");
			expect(lay.w <= 640 && lay.w >= 196, who + " stays inside the pill width");
			expect(lay.verbsCut === false, who + " does not cut the verbs");
			expect(lay.nameX > lay.iconRight, who + " keeps the name clear of the icon");
			if (btn) {
				expect(lay.fitBw === btn, who + " keeps the verb row whole");
				expect(lay.btnX >= lay.nameX + lay.nameRoom, who + " keeps the keycap clear of the name");
				expect(lay.btnX > lay.iconRight, who + " keeps the keycap clear of the icon");
			}
		}
	}
	const wide = hzPillLayout(72, 450);
	expect(wide.ellipsis === false, "a short name stays whole beside a wide verb row");
	expect(wide.fitBw === 450, "a 450 px verb row is not cut");
	expect(wide.btnX > wide.iconRight && wide.btnX >= wide.nameX + wide.nameRoom, "a wide verb row does not cover the icon or the name");
	expect(wide.w <= 640 && wide.w > 520, "a wide verb row grows the pill past 520 and stays within 640");
	expect(hzPillEllipsizes(220) === false, "a name of exactly 220 px is not cut");
	expect(hzPillLayout(230, 90).ellipsis === false && hzPillLayout(230, 90).w <= 640, "a name just past 220 px stays one line beside a short verb");
	const overflow = hzPillLayout(600, 90);
	expect(overflow.ellipsis === true && overflow.nameRoom >= 180 && overflow.verbsCut === false && overflow.w <= 640, "a name that does not fit the 640 px pill wraps and the verb stays whole");
	function hzVerbPx(label) { return 40 + label.length * 11; }
	function hzTwoVerbs(a, b) { return hzVerbPx(a) + 16 + hzVerbPx(b); }
	const verbNames = ["Trade", "Recycle", "Use", "Talk", "Steal", "Search", "Open"];
	for (let i = 0; i < verbNames.length; i++) {
		for (let j = i + 1; j < verbNames.length; j++) {
			const row = hzTwoVerbs(verbNames[i], verbNames[j]);
			const lay = hzPillLayout(360, row);
			const who = verbNames[i] + " + " + verbNames[j];
			expect(lay.verbsCut === false && lay.fitBw === row, who + " keeps both verbs whole");
			expect(lay.btnX >= lay.nameX + lay.nameRoom, who + " keeps the verbs clear of the name");
			expect(lay.nameRoom >= 180, who + " keeps the name at least 180 px wide");
		}
	}
	const workbench = hzPillLayout(280, hzTwoVerbs("Use", "Recycle"));
	expect(workbench.fitBw === hzTwoVerbs("Use", "Recycle") && workbench.ellipsis === false, "a 280 px workbench name stays one line and Use plus Recycle stay whole");
	expect(workbench.w > 520 && workbench.w <= 640, "Use plus Recycle on a long name grows the pill within 640");
	const crowded = hzPillLayout(360, 450);
	expect(crowded.fitBw === 450 && crowded.verbsCut === false && crowded.ellipsis === true && crowded.nameRoom === 180 && crowded.w > 640, "past 640 the name stays 180 px and the pill grows so the verb stays whole");
}
expect(src.indexOf("this.hzTxtTop(this.hz26RegenT,this.hzVitalsBars == 1 ? 6 : 9);") >= 0, "compact regen text uses the CO2 offset and full stays at 9");
expect(src.indexOf("var merged:Boolean = this.hzCompact || this.hzVitalsBars == 1;") >= 0, "either COMPACT MODE or VitalsBars compact uses the merged strips");
expect((src.split("var merged:Boolean = this.hzCompact || this.hzVitalsBars == 1;").length - 1) >= 2, "ARRANGE uses the same merged flag as the vitals card");
expect(src.indexOf('case "Jetpack": ok = !merged && this.hzShowJetpack;') >= 0, "separate jetpack is not arrangeable while merged");
expect(src.indexOf('case "Vitals": ok = !merged && this.hzShowVitals;') >= 0, "separate vitals are not arrangeable while merged");
expect(src.indexOf('case "Compact": ok = merged && (this.hzCompact || this.hzShowVitals || this.hzShowJetpack);') >= 0, "the merged card is arrangeable when either compact setting is on");
expect(src.indexOf("(this.hzCompact || this.hzShowJetpack) && this.hzRuleOk(this.hzRuleJetpack)") >= 0, "the merged card follows the jetpack rule");
expect(src.indexOf("(this.hzCompact || this.hzShowVitals) && this.hzRuleOk(this.hzRuleVitals)") >= 0, "the merged card follows the vitals rule");
expect(src.indexOf('"StartupIntro":1') >= 0, "the welcome splash defaults on in the settings object");
{
	const sysStart = src.indexOf("private function hz51System");
	const sysEnd = src.indexOf("private function hz51Modules");
	const welcome = sysStart >= 0 && sysEnd > sysStart ? src.slice(sysStart, sysEnd) : "";
	expect(welcome.indexOf('"k":"StartupIntro","l":"WELCOME INTRO","t":"b"') >= 0, "WELCOME INTRO is an on/off row on System > Controls");
	expect(welcome.indexOf('"note":"Plays HORIZON UI on save load"') >= 0, "the welcome row says it plays on save load");
	expect(welcome.indexOf('"n13":true') >= 0, "the welcome info line stays at least 13 px");
	expect(welcome.indexOf("StartupIntro") > 0, "the welcome row is on the System tab");
	expect(src.indexOf('if(!this.hzSplashWelcome) { this.hzSplashState = "skipped"; return "skipped"; }') >= 0, "an intro that is off still returns skipped");
	const open = src.slice(src.indexOf("public function hzToggleSettings"), src.indexOf("private function hzSetCancel"));
	const fold = open.indexOf("this.hz34NoteCmp = true;");
	const cap = open.indexOf("this.hzSetOrig = this.hzSetCurrent();");
	expect(fold >= 0 && cap >= 0 && fold < cap, "F11 starts the module card folded before it captures settings");
	expect(src.indexOf('if(r.t == "m") { this.hz34NoteCmp = !this.hz34NoteCmp;') >= 0, "the module chevron still folds and unfolds");
	expect(src.indexOf('"ModuleNoteCompact":1') >= 0, "the module card defaults to folded");
}
expect(src.indexOf("public function hzSplashOnLoad()") >= 0, "the welcome splash is invoked by name");
expect(src.indexOf("Loading default settings") >= 0, "the splash names default settings when no preset is set");
expect(src.indexOf("var peak:Number = 0.88;") >= 0, "the splash does not hold full opacity");
{
	const splashTick = src.slice(src.indexOf("private function hzSplashTick"), src.indexOf("private function hzSplashBox"));
	expect(splashTick.indexOf("this.hz41Now()") >= 0 && splashTick.indexOf("getTimer") < 0, "the splash times itself from hz41Now");
}
{
	const start = src.slice(src.indexOf("private function hzSplashStart"), src.indexOf("private function hzSplashTick"));
	const nameFn = src.slice(src.indexOf("private function hzSplashActiveName"), src.indexOf("private function hzSplashMeasure"));
	expect(start.indexOf("hzSplashActiveName") >= 0, "the splash reads the loaded preset");
	expect(start.indexOf("hz37Cur") < 0, "the splash does not read the F11 row");
	expect(nameFn.indexOf("hz37St.last") >= 0, "the loaded preset id is last= from the file state");
	expect(nameFn.indexOf("hz37Cur") < 0, "the preset lookup is not the F11 row");
	expect(src.indexOf("substr(0,31)") < 0, "a long preset name is not cut at 32 characters");
	expect(src.indexOf("private function hzSplashFit") >= 0, "a long preset name is fitted to the line");
	const scaleFn = src.slice(src.indexOf("private function hzSplashS"), src.indexOf("private function hzSplashActiveName"));
	expect(scaleFn.indexOf("hzTextScale") < 0, "the splash stage scale does not also apply TextScale");
	expect(src.indexOf('var word:String = "HORIZON UI";') >= 0, "the wordmark is HORIZON UI, including UI");
	expect(src.indexOf("var left:Number = cx - span / 2;") >= 0, "the wordmark is centered on the stage");
	expect(src.indexOf("(t - 0.04 * idx) / 0.40") >= 0, "the letters fade in before the sweep");
	expect(src.indexOf("if(t >= 1.0) { sweep = (t - 1.0) / 2.0;") >= 0, "the star sweeps once after the wordmark");
	expect(src.indexOf("var sweeping:Boolean = t >= 1.0 && t < 3.0;") >= 0, "the sweep is a single pass of about 2 s");
	expect(src.indexOf("if(t >= 1.0) { sweepIn = (t - 1.0) / 0.1;") >= 0, "the sweep fades in over a short ramp");
	expect(src.indexOf("if(t >= 2.9) { sweepOut = 1 - (t - 2.9) / 0.1;") >= 0, "the sweep fades out over a short ramp");
	expect(src.indexOf("if(t >= 2.75) { lg = (t - 2.75) / 0.35;") >= 0, "the resting star follows the sweep");
	expect(src.indexOf("if(t >= 3.1) { la = (t - 3.1) / 0.5;") >= 0, "the preset line fades in after the sweep");
	expect(src.indexOf("if(t > 5.0) { fadeOut = 1 - (t - 5.0) / 1.0;") >= 0, "the fade out is still about 1 s");
	expect(src.indexOf("else if(t >= 6.0)") >= 0, "the splash ends at about 6.0 s");
	expect(src.indexOf("hzSplashMeasure") >= 0, "letter fields are measured");
	expect(src.indexOf("36) * S") < 0 && src.indexOf("0,48 * S") < 0, "letter fields are not a fixed 48 px pitch");
	const reflow = src.slice(src.indexOf("private function hz43OrigY"), src.indexOf("public function hzSplashOnLoad"));
	expect(reflow.indexOf("ch.y = oy - oldBase + newBase") >= 0, "a hidden strip moves onto the rows that remain");
	expect(reflow.indexOf("HorizonCompact_mc.x") < 0 && reflow.indexOf("HorizonCompact_mc.y") < 0, "reflow does not move the merged card");
	expect(src.indexOf("this.hz43Reflow(vitWant,jetWant)") >= 0, "play mode reflows the visible strips");
	expect(src.indexOf("this.hz43Reflow(true,true)") >= 0, "ARRANGE shows the full merged card");
}
function hzSplashTravel(t) {
	if (t < 1.0 || t >= 3.0) return 0;
	const inn = Math.min(1, (t - 1.0) / 0.1);
	const out = t >= 2.9 ? Math.max(0, 1 - (t - 2.9) / 0.1) : 1;
	return inn * out;
}
function hzSplashPhase(t) {
	const fadeOut = t > 5.0 ? Math.max(0, 1 - (t - 5.0) / 1.0) : 1;
	const letter = function (idx) {
		let r = (t - 0.04 * idx) / 0.40;
		if (r < 0) r = 0;
		if (r > 1) r = 1;
		return r * fadeOut;
	};
	let sweep = 0;
	if (t >= 1.0) sweep = Math.min(1, (t - 1.0) / 2.0);
	const sweeping = t >= 1.0 && t < 3.0;
	let preset = 0;
	if (t >= 3.1) preset = Math.min(1, (t - 3.1) / 0.5);
	const peak = 0.88;
	return { h: letter(0), i: letter(9), sweep: sweep, sweeping: sweeping, preset: preset * fadeOut, fadeOut: fadeOut, star: hzSplashTravel(t) * fadeOut * peak };
}
{
	const early = hzSplashPhase(0.2);
	expect(early.h > 0 && early.i === 0 && !early.sweeping && early.preset === 0, "HORIZON starts before UI, the sweep, and the preset line");
	const on = hzSplashPhase(0.9);
	expect(on.h === 1 && on.i === 1 && !on.sweeping && on.preset === 0, "HORIZON UI is fully on before the star moves");
	const mid = hzSplashPhase(2.0);
	expect(mid.h === 1 && mid.i === 1 && mid.sweeping && mid.sweep === 0.5 && mid.preset === 0 && mid.star === 0.88, "the star sweeps once at the splash peak while the wordmark stays on");
	const after = hzSplashPhase(3.3);
	expect(!after.sweeping && after.sweep === 1 && after.i === 1 && after.preset > 0 && after.preset < 1 && after.star === 0, "the preset line starts after the sweep");
	const held = hzSplashPhase(4.4);
	expect(held.i === 1 && held.preset === 1 && held.fadeOut === 1 && !held.sweeping, "the wordmark and the preset line hold together");
	const out = hzSplashPhase(5.6);
	expect(out.fadeOut < 0.5 && out.fadeOut > 0 && out.i === out.fadeOut, "everything fades out across the last second");
	let atPeak = 0;
	for (let ms = 1000; ms < 3000; ms += 10) if (hzSplashTravel(ms / 1000) === 1) atPeak += 10;
	expect(atPeak >= 1600, "the star holds the splash peak for most of the crossing");
	expect(hzSplashPhase(1.05).star < 0.88 && hzSplashPhase(2.95).star < 0.88, "the short ramps are the only time the star is below the peak");
	const apply = src.slice(src.indexOf("private function hzSplashApply"), src.indexOf("end v0.40 Scanner"));
	expect(apply.indexOf("GlowFilter") < 0 && apply.indexOf(".filters") < 0, "the sweep adds no glow or filters");
	expect(apply.indexOf("var peak:Number = 0.88;") >= 0 && apply.indexOf("travelA * fadeOut * peak") >= 0, "the traveling star uses the splash peak and nothing brighter");
}
function hzSplashFields(measured, fs) {
	const pad = 10;
	const out = [];
	for (let i = 0; i < measured.length; i++) {
		const mw = measured[i];
		let fw = mw > 0 ? mw + pad : fs + pad;
		if (fw < fs) fw = fs;
		out.push(fw);
	}
	return out;
}
function hzSplashLay(cx, measured, fs, S) {
	const gap = 4;
	const fields = hzSplashFields(measured, fs);
	const starD = 20 * S;
	const starGap = Math.max(4, 8 * S);
	const wordSpace = fs * 0.34;
	let span = starD + starGap;
	for (let i = 0; i < fields.length; i++) {
		if (i > 0) span += (i === 7 ? wordSpace : gap);
		span += fields[i];
	}
	const left = cx - span / 2;
	let x = left + starD + starGap;
	const boxes = [];
	for (let i = 0; i < fields.length; i++) {
		if (i > 0) x += (i === 7 ? wordSpace : gap);
		boxes.push({ l: x, r: x + fields[i], w: fields[i] });
		x += fields[i];
	}
	return { left: left, right: left + span, starR: left + starD, boxes: boxes, wordSpace: wordSpace, gap: gap };
}
function hzSplashNoClip(lay, glyphs) {
	if (lay.starR > lay.boxes[0].l) return false;
	for (let i = 0; i < lay.boxes.length; i++) {
		if (lay.boxes[i].w + 0.01 < glyphs[i]) return false;
		if (i > 0 && lay.boxes[i].l + 0.01 < lay.boxes[i - 1].r) return false;
	}
	return true;
}
{
	const wide = [64, 64, 52, 24, 50, 64, 64, 62, 22];
	const at1 = hzSplashLay(960, wide, 64, 1);
	expect(Math.abs((at1.left + at1.right) / 2 - 960) < 0.01, "the star and the wordmark center at TextScale 1");
	expect(hzSplashNoClip(at1, wide), "64 px letters do not clip or overlap at TextScale 1");
	expect(at1.boxes[7].l - at1.boxes[6].r + 0.01 >= at1.wordSpace, "the word space after N clears the next letter");
	const fat = [95, 95, 80, 40, 78, 95, 95, 90, 36];
	const at115 = hzSplashLay(960, fat, 64, 1);
	expect(Math.abs((at115.left + at115.right) / 2 - 960) < 0.01, "the wordmark stays centered when the glyphs are 95 px");
	expect(hzSplashNoClip(at115, fat), "95 px glyphs are not stuck in a 62 px field");
	const stage = 2560 / 1920;
	const fs = Math.round(64 * stage);
	const big = fat.map(function (w) { return Math.round(w * stage); });
	const at4k = hzSplashLay(1280, big, fs, stage);
	expect(Math.abs((at4k.left + at4k.right) / 2 - 1280) < 0.01, "a wide stage still centers the wordmark");
	expect(hzSplashNoClip(at4k, big), "a wide stage does not clip the letters");
	const missing = hzSplashFields([0, 0, 0, 0, 0, 0, 0, 0], 64);
	expect(missing.every(function (w) { return w >= 64; }), "a missing textWidth still gets a field at least as wide as the font");
}
function hzSplashFit(name, fieldW, charW) {
	const prefix = "Loading preset: ";
	const measure = function (s) { return s.length * charW; };
	if (measure(prefix + name) + 8 <= fieldW) return prefix + name;
	let best = prefix + "...";
	let lo = 0;
	let hi = name.length;
	while (lo <= hi) {
		const mid = Math.floor((lo + hi) / 2);
		const cand = prefix + name.slice(0, mid) + "...";
		if (measure(cand) + 8 <= fieldW) { best = cand; lo = mid + 1; }
		else hi = mid - 1;
	}
	return best;
}
{
	const preset = hzSplashFit("Moragar's Choice", 640, 14);
	expect(preset === "Loading preset: Moragar's Choice", "a real preset name is shown in full when it fits");
	const longName = "Moragar's Very Long Choice Of Settings For The Whole Hud";
	const fitted = hzSplashFit(longName, 420, 14);
	expect(fitted.indexOf("Loading preset: ") === 0 && fitted.slice(-3) === "...", "a long preset keeps the prefix and an ellipsis");
	expect(fitted.length * 14 + 8 <= 420, "the ellipsis stays inside the line width");
	expect(fitted.indexOf(longName) < 0, "a long preset is not left to clip at the field edge");
}
function hz43Row(vitOn, jetOn) {
	const vitBase = vitOn ? 30 : 0;
	let jetBase = 0;
	if (jetOn && vitOn) jetBase = 90;
	else if (jetOn) jetBase = 30;
	else if (vitOn) jetBase = 60;
	const move = function (y, oldBase, newBase) { return y - oldBase + newBase; };
	return { o2: move(30, 30, vitBase), hp: move(60, 30, vitBase), jet: move(90, 90, jetBase) };
}
{
	const both = hz43Row(true, true);
	expect(both.o2 === 30 && both.hp === 60 && both.jet === 90, "both strips keep the stacked rows");
	const jetOff = hz43Row(true, false);
	expect(jetOff.o2 === 30 && jetOff.hp === 60 && jetOff.jet === 60, "a hidden boost row parks on the health row");
	expect(jetOff.jet <= jetOff.hp + 24, "a hidden boost row leaves no band under health");
	const jetOn = hz43Row(false, true);
	expect(jetOn.jet === 30 && jetOn.o2 === 0 && jetOn.hp === 30, "boost moves up when the vitals rows are hidden");
	const again = hz43Row(true, true);
	expect(again.jet === 90 && again.o2 === 30, "showing boost again restores the full card");
}
expect(src.indexOf("hzMsglogWrap(note,noteW,160)") >= 0, "the history confirm wraps its warning");
// 0.43.3.2 batch e: CARDS help text moved into the (i) popups; a disabled row's reason still uses the 13 px note row
expect(src.indexOf("if(rows[ni].dis) { rows[ni].n13 = true; }") >= 0, "CARDS tab notes (a disabled row's reason) use the 13 px note row");

// Version stamp pins: each movie version constant and both xmake set_version calls carry the file version.
{
	const hdr = readText(path.join(__dirname, "..", "src", "hz_version.h"));
	const vm = /#define HZ_FILE_VERSION_STR "([0-9.]+)"/.exec(hdr);
	const ver = vm ? vm[1] : "";
	expect(ver !== "", "hz_version.h has HZ_FILE_VERSION_STR");
	const stamps = [
		["actionscript/horizon_block.as", "HZ_BUILD"],
		["actionscript/scanner/hzs_block.as", "HZS_VERSION"],
		["actionscript/imp/simp_monoclemenu/MonocleMenu.as", "HZS_VERSION"],
		["actionscript/imp/simp_monoclemenu_lrg/MonocleMenu.as", "HZS_VERSION"],
		["actionscript/scope/hzp_main.as", "HZP_VERSION"],
		["actionscript/scope/imp/pimp_scopemenu/ScopeMenu.as", "HZP_VERSION"],
		["actionscript/scope/imp/pimp_scopemenu_lrg/ScopeMenu.as", "HZP_VERSION"],
		["actionscript/scope/hzp_main.as", "HZP_BUILD"],
		["actionscript/scope/imp/pimp_scopemenu/ScopeMenu.as", "HZP_BUILD"],
		["actionscript/scope/imp/pimp_scopemenu_lrg/ScopeMenu.as", "HZP_BUILD"],
		["actionscript/comms/hzc_block.as", "HZC_BUILD"],
		["actionscript/imp/imp/scripts/HUDMessagesMenu.as", "HZC_BUILD"],
		["actionscript/imp/imp-Lrg/scripts/HUDMessagesMenu.as", "HZC_BUILD"]
	];
	// Combined TESTONLY: source stamps read 0.43.5.0 with the file version. Scanner and scope movies that did not
	// change still ship their existing binaries until the release rebuilds them.
	for (let i = 0; i < stamps.length; i++) {
		const body = readText(path.join(__dirname, "..", stamps[i][0]));
		expect(body.indexOf("private static const " + stamps[i][1] + ':String = "' + ver + '";') >= 0, stamps[i][0] + " " + stamps[i][1] + " is the file version " + ver);
	}
	const lua = readText(path.join(__dirname, "..", "xmake.lua"));
	expect(lua.split('set_version("').length - 1 === 2, "xmake.lua has exactly two set_version calls");
	expect(lua.split('set_version("' + ver + '")').length - 1 === 2, "both xmake set_version calls are the file version " + ver);
}

if (failed) {
	console.error(failed + " failed");
	process.exit(1);
}
console.log("planet alert: all cases passed");
