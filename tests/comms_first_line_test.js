// The first subtitle of an intercom / PA / ship hail can already be in
// CurrentSubtitleData when HUDMessagesMenu subscribes. BSUIDataManager does
// not deliver that payload to the first watcher (Watch dispatches before the
// listener is attached). Later lines are ordinary changes and were never lost.
// A line that arrives before the card sprites exist is held and drawn once.
// A face-to-face conversation still keeps its line across a clear
// (KeepInDialogue) and still replaces it when the next line arrives.
// Run: node tests/comms_first_line_test.js
// Author: Moragar. Last modified: 2026-12-16.
"use strict";

const fs = require("fs");
const path = require("path");
const { root, stripComments, fnText, mkFn, argNames, baseHost, expect, finish } = require("./lib/r3");

const FILES = [
	path.join(root, "actionscript", "comms", "hzc_block.as"),
	path.join(root, "actionscript", "imp", "imp", "scripts", "HUDMessagesMenu.as"),
	path.join(root, "actionscript", "imp", "imp-Lrg", "scripts", "HUDMessagesMenu.as"),
];
const TAGS = ["hzc_block", "HUDMessagesMenu", "HUDMessagesMenu_lrg"];
const NAMES = ["hzcSubCopy", "hzcSubApply", "hzcSubFlush", "hzcSubPrime", "hzcOnSub"];

function load(file) {
	return stripComments(fs.readFileSync(file, "utf8").replace(/\r\n/g, "\n"));
}

function ev(d) {
	return { data: d };
}

function host(extra) {
	const vanilla = { alpha: 1 };
	const h = baseHost(Object.assign({
		hzcSubLive: false,
		hzcSubPend: false,
		hzcSubHold: null,
		hzcSub: null,
		hzcInDlg: false,
		hzcWho: "",
		hzcLine: "",
		hzcShown: false,
		shows: 0,
		hides: 0,
		hzcCfg: { Subtitles: 1, SubAutoPause: 1, KeepInDialogue: 1 },
		hzcProbe: {},
		BottomCenterGroup_mc: { SubtitleText_mc: vanilla },
		vanilla: vanilla,
		hzcActive() { return (this.int(this.hzcCfg.Subtitles) === 1) && !(this.int(this.hzcCfg.SubAutoPause) === 1 && this.hzcProbe.es === 1); },
		hzcShowLine() { this.shows++; this.hzcShown = this.hzcLine.length > 0; },
		hzcHideCards() { this.hides++; this.hzcShown = false; },
	}, extra || {}));
	return h;
}

function bindAll(h, src) {
	for (const name of NAMES) {
		const f = fnText(src, name);
		expect(f != null, name + " exists");
		h[name] = mkFn(h, argNames(f.sig), f.body);
	}
	return h;
}

const bodies = [];
FILES.forEach((file, fi) => {
	const tag = TAGS[fi];
	const src = load(file);
	const chunk = NAMES.map((n) => {
		const f = fnText(src, n);
		expect(f != null, tag + ": " + n + " exists");
		return f.body.replace(/\s+/g, " ").trim();
	}).join("\n");
	bodies.push(chunk);
	const prime = fnText(src, "hzcSubPrime").body;
	const onSub = fnText(src, "hzcOnSub").body;
	expect(prime.indexOf("ENTER_FRAME") < 0 && prime.indexOf("Timer") < 0 && onSub.indexOf("ENTER_FRAME") < 0 && onSub.indexOf("Timer") < 0,
		tag + ": the subtitle handoff adds no timer and no frame listener");
	expect(prime.indexOf("GetDataFromClient") >= 0 && prime.indexOf("Subscribe") >= 0,
		tag + ": startup reads the current payload and still subscribes");
	expect(/this\.hzcSubLive = true;\s*this\.hzcSubPrime\(\);/.test(src),
		tag + ": the card is marked ready, then the current line is replayed");

	// 1. The first line arrives before the card exists. Vanilla is left alone
	// until the card can draw. A clear in that window does not drop the line.
	{
		const h = bindAll(host(), src);
		h.hzcOnSub(ev({ bShouldDisplay: true, sSpeakerName: "GalBank PA", sSubtitleText: "This is a holdup.", bRemoteSpeaker: true }));
		expect(h.shows === 0 && h.vanilla.alpha === 1 && h.hzcSubPend === true && h.hzcSubHold.sSubtitleText === "This is a holdup.",
			tag + ": a line before the card is held, and vanilla is not hidden yet");
		h.hzcOnSub(ev({ bShouldDisplay: false, sSpeakerName: "GalBank PA", sSubtitleText: "This is a holdup." }));
		expect(h.hzcSubHold.sSubtitleText === "This is a holdup." && h.hzcSubHold.bShouldDisplay === true,
			tag + ": a clear before the card exists does not drop that first line");
		h.hzcSubLive = true;
		h.hzcSub = {};
		h.hzcSubFlush();
		expect(h.shows === 1 && h.hzcLine === "This is a holdup." && h.hzcWho === "GalBank PA" && h.vanilla.alpha === 0 && h.hzcInDlg === false,
			tag + ": when the card is ready the held intercom line is drawn and vanilla is hidden");
	}

	// 2. First watch: the provider is filled during Subscribe, and the listener
	// is not called. The intercom line already in the shuttle is replayed once.
	{
		const h = bindAll(host({ hzcSubLive: true, hzcSub: {} }), src);
		const payload = { bShouldDisplay: true, sSpeakerName: "Frontier Intercom", sSubtitleText: "Welcome aboard.", bRemoteSpeaker: true };
		const prov = { dataReady: false, data: {} };
		let listenerCalls = 0;
		h.BSUIDataManager = {
			GetDataFromClient() { return prov; },
			Subscribe(name, fn) {
				expect(name === "CurrentSubtitleData", tag + ": prime watches CurrentSubtitleData");
				h._fn = fn;
				prov.dataReady = true;
				prov.data = payload;
			},
		};
		h.FromClientDataEvent = function (p) { this.data = p.data; };
		const orig = h.hzcOnSub;
		h.hzcOnSub = function (e) { listenerCalls++; return orig.call(h, e); };
		h.hzcSubPrime();
		expect(listenerCalls === 1 && h.shows === 1 && h.hzcLine === "Welcome aboard." && h.hzcWho === "Frontier Intercom" && h.hzcInDlg === false && h.vanilla.alpha === 0,
			tag + ": an intercom line already playing at first watch is shown once");
		h.hzcOnSub(ev({ bShouldDisplay: true, sSpeakerName: "Frontier Intercom", sSubtitleText: "Please remain seated." }));
		expect(h.hzcLine === "Please remain seated." && h.shows === 2, tag + ": the next intercom line replaces it");
		h.hzcOnSub(ev({ bShouldDisplay: false }));
		expect(h.hzcLine === "" && h.hides === 1 && h.vanilla.alpha === 1,
			tag + ": a clear after the card is live hides an intercom line (it is not a conversation)");
	}

	// 3. Face-to-face. The provider was already watched, so Subscribe delivers
	// the line itself and prime does not deliver it again. KeepInDialogue still
	// holds the line across a clear, and the next spoken line still replaces it.
	{
		const h = bindAll(host({ hzcSubLive: true, hzcSub: {}, hzcInDlg: true }), src);
		const payload = { bShouldDisplay: true, sSpeakerName: "Sarah Morgan", sSubtitleText: "We should talk." };
		const prov = { dataReady: true, data: payload };
		let listenerCalls = 0;
		h.BSUIDataManager = {
			GetDataFromClient() { return prov; },
			Subscribe(name, fn) { fn({ data: prov.data }); },
		};
		h.FromClientDataEvent = function (p) { this.data = p.data; };
		const orig = h.hzcOnSub;
		h.hzcOnSub = function (e) { listenerCalls++; return orig.call(h, e); };
		h.hzcSubPrime();
		expect(listenerCalls === 1 && h.shows === 1 && h.hzcLine === "We should talk." && h.hzcWho === "Sarah Morgan" && h.hzcInDlg === true && h.vanilla.alpha === 0,
			tag + ": a face-to-face line already being watched is shown once, not twice");
		h.hzcOnSub(ev({ bShouldDisplay: false }));
		expect(h.hzcLine === "We should talk." && h.hides === 0 && h.vanilla.alpha === 0 && h.shows === 1,
			tag + ": KeepInDialogue still holds the face-to-face line when the game clears the flag");
		h.hzcOnSub(ev({ bShouldDisplay: true, sSpeakerName: "Sarah Morgan", sSubtitleText: "Follow me." }));
		expect(h.hzcLine === "Follow me." && h.hzcWho === "Sarah Morgan" && h.shows === 2 && h.hzcInDlg === true,
			tag + ": the next face-to-face line still replaces the held one");
	}

	// A first watch with nothing on screen does not invent a card.
	{
		const h = bindAll(host({ hzcSubLive: true, hzcSub: {} }), src);
		const prov = { dataReady: false, data: {} };
		h.BSUIDataManager = {
			GetDataFromClient() { return prov; },
			Subscribe() { prov.dataReady = true; prov.data = { bShouldDisplay: false, sSubtitleText: "" }; },
		};
		h.FromClientDataEvent = function (p) { this.data = p.data; };
		h.hzcSubPrime();
		expect(h.shows === 0 && h.hzcLine === "" && h.vanilla.alpha === 1, tag + ": an empty shuttle at startup does not hide vanilla or open a card");
	}
});

expect(bodies[0] === bodies[1] && bodies[0] === bodies[2], "the subtitle handoff is the same text in the block and both movie copies");

finish("comms first line");
