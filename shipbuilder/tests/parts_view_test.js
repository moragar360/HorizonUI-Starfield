// Purpose: behavior tests for the ship builder's parts view. They run the movie's own
//    ActionScript (HsbBrowser.as, and openAssign from HorizonShipBuilder.as) under Node
//    against a toy game: a category ring, a part list per tab, the hidden game list and
//    the palette's two handlers.
// What is proven (each fails on the 0.44 base and passes with the parts view fix):
//    1. categories come from one lap of the game's ring on every palette show, and a
//       tile press sends one offset, the difference of two reported indices;
//    2. a tile shows the game's live list, never a saved list in its place;
//    3. a part on an unknown or mod tab gets a type from its tab;
//    4. a press places the pressed form id, even when the game list did not follow;
//    5. Assign opens for the part the Selected Module card shows.
// Also checked: the lap is bounded (one ring trip, a stall guard, a lap cap), the lap
//    builds no rows and asks no makers on the tabs it passes, and the player's own
//    categories stay beside the game's tabs.
// Section 6 covers the review fixes: tabs that share the open tab's name are told
//    from a ring of one tab by one step, closing the palette during the scan does
//    not use up the laps, a stored empty maker stays, the second of two tabs with
//    one name is reached by a retry and by a saved part, and nothing is previewed
//    while the lap runs. Rings whose reported indices have gaps are included.
// Section 7 covers the first in-game test of that build: a part moved to another tab
//    is picked there and can be moved back or reset; a save the plugin refuses shows
//    why and never leaves the Assign panel stuck; the category the panel saves is the
//    one it showed; a tab whose stat is the value lists Value once; Tag is a column;
//    a column's width follows a drag on its header divider and is saved on release.
// Also in section 7, from the review of that build: Accept on the Assign panel acts
//    on the focused control, so Accept on Reset resets the part; Esc puts a typed
//    field back before it closes the panel.
// Section 8 covers the width key from the same review: a tab whose name ends in ColW
//    keeps its own column set and widths, and widths saved under the first key form
//    still load and move to the new key.
// Section 9 covers the controller from the same review, through the hub's own input
//    routing: a Down at the end of the game's rows moves the keys to the Moved-here
//    rows, Accept opens the row's menu with its first row focused, and Up, B, Esc, a
//    pointer press, a tab change or a hidden palette give the keys back. Nothing is
//    sent to the game on the way, and the pointer paths are as before. The Down is
//    taken on each road the game moves its list by, before the list wraps: the arrow
//    key on its way to the list, a stick step from the splice, and the Down user
//    event; a press that arrives by two roads acts once.
// Section 10 covers the review of that change. One press is one step on the Moved-here
//    rows, down and up, when it arrives as the plugin's key token together with the
//    user event, as a stick step together with the event, or by all three, in any
//    order; an Up that gives the keys back does not also move the game's list.
//    The game's list is paused exactly while the keys stand on a Moved-here row or
//    the tab has no game rows: through a feed, a replaced list clip, a list that is
//    out of reach and a write that fails when the keys are given back. When Horizon
//    steps aside (another ship builder's plugin, or the native callback lost) the
//    keys and the list are the game's again. A list under a new parent is heard
//    there and no longer on the old one. With the keys the game's again, an arrow
//    key is kept from the list only when it is the press that just stepped. Where
//    the D-pad is only a user event and the list wraps for the first Down, the
//    second Down still moves the keys. Esc or B ends the key state and closes the
//    category grid when both are on.
// Section 11 covers a crash to desktop on a press on a Moved-here row. A popup, a
//    panel or a dialog is never built inside the call that asks for it (the plugin's
//    feed, or the game's input chain): the press only asks, the hub holds the input,
//    and the next settle frame builds and opens it. Presses and keys that arrive in
//    between do nothing. The press log no longer asks Scaleform what is under the
//    pointer.
// Section 12 covers an Assign that was refused with "this part has no id to save
//    under" on a mod's part. A form id handed over as a signed number is the unsigned
//    id in every row, request and line. A part the game gives no usable id is known
//    by a name key, and Assign, a tag, a category and a reset save and load for it. A
//    tab, a line feed or a carriage return in a field never breaks a line. The toy
//    plugin takes a line the way the plugin did when the save was refused: digits, or
//    a name key with a name.
// Section 5 also covers a module selected on the ship: Assign opens for the part the
//    card names when one list row has that name, for all of them when several have
//    (one save line each), and under the name itself when no list has it.
// Section 6b covers part info without a click. A rested pointer on a row of the game's
//    list selects it there, once, and the game describes it. A row the game is not
//    listing on the open tab (a Moved-here row, a part of a custom category) is
//    described on the Selected Module card by Horizon as soon as the pointer or the
//    keys are on it, with what the game showed for it earlier in the visit when there
//    is any, and nothing is sent to the game or the plugin for it.
// Section 13 covers the Upgrade Ship list, which is the game's own list for one of the
//    ship's systems. Every entry the game sent is a row, is shown and is in the game's
//    list for its keys, and one log line counts them. Its groups are open until the
//    player closes one. Nothing left over from Add Parts stands in for it, narrows it
//    or holds it back: a saved tab, a custom category, the category grid, a Find text,
//    Find's every-category scope, a scan of the ring, a waiting pick, the category the
//    player gave a part, or a Moved-here row. A pill narrows it only while it is on,
//    and the status line counts what it hides. The keys, the pointer and a press go
//    through the game's own list, preview and apply. Add Parts is as before after it.
// Section 14 covers where Find looks while a pill is on. It starts inside the pill:
//    the text narrows the parts the pill lists, the ones of other tabs included, and
//    finds no part the pill leaves out. The FIND IN switch (the pill, the category
//    shown, every category) sets it to the categories:
//    every category, or the open one when the title is set to it, with the pill left
//    out of the search and still on. With no text the pill filters either way. The
//    choice is kept across tabs, a pick from the every-category results keeps them
//    listed on a tab where a pill is on, and the Upgrade Ship list has no such choice.
// Section 15 covers the header of the parts window: three pills can be pinned to the
//    bar of a tab, the pins are the pills' inRow flags and are saved with the profile,
//    the More list has every pill with its pin and stays open on a pin press, and
//    each of the Categories, Search and Pills sub-panels folds on its own or all at
//    once, with the choice written to [Panels] of the settings file.
// Inputs: HSB_AS_DIR, the folder with the .as files (default: ../actionscript), so the
//    same test can be pointed at another revision's sources.
// Run: node shipbuilder/tests/parts_view_test.js
// Dependencies: lib/as_harness.js. No game, no Flash player, no network.
// Author: Moragar. Last modified: 2026-12-13.
"use strict";

const path = require("path");
const harness = require("./lib/as_harness.js");

const asDir = process.env.HSB_AS_DIR || path.join(__dirname, "..", "actionscript");

let failed = 0;
let passed = 0;
function expect(cond, msg) {
	if (cond) { passed++; console.log("ok   " + msg); return; }
	failed++;
	console.log("FAIL " + msg);
}
function same(a, b) {
	return JSON.stringify(a) === JSON.stringify(b);
}
// One scenario. A throw inside it is a failed check, not a crashed run, so every
// scenario reports even on sources that lack a function the fix added.
function scenario(name, fn) {
	console.log("# " + name);
	try {
		fn();
	} catch (err) {
		failed++;
		console.log("FAIL " + name + ": threw " + (err && err.message ? err.message : err));
	}
}

// The browser's own line builder, for a test that gives the Assign panel a stand-in
// browser: the panel builds its save lines there (HsbBrowser.assignLines).
let lineFns = null;
function lineKit() {
	if (!lineFns) {
		const loaded = harness.loadClass(path.join(asDir, "HsbBrowser.as"), harness.baseEnv({}));
		lineFns = { assignLine: loaded.proto.assignLine, assignLines: loaded.proto.assignLines, assignRefresh: loaded.proto.assignRefresh, partName: loaded.proto.partName, cleanText: (t) => (t === null || t === undefined ? "" : String(t)) };
	}
	return lineFns;
}

// ---- the toy game ------------------------------------------------------------------------

function part(id, name, extra) {
	return Object.assign({ id: id, name: name }, extra || {});
}

// Purpose: one palette with a browser on it.
// Inputs: tabs [{name, parts, stat}], the start index, sync (the game answers a category
//    change inside the call, or on the next pump), the plugin's replies. store: the toy
//    plugin keeps assignments, as the real one does (shipped: the rows a reset puts
//    back); assignReply: the answer to every assign call, to test a refusal.
// Outputs: the browser, the hub stub, the game, and the record of everything sent.
function makeWorld(opt) {
	const env = harness.baseEnv({});
	env.HsbPillModel = {
		MAX_COLUMNS: 4,
		tabKey: (s) => String(s).replace(/[^A-Za-z0-9]/g, ""),
		columnId: (s) => String(s).replace(/[^A-Za-z0-9]/g, ""),
		test: () => 1,
		trim: (s) => String(s).replace(/^\s+|\s+$/g, ""),
		words: (s) => String(s),
	};
	env.HsbKit = { LABEL: 0, TEXT: 0, MUTED: 0, DIM: 0 };
	env.HorizonShipBuilder = { SETTLE_CAP_MS: 4000, clampInt: (v, a, b) => Math.max(a, Math.min(b, v)) };
	const assignOpened = [];
	env.HsbAssign = { open: (kit, hsb, row) => { assignOpened.push(row); } };
	// A pick menu is recorded, not drawn: a test picks a row by calling menu.pick. As in
	// the movie, it is built and opened when the hub runs what it was asked to do later.
	const menus = [];
	env.HsbDialog = {
		menuLater: (kit, hsb, title, items, cb, place) => {
			hsb.later(() => {
				const menu = { title, items, boxW: 200, anchorX: -1, anchorY: -1, focused: false, focusFirst() { this.focused = true; }, pick: (data, id) => cb(id || "moved", data) };
				menus.push(menu);
				if (place) place(menu);
				hsb.openPop(menu);
			});
		},
	};
	const Browser = harness.loadClass(path.join(asDir, "HsbBrowser.as"), env);
	const Hub = harness.loadClass(path.join(asDir, "HorizonShipBuilder.as"), env);

	const sent = [];
	const dll = [];
	const notes = [];
	const world = { env, sent, dll, notes, assignOpened, menus, Browser, Hub, settings: [], saves: 0, settles: 0, holds: 0 };

	const game = {
		tabs: opt.tabs,
		index: opt.start || 0,
		sync: opt.sync !== false,
		queue: [],
		silent: false,
		// Test switches for the game's side:
		// selfNeighbors - a ring of one tab names itself as both neighbors;
		// sameSilent    - a step that ends on the index it left sends no list;
		// deaf          - a category event is dropped;
		// hideInCall    - every step hides the palette inside the call and shows it later;
		// byIndex       - an offset is added to the reported index (for rings whose
		//                 indices have gaps): the tab with that index, else the next one
		//                 in the direction of the step.
		selfNeighbors: opt.selfNeighbors === true,
		sameSilent: false,
		deaf: false,
		hideInCall: false,
		byIndex: opt.byIndex === true,
		placed: [],
		previews: [],
		upgrade: false,
		payload() {
			const n = this.tabs.length;
			const tab = this.tabs[this.index];
			return {
				bShowWidget: true,
				bIsUpgradeMode: this.upgrade,
				sCategoryName: tab.name,
				sPrevCategoryName: n > 1 ? this.tabs[(this.index - 1 + n) % n].name : (this.selfNeighbors ? tab.name : ""),
				sNextCategoryName: n > 1 ? this.tabs[(this.index + 1) % n].name : (this.selfNeighbors ? tab.name : ""),
				iCategoryIndex: tab.index !== undefined ? tab.index : this.index,
				iStartingIndex: 0,
				sStatName1: tab.stat || "$HULL",
				aPartList: tab.parts.map((p) => ({ uFormID: p.id, text: p.name, iconImage: "", bDisabled: Boolean(p.disabled), iVariants: 1, iStat1: p.stat || 0 })),
			};
		},
		// The game fills its own list first (the palette's update), then tells the movie.
		deliver() {
			const data = this.payload();
			list.fill(data.aPartList);
			browser.onParts(data);
		},
		change(offset) {
			if (this.deaf) return;
			const n = this.tabs.length;
			const was = this.index;
			if (this.byIndex) {
				const reported = (t, i) => (t.index !== undefined ? t.index : i);
				const span = Math.max(...this.tabs.map(reported)) + 1;
				const dir = offset >= 0 ? 1 : -1;
				let want = (((reported(this.tabs[was], was) + offset) % span) + span) % span;
				for (let k = 0; k <= span; k++) {
					const at = this.tabs.findIndex((t, i) => reported(t, i) === want);
					if (at >= 0) { this.index = at; break; }
					want = (((want + dir) % span) + span) % span;
				}
			} else {
				this.index = (((this.index + offset) % n) + n) % n;
			}
			if (this.silent) return;
			if (this.sameSilent && this.index === was) return;
			if (this.hideInCall) {
				browser.onParts({ bShowWidget: false });
				this.queue.push(1);
				return;
			}
			if (this.sync) this.deliver();
			else this.queue.push(1);
		},
		// Delivers queued landings one at a time, as separate updates. Returns how many.
		pump(max) {
			let n = 0;
			while (this.queue.length > 0 && (max === undefined || n < max)) {
				this.queue.shift();
				this.deliver();
				n++;
			}
			return n;
		},
		show() { this.deliver(); },
		hide() { browser.onParts({ bShowWidget: false }); },
	};

	const list = {
		entries: [],
		sel: 0,
		visible: true,
		disableInput: false,
		frozen: false,
		locked: false,
		feeds: 0,
		fill(entries) { this.entries = entries.slice(); this.sel = 0; },
		get entryCount() { return this.entries.length; },
		GetDataForEntry(i) { return this.entries[i]; },
		InitializeEntries(entries) { this.feeds++; if (this.locked) return; this.entries = entries.slice(); this.sel = 0; },
		get selectedIndex() { return this.sel; },
		set selectedIndex(v) {
			if (this.frozen) return;
			this.sel = v;
			palette.onListSelectionChanged();
		},
		get selectedEntry() { return this.entries[this.sel]; },
		addEventListener() {},
		// The game's own step: it wraps from the last row to the first unless the
		// player turned list wrap off, and it stands still while input is paused.
		wrap: true,
		MoveSelection(step) {
			const n = this.entries.length;
			if (n === 0 || this.disableInput) return;
			let to = this.sel + step;
			if (this.wrap) to = to < 0 ? n - 1 : (to > n - 1 ? 0 : to);
			else to = Math.max(0, Math.min(n - 1, to));
			if (to !== this.sel) this.selectedIndex = to;
		},
	};
	const palette = {
		ModuleEntries_mc: list,
		// Key presses and releases pass the list's parent on their way down to the list.
		keyHeard: null,
		keyUpHeard: null,
		addEventListener(type, fn, capture) {
			if (type === "keyDown" && capture === true) this.keyHeard = fn;
			if (type === "keyUp" && capture === true) this.keyUpHeard = fn;
		},
		removeEventListener(type, fn, capture) {
			if (type === "keyDown" && capture === true && this.keyHeard === fn) this.keyHeard = null;
			if (type === "keyUp" && capture === true && this.keyUpHeard === fn) this.keyUpHeard = null;
		},
		onListEntrySelected() { hub.send(game.upgrade ? "ShipEditor_SelectedUpgrade" : "ShipEditor_SelectedShipPart", { uFormID: list.selectedEntry.uFormID }); },
		onListSelectionChanged() { if (!list.visible) return; hub.send(game.upgrade ? "ShipEditor_PreviewUpgrade" : "ShipEditor_PreviewShipPart", { uFormID: list.selectedEntry.uFormID }); },
	};

	list.parent = palette;

	const makers = opt.makers || {};
	function callDll(kind, text) {
		dll.push({ kind, text: String(text) });
		if (kind === "cats") return opt.cats !== undefined ? opt.cats : "-";
		if (kind === "catsave") return "ok";
		if (kind === "partcache") return opt.partcache !== undefined ? opt.partcache : "-";
		if (kind === "partsave") return "ok";
		if (kind === "partkind") return "module";
		if (kind === "makerlist") return opt.makersReady === false && !world.makersReady ? "" : "-";
		if (kind === "catalog") return "";
		if (kind === "assign") {
			if (opt.assignReply !== undefined) return opt.assignReply;
			if (!opt.store) return "ok";
			// The toy plugin keeps what it is told, so a later maker request answers
			// with the stored row, as the real plugin's table does.
			const reply = ["ok"];
			for (const line of String(text).split("\n")) {
				// A carriage return ends a line early, as it did in the plugin's reader.
				const b = line.split("\r")[0].split("\t");
				const named = b.length >= 7 && b[0].indexOf("n:") === 0 && b[5].length > 0;
				if (b.length < 7 || (!/^[0-9]+$/.test(b[0]) && !named)) continue;
				if (b[6].indexOf("R") >= 0) {
					const back = (opt.shipped || {})[b[0]];
					if (back !== undefined) makers[b[0]] = back;
					else delete makers[b[0]];
					reply.push(b[0] + "\t" + (back !== undefined ? back : "\t\t\t"));
					continue;
				}
				const cur = (makers[b[0]] !== undefined ? makers[b[0]] : "\t\t\t").split("\t");
				if (b[6].indexOf("M") >= 0) cur[0] = b[1];
				if (b[6].indexOf("T") >= 0) cur[1] = b[2];
				if (b[6].indexOf("S") >= 0) cur[2] = b[3];
				if (b[6].indexOf("C") >= 0) cur[3] = b[4];
				makers[b[0]] = cur.join("\t");
				reply.push(b[0]);
			}
			return reply.length > 1 ? reply.join("\n") : "fail line";
		}
		if (kind === "makers") {
			if (opt.makersReady === false && !world.makersReady) return "";
			const out = [];
			for (const line of String(text).split("\n")) {
				const id = line.split("\t")[0];
				if (makers[id] !== undefined) out.push(id + "\t" + makers[id]);
				else if (opt.answerAll) out.push(id + "\t\t\t\t");
			}
			return out.join("\n");
		}
		return "";
	}

	const kit = {
		lrg: false,
		accent: 0,
		u: (v) => v,
		text: () => ({ text: "" }),
		put: (tf, raw) => { tf.text = String(raw).replace(/^\$/, ""); },
	};
	const host = { ModulePalette_mc: palette, BGSCodeObj: { hsbDll: callDll } };
	// The hub is a stub that carries the real openAssign and cardData; the rest of the hub draws.
	const hub = { openAssign: Hub.proto.openAssign, cardData: Hub.proto.cardData };
	Object.assign(hub, {
		kit,
		debugging: true,
		groupMode: "off",
		density: "compact",
		columnSets: {},
		dVariant: null,
		dModule: null,
		pills: { onFor: () => [], toggle() {}, clearTab() {} },
		note: (line) => { notes.push(String(line)); },
		send: (name, obj) => {
			sent.push({ name, obj });
			if (name === "ShipEditor_ChangeModuleCategory") game.change(obj.iCategoryOffset);
			if (name === "ShipEditor_SelectedShipPart" || name === "ShipEditor_SelectedUpgrade") game.placed.push(Number(obj.uFormID));
			if (name === "ShipEditor_PreviewShipPart" || name === "ShipEditor_PreviewUpgrade") game.previews.push(Number(obj.uFormID));
		},
		callDll,
		settle() { world.settles++; },
		// This stub runs a popup request at once. padWorld puts the hub's real later in
		// its place, which keeps the request until a frame runs.
		later: (fn) => { fn(); },
		holdFor() { world.holds++; },
		mark() {},
		frame: () => env.clock,
		hostClip: () => host,
		partCredits: () => 0,
		holdsPointer: () => false,
		endText() {},
		beginText() {},
		setSetting: (section, key, value) => { world.settings.push({ section, key, value: String(value) }); },
		saveSettings: () => { world.saves++; },
		openPop() {},
		closePop() {},
		pillsWarning: () => "",
		bannerWanted: () => false,
		groupsBy: () => false,
	});
	const browser = Browser.create();
	browser.__super = function (k) { this.kit = k; };
	browser.HsbBrowser(kit, hub);
	browser.visible = true;
	// Nothing is drawn under Node: a paint only clears the request.
	browser.paint = function () { this.dirty = false; };
	// What the browser has from HsbBox: nothing is on screen, so no control is found
	// and a pointer x is already the box's own x.
	browser.hitFor = () => null;
	browser.localX = (x) => x;
	hub.browser = browser;

	Object.assign(world, { game, list, palette, hub, browser });
	world.offsets = () => sent.filter((e) => e.name === "ShipEditor_ChangeModuleCategory").map((e) => e.obj.iCategoryOffset);
	world.calls = (kind) => dll.filter((e) => e.kind === kind);
	world.tiles = () => browser.gridTiles();
	world.gameTiles = () => browser.gridTiles().filter((t) => t.custom !== true);
	// Tiles of the ring the game offers now. A tab that is only known from a saved list
	// carries index -1 and is not one of them.
	world.ringTiles = () => browser.gridTiles().filter((t) => t.custom !== true && Number(t.index) >= 0);
	// Every form id a maker request named.
	world.askedIds = () => dll.filter((e) => e.kind === "makers").map((e) => e.text.split("\n").map((line) => line.split("\t")[0])).reduce((a, b) => a.concat(b), []);
	world.tile = (names) => browser.gridTiles().find((t) => t.custom !== true && names.indexOf(String(t.name)) >= 0);
	world.rowIds = () => browser.partRows().map((r) => String(r.id));
	world.shownIds = () => (browser.leaves || []).map((r) => String(r.id));
	world.reset = () => { sent.length = 0; dll.length = 0; notes.length = 0; game.placed.length = 0; game.previews.length = 0; list.feeds = 0; };
	return world;
}

// A ring as a modded game builds it: names the recipe list does not have, one label in
// capitals, and "Gear" where the old tile said "Landing Gear".
function modRing() {
	return [
		{ name: "Weapons", parts: [part(101, "Disruptor 3300 Alpha Beam")] },
		{ name: "Engines", parts: [part(201, "White Dwarf 1000"), part(202, "White Dwarf 2000")] },
		{ name: "Gear", parts: [part(301, "NG-10 Landing Gear"), part(302, "NG-20 Landing Gear")] },
		{ name: "Connectors", parts: [part(401, "Passage Module 1x1")] },
		{ name: "Antares Fulcrum Components", parts: [part(501, "Fulcrum Filter"), part(502, "Fulcrum Housing")] },
		{ name: "CARGO", parts: [part(601, "Galleon S201 Cargo Hold")] },
		{ name: "Habs", parts: [part(701, "Deimos Belly 2x1"), part(702, "Hab Door Insert")] },
	];
}

// The plugin's recipe index as the 0.44 base receives it: another order than the ring,
// labels rebuilt from editor ids, categories the ring does not have.
const RECIPE_INDEX = [
	"C\t0\t0\tCategory_ShipMod_Hab\tHabs\t2",
	"C\t1\t0\tCategory_ShipMod_Weapon\tWeapons\t1",
	"C\t2\t0\tCategory_ShipMod_Bay\tBays\t0",
	"C\t3\t0\tCategory_ShipMod_Gear\tLanding Gear\t2",
	"C\t4\t0\tCategory_ShipMod_Engine\tEngines\t2",
	"C\t5\t0\tCategory_ShipMod_Cargo\tCargo\t1",
	"C\t6\t0\tSSEO_Connector\tConnector\t1",
	"C\t7\t0\tDM_Antares_Filter\tAntares Fulcrum Filter\t2",
].join("\n");

// ---- 1. the lap and the index switch -----------------------------------------------------

for (const sync of [true, false]) {
	const mode = sync ? "answers inside the call" : "answers on a later update";
	scenario("lap on every palette show (game " + mode + ")", () => {
		const w = makeWorld({ tabs: modRing(), start: 2, sync });
		w.browser.applyIndex(RECIPE_INDEX);
		w.game.show();
		w.game.pump();
		const ring = modRing().map((t) => t.name);
		expect(same(w.offsets(), [1, 1, 1, 1, 1, 1, 1]), "first show: one +1 per tab, one ring trip (got " + JSON.stringify(w.offsets()) + ")");
		expect(w.game.index === 2, "the lap ends on the tab it started from (index " + w.game.index + ")");
		expect(same(w.ringTiles().map((t) => String(t.name)), ring), "tiles are the game's ring, in index order, with the game's names");
		expect(same(w.ringTiles().map((t) => Number(t.index)), [0, 1, 2, 3, 4, 5, 6]), "each tile carries the index the game reported");
		expect(same(w.rowIds(), ["301", "302"]), "the start tab's live list is built after the lap");
		expect(w.askedIds().indexOf("301") >= 0 && w.askedIds().indexOf("302") >= 0, "the open tab asks makers for its own parts (asked " + JSON.stringify(w.askedIds()) + ")");
		expect(w.list.feeds <= 1, "tabs the lap passes do not feed the game list (" + w.list.feeds + " feeds)");
		expect(w.gameTiles().filter((t) => t.active === true).length === 1 && String(w.gameTiles().find((t) => t.active === true).name) === "Gear", "the open tab's tile is the active one");

		// A second show with a weapon selected: the game builds a shorter ring.
		w.game.hide();
		w.reset();
		w.game.tabs = [modRing()[0], { name: "Ballistic", parts: [part(111, "Dangan 6000 Autocannon")] }, { name: "Missiles", parts: [part(121, "Atlatl 270A Missile Launcher")] }];
		w.game.index = 0;
		w.game.show();
		w.game.pump();
		expect(same(w.offsets(), [1, 1, 1]), "second show: the lap runs again (got " + JSON.stringify(w.offsets()) + ")");
		expect(same(w.ringTiles().map((t) => String(t.name)), ["Weapons", "Ballistic", "Missiles"]), "tiles follow the ring of the new show");
		const gearNow = w.gameTiles().find((t) => String(t.name) === "Gear");
		expect(gearNow !== undefined && Number(gearNow.index) < 0, "a tab listed earlier that is not on this ring keeps a tile for its saved list");
	});

	scenario("tile press switches by reported index (game " + mode + ")", () => {
		const w = makeWorld({ tabs: modRing(), start: 6, sync });
		w.browser.applyIndex(RECIPE_INDEX);
		w.game.show();
		w.game.pump();
		w.reset();
		// Habs is open (index 6). Gear is index 2 on the ring and index 3 in the recipe list.
		const gear = w.tile(["Gear", "Landing Gear"]);
		expect(gear !== undefined, "a tile for the game's Gear tab exists");
		w.browser.onAct("cat", String(gear.id));
		w.game.pump();
		expect(same(w.offsets(), [-4]), "one offset: target index 2 minus open index 6 (got " + JSON.stringify(w.offsets()) + ")");
		expect(w.game.index === 2, "the game is on Gear (index " + w.game.index + ")");
		expect(same(w.rowIds(), ["301", "302"]), "the list shows Gear's parts");
		expect(String(w.browser.jumpHint || "") === "", "no \"could not open\" hint");

		// A tab only the game names (a mod category).
		w.reset();
		const mod = w.tile(["Antares Fulcrum Components"]);
		expect(mod !== undefined, "a tile for the mod tab exists under the game's name");
		w.browser.onAct("cat", String(mod.id));
		w.game.pump();
		expect(same(w.offsets(), [2]), "one offset to the mod tab: 4 minus 2 (got " + JSON.stringify(w.offsets()) + ")");
		expect(same(w.rowIds(), ["501", "502"]), "the list shows the mod tab's parts");
	});
}

scenario("two tabs with one name stay two tiles, told apart by index", () => {
	const tabs = [
		{ name: "Habs", parts: [part(1, "Hab A")] },
		{ name: "Structural", parts: [part(2, "Wing Port"), part(3, "Wing Starboard")] },
		{ name: "Engines", parts: [part(4, "Engine A")] },
		{ name: "Structural", parts: [part(5, "Nose A"), part(6, "Nose B"), part(7, "Nose C")] },
	];
	const w = makeWorld({ tabs, start: 0 });
	w.game.show();
	const twins = w.gameTiles().filter((t) => String(t.name) === "Structural");
	expect(twins.length === 2, "both Structural tabs have a tile (" + twins.length + ")");
	w.reset();
	w.browser.onAct("cat", String(twins[1].id));
	expect(same(w.offsets(), [3]) && same(w.rowIds(), ["5", "6", "7"]), "the second tile opens the second tab (offsets " + JSON.stringify(w.offsets()) + ", rows " + JSON.stringify(w.rowIds()) + ")");
});

scenario("the lap is bounded", () => {
	// A game that stops answering in the middle of the lap.
	const w = makeWorld({ tabs: modRing(), start: 0, sync: false });
	w.game.show();
	w.game.pump(2);
	w.game.silent = true;
	w.game.pump();
	const before = w.offsets().length;
	w.env.clock = 1000;
	expect(w.browser.checkLoadingCap(w.env.clock) === true, "the stall guard waits inside the cap");
	w.env.clock = 4000 + 4001;
	expect(w.browser.checkLoadingCap(w.env.clock) === false, "the stall guard ends the lap at the cap");
	expect(w.offsets().length === before, "no step is sent after the stall");
	expect(w.rowIds().length > 0, "the open tab is built after a stalled lap (" + w.rowIds().length + " rows)");
	expect(w.browser.checkLoadingCap(w.env.clock + 10) === false, "nothing keeps the frame listener after that");

	// A ring that never comes back to the start index: the index grows on every step.
	const endless = [];
	for (let i = 0; i < 2000; i++) endless.push({ name: "Tab " + i, index: i, parts: [part(9000 + i, "Part " + i)] });
	const e = makeWorld({ tabs: endless, start: 0 });
	e.game.show();
	expect(e.offsets().length > 0 && e.offsets().length <= 512, "a lap takes at most 512 steps (" + e.offsets().length + ")");

	// A ring that the game keeps rebuilding: the same index comes back under new names.
	const shifty = makeWorld({ tabs: modRing(), start: 0 });
	const base = shifty.game.change.bind(shifty.game);
	let renames = 0;
	shifty.game.change = function (offset) {
		renames++;
		this.tabs = modRing().map((t, i) => ({ name: t.name + " v" + renames, parts: t.parts }));
		base(offset);
	};
	shifty.game.show();
	const laps = shifty.notes.filter((n) => n.indexOf("CATEGORIES lap start") === 0).length;
	expect(laps >= 1 && laps <= 3, "a ring that keeps changing starts at most three laps in one show (" + laps + ")");
	expect(shifty.offsets().length <= 3 * 8, "and the steps stay bounded (" + shifty.offsets().length + ")");
});

scenario("a ring of one tab, and upgrade mode, start no lap", () => {
	const one = makeWorld({ tabs: [{ name: "Habs", parts: [part(1, "Hab A")] }], start: 0 });
	one.game.show();
	expect(one.offsets().length === 0 && same(one.rowIds(), ["1"]), "one tab: no category event, the list is built");
	const up = makeWorld({ tabs: modRing(), start: 0 });
	up.game.upgrade = true;
	up.game.show();
	expect(up.offsets().length === 0 && same(up.rowIds(), ["101"]), "upgrade mode: no category event, the list is built");
});

scenario("a ring that changed under a tile press: one lap, then the press again", () => {
	const w = makeWorld({ tabs: modRing(), start: 0 });
	w.game.show();
	w.reset();
	// The game now offers a shorter ring (a module was selected on the ship) and Habs
	// sits at another index, but the movie was not told.
	w.game.tabs = [modRing()[0], modRing()[6], modRing()[1]];
	w.game.index = 0;
	const habs = w.tile(["Habs"]);
	w.browser.onAct("cat", String(habs.id));
	// The stale offset (6) wraps onto the tab the press left, which reads as an echo. No
	// landing follows, so the Loading cap settles it.
	w.env.clock += 4001;
	w.browser.checkLoadingCap(w.env.clock);
	expect(w.game.index === 1 && same(w.rowIds(), ["701", "702"]), "the press still ends on Habs (index " + w.game.index + ", rows " + JSON.stringify(w.rowIds()) + ")");
	expect(same(w.ringTiles().map((t) => String(t.name)), ["Weapons", "Habs", "Engines"]), "the tiles follow the new ring");
	// A tab the new ring does not have: the press ends with the hint, on a real tab.
	const w2 = makeWorld({ tabs: modRing(), start: 0 });
	w2.game.show();
	w2.game.tabs = [modRing()[0], modRing()[1], modRing()[2]];
	w2.game.index = 0;
	const cargo = w2.tile(["CARGO"]);
	w2.reset();
	w2.browser.onAct("cat", String(cargo.id));
	expect(String(w2.browser.jumpHint || "").indexOf("CARGO is not offered for the selected part") === 0, "a tab that left the ring gives the hint (" + w2.browser.jumpHint + ")");
	expect(w2.rowIds().length > 0 && same(w2.rowIds(), w2.game.tabs[w2.game.index].parts.map((p) => String(p.id))), "and the list is the game's list for the tab it stands on");
	expect(w2.offsets().length <= 1 + 3 + 1, "with a bounded number of steps (" + w2.offsets().length + ")");
});

// ---- 2. the tile shows the live list -----------------------------------------------------

scenario("a tile shows the game's live list, not a saved one", () => {
	const tabs = modRing();
	const w = makeWorld({ tabs, start: 6 });
	w.browser.applyIndex(RECIPE_INDEX);
	w.game.show();
	// Engines was listed once with two parts, so a saved list for it exists.
	w.browser.onAct("cat", String(w.tile(["Engines"]).id));
	w.browser.onAct("cat", String(w.tile(["Habs"]).id));
	// The game now offers more engines (a new vendor, a level).
	tabs[1].parts.push(part(203, "White Dwarf 3000"), part(204, "White Dwarf 3015"));
	w.reset();
	w.browser.onAct("cat", String(w.tile(["Engines"]).id));
	expect(w.offsets().length === 1, "the press asks the game for the tab (" + w.offsets().length + " category events)");
	expect(same(w.rowIds(), ["201", "202", "203", "204"]), "the list is what the game lists now (" + JSON.stringify(w.rowIds()) + ")");
	expect(w.shownIds().length === 4 && w.shownIds().every((id) => id.indexOf("find:") !== 0), "every shown row is a game row that can be placed (" + JSON.stringify(w.shownIds()) + ")");
	expect(String(w.browser.browseTab || "") === "", "no saved view stands in for the tab");
});

// ---- 3. type from the tab ----------------------------------------------------------------

scenario("a part's type comes from its tab when the maker list has none", () => {
	const tabs = [
		{ name: "Connectors", parts: [part(1, "Passage Module 1x1")] },
		{ name: "Antares Fulcrum Components", parts: [part(2, "Fulcrum Filter")] },
		{ name: "Thrusters", parts: [part(3, "Side Thruster")] },
		{ name: "Mod [Acme]", parts: [part(4, "Acme Widget")] },
		{ name: "Habs [Deimos]", parts: [part(5, "Deimos Belly 2x1")] },
		{ name: "Weapons (Laser)", parts: [part(6, "Disruptor 3300 Alpha Beam")] },
		{ name: "CARGO", parts: [part(7, "Galleon S201 Cargo Hold")] },
		{ name: "Large Elevators", parts: [part(8, "Elevator 3x3")] },
		{ name: "Gear", parts: [part(9, "NG-10 Landing Gear", {})] },
	];
	const want = ["Connectors", "Antares Fulcrum Components", "Thruster", "Mod", "Hab", "Weapon", "Cargo", "Large Elevators", "Landing Gear"];
	const w = makeWorld({ tabs, start: 0, makers: { 9: "Nova Galactic\tLanding Gear\t\t" } });
	w.game.show();
	for (let i = 0; i < tabs.length; i++) {
		if (i > 0) w.browser.onAct("tab", 1);
		const row = w.browser.partRows()[0];
		expect(row !== undefined && String(row.partType) === want[i], "\"" + tabs[i].name + "\" gives type \"" + want[i] + "\" (got \"" + (row ? row.partType : "no row") + "\")");
	}
	// A saved row gets the same fallback from the tab it was listed on.
	const saved = w.browser.poolRow({ id: "2", name: "Fulcrum Filter", stat1: 0, variants: 1, disabled: false }, "Antares Fulcrum Components", 0);
	expect(String(saved.partType) === "Antares Fulcrum Components", "a saved row is typed by its tab too (got \"" + saved.partType + "\")");
	const savedKnown = w.browser.poolRow({ id: "3", name: "Side Thruster", stat1: 0, variants: 1, disabled: false }, "Thrusters", 0);
	expect(String(savedKnown.partType) === "Thruster", "a saved row on a known tab gets the table's type (got \"" + savedKnown.partType + "\")");
});

scenario("maker answers: kept for the visit, asked again once when they came too early", () => {
	const tabs = [
		{ name: "Shields [Acme]", parts: [part(1, "Bulwark 100"), part(2, "Deimos Guardian 200")] },
		{ name: "Habs", parts: [part(3, "Door Insert A"), part(4, "Door Insert B")] },
	];
	// The plugin answers every asked id; parts 3 and 4 have no maker anywhere. Part 1
	// was moved to a category with no maker, which the user file stores as "Unsorted".
	const w = makeWorld({ tabs, start: 0, answerAll: true, makers: { 1: "Unsorted\tShield\t\t", 2: "Deimos\tShield\t\t" } });
	w.game.show();
	const first = w.browser.partRows().find((r) => String(r.id) === "1");
	expect(first !== undefined && String(first.maker) === "Acme", "the \"Unsorted\" placeholder is no maker: the tab's bracket names the part (got \"" + (first ? first.maker : "") + "\")");
	w.browser.onAct("tab", 1);
	w.reset();
	w.browser.onAct("tab", 1);
	w.browser.onAct("tab", 1);
	expect(w.askedIds().length === 0, "a part that was answered is not asked again in the visit (asked " + JSON.stringify(w.askedIds()) + ")");
	const door = w.browser.partRows().find((r) => String(r.id) === "3");
	expect(door !== undefined && String(door.maker) === "Unsorted" && String(door.partType) === "Hab", "a part nothing names is in the Unsorted group with its tab's type");

	// The first list of a visit arrives before the plugin has read its maker files.
	const early = makeWorld({ tabs: [{ name: "Habs", parts: [part(5, "Hab Cross Brace")] }], start: 0, makersReady: false, makers: { 5: "Nova Galactic\tHab\t\t" } });
	early.game.show();
	expect(String(early.browser.partRows()[0].maker) === "Unsorted", "before the maker files are read the part has no maker");
	early.makersReady = true;
	early.reset();
	early.browser.learn({ bShowWidget: true, sModuleName: "Hab Cross Brace", aStats: [] });
	expect(String(early.browser.partRows()[0].maker) === "Nova Galactic", "once they are read, the next module card names the part without a tab change (got \"" + early.browser.partRows()[0].maker + "\")");
	early.reset();
	early.browser.learn({ bShowWidget: true, sModuleName: "Hab Cross Brace", aStats: [] });
	expect(early.calls("makers").length === 0 && early.calls("makerlist").length === 0, "and nothing is asked on the cards after that");

	// The cache can finish after the first ask, with no later module card.
	const poked = makeWorld({ tabs: [{ name: "Habs", parts: [part(5, "Hab Cross Brace")] }], start: 0, makersReady: false, makers: { 5: "Nova Galactic\tHab\t\t" } });
	poked.game.show();
	expect(poked.browser.makersLate === true, "an empty maker reply arms the late ask");
	poked.makersReady = true;
	poked.reset();
	poked.browser.makersReady();
	expect(String(poked.browser.partRows()[0].maker) === "Nova Galactic", "the cache poke names the part without a module card (got \"" + poked.browser.partRows()[0].maker + "\")");
	expect(poked.browser.makersLate === false, "the poke clears the late flag");
	poked.reset();
	poked.browser.makersReady();
	expect(poked.calls("makers").length === 0, "a second poke does not ask again");
});

scenario("a partial maker reply keeps unanswered ids waiting for the cache poke", () => {
	const makers = { 5: "Nova Galactic\tHab\t\t" };
	const w = makeWorld({ tabs: [{ name: "Habs", parts: [part(5, "Hab A"), part(6, "Hab B")] }], start: 0, makers });
	w.game.show();
	const named = w.browser.partRows().find((r) => String(r.id) === "5");
	const waiting = w.browser.partRows().find((r) => String(r.id) === "6");
	expect(named !== undefined && String(named.maker) === "Nova Galactic", "a cached id is named from the partial reply");
	expect(waiting !== undefined && String(waiting.maker) === "Unsorted", "an id the reply left out stays unnamed");
	expect(w.browser.makersLate === true, "the missing id keeps the late ask armed");
	w.reset();
	w.browser.makersReady();
	expect(w.browser.makersLate === true, "a poke before the missing id is cached leaves the late ask armed");
	makers[6] = "Deimos\tHab\t\t";
	w.reset();
	w.browser.makersReady();
	const filled = w.browser.partRows().find((r) => String(r.id) === "6");
	expect(filled !== undefined && String(filled.maker) === "Deimos", "the poke fills the id that was missing (got \"" + (filled && filled.maker) + "\")");
	expect(w.browser.makersLate === false, "the late flag clears once every asked id is answered");
	w.reset();
	w.browser.makersReady();
	expect(w.calls("makers").length === 0, "a later poke does not ask again");
});

scenario("Assign saves a part that has no maker", () => {
	const env = harness.baseEnv({});
	env.HsbPillModel = { trim: (t) => String(t).replace(/^\s+|\s+$/g, "") };
	env.HorizonShipBuilder = { MAKER_NAME_CAP: 64 };
	const Assign = harness.loadClass(path.join(asDir, "HsbAssign.as"), env);
	const saved = [];
	const notes = [];
	const box = Assign.create();
	box.hsb = {
		note: (line) => { notes.push(line); },
		closePop() {},
		browser: Object.assign({
			customMakerNames: () => [],
			categoryChoices: () => ["Habs", "Connectors"],
			customCategoryNames: () => ["Favorites"],
			saveAssign: (lines) => { saved.push(lines[0]); return true; },
		}, lineKit()),
	};
	box.paint = function () {};
	// A part of the Unsorted group on a tab a mod added, moved to a custom category.
	box.applyRow({ id: "77", name: "Passage Module 1x1", maker: "Unsorted", partType: "Connectors", subtype: "", category: "Favorites" });
	box.write(false);
	const bits = saved.length > 0 ? saved[0].split("\t") : [];
	expect(saved.length === 1, "the part is saved without a maker (" + (notes.join("; ") || "no note") + ")");
	expect(bits.length === 7 && bits[0] === "77" && bits[1] === "" && bits[6] === "TSC", "the line sets type, tag and category and leaves the maker alone (" + JSON.stringify(bits) + ")");
	expect(bits[2] === "Connectors" && bits[4] === "Favorites", "the type from the tab and the category are kept (" + JSON.stringify(bits) + ")");
	// A part with a maker is written as before.
	saved.length = 0;
	box.applyRow({ id: "78", name: "Deimos Belly 2x1", maker: "Deimos", partType: "Hab", subtype: "", category: "" });
	box.write(false);
	expect(saved.length === 1 && saved[0].split("\t")[1] === "Deimos" && saved[0].split("\t")[6] === "MTSC", "a part with a maker is written with every field, as before");
});

scenario("the movie classes convert", () => {
	const env = harness.baseEnv({});
	const browser = harness.loadClass(path.join(asDir, "HsbBrowser.as"), env);
	const assign = harness.loadClass(path.join(asDir, "HsbAssign.as"), env);
	expect(browser.failed.length === 0, "every method of HsbBrowser.as is read (" + browser.failed.join(", ") + ")");
	expect(assign.failed.length === 0, "every method of HsbAssign.as is read (" + assign.failed.join(", ") + ")");
});

// ---- 4. placement by the pressed form id -------------------------------------------------

scenario("a press places the pressed part", () => {
	const tabs = [
		{ name: "Structural", parts: [part(11, "Wing Port"), part(12, "Wing Port"), part(13, "Nose Cap")] },
		{ name: "Habs", parts: [part(21, "Hab A")] },
	];
	const w = makeWorld({ tabs, start: 0 });
	w.game.show();
	w.reset();
	w.browser.onAct("leaf", "12");
	expect(same(w.game.placed, [12]), "a normal press places the pressed form id (placed " + JSON.stringify(w.game.placed) + ")");

	// The game list does not follow the selection (it stays on its first entry).
	w.reset();
	w.list.frozen = true;
	w.browser.onAct("leaf", "13");
	expect(same(w.game.placed, [13]), "the game list did not follow: the pressed part is still the one placed (placed " + JSON.stringify(w.game.placed) + ")");
	w.list.frozen = false;

	// The game list no longer holds the pressed part and takes no new feed.
	w.reset();
	w.list.fill([{ uFormID: 11, text: "Wing Port" }, { uFormID: 13, text: "Nose Cap" }]);
	w.list.locked = true;
	w.browser.onAct("leaf", "12");
	expect(same(w.game.placed, [12]), "the game list lost the row: the pressed part is still the one placed (placed " + JSON.stringify(w.game.placed) + ")");
	w.list.locked = false;

	// A hover that the game list cannot follow previews the hovered part, not another.
	w.game.hide();
	w.game.show();
	w.reset();
	w.list.fill([{ uFormID: 11, text: "Wing Port" }, { uFormID: 13, text: "Nose Cap" }]);
	w.list.locked = true;
	w.browser.selectPart("12");
	expect(w.game.previews.length > 0 && w.game.previews[w.game.previews.length - 1] === 12, "a hover the game list cannot follow previews the hovered form id (previews " + JSON.stringify(w.game.previews) + ")");

	// Upgrade mode goes through the game's own handler only: an entry the upgrade list
	// does not stand on is not applied in another's stead.
	const up = makeWorld({ tabs, start: 0 });
	up.game.upgrade = true;
	up.game.show();
	up.reset();
	up.browser.onAct("leaf", "12");
	expect(same(up.game.placed, [12]), "upgrade mode: a normal press applies the pressed entry (applied " + JSON.stringify(up.game.placed) + ")");
	up.reset();
	up.list.frozen = true;
	up.browser.onAct("leaf", "13");
	expect(up.game.placed.length === 0, "upgrade mode: when the list did not follow, no other entry is applied (applied " + JSON.stringify(up.game.placed) + ")");
});

scenario("a saved part the game is not listing is not placed", () => {
	const tabs = [
		{ name: "Habs", parts: [part(21, "Hab A"), part(22, "Hab B")] },
		{ name: "Engines", parts: [part(31, "Engine A"), part(32, "Engine B")] },
	];
	const w = makeWorld({ tabs, start: 0, cats: "C\tFavorites", makers: { 32: "Slayton Aerospace\tEngine\t\tFavorites", 22: "Deimos\tHab\t\tFavorites" } });
	w.game.show();
	// Engine B was listed once and moved to the player's category. Then the vendor
	// stopped selling it.
	w.browser.onAct("cat", String(w.tile(["Engines"]).id));
	w.browser.onAct("cat", String(w.tile(["Habs"]).id));
	tabs[1].parts.pop();
	w.browser.onAct("cat", "Favorites");
	const row = w.shownIds().find((id) => id.indexOf("find:") === 0);
	expect(row !== undefined, "the custom category lists the saved part from the other tab (" + JSON.stringify(w.shownIds()) + ")");
	w.reset();
	w.browser.onAct("leaf", String(row));
	expect(w.game.index === 1, "the press opens the part's own tab (index " + w.game.index + ")");
	expect(w.game.placed.length === 0, "a part the game does not list is not placed (placed " + JSON.stringify(w.game.placed) + ")");
	expect(String(w.browser.jumpHint || "").indexOf("is not offered here") > 0, "the panel says so (" + w.browser.jumpHint + ")");

	// The same press for a part the game does list selects and places exactly that id.
	const w2 = makeWorld({ tabs: [tabs[0], { name: "Engines", parts: [part(31, "Engine A"), part(32, "Engine B")] }], start: 0, cats: "C\tFavorites", makers: { 32: "Slayton Aerospace\tEngine\t\tFavorites" } });
	w2.game.show();
	w2.browser.onAct("cat", String(w2.tile(["Engines"]).id));
	w2.browser.onAct("cat", String(w2.tile(["Habs"]).id));
	w2.browser.onAct("cat", "Favorites");
	const row2 = w2.shownIds().find((id) => id.indexOf("find:") === 0);
	w2.reset();
	w2.browser.onAct("leaf", String(row2));
	expect(same(w2.game.placed, [32]), "a saved part the game lists is placed by its own id (placed " + JSON.stringify(w2.game.placed) + ")");
});

// ---- 5. Assign follows the card ----------------------------------------------------------

scenario("Assign opens for the part the card shows", () => {
	const tabs = [
		{ name: "Structural", parts: [part(11, "Alpha Wing"), part(12, "Beta Wing"), part(13, "Port Fin"), part(14, "Port Fin")] },
		{ name: "Habs", parts: [part(21, "Hab A")] },
	];
	const w = makeWorld({ tabs, start: 0 });
	w.game.show();
	// The list's own selection is its first row. The card shows another part of this tab.
	w.hub.dModule = { bShowWidget: true, sModuleName: "Beta Wing" };
	w.hub.openAssign();
	expect(w.assignOpened.length === 1 && String(w.assignOpened[0].id) === "12", "the card shows Beta Wing: Assign opens for Beta Wing (" + (w.assignOpened.length ? w.assignOpened[w.assignOpened.length - 1].id : "not opened") + ")");

	// The card shows a module selected on the ship that no list names: Assign opens
	// for that module, known by its name, and for no listed part.
	w.assignOpened.length = 0;
	w.hub.dModule = { bShowWidget: true, sModuleName: "Reactor 104D" };
	w.reset();
	expect(w.browser.assignTarget() !== null && w.calls("makers").length === 0, "the card's ASSIGN is live for a module no list names, and painting the card asks the plugin nothing");
	w.hub.openAssign();
	const byName = w.assignOpened[0];
	expect(w.assignOpened.length === 1 && String(byName.id) === "n:reactor 104d" && String(byName.name) === "Reactor 104D", "Assign opens for that module under its name key (" + w.assignOpened.map((r) => r.id).join(",") + ")");
	expect(typeof byName.assignNote === "string" && byName.assignNote.indexOf("saved under its name") > 0 && byName.twins === undefined, "and the panel is told to say it is saved under its name");
	const asked = w.calls("makers").map((c) => c.text);
	expect(same(asked, ["n:reactor 104d\tReactor 104D"]), "the press that opens the panel asks the plugin once what that name has saved (" + JSON.stringify(asked) + ")");
	expect(w.notes.some((n) => n === "ASSIGN open id=name pick=" + w.browser.pickSource() + " same=1") && w.notes.join("\n").indexOf("Reactor") < 0, "the log says how the part is known and never its name");

	// Two parts share a name: the one the player picked is the target.
	w.assignOpened.length = 0;
	w.browser.selectPart("14");
	w.hub.dModule = { bShowWidget: true, sModuleName: "Port Fin" };
	w.hub.openAssign();
	expect(w.assignOpened.length === 1 && String(w.assignOpened[0].id) === "14", "two parts named alike: Assign opens for the picked one (" + (w.assignOpened.length ? w.assignOpened[0].id : "not opened") + ")");

	// Two parts share a name and neither was picked: the module is one of them, so
	// the panel opens for both and says so. Nothing is guessed.
	const w2 = makeWorld({ tabs, start: 0, store: true });
	w2.game.show();
	w2.hub.dModule = { bShowWidget: true, sModuleName: "Port Fin" };
	w2.hub.openAssign();
	const both = w2.assignOpened[0];
	expect(w2.assignOpened.length === 1 && same(both.twins, ["13", "14"]) && String(both.name) === "Port Fin", "two parts named alike and none picked: Assign opens for both (" + JSON.stringify(both && both.twins) + ")");
	expect(String(both.assignNote).indexOf("2 parts have this name.") === 0, "and the panel is told to say that a save changes both (" + both.assignNote + ")");
	expect(w2.notes.some((n) => n.indexOf("ASSIGN open id=form ") === 0 && / same=2$/.test(n)), "the log has the count");
	const lines = w2.browser.assignLines(both, "Deimos", "Structural", "Fins", "", "MTSC");
	expect(lines.length === 2 && lines[0].split("\t")[0] === "13" && lines[1].split("\t")[0] === "14" && lines.every((l) => l.split("\t")[5] === "Port Fin"), "a save writes one line per part, each by its own form id (" + JSON.stringify(lines.map((l) => l.split("\t")[0])) + ")");
	expect(w2.browser.saveAssign(lines) === true, "the save is stored");
	const fins = w2.browser.partRows().filter((r) => String(r.name) === "Port Fin");
	expect(fins.length === 2 && fins.every((r) => String(r.maker) === "Deimos" && String(r.subtype) === "Fins"), "and both rows show it (" + fins.map((r) => r.maker + "/" + r.subtype).join(", ") + ")");
	const others = w2.browser.partRows().filter((r) => String(r.name) !== "Port Fin");
	expect(others.every((r) => String(r.maker) !== "Deimos"), "no other part is touched");
	// A list row is one line, as before.
	expect(w2.browser.assignLines(fins[0], "", "", "", "", "R").length === 1, "a row of the list is still one line");
	// Reset from the panel: the row is resolved again and shows what the reset left.
	expect(w2.browser.saveAssign(w2.browser.assignLines(both, "", "", "", "", "R")) === true, "a reset is stored for both");
	const again = w2.browser.assignRefresh(both);
	expect(again !== both && same(again.twins, ["13", "14"]) && String(again.maker) !== "Deimos", "after the reset the panel's row is the same parts, without the maker (" + again.maker + ")");
	const plain = { id: "12", name: "Beta Wing" };
	expect(w2.browser.assignRefresh(plain) === plain, "a row of the list is left as it is");
	// The same name on the open list once and on a saved list once: the open list's
	// part, as before (the game narrows its list to the module selected on the ship).
	const twoTabs = [
		{ name: "Structural", parts: [part(11, "Alpha Wing"), part(13, "Port Fin")] },
		{ name: "Habs", parts: [part(21, "Hab A"), part(22, "Port Fin")] },
	];
	const w5 = makeWorld({ tabs: twoTabs, start: 0 });
	w5.game.show();
	w5.browser.onAct("tab", 1);
	w5.browser.onAct("tab", 1);
	w5.hub.dModule = { bShowWidget: true, sModuleName: "Port Fin" };
	w5.hub.openAssign();
	expect(w5.assignOpened.length === 1 && w5.assignOpened[0].twins === undefined && String(w5.assignOpened[0].id) === "13", "one part of that name on the open list: that part, as before (" + w5.assignOpened.map((r) => r.id).join(",") + ")");
	w5.assignOpened.length = 0;
	w5.hub.dModule = { bShowWidget: true, sModuleName: "Hab A" };
	w5.hub.openAssign();
	expect(w5.assignOpened.length === 1 && String(w5.assignOpened[0].id) === "21" && w5.assignOpened[0].assignNote === undefined, "one part of that name on a saved list only: that part by its form id, with no note");

	// A card with no part name has nothing to assign.
	w5.assignOpened.length = 0;
	w5.hub.dModule = { bShowWidget: true, sModuleName: "" };
	w5.hub.openAssign();
	w5.hub.dModule = { bShowWidget: false, sModuleName: "Alpha Wing" };
	w5.hub.openAssign();
	expect(w5.assignOpened.length === 0 && w5.browser.assignTarget() === null, "a card with no name, or a hidden one, opens nothing");

	// The card shows a module picked on the ship whose tab is not the open one. Its
	// tab was listed earlier, so the saved lists name it: Assign opens for its form id.
	const w4 = makeWorld({ tabs, start: 0 });
	w4.game.show();
	w4.browser.onAct("tab", 1);
	w4.browser.onAct("tab", 1);
	w4.hub.dModule = { bShowWidget: true, sModuleName: "Hab A" };
	w4.hub.openAssign();
	expect(w4.assignOpened.length === 1 && String(w4.assignOpened[0].id) === "21", "the card shows a part of another tab: Assign opens for that part (" + (w4.assignOpened.length ? w4.assignOpened[0].id : "not opened") + ")");

	// A press places a part and the palette closes: the record is still that part.
	const w3 = makeWorld({ tabs, start: 0 });
	w3.game.show();
	w3.browser.onAct("leaf", "12");
	w3.game.hide();
	w3.hub.dModule = { bShowWidget: true, sModuleName: "Beta Wing" };
	w3.hub.openAssign();
	expect(w3.assignOpened.length === 1 && String(w3.assignOpened[0].id) === "12", "after a press and the palette closing, Assign still opens for the placed part (" + (w3.assignOpened.length ? w3.assignOpened[0].id : "not opened") + ")");
});

// ---- the owner's own categories stay -----------------------------------------------------

scenario("custom categories sit beside the game's tabs", () => {
	const w = makeWorld({ tabs: modRing(), start: 0, cats: "T\tOld Tab\nT\tAnother Old Tab\nC\tFavorites\nC\tTest", makers: { 201: "Slayton Aerospace\tEngine\t\tFavorites" } });
	w.game.show();
	const names = w.tiles().map((t) => String(t.name));
	expect(names.indexOf("Favorites") >= 0 && names.indexOf("Test") >= 0, "the player's categories are tiles (" + names.join(", ") + ")");
	expect(names.indexOf("Old Tab") < 0, "tab names an earlier version stored are not tiles");
	expect(names.indexOf("Favorites") > names.indexOf("Habs"), "the player's categories come after the game's tabs");
	w.browser.onAct("cat", String(w.tile(["Engines"]).id));
	w.browser.onAct("cat", "Favorites");
	expect(w.shownIds().length === 1, "a custom category shows the parts assigned to it (" + JSON.stringify(w.shownIds()) + ")");
	w.reset();
	w.browser.addCustom("Racing");
	const save = w.calls("catsave");
	expect(save.length === 1 && save[0].text === "C\tFavorites\nC\tTest\nC\tRacing\n", "a new category is saved with the custom lines only (" + JSON.stringify(save.map((s) => s.text)) + ")");
});

// ---- 6. the review fixes -----------------------------------------------------------------

// Rings whose tabs share one name. The reported indices are consecutive in the first
// set and have gaps in the second; with gaps the toy game adds the offset to the index.
function sameNameRing(indices) {
	const lists = [
		[part(2, "Wing Port"), part(3, "Wing Starboard")],
		[part(5, "Nose A"), part(6, "Nose B"), part(7, "Nose C")],
		[part(8, "Tail A")],
	];
	return indices.map((index, i) => ({ name: "Structural", index, parts: lists[i] }));
}

for (const sync of [true, false]) {
	const mode = sync ? "answers inside the call" : "answers on a later update";
	for (const indices of [[0, 1], [4, 11], [2, 5, 9]]) {
		scenario("tabs that all share the open tab's name are lapped, indices " + JSON.stringify(indices) + " (game " + mode + ")", () => {
			const w = makeWorld({ tabs: sameNameRing(indices), start: 0, sync, byIndex: true });
			w.game.show();
			w.game.pump();
			const n = indices.length;
			expect(same(w.offsets(), indices.map(() => 1)), "one +1 tells the tabs apart and the lap goes on from it: " + n + " steps in all (got " + JSON.stringify(w.offsets()) + ")");
			expect(same(w.ringTiles().map((t) => Number(t.index)), indices), "every tab has a tile with its reported index (" + JSON.stringify(w.ringTiles().map((t) => Number(t.index))) + ")");
			expect(w.game.index === 0 && same(w.rowIds(), ["2", "3"]), "the lap ends on the tab it started from, and that tab is built (index " + w.game.index + ", rows " + JSON.stringify(w.rowIds()) + ")");
			expect(w.notes.filter((line) => line.indexOf("CATEGORIES probe") === 0).length === 1 && w.notes.some((line) => line.indexOf("CATEGORIES lap end closed tabs=" + n) === 0), "one probe, then a closed lap");
			expect(w.browser.lap == null && w.browser.checkLoadingCap(w.env.clock + 10) === false, "nothing is left running");
			// The second tab is reached by its tile.
			w.reset();
			const second = w.ringTiles()[1];
			w.browser.onAct("cat", String(second.id));
			w.game.pump();
			expect(same(w.offsets(), [indices[1] - indices[0]]) && same(w.rowIds(), ["5", "6", "7"]), "the second tile opens the second tab (offsets " + JSON.stringify(w.offsets()) + ", rows " + JSON.stringify(w.rowIds()) + ")");
		});
	}

	scenario("a ring of one tab that names itself as its neighbors takes one step and no lap (game " + mode + ")", () => {
		const w = makeWorld({ tabs: [{ name: "Habs", index: 7, parts: [part(1, "Hab A"), part(2, "Hab B")] }], start: 0, sync, selfNeighbors: true });
		w.game.show();
		expect(same(w.rowIds(), ["1", "2"]) && w.browser.lap == null, "the tab is built at once, with no \"Scanning parts...\" (rows " + JSON.stringify(w.rowIds()) + ")");
		w.game.pump();
		expect(same(w.offsets(), [1]), "exactly one +1 is sent (got " + JSON.stringify(w.offsets()) + ")");
		expect(same(w.rowIds(), ["1", "2"]) && w.browser.lap == null && w.ringTiles().length === 1, "the same index came back: one tab, one tile, no lap");
		expect(w.notes.every((line) => line.indexOf("CATEGORIES lap start") !== 0), "no lap was started");
		expect(w.browser.checkLoadingCap(w.env.clock + 10) === false, "nothing keeps the frame listener");
		// Later lists of the same show send nothing more.
		w.game.show();
		w.game.pump();
		expect(same(w.offsets(), [1]), "a later list of the same show sends no second step (got " + JSON.stringify(w.offsets()) + ")");
	});
}

scenario("a ring of one tab whose step gets no answer waits for nothing", () => {
	const w = makeWorld({ tabs: [{ name: "Habs", index: 3, parts: [part(1, "Hab A")] }], start: 0, selfNeighbors: true });
	w.game.sameSilent = true;
	w.game.show();
	expect(same(w.offsets(), [1]) && same(w.rowIds(), ["1"]), "one +1, and the tab is built without the answer (offsets " + JSON.stringify(w.offsets()) + ", rows " + JSON.stringify(w.rowIds()) + ")");
	expect(w.browser.lap == null && w.browser.checkLoadingCap(w.env.clock + 1) === false, "no lap and no stall guard run");
	w.env.clock += 5000;
	expect(w.browser.checkLoadingCap(w.env.clock) === false && same(w.offsets(), [1]) && same(w.rowIds(), ["1"]) && String(w.browser.jumpHint || "") === "", "after the cap nothing changed: no step, no hint");
	// The first part is placed as on any tab.
	w.reset();
	w.browser.onAct("leaf", "1");
	expect(same(w.game.placed, [1]), "the part is placed (placed " + JSON.stringify(w.game.placed) + ")");
});

scenario("closing the palette while it scans does not use up the laps", () => {
	const w = makeWorld({ tabs: modRing(), start: 0, sync: false });
	for (let i = 0; i < 3; i++) {
		w.game.show();
		w.game.pump(1);
		expect(w.browser.lap != null, "show " + (i + 1) + ": the lap is running");
		// The player closes the palette. The step under way never lands.
		w.game.queue.length = 0;
		w.game.hide();
	}
	w.reset();
	w.game.index = 0;
	w.game.show();
	w.game.pump();
	expect(same(w.offsets(), [1, 1, 1, 1, 1, 1, 1]), "the fourth show still laps the ring (got " + JSON.stringify(w.offsets()) + ")");
	expect(w.ringTiles().length === 7 && w.notes.every((line) => line.indexOf("CATEGORIES lap cap reached") !== 0), "all seven tabs have tiles and the lap cap was not reached (" + w.ringTiles().length + " tiles)");
	// Many more closes in the middle of the scan, on a ring with gaps in its indices.
	const gaps = makeWorld({ tabs: modRing().map((t, i) => ({ name: t.name, index: 3 + i * 4, parts: t.parts })), start: 2, sync: false, byIndex: true });
	for (let i = 0; i < 8; i++) {
		gaps.game.show();
		gaps.game.pump(2);
		gaps.game.queue.length = 0;
		gaps.game.hide();
	}
	gaps.reset();
	gaps.game.index = 2;
	gaps.game.show();
	gaps.game.pump();
	expect(same(gaps.offsets(), [1, 1, 1, 1, 1, 1, 1]) && same(gaps.ringTiles().map((t) => Number(t.index)), [3, 7, 11, 15, 19, 23, 27]), "after eight closes a ring with index gaps is still lapped (offsets " + JSON.stringify(gaps.offsets()) + ")");
});

scenario("a game that hides the palette inside every category step gets three laps, not more", () => {
	const w = makeWorld({ tabs: modRing(), start: 0 });
	w.game.hideInCall = true;
	w.game.show();
	// Each step hides the palette inside the call and shows it again on a later update.
	let rounds = 0;
	while (w.game.queue.length > 0 && rounds < 50) { w.game.pump(1); rounds++; }
	const laps = w.notes.filter((line) => line.indexOf("CATEGORIES lap start") === 0).length;
	expect(laps === 3 && w.offsets().length === 3, "three laps are started and three steps sent (" + laps + " laps, " + w.offsets().length + " steps)");
	expect(w.browser.lap == null && w.rowIds().length > 0, "then the open tab is built and nothing runs (" + w.rowIds().length + " rows)");
	// The player closes and opens the palette: that show laps again.
	w.game.hideInCall = false;
	w.game.hide();
	w.reset();
	w.game.show();
	expect(w.offsets().length === 7 && w.ringTiles().length === 7, "a close by the player gives the next show its lap (" + w.offsets().length + " steps)");
});

scenario("the recipe index fills only parts with no answer, and feeds the game list only when a row moved", () => {
	// Parts with no maker are listed last, so this order stays as it is when part 3 is named.
	const tabs = [{ name: "Shields", parts: [part(2, "Deflector 200"), part(3, "Ward 300"), part(1, "Bulwark 100")] }];
	// The maker files answer part 1 with no maker, name part 2, and say nothing of part 3.
	const makers = { 1: "\tShield\t\t", 2: "Deimos\tShield\t\t" };
	const w = makeWorld({ tabs, start: 0, makers });
	w.game.show();
	const makerOf = (world, id) => String(world.browser.partRows().find((r) => String(r.id) === id).maker);
	let feeds = 0;
	const feed = w.browser.refeed;
	w.browser.refeed = function () { feeds++; return feed.apply(this, arguments); };
	w.reset();
	w.browser.applyIndex("P\t1\tNova Galactic\nP\t2\tStroud-Eklund\nP\t3\tTaiyo Astroneering");
	expect(makerOf(w, "1") === "Unsorted", "a part the maker files answered with no maker keeps that answer (got \"" + makerOf(w, "1") + "\")");
	expect(makerOf(w, "2") === "Deimos", "a part the maker files named keeps its maker (got \"" + makerOf(w, "2") + "\")");
	expect(makerOf(w, "3") === "Taiyo Astroneering", "a part with no answer takes the recipe's maker (got \"" + makerOf(w, "3") + "\")");
	expect(feeds === 0 && w.list.feeds === 0, "the shown order did not change, so the game list is not fed again (" + feeds + " feeds)");
	expect(w.game.previews.length === 0 && w.sent.length === 0, "and no part is previewed (" + JSON.stringify(w.game.previews) + ")");

	// With groups by maker, a new maker moves the row: then the list is fed, once.
	const g = makeWorld({ tabs, start: 0, makers });
	g.hub.groupMode = "maker";
	g.game.show();
	const before = g.shownIds().join(",");
	let groupFeeds = 0;
	const groupFeed = g.browser.refeed;
	g.browser.refeed = function () { groupFeeds++; return groupFeed.apply(this, arguments); };
	g.browser.applyIndex("P\t3\tAardvark Works");
	expect(g.shownIds().join(",") !== before && groupFeeds === 1, "a maker that moves a row feeds the game list once (order " + before + " to " + g.shownIds().join(",") + ", " + groupFeeds + " feeds)");
	g.browser.applyIndex("P\t3\tSomething Else\nP\t1\tNova Galactic");
	expect(groupFeeds === 1 && makerOf(g, "3") === "Aardvark Works" && makerOf(g, "1") === "Unsorted", "a second index changes nothing and feeds nothing");
});

// Two tabs named Structural, with other tabs between them.
function twinRing(indices) {
	const tabs = [
		{ name: "Habs", parts: [part(1, "Hab A")] },
		{ name: "Structural", parts: [part(2, "Wing Port"), part(3, "Wing Starboard")] },
		{ name: "Engines", parts: [part(4, "Engine A")] },
		{ name: "Structural", parts: [part(5, "Nose A"), part(6, "Nose B"), part(7, "Nose C")] },
	];
	if (indices) tabs.forEach((t, i) => { t.index = indices[i]; });
	return tabs;
}

for (const indices of [null, [2, 5, 9, 40]]) {
	const label = indices ? "indices " + JSON.stringify(indices) : "indices 0 to 3";
	const at = (i) => (indices ? indices[i] : i);
	scenario("a saved part on the second of two tabs with one name opens that tab (" + label + ")", () => {
		const w = makeWorld({ tabs: twinRing(indices), start: 0, byIndex: true, cats: "C\tFavorites", makers: { 6: "Stroud-Eklund\tStructural\t\tFavorites" } });
		w.game.show();
		const twins = w.gameTiles().filter((t) => String(t.name) === "Structural");
		w.browser.onAct("cat", String(twins[1].id));
		w.browser.onAct("cat", String(w.tile(["Habs"]).id));
		w.browser.onAct("cat", "Favorites");
		const row = w.shownIds().find((id) => id.indexOf("find:") === 0);
		expect(row !== undefined, "the custom category lists the part saved from the second Structural tab (" + JSON.stringify(w.shownIds()) + ")");
		w.reset();
		w.browser.onAct("leaf", String(row));
		expect(same(w.offsets(), [at(3) - at(0)]) && w.game.index === 3, "the press opens the second Structural tab (offsets " + JSON.stringify(w.offsets()) + ", tab " + w.game.index + ")");
		expect(same(w.game.placed, [6]) && String(w.browser.jumpHint || "") === "", "and places the part (placed " + JSON.stringify(w.game.placed) + ", hint \"" + (w.browser.jumpHint || "") + "\")");

		// A new palette show: only the lap passed the second tab.
		w.game.hide();
		w.game.index = 0;
		w.game.show();
		// The custom category is still the open one.
		expect(String(w.browser.horizonCat) === "Favorites", "the custom category stays open over a new show");
		const again = w.shownIds().find((id) => id.indexOf("find:") === 0);
		w.reset();
		w.browser.onAct("leaf", String(again));
		expect(w.game.index === 3 && same(w.game.placed, [6]), "after a new show the saved part still opens the second tab (tab " + w.game.index + ", placed " + JSON.stringify(w.game.placed) + ")");
		// A part of the first Structural tab still opens the first.
		w.browser.onAct("cat", String(w.tile(["Habs"]).id));
		w.reset();
		w.browser.beginJump("Structural", "Wing Starboard", "3", true);
		expect(w.game.index === 1 && same(w.game.placed, [3]), "a part of the first Structural tab opens the first (tab " + w.game.index + ", placed " + JSON.stringify(w.game.placed) + ")");
	});

	for (const start of [0, 2]) {
		scenario("a press the game dropped is sent again for the same tile, open tab " + start + " (" + label + ")", () => {
			const w = makeWorld({ tabs: twinRing(indices), start, byIndex: true });
			w.game.show();
			for (const which of [1, 0]) {
				const tile = w.gameTiles().filter((t) => String(t.name) === "Structural")[which];
				const wantTab = Number(tile.index) === at(1) ? 1 : 3;
				w.reset();
				w.game.deaf = true;
				w.browser.onAct("cat", String(tile.id));
				expect(w.game.index === start && w.offsets().length === 1, "the game dropped the press");
				// No landing: the Loading cap gives the press its one retry, a lap first.
				w.game.deaf = false;
				w.env.clock += 4001;
				w.browser.checkLoadingCap(w.env.clock);
				expect(w.game.index === wantTab && same(w.rowIds(), w.game.tabs[wantTab].parts.map((p) => String(p.id))), "the retry lands on the pressed Structural tab, index " + at(wantTab) + " (tab " + w.game.index + ", rows " + JSON.stringify(w.rowIds()) + ")");
				expect(String(w.browser.jumpHint || "") === "" && w.browser.lap == null, "with no hint and nothing left running");
				// Back to the tab the scenario started on.
				w.browser.onAct("cat", String(w.gameTiles().find((t) => Number(t.index) === at(start)).id));
				expect(w.game.index === start, "back on the start tab");
			}
		});
	}
}

scenario("a rested hover previews nothing while the lap runs", () => {
	const w = makeWorld({ tabs: modRing().map((t, i) => ({ name: t.name, index: 1 + i * 3, parts: t.parts })), start: 2, sync: false, byIndex: true });
	w.game.show();
	w.game.pump(2);
	expect(w.browser.lap != null, "the lap is running");
	w.reset();
	const sel = w.list.sel;
	// The pointer has rested on the second row of the list that is still drawn.
	w.browser.hoverId = "302";
	w.browser.hoverAt = w.env.clock;
	w.env.clock += 6;
	w.browser.tick();
	expect(w.game.previews.length === 0 && w.sent.filter((e) => e.name.indexOf("Preview") >= 0).length === 0, "no preview is sent (" + JSON.stringify(w.sent.map((e) => e.name)) + ")");
	expect(w.list.sel === sel && w.list.feeds === 0, "the game list is not fed and its selection does not move");
	w.browser.onAct("leaf", "302");
	expect(w.game.placed.length === 0 && w.game.previews.length === 0, "a press during the lap places and previews nothing");
	// After the lap the same hover previews as before.
	w.game.pump();
	expect(w.browser.lap == null && same(w.rowIds(), ["301", "302"]), "the lap ended on the start tab");
	w.reset();
	w.browser.hoverId = "302";
	w.browser.hoverAt = w.env.clock;
	w.env.clock += 6;
	w.browser.tick();
	expect(same(w.game.previews, [302]), "after the lap a rested hover previews the part (" + JSON.stringify(w.game.previews) + ")");
});

// ---- 6b. the pointer or the keys on a part describe it on the Selected Module card -------

// The pointer over one row: the browser asks its box what is under the pointer.
function pointAt(w, id) {
	w.browser.hitAt = () => (id === null ? null : { id: "leaf", data: String(id) });
	w.browser.onHover(id === null ? 300 : 10, 10);
}
// What the game's card says about a part it previews.
function gameCard(name, extra) {
	return Object.assign({ bShowWidget: true, sModuleName: name, aStats: [{ text: "$HULL", fValue: 7, fDiff: 2 }, { text: "$ENGINE_THRUST", fValue: 900, fDiff: -50 }], sDescription: "An engine.", aRequiredAttributes: [], iModuleCost: 4200, iModuleMass: 31 }, extra || {});
}

scenario("a rested pointer on a row of the game's list makes the game describe it", () => {
	const w = makeWorld({ tabs: [{ name: "Engines", parts: [part(31, "Engine A"), part(32, "Engine B"), part(33, "Engine C")] }], start: 0 });
	w.game.show();
	w.reset();
	const holds = w.holds;
	pointAt(w, 32);
	expect(w.holds === holds + 1 && w.game.previews.length === 0, "the move itself only keeps the settle until the rest is due; nothing is sent yet");
	// The same row under a pointer that keeps moving asks for nothing more.
	pointAt(w, 32);
	pointAt(w, 32);
	expect(w.holds === holds + 1, "a move inside the same row does nothing");
	w.env.clock += 2;
	w.browser.tick();
	expect(w.game.previews.length === 0, "before the rest is over the game is not asked");
	w.env.clock += 3;
	w.browser.tick();
	expect(same(w.game.previews, [32]) && w.list.sel === 1, "after the rest the game's list stands on the row and the game previews it (" + JSON.stringify(w.game.previews) + ")");
	expect(w.notes.indexOf("HOVER pick took=1") >= 0, "the log says the list took it, with no part name (" + w.notes.join("; ") + ")");
	expect(w.browser.previewRow() === null && w.hub.cardData() === w.hub.dModule, "the card is the game's own: Horizon describes nothing itself");
	// More frames ask nothing more.
	w.reset();
	w.env.clock += 30;
	w.browser.tick();
	w.browser.tick();
	expect(w.sent.length === 0, "the rest is decided once: later frames send nothing");
	// A row that is already the selected one is not selected again.
	pointAt(w, 33);
	pointAt(w, 32);
	w.env.clock += 6;
	w.browser.tick();
	expect(w.sent.length === 0, "a rest on the row that is selected already sends nothing");
});

scenario("the pointer on a Moved-here row describes it on the card at once, and asks the game nothing", () => {
	const w = movedWorld();
	const row = w.movedId();
	w.hub.dModule = gameCard("Hab A");
	w.browser.previewMoved();
	w.reset();
	const settles = w.settles;
	pointAt(w, row);
	const shown = w.browser.previewRow();
	expect(shown !== null && String(shown.formId) === "32", "the row under the pointer is the one to describe (" + (shown ? shown.formId : "none") + ")");
	expect(w.browser.previewMoved() === true && w.browser.previewMoved() === false, "the hub is told once that the card's part changed");
	const card = w.hub.cardData();
	expect(card !== w.hub.dModule && card.bShowWidget === true && String(card.sModuleName) === "Engine B", "the card shows the moved part, not the game's selection (" + card.sModuleName + ")");
	expect(String(card.hsbLine) === "Slayton Aerospace \u00B7 Engine \u00B7 Fast", "with its maker, type and tag (" + card.hsbLine + ")");
	expect(String(card.hsbNote).indexOf("Moved here from Engines.") === 0, "and the tab it was moved from (" + card.hsbNote + ")");
	// The engine was never previewed in this visit: only the list's own number is known.
	expect(String(card.hsbNote).indexOf("once it has been previewed") > 0 && card.iModuleCost === null && card.iModuleMass === null, "a part not seen yet says its stats come after a preview on its tab, and shows no value or mass");
	expect(card.aStats.length === 1 && String(card.aStats[0].text) === "HULL" && card.aStats[0].fValue === 40, "the one number the part list carries is shown under its tab's stat name (" + JSON.stringify(card.aStats) + ")");
	expect(w.sent.length === 0 && w.dll.length === 0 && w.list.feeds === 0 && w.list.sel === 0, "nothing was sent to the game or the plugin, and the game's selection did not move");
	expect(w.notes.indexOf("HOVER card seen=0 moved=1") >= 0, "the log has one line with counts only (" + w.notes.join("; ") + ")");
	// A rest on the row still sends nothing: the game is not listing it here.
	w.env.clock += 10;
	w.browser.tick();
	expect(w.sent.length === 0 && w.game.previews.length === 0, "a rest on it sends no preview either");
	// ASSIGN on that card is about that part, by its form id.
	w.hub.openAssign();
	const opened = w.assignOpened[w.assignOpened.length - 1];
	expect(opened !== undefined && String(opened.id) === "32" && String(opened.name) === "Engine B", "ASSIGN on the card opens for the described part by its form id (" + (opened ? opened.id : "not opened") + ")");
	// The pointer leaves the row: the card is the game's again.
	const before = w.settles;
	pointAt(w, null);
	expect(w.settles > before && w.browser.previewRow() === null && w.browser.previewMoved() === true, "off the row a settle is asked for and the card is told to change back");
	expect(w.hub.cardData() === w.hub.dModule, "the card shows the game's selection again");
	pointAt(w, row);
	w.browser.onHover(-1, -1);
	expect(w.browser.previewRow() === null && w.settles > before + 1, "the pointer leaving the list ends it the same way");
	expect(settles < w.settles, "every change went through a settle frame; nothing runs between them");
});

scenario("a part seen earlier in the visit is described in full from a row of another tab", () => {
	const tabs = [
		{ name: "Habs", parts: [part(21, "Hab A"), part(22, "Hab B")], stat: "$VALUE" },
		{ name: "Engines", parts: [part(31, "Engine A", { stat: 30 }), part(32, "Engine B", { stat: 40 })] },
	];
	const w = makeWorld({ tabs, start: 0, store: true, makers: { 32: "Slayton Aerospace\tEngine\tFast\t" }, shipped: { 32: "Slayton Aerospace\tEngine\t\t" } });
	w.game.show();
	// The engine is previewed on its own tab: the game sends its card.
	w.browser.onAct("cat", String(w.tile(["Engines"]).id));
	w.browser.selectPart("32");
	const info = gameCard("Engine B");
	w.hub.dModule = info;
	w.browser.learn(info);
	// It is then moved to Habs.
	const row32 = w.browser.partRows().find((r) => String(r.id) === "32");
	expect(w.browser.saveAssign([w.browser.assignLine(row32, "Slayton Aerospace", "Engine", "Fast", "Habs", "MTSC")]) === true, "the engine is moved to Habs");
	w.browser.onAct("cat", String(w.tile(["Habs"]).id));
	const group = w.browser.flat.find((f) => f.type === "group" && String(f.key).indexOf("c:") === 0);
	if (group && !group.open) w.browser.onAct("group", group.key);
	const moved = w.shownIds().find((id) => id.indexOf("find:") === 0);
	expect(moved !== undefined, "Habs lists it under Moved here");
	w.hub.dModule = gameCard("Hab A", { sDescription: "A hab." });
	w.reset();
	pointAt(w, moved);
	w.browser.previewMoved();
	const card = w.hub.cardData();
	expect(String(card.sModuleName) === "Engine B" && card.aStats === info.aStats && String(card.sDescription) === "An engine." && card.iModuleCost === 4200 && card.iModuleMass === 31, "the card has the stats, description, value and mass the game showed for it (" + JSON.stringify([card.sModuleName, card.iModuleCost, card.iModuleMass]) + ")");
	expect(String(card.hsbNote) === "Moved here from Engines.", "and only says where it came from (" + card.hsbNote + ")");
	expect(w.sent.length === 0 && w.game.previews.length === 0, "still with nothing sent to the game");
	expect(w.notes.indexOf("HOVER card seen=1 moved=1") >= 0, "the log says it was seen (" + w.notes.join("; ") + ")");

	// A saved row of a custom category is described the same way, as listed on its tab.
	const c = makeWorld({ tabs, start: 0, cats: "C\tFavorites", makers: { 32: "Slayton Aerospace\tEngine\t\tFavorites" } });
	c.game.show();
	c.browser.onAct("cat", String(c.tile(["Engines"]).id));
	c.browser.onAct("cat", String(c.tile(["Habs"]).id));
	c.browser.onAct("cat", "Favorites");
	const fav = c.shownIds().find((id) => id.indexOf("find:") === 0);
	pointAt(c, fav);
	const favCard = c.hub.cardData();
	expect(favCard !== null && String(favCard.sModuleName) === "Engine B" && String(favCard.hsbNote).indexOf("Listed on Engines.") === 0, "a part of a custom category says the tab the game lists it on (" + (favCard ? favCard.hsbNote : "no card") + ")");
	expect(String(favCard.hsbLine) === "Slayton Aerospace \u00B7 Engine", "a part with no tag has a line of maker and type (" + favCard.hsbLine + ")");
});

scenario("the keys or the controller on a Moved-here row describe it too, and so does its open menu", () => {
	const w = padWorld();
	const b = w.browser;
	w.hub.dModule = gameCard("Hab B");
	expect(b.previewRow() === null, "with the keys on the game's rows the card is the game's");
	w.gameMoves(1);
	w.press("Down");
	w.press("Down");
	expect(String(b.keyRow) === "32", "the keys stand on the moved part");
	const row = b.previewRow();
	expect(row !== null && String(row.formId) === "32" && b.previewMoved() === true, "that row is described, with no pointer on it");
	expect(String(w.hub.cardData().sModuleName) === "Engine B", "the card shows it (" + w.hub.cardData().sModuleName + ")");
	expect(w.game.previews.length === 0 && w.sent.length === 0, "nothing was sent to the game");
	// Up gives the keys back: the card is the game's again.
	w.press("Up");
	expect(String(b.keyRow) === "" && b.previewRow() === null && w.hub.cardData() === w.hub.dModule, "Up gives the keys back and the card is the game's again");

	// A pointer press on the row opens its menu: the row stays described while it is open.
	const p = movedWorld();
	p.hub.dModule = gameCard("Hab A");
	p.browser.onAct("leaf", String(p.movedId()));
	p.browser.onHover(-1, -1);
	expect(p.menus.length === 1 && String(p.hub.cardData().sModuleName) === "Engine B", "with the menu open and the pointer off the list the card still shows the picked part");
	// Selecting a row of the game's list ends it.
	p.browser.selectPart("22");
	expect(p.browser.previewRow() === null && p.hub.cardData() === p.hub.dModule, "a row of the game's list selected after that takes the card back");

	// While the lap runs, in the grid, or with the palette closed nothing is described.
	const q = movedWorld();
	pointAt(q, q.movedId());
	expect(q.browser.previewRow() !== null, "the row is described");
	q.game.hide();
	expect(q.browser.previewRow() === null, "not after the palette closed");
});

// ---- 7. the first in-game test of the parts view build -----------------------------------

// Two tabs. Engine B (32) was moved to Habs with the Assign panel; its shipped row has
// no category. The toy plugin stores assignments.
function movedWorld(extra) {
	const tabs = [
		{ name: "Habs", parts: [part(21, "Hab A"), part(22, "Hab B")], stat: "$VALUE" },
		{ name: "Engines", parts: [part(31, "Engine A", { stat: 30 }), part(32, "Engine B", { stat: 40 })] },
	];
	const w = makeWorld(Object.assign({
		tabs, start: 0, store: true,
		makers: { 32: "Slayton Aerospace\tEngine\tFast\tHabs" },
		shipped: { 32: "Slayton Aerospace\tEngine\t\t" },
	}, extra || {}));
	w.game.show();
	// The engines were listed once this visit, so the saved lists name them.
	w.browser.onAct("cat", String(w.tile(["Engines"]).id));
	w.browser.onAct("cat", String(w.tile(["Habs"]).id));
	// Open the Moved here group, as a press on its header does.
	const group = w.browser.flat.find((f) => f.type === "group" && String(f.key).indexOf("c:") === 0);
	if (group) w.browser.onAct("group", group.key);
	w.movedId = () => w.shownIds().find((id) => id.indexOf("find:") === 0);
	return w;
}

scenario("a part moved to this tab is picked here and can be moved back", () => {
	const w = movedWorld();
	const row = w.movedId();
	expect(row !== undefined, "Habs lists the engine that was moved to it under Moved here (" + JSON.stringify(w.shownIds()) + ")");
	w.reset();
	w.browser.onAct("leaf", String(row));
	expect(w.game.index === 0 && w.offsets().length === 0, "a press on it stays on Habs: no category change is sent (index " + w.game.index + ", offsets " + JSON.stringify(w.offsets()) + ")");
	expect(w.game.placed.length === 0, "and places nothing (" + JSON.stringify(w.game.placed) + ")");
	expect(String(w.browser.movedSel) === "32", "the row is the selected one (" + w.browser.movedSel + ")");
	const menu = w.menus[w.menus.length - 1];
	const labels = menu ? menu.items.map((it) => String(it.label)) : [];
	expect(menu !== undefined && labels.indexOf("Move back to Engines") >= 0 && labels.indexOf("Reset part") >= 0, "a menu offers to move it back to its own tab or reset it (" + labels.join(" | ") + ")");
	expect(labels.indexOf("Place part") >= 0 && labels.some((l) => l.indexOf("Assign") === 0), "and to place it or open Assign for it (" + labels.join(" | ") + ")");

	// Move back: one assign line that clears the category and nothing else.
	w.reset();
	menu.pick("back");
	const sentLine = w.calls("assign").map((c) => c.text.split("\t"));
	expect(sentLine.length === 1 && sentLine[0][0] === "32" && sentLine[0][4] === "" && sentLine[0][6] === "C", "Move back saves the part's form id with an empty category (" + JSON.stringify(sentLine) + ")");
	expect(w.movedId() === undefined, "the part leaves Habs (" + JSON.stringify(w.shownIds()) + ")");
	w.browser.onAct("cat", String(w.tile(["Engines"]).id));
	expect(same(w.rowIds(), ["31", "32"]) && w.shownIds().indexOf("32") >= 0, "and is listed on Engines again (" + JSON.stringify(w.shownIds()) + ")");
	const back = w.browser.partRows().find((r) => String(r.id) === "32");
	expect(back && String(back.maker) === "Slayton Aerospace" && String(back.subtype) === "Fast", "its maker and tag are kept (" + (back ? back.maker + " / " + back.subtype : "no row") + ")");
});

scenario("a moved part can be reset, placed or assigned from the tab it was moved to", () => {
	// Reset: the player's maker, tag and category all go.
	const w = movedWorld();
	w.browser.onAct("leaf", String(w.movedId()));
	w.reset();
	w.menus[w.menus.length - 1].pick("reset");
	const line = w.calls("assign").map((c) => c.text.split("\t"));
	expect(line.length === 1 && line[0][0] === "32" && line[0][6] === "R", "Reset sends one reset line for the form id (" + JSON.stringify(line) + ")");
	expect(w.movedId() === undefined, "the part leaves Habs");
	w.browser.onAct("cat", String(w.tile(["Engines"]).id));
	const row = w.browser.partRows().find((r) => String(r.id) === "32");
	expect(row && String(row.subtype) === "", "its tag is the shipped one again (" + (row ? JSON.stringify(row.subtype) : "no row") + ")");

	// Assign: the panel opens for the form id, not for the row's list id.
	const w2 = movedWorld();
	w2.browser.onAct("leaf", String(w2.movedId()));
	w2.menus[w2.menus.length - 1].pick("assign");
	const opened = w2.assignOpened[w2.assignOpened.length - 1];
	expect(opened !== undefined && String(opened.id) === "32" && String(opened.name) === "Engine B", "Assign opens for the moved part by its form id (" + (opened ? opened.id + " " + opened.name : "not opened") + ")");
	expect(opened !== undefined && String(opened.category) === "Habs", "with the category it has now (" + (opened ? opened.category : "") + ")");

	// Place: what a press did before, now one of the choices.
	const w3 = movedWorld();
	w3.browser.onAct("leaf", String(w3.movedId()));
	w3.reset();
	w3.menus[w3.menus.length - 1].pick("place");
	expect(w3.game.index === 1 && same(w3.game.placed, [32]), "Place opens the part's own tab and places that form id (index " + w3.game.index + ", placed " + JSON.stringify(w3.game.placed) + ")");

	// A row of a custom category is not a moved-here row: its press still goes to the tab.
	const w4 = makeWorld({ tabs: [{ name: "Habs", parts: [part(21, "Hab A")] }, { name: "Engines", parts: [part(31, "Engine A"), part(32, "Engine B")] }], start: 0, cats: "C\tFavorites", makers: { 32: "Slayton Aerospace\tEngine\t\tFavorites" } });
	w4.game.show();
	w4.browser.onAct("cat", String(w4.tile(["Engines"]).id));
	w4.browser.onAct("cat", String(w4.tile(["Habs"]).id));
	w4.browser.onAct("cat", "Favorites");
	const fav = w4.shownIds().find((id) => id.indexOf("find:") === 0);
	w4.reset();
	w4.browser.onAct("leaf", String(fav));
	expect(w4.menus.length === 0 && same(w4.game.placed, [32]), "a part in a custom category is still placed by a press (menus " + w4.menus.length + ", placed " + JSON.stringify(w4.game.placed) + ")");
});

scenario("a move back the plugin refuses says why", () => {
	const w = movedWorld({ assignReply: "fail plugin" });
	w.browser.onAct("leaf", String(w.movedId()));
	w.menus[w.menus.length - 1].pick("back");
	expect(w.movedId() !== undefined, "the part stays where it is");
	expect(String(w.browser.jumpHint).indexOf("Not saved") === 0, "the hint line says it was not saved (" + w.browser.jumpHint + ")");
	expect(w.notes.some((n) => n.indexOf("ASSIGN not stored why=plugin") === 0), "the log has the reason (" + w.notes.filter((n) => n.indexOf("ASSIGN") === 0).join("; ") + ")");
});

scenario("a save the plugin refuses is reported, and a stored save always answers yes", () => {
	const tabs = [{ name: "Habs", parts: [part(21, "Hab A"), part(22, "Hab B")] }];
	const line = "21\tDeimos\tHab\tWorkshop\t\tHab A\tMTSC";
	const cases = [["fail plugin", "plugin"], ["fail form", "form"], ["fail files", "files"], ["fail", "unknown"], ["", "none"], ["fail <b>", "unknown"]];
	for (const pair of cases) {
		const w = makeWorld({ tabs, start: 0, assignReply: pair[0] });
		w.game.show();
		const ok = w.browser.saveAssign([line]);
		expect(ok === false && w.browser.assignFail === pair[1], "answer " + JSON.stringify(pair[0]) + ": not stored, reason " + pair[1] + " (got " + ok + ", " + w.browser.assignFail + ")");
		expect(String(w.browser.assignFailText()).indexOf("Not saved") === 0, "with a sentence for the player (" + w.browser.assignFailText() + ")");
	}
	// The plugin stored the edit and the list refresh then faults: the answer is still
	// yes, so the panel closes over a change that was saved.
	const w = makeWorld({ tabs, start: 0, store: true });
	w.game.show();
	w.browser.refeed = function () { throw new Error("refresh fault"); };
	let ok = false;
	let threw = false;
	try { ok = w.browser.saveAssign([line]); } catch (err) { threw = true; }
	expect(!threw && ok === true, "a fault in the list refresh does not undo a stored save (threw " + threw + ", answer " + ok + ")");
	expect(w.browser.assignFail === "" && w.browser.assignFailText() === "", "and leaves no failure behind");
	expect(String(w.browser.makerByForm["21"]) === "Deimos" && String(w.browser.subByForm["21"]) === "Workshop", "the stored maker and tag are in the list's maps");
});

// The Assign panel on a part row, with a browser stub. Returns what it did.
function assignPanel(row, browserExtra) {
	const env = harness.baseEnv({});
	env.HsbPillModel = { trim: (t) => String(t).replace(/^\s+|\s+$/g, "") };
	env.HorizonShipBuilder = { MAKER_NAME_CAP: 64 };
	// A dropdown is recorded when it is asked for and built when the test runs the next
	// frame (rec.frame), as the hub's later does. A test picks a row with menu.pick(i).
	const rec = { saved: [], notes: [], closed: [], paints: 0, choices: ["Habs", "Connectors"], answer: true, due: [], menus: [], textOn: 0, tags: [] };
	env.HsbDialog = {
		menuLater: (kit, hsb, title, items, cb, place) => {
			rec.due.push(() => {
				const menu = { title, items, anchorX: -1, anchorY: -1, focused: false, focusedRow: -1, focusFirst() { this.focused = true; }, focusRow(i) { this.focused = true; this.focusedRow = i; }, pick: (i) => cb(String(items[i].id), items[i].data) };
				if (place) place(menu);
				rec.menus.push(menu);
			});
		},
	};
	rec.frame = () => { for (const fn of rec.due.splice(0)) fn(); };
	const Assign = harness.loadClass(path.join(asDir, "HsbAssign.as"), env);
	const box = Assign.create();
	box.x = 0;
	box.y = 0;
	box.hsb = {
		debugging: true,
		note: (line) => { rec.notes.push(String(line)); },
		closePop: (pop, ok) => { rec.closed.push(ok); },
		endText() { rec.textOn = 0; },
		beginText() { rec.textOn = 1; },
		browser: Object.assign({
			tagNames: () => rec.tags.slice(),
			assignFail: "",
			customMakerNames: () => [],
			categoryChoices: () => rec.choices.slice(),
			customCategoryNames: () => [],
			saveAssign(lines) { rec.saved.push(lines[0]); this.assignFail = rec.answer ? "" : "plugin"; return rec.answer; },
			assignFailText() { return this.assignFail.length > 0 ? "Not saved: test reason." : ""; },
		}, lineKit(), browserExtra || {}),
	};
	box.paint = function () { rec.paints++; };
	box.applyRow(row);
	return { box, rec };
}

scenario("the Assign panel never looks stuck: a refused save shows why, Cancel closes", () => {
	const p = assignPanel({ id: "21", name: "Hab A", maker: "Deimos", partType: "Hab", subtype: "", category: "" });
	p.rec.answer = false;
	p.box.tagText = "Workshop";
	const paintsBefore = p.rec.paints;
	p.box.onAct("save", null);
	expect(p.rec.saved.length === 1 && p.rec.closed.length === 0, "a refused Save keeps the panel open with what was typed");
	expect(String(p.box.failText).indexOf("Not saved") === 0 && p.rec.paints > paintsBefore, "the panel shows the reason and is repainted (" + JSON.stringify(p.box.failText) + ", paints " + (p.rec.paints - paintsBefore) + ")");
	expect(p.rec.notes.some((n) => n.indexOf("ASSIGN save failed why=plugin") === 0), "the log has the reason (" + p.rec.notes.join("; ") + ")");
	p.box.onAct("cancel", null);
	expect(same(p.rec.closed, [false]), "Cancel closes the panel after a refused save (" + JSON.stringify(p.rec.closed) + ")");

	// The next Save is stored: the panel closes and the reason is gone.
	const q = assignPanel({ id: "21", name: "Hab A", maker: "Deimos", partType: "Hab", subtype: "", category: "" });
	q.rec.answer = false;
	q.box.onAct("save", null);
	q.rec.answer = true;
	q.box.onAct("save", null);
	expect(same(q.rec.closed, [true]) && q.box.failText === "", "a Save that is stored closes the panel and clears the reason (" + JSON.stringify(q.rec.closed) + ")");

	// The first Save after opening, with a tag typed and nothing else touched.
	const r = assignPanel({ id: "22", name: "Hab B", maker: "Unsorted", partType: "Hab", subtype: "", category: "" });
	r.box.onAct("tag", null);
	r.rec.frame();
	r.rec.menus[0].pick(r.rec.menus[0].items.length - 1);
	for (const ch of "Brig") r.box.onChar(ch.charCodeAt(0));
	r.box.onAct("save", null);
	const bits = r.rec.saved.length > 0 ? r.rec.saved[0].split("\t") : [];
	expect(r.rec.saved.length === 1 && bits[0] === "22" && bits[3] === "Brig" && same(r.rec.closed, [true]), "the first Save after typing a tag saves it and closes (" + JSON.stringify(bits) + ", closed " + JSON.stringify(r.rec.closed) + ")");
});

scenario("the Assign panel saves and resets every part a row stands for", () => {
	const sent = [];
	let refreshed = 0;
	const fresh = { id: "13", name: "Port Fin", twins: ["13", "14"], assignNote: "2 parts have this name.", maker: "", partType: "Structural", subtype: "", category: "" };
	const extra = {
		saveAssign(lines) { sent.push(lines.slice()); return true; },
		assignRefresh(row) { refreshed++; return fresh; },
	};
	const p = assignPanel({ id: "13", name: "Port Fin", twins: ["13", "14"], assignNote: "2 parts have this name.", maker: "Deimos", partType: "Structural", subtype: "Fins", category: "" }, extra);
	p.box.onAct("save", null);
	expect(sent.length === 1 && sent[0].length === 2 && sent[0][0].split("\t")[0] === "13" && sent[0][1].split("\t")[0] === "14", "Save sends one line per part (" + JSON.stringify(sent[0] && sent[0].map((l) => l.split("\t")[0])) + ")");
	expect(sent[0].every((l) => l.split("\t")[1] === "Deimos" && l.split("\t")[3] === "Fins" && l.split("\t")[6] === "MTSC"), "each with the panel's maker, tag and flags");
	expect(same(p.rec.closed, [true]), "and closes the panel");
	const q = assignPanel({ id: "13", name: "Port Fin", twins: ["13", "14"], assignNote: "2 parts have this name.", maker: "Deimos", partType: "Structural", subtype: "Fins", category: "" }, extra);
	sent.length = 0;
	q.box.onAct("clear", null);
	expect(sent.length === 1 && sent[0].length === 2 && sent[0].every((l) => l.split("\t")[6] === "R"), "Reset sends a reset line per part");
	expect(refreshed === 1 && q.box.row === fresh && String(q.box.tagText) === "" && q.rec.closed.length === 0, "and the panel shows the part as the reset left it, still open");
	// A row of the list: one line, as before.
	const r = assignPanel({ id: "21", name: "Hab A", maker: "Deimos", partType: "Hab", subtype: "", category: "" });
	r.box.onAct("save", null);
	expect(r.rec.saved.length === 1 && r.rec.saved[0].split("\t")[0] === "21", "a row of the list is saved as one line");
});

scenario("Esc on the Assign panel: a typed field is put back first, then the panel closes", () => {
	// The hub closes the panel when the panel does not use the cancel (cancelTop).
	const p = assignPanel({ id: "22", name: "Hab B", maker: "Deimos", partType: "Hab", subtype: "Armory", category: "" });
	p.box.onAct("tag", null);
	p.rec.frame();
	p.rec.menus[0].pick(p.rec.menus[0].items.length - 1);
	for (const ch of "X") p.box.onChar(ch.charCodeAt(0));
	expect(String(p.box.tagText) === "ArmoryX" && String(p.box.typing) === "tag", "a tag is being typed (" + p.box.tagText + ")");
	expect(p.box.onKey("cancel") === true, "the first Esc is used by the panel, so the hub does not close it");
	expect(String(p.box.tagText) === "Armory" && String(p.box.typing) === "", "it puts the tag back and ends the typing (" + p.box.tagText + ")");
	expect(p.box.tagCustom === false && String(p.box.focusId) === "tag" && p.rec.textOn === 0, "the text field is gone again and the Tag row has the focus");
	expect(p.box.onKey("cancel") === false, "the next Esc is not used, so the hub closes the panel");
	// After a refused save the same holds: the reason does not hold the panel open.
	const q = assignPanel({ id: "22", name: "Hab B", maker: "Deimos", partType: "Hab", subtype: "", category: "" });
	q.rec.answer = false;
	q.box.onAct("save", null);
	expect(String(q.box.failText).indexOf("Not saved") === 0 && q.box.onKey("cancel") === false, "after a refused save with no field being typed, one Esc closes the panel");
});

scenario("the Assign panel saves the category it shows", () => {
	// The panel opens on a part in Connectors. While it is open the game's ring changes
	// (a module is picked on the ship), so the browser's category list is another one.
	const p = assignPanel({ id: "77", name: "Passage Module 1x1", maker: "Deimos", partType: "Hab", subtype: "", category: "Connectors" });
	p.rec.choices = ["Bays", "Cargo", "Habs", "Connectors"];
	p.box.write(true);
	const bits = p.rec.saved.length > 0 ? p.rec.saved[0].split("\t") : [];
	expect(bits[4] === "Connectors", "Save writes the category the panel showed, not the one now at that place in the list (" + JSON.stringify(bits[4]) + ")");
});

scenario("Accept on the Assign panel acts on the focused control", () => {
	const row = { id: "21", name: "Hab A", maker: "Deimos", partType: "Hab", subtype: "Workshop", category: "" };
	// Walks the focus down to a control with the Down key, as a D-pad does.
	const focus = (p, id) => {
		for (let i = 0; i < 12 && String(p.box.focusId) !== id; i++) p.box.onKey("down");
		return String(p.box.focusId) === id;
	};
	// Reset: one reset line, the same a pointer press on Reset sends, and no save.
	const p = assignPanel(row);
	expect(focus(p, "clear"), "Down reaches Reset (" + p.box.focusId + ")");
	expect(p.box.onKey("ok") === true, "Accept on Reset is used by the panel");
	const byKey = p.rec.saved.slice();
	const q = assignPanel(row);
	q.box.onAct("clear", null);
	expect(byKey.length === 1 && byKey[0].split("\t")[6] === "R" && same(byKey, q.rec.saved), "it sends the reset line a press on Reset sends (" + JSON.stringify(byKey) + " / " + JSON.stringify(q.rec.saved) + ")");
	expect(p.rec.closed.length === 0, "and the panel stays open on the shipped values, as after a press (" + JSON.stringify(p.rec.closed) + ")");
	// A reset the plugin refuses says so, as a refused save does.
	const r = assignPanel(row);
	r.rec.answer = false;
	focus(r, "clear");
	r.box.onKey("ok");
	expect(String(r.box.failText).indexOf("Not saved") === 0 && r.rec.notes.some((n) => n.indexOf("ASSIGN reset failed why=plugin") === 0), "a refused reset shows why (" + JSON.stringify(r.box.failText) + "; " + r.rec.notes.join("; ") + ")");
	// The other controls are as before: Save and the fields save, Cancel closes.
	const s = assignPanel(row);
	focus(s, "save");
	s.box.onKey("ok");
	expect(s.rec.saved.length === 1 && s.rec.saved[0].split("\t")[6] !== "R" && same(s.rec.closed, [true]), "Accept on Save saves and closes (" + JSON.stringify(s.rec.saved) + ")");
	const c = assignPanel(row);
	focus(c, "cancel");
	c.box.onKey("ok");
	expect(c.rec.saved.length === 0 && same(c.rec.closed, [false]), "Accept on Cancel closes without saving");
	const f = assignPanel(row);
	f.box.onKey("ok");
	expect(f.rec.saved.length === 1 && f.rec.saved[0].split("\t")[6] !== "R", "Accept on a field still saves (" + JSON.stringify(f.rec.saved) + ")");
});

scenario("a tab whose stat is the value lists Value once", () => {
	const w = makeWorld({ tabs: [{ name: "Habs", parts: [part(21, "Hab A")], stat: "$VALUE" }], start: 0 });
	w.game.show();
	const avail = w.browser.availableColumns();
	expect(String(w.browser.statId) === "value", "the toy Habs tab lists its parts by value (" + w.browser.statId + ")");
	expect(avail.filter((id) => id === "value").length === 1, "Value is offered once (" + avail.join(",") + ")");
	expect(new Set(avail).size === avail.length, "no column is offered twice");
	expect(same(w.browser.defaultColumns(), ["value", "mass"]), "the default set shows it once (" + w.browser.defaultColumns().join(",") + ")");
	w.hub.columnSets.Habs = "value,mass,value,variants";
	expect(same(w.browser.tabColumns(), ["value", "mass", "variants"]), "a set saved with Value twice shows it once (" + w.browser.tabColumns().join(",") + ")");
	// A tab with a stat of its own is as before.
	const w2 = makeWorld({ tabs: [{ name: "Engines", parts: [part(31, "Engine A")] }], start: 0 });
	w2.game.show();
	expect(same(w2.browser.defaultColumns(), ["hull", "mass", "value"]), "a tab with its own stat keeps stat, Mass, Value (" + w2.browser.defaultColumns().join(",") + ")");
});

scenario("Tag is a column", () => {
	const tabs = [{ name: "Habs", parts: [part(21, "Hab A"), part(22, "Hab B"), part(23, "Hab C")] }];
	const w = makeWorld({ tabs, start: 0, answerAll: true, makers: { 21: "Deimos\tHab\tWorkshop\t", 22: "Deimos\tHab\tArmory\t" } });
	w.game.show();
	expect(w.browser.availableColumns().indexOf("tag") >= 0, "the chooser offers it (" + w.browser.availableColumns().join(",") + ")");
	expect(w.browser.columnLabel("tag") === "Tag", "under the name Tag (" + w.browser.columnLabel("tag") + ")");
	const rows = w.browser.partRows();
	const by = (id) => rows.find((r) => String(r.id) === id);
	expect(w.browser.cellValue(by("21"), "tag") === "Workshop" && w.browser.cellValue(by("22"), "tag") === "Armory", "a part shows its tag (" + w.browser.cellValue(by("21"), "tag") + ", " + w.browser.cellValue(by("22"), "tag") + ")");
	expect(w.browser.cellValue(by("23"), "tag") == null, "a part with no tag shows none");
	expect(w.browser.statChoices().every((c) => String(c.id) !== "stat:tag"), "Tag is not offered as a number stat for a pill");
	// Sorting by it orders the tagged parts by their text.
	w.hub.columnSets.Habs = "tag,mass";
	w.browser.onAct("head", "tag");
	const order = w.shownIds().filter((id) => id === "21" || id === "22");
	expect(String(w.browser.sortCol) === "tag" && same(order, ["22", "21"]), "a press on its header sorts by tag (" + w.browser.sortCol + ", " + JSON.stringify(order) + ")");
});

// Item: the group modes. Each mode's headers come from the one field it names.
//    A hab tagged "Mercury Mod" once stood under a MERCURY MOD header in TYPE + MAKER
//    (the tag took the type's place when a part had one) beside the HAB group of the
//    untagged habs. The type modes now use the type alone, and BY TAG groups by tag.
function tagWorld(mode) {
	const tabs = [{ name: "Habs", parts: [part(21, "Mercury Hab A"), part(22, "Mercury Hab B"), part(23, "Deimos Armory"), part(24, "Nova Hab"), part(25, "Deimos Workshop")] }];
	const makers = { 21: "Mercury\tHab\tMercury Mod\t", 22: "Mercury\tHab\tMercury Mod\t", 23: "Deimos\tHab\tArmory\t", 24: "Nova Galactic\tHab\t\t", 25: "Deimos\tHab\tWorkshop\t" };
	const w = makeWorld({ tabs, start: 0, answerAll: true, makers });
	w.hub.groupMode = mode;
	w.game.show();
	w.heads = () => w.browser.flat.filter((f) => f.type !== "leaf").map((f) => "  ".repeat(Number(f.depth)) + f.label + " " + f.rows.length);
	w.openAll = () => {
		for (let pass = 0; pass < 3; pass++) {
			for (const f of w.browser.flat.filter((x) => x.type !== "leaf" && x.open !== true)) w.browser.onAct("group", String(f.key));
		}
	};
	w.lines = () => w.browser.flat.map((f) => (f.type === "leaf" ? String(f.row.name) : "[" + f.label + " " + f.rows.length + "]"));
	// Nothing is drawn here, so a menu has no control to stand under.
	w.browser.anchorBelow = () => {};
	return w;
}

scenario("a group header comes from the one field its mode names: type modes never show a tag", () => {
	const type = tagWorld("type");
	expect(same(type.heads(), ["Hab 5"]), "BY TYPE: the habs are one HAB group, tagged or not (" + type.heads().join(" | ") + ")");
	const both = tagWorld("both");
	both.openAll();
	expect(same(both.heads(), ["Hab 5", "  Mercury 2", "  Deimos 2", "  Nova Galactic 1"]), "TYPE + MAKER: HAB, then its makers; no MERCURY MOD header (" + both.heads().join(" | ") + ")");
	expect(both.heads().every((h) => h.indexOf("Mercury Mod") < 0 && h.indexOf("Armory") < 0), "no tag is a header in a type mode");
	const maker = tagWorld("maker");
	expect(same(maker.heads(), ["Deimos 2", "Mercury 2", "Nova Galactic 1"]), "BY MAKER is the makers, as before (" + maker.heads().join(" | ") + ")");
});

scenario("TYPE + MAKER opens the one type group so its makers are in view, until the player closes it", () => {
	const both = tagWorld("both");
	expect(same(both.heads(), ["Hab 5", "  Mercury 2", "  Deimos 2", "  Nova Galactic 1"]), "one type opens and its maker subgroups are listed (" + both.heads().join(" | ") + ")");
	const hab = both.browser.flat.find((f) => f.type === "group" && f.label === "Hab");
	expect(hab !== undefined && hab.open === true, "the sole type group starts open");
	both.browser.onAct("group", String(hab.key));
	expect(same(both.heads(), ["Hab 5"]), "a press on that header closes it (" + both.heads().join(" | ") + ")");
	both.browser.rebuild();
	expect(same(both.heads(), ["Hab 5"]) && both.browser.flat.find((f) => f.type === "group").open !== true, "the close stays closed on the next rebuild");
	const type = tagWorld("type");
	expect(same(type.heads(), ["Hab 5"]), "BY TYPE still starts with the one type closed (" + type.heads().join(" | ") + ")");
	const maker = tagWorld("maker");
	expect(same(maker.heads(), ["Deimos 2", "Mercury 2", "Nova Galactic 1"]), "BY MAKER still lists the makers closed (" + maker.heads().join(" | ") + ")");
	// Two types stay closed, the same as before this rule.
	const mixed = makeWorld({
		tabs: [{ name: "Habs", parts: [part(31, "Hab A"), part(32, "Shield A")] }],
		start: 0, answerAll: true,
		makers: { 31: "Deimos\tHab\t\t", 32: "Horizon\tShield\t\t" },
	});
	mixed.hub.groupMode = "both";
	mixed.game.show();
	const mixedHeads = mixed.browser.flat.filter((f) => f.type !== "leaf").map((f) => f.label + " " + f.rows.length);
	expect(same(mixedHeads, ["Hab 1", "Shield 1"]), "two type groups stay closed (" + mixedHeads.join(" | ") + ")");
});

scenario("BY TAG groups by tag, with the untagged parts in a last group", () => {
	const w = tagWorld("tag");
	expect(same(w.heads(), ["Armory 1", "Mercury Mod 2", "Workshop 1", "No tag 1"]), "one group a tag in A to Z order, then No tag (" + w.heads().join(" | ") + ")");
	w.openAll();
	expect(same(w.lines(), ["[Armory 1]", "Deimos Armory", "[Mercury Mod 2]", "Mercury Hab A", "Mercury Hab B", "[Workshop 1]", "Deimos Workshop", "[No tag 1]", "Nova Hab"]),
		"each part stands under its tag (" + w.lines().join(" | ") + ")");
	expect(w.browser.flat.every((f) => f.type !== "sub"), "a tag group has no groups inside it");
	expect(same(w.shownIds().slice().sort(), ["21", "22", "23", "24", "25"]), "every part is still fed to the game's list (" + w.shownIds().join(",") + ")");
	// A part with no maker keeps its Unsorted group after the tag groups.
	const tabs = [{ name: "Habs", parts: [part(21, "Tagged Hab"), part(22, "Loose Hab")] }];
	const u = makeWorld({ tabs, start: 0, answerAll: true, makers: { 21: "Deimos\tHab\tArmory\t", 22: "\tHab\tArmory\t" } });
	u.hub.groupMode = "tag";
	u.game.show();
	const heads = u.browser.flat.filter((f) => f.type !== "leaf").map((f) => String(f.label));
	expect(same(heads, ["Armory", "Unsorted"]), "a part with no maker is still in Unsorted, after the tag groups (" + heads.join(" | ") + ")");
});

scenario("the game's selection opens the group its part is in, in every mode", () => {
	for (const mode of ["maker", "type", "both", "tag"]) {
		const w = tagWorld(mode);
		// BY TYPE has one group here (every part is a hab), which the first selection opened.
		if (mode !== "type") expect(w.lines().indexOf("Deimos Armory") < 0, mode + ": the part's group starts closed");
		w.list.sel = w.list.entries.findIndex((e) => String(e.uFormID) === "23");
		w.browser.syncList();
		expect(w.lines().indexOf("Deimos Armory") >= 0, mode + ": the selected part's row is in view (" + w.lines().join(" | ") + ")");
	}
});

scenario("the group switch steps off, BY MAKER, BY TYPE, TYPE + MAKER, BY TAG and round again", () => {
	const w = tagWorld("off");
	const hub = { groupMode: "off", saved: [], setSetting(section, key, value) { this.saved.push(section + "/" + key + "=" + value); } };
	for (const name of ["nextGroup", "groupLabel", "groupCaption", "groupsBy"]) hub[name] = w.Hub.proto[name];
	const seen = [];
	for (let i = 0; i < 6; i++) { hub.nextGroup(1); seen.push(hub.groupMode + ":" + hub.groupLabel() + ":" + hub.groupCaption() + ":" + hub.groupsBy()); }
	expect(same(seen, ["maker:BY MAKER:Maker:true", "type:BY TYPE:Type:true", "both:TYPE + MAKER:Type, then maker:true", "tag:BY TAG:Tag:true", "off:GROUP:Off:false", "maker:BY MAKER:Maker:true"]),
		"forward through the five modes (" + seen.join(" | ") + ")");
	expect(same(hub.saved.slice(0, 5), ["Layout/GroupByMaker=maker", "Layout/GroupByMaker=type", "Layout/GroupByMaker=both", "Layout/GroupByMaker=tag", "Layout/GroupByMaker=off"]), "each step is saved (" + hub.saved.join(",") + ")");
	hub.groupMode = "off";
	hub.nextGroup(-1);
	expect(hub.groupMode === "tag", "and back from off is BY TAG (" + hub.groupMode + ")");
	const word = w.Hub.statics.groupWord;
	expect(word("tag") === "tag" && word("both") === "both" && word("1") === "maker" && word("0") === "off" && word("tags") === "off", "the saved word tag loads as BY TAG; an unknown word is off");
});

scenario("SORT offers Tag on every tab, and untagged parts sort last both ways", () => {
	const w = tagWorld("off");
	expect(w.browser.columns().indexOf("tag") < 0, "the tab does not show the Tag column (" + w.browser.columns().join(",") + ")");
	w.browser.openSort();
	let menu = w.menus[w.menus.length - 1];
	const labels = menu.items.map((i) => String(i.label));
	expect(menu.title === "SORT" && labels[0] === "Game order" && labels[labels.length - 1] === "Name" && labels[labels.length - 2] === "Tag" && labels.filter((l) => l === "Tag").length === 1,
		"the SORT list ends ... Tag, Name (" + labels.join(", ") + ")");
	menu.pick("tag", "sort");
	expect(String(w.browser.sortCol) === "tag" && w.browser.sortDesc === false, "picking it sorts by tag, A to Z");
	expect(same(w.shownIds(), ["23", "21", "22", "25", "24"]), "Armory, Mercury Mod (in game order), Workshop, then the untagged part (" + w.shownIds().join(",") + ")");
	expect(w.settings.some((x) => x.section === "Columns" && x.key === "HabsSort" && x.value === "tag"), "the sort is saved for the tab (" + JSON.stringify(w.settings.filter((x) => x.section === "Columns")) + ")");
	w.browser.openSort();
	menu = w.menus[w.menus.length - 1];
	expect(menu.items.find((i) => String(i.label) === "Tag").on === true, "the list marks Tag as the sort in use");
	menu.pick("tag", "sort");
	expect(w.browser.sortDesc === true && same(w.shownIds(), ["25", "21", "22", "23", "24"]), "picking it again reverses the tags; the untagged part is still last (" + w.shownIds().join(",") + ")");
	expect(w.settings.some((x) => x.key === "HabsSort" && x.value === "tag-"), "and that is saved too");
	// A tab that shows the Tag column lists it once, in its column's place.
	w.hub.columnSets.Habs = "tag,mass";
	w.browser.openSort();
	menu = w.menus[w.menus.length - 1];
	expect(menu.items.filter((i) => String(i.label) === "Tag").length === 1, "a tab that shows the Tag column offers Tag once (" + menu.items.map((i) => i.label).join(", ") + ")");
	// Sorted by tag inside maker groups: each maker's parts are in tag order.
	const g = tagWorld("maker");
	g.browser.openSort();
	g.menus[g.menus.length - 1].pick("tag", "sort");
	g.openAll();
	expect(same(g.lines().slice(0, 3), ["[Deimos 2]", "Deimos Armory", "Deimos Workshop"]), "with groups on, the sort orders the parts inside each group (" + g.lines().join(" | ") + ")");
});

scenario("a column's width follows a drag on its divider and is saved on release", () => {
	const w = makeWorld({ tabs: [{ name: "Engines", parts: [part(31, "Engine A")] }], start: 0 });
	w.game.show();
	const b = w.browser;
	const cols = b.columns();
	expect(same(cols, ["hull", "mass", "value"]), "three columns (" + cols.join(",") + ")");
	// A browser wide enough that the columns are not shrunk to keep room for the name.
	const W = 701;
	const PAD = 10;
	const edges = () => [-1, 0, 1, 2].map((i) => b.colX(W, PAD, i, 3));
	const before = edges();
	expect(before[3] - before[2] === 110 && before[2] - before[1] === 75 && before[1] - before[0] === 75, "the default widths are 75, 75 and 110 (" + JSON.stringify(before) + ")");
	const settingsBefore = w.settings.length;
	const savesBefore = w.saves;
	// Press the divider on Mass's left edge and move 30 to the left: Mass grows by 30.
	const grip = { id: "colsize", data: { id: "mass", units: 75, perUnit: 1 } };
	expect(b.onPress(grip, before[1], 100) === true, "a press on a divider starts a drag");
	b.onMove(before[1] - 30, 100);
	const during = edges();
	expect(during[2] - during[1] === 105 && during[3] === before[3] && during[2] === before[2], "the column to the right of the divider is 30 wider, the ones right of it do not move (" + JSON.stringify(during) + ")");
	expect(during[0] === before[0] - 30, "the columns left of it shift by the same 30");
	expect(w.settings.length === settingsBefore && w.saves === savesBefore, "nothing is saved while the pointer moves");
	b.onRelease(before[1] - 30, 100);
	const wrote = w.settings.slice(settingsBefore);
	expect(wrote.length === 1 && wrote[0].section === "Columns" && wrote[0].key === "Engines_ColW" && wrote[0].value === "massw105", "release saves one value under the tab's width key (" + JSON.stringify(wrote) + ")");
	expect(w.saves === savesBefore + 1, "with one settings save (" + (w.saves - savesBefore) + ")");
	expect(String(w.hub.columnSets.Engines_ColW) === "massw105" && same(edges(), during), "the width stays after the drag");

	// Limits: a drag far to the left stops at the widest, far to the right at the narrowest.
	b.onPress({ id: "colsize", data: { id: "mass", units: 105, perUnit: 1 } }, 200, 100);
	b.onMove(-5000, 100);
	const wide = edges();
	b.onMove(5000, 100);
	const narrow = edges();
	b.onRelease(5000, 100);
	// Past the room the name must keep, all columns shrink by one factor: compare shares.
	const share = (e) => (e[2] - e[1]) / (e[3] - e[0]);
	expect(Math.abs(share(wide) - 220 / (75 + 220 + 110)) < 0.001, "the widest a column gets is 220 (share " + share(wide).toFixed(3) + ")");
	expect(narrow[2] - narrow[1] === 48, "the narrowest is 48 (" + (narrow[2] - narrow[1]) + ")");
	expect(wide[0] >= PAD + (W - PAD * 2) * 0.4 - 1, "the name keeps 40% of the row at the widest (" + wide[0] + ")");

	// A press without a move saves nothing.
	const n = w.settings.length;
	b.onPress({ id: "colsize", data: { id: "value", units: 110, perUnit: 1 } }, 300, 100);
	b.onRelease(300, 100);
	expect(w.settings.length === n, "a press on a divider without a move saves nothing");
	// Any other press is not a drag.
	expect(b.onPress({ id: "head", data: "mass" }, 10, 10) === false && b.onPress(null, 10, 10) === false, "a press elsewhere is not a drag");

	// At the default browser width the columns already fill their share: a wider
	// column is taken from the others, never from the name.
	const NARROW = 501;
	b.onPress({ id: "colsize", data: { id: "mass", units: 48, perUnit: 1 } }, 200, 100);
	b.onMove(200 - 150, 100);
	const tight = [-1, 0, 1, 2].map((i) => b.colX(NARROW, PAD, i, 3));
	b.onRelease(200 - 150, 100);
	expect(tight[0] >= PAD + (NARROW - PAD * 2) * 0.4 - 1 && tight[2] - tight[1] > tight[1] - tight[0], "at the default width the name still keeps 40% and the dragged column is the widest of the two (" + JSON.stringify(tight.map((v) => Math.round(v))) + ")");

	// Widths are kept per tab, and Reset to default clears this tab's.
	const parsed = w.Browser.statics.parseWidths("massw48,valuew130,badw5,xw999,w90,mass90");
	expect(same(Object.keys(parsed).sort(), ["mass", "value"]) && parsed.mass === 48 && parsed.value === 130, "a saved list is read entry by entry; entries outside the limits or without the form id-w-width are skipped (" + JSON.stringify(parsed) + ")");
	const m = w.settings.length;
	b.resetColumns();
	const cleared = w.settings.slice(m);
	expect(cleared.some((r) => r.key === "Engines_ColW" && r.value === "") && w.hub.columnSets.Engines_ColW === undefined, "Reset to default clears the tab's widths (" + JSON.stringify(cleared) + ")");
	expect(same(edges(), before), "and the default widths are back");
});

// ---- 8. the review of that build: the width key ------------------------------------------

// A drag of Mass's divider 30 to the left on the open tab, as in the scenario above.
function dragMass(w, from) {
	const b = w.browser;
	const x = b.colX(701, 10, 1, 3);
	b.onPress({ id: "colsize", data: { id: "mass", units: from, perUnit: 1 } }, x, 100);
	b.onMove(x - 30, 100);
	b.onRelease(x - 30, 100);
}
// The width of each of the open tab's three columns, in a browser wide enough not to shrink them.
function widthsOf(w) {
	const e = [-1, 0, 1, 2].map((i) => w.browser.colX(701, 10, i, 3));
	return [e[1] - e[0], e[2] - e[1], e[3] - e[2]];
}

scenario("a tab whose name ends in ColW keeps its own column set and its own widths", () => {
	// A mod tab named "Deck ColW" has the key DeckColW, which is also the first form of
	// the width key of a tab named Deck.
	const tabs = [
		{ name: "Deck", parts: [part(41, "Deck A")] },
		{ name: "Deck ColW", parts: [part(51, "Wide Deck A")] },
	];
	const w = makeWorld({ tabs, start: 1 });
	w.game.show();
	const b = w.browser;
	expect(b.tabKeyNow() === "DeckColW", "the tab's key ends in ColW (" + b.tabKeyNow() + ")");
	b.saveColumns(["mass", "value"]);
	expect(w.settings.some((r) => r.key === "DeckColW" && r.value === "mass,value") && same(b.tabColumns(), ["mass", "value"]), "its column set is saved under its key and shown (" + JSON.stringify(w.settings) + ")");
	const n = w.settings.length;
	dragMass(w, 75);
	const wrote = w.settings.slice(n);
	expect(same(wrote.map((r) => [r.key, r.value]), [["DeckColW_ColW", "massw105"]]), "its widths are saved under its key with the width suffix, apart from the set (" + JSON.stringify(wrote) + ")");
	expect(String(w.hub.columnSets.DeckColW) === "mass,value", "and the set is still there (" + w.hub.columnSets.DeckColW + ")");
	// The tab named Deck does not take the other tab's column set for its widths.
	w.browser.onAct("cat", String(w.tile(["Deck"]).id));
	expect(b.tabKeyNow() === "Deck" && same(widthsOf(w), [75, 75, 110]), "the tab named Deck shows the default widths (" + JSON.stringify(widthsOf(w)) + ")");
	const m = w.settings.length;
	dragMass(w, 75);
	expect(same(w.settings.slice(m).map((r) => [r.key, r.value]), [["Deck_ColW", "massw105"]]), "a drag there writes only its own width key (" + JSON.stringify(w.settings.slice(m)) + ")");
	b.resetColumns();
	expect(String(w.hub.columnSets.DeckColW) === "mass,value" && String(w.hub.columnSets.DeckColW_ColW) === "massw105", "and Reset to default there leaves the other tab's set and widths alone (" + JSON.stringify(w.hub.columnSets) + ")");
	// The two forms are told apart by the key, and for the first form by the value.
	const holds = w.Browser.statics.holdsWidths;
	expect(holds("Habs_ColW", "massw90") && holds("DeckColW_ColW", "massw90") && holds("HabsColW", "massw90,valuew130"), "a width key, and a first-form key with a width list, hold widths");
	expect(!holds("DeckColW", "mass,value") && !holds("Habs", "massw90") && !holds("ColW", "massw90") && !holds("HabsSort", "mass-") && !holds("HabsColW", ""), "a tab's set under a key ending in ColW does not");
	const isList = w.Browser.statics.isWidthList;
	expect(isList("massw90") && isList("hullw48,massw220,valuew130") && !isList("mass,value") && !isList("massw90,value") && !isList("massw999") && !isList("massw47") && !isList("") && !isList("ma.ssw90") && !isList("w90") && !isList("a1w100,b2w100,c3w100,d4w100,e5w100,f6w100,g7w100,h8w100,i9w100"),
		"a width list is entries of id, w and a width in range, and nothing else");
});

scenario("widths saved under the first key form still load, and move to the new key", () => {
	// An ini written before the key changed: EnginesColW=massw90,valuew130.
	const w = makeWorld({ tabs: [{ name: "Engines", parts: [part(31, "Engine A")] }], start: 0 });
	w.hub.columnSets.EnginesColW = "massw90,valuew130";
	w.game.show();
	const b = w.browser;
	expect(same(widthsOf(w), [75, 90, 130]), "the old widths are shown as before (" + JSON.stringify(widthsOf(w)) + ")");
	expect(w.settings.length === 0 && w.saves === 0, "loading them writes nothing");
	// The next drag saves in the new form, keeps the other old width and clears the old key.
	dragMass(w, 90);
	const wrote = w.settings.map((r) => [r.key, r.value]);
	expect(same(wrote, [["EnginesColW", ""], ["Engines_ColW", "massw120,valuew130"]]) && w.saves === 1, "a drag carries them to the new key and clears the old one, in one save (" + JSON.stringify(wrote) + ", saves " + w.saves + ")");
	expect(w.hub.columnSets.EnginesColW === undefined && same(widthsOf(w), [75, 120, 130]), "and the widths stay (" + JSON.stringify(widthsOf(w)) + ")");

	// Reset to default clears old widths too, so they do not come back.
	const w2 = makeWorld({ tabs: [{ name: "Engines", parts: [part(31, "Engine A")] }], start: 0 });
	w2.hub.columnSets.EnginesColW = "massw90";
	w2.game.show();
	w2.browser.resetColumns();
	expect(w2.settings.some((r) => r.key === "EnginesColW" && r.value === "") && w2.hub.columnSets.EnginesColW === undefined && same(widthsOf(w2), [75, 75, 110]), "Reset to default clears the old key (" + JSON.stringify(w2.settings) + ")");

	// The new key wins when a file has both.
	const w3 = makeWorld({ tabs: [{ name: "Engines", parts: [part(31, "Engine A")] }], start: 0 });
	w3.hub.columnSets.EnginesColW = "massw90";
	w3.hub.columnSets.Engines_ColW = "massw150";
	w3.game.show();
	expect(same(widthsOf(w3), [75, 150, 110]), "with both keys in the file the new one is used (" + JSON.stringify(widthsOf(w3)) + ")");
});

// ---- 9. the review of that build: the keys reach the Moved-here rows ---------------------

// Purpose: movedWorld with the hub's real input routing in place of the stub's, so a
//    controller press goes the way it does in the movie: the game's input chain calls
//    wantsEvent before its own handlers.
// Outputs: the world, with press(name) (a press and its release; true when Horizon
//    consumed the press), token(name) (a key token from the plugin, sent only while
//    the movie captures), gameMoves(i) (the game moves its list to row i),
//    arrow(step) (an arrow key on its way to the game's list; true when Horizon kept
//    it), stick(step) (a stick step through the splice; true when Horizon took it)
//    and dpad(step, keyFirst) (one press sent both as an arrow key and a user event).
//    The toy list steps and wraps as the game's does when a key or step reaches it.
function padWorld(extra) {
	const w = movedWorld(extra);
	const P = w.Hub.proto;
	Object.assign(w.hub, {
		pops: [], textOwner: null, arrange: null, heldEvents: {}, lastTextEnd: -100000, lastCancel: -100000, lastOk: -100000,
		lastKey: "", lastKeyAt: 0, debugOn: false, pointerX: 0, pointerY: 0, dragBox: null, hoverBox: null, lastPressAt: 0,
		shown: () => true, folded: () => false, hotkeysAllowed: () => true, syncLog() {},
		boxAt: (x) => (x < 500 ? w.browser : null),
		act: (box, id, data) => { box.onAct(id, data); },
	});
	for (const name of ["wantsEvent", "wantsStick", "capturing", "colorsAsking", "browserKeys", "browserStep", "padEvent", "acceptTop", "cancelTop", "onKey", "onPointer", "onWheel", "topPop", "textGrace", "later", "runLater", "trail"]) w.hub[name] = P[name];
	// The hub's real queue of popups asked for: nothing is built until a frame runs.
	w.hub.dueLater = [];
	// The probe's marks (trail) are off, as with Probe=0: no plugin callback, no host.
	w.hub.trailFrame = false;
	w.hub.callbackLive = false;
	w.hub.host = null;
	w.hub.lines = [];
	w.hub.linesDropped = 0;
	w.hub.stage = {};
	w.exchanges = 0;
	w.hub.exchange = () => { w.exchanges++; };
	Object.defineProperty(w.hub, "popDue", Object.getOwnPropertyDescriptor(P, "popDue"));
	// One settle frame, as the hub's onFrame starts it: what was asked for is built now.
	w.frame = () => { if (w.hub.dueLater.length > 0) w.hub.runLater(); };
	// A menu is on top while it is open, as in the movie.
	w.hub.openPop = (menu) => { w.hub.pops.push(menu); };
	w.hub.closePop = (menu) => { const at = w.hub.pops.indexOf(menu); if (at >= 0) w.hub.pops.splice(at, 1); };
	w.browser.contains2 = (x) => x < 500;
	w.browser.hitAt = () => null;
	// A press and its release, then a frame: presses by hand are many frames apart.
	w.press = (name) => {
		w.env.clock += 10;
		const took = w.hub.wantsEvent(name, true);
		w.hub.wantsEvent(name, false);
		w.frame();
		return took;
	};
	w.token = (name) => { w.env.clock += 10; w.hub.onKey(name); w.frame(); };
	// A pointer press from the plugin's feed, then a frame.
	w.click = (x, y) => { w.env.clock += 10; w.hub.onPointer("D", x, y, true); w.hub.onPointer("U", x, y, true); w.frame(); };
	w.gameMoves = (i) => { w.list.sel = i; w.browser.syncList(); };
	// The same press arriving by a second road: no time passes before it.
	w.pressNow = (name) => {
		const took = w.hub.wantsEvent(name, true);
		w.hub.wantsEvent(name, false);
		return took;
	};
	// An arrow key on its way to the game's list (1 down, -1 up): Horizon hears it on
	// the list's parent first; the list steps only when the key was not kept from it.
	// Returns whether Horizon kept it.
	w.arrowNow = (step) => {
		const ev = { keyCode: step > 0 ? 40 : 38, kept: false, stopImmediatePropagation() { this.kept = true; } };
		if (w.list.parent.keyHeard) w.list.parent.keyHeard(ev);
		if (!ev.kept) { w.list.MoveSelection(step); w.browser.syncList(); }
		return ev.kept;
	};
	w.arrow = (step) => { w.env.clock += 10; return w.arrowNow(step); };
	// A step of the left stick, as the splice hands it over: the game's own body
	// (the list's step) runs only when Horizon does not take it.
	w.stick = (step) => {
		w.env.clock += 10;
		const took = w.hub.wantsStick(true, step > 0 ? 3 : 1);
		if (!took) { w.list.MoveSelection(step); w.browser.syncList(); }
		return took;
	};
	// A D-pad the game sends both ways for one press: as an arrow key to the list
	// and as a user event, in either order.
	w.dpad = (step, keyFirst) => {
		w.env.clock += 10;
		const name = step > 0 ? "Down" : "Up";
		if (keyFirst) { w.arrowNow(step); w.pressNow(name); }
		else { w.pressNow(name); w.arrowNow(step); }
	};
	// Close the Moved here group again: movedWorld opened it with a pointer press.
	const group = w.browser.flat.find((f) => f.type === "group" && String(f.key).indexOf("c:") === 0);
	if (group && group.open) w.browser.onAct("group", group.key);
	w.movedShown = () => w.browser.flat.some((f) => f.type === "leaf" && f.row.moved === true);
	w.quiet = () => w.sent.length === 0 && w.dll.length === 0 && w.list.feeds === 0;
	w.reset();
	return w;
}

scenario("the controller reaches a Moved-here row and opens its menu", () => {
	const w = padWorld();
	const b = w.browser;
	expect(same(w.rowIds(), ["21", "22"]) && !w.movedShown() && !w.hub.capturing(), "Habs lists two game rows and a closed Moved here group; Horizon holds no input");
	// Down inside the game's rows is the game's.
	expect(w.press("Down") === false && String(b.keyRow) === "" && !w.movedShown(), "a Down on the first row is not consumed and changes nothing");
	w.gameMoves(1);
	// The first Down on the last game row opens the group; the game still gets the press.
	const selBefore = w.list.sel;
	w.reset();
	expect(w.press("Down") === false && w.movedShown() && String(b.keyRow) === "" && !w.hub.capturing(), "the first Down on the last game row opens Moved here and is not consumed (keyRow " + JSON.stringify(b.keyRow) + ")");
	expect(w.notes.indexOf("MOVED keys armed") >= 0, "the log says so (" + w.notes.join("; ") + ")");
	// The next Down moves the keys to the first Moved-here row and is consumed.
	expect(w.press("Down") === true && String(b.keyRow) === "32" && w.hub.capturing(), "the next Down is consumed and the keys stand on the moved part (keyRow " + JSON.stringify(b.keyRow) + ")");
	expect(w.notes.some((n) => n === "MOVED keys on rows=1"), "the log says so, with a count and no name (" + w.notes.join("; ") + ")");
	expect(w.list.disableInput === true && w.list.sel === selBefore, "the game's list is paused and its selection has not moved");
	expect(w.quiet() && w.game.placed.length === 0 && w.game.previews.length === 0, "nothing was sent to the game or the plugin on the way (" + JSON.stringify(w.sent.map((e) => e.name)) + ", " + JSON.stringify(w.dll.map((e) => e.kind)) + ")");
	expect(w.menus.length === 0, "and no menu is open yet");
	// Accept opens the menu a pointer press on the row opens, with its first row focused.
	w.press("Accept");
	const menu = w.menus[w.menus.length - 1];
	const labels = menu ? menu.items.map((it) => String(it.label)) : [];
	expect(w.menus.length === 1 && same(labels, ["Place part", "Assign\u2026", "Move back to Engines", "Reset part"]), "Accept opens the moved-part menu (" + labels.join(" | ") + ")");
	expect(menu !== undefined && menu.focused === true && String(b.movedSel) === "32", "with its first row focused, for the part the keys stand on");
	expect(w.game.placed.length === 0, "Accept did not place the game's selected part");
	// Move back from the menu: the part leaves, and the keys go back to the game.
	w.hub.closePop(menu);
	menu.pick("back");
	const line = w.calls("assign").map((c) => c.text.split("\t"));
	expect(line.length === 1 && line[0][0] === "32" && line[0][6] === "C" && w.movedId() === undefined, "Move back works from there as with the pointer (" + JSON.stringify(line) + ")");
	expect(String(b.keyRow) === "" && !w.hub.capturing() && w.list.disableInput === false, "the row is gone, so the keys are the game's again and its list takes input");
	expect(w.notes.some((n) => n === "MOVED keys off why=gone"), "the log has why (" + w.notes.filter((n) => n.indexOf("MOVED keys") === 0).join("; ") + ")");
});

scenario("leaving the Moved-here rows: Up, B, Esc, a press, the game", () => {
	// Two parts moved to Habs, to walk between.
	const two = { makers: { 31: "Slayton Aerospace\tEngine\t\tHabs", 32: "Slayton Aerospace\tEngine\tFast\tHabs" }, shipped: {} };
	const enter = () => {
		const w = padWorld(two);
		w.gameMoves(1);
		w.press("Down");
		w.press("Down");
		w.reset();
		return w;
	};
	let w = enter();
	const moved = w.shownIds().filter((id) => id.indexOf("find:") === 0).length;
	expect(moved === 2 && String(w.browser.keyRow).length > 0, "two parts are moved here and the keys stand on the first (" + w.browser.keyRow + ")");
	const first = String(w.browser.keyRow);
	// Down and Up walk the rows; Down on the last stays; the D-pad arrives as an event.
	w.press("Down");
	const second = String(w.browser.keyRow);
	expect(second !== first && second.length > 0, "Down moves to the second moved part (" + first + " to " + second + ")");
	w.press("Down");
	expect(String(w.browser.keyRow) === second, "Down on the last one stays there");
	w.press("Up");
	expect(String(w.browser.keyRow) === first, "Up moves back to the first");
	// The same keys as tokens from the plugin (the keyboard) walk the same way.
	w.token("down");
	expect(String(w.browser.keyRow) === second, "an arrow key token walks the rows too");
	w.token("up");
	// Other keys are held and do nothing; nothing reached the game.
	w.token("left");
	w.press("XButton");
	expect(String(w.browser.keyRow) === first && w.quiet() && w.list.sel === 1, "other keys do nothing, and nothing was sent to the game while walking");
	// Up on the first row gives the keys back.
	w.press("Up");
	expect(String(w.browser.keyRow) === "" && !w.hub.capturing() && w.list.disableInput === false, "Up on the first moved part gives the keys back to the game's list");
	expect(w.notes.some((n) => n === "MOVED keys off why=up"), "the log has why");
	expect(w.press("Up") === false && w.press("Accept") === false, "after that Up and Accept are the game's again");

	// B (Cancel) and Esc.
	w = enter();
	w.press("Cancel");
	expect(String(w.browser.keyRow) === "" && !w.hub.capturing() && w.notes.some((n) => n === "MOVED keys off why=cancel"), "B gives the keys back");
	w = enter();
	w.token("cancel");
	expect(String(w.browser.keyRow) === "" && !w.hub.capturing(), "Esc gives the keys back");

	// B with the menu open closes the menu first, and the keys stay on the row.
	w = enter();
	w.press("Accept");
	expect(w.hub.pops.length === 1, "the menu is open");
	w.hub.pops[0].onKey = () => false;
	w.press("Cancel");
	expect(w.hub.pops.length === 0 && String(w.browser.keyRow).length > 0, "B closes the menu and the keys stay on the row");

	// A pointer press outside the browser: the keys go back, and the press does nothing else.
	w = enter();
	w.click(900, 300);
	expect(String(w.browser.keyRow) === "" && w.notes.some((n) => n === "MOVED keys off why=press outside") && w.quiet(), "a press outside the browser gives the keys back");
	// A pointer press on a game row: the keys go back and the press places the part, as always.
	w = enter();
	w.browser.hitAt = () => ({ id: "leaf", data: "21" });
	w.click(100, 300);
	expect(String(w.browser.keyRow) === "" && same(w.game.placed, [21]), "a press on a game row gives the keys back and places that part (" + JSON.stringify(w.game.placed) + ")");
	// A pointer press on the moved row itself opens its menu, as before.
	w = enter();
	const rowId = w.movedId();
	w.browser.hitAt = () => ({ id: "leaf", data: rowId });
	w.click(100, 300);
	expect(String(w.browser.keyRow) === "" && w.menus.length === 1 && w.game.placed.length === 0, "a press on the moved row opens its menu and places nothing");

	// The game moves its own selection, changes the tab or hides the palette.
	w = enter();
	w.gameMoves(0);
	expect(String(w.browser.keyRow) === "" && w.notes.some((n) => n === "MOVED keys off why=list"), "when the game's selection moves, the keys are its list's again");
	w = enter();
	w.browser.onAct("cat", String(w.tile(["Engines"]).id));
	expect(String(w.browser.keyRow) === "" && !w.hub.capturing(), "a tab change ends it");
	w = enter();
	w.game.hide();
	expect(String(w.browser.keyRow) === "" && w.notes.some((n) => n === "MOVED keys off why=hidden"), "a hidden palette ends it");
	w = enter();
	w.browser.setReadOnly(true);
	expect(String(w.browser.keyRow) === "" && w.list.disableInput === false && w.notes.some((n) => n === "MOVED keys off why=read only"), "Flight Check ends it and the game's list takes input again");
	w = enter();
	w.browser.endKeys("hidden");
	w.browser.endKeys("hidden");
	expect(String(w.browser.keyRow) === "" && !w.hub.capturing() && w.list.disableInput === false && w.notes.filter((n) => n === "MOVED keys off why=hidden").length === 1,
		"a folded or hidden browser ends it (the hub's call), once");

	// Place from the menu leaves for the part's own tab with the keys given back.
	w = enter();
	w.press("Accept");
	const menu = w.menus[w.menus.length - 1];
	w.hub.closePop(menu);
	w.reset();
	menu.pick("place");
	expect(String(w.browser.keyRow) === "" && w.game.index === 1 && w.game.placed.length === 1, "Place opens the part's own tab, places it and gives the keys back (index " + w.game.index + ", placed " + JSON.stringify(w.game.placed) + ")");
});

scenario("the step to the Moved-here rows is only taken where it can be", () => {
	// No moved part on the tab: Down is never looked at twice.
	const plain = padWorld({ makers: {}, shipped: {} });
	plain.gameMoves(1);
	expect(plain.press("Down") === false && plain.press("Down") === false && String(plain.browser.keyRow) === "" && plain.notes.length === 0 && plain.quiet(), "a tab without moved parts never takes a Down");
	// Up never starts it, and a Down away from the end forgets a first Down at the end.
	// Three game rows here: a move from the last row to the first is the list's wrap,
	// which section 10 covers; a move to a middle row is not.
	const w = padWorld({ tabs: [{ name: "Habs", parts: [part(21, "Hab A"), part(22, "Hab B"), part(23, "Hab C")], stat: "$VALUE" }, { name: "Engines", parts: [part(31, "Engine A"), part(32, "Engine B")] }] });
	w.gameMoves(2);
	expect(w.press("Up") === false && String(w.browser.keyRow) === "", "Up does not start it");
	w.press("Down");
	w.gameMoves(1);
	expect(w.press("Down") === false && String(w.browser.keyRow) === "", "a Down away from the last row is the game's");
	w.gameMoves(2);
	expect(w.press("Down") === false && String(w.browser.keyRow) === "", "and back on the last row the first Down only opens the group again");
	expect(w.press("Down") === true, "the one after it moves the keys");
	// While a Horizon popup, the category grid, a lap, Flight Check or a hidden palette is up.
	const blocked = (label, arrange) => {
		const x = padWorld();
		x.gameMoves(1);
		arrange(x);
		const a = x.press("Down");
		const c = x.press("Down");
		expect(String(x.browser.keyRow) === "", label + ": the keys do not move to the moved parts (consumed " + a + ", " + c + ")");
	};
	blocked("a popup is open", (x) => { x.hub.pops.push({ onKey: () => true }); });
	blocked("the category grid is open", (x) => { x.browser.grid = true; });
	blocked("Flight Check is open", (x) => { x.browser.readOnly = true; });
	blocked("the browser is folded", (x) => { x.hub.folded = () => true; });
	blocked("the hangar view or a rename field is up", (x) => { x.hub.hotkeysAllowed = () => false; });
	blocked("the palette is hidden", (x) => { x.game.hide(); });
	blocked("the lap is running", (x) => { x.browser.lap = { steps: 0 }; });
	// A tab with no game rows: the first Down moves the keys.
	const only = padWorld({ tabs: [{ name: "Habs", parts: [], stat: "$VALUE" }, { name: "Engines", parts: [part(31, "Engine A"), part(32, "Engine B")] }] });
	expect(only.rowIds().length === 0 && only.shownIds().length === 1, "a tab with only a moved part (" + JSON.stringify(only.shownIds()) + ")");
	expect(only.press("Down") === true && String(only.browser.keyRow) === "32", "the first Down moves the keys there");
	only.press("Up");
	expect(String(only.browser.keyRow) === "" && only.list.disableInput === true, "and giving them back leaves the empty game list paused, as it was");
	// The category grid still closes on B and a press outside, as before.
	const g = padWorld();
	g.browser.onAct("grid", null);
	expect(g.hub.capturing() && g.browser.grid === true, "the open category grid holds the keys");
	g.press("Cancel");
	expect(g.browser.grid === false && !g.hub.capturing(), "B closes it");
	g.browser.onAct("grid", null);
	g.hub.onPointer("D", 900, 300, true);
	expect(g.browser.grid === false, "and so does a press outside the browser");
});

scenario("an arrow key at the end of the game's rows walks into the Moved-here rows instead of wrapping", () => {
	const two = { makers: { 31: "Slayton Aerospace\tEngine\t\tHabs", 32: "Slayton Aerospace\tEngine\tFast\tHabs" }, shipped: {} };
	const w = padWorld(two);
	const b = w.browser;
	expect(typeof w.list.parent.keyHeard === "function", "Horizon listens for key presses on the list's parent, ahead of the list");
	// Inside the game's rows the arrow is the list's.
	expect(w.arrow(1) === false && w.list.sel === 1 && String(b.keyRow) === "", "Down on the first row is the list's: it moves to the last game row");
	// On the last game row the list would wrap to its first row. Horizon takes that one press.
	w.reset();
	expect(w.arrow(1) === true && String(b.keyRow) === "31" && w.list.sel === 1 && w.hub.capturing(), "Down on the last game row is kept from the list and the keys stand on the first moved part (keyRow " + JSON.stringify(b.keyRow) + ", selection " + w.list.sel + ")");
	expect(w.movedShown() && w.list.disableInput === true && w.quiet(), "the Moved here group is open, the list is paused and nothing was sent to the game");
	expect(w.notes.some((n) => n === "MOVED keys on rows=2") && w.notes.indexOf("MOVED keys armed") < 0, "one press was enough (" + w.notes.join("; ") + ")");
	// While the keys stand there an arrow that still reaches the movie is kept from the list
	// and does nothing: the plugin's key token or the user event does the walking.
	expect(w.arrow(1) === true && w.arrow(-1) === true && String(b.keyRow) === "31" && w.list.sel === 1, "an arrow on its way to the paused list is kept and changes nothing");
	w.token("down");
	expect(String(b.keyRow) === "32", "the key token walks to the second moved part");
	// Another key is never touched.
	const enter = { keyCode: 13, kept: false, stopImmediatePropagation() { this.kept = true; } };
	w.list.parent.keyHeard(enter);
	expect(enter.kept === false, "a key that is not an arrow goes on to the list untouched");
	// Up on the first moved part gives the keys back; the list has not moved.
	w.token("up");
	w.token("up");
	expect(String(b.keyRow) === "" && w.list.sel === 1 && w.list.disableInput === false, "Up on the first moved part gives the keys back with the selection where it was");
	expect(w.arrow(-1) === false && w.list.sel === 0, "and the next Up is the list's again");

	// A tab without moved parts wraps as it always did.
	const plain = padWorld({ makers: {}, shipped: {} });
	plain.gameMoves(1);
	expect(plain.arrow(1) === false && plain.list.sel === 0 && plain.notes.length === 0, "a tab without moved parts wraps to its first row as before");
	// With list wrap turned off in the game the step is the same.
	const clamp = padWorld(two);
	clamp.list.wrap = false;
	clamp.gameMoves(1);
	expect(clamp.arrow(1) === true && String(clamp.browser.keyRow) === "31", "with list wrap off the Down on the last game row walks in the same way");

	// A D-pad the game sends as an arrow key and as a user event: one press, one step.
	for (const keyFirst of [true, false]) {
		const order = keyFirst ? "key first" : "event first";
		const d = padWorld(two);
		d.dpad(1, keyFirst);
		expect(d.list.sel === 1 && String(d.browser.keyRow) === "", order + ": Down from the first row moves the list one row and no further");
		d.dpad(1, keyFirst);
		expect(String(d.browser.keyRow) === "31" && d.list.sel === 1, order + ": Down on the last game row lands on the first moved part, not the second (keyRow " + JSON.stringify(d.browser.keyRow) + ")");
		d.dpad(1, keyFirst);
		expect(String(d.browser.keyRow) === "32", order + ": the next Down walks one row");
		d.dpad(-1, keyFirst);
		expect(String(d.browser.keyRow) === "31", order + ": Up walks one row back");
		d.dpad(-1, keyFirst);
		expect(String(d.browser.keyRow) === "" && d.list.sel === 1, order + ": Up on the first moved part gives the keys back and the list does not also step up (selection " + d.list.sel + ")");
		d.dpad(-1, keyFirst);
		expect(d.list.sel === 0 && String(d.browser.keyRow) === "", order + ": the Up after that is the list's");
	}
	// The same press is only ignored for a moment: a second press is a second step.
	const quick = padWorld(two);
	quick.gameMoves(1);
	quick.arrow(1);
	quick.pressNow("Down");
	expect(String(quick.browser.keyRow) === "31", "the press that brought the keys there does not also walk on");
	quick.env.clock += 6;
	quick.pressNow("Down");
	expect(String(quick.browser.keyRow) === "32", "six frames later a Down is a new press");
});

scenario("the left stick walks from the game's rows into the Moved-here rows", () => {
	const two = { makers: { 31: "Slayton Aerospace\tEngine\t\tHabs", 32: "Slayton Aerospace\tEngine\tFast\tHabs" }, shipped: {} };
	const w = padWorld(two);
	const b = w.browser;
	expect(w.stick(1) === false && w.list.sel === 1 && String(b.keyRow) === "", "a stick step down inside the game's rows is the game's");
	w.reset();
	expect(w.stick(1) === true && String(b.keyRow) === "31" && w.list.sel === 1 && w.quiet(), "a step down on the last game row moves the keys to the first moved part; the list does not wrap");
	expect(w.stick(1) === true && String(b.keyRow) === "32", "the stick walks on to the second moved part");
	expect(w.stick(1) === true && String(b.keyRow) === "32", "and stays on the last one");
	// Not a step, or a step sideways: held, and nothing moves.
	w.env.clock += 10;
	expect(w.hub.wantsStick(false, 3) === true && w.hub.wantsStick(true, 2) === true && w.hub.wantsStick(true, 4) === true && String(b.keyRow) === "32", "stick input that is not a step up or down is held and does nothing");
	// Accept opens the menu; the stick is held under it and does not walk the rows behind.
	w.press("Accept");
	expect(w.hub.pops.length === 1, "Accept opens the moved-part menu");
	expect(w.stick(-1) === true && String(b.keyRow) === "32", "under the menu the stick is held and the rows behind do not move");
	w.hub.closePop(w.hub.pops[0]);
	expect(w.stick(-1) === true && String(b.keyRow) === "31", "a step up walks back");
	expect(w.stick(-1) === true && String(b.keyRow) === "" && w.list.sel === 1 && w.list.disableInput === false, "a step up on the first moved part gives the keys back");
	expect(w.stick(-1) === false && w.list.sel === 0, "and the next step up is the game's");

	// A splice that passes nothing, as before this change: the stick is held only while
	// Horizon holds the input, and never starts the walk.
	const old = padWorld(two);
	old.gameMoves(1);
	expect(old.hub.wantsStick() === false && String(old.browser.keyRow) === "", "with no arguments the stick is left to the game");
	old.press("Down");
	old.press("Down");
	expect(String(old.browser.keyRow) === "31" && old.hub.wantsStick() === true && String(old.browser.keyRow) === "31", "and held, without walking, while the keys stand on a moved part");

	// Where the step is not Horizon's to take.
	const plain = padWorld({ makers: {}, shipped: {} });
	plain.gameMoves(1);
	let asked = 0;
	plain.hub.hotkeysAllowed = () => { asked++; return true; };
	expect(plain.stick(1) === false && plain.list.sel === 0 && plain.notes.length === 0, "a tab without moved parts wraps as before");
	plain.arrow(1);
	plain.press("Down");
	expect(asked === 0 && plain.browser.movedListed === false, "and a step there ends at the first question: no game clip is looked at");
	const blocked = (label, arrange) => {
		const x = padWorld(two);
		x.gameMoves(1);
		arrange(x);
		x.stick(1);
		x.arrow(1);
		expect(String(x.browser.keyRow) === "", label + ": neither the stick nor an arrow key moves the keys to the moved parts");
	};
	blocked("a popup is open", (x) => { x.hub.pops.push({ onKey: () => true }); });
	blocked("the category grid is open", (x) => { x.browser.grid = true; });
	blocked("Flight Check is open", (x) => { x.browser.readOnly = true; });
	blocked("the browser is folded", (x) => { x.hub.folded = () => true; });
	blocked("the hangar view or a rename field is up", (x) => { x.hub.hotkeysAllowed = () => false; });
	blocked("the lap is running", (x) => { x.browser.lap = { steps: 0 }; });
	// The category grid holds the keys too, and the stick does not walk it (as before).
	const g = padWorld(two);
	g.browser.onAct("grid", null);
	const focus = g.browser.gridFocus;
	expect(g.stick(1) === true && g.browser.gridFocus === focus && String(g.browser.keyRow) === "", "with the category grid open the stick is held and moves nothing, as before");
});

// ---- 10. the review of those fixes -------------------------------------------------------

// Purpose: padWorld with four parts moved to Habs, so a press that steps twice shows,
//    and one(step, roads): a single press delivered by each named road in turn, with
//    no time between them, as the game and the plugin deliver one press.
// Roads: "token" is the plugin's key token (the plugin sends it only when the movie
//    was capturing as the press began); "event" is the Down or Up user event; "stick"
//    is a stick step through the splice (the game's own step runs when Horizon does
//    not take it); "arrow" is the arrow key on its way to the game's list.
// Outputs: the world, with one(), moved() (the form ids of the Moved-here rows in
//    list order) and at() (which of them the keys stand on; -1 when none).
// ---- the part menu of the parts list ------------------------------------------------------

// Purpose: the controller world with the part menu's setting as given, and the two roads
//    an Accept takes to the game's list.
// Outputs: the world; enterUp(): Enter let go on the game's list (the controller's
//    Accept reaches the list the same way). Horizon hears it on the list's parent
//    first; when it is not kept, the game's list places its selected part, as the game
//    does. Returns whether Horizon kept it. accept(): the controller's Accept as the
//    user event, press and release, then a frame.
function menuWorld(on, extra) {
	const w = padWorld(extra);
	w.hub.partMenu = on;
	w.hub.acceptBusy = w.Hub.proto.acceptBusy;
	w.keyUp = (code) => {
		const ev = { type: "keyUp", keyCode: code, kept: false, stopImmediatePropagation() { this.kept = true; } };
		if (w.list.parent.keyUpHeard) w.list.parent.keyUpHeard(ev);
		return ev.kept;
	};
	w.enterUpNow = () => {
		const kept = w.keyUp(13);
		if (!kept && !w.list.disableInput) w.list.parent.onListEntrySelected();
		w.frame();
		return kept;
	};
	w.enterUp = () => { w.env.clock += 10; return w.enterUpNow(); };
	// Enter going down on the list; false when the press went on to the list.
	w.enterDown = () => {
		const ev = { type: "keyDown", keyCode: 13, kept: false, stopImmediatePropagation() { this.kept = true; } };
		if (w.list.parent.keyHeard) w.list.parent.keyHeard(ev);
		return ev.kept;
	};
	w.labels = () => { const m = w.menus[w.menus.length - 1]; return m ? m.items.map((it) => String(it.label)) : []; };
	// The open menu takes Accept as the real one does: it closes and acts on its focused row.
	w.acts = (data) => { const m = w.menus[w.menus.length - 1]; m.onKey = (k) => { if (k === "ok") { w.hub.closePop(m); m.pick(data); } }; return m; };
	return w;
}

scenario("a press on a part of the list opens the part menu, and Place part places it", () => {
	const w = menuWorld(true);
	expect(w.Hub.create().partMenu === true, "the part menu is on unless the player turned it off");
	w.reset();
	w.browser.onAct("leaf", "22");
	expect(w.menus.length === 0 && w.hub.capturing(), "the press only asks for the menu: it is built on the next frame, and Horizon holds the input until then");
	w.frame();
	const menu = w.menus[w.menus.length - 1];
	expect(w.menus.length === 1 && same(w.labels(), ["Place part", "Assign\u2026", "Reset part"]) && menu.title === "PART", "the menu offers Place part, Assign and Reset part (" + w.labels().join(" | ") + ")");
	expect(menu.items[2].accent === true && menu.items[0].accent !== true && menu.focused === false, "Reset part is set apart like the Moved-here menu's, and a pointer press focuses no row");
	expect(w.game.placed.length === 0, "the press itself places nothing");
	expect(w.list.sel === 1 && same(w.game.previews, [22]), "the pressed part is selected, so the game previews it and the card shows it (selection " + w.list.sel + ", previews " + JSON.stringify(w.game.previews) + ")");
	expect(same(w.notes.filter((n) => n.indexOf("PART") === 0), ["PART menu key=0"]), "the log says so, with no part name (" + w.notes.join("; ") + ")");
	// Place part: the call a press made before.
	w.hub.closePop(menu);
	w.reset();
	menu.pick("place");
	expect(same(w.game.placed, [22]) && w.menus.length === 1, "Place part places the pressed part (placed " + JSON.stringify(w.game.placed) + ")");

	// Assign opens the panel for that row.
	const a = menuWorld(true);
	a.browser.onAct("leaf", "21");
	a.frame();
	a.menus[0].pick("assign");
	expect(a.assignOpened.length === 1 && String(a.assignOpened[0].id) === "21" && a.game.placed.length === 0, "Assign opens the panel for the pressed part and places nothing");

	// Reset part: one reset line, as the panel's RESET.
	const r = menuWorld(true, { makers: { 22: "Deimos	Hab	Big	", 32: "Slayton Aerospace	Engine	Fast	Habs" }, shipped: {} });
	r.browser.onAct("leaf", "22");
	r.frame();
	r.reset();
	r.menus[0].pick("reset");
	const line = r.calls("assign").map((c) => c.text.split("\t"));
	expect(line.length === 1 && line[0][0] === "22" && line[0][6] === "R" && r.notes.indexOf("PART reset") >= 0, "Reset part sends one reset line for the part (" + JSON.stringify(line) + ")");
	expect(r.game.placed.length === 0 && String(r.browser.jumpHint || "") === "", "and places nothing");
	// A reset the plugin does not store says why on the hint line.
	const f = menuWorld(true, { assignReply: "fail files" });
	f.browser.onAct("leaf", "22");
	f.frame();
	f.menus[0].pick("reset");
	expect(String(f.browser.jumpHint || "").length > 0 && f.notes.indexOf("PART reset") < 0, "a reset that was not stored says why under the controls (" + f.browser.jumpHint + ")");

	// A Moved-here row keeps its own menu.
	const m = menuWorld(true);
	const group = m.browser.flat.find((x) => x.type === "group" && String(x.key).indexOf("c:") === 0);
	m.browser.onAct("group", group.key);
	m.browser.onAct("leaf", String(m.movedId()));
	m.frame();
	expect(same(m.labels(), ["Place part", "Assign\u2026", "Move back to Engines", "Reset part"]), "a Moved-here row still opens the Moved-here menu");
});

scenario("with the part menu off a press places the part at once, as before", () => {
	const w = menuWorld(false);
	w.reset();
	w.browser.onAct("leaf", "22");
	w.frame();
	expect(same(w.game.placed, [22]) && w.menus.length === 0 && !w.hub.capturing(), "one press places the part and no menu opens (placed " + JSON.stringify(w.game.placed) + ")");
	expect(w.notes.every((n) => n.indexOf("PART") !== 0), "nothing is logged for it");
	// Enter and the controller's Accept are the game's.
	w.gameMoves(0);
	w.reset();
	expect(w.enterUp() === false && same(w.game.placed, [21]) && w.menus.length === 0, "Enter on the list places the selected part, as the game does");
	// The setting from the plugin's blob.
	const P = w.Hub.proto;
	const hub = w.Hub.create();
	P.applyKey.call(hub, "partmenu", "0");
	const off = hub.partMenu;
	P.applyKey.call(hub, "partmenu", "1");
	expect(off === false && hub.partMenu === true, "PartMenu=0 turns it off and 1 turns it on");
});

scenario("where the part menu does not apply, a press is what it was", () => {
	// The Upgrade screen's list: the game's own handler applies the entry.
	const up = menuWorld(true);
	up.browser.upgrade = true;
	up.reset();
	up.browser.onAct("leaf", "22");
	up.frame();
	expect(up.menus.length === 0 && up.game.placed.length === 1, "on the Upgrade screen a press applies the entry and opens no menu");
	expect(up.enterUp() === false && up.menus.length === 0, "and Enter there is the game's");
	// Read only (Flight Check): nothing is placed and no menu opens.
	const ro = menuWorld(true);
	ro.browser.readOnly = true;
	ro.reset();
	ro.browser.onAct("leaf", "22");
	ro.frame();
	expect(ro.menus.length === 0 && ro.game.placed.length === 0, "a read-only list opens no menu and places nothing");
	// The browser is off the screen (Hide all) or folded to its tab: a menu would open
	// under a row that is not drawn, so Enter is the game's and it places the part.
	for (const how of ["hidden", "folded"]) {
		const off = menuWorld(true);
		off.gameMoves(1);
		if (how === "hidden") off.browser.visible = false; else off.browser.collapsed = true;
		off.reset();
		expect(off.enterUp() === false && off.menus.length === 0 && !off.hub.capturing() && same(off.game.placed, [22]), "with the browser " + how + ", Enter opens no menu and the game places the part (placed " + JSON.stringify(off.game.placed) + ")");
		expect(off.notes.every((n) => n.indexOf("PART menu") !== 0), "and no menu is logged");
		if (how === "hidden") off.browser.visible = true; else off.browser.collapsed = false;
		off.reset();
		expect(off.enterUp() === true && (off.frame(), off.menus.length === 1), "back on screen, Enter opens the menu again");
	}
	// A row the game does not list on the open tab.
	const gone = menuWorld(true);
	gone.reset();
	gone.browser.onAct("leaf", "99");
	gone.frame();
	expect(gone.menus.length === 0 && gone.game.placed.length === 0 && gone.notes.indexOf("PLACE skipped, not on the open list") >= 0, "a part that is not on the open list opens no menu");
});

scenario("Enter or the controller's Accept on the list opens the part menu with Place part focused", () => {
	const w = menuWorld(true);
	w.gameMoves(1);
	w.reset();
	expect(typeof w.list.parent.keyUpHeard === "function", "Horizon hears key releases on the list's parent, ahead of the list");
	expect(w.enterUp() === true && w.game.placed.length === 0, "Enter let go on the list is kept from it: the game places nothing");
	const menu = w.menus[w.menus.length - 1];
	expect(w.menus.length === 1 && same(w.labels(), ["Place part", "Assign\u2026", "Reset part"]) && menu.focused === true, "the part menu opens for the selected part with its first row focused");
	expect(same(w.notes.filter((n) => n.indexOf("PART") === 0), ["PART menu key=1"]), "the log says a key asked (" + w.notes.join("; ") + ")");
	// While the menu is open, an Enter that still reaches the list is the menu's.
	expect(w.enterUp() === true && w.game.placed.length === 0 && w.menus.length === 1, "with the menu open, Enter on the list is kept and does nothing there");
	// Accept on Place part: the part is placed once, whichever way the same press also reaches the list.
	w.acts("place");
	w.reset();
	w.press("Accept");
	expect(same(w.game.placed, [22]) && !w.hub.capturing(), "Accept on Place part places the part and closes the menu (placed " + JSON.stringify(w.game.placed) + ")");
	expect(w.enterUpNow() === true && same(w.game.placed, [22]) && w.menus.length === 1, "the same press arriving at the list as Enter is kept: the part is not placed twice and no second menu opens");
	// A new press, later, is a new Accept.
	w.reset();
	expect(w.enterUp() === true && w.menus.length === 2 && w.game.placed.length === 0, "the next Enter opens the menu again");
	// The other order: the list hears Enter before the user event's release.
	const menu2 = w.acts("place");
	w.reset();
	w.env.clock += 10;
	w.hub.wantsEvent("Accept", true);
	expect(w.enterUpNow() === true && w.game.placed.length === 0, "Enter reaching the list before the release is kept while the menu is open");
	w.hub.wantsEvent("Accept", false);
	w.frame();
	expect(same(w.game.placed, [22]) && w.hub.pops.indexOf(menu2) < 0, "and the release then places the part once");

	// A key that acts on its press and is held: the plugin's key token places the part
	// while Enter is still down, and the release comes long after the menu closed.
	const h = menuWorld(true);
	h.gameMoves(1);
	h.reset();
	expect(h.enterDown() === false && h.enterUp() === true && h.menus.length === 1, "Enter pressed and let go on the list opens the menu; the press itself goes on to the list");
	h.acts("place");
	h.reset();
	h.env.clock += 10;
	expect(h.enterDown() === false, "with the menu open the press of Enter still goes on to the list");
	h.hub.onKey("ok");
	expect(same(h.game.placed, [22]) && !h.hub.capturing(), "the key token places the part on the press");
	h.env.clock += 150;
	expect(h.enterDown() === false, "the held key repeats");
	h.env.clock += 650;
	expect(h.enterUpNow() === true && same(h.game.placed, [22]) && h.menus.length === 1, "let go much later, that Enter is still the menu's: nothing is placed twice and no menu opens (placed " + JSON.stringify(h.game.placed) + ", menus " + h.menus.length + ")");
	h.reset();
	expect(h.enterDown() === false && h.enterUp() === true && h.menus.length === 2 && h.game.placed.length === 0, "the next press and release open the menu again");
	// With the menu off nothing is remembered: Enter is the game's, press and release.
	const o = menuWorld(false);
	o.gameMoves(0);
	o.browser.onAct("group", o.browser.flat.find((x) => x.type === "group" && String(x.key).indexOf("c:") === 0).key);
	o.browser.onAct("leaf", String(o.movedId()));
	o.frame();
	expect(o.menus.length === 1 && o.hub.capturing(), "with the part menu off a Moved-here row still opens its menu");
	o.enterDown();
	o.hub.closePop(o.menus[0]);
	o.reset();
	o.env.clock += 800;
	expect(o.enterUpNow() === false && o.game.placed.length === 1, "and an Enter let go on the list is the game's, as it was before the part menu");

	// Other keys on the list are untouched, and an arrow's release steps nothing.
	const k = menuWorld(true);
	k.gameMoves(1);
	k.reset();
	expect(k.keyUp(32) === false && k.keyUp(40) === false && k.keyUp(38) === false, "the release of another key goes on to the list");
	expect(String(k.browser.keyRow) === "" && k.list.sel === 1 && k.menus.length === 0 && k.quiet(), "and changes nothing: an arrow steps on its press only");
	// With the keys on a Moved-here row the list is paused; Accept there is that row's menu.
	k.arrow(1);
	expect(String(k.browser.keyRow) === "32" && k.hub.capturing(), "the keys walk to the Moved-here row as before");
	expect(k.enterUp() === true && k.game.placed.length === 0 && k.menus.length === 0, "an Enter that reaches the paused list is kept and opens no part menu");
	k.press("Accept");
	expect(same(k.labels(), ["Place part", "Assign\u2026", "Move back to Engines", "Reset part"]), "Accept opens the Moved-here menu there");
	// No selected entry: nothing to open, the release is the list's.
	const none = menuWorld(true);
	none.list.entries = [];
	expect(none.keyUp(13) === false && none.menus.length === 0, "with no selected part Enter is left to the list");
});

function walkWorld() {
	const tabs = [
		{ name: "Habs", parts: [part(21, "Hab A"), part(22, "Hab B")], stat: "$VALUE" },
		{ name: "Engines", parts: [part(31, "Engine A"), part(32, "Engine B"), part(33, "Engine C"), part(34, "Engine D")] },
	];
	const makers = {};
	for (const id of [31, 32, 33, 34]) makers[id] = "Slayton Aerospace\tEngine\t\tHabs";
	const w = padWorld({ tabs, makers, shipped: {} });
	w.moved = () => w.browser.leaves.filter((r) => r.moved === true).map((r) => String(r.formId));
	w.at = () => w.moved().indexOf(String(w.browser.keyRow));
	w.one = (step, roads) => {
		w.env.clock += 10;
		const capturing = w.hub.capturing();
		for (const road of roads) {
			if (road === "token") { if (capturing) w.hub.onKey(step > 0 ? "down" : "up"); }
			else if (road === "event") w.pressNow(step > 0 ? "Down" : "Up");
			else if (road === "stick") { if (!w.hub.wantsStick(true, step > 0 ? 3 : 1)) { w.list.MoveSelection(step); w.browser.syncList(); } }
			else if (road === "arrow") w.arrowNow(step);
		}
	};
	return w;
}

scenario("one press is one step on the Moved-here rows, whichever roads it comes by", () => {
	const roadSets = [
		["token", "event"], ["event", "token"],
		["stick", "event"], ["event", "stick"],
		["token", "event", "stick"], ["stick", "event", "token"], ["event", "stick", "token"],
		["arrow", "event", "token"], ["event", "arrow"],
		["token"], ["event"], ["stick"],
	];
	for (const roads of roadSets) {
		const by = roads.join(" + ");
		const w = walkWorld();
		w.gameMoves(1);
		w.arrow(1);
		expect(w.moved().length === 4 && w.at() === 0 && w.list.sel === 1, by + ": four parts are moved here and the keys stand on the first");
		const seen = [];
		for (let i = 0; i < 4; i++) { w.one(1, roads); seen.push(w.at()); }
		expect(same(seen, [1, 2, 3, 3]), by + ": each Down walks one row, and Down on the last row stays (" + JSON.stringify(seen) + ")");
		seen.length = 0;
		for (let i = 0; i < 3; i++) { w.one(-1, roads); seen.push(w.at()); }
		expect(same(seen, [2, 1, 0]), by + ": each Up walks one row back (" + JSON.stringify(seen) + ")");
		expect(w.list.sel === 1 && w.list.disableInput === true && w.quiet(), by + ": the game's list stood still and nothing was sent to the game");
		// Up on the first row: the keys go back, and the same press does not also
		// move the game's list by its second road.
		w.one(-1, roads);
		expect(String(w.browser.keyRow) === "" && !w.hub.capturing() && w.list.sel === 1 && w.list.disableInput === false, by + ": Up on the first row gives the keys back and the game's list does not also step (selection " + w.list.sel + ")");
		expect(w.notes.filter((n) => n === "MOVED keys off why=up").length === 1, by + ": the keys were given back once");
		// The next press is the game's again.
		w.one(-1, roads);
		const moves = roads.indexOf("stick") >= 0 || roads.indexOf("arrow") >= 0;
		expect(String(w.browser.keyRow) === "" && w.list.sel === (moves ? 0 : 1), by + ": the Up after that is the game's (selection " + w.list.sel + ")");
	}
});

scenario("a press on the way in is one step too, and the window is short", () => {
	// A stick step and the user event for one press, in both orders: the keys land on
	// the first Moved-here row, not the second, and the game's list does not wrap.
	for (const roads of [["stick", "event"], ["event", "stick"], ["arrow", "event"], ["event", "arrow"]]) {
		const by = roads.join(" + ");
		const w = walkWorld();
		w.gameMoves(1);
		w.one(1, roads);
		expect(w.at() === 0 && w.list.sel === 1, by + ": one Down on the last game row lands on the first moved part (row " + w.at() + ", selection " + w.list.sel + ")");
		expect(w.notes.filter((n) => n.indexOf("MOVED keys on") === 0).length === 1, by + ": the keys changed hands once");
	}
	// The window: the same step again inside six frames is the same press; from six
	// frames on it is a new one. The other direction is never the same press.
	const w = walkWorld();
	w.gameMoves(1);
	w.arrow(1);
	w.env.clock += 10;
	w.hub.onKey("down");
	expect(w.at() === 1, "a Down walks one row");
	w.env.clock += 5;
	w.pressNow("Down");
	expect(w.at() === 1, "the same Down five frames later is still that press");
	w.env.clock += 1;
	w.pressNow("Down");
	expect(w.at() === 2, "six frames after the step a Down is a new press");
	w.env.clock += 1;
	w.pressNow("Up");
	expect(w.at() === 1, "an Up right after a Down is another key, so it steps");
	w.env.clock += 1;
	w.hub.onKey("up");
	expect(w.at() === 1, "and its own second road does not step again");
	// With Probe=1 the log shows each step taken and each road that was not acted on again.
	const logged = walkWorld();
	logged.gameMoves(1);
	logged.arrow(1);
	logged.reset();
	logged.one(1, ["token", "event", "stick"]);
	expect(same(logged.notes, ["MOVED step dir=1 echo=0", "MOVED step dir=1 echo=1", "MOVED step dir=1 echo=1"]), "with Probe=1 one press by three roads logs one step and two repeats (" + logged.notes.join("; ") + ")");
	logged.hub.debugging = false;
	logged.reset();
	logged.one(1, ["token", "event", "stick"]);
	expect(logged.notes.length === 0 && logged.at() === 2, "without Probe=1 a step on the rows logs nothing");
	// A held arrow key repeats faster than the window: it walks one row per window.
	const held = walkWorld();
	held.gameMoves(1);
	held.arrow(1);
	held.env.clock += 10;
	const rows = [];
	for (let i = 0; i < 7; i++) { held.hub.onKey("down"); rows.push(held.at()); held.env.clock += 2; }
	expect(same(rows, [1, 1, 1, 2, 2, 2, 3]), "a held Down that repeats every two frames walks one row every six (" + JSON.stringify(rows) + ")");
	// A step never taken is never an echo: a tab without moved parts is untouched.
	const plain = padWorld({ makers: {}, shipped: {} });
	plain.gameMoves(1);
	expect(plain.stick(-1) === false && plain.list.sel === 0 && plain.stick(1) === false && plain.list.sel === 1 && plain.press("Up") === false && plain.notes.length === 0, "on a tab without moved parts every step up and down is the game's, as before");
});

scenario("the game's list is paused while the keys are on a Moved-here row, and never left paused", () => {
	const enter = () => {
		const w = walkWorld();
		w.gameMoves(1);
		w.arrow(1);
		return w;
	};
	// The list is out of reach at the moment the keys are given back.
	let w = enter();
	expect(w.list.disableInput === true && w.at() === 0, "the keys stand on a moved part and the game's list is paused");
	w.palette.ModuleEntries_mc = null;
	w.one(-1, ["token"]);
	expect(String(w.browser.keyRow) === "" && w.list.disableInput === false, "with the list out of reach when the keys are given back, the clip that was paused still gets its input back");

	// The write fails at that moment: the next chance lifts the pause.
	const jammed = () => {
		const x = enter();
		let value = true;
		x.jam = true;
		Object.defineProperty(x.list, "disableInput", { configurable: true, get: () => value, set: (v) => { if (x.jam) throw new Error("the clip is not ready"); value = v; } });
		x.one(-1, ["token"]);
		return x;
	};
	w = jammed();
	expect(String(w.browser.keyRow) === "" && !w.hub.capturing() && w.list.disableInput === true, "a write that fails still gives the keys back; the list is paused for the moment");
	w.jam = false;
	w.browser.endKeys("press");
	expect(w.list.disableInput === false && w.notes.filter((n) => n.indexOf("MOVED keys off") === 0).length === 1, "the next call that ends the key state lifts the pause, and logs nothing new");
	w = jammed();
	w.jam = false;
	w.browser.rebuild();
	expect(w.list.disableInput === false, "and so does the next rebuild of the list");

	// A feed while the keys stand on a Moved-here row. The game's fill may reset the switch.
	w = enter();
	w.list.InitializeEntries = function (entries) { this.feeds++; this.entries = entries.slice(); this.sel = 0; this.disableInput = false; };
	w.list.entries.reverse();
	w.reset();
	w.browser.refeed();
	expect(w.list.feeds === 1 && w.at() === 0 && w.list.disableInput === true, "a feed that fills the list again leaves it paused while the keys are on a moved part (feeds " + w.list.feeds + ")");
	w.one(-1, ["event"]);
	expect(String(w.browser.keyRow) === "" && w.list.disableInput === false, "and giving the keys back lifts the pause");

	// The game replaces its list clip while the keys are held.
	w = enter();
	const fresh = Object.create(Object.getPrototypeOf(w.list), Object.getOwnPropertyDescriptors(w.list));
	fresh.disableInput = false;
	w.palette.ModuleEntries_mc = fresh;
	w.browser.refeed();
	expect(w.list.disableInput === false && fresh.disableInput === true, "when the game replaces its list, the old clip gets its input back and the new one is paused");
	w.one(-1, ["token"]);
	expect(String(w.browser.keyRow) === "" && fresh.disableInput === false && w.list.disableInput === false, "giving the keys back lifts the pause from the clip that has it");

	// A tab with no game rows is paused for that reason. Game rows arriving while the keys
	// stand on the moved part must not lift the pause; giving the keys back then does.
	const only = padWorld({ tabs: [{ name: "Habs", parts: [], stat: "$VALUE" }, { name: "Engines", parts: [part(31, "Engine A"), part(32, "Engine B")] }] });
	expect(only.list.disableInput === true, "a tab with no game rows has the game's list paused");
	only.press("Down");
	expect(String(only.browser.keyRow) === "32", "the keys stand on its moved part");
	only.game.tabs[0].parts.push(part(21, "Hab A"));
	only.game.deliver();
	const held = String(only.browser.keyRow) === "32";
	expect(same(only.rowIds(), ["21"]) && only.list.disableInput === held, "game rows arriving leave the list paused exactly while the keys are still on the moved part (keys held: " + held + ", paused: " + only.list.disableInput + ")");
	only.browser.endKeys("press");
	expect(only.list.disableInput === false, "and with the keys given back the list, which has rows now, takes input");
	// The empty tab stays paused when the keys leave, as before.
	const empty = padWorld({ tabs: [{ name: "Habs", parts: [], stat: "$VALUE" }, { name: "Engines", parts: [part(31, "Engine A"), part(32, "Engine B")] }] });
	empty.press("Down");
	empty.press("Up");
	empty.browser.endKeys("press");
	empty.browser.rebuild();
	expect(String(empty.browser.keyRow) === "" && empty.list.disableInput === true, "a tab with no game rows stays paused after the keys leave, through a later press and rebuild");
});

scenario("when Horizon steps aside, the keys and the game's list are the game's again", () => {
	// The hub's own adapt, standDown and callbackDown, with stand-ins for what they draw.
	const enter = () => {
		const w = walkWorld();
		const P = w.Hub.proto;
		const layer = { visible: true, mouseChildren: true, numChildren: 0, addChild() {}, getChildAt: () => null };
		Object.assign(w.hub, {
			conflict: false, stoodDown: false, callbackHeld: false, callbackLive: true, layer, notice: { visible: false },
			cover() {}, paintStepAside() {}, adapt: P.adapt, standDown: P.standDown, callbackDown: P.callbackDown,
		});
		w.gameMoves(1);
		w.arrow(1);
		w.reset();
		return w;
	};
	// Another ship builder's plugin is found while the keys stand on a moved part.
	let w = enter();
	expect(w.at() === 0 && w.list.disableInput === true && w.hub.capturing(), "the keys stand on a moved part and the game's list is paused");
	w.hub.conflict = true;
	w.hub.adapt();
	expect(w.hub.stoodDown === true && String(w.browser.keyRow) === "" && w.list.disableInput === false && !w.hub.capturing(), "standing down gives the keys back and the game's list takes input");
	expect(same(w.notes.filter((n) => n.indexOf("MOVED keys") === 0), ["MOVED keys off why=stand down"]) && w.quiet(), "the log has why, and nothing was sent to the game (" + w.notes.join("; ") + ")");
	expect(w.press("Down") === false && w.press("Up") === false, "after that Down and Up are the game's");
	// The native callback is lost: the game's own panels are what the player sees.
	w = enter();
	w.hub.callbackDown();
	expect(String(w.browser.keyRow) === "" && w.list.disableInput === false && !w.hub.capturing() && w.notes.indexOf("MOVED keys off why=callback") >= 0, "losing the native callback gives the keys back and the game's list takes input");
	// With the keys not held, both leave the list alone.
	const idle = walkWorld();
	const P = idle.Hub.proto;
	Object.assign(idle.hub, { conflict: true, stoodDown: false, layer: { visible: true, numChildren: 0, addChild() {}, getChildAt: () => null }, notice: {}, cover() {}, paintStepAside() {}, adapt: P.adapt, standDown: P.standDown });
	idle.reset();
	idle.hub.adapt();
	expect(idle.list.disableInput === false && idle.notes.every((n) => n.indexOf("MOVED keys") !== 0), "standing down with the keys not held logs no key line and changes nothing on the list");
});

scenario("the arrow-key listener follows the game's list to a new parent", () => {
	const w = walkWorld();
	const heard = w.palette.keyHeard;
	expect(typeof heard === "function", "the list's parent is listened to");
	// The game builds its palette again: a new list under a new parent.
	const added = [];
	const palette2 = Object.create(Object.getPrototypeOf(w.palette), Object.getOwnPropertyDescriptors(w.palette));
	palette2.keyHeard = null;
	palette2.keyUpHeard = null;
	palette2.addEventListener = function (type, fn, capture) { added.push(type); if (type === "keyDown" && capture === true) this.keyHeard = fn; if (type === "keyUp" && capture === true) this.keyUpHeard = fn; };
	const list2 = Object.create(Object.getPrototypeOf(w.list), Object.getOwnPropertyDescriptors(w.list));
	list2.parent = palette2;
	palette2.ModuleEntries_mc = list2;
	w.hub.hostClip().ModulePalette_mc = palette2;
	w.browser.syncList();
	expect(w.palette.keyHeard === null && w.palette.keyUpHeard === null, "the old parent is no longer listened to, for presses or releases");
	expect(palette2.keyHeard === heard && palette2.keyUpHeard === heard && same(added, ["keyDown", "keyUp"]), "the new parent has one listener for key presses and one for releases, the same function (" + JSON.stringify(added) + ")");
	// Seen again, nothing is added twice.
	w.browser.syncList();
	w.browser.syncList();
	expect(same(added, ["keyDown", "keyUp"]), "a list that is already watched adds nothing");
	// A list with no parent: the old parent is let go and nothing throws.
	const list3 = Object.create(Object.getPrototypeOf(w.list), Object.getOwnPropertyDescriptors(w.list));
	list3.parent = null;
	palette2.ModuleEntries_mc = list3;
	w.browser.syncList();
	expect(palette2.keyHeard === null && palette2.keyUpHeard === null, "a list without a parent leaves no listener behind");
	// Back under the first parent: heard there again, once.
	w.hub.hostClip().ModulePalette_mc = w.palette;
	w.browser.syncList();
	expect(w.palette.keyHeard === heard && palette2.keyHeard === null, "and a list back under the first parent is heard there again");
	w.gameMoves(1);
	expect(w.arrow(1) === true && w.at() === 0, "the Down arrow on the last game row still walks into the moved parts");
});

scenario("with the keys the game's again, an arrow is the list's at once", () => {
	// The keys go to the moved parts and are given back by a pointer press on a game
	// row a moment later. The next arrow up is the list's, with no wait.
	let w = walkWorld();
	w.gameMoves(1);
	w.arrow(1);
	expect(w.at() === 0, "the keys stand on the first moved part");
	w.env.clock += 1;
	w.browser.endKeys("press");
	w.gameMoves(0);
	w.env.clock += 1;
	expect(w.arrowNow(-1) === false && w.list.sel === 1, "an Up arrow two frames after the keys moved is the list's (selection " + w.list.sel + ")");
	// After an Up that gave the keys back, the Down that follows at once is a new
	// press: on the last game row it walks into the moved parts again.
	w = walkWorld();
	w.gameMoves(1);
	w.arrow(1);
	w.one(-1, ["token", "arrow"]);
	expect(String(w.browser.keyRow) === "" && w.list.sel === 1, "Up gives the keys back, and its own arrow key does not also move the list");
	w.env.clock += 1;
	expect(w.arrowNow(1) === true && w.at() === 0, "a Down arrow one frame later is not held back: it walks into the moved parts again");
	// The Up arrow of the press that gave the keys back is kept for the window only.
	w = walkWorld();
	w.gameMoves(1);
	w.arrow(1);
	w.one(-1, ["token"]);
	w.env.clock += 5;
	expect(w.arrowNow(-1) === true && w.list.sel === 1, "the same Up five frames later is still that press");
	w.env.clock += 1;
	expect(w.arrowNow(-1) === false && w.list.sel === 0, "six frames after it an Up arrow is the list's");
	// An arrow is never kept on a tab without moved parts, whatever came before.
	const plain = padWorld({ makers: {}, shipped: {} });
	expect(plain.arrowNow(1) === false && plain.arrowNow(-1) === false && plain.arrowNow(-1) === false && plain.list.sel === 1, "a tab without moved parts never keeps an arrow from the list");
});

// Purpose: walkWorld with a D-pad the game handles as a user event only, while its
//    list moves for the same press on a road Horizon is not in front of.
// Outputs: the world, with pad(step, listFirst): one press; listFirst says whether the
//    list has already moved when the event arrives. The toy list stands still while
//    its input is paused, as the game's does. Returns whether Horizon consumed it.
function eventPadWorld() {
	const w = walkWorld();
	w.pad = (step, listFirst) => {
		w.env.clock += 10;
		const move = () => { w.list.MoveSelection(step); w.browser.syncList(); };
		if (listFirst) move();
		const took = w.pressNow(step > 0 ? "Down" : "Up");
		if (!listFirst) move();
		return took;
	};
	return w;
}

scenario("a first Down that wraps the game's list still lets the second Down in", () => {
	for (const listFirst of [false, true]) {
		const order = listFirst ? "the list moves before the event" : "the list moves after the event";
		const w = eventPadWorld();
		w.gameMoves(listFirst ? 0 : 1);
		// The first Down on the last row: the group opens, and the list is not held back.
		expect(w.pad(1, listFirst) === false && w.movedShown() && String(w.browser.keyRow) === "" && w.notes.indexOf("MOVED keys armed") >= 0, order + ": the first Down on the last game row opens Moved here and is the game's");
		if (!listFirst) expect(w.list.sel === 0, order + ": the list wrapped to its first row for that press");
		// The second Down moves the keys, although the selection is on the first row by then.
		expect(w.pad(1, listFirst) === true && w.at() === 0 && w.hub.capturing(), order + ": the second Down moves the keys to the first moved part (row " + w.at() + ", selection " + w.list.sel + ")");
		// The list's own moves preview the game rows they land on; Horizon adds nothing.
		const own = w.sent.every((e) => e.name === "ShipEditor_PreviewShipPart" && [21, 22].indexOf(Number(e.obj.uFormID)) >= 0);
		expect(w.list.sel === 0 && w.list.disableInput === true && own && w.dll.length === 0 && w.list.feeds === 0 && w.game.placed.length === 0, order + ": the game's selection is on its first row, its list is paused, and Horizon sent, fed and placed nothing (" + JSON.stringify(w.sent.map((e) => e.name)) + ")");
		expect(w.pad(1, listFirst) === true && w.at() === 1 && w.list.sel === 0, order + ": the next Down walks one moved part and the list stands still");
		w.pad(-1, listFirst);
		w.pad(-1, listFirst);
		expect(String(w.browser.keyRow) === "" && w.list.disableInput === false, order + ": Up on the first moved part gives the keys back");
	}
	// What forgets the first Down after the wrap: an Up, a pointer press, another row.
	const armedAndWrapped = () => {
		const w = eventPadWorld();
		w.gameMoves(1);
		w.pad(1, false);
		return w;
	};
	let w = armedAndWrapped();
	expect(w.list.sel === 0 && w.pad(-1, false) === false && w.list.sel === 1, "an Up after the wrap is the game's: the list goes back to its last row");
	expect(w.pad(1, false) === false && String(w.browser.keyRow) === "" && w.notes.filter((n) => n === "MOVED keys armed").length === 2, "and the Down after it is a first Down again");
	w = armedAndWrapped();
	w.browser.endKeys("press");
	expect(w.pad(1, false) === false && String(w.browser.keyRow) === "" && w.list.sel === 1, "a pointer press after the wrap forgets the first Down: the next Down is the game's");
	// A caller in front of the list never uses the wrapped state: the list has not moved for it.
	w = armedAndWrapped();
	expect(w.stick(1) === false && w.list.sel === 1 && String(w.browser.keyRow) === "", "a stick step down on the first row after the wrap is the game's");
	// Three game rows: a move from the last row to a middle one is not a wrap.
	const three = padWorld({ tabs: [{ name: "Habs", parts: [part(21, "Hab A"), part(22, "Hab B"), part(23, "Hab C")], stat: "$VALUE" }, { name: "Engines", parts: [part(31, "Engine A"), part(32, "Engine B")] }] });
	three.gameMoves(2);
	three.press("Down");
	three.gameMoves(1);
	three.gameMoves(0);
	expect(three.press("Down") === false && String(three.browser.keyRow) === "", "a first Down is forgotten when the selection reaches the first row by way of another row");
	// With list wrap off nothing moves, and the second Down enters from the last row as before.
	const clamp = eventPadWorld();
	clamp.list.wrap = false;
	clamp.gameMoves(1);
	expect(clamp.pad(1, false) === false && clamp.list.sel === 1 && clamp.pad(1, false) === true && clamp.at() === 0 && clamp.list.sel === 1, "with list wrap off the second Down enters from the last row, as before");
});

scenario("giving the keys back ends everything that holds them", () => {
	// The category grid and the keys on a moved part do not come on together by any
	// press; if they ever are, one B, Esc or press outside ends both.
	for (const how of ["B", "Esc", "a press outside"]) {
		const w = walkWorld();
		w.gameMoves(1);
		w.arrow(1);
		w.browser.grid = true;
		w.reset();
		if (how === "B") w.press("Cancel");
		else if (how === "Esc") w.token("cancel");
		else w.hub.onPointer("D", 900, 300, true);
		expect(String(w.browser.keyRow) === "" && w.browser.grid === false && !w.hub.capturing() && w.list.disableInput === false, how + " ends the key state and closes the category grid, and nothing holds the keys");
	}
	// Each alone ends as before.
	const g = walkWorld();
	g.browser.onAct("grid", null);
	g.reset();
	g.press("Cancel");
	expect(g.browser.grid === false && !g.hub.capturing() && g.notes.every((n) => n.indexOf("MOVED keys") !== 0), "B with only the grid open closes it and logs no key line");
	const k = walkWorld();
	k.gameMoves(1);
	k.arrow(1);
	k.reset();
	k.press("Cancel");
	expect(String(k.browser.keyRow) === "" && same(k.notes.filter((n) => n.indexOf("MOVED keys") === 0), ["MOVED keys off why=cancel"]), "B with only the keys on a moved part gives them back, once");
	// The count in the log is the number of moved parts the tab lists.
	expect(g.moved().length === 4 && k.moved().length === 4, "four parts are moved here");
	const c = walkWorld();
	c.gameMoves(1);
	c.reset();
	c.arrow(1);
	expect(same(c.notes.filter((n) => n.indexOf("MOVED keys on") === 0), ["MOVED keys on rows=4"]), "the log line counts them (" + c.notes.join("; ") + ")");
});

// ---- 11. a crash on a press on a Moved-here row: popups are built on a settle frame -------

scenario("the press log asks Scaleform nothing", () => {
	const w = padWorld();
	expect(!("topName" in w.Hub.proto), "the hub has no hit test of its own beside its rectangles");
	w.hub.debugOn = true;
	w.browser.name = "HsbBrowser";
	w.browser.hitAt = () => ({ id: "leaf", data: "21" });
	// Any use of the Scaleform extension object would throw here: there is none.
	w.env.getDefinitionByName = () => { throw new Error("asked Scaleform"); };
	w.reset();
	w.env.clock += 10;
	w.hub.onPointer("D", 100, 300, true);
	const line = w.notes.find((n) => n.indexOf("PRESS ") === 0);
	expect(line === "PRESS 100,300 box=HsbBrowser hit=leaf", "a press logs where it landed, the box and the control, and nothing else (" + line + ")");
	expect(same(w.game.placed, [21]), "and the press acts as before");
});

// Every static opener of a popup, loaded as the movie has it, with a hub that only
// records what it is asked to do later. Building any of them under Node would throw
// (nothing here can construct a dialog), so a test that passes built nothing.
function openers() {
	const env = harness.baseEnv({});
	env.HsbPillModel = { trim: (t) => String(t).replace(/^\s+|\s+$/g, ""), pillFile: () => "{}" };
	env.HorizonShipBuilder = { MAKER_NAME_CAP: 64, SHARE_TRIES: 9, numberedName: (stem) => stem };
	env.HsbKit = {};
	const load = (name) => harness.loadClass(path.join(asDir, name + ".as"), env).statics;
	const rec = { later: [], opened: 0, notes: [], wrote: 0 };
	const hub = {
		later: (fn) => { rec.later.push(fn); },
		trail() {},
		openPop: () => { rec.opened++; },
		beginText() {},
		note: (line) => { rec.notes.push(String(line)); },
		writeShare: () => { rec.wrote++; },
		browser: null,
	};
	return { rec, hub, Dialog: load("HsbDialog"), Assign: load("HsbAssign"), Bulk: load("HsbBulk"), Import: load("HsbPillImport") };
}

scenario("a press on a Moved-here row only asks for its menu; the next frame builds it", () => {
	const w = padWorld();
	const b = w.browser;
	b.onAct("group", b.flat.find((f) => f.type === "group" && String(f.key).indexOf("c:") === 0).key);
	const rowId = w.movedId();
	expect(rowId !== undefined, "the moved part is listed (" + JSON.stringify(w.shownIds()) + ")");
	b.hitAt = () => ({ id: "leaf", data: rowId });
	w.reset();
	// The press, as the plugin's feed hands it over. No frame has run yet.
	w.env.clock += 10;
	w.hub.onPointer("D", 100, 300, true);
	expect(w.menus.length === 0 && w.hub.pops.length === 0, "inside the press no menu is built and none is open (" + w.menus.length + ", " + w.hub.pops.length + ")");
	expect(w.hub.dueLater.length === 1 && w.hub.popDue === true, "the menu is asked for, once");
	expect(String(b.movedSel) === "32" && w.notes.some((n) => n === "MOVED menu from=Engines key=0"), "the row is remembered as the picked one, and the log says a press asked (" + w.notes.join("; ") + ")");
	expect(w.hub.capturing() === true, "Horizon holds the input until the menu is there");
	expect(w.quiet() && w.game.placed.length === 0, "nothing went to the game or the plugin");

	// Whatever arrives before the frame does nothing: the menu will cover it.
	w.hub.onPointer("U", 100, 300, true);
	w.hub.onPointer("D", 100, 300, true);
	expect(w.hub.dueLater.length === 1, "a second press on the row asks for no second menu");
	b.hitAt = () => ({ id: "leaf", data: "21" });
	w.hub.onPointer("D", 100, 300, true);
	expect(w.game.placed.length === 0, "a press on a game row places nothing");
	w.hub.onPointer("D", 900, 300, true);
	const scrollBefore = b.scroll;
	w.hub.onWheel(-3, 100, 300, true);
	expect(b.scroll === scrollBefore, "the wheel does not move the list");
	for (const key of ["ok", "cancel", "down", "up", "find", "open"]) w.hub.onKey(key);
	expect(w.pressNow("Accept") === true && w.pressNow("Cancel") === true && w.pressNow("Down") === true, "controller presses are taken");
	expect(w.hub.wantsStick(true, 3) === true, "and so is a stick step");
	expect(w.hub.dueLater.length === 1 && w.menus.length === 0 && String(b.keyRow) === "" && String(b.movedSel) === "32" && w.quiet(), "and none of them did anything (" + w.hub.dueLater.length + " asked, keys " + JSON.stringify(b.keyRow) + ")");

	// The frame: the menu is built and opened, once, and the plugin is told.
	const told = w.exchanges;
	w.frame();
	const menu = w.menus[0];
	expect(w.menus.length === 1 && w.hub.pops.length === 1 && w.hub.pops[0] === menu, "the next frame builds the menu and opens it");
	expect(same(menu.items.map((it) => String(it.label)), ["Place part", "Assign\u2026", "Move back to Engines", "Reset part"]), "with its four rows");
	// A press opens it as the Tag and maker menus of the Assign panel open: no row is
	// focused and no row carries a label on the right.
	expect(menu.focused === false, "a press focuses no row");
	expect(menu.items.every((it) => !("right" in it) && !("note" in it) && !("swatch" in it) && !("on" in it)), "and its rows are plain: a label, and the accent color below the rule (" + JSON.stringify(menu.items.map((it) => Object.keys(it).sort().join("+"))) + ")");
	expect(w.hub.popDue === false && w.hub.capturing() === true && w.exchanges === told + 1, "nothing is left to build, the menu holds the input, and the plugin was told once");
	w.frame();
	expect(w.menus.length === 1 && w.exchanges === told + 1, "a later frame builds nothing more");
	// The menu works as before.
	w.hub.closePop(menu);
	menu.pick("back");
	expect(w.calls("assign").length === 1 && w.movedId() === undefined, "Move back from that menu moves the part back");
});

scenario("Accept on a Moved-here row asks once, by whichever roads it arrives", () => {
	const w = walkWorld();
	w.gameMoves(1);
	w.arrow(1);
	expect(String(w.browser.keyRow).length > 0, "the keys stand on a moved part");
	w.reset();
	// One Accept: the plugin's key token and the user event, with no frame between.
	w.env.clock += 10;
	w.hub.onKey("ok");
	w.pressNow("Accept");
	expect(w.hub.dueLater.length === 1 && w.menus.length === 0, "the token and the event of one Accept ask for one menu, and build none (" + w.hub.dueLater.length + ")");
	w.frame();
	expect(w.menus.length === 1 && w.hub.pops.length === 1 && w.menus[0].focused === true, "the frame opens it, focused");
	// The other order.
	const v = walkWorld();
	v.gameMoves(1);
	v.arrow(1);
	v.env.clock += 10;
	v.pressNow("Accept");
	v.hub.onKey("ok");
	v.frame();
	expect(v.menus.length === 1 && v.hub.pops.length === 1, "event first, then the token: still one menu");
	expect(w.game.placed.length === 0 && v.game.placed.length === 0, "and nothing was placed");
});

scenario("what is asked for later runs once, in order, and a fault does not stop the rest", () => {
	const w = padWorld();
	w.env.HorizonShipBuilder.faultId = () => -1;
	const ran = [];
	w.hub.later(() => { ran.push("a"); });
	w.hub.later(() => { throw new Error("test"); });
	w.hub.later(() => { ran.push("b"); w.hub.later(() => { ran.push("c"); }); });
	w.hub.later(null);
	expect(ran.length === 0 && w.hub.dueLater.length === 3, "nothing runs when it is asked for, and an empty request is not kept");
	w.reset();
	w.frame();
	expect(same(ran, ["a", "b", "c"]), "the frame runs them in order, and one asked for meanwhile in the same frame (" + ran.join(",") + ")");
	expect(same(w.notes, ["LATER fault -1"]), "the one that threw is logged by number only (" + w.notes.join("; ") + ")");
	expect(w.hub.popDue === false && !w.hub.capturing(), "nothing is left and nothing holds the input");
	// A request that keeps asking again cannot hold the frame.
	let spins = 0;
	const again = () => { spins++; w.hub.later(again); };
	w.hub.later(again);
	w.frame();
	expect(spins === w.env.HorizonShipBuilder.LATER_ROUNDS && w.hub.dueLater.length === 1, "one that asks again each time runs a bounded number of times per frame (" + spins + ")");
	// Off the stage no frame will come: a request is not kept, so nothing holds the input.
	const off = padWorld();
	off.hub.stage = null;
	off.hub.later(() => { ran.push("off"); });
	expect(off.hub.popDue === false && !off.hub.capturing() && ran.indexOf("off") < 0, "off the stage a request is not kept and holds nothing");
});

scenario("with the probe on, each step of a popup's build is in the log file before the next step", () => {
	// Probe=0, or no plugin callback: one comparison, nothing sent, the queue untouched.
	const off = padWorld();
	const sent = [];
	off.hub.host = { hsbDll: (kind, text) => { sent.push([kind, text]); } };
	off.hub.lines = ["PRESS 1,2 box=HsbBrowser hit=leaf"];
	off.hub.later(() => {});
	off.frame();
	expect(sent.length === 0 && off.hub.lines.length === 1, "with the probe off no mark is sent and the queued lines stay queued");
	off.hub.debugOn = true;
	off.hub.later(() => {});
	off.frame();
	expect(sent.length === 0 && off.hub.lines.length === 1, "nor before the plugin's callback is attached");

	// Probe=1: the frame that builds a popup leaves a mark before and after each request,
	// and one more after that frame's paints.
	const w = padWorld();
	const order = [];
	w.hub.debugOn = true;
	w.hub.callbackLive = true;
	w.hub.host = { hsbDll: (kind, text) => { order.push(kind + ":" + text); } };
	w.hub.exchange = () => { order.push("exchange"); };
	w.hub.lines = ["PRESS 1,2 box=HsbBrowser hit=leaf", "MOVED menu from=Engines key=0"];
	w.hub.later(() => { order.push("build"); w.hub.trail("menu open"); order.push("opened"); });
	expect(order.length === 0, "asking writes nothing");
	// The hub's own frame: the requests, then the paints, then the last mark.
	Object.assign(w.hub, { onFrame: w.Hub.proto.onFrame, pumps: 5, settleLeft: 3, holdUntil: 0, settleStart: 0, adaptNoted: false,
		retryFaces() {}, adapt() { order.push("paint"); }, unsettle() {} });
	w.hub.onFrame(null);
	expect(same(order, [
		"lines:PRESS 1,2 box=HsbBrowser hit=leaf\nMOVED menu from=Engines key=0\nSYNC later run",
		"build", "lines:SYNC menu open", "opened", "lines:SYNC later ran", "exchange", "paint", "lines:SYNC later frame",
	]), "the queued lines go out with the first mark, in order, and every step is bracketed (" + JSON.stringify(order) + ")");
	expect(w.hub.lines.length === 0 && w.hub.trailFrame === false, "the queue is empty and the frame mark is spent");
	order.length = 0;
	w.hub.onFrame(null);
	expect(same(order, ["paint"]), "a frame that builds nothing leaves no mark (" + JSON.stringify(order) + ")");
	// A plugin call that throws must not stop the build.
	w.hub.host = { hsbDll() { throw Object.assign(new Error("gone"), { errorID: 1006 }); } };
	const built = [];
	w.hub.later(() => { built.push(1); });
	w.hub.onFrame(null);
	expect(built.length === 1, "a mark that cannot be sent does not stop the popup");
});

scenario("no opener builds its popup inside the call that asks for it", () => {
	const o = openers();
	const kit = {};
	o.Dialog.menuLater(kit, o.hub, "SORT", [{ label: "Name", id: "sort", data: "name" }], () => {}, () => {});
	o.Dialog.confirm(kit, o.hub, "Delete category?", "Favorites", ["One line."], "Delete", () => {});
	o.Dialog.askName(kit, o.hub, "New category", () => {});
	o.Dialog.exportPill(kit, o.hub, { name: "Fast" });
	o.Assign.open(kit, o.hub, { id: "21", name: "Hab A" });
	o.Bulk.open(kit, o.hub);
	o.Import.openFor(kit, o.hub, {});
	expect(o.rec.later.length === 7 && o.rec.later.every((fn) => typeof fn === "function"), "each of the seven openers asks the hub to build it later (" + o.rec.later.length + ")");
	expect(o.rec.opened === 0 && o.rec.wrote === 0, "and none opened a popup or started a file write on the spot");
	// The hub's own two: Settings and Arrange.
	const w = padWorld();
	const built = [];
	w.hub.colors = { previewing: false };
	w.hub.conflict = false;
	w.hub.openSettings = w.Hub.proto.openSettings;
	w.hub.openArrange = w.Hub.proto.openArrange;
	w.hub.openSettingsNow = () => { built.push("settings"); };
	w.hub.openArrangeNow = () => { built.push("arrange"); };
	w.hub.openSettings();
	w.hub.openArrange();
	expect(built.length === 0 && w.hub.dueLater.length === 2, "the gear and the Arrange key only ask");
	w.frame();
	expect(same(built, ["settings", "arrange"]), "the frame builds them (" + built.join(",") + ")");
});

// ---- 12. a part with no id to save under ---------------------------------------------------

// 0xFE00EEBC, a light plugin's form id, and the same 32 bits read as a signed number.
const HIGH_ID = "4261473980";
const HIGH_ID_SIGNED = -33493316;

scenario("a form id is read as an unsigned number", () => {
	const B = harness.loadClass(path.join(asDir, "HsbBrowser.as"), harness.baseEnv({})).statics;
	expect(B.formText(21) === "21" && B.formText("21") === "21" && B.formText(4261473980) === HIGH_ID, "a positive id is its own text (" + B.formText(4261473980) + ")");
	expect(B.formText(HIGH_ID_SIGNED) === HIGH_ID && B.formText(-1) === "4294967295" && B.formText(-2147483648) === "2147483648", "a negative id is the same 32 bits, unsigned (" + B.formText(HIGH_ID_SIGNED) + ")");
	const none = [0, null, undefined, NaN, 1.5, "abc", "", 4294967296, -2147483649];
	expect(none.every((v) => B.formText(v) === ""), "0, nothing, a fraction, text and a number out of range are no id (" + none.map((v) => JSON.stringify(B.formText(v))).join(",") + ")");
	expect(B.isFormId("21") && B.isFormId(HIGH_ID) && !B.isFormId("") && !B.isFormId("-21") && !B.isFormId("n:door") && !B.isFormId("12345678901"), "only digits are a form id");
	expect(B.formNum(HIGH_ID) === 4261473980 && B.formNum("n:door") === 0 && B.formNum("") === 0, "a name key is 0 for the game");
	expect(B.oneLine("a\tb\nc\rd") === "a b c d" && B.oneLine(null) === "", "a field is one line");
});

scenario("a part whose id arrives as a signed number is asked, saved and placed by its unsigned id", () => {
	const tabs = [{ name: "Habs", parts: [part(21, "Hab A"), part(HIGH_ID_SIGNED, "Door (Stbd)"), part(HIGH_ID_SIGNED - 1, "Shutter (Stbd)")] }];
	const w = makeWorld({ tabs, start: 0, store: true });
	w.game.show();
	expect(same(w.rowIds(), ["21", HIGH_ID, "4261473979"]), "every row carries the unsigned id (" + JSON.stringify(w.rowIds()) + ")");
	expect(w.askedIds().length >= 3 && w.askedIds().every((id) => /^[0-9]+$/.test(id)), "the maker request names digits only (" + JSON.stringify(w.askedIds()) + ")");
	const savedLines = w.calls("partsave").map((c) => c.text.split("\n").slice(1).map((l) => l.split("\t")[0])).reduce((a, b) => a.concat(b), []);
	expect(savedLines.length === 3 && savedLines.every((id) => /^[0-9]+$/.test(id)), "and so does the saved part list (" + JSON.stringify(savedLines) + ")");

	// The Assign line, as the panel builds it, and the toy plugin's answer.
	const row = w.browser.partRows().find((r) => String(r.name) === "Door (Stbd)");
	const line = w.browser.assignLine(row, "PDY", "Hab", "", "", "MTSC");
	expect(line.split("\t")[0] === HIGH_ID && line.split("\t").length === 7, "the Assign line is keyed by the unsigned id (" + JSON.stringify(line) + ")");
	const ok = w.browser.saveAssign([line]);
	expect(ok === true && String(w.browser.assignFail) === "", "the save is stored (" + JSON.stringify(w.browser.assignFail) + ")");
	const after = w.browser.partRows().find((r) => String(r.name) === "Door (Stbd)");
	expect(after && String(after.maker) === "PDY" && String(after.partType) === "Hab", "and the row shows the maker and the type (" + (after ? after.maker + " / " + after.partType : "no row") + ")");

	// The game is told the same 32 bits it gave, and its own selection is followed.
	w.reset();
	w.browser.onAct("leaf", HIGH_ID);
	const told = w.game.placed.concat(w.game.previews).map((n) => n >>> 0);
	expect(told.length > 0 && told.every((n) => n === 4261473980), "a press on the row previews and places that part (" + JSON.stringify(told) + ")");
	const at = w.list.entries.findIndex((e) => e.uFormID === HIGH_ID_SIGNED - 1);
	w.list.sel = at;
	w.browser.syncList();
	expect(String(w.browser.selId) === "4261473979", "the game's own selection moves Horizon's (" + w.browser.selId + ")");
});

scenario("a module no list names is assigned under its name, and the next visit loads it", () => {
	const makers = {};
	const tabs = () => [{ name: "Habs", parts: [part(21, "Hab A")] }];
	const w = makeWorld({ tabs: tabs(), start: 0, store: true, makers });
	w.game.show();
	w.hub.dModule = { bShowWidget: true, sModuleName: "Landing Bay\t(Port)" };
	w.hub.openAssign();
	const row = w.assignOpened[0];
	expect(row && String(row.id) === "n:landing bay (port)" && String(row.maker) === "" && String(row.category) === "", "the row is known by the name on one line, with nothing saved yet (" + (row ? row.id : "not opened") + ")");
	const lines = w.browser.assignLines(row, "Stroud-Eklund", "Bay", "Port", "Favorites", "MTSC");
	expect(lines.length === 1 && lines[0].split("\t")[0] === "n:landing bay (port)" && lines[0].split("\t")[5] === "Landing Bay (Port)", "the line carries the name key and the name (" + JSON.stringify(lines[0]) + ")");
	expect(w.browser.saveAssign(lines) === true && String(w.browser.assignFail) === "", "the save is stored");
	expect(same(w.rowIds(), ["21"]) && String(w.browser.partRows()[0].maker) !== "Stroud-Eklund", "no listed part is touched");
	// The next visit, the same plugin table: the panel opens with what was saved.
	const next = makeWorld({ tabs: tabs(), start: 0, store: true, makers });
	next.game.show();
	next.hub.dModule = { bShowWidget: true, sModuleName: "Landing Bay (Port)" };
	const painted = next.browser.assignTarget();
	expect(painted !== null && String(painted.maker) === "", "painting the card does not ask the plugin");
	next.hub.openAssign();
	const loaded = next.assignOpened[0];
	expect(loaded && String(loaded.maker) === "Stroud-Eklund" && String(loaded.partType) === "Bay" && String(loaded.subtype) === "Port" && String(loaded.category) === "Favorites",
		"on the next visit the panel opens with the maker, the type, the tag and the category (" + (loaded ? [loaded.maker, loaded.partType, loaded.subtype, loaded.category].join(" / ") : "not opened") + ")");
	// Reset.
	expect(next.browser.saveAssign(next.browser.assignLines(loaded, "", "", "", "", "R")) === true, "a reset is stored");
	const after = next.browser.assignRefresh(loaded);
	expect(String(after.id) === "n:landing bay (port)" && String(after.maker) === "" && String(after.category) === "", "and the panel's row is empty again (" + [after.maker, after.category].join(" / ") + ")");
	// A very long name is cut the same way in the key and in the line.
	next.hub.dModule = { bShowWidget: true, sModuleName: "X".repeat(200) };
	const long = next.browser.assignTarget();
	expect(String(long.id).length === 2 + 96 && next.browser.assignLines(long, "", "", "", "", "R")[0].split("\t")[5].length === 96, "a long name is cut at the same length in the key and in the line");
});

scenario("a part with no usable form id is saved and loaded under its name", () => {
	const makers = {};
	const tabs = () => [{ name: "Habs", parts: [part(0, "Door (Stbd)"), part(0, "Shutter (Stbd)"), part(21, "Hab A")] }];
	const w = makeWorld({ tabs: tabs(), start: 0, store: true, makers });
	w.game.show();
	expect(same(w.rowIds(), ["n:door (stbd)", "n:shutter (stbd)", "21"]), "each such row is known by a name key, and the rows stay apart (" + JSON.stringify(w.rowIds()) + ")");
	const asks = w.calls("makers").map((c) => c.text.split("\n")).reduce((a, b) => a.concat(b), []);
	expect(asks.indexOf("n:door (stbd)\tDoor (Stbd)") >= 0, "the maker request carries the key and the name (" + JSON.stringify(asks) + ")");
	const door = () => w.browser.partRows().find((r) => String(r.name) === "Door (Stbd)");

	// Assign with a tag.
	let ok = w.browser.saveAssign([w.browser.assignLine(door(), "PDY", "Hab", "Doors", "", "MTSC")]);
	expect(ok === true && String(w.browser.assignFail) === "", "Assign is stored, not refused for a missing id (" + JSON.stringify(w.browser.assignFail) + ")");
	expect(String(door().maker) === "PDY" && String(door().subtype) === "Doors", "the row shows the maker and the tag (" + door().maker + " / " + door().subtype + ")");
	const shutter = w.browser.partRows().find((r) => String(r.name) === "Shutter (Stbd)");
	expect(String(shutter.maker) === "Unsorted", "the other part with no id is not touched (" + shutter.maker + ")");

	// Move to a category.
	ok = w.browser.saveAssign([w.browser.assignLine(door(), "", "", "", "Structural", "C")]);
	expect(ok === true && String(door().category) === "Structural", "Move to category is stored (" + door().category + ")");

	// The next visit: the same plugin table, a new movie.
	const next = makeWorld({ tabs: tabs(), start: 0, store: true, makers });
	next.game.show();
	const loaded = next.browser.partRows().find((r) => String(r.name) === "Door (Stbd)");
	expect(loaded && String(loaded.maker) === "PDY" && String(loaded.subtype) === "Doors" && String(loaded.category) === "Structural", "on the next visit the maker, the tag and the category load (" + (loaded ? [loaded.maker, loaded.subtype, loaded.category].join(" / ") : "no row") + ")");

	// Reset.
	ok = next.browser.saveAssign([next.browser.assignLine(loaded, "", "", "", "", "R")]);
	const reset = next.browser.partRows().find((r) => String(r.name) === "Door (Stbd)");
	expect(ok === true && String(reset.maker) === "Unsorted" && String(reset.category || "") === "", "Reset puts the part back (" + reset.maker + " / " + reset.category + ")");

	// A press does not throw, and the game is sent the 0 it gave for the part.
	next.reset();
	let threw = "";
	try { next.browser.onAct("leaf", "n:door (stbd)"); } catch (err) { threw = String(err && err.message); }
	const told = next.game.placed.concat(next.game.previews);
	expect(threw === "" && told.every((n) => n === 0), "a press on the row works as before (" + (threw || JSON.stringify(told)) + ")");
});

scenario("every Assign line is built in one place and holds seven clean fields", () => {
	const w = makeWorld({ tabs: [{ name: "Habs", parts: [part(21, "Hab A")] }], start: 0, store: true });
	w.game.show();
	const dirty = w.browser.assignLine({ id: "21", name: "Door\r(Stbd)\tA\nB" }, "PDY\r", "Hab", "Tag\tged", "Cat\n", "MTSC");
	expect(dirty.split("\t").length === 7 && dirty.indexOf("\r") < 0 && dirty.indexOf("\n") < 0, "a tab, a line feed or a carriage return in a field stays inside it (" + JSON.stringify(dirty) + ")");
	expect(dirty.split("\t")[5] === "Door (Stbd) A B", "the name is one line (" + JSON.stringify(dirty.split("\t")[5]) + ")");
	expect(w.browser.saveAssign([dirty]) === true, "and the line is stored");
	const saved = w.browser.assignLine({ id: "find:c3", formId: "32", name: "Engine B" }, "", "", "", "", "R");
	expect(saved === "32\t\t\t\t\tEngine B\tR", "a saved row is keyed by its form id, not by its list id (" + JSON.stringify(saved) + ")");
	const long = w.browser.assignLine({ id: "21", name: "x".repeat(200) }, "", "", "", "", "R");
	expect(long.split("\t")[5].length === 96, "a long name is cut at 96 characters");
	const ask = w.browser.partName({ name: "x".repeat(200) });
	expect(ask === long.split("\t")[5], "the maker request and the Assign line carry the same name");
});

// Section 13: Find keeps its text and its results after a pick.
scenario("a press on a Find hit keeps the text and the results", () => {
	const tabs = [
		{ name: "Habs", parts: [part(1, "Hab A"), part(2, "Door Hab")] },
		{ name: "Structural", parts: [part(3, "Wing Port"), part(4, "Door Frame"), part(5, "Door Shutter")] },
		{ name: "Engines", parts: [part(6, "Engine A")] },
	];
	const w = makeWorld({ tabs, start: 0, byIndex: true });
	let textEnds = 0;
	w.hub.endText = () => { textEnds++; };
	w.game.show();
	// Every tab has been shown once, so Find with every category has their parts.
	w.browser.onAct("cat", String(w.tile(["Structural"]).id));
	w.browser.onAct("cat", String(w.tile(["Engines"]).id));
	w.browser.onAct("cat", String(w.tile(["Habs"]).id));
	expect(w.game.index === 0, "the open tab is Habs");
	w.browser.onAct("find");
	for (const ch of "door") w.browser.onChar(ch.charCodeAt(0));
	w.browser.applyFind();
	const hitOf = (formId) => (w.browser.leaves || []).find((r) => String(r.id).indexOf("find:") === 0 && String(r.formId) === String(formId));
	const hitNames = () => (w.browser.leaves || []).map((r) => String(r.name)).sort().join("|");
	expect(hitNames() === "Door Frame|Door Hab|Door Shutter" && w.shownIds().every((id) => id.indexOf("find:") === 0), "Find lists the three hits from two tabs (" + hitNames() + ")");
	expect(w.browser.findOn === true, "and the field is typing");

	// A hit on another tab: the tab opens, the part is selected, nothing is placed.
	w.browser.scroll = 1;
	w.reset();
	textEnds = 0;
	w.browser.onAct("leaf", String(hitOf(4).id));
	expect(w.game.index === 1 && String(w.browser.selId) === "4" && w.game.placed.length === 0, "the press opens the part's tab and selects it there (tab " + w.game.index + ", selected " + w.browser.selId + ", placed " + JSON.stringify(w.game.placed) + ")");
	expect(String(w.browser.tabName) === "Habs", "and the window stays on the tab it was showing (" + w.browser.tabName + ")");
	expect(String(w.browser.findText) === "door" && String(w.browser.findShown) === "door", "the Find text is kept (\"" + w.browser.findText + "\")");
	expect(hitNames() === "Door Frame|Door Hab|Door Shutter" && w.shownIds().every((id) => id.indexOf("find:") === 0), "and so are the results (" + hitNames() + ")");
	expect(w.browser.scroll === 1, "the results stay where they were scrolled to (" + w.browser.scroll + ")");
	expect(w.browser.findOn === false && textEnds === 1, "typing has ended, as ENTER ends it, so the keys are the game's again (" + textEnds + " ends)");
	expect(w.notes.some((n) => n === "FIND end why=pick kept=1"), "the log says the pick ended typing and kept the text");
	expect(w.browser.rowSelected(hitOf(4)) === true && w.browser.rowSelected(hitOf(5)) === false && w.browser.rowSelected(hitOf(2)) === false, "the hit of the selected part is the one drawn selected");
	expect(w.list.feeds === 0, "the game's list is not fed with the hits (" + w.list.feeds + " feeds)");

	// Another hit on the same tab: selected, still nothing placed, results still there.
	w.reset();
	w.browser.onAct("leaf", String(hitOf(5).id));
	expect(w.offsets().length === 0 && String(w.browser.selId) === "5" && w.game.placed.length === 0, "a hit on the open tab is selected with no category change (selected " + w.browser.selId + ")");
	expect(String(w.browser.findText) === "door" && hitNames() === "Door Frame|Door Hab|Door Shutter", "and the text and results are kept again");

	// A press on the hit that is already the selected part places it.
	w.reset();
	w.browser.onAct("leaf", String(hitOf(5).id));
	expect(same(w.game.placed, [5]) && w.offsets().length === 0, "a press on the selected part's hit places it (placed " + JSON.stringify(w.game.placed) + ")");
	expect(String(w.browser.findText) === "door" && hitNames() === "Door Frame|Door Hab|Door Shutter", "placing keeps the text and the results too");

	// A hit back on the first tab.
	w.reset();
	w.browser.onAct("leaf", String(hitOf(2).id));
	expect(w.game.index === 0 && String(w.browser.selId) === "2" && w.game.placed.length === 0 && String(w.browser.findText) === "door", "the next hit opens its own tab with the search still there (tab " + w.game.index + ")");

	// The field's clear empties it and the tab's own rows are back.
	w.browser.onAct("findclear");
	expect(String(w.browser.findText) === "" && String(w.browser.findShown) === "" && same(w.shownIds(), ["1", "2"]), "the field's clear empties the search and lists the open tab (" + JSON.stringify(w.shownIds()) + ")");

	// Esc while typing empties it as before.
	w.browser.onAct("find");
	for (const ch of "wing") w.browser.onChar(ch.charCodeAt(0));
	w.browser.applyFind();
	w.browser.onAct("leaf", String(hitOf(3).id));
	expect(String(w.browser.findText) === "wing" && w.game.index === 1, "a second search is kept after its pick");
	w.browser.onAct("find");
	expect(w.browser.findOn === true && String(w.browser.findText) === "wing", "a press on the field types on from the kept text");
	expect(w.browser.onKey("cancel") === true && String(w.browser.findText) === "" && w.browser.findOn === false && same(w.shownIds(), ["1", "2"]), "Esc in the field empties the search and the window is still the tab it was showing (" + JSON.stringify(w.shownIds()) + ")");
});

scenario("a press on a saved row keeps a Find text that filters the open tab", () => {
	const tabs = [
		{ name: "Habs", parts: [part(1, "Hab A")] },
		{ name: "Engines", parts: [part(31, "Engine A"), part(32, "Engine B")] },
	];
	const w = makeWorld({ tabs, start: 0, byIndex: true, cats: "C\tFavorites", makers: { 32: "Stroud-Eklund\tEngine\t\tFavorites" } });
	w.game.show();
	w.browser.onAct("cat", String(w.tile(["Engines"]).id));
	w.browser.onAct("cat", String(w.tile(["Habs"]).id));
	w.browser.onAct("cat", "Favorites");
	w.browser.findAll = false;
	w.browser.onAct("find");
	for (const ch of "engine") w.browser.onChar(ch.charCodeAt(0));
	w.browser.applyFind();
	const row = w.shownIds().find((id) => id.indexOf("find:") === 0);
	expect(row !== undefined, "the custom category lists its saved part under the Find text (" + JSON.stringify(w.shownIds()) + ")");
	w.reset();
	w.browser.onAct("leaf", String(row));
	expect(w.game.index === 1 && same(w.game.placed, [32]), "the press opens the part's tab and places it, as before (tab " + w.game.index + ", placed " + JSON.stringify(w.game.placed) + ")");
	expect(String(w.browser.findText) === "engine" && w.browser.findOn === false, "and the Find text is still in the field (\"" + w.browser.findText + "\")");
});

// Section 14: the Assign panel's Tag row is a dropdown of the tags in use, with Custom...
const TAG_CUSTOM = "Custom\u2026";
function tagPanel(subtype, tags) {
	const p = assignPanel({ id: "21", name: "Hab A", maker: "Deimos", partType: "Hab", subtype, category: "" });
	p.rec.tags = tags;
	// Opens the dropdown with a press on the row, or with Accept on it, and builds it.
	p.open = (byKey) => {
		if (byKey) { p.box.focusId = "tag"; p.box.onKey("ok"); } else p.box.onAct("tag", null);
		p.rec.frame();
		return p.rec.menus[p.rec.menus.length - 1];
	};
	p.labels = (menu) => menu.items.map((it) => String(it.label));
	p.sub = () => (p.rec.saved.length > 0 ? p.rec.saved[p.rec.saved.length - 1].split("\t")[3] : undefined);
	return p;
}

scenario("the Tag dropdown lists the tags in use once each, sorted, then Custom", () => {
	const p = tagPanel("Workshop", ["brig", "Armory", "armory", " Workshop ", "", "Cargo Hall", "Brig", "(none)", TAG_CUSTOM]);
	const menu = p.open(false);
	expect(String(menu.title) === "TAG", "the dropdown is titled TAG");
	expect(same(p.labels(menu), ["(none)", "Armory", "brig", "Cargo Hall", "Workshop", TAG_CUSTOM]), "its rows are (none), each tag once in A to Z order whatever its capitals, and Custom last (" + JSON.stringify(p.labels(menu)) + ")");
	expect(same(menu.items.filter((it) => it.on === true).map((it) => String(it.label)), ["Workshop"]), "the part's tag is the marked row");
	expect(menu.items.every((it) => String(it.id) === "tag" && it.dim !== true), "every row can be picked");
	// A tag the list has not seen (a part opened from a saved row) is still offered.
	const q = tagPanel("Zeta", ["Armory"]);
	expect(same(q.labels(q.open(false)), ["(none)", "Armory", "Zeta", TAG_CUSTOM]), "the part's own tag is listed even when no other part has it");
	// No tags anywhere: the two fixed rows.
	const e = tagPanel("", []);
	const empty = e.open(false);
	expect(same(e.labels(empty), ["(none)", TAG_CUSTOM]) && empty.items[0].on === true, "with no tag in use the dropdown is (none) and Custom, (none) marked");
	expect(String(e.box.tagShown()) === "(none)" && String(p.box.tagShown()) === "Workshop", "the row shows the tag, or (none)");
});

scenario("a press on the Tag row opens the dropdown on the next frame and types nothing", () => {
	const p = tagPanel("Workshop", ["Armory", "Workshop"]);
	p.box.onAct("tag", null);
	expect(p.rec.menus.length === 0 && p.rec.due.length === 1, "the press only asks for the dropdown; nothing is built inside it");
	expect(String(p.box.typing) === "" && p.rec.textOn === 0 && same(p.box.fields(), ["maker", "type", "tag", "category", "clear", "save", "cancel"]), "no text field is shown or typing (" + JSON.stringify(p.box.fields()) + ")");
	for (const ch of "zz") p.box.onChar(ch.charCodeAt(0));
	expect(String(p.box.tagText) === "Workshop", "characters do nothing while the text field is not shown (" + p.box.tagText + ")");
	expect(p.box.onKey("bksp") === false && String(p.box.tagText) === "Workshop", "and neither does Backspace");
	p.rec.frame();
	expect(p.rec.menus.length === 1 && p.rec.menus[0].focused === false, "the next frame builds it, with no row focused for a pointer");
	expect(p.rec.notes.some((n) => n === "ASSIGN tag menu tags=2 at=2 key=0") && p.rec.notes.every((n) => n.indexOf("Workshop") < 0 && n.indexOf("Armory") < 0), "the log has counts and no tag (" + p.rec.notes.join("; ") + ")");

	// A listed tag: saved at once, as a Maker or Type pick is, and the panel stays open.
	p.rec.menus[0].pick(1);
	expect(p.sub() === "Armory" && p.rec.saved.length === 1 && p.rec.closed.length === 0, "a picked tag is saved and the panel stays open (" + JSON.stringify(p.rec.saved) + ")");
	expect(String(p.box.tagText) === "Armory" && p.box.tagCustom === false && String(p.box.focusId) === "tag" && String(p.box.typing) === "", "the row shows it and nothing is being typed");
	// (none) clears the tag.
	p.open(false).pick(0);
	expect(p.sub() === "" && p.rec.saved.length === 2 && String(p.box.tagShown()) === "(none)", "(none) saves an empty tag (" + JSON.stringify(p.sub()) + ")");
});

scenario("Custom in the Tag dropdown shows the text field, and only then are characters taken", () => {
	const p = tagPanel("Workshop", ["Armory", "Workshop"]);
	const menu = p.open(false);
	menu.pick(menu.items.length - 1);
	expect(p.rec.saved.length === 0, "Custom saves nothing by itself");
	expect(p.box.tagCustom === true && same(p.box.fields(), ["maker", "type", "tag", "tagtext", "category", "clear", "save", "cancel"]), "the text field is shown under the Tag row (" + JSON.stringify(p.box.fields()) + ")");
	expect(String(p.box.typing) === "tag" && String(p.box.focusId) === "tagtext" && p.rec.textOn === 1 && p.box.caret === 8, "it is being typed in, caret after the part's tag");
	expect(String(p.box.tagShown()) === TAG_CUSTOM, "the Tag row reads Custom");
	for (let i = 0; i < 8; i++) p.box.onKey("bksp");
	for (const ch of "Night Shift") p.box.onChar(ch.charCodeAt(0));
	expect(String(p.box.tagText) === "Night Shift", "the typed text is the tag (" + p.box.tagText + ")");
	// The arrows belong to the caret while typing, not to the dropdown.
	p.box.onKey("left");
	expect(p.box.caret === 10 && p.box.tagCustom === true && String(p.box.tagText) === "Night Shift", "Left moves the caret and steps no row");
	p.box.onKey("ok");
	expect(p.sub() === "Night Shift" && same(p.rec.closed, [true]), "Accept in the field saves the typed tag and closes (" + JSON.stringify(p.sub()) + ")");

	// The dropdown opened again marks Custom while the field is shown.
	const q = tagPanel("", ["Armory"]);
	const first = q.open(false);
	first.pick(first.items.length - 1);
	const again = q.open(false);
	expect(String(q.box.typing) === "" && q.rec.textOn === 0, "a press on the Tag row ends the typing before the dropdown opens");
	expect(again.items[again.items.length - 1].on === true && again.items[0].on !== true, "and the dropdown marks Custom");
	again.pick(1);
	expect(q.sub() === "Armory" && q.box.tagCustom === false && same(q.box.fields(), ["maker", "type", "tag", "category", "clear", "save", "cancel"]), "a listed tag picked after that hides the text field again");
	// A press on the field itself types on.
	const r = tagPanel("", []);
	const m = r.open(false);
	m.pick(m.items.length - 1);
	r.box.onAct("maker", null);
	expect(String(r.box.typing) === "" && r.rec.textOn === 0, "a press on another row ends the typing");
	r.box.onAct("tagtext", null);
	expect(String(r.box.typing) === "tag" && r.rec.textOn === 1, "a press on the text field starts it again");
	// Reset puts the dropdown row back alone.
	r.box.onAct("clear", null);
	expect(r.box.tagCustom === false && String(r.box.typing) === "" && r.rec.textOn === 0, "Reset hides the text field and ends its typing");
	for (const ch of "zz") r.box.onChar(ch.charCodeAt(0));
	expect(String(r.box.tagText) === "", "so a character after Reset goes nowhere (" + r.box.tagText + ")");
});

scenario("the Tag dropdown works from the keyboard and the controller", () => {
	const p = tagPanel("Armory", ["Armory", "Brig", "Workshop"]);
	// Down from Maker and Type reaches the Tag row. Nothing types there.
	p.box.onKey("down");
	p.box.onKey("down");
	expect(String(p.box.focusId) === "tag" && String(p.box.typing) === "" && p.rec.textOn === 0, "Down reaches the Tag row and starts no typing (" + p.box.focusId + ")");
	// Accept opens the dropdown with a row focused, and does not save.
	expect(p.box.onKey("ok") === true && p.rec.saved.length === 0 && p.rec.closed.length === 0, "Accept on the Tag row is used and saves nothing");
	expect(p.rec.menus.length === 0, "the dropdown is not built inside the key press");
	p.rec.frame();
	const menu = p.rec.menus[0];
	expect(menu !== undefined && menu.focused === true, "the next frame opens it with a row focused, so Accept acts at once");
	expect(p.rec.notes.some((n) => n === "ASSIGN tag menu tags=3 at=1 key=1"), "the log says a key opened it");
	menu.pick(2);
	expect(p.sub() === "Brig" && String(p.box.focusId) === "tag", "a row picked there is saved and the focus is back on the Tag row");
	// Accept on the other fields still saves and closes.
	p.box.onKey("up");
	p.box.onKey("ok");
	expect(same(p.rec.closed, [true]), "Accept on the Type row saves and closes as before");

	// Left and Right step the row through the same choices, in the dropdown's order.
	const q = tagPanel("Armory", ["Armory", "Brig", "Workshop"]);
	q.box.focusId = "tag";
	const seen = [];
	for (let i = 0; i < 3; i++) { q.box.onKey("right"); seen.push(String(q.box.tagShown())); }
	expect(same(seen, ["Brig", "Workshop", TAG_CUSTOM]), "Right steps to the next tag and then to Custom (" + JSON.stringify(seen) + ")");
	expect(q.box.tagCustom === true && String(q.box.typing) === "tag" && String(q.box.focusId) === "tagtext" && q.rec.textOn === 1, "Custom shows the text field and starts the typing");
	expect(q.rec.saved.length === 0, "stepping saves nothing until Save");
	// Up leaves the field for the Tag row; typing ends, the field stays shown.
	q.box.onKey("up");
	expect(String(q.box.focusId) === "tag" && String(q.box.typing) === "" && q.rec.textOn === 0 && q.box.tagCustom === true, "Up goes back to the Tag row and ends the typing");
	q.box.onKey("right");
	expect(String(q.box.tagShown()) === "(none)" && q.box.tagCustom === false, "Right from Custom wraps to (none) and hides the field");
	q.box.onKey("left");
	expect(String(q.box.tagShown()) === TAG_CUSTOM && String(q.box.typing) === "tag", "Left from (none) wraps to Custom");
	// Down from the Tag row walks into the shown field and on to the category.
	const d = tagPanel("", ["Armory"]);
	const m = d.open(false);
	m.pick(m.items.length - 1);
	d.box.onKey("up");
	d.box.onKey("down");
	expect(String(d.box.focusId) === "tagtext" && String(d.box.typing) === "tag", "Down from the Tag row enters the shown text field");
	d.box.onKey("down");
	expect(String(d.box.focusId) === "category" && String(d.box.typing) === "" && d.rec.textOn === 0, "Down again leaves it for Move to category and ends the typing");
});

// ---- 9. a pill that names parts shows them from every tab --------------------------------

// Purpose: three tabs, each listed once this visit, with the real pill model in place of
//    the stand-in. Deimos makes a hab, two engines and a cockpit; a hab, an engine and a
//    cockpit carry the player's tag Favorite.
// Outputs: the world on Habs, with add(pill) and press(id) for a pill, lines() for the
//    list as text, and reachIds() for the listed parts of other tabs.
function reachWorld(extra) {
	const tabs = [
		{ name: "Habs", parts: [part(21, "Hab A"), part(22, "Hab B"), part(23, "Hab C")], stat: "$VALUE" },
		{ name: "Engines", parts: [part(31, "Engine A", { stat: 30 }), part(32, "Engine B", { stat: 40 }), part(33, "Engine C", { stat: 50 })], stat: "$THRUST" },
		{ name: "Cockpits", parts: [part(41, "Cockpit A"), part(42, "Cockpit B")] },
	];
	const makers = {
		21: "Deimos\tHab\t\t", 22: "Nova Galactic\tHab\tFavorite\t", 23: "Nova Galactic\tHab\t\t",
		31: "Deimos\tEngine\tFavorite\t", 32: "Slayton Aerospace\tEngine\t\t", 33: "Deimos\tEngine\t\t",
		41: "Deimos\tCockpit\t\t", 42: "Nova Galactic\tCockpit\tFavorite\t",
	};
	const w = makeWorld(Object.assign({ tabs, start: 0, store: true, makers, shipped: {} }, extra || {}));
	const Json = harness.loadClass(path.join(asDir, "HsbJson.as"), w.env);
	const Model = harness.loadClass(path.join(asDir, "HsbPillModel.as"), w.env);
	w.env.HsbJson = Json.statics;
	w.env.HsbPillModel = Model.statics;
	w.env.HsbBrowser = w.Browser.statics;
	w.Model = Model;
	const pills = Model.create();
	pills.__super = function () {};
	pills.HsbPillModel();
	w.hub.pills = pills;
	// How often a pill is tested, to show what a rebuild costs.
	w.tests = 0;
	const realTest = Model.statics.test;
	Model.statics.test = function (pill, row, ctx) { w.tests++; return realTest(pill, row, ctx); };
	w.game.show();
	// Every tab was listed once this visit, so the saved lists name its parts.
	for (const name of ["Engines", "Cockpits", "Habs"]) w.browser.onAct("cat", String(w.tile([name]).id));
	w.add = (pill) => { pills.pills.push(Object.assign({ match: "all", inRow: true, columns: null, tabs: ["*"] }, pill)); return pill.id; };
	w.press = (id) => w.browser.onAct("pill", id);
	w.lines = () => w.browser.flat.map((f) => (f.type === "group" ? "[" + f.label + " " + f.rows.length + "]" : String(f.row.name)));
	w.reach = () => w.browser.leaves.filter((r) => String(r.id).indexOf("find:p") === 0);
	w.reachNames = () => w.reach().map((r) => String(r.name));
	w.status = () => w.browser.hiddenText();
	w.scans = () => w.notes.filter((n) => n.indexOf("PILLS reach") === 0);
	return w;
}
// A new pill each time, so a scenario that edits one changes no other.
const deimosPill = () => ({ id: "p1", name: "Deimos", rules: [{ field: "maker", op: "anyOf", values: ["Deimos"] }] });
const favoritePill = () => ({ id: "p2", name: "Favorites", rules: [{ field: "tag", op: "anyOf", values: ["Favorite"] }] });

scenario("a pill for all tabs that names a maker lists that maker's parts of every tab", () => {
	const w = reachWorld();
	expect(same(w.lines(), ["Hab A", "Hab B", "Hab C"]) && w.status() === "" && w.browser.reachPool === null, "with no pill on the list is the open tab's, and the other tabs' saved lists are not read");
	w.add(deimosPill());
	w.reset();
	w.list.feeds = 0;
	w.press("p1");
	expect(same(w.lines(), ["Hab A", "[From Cockpits 1]", "Cockpit A", "[From Engines 2]", "Engine A", "Engine C"]),
		"the pill shows the maker's hab, then its parts of the other tabs, grouped by the tab they are on (" + w.lines().join(" | ") + ")");
	expect(w.status() === " \u00B7 2 hidden by pills or Find \u00B7 3 from other tabs", "the status line counts them apart from the open tab's parts (" + w.status() + ")");
	expect(same(w.list.entries.map((e) => Number(e.uFormID)), [21]), "the game's list is fed the open tab's part only: a part of another tab is never a game entry here");
	expect(w.reach().every((r) => r.findOnly === true && r.moved !== true && String(r.findTab) === String(r.tab) && String(r.formId).length > 0), "each is a saved row that knows its tab and its form id");
	expect(same(w.scans(), ["PILLS reach on=1 pool=5 hits=3 listed=3 unsure=0"]), "the log has one line of counts, and no part, maker or pill name (" + JSON.stringify(w.scans()) + ")");
	// A press opens the part's own tab and selects it there; nothing is placed.
	w.reset();
	const engine = w.reach().find((r) => String(r.name) === "Engine C");
	w.browser.onAct("leaf", String(engine.id));
	const held = w.lines().join(" | ");
	const heldScroll = w.browser.scroll;
	expect(w.game.index === 1 && w.offsets().length === 1 && w.game.placed.length === 0, "a press on one opens its tab with one category change and places nothing (index " + w.game.index + ", offsets " + JSON.stringify(w.offsets()) + ")");
	expect(Number(w.list.selectedEntry.uFormID) === 33, "and the part is selected there (" + w.list.selectedEntry.uFormID + ")");
	expect(w.browser.rowSelected(engine) === true, "and that row is drawn selected while the pill stays on screen");
	expect(String(w.browser.tabName) === "Habs" && w.lines().join(" | ") === held && w.browser.scroll === heldScroll, "the window stays on the pill it was showing (" + w.lines().join(" | ") + ")");
	w.browser.onAct("leaf", String(engine.id));
	expect(same(w.game.placed, [33]) && w.offsets().length === 1, "a second press on that row places it and sends no second category change (placed " + JSON.stringify(w.game.placed) + ")");
	expect(String(w.browser.tabName) === "Habs" && w.lines().join(" | ") === held, "placing leaves the window where it was");
	// Off again: the list is the tab's.
	w.press("p1");
	expect(same(w.lines(), ["Hab A", "Hab B", "Hab C"]) && w.status() === "" && String(w.browser.tabName) === "Habs", "with the pill off the list is the tab the window was showing (" + w.lines().join(" | ") + ")");
});

scenario("the pill's scope and rules decide whether it reaches other tabs", () => {
	const w = reachWorld();
	// For this tab only: it filters this tab.
	w.add(Object.assign({}, deimosPill(), { id: "here", tabs: ["Habs"] }));
	w.press("here");
	expect(same(w.lines(), ["Hab A"]) && w.reach().length === 0 && w.browser.reachPool === null, "a pill for this tab alone filters this tab and reads no other tab");
	w.press("here");
	// A tag and a category name parts too.
	w.add(favoritePill());
	w.press("p2");
	expect(same(w.lines(), ["Hab B", "[From Cockpits 1]", "Cockpit B", "[From Engines 1]", "Engine A"]), "a tag pill lists the tagged parts of every tab (" + w.lines().join(" | ") + ")");
	w.press("p2");
	w.add({ id: "cat", name: "Engines", rules: [{ field: "category", op: "anyOf", values: ["Engines"] }] });
	w.press("cat");
	expect(same(w.lines(), ["[From Engines 3]", "Engine A", "Engine B", "Engine C"]) && w.browser.shownRows.length === 0, "a category pill shows that category's parts from a tab that has none of them (" + w.lines().join(" | ") + ")");
	w.press("cat");
	// A stat limit narrows the open tab. A Class rule names parts, so ALL TABS reaches.
	w.add({ id: "lim", name: "Strong", rules: [{ field: "stat:thrust", op: "atLeast", value: 40 }] });
	const scansBefore = w.scans().length;
	w.press("lim");
	expect(w.reach().length === 0 && w.scans().length === scansBefore, "a pill of a stat limit names no part: it narrows the open tab and tests no part of another");
	w.press("lim");
	// Match any: every rule must name parts.
	w.add({ id: "any", name: "Deimos or favorite", match: "any", rules: [{ field: "maker", op: "anyOf", values: ["Deimos"] }, { field: "tag", op: "anyOf", values: ["Favorite"] }] });
	w.press("any");
	expect(same(w.reachNames(), ["Cockpit A", "Cockpit B", "Engine A", "Engine C"]), "with match any, a pill whose rules all name parts lists either kind (" + w.reachNames().join(", ") + ")");
	w.press("any");
	w.add({ id: "loose", name: "Deimos or class A", match: "any", rules: [{ field: "maker", op: "anyOf", values: ["Deimos"] }, { field: "class", op: "anyOf", values: ["A"] }] });
	w.press("loose");
	expect(same(w.reachNames().slice().sort(), ["Cockpit A", "Engine A", "Engine B", "Engine C"]), "with match any, a Class rule names parts, so Deimos or Class A reaches the other tabs (" + w.reachNames().join(", ") + ")");
	expect(w.reach().some((r) => String(r.name) === "Engine B" && r.unsure === true), "an engine whose class is not known yet stays listed as not checked yet");
	w.press("loose");
	w.add({ id: "statany", name: "Deimos or strong", match: "any", rules: [{ field: "maker", op: "anyOf", values: ["Deimos"] }, { field: "stat:thrust", op: "atLeast", value: 40 }] });
	w.press("statany");
	expect(w.reach().length === 0, "with match any, a pill a part can pass on a stat limit alone does not reach");
	w.press("statany");
	// The model's own answers.
	const M = w.Model.statics;
	expect(M.names(deimosPill()) && M.reaches(Object.assign({ tabs: ["*"] }, deimosPill())) && !M.reaches(Object.assign({}, deimosPill(), { tabs: ["Habs"] })) && M.reaches(Object.assign({}, deimosPill(), { tabs: ["Habs", "Engines"] })),
		"a pill reaches when it names parts and is for all tabs or for several");
	expect(!M.names({ rules: [{ field: "maker", op: "anyOf", values: [] }] }) && !M.names({ rules: [] }) && !M.names({ rules: [{ field: "onMyShip", op: "is", value: true }] }), "a rule with no value names nothing, nor does a rule with no game data");
	expect(M.signature(deimosPill()) !== M.signature(favoritePill()) && M.signature(deimosPill()) === M.signature(Object.assign({}, deimosPill(), { name: "Other name", id: "x" })), "a pill's signature follows what it asks, not what it is called");
});

scenario("every pill that is on holds for a part of another tab, as it does on the open tab", () => {
	const w = reachWorld();
	w.add(deimosPill());
	w.add({ id: "lim", name: "Strong", rules: [{ field: "stat:thrust", op: "atLeast", value: 40 }] });
	w.press("p1");
	w.press("lim");
	// A pill is a view: pressing the second pill turned the first off.
	expect(!w.hub.pills.isOn("p1") && w.hub.pills.isOn("lim") && w.hub.pills.onFor("Habs").length === 1, "pressing a second pill turns the first off, so one pill is on");
	w.press("lim");
	w.press("p1");
	// Engines list their thrust for every row; the cockpits' cards were not read.
	expect(same(w.reachNames(), ["Cockpit A", "Engine A", "Engine C"]), "Deimos again: its parts of other tabs, and a part whose card is not read yet stays (" + w.reachNames().join(", ") + ")");
	// A pill for this tab alone keeps the list on this tab.
	w.add({ id: "here", name: "Named A", tabs: ["Habs"], rules: [{ field: "maker", op: "anyOf", values: ["Deimos", "Nova Galactic"] }] });
	w.press("p1");
	w.press("here");
	expect(!w.hub.pills.isOn("p1") && w.reach().length === 0, "a pill for this tab alone replaces the pill that was on, and no part of another tab is listed (" + w.lines().join(" | ") + ")");
	w.press("here");
	w.press("p1");
	// Find in this tab narrows them like the tab's own rows.
	w.browser.findAll = false;
	w.browser.findText = "engine c";
	w.browser.findShown = "engine c";
	w.browser.afterFilter();
	expect(same(w.lines(), ["[From Engines 1]", "Engine C"]), "Find in this tab narrows the parts of other tabs too (" + w.lines().join(" | ") + ")");
	w.browser.findText = "";
	w.browser.findShown = "";
	w.browser.afterFilter();
	// A part the player moved to this tab is under Moved here, once.
	const row31 = w.reach().find((r) => String(r.formId) === "31");
	expect(w.browser.saveAssign([w.browser.assignLine(row31, "Deimos", "Engine", "Favorite", "Habs", "MTSC")]) === true, "an engine is moved to Habs");
	const names = w.browser.leaves.map((r) => String(r.name));
	expect(names.filter((n) => n === "Engine A").length === 1 && w.browser.leaves.find((r) => String(r.name) === "Engine A").moved === true && same(w.reachNames(), ["Cockpit A", "Engine C"]),
		"a part moved to this tab is listed once, under Moved here (" + names.join(", ") + ")");
	// A maker set by Assign is followed at once.
	const row42 = { id: "42", name: "Cockpit B", raw: null };
	expect(w.browser.saveAssign([w.browser.assignLine(row42, "Deimos", "Cockpit", "", "", "M")]) === true && same(w.reachNames(), ["Cockpit A", "Cockpit B", "Engine C"]),
		"a part given the maker with Assign joins the list without leaving the tab (" + w.reachNames().join(", ") + ")");
});

scenario("the parts of other tabs are tested once, not on every preview, and only while such a pill is on", () => {
	const w = reachWorld();
	w.add(deimosPill());
	// No pill on: a preview builds the list again and tests nothing of the other tabs.
	w.tests = 0;
	w.browser.selectPart("22");
	w.browser.learn(gameCard("Hab B"));
	expect(w.tests === 0 && w.browser.reachPool === null && w.scans().length === 0, "with no pill on, a preview tests no part and reads no saved list (" + w.tests + " tests)");
	w.press("p1");
	const first = w.tests;
	expect(first === 3 + 5 && w.scans().length === 1, "the press tests the open tab's three parts and the five of the other tabs, once (" + first + " tests)");
	const pool = w.browser.reachPool;
	const rows = w.browser.reachMemo.rows;
	w.tests = 0;
	w.browser.selectPart("21");
	w.browser.learn(gameCard("Hab A"));
	w.browser.learn(gameCard("Hab A"));
	expect(w.tests === 6 && w.scans().length === 1 && w.browser.reachPool === pool && w.browser.reachMemo.rows === rows, "two previews test the open tab's parts again and none of the other tabs' (" + w.tests + " tests, " + w.scans().length + " scan)");
	expect(same(w.reachNames(), ["Cockpit A", "Engine A", "Engine C"]), "and the list still holds them");
	// A group closed by its header stays closed, and its parts are counted as such.
	w.browser.onAct("group", "t:From Engines");
	expect(same(w.lines(), ["Hab A", "[From Cockpits 1]", "Cockpit A", "[From Engines 2]"]) && w.status().indexOf("3 from other tabs \u00B7 2 in closed groups") > 0, "a From group closes on a press on its header (" + w.status() + ")");
	w.browser.onAct("group", "t:From Engines");
	// An edit to the pill is a new question.
	w.hub.pills.byId("p1").rules[0].values = ["Nova Galactic"];
	w.browser.afterPills();
	expect(w.scans().length === 2 && same(w.reachNames(), ["Cockpit B"]), "after the pill is edited the parts are tested again (" + w.reachNames().join(", ") + ")");
	// Where the list is not the game's own tab, nothing of other tabs is added.
	for (const [what, set, unset] of [
		["Flight Check's read-only list", (b) => { b.readOnly = true; }, (b) => { b.readOnly = false; }],
		["the Upgrade screen's list", (b) => { b.upgrade = true; }, (b) => { b.upgrade = false; }],
		["the category grid", (b) => { b.grid = true; }, (b) => { b.grid = false; }],
	]) {
		set(w.browser);
		w.browser.rebuild();
		expect(w.reach().length === 0 && w.status().indexOf("other tabs") < 0, what + " lists no part of another tab");
		unset(w.browser);
	}
	w.browser.rebuild();
	expect(w.reach().length === 1, "back on the plain list they are listed again");
	// Nothing here runs on a clock.
	const src = ["pillReach", "reachPoolRows", "reachScan", "countReach", "reachView"].map((name) => String(w.Browser.proto[name])).join("\n");
	expect(!/ENTER_FRAME|Timer|addEventListener|callDll\(|fileOp/.test(src), "the lookup adds no listener, no timer and no plugin or file call of its own");
});

scenario("a pill that names very many parts lists the first 200 and says how many there are", () => {
	const many = [];
	const makers = { 21: "Deimos\tHab\t\t" };
	for (let i = 0; i < 250; i++) { many.push(part(1000 + i, "Engine " + String(i).padStart(3, "0"))); makers[1000 + i] = "Deimos\tEngine\t\t"; }
	const w = makeWorld({ tabs: [{ name: "Habs", parts: [part(21, "Hab A")] }, { name: "Engines", parts: many }], start: 0, store: true, makers, shipped: {} });
	const Json = harness.loadClass(path.join(asDir, "HsbJson.as"), w.env);
	const Model = harness.loadClass(path.join(asDir, "HsbPillModel.as"), w.env);
	Object.assign(w.env, { HsbJson: Json.statics, HsbPillModel: Model.statics, HsbBrowser: w.Browser.statics });
	const pills = Model.create();
	pills.__super = function () {};
	pills.HsbPillModel();
	w.hub.pills = pills;
	w.game.show();
	for (const name of ["Engines", "Habs"]) w.browser.onAct("cat", String(w.tile([name]).id));
	pills.pills.push(Object.assign({ match: "all", inRow: true, columns: null, tabs: ["*"] }, deimosPill()));
	w.browser.onAct("pill", "p1");
	const listed = w.browser.leaves.filter((r) => String(r.id).indexOf("find:p") === 0);
	expect(listed.length === 200 && String(listed[0].name) === "Engine 000" && String(listed[199].name) === "Engine 199", "200 are listed, in name order (" + listed.length + ")");
	expect(w.browser.hiddenText() === " \u00B7 200 of 250 from other tabs", "and the status line says 200 of 250 (" + w.browser.hiddenText() + ")");
});

scenario("the pill editor says what the list will show from other tabs", () => {
	const w = reachWorld();
	const draft = (extra) => Object.assign({ id: "", name: "Draft", match: "all", inRow: true, columns: null, tabs: ["*"] }, extra);
	const deimos = draft({ rules: deimosPill().rules });
	const here0 = draft({ rules: deimosPill().rules, tabs: ["Habs"] });
	expect(w.browser.countMatches(deimos) === 4 && w.browser.countReach(deimos, "") === 3, "a draft for all tabs that names a maker: one part here and three from other tabs, four in all (" + w.browser.countMatches(deimos) + ")");
	expect(w.browser.countMatches(here0) === 1, "the same draft for this tab alone matches the one part here (" + w.browser.countMatches(here0) + ")");
	const here = draft({ rules: deimosPill().rules, tabs: ["Habs"] });
	expect(w.browser.countReach(here, "") === 3 && w.Model.statics.reaches(here) === false, "the same draft for this tab alone is counted as ALL TABS would list it, so the editor can say what ALL TABS adds");
	expect(w.browser.countReach(draft({ rules: [{ field: "stat:thrust", op: "atLeast", value: 40 }] }), "") === 0, "a draft of a stat limit adds nothing from other tabs");
	expect(w.Model.statics.names(draft({ rules: [{ field: "class", op: "anyOf", values: ["A"] }] })) === true, "a Class rule with a letter names parts");
	expect(w.browser.countReach(draft({ rules: deimosPill().rules, tabs: ["Engines"] }), "") === 0, "nor does a draft that is not used on this tab");
	// The other pills that are on count, the pill being edited does not count twice.
	w.add(favoritePill());
	w.press("p2");
	expect(w.browser.countReach(deimos, "") === 1, "with the Favorites pill on, the Deimos draft adds the one part both name (" + w.browser.countReach(deimos, "") + ")");
	expect(w.browser.countReach(draft({ id: "p2", rules: deimosPill().rules }), "p2") === 3, "a draft that replaces the pill that is on is counted without it");
	const before = w.tests;
	w.browser.countReach(draft({ id: "p2", rules: deimosPill().rules }), "p2");
	w.browser.countReach(draft({ id: "p2", rules: deimosPill().rules }), "p2");
	expect(w.tests === before, "painting the editor again with the same draft tests nothing");
});

// ---- 13. the Upgrade Ship list -----------------------------------------------------------

// The upgrades the toy game offers for the ship's engines, in the game's order, and who
// makes them. The last row is the category the player gave one of them.
const UPGRADE_IDS = ["201", "202", "203", "204", "205"];
const upgradeEngines = () => [
	part(201, "White Dwarf 1000 Engine", { stat: 10 }), part(202, "White Dwarf 2000 Engine", { stat: 20 }), part(203, "Artemis DT80 Engine", { stat: 8 }),
	part(204, "SAL-6110 Engine", { stat: 12 }), part(205, "Amun-1 Engine", { stat: 5 }),
];
const UPGRADE_MAKERS = {
	201: "Reladyne\tEngine\t\t", 202: "Reladyne\tEngine\t\t", 203: "Panoptes\tEngine\t\t", 204: "Slayton Aerospace\tEngine\t\t", 205: "Amun Dunn\tEngine\t\t",
	21: "Deimos\tHab\t\t", 22: "Nova Galactic\tHab\t\tFavorites", 31: "Deimos\tEngine\t\t", 32: "Slayton Aerospace\tEngine\t\t", 41: "Deimos\tCockpit\t\t",
};
const UPGRADE_LINE = "PARTS upgrade tab=ENGINES game=5 listed=5 shown=5 closed=0 pills=0";

// Purpose: a builder visit followed by the Upgrade Ship list.
// Inputs: makeWorld options. Outputs: the world on the Add Parts tab Habs, every tab
//    listed once (so the saved lists hold their parts), with
//    upgrade(parts, name, hide): the game shows its upgrade list (after hiding the
//       palette unless hide is false, as when it moves from one list to the next);
//    builder(hide): the game shows the Add Parts tabs again (after hiding the list
//       unless hide is false);
//    lines(): the list as text; fed(): the ids in the game's own list, in order.
function upgradeWorld(extra) {
	const addTabs = [
		{ name: "Habs", parts: [part(21, "Hab A"), part(22, "Hab B")] },
		{ name: "Engines", parts: [part(31, "Engine A"), part(32, "Engine B")], stat: "$THRUST" },
		{ name: "Cockpits", parts: [part(41, "Cockpit A")] },
	];
	const w = makeWorld(Object.assign({ tabs: addTabs, start: 0, byIndex: true, cats: "C\tFavorites", makers: Object.assign({}, UPGRADE_MAKERS) }, extra || {}));
	w.game.show();
	w.game.pump();
	if (!extra || extra.sync !== false) {
		for (const name of ["Engines", "Cockpits", "Habs"]) w.browser.onAct("cat", String(w.tile([name]).id));
	}
	w.upgrade = (parts, name, hide) => {
		if (hide !== false) w.game.hide();
		w.game.tabs = [{ name: name || "ENGINES", parts: parts || upgradeEngines(), stat: "$THRUST" }];
		w.game.index = 0;
		w.game.upgrade = true;
		w.game.show();
	};
	w.builder = (hide) => {
		if (hide !== false) w.game.hide();
		w.game.tabs = addTabs;
		w.game.index = 0;
		w.game.upgrade = false;
		w.game.show();
		w.game.pump();
	};
	w.lines = () => w.browser.flat.map((f) => (f.type === "leaf" ? String(f.row.name) : "[" + f.label + " " + f.rows.length + (f.open ? "" : " closed") + "]"));
	w.fed = () => w.list.entries.map((e) => String(e.uFormID));
	w.upgradeNotes = () => w.notes.filter((n) => n.indexOf("PARTS upgrade") === 0);
	return w;
}

scenario("the Upgrade Ship list shows every entry the game sent", () => {
	const w = upgradeWorld();
	w.reset();
	w.upgrade();
	expect(w.browser.upgrade === true && same(w.rowIds(), UPGRADE_IDS), "every entry of the game's upgrade list is a row (" + JSON.stringify(w.rowIds()) + ")");
	expect(same(w.shownIds(), UPGRADE_IDS) && w.browser.shownCount() === 5 && w.browser.hiddenText() === "", "all five are shown and the status line names nothing hidden (\"" + w.browser.hiddenText() + "\")");
	expect(same(w.fed(), UPGRADE_IDS), "the game's own list holds all five, so its keys reach each one");
	expect(same(w.upgradeNotes(), [UPGRADE_LINE]), "one log line counts what the game sent, what is listed and what is shown (" + JSON.stringify(w.upgradeNotes()) + ")");
	expect(w.offsets().length === 0 && w.calls("partsave").length === 0, "no category event is sent and the upgrade list is not saved as a tab");
	expect(String(w.browser.viewName()) === "ENGINES", "the title is the game's name for the list");
	// The same list again writes no second line; another list does.
	w.game.show();
	expect(w.upgradeNotes().length === 1, "the same list sent again writes no second log line");
	w.upgrade(upgradeEngines().slice(0, 2), "SHIELDS", false);
	expect(same(w.rowIds(), ["201", "202"]) && w.upgradeNotes()[1] === "PARTS upgrade tab=SHIELDS game=2 listed=2 shown=2 closed=0 pills=0", "the next system's list replaces it and is counted (" + w.upgradeNotes()[1] + ")");
	// An entry the game gave no form id cannot be previewed or applied: it is counted, not listed.
	w.upgrade(upgradeEngines().concat([part(undefined, "No Id Engine")]));
	expect(same(w.rowIds(), UPGRADE_IDS) && w.upgradeNotes().some((n) => n.indexOf("game=6 listed=5 shown=5") > 0), "an entry with no form id is counted apart in the log (" + w.upgradeNotes()[w.upgradeNotes().length - 1] + ")");
	// A list of one is a list of one.
	w.upgrade(upgradeEngines().slice(2, 3));
	expect(same(w.rowIds(), ["203"]) && w.browser.shownCount() === 1 && w.upgradeNotes().some((n) => n.indexOf("game=1 listed=1 shown=1") > 0), "when the game offers one upgrade, one is listed and the log says the game sent one");
	expect(w.upgradeNotes().every((n) => !/Engine|Dwarf|Artemis|Amun|SAL/.test(n)), "the log lines hold counts and the list's name, never a part's name");
});

scenario("the groups of the Upgrade Ship list are open until the player closes one", () => {
	for (const mode of ["maker", "type", "both"]) {
		const w = upgradeWorld();
		w.hub.groupMode = mode;
		w.upgrade();
		const leaves = w.browser.flat.filter((f) => f.type === "leaf").map((f) => String(f.row.id)).sort();
		const groups = w.browser.flat.filter((f) => f.type !== "leaf");
		expect(same(leaves, UPGRADE_IDS) && groups.length > 0 && groups.every((g) => g.open === true), "grouped by " + mode + ": every group is open and every upgrade is in view (" + w.lines().join(" | ") + ")");
		expect(w.browser.closedRows === 0 && w.browser.hiddenText() === "", "grouped by " + mode + ": nothing sits in a closed group");
	}
	const w = upgradeWorld();
	w.hub.groupMode = "maker";
	w.upgrade();
	expect(same(w.lines(), ["[Amun Dunn 1]", "Amun-1 Engine", "[Panoptes 1]", "Artemis DT80 Engine", "[Reladyne 2]", "White Dwarf 1000 Engine", "White Dwarf 2000 Engine", "[Slayton Aerospace 1]", "SAL-6110 Engine"]),
		"by maker the list is every maker's upgrades, open (" + w.lines().join(" | ") + ")");
	expect(same(w.fed().slice().sort(), UPGRADE_IDS) && w.fed().length === 5, "and the game's list holds all five in that order (" + w.fed().join(",") + ")");
	// The player closes a group: its rows fold away, the status line says so, the keys still reach them.
	const amun = w.browser.flat.find((f) => f.type === "group" && f.label === "Amun Dunn");
	w.browser.onAct("group", String(amun.key));
	expect(w.lines()[0] === "[Amun Dunn 1 closed]" && w.lines().indexOf("Amun-1 Engine") < 0 && w.browser.hiddenText() === " \u00B7 1 in closed groups", "a group the player closes folds away and is counted (" + w.browser.hiddenText() + ")");
	expect(w.fed().length === 5, "the game's list still holds the folded upgrade");
	// The game's selection lands in it: the group opens again.
	w.list.sel = w.fed().indexOf("205");
	w.browser.syncList();
	expect(w.lines().indexOf("Amun-1 Engine") === 1 && w.lines()[0] === "[Amun Dunn 1]", "the group opens again when the game's selection lands in it");
	w.browser.onAct("group", String(amun.key));
	// Add Parts keeps its own groups: none was opened by the Upgrade list, and its own stay as they were.
	expect(Object.keys(w.browser.open).every((k) => k.indexOf("up:") === 0), "the Upgrade list keeps its group flags apart (" + Object.keys(w.browser.open).join(",") + ")");
	w.builder();
	w.browser.onAct("cat", String(w.tile(["Engines"]).id));
	const add = w.browser.flat.filter((f) => f.type === "group");
	expect(add.length === 2 && add.filter((g) => g.open).length === 1, "back in Add Parts a maker group is closed until opened, as before: only the selected part's is open (" + w.lines().join(" | ") + ")");
});

scenario("a view left open in Add Parts does not stand in for the upgrades", () => {
	const views = [
		["a saved tab", (w) => { w.browser.browseTab = "Habs"; w.browser.browseNote = "x"; }, "saved tab"],
		["a custom category", (w) => { w.browser.onAct("cat", "Favorites"); }, "category"],
		["the category grid", (w) => { w.browser.onAct("grid"); }, "grid"],
		["the grid's maker chip", (w) => { w.browser.onAct("grid"); w.browser.onAct("maker", "Deimos"); }, "grid"],
	];
	for (const [what, open, word] of views) {
		for (const hide of [true, false]) {
			const w = upgradeWorld();
			open(w);
			const how = what + (hide ? "" : ", the palette not hidden in between");
			w.reset();
			w.upgrade(null, null, hide);
			expect(same(w.shownIds(), UPGRADE_IDS) && same(w.fed(), UPGRADE_IDS), how + ": the list is the game's five upgrades (" + JSON.stringify(w.shownIds()) + ")");
			expect(String(w.browser.viewName()) === "ENGINES" && w.browser.grid === false && String(w.browser.makerChip) === "" && String(w.browser.browseTab) === "" && String(w.browser.horizonCat) === "",
				how + ": the title is the upgrade list's and no Add Parts view is left open");
			expect(w.notes.indexOf("PARTS upgrade put away " + word) >= 0, how + ": the log says what was put away (" + JSON.stringify(w.upgradeNotes()) + ")");
			expect(w.offsets().length === 0, how + ": no category event is sent");
		}
	}
	// With nothing to put away the log has only the count line.
	const plain = upgradeWorld();
	plain.reset();
	plain.upgrade();
	expect(same(plain.upgradeNotes(), [UPGRADE_LINE]), "with no Add Parts view open nothing is put away (" + JSON.stringify(plain.upgradeNotes()) + ")");
});

scenario("Find does not cross between Add Parts and the Upgrade Ship list", () => {
	const w = upgradeWorld();
	const type = (text) => { w.browser.onAct("find"); for (const ch of text) w.browser.onChar(ch.charCodeAt(0)); w.browser.applyFind(); w.browser.endFind("test"); };
	// Add Parts: Find over every category lists hits from the saved lists.
	type("engine");
	expect(w.browser.findAll === true && w.shownIds().length === 2 && w.shownIds().every((id) => id.indexOf("find:") === 0), "in Add Parts, Find over every category lists the two engines of another tab (" + JSON.stringify(w.shownIds()) + ")");
	w.reset();
	w.upgrade();
	expect(String(w.browser.findText) === "" && String(w.browser.findShown) === "" && same(w.shownIds(), UPGRADE_IDS), "the Upgrade list opens with an empty Find and all five upgrades, not with the Add Parts hits (" + JSON.stringify(w.shownIds()) + ")");
	expect(w.notes.indexOf("PARTS upgrade put away find") >= 0, "and the log says the Find was put away");
	// Find typed for the upgrades narrows the upgrades and lists nothing else.
	type("dwarf");
	expect(same(w.shownIds(), ["201", "202"]) && w.browser.findListed() === false && w.browser.findEverywhere() === false, "Find in the Upgrade list narrows the upgrades (" + JSON.stringify(w.shownIds()) + ")");
	expect(w.browser.hiddenText() === " \u00B7 3 hidden by pills or Find", "and the status line counts what it hides (" + w.browser.hiddenText() + ")");
	type("dwarfengine");
	expect(w.shownIds().length === 0 && w.browser.findMissText().indexOf("in ENGINES") > 0, "a text no upgrade has lists nothing and says it looked in this list (" + w.browser.findMissText() + ")");
	w.browser.onAct("findclear");
	type("engine");
	expect(same(w.shownIds(), UPGRADE_IDS), "a word every upgrade has lists the five upgrades and no part of Add Parts (" + JSON.stringify(w.shownIds()) + ")");
	type("dwarf");
	// The same system's list again keeps the text; another system's list empties it.
	w.game.show();
	expect(String(w.browser.findText).indexOf("dwarf") >= 0, "the same list sent again keeps the Find the player typed for it");
	w.upgrade(upgradeEngines().slice(2, 5), "SHIELDS", false);
	expect(String(w.browser.findText) === "" && same(w.shownIds(), ["203", "204", "205"]), "another system's list opens with an empty Find and every upgrade (" + JSON.stringify(w.shownIds()) + ")");
	// Back in Add Parts: the upgrade Find is gone, the scope is as the player left it.
	type("sal");
	w.reset();
	w.builder();
	expect(String(w.browser.findText) === "" && same(w.shownIds(), ["21"]) && w.browser.movedAway === 1 && w.notes.indexOf("PARTS upgrade left, Find emptied") >= 0, "Add Parts opens with an empty Find and its own tab, the filed hab under its category as before (" + JSON.stringify(w.shownIds()) + ")");
	expect(w.browser.findAll === true && w.browser.findEverywhere() === true, "and Find's scope is every category, as the player left it");
	// The Add Parts tab change that follows empties nothing.
	type("hab");
	w.browser.onAct("cat", String(w.tile(["Engines"]).id));
	expect(String(w.browser.findText) === "hab", "inside Add Parts a tab change keeps the Find text, as before");
});

scenario("an upgrade is listed whatever category the player gave the part, and no saved part joins the list", () => {
	// The player moved one of the upgrades to a category of their own, and moved a hab to "Engines".
	const makers = Object.assign({}, UPGRADE_MAKERS, { 203: "Panoptes\tEngine\t\tFavorites", 204: "Slayton Aerospace\tEngine\t\tHabs", 21: "Deimos\tHab\t\tEngines" });
	for (const name of ["ENGINES", "Engines"]) {
		const w = upgradeWorld({ makers });
		w.upgrade(null, name);
		expect(same(w.shownIds(), UPGRADE_IDS) && same(w.fed(), UPGRADE_IDS), "list named " + name + ": an upgrade the player filed under another category is still listed (" + JSON.stringify(w.shownIds()) + ")");
		expect(w.browser.hiddenText() === "" && w.browser.movedAway === 0, "list named " + name + ": none is counted as moved to another category (\"" + w.browser.hiddenText() + "\")");
		expect(w.browser.leaves.every((r) => r.moved !== true) && w.lines().indexOf("[Moved here 1 closed]") < 0, "list named " + name + ": a part the player moved to a category of that name does not join the upgrades (" + w.lines().join(" | ") + ")");
		// The same parts in Add Parts are filed as before.
		w.builder();
		w.browser.onAct("cat", String(w.tile(["Engines"]).id));
		expect(w.lines().indexOf("[Moved here 1 closed]") >= 0, "list named " + name + ": back in Add Parts the moved hab is under Moved here on Engines, as before (" + w.lines().join(" | ") + ")");
	}
	// Grouped, a filed upgrade's group opens when the game's selection lands on it.
	const g = upgradeWorld({ makers });
	g.hub.groupMode = "maker";
	g.upgrade();
	const pan = g.browser.flat.find((f) => f.type === "group" && f.label === "Panoptes");
	g.browser.onAct("group", String(pan.key));
	g.list.sel = g.fed().indexOf("203");
	g.browser.syncList();
	expect(g.lines().indexOf("Artemis DT80 Engine") >= 0, "the group of an upgrade filed under a category opens for the game's selection, like any other");
});

scenario("a scan or a pick left over from Add Parts does not hold the Upgrade Ship list back", () => {
	// The game answers a category step on a later update: the lap is under way when the
	// game shows its upgrade list without hiding the palette first.
	const w = upgradeWorld({ sync: false });
	w.game.hide();
	w.browser.savedRing = null;
	w.game.show();
	w.game.pump(1);
	expect(w.browser.lap !== null && w.browser.lap !== undefined, "a lap of the category ring is under way");
	w.reset();
	w.upgrade(null, null, false);
	expect(w.browser.lap === null && same(w.shownIds(), UPGRADE_IDS) && same(w.fed(), UPGRADE_IDS), "the upgrade list is built at once, not kept behind the scan (" + JSON.stringify(w.shownIds()) + ")");
	expect(w.offsets().length === 0 && w.notes.indexOf("PARTS upgrade put away scan") >= 0, "the scan ends, no category event goes to the upgrade list, and the log says so (" + JSON.stringify(w.upgradeNotes()) + ")");
	// Back on the Add Parts tabs with the palette still not hidden: no show asked for a
	// lap, so the first Add Parts list does, and the ring is read to its end.
	w.reset();
	w.builder(false);
	expect(w.browser.lap === null && w.browser.ringClosed === true && w.browser.ringList.length === 3, "the first Add Parts list after it reads the ring to its end (" + w.browser.ringList.length + " tabs)");
	expect(same(w.offsets(), [1, 1, 1]) && String(w.browser.tabName) === "Habs" && same(w.shownIds(), ["21"]), "by one lap, and the tab it began on is shown (" + JSON.stringify(w.offsets()) + ")");
	// With the ring already read, the same road asks for no lap.
	const done = upgradeWorld();
	done.upgrade(null, null, false);
	done.reset();
	done.builder(false);
	expect(done.offsets().length === 0 && same(done.shownIds(), ["21"]), "a ring that was read to its end before the upgrades is not read again (" + JSON.stringify(done.offsets()) + ")");
	// A part the player picked from a saved list waits for its tab: it is not selected or applied here.
	const p = upgradeWorld();
	p.browser.landFormId = "203";
	p.browser.landName = "Artemis DT80 Engine";
	p.browser.landPlace = true;
	p.reset();
	p.upgrade();
	expect(p.game.placed.length === 0 && String(p.list.selectedEntry.uFormID) === "201", "a pick that waited for an Add Parts tab is not applied as an upgrade (applied " + JSON.stringify(p.game.placed) + ")");
	expect(String(p.browser.jumpHint) === "" && p.notes.indexOf("PARTS upgrade put away pick") >= 0, "it leaves no hint behind, and the log names it");
});

scenario("in the Upgrade Ship list the keys, the pointer and a press go through the game's own list", () => {
	const w = upgradeWorld();
	w.hub.groupMode = "maker";
	w.reset();
	w.upgrade();
	expect(String(w.list.selectedEntry.uFormID) === "201" && String(w.browser.selId) === "201", "the list starts on the entry the game starts on (" + w.list.selectedEntry.uFormID + ")");
	// The game's Down, five times: every upgrade is previewed once, in the order shown.
	const order = w.browser.flat.filter((f) => f.type === "leaf").map((f) => Number(f.row.id));
	const at = order.indexOf(201);
	w.reset();
	for (let i = 0; i < 5; i++) { w.list.MoveSelection(1); w.browser.syncList(); }
	const want = [1, 2, 3, 4, 5].map((s) => order[(at + s) % 5]);
	expect(same(w.game.previews, want), "the game's Down walks the upgrades in the order they are shown, and each is previewed by the game (" + JSON.stringify(w.game.previews) + ")");
	expect(w.sent.every((e) => e.name === "ShipEditor_PreviewUpgrade"), "only the game's own upgrade preview is sent (" + [...new Set(w.sent.map((e) => e.name))].join(",") + ")");
	expect(String(w.browser.selId) === "201", "and the row drawn selected follows the game's selection");
	// A press applies exactly the pressed upgrade through the game's own handler.
	w.reset();
	w.browser.onAct("leaf", "204");
	expect(same(w.game.placed, [204]) && w.sent.filter((e) => e.name === "ShipEditor_SelectedUpgrade").length === 1, "a press applies the pressed upgrade once (" + JSON.stringify(w.game.placed) + ")");
	expect(w.sent.every((e) => e.name === "ShipEditor_PreviewUpgrade" || e.name === "ShipEditor_SelectedUpgrade") && w.menus.length === 0, "nothing of Add Parts is sent and no part menu opens (" + [...new Set(w.sent.map((e) => e.name))].join(",") + ")");
	// A rested pointer on a row selects it in the game's list, which previews it.
	w.reset();
	w.browser.selectPart("203");
	expect(same(w.game.previews, [203]) && String(w.list.selectedEntry.uFormID) === "203", "the pointer on a row selects it in the game's list, and the game previews it");
});

scenario("in the Upgrade Ship list a pill narrows only by the player's press and adds no part of another tab", () => {
	const w = reachWorld();
	w.add(deimosPill());
	w.press("p1");
	expect(w.reach().length === 3, "in Add Parts the pill lists the maker's parts of the other tabs");
	// The upgrades: two are Deimos's, three are not.
	const upgrades = [part(31, "Engine A"), part(33, "Engine C"), part(32, "Engine B"), part(51, "Engine D"), part(52, "Engine E")];
	const show = () => { w.game.hide(); w.game.tabs = [{ name: "ENGINES", parts: upgrades, stat: "$THRUST" }]; w.game.index = 0; w.game.upgrade = true; w.game.show(); };
	w.reset();
	show();
	expect(same(w.lines(), ["Engine A", "Engine C"]) && w.reach().length === 0, "the pill the player left on narrows the upgrades to its maker and adds no part of another tab (" + w.lines().join(" | ") + ")");
	expect(w.status() === " \u00B7 3 hidden by pills or Find", "the status line counts the upgrades it hides (" + w.status() + ")");
	expect(w.notes.indexOf("PARTS upgrade tab=ENGINES game=5 listed=5 shown=2 closed=0 pills=1") >= 0, "and the log tells the game's five from the two shown (" + JSON.stringify(w.notes.filter((n) => n.indexOf("PARTS upgrade") === 0)) + ")");
	// Clear turns it off: every upgrade is back.
	w.browser.onAct("clear");
	expect(same(w.browser.leaves.map((r) => String(r.name)), ["Engine A", "Engine C", "Engine B", "Engine D", "Engine E"]) && w.status().indexOf("hidden") < 0, "Clear turns the pill off and all five upgrades are listed, none hidden (" + w.lines().join(" | ") + ")");
	expect(w.list.entries.length === 5, "and the game's list holds all five again");
});

// ---- 14. where Find looks while a pill is on -----------------------------------------------

// Types a Find text the way the field does, applies it as the typing pause does, and
// ends the typing.
function typeFind(w, text) {
	w.browser.onAct("findclear");
	w.browser.onAct("find");
	for (const ch of text) w.browser.onChar(ch.charCodeAt(0));
	w.browser.applyFind();
	w.browser.endFind("test");
}
const leafNames = (w) => w.browser.leaves.map((r) => String(r.name));
const PILL_LIST = ["Hab A", "[From Cockpits 1]", "Cockpit A", "[From Engines 2]", "Engine A", "Engine C"];

scenario("with a pill on, Find narrows the parts the pill lists", () => {
	const w = reachWorld();
	expect(w.browser.pillScope() === false && w.browser.findInPills() === false && w.browser.findEverywhere() === true, "with no pill on there is no choice to make: Find looks in every category, as before");
	w.add(deimosPill());
	w.press("p1");
	expect(same(w.lines(), PILL_LIST) && w.browser.pillScope() === true && w.browser.findInPills() === true, "with the pill on the choice is offered and starts on the pill");
	typeFind(w, "engine");
	expect(same(w.lines(), ["[From Engines 2]", "Engine A", "Engine C"]), "Find for engine lists the pill's two engines and nothing else (" + w.lines().join(" | ") + ")");
	expect(leafNames(w).indexOf("Engine B") < 0 && w.browser.findListed() === false, "the engine of another maker is not listed: the search stayed inside the pill");
	expect(w.hub.pills.isOn("p1") === true && w.browser.findText === "engine", "the pill is still on and the text is still in the field");
	typeFind(w, "a");
	expect(same(w.lines(), ["Hab A", "[From Cockpits 1]", "Cockpit A", "[From Engines 1]", "Engine A"]), "a text that fits parts on three tabs narrows each of them (" + w.lines().join(" | ") + ")");
	typeFind(w, "hab b");
	expect(w.browser.flat.length === 0 && w.browser.findMissText() === "No matches for \u201Chab b\u201D in Deimos", "a part the pill does not list is not found, and the list says where it looked (" + w.browser.findMissText() + ")");
	expect(w.browser.findPillHint() === "Find looked in what the pill lists \u00B7 ALL CATEGORIES above searches without it",
		"the line under it names the side of FIND IN that searches without the pill (" + w.browser.findPillHint() + ")");
	w.browser.onAct("findclear");
	expect(same(w.lines(), PILL_LIST), "with the text emptied the pill's list is back");
});

scenario("the FIND IN switch searches the categories without the pill, and back", () => {
	const w = reachWorld();
	w.add(deimosPill());
	w.press("p1");
	typeFind(w, "engine");
	w.reset();
	// With a pill on the switch has three sides: 0 the pill, 1 the category shown, 2 every category.
	w.browser.onAct("findscope", 2);
	expect(w.browser.findPill === false && w.browser.findInPills() === false && w.browser.findEverywhere() === true && w.browser.findListed() === true, "the ALL CATEGORIES side turns the every-category search on");
	expect(same(leafNames(w).sort(), ["Engine A", "Engine B", "Engine C"]) && w.browser.leaves.every((r) => String(r.id).indexOf("find:") === 0), "Find for engine now lists every engine, the other maker's included (" + w.lines().join(" | ") + ")");
	expect(w.hub.pills.isOn("p1") === true && w.browser.findText === "engine", "the pill stays on and the text stays: only where Find looks changed");
	expect(w.notes.indexOf("FIND scope=categories") >= 0 && w.notes.join("\n").indexOf("Deimos") < 0, "the log has the choice and no pill name (" + JSON.stringify(w.notes.filter((n) => n.indexOf("FIND scope") === 0)) + ")");
	w.browser.onAct("findscope", 0);
	expect(w.browser.findPill === true && same(w.lines(), ["[From Engines 2]", "Engine A", "Engine C"]), "the pill side narrows the pill's parts again (" + w.lines().join(" | ") + ")");
	// The side of the category shown: that category, without the pill.
	w.reset();
	w.browser.onAct("findscope", 1);
	typeFind(w, "hab");
	expect(w.browser.findPill === false && w.browser.findAll === false && same(w.lines(), ["Hab A", "Hab B", "Hab C"]) && w.reach().length === 0, "on the category's side Find lists the category's matches, pill or no pill, and no part of another tab (" + w.lines().join(" | ") + ")");
	expect(w.notes.indexOf("FIND scope=category") >= 0, "and the log names that side (" + JSON.stringify(w.notes.filter((n) => n.indexOf("FIND scope") === 0)) + ")");
	typeFind(w, "hab b");
	expect(same(w.lines(), ["Hab B"]), "so a part the pill does not list is found there (" + w.lines().join(" | ") + ")");
	// With no text the pill filters the list whichever side is chosen.
	w.browser.onAct("findclear");
	expect(w.browser.findPill === false && same(w.lines(), PILL_LIST), "with no text the list is the pill's on either side (" + w.lines().join(" | ") + ")");
	w.list.feeds = 0;
	w.tests = 0;
	w.browser.onAct("findscope", 0);
	w.browser.onAct("findscope", 1);
	expect(w.list.feeds === 0 && w.tests === 0 && same(w.lines(), PILL_LIST), "and a press between the pill and the category then builds and feeds nothing");
	// The choice is kept on another tab, where the same pill is on.
	w.browser.onAct("findscope", 2);
	expect(w.browser.findAll === true && w.browser.findPill === false, "ALL CATEGORIES sets Find to every category again");
	w.browser.onAct("cat", String(w.tile(["Engines"]).id));
	typeFind(w, "cockpit");
	expect(w.browser.findPill === false && same(leafNames(w).sort(), ["Cockpit A", "Cockpit B"]), "the choice is kept on the next tab (" + w.lines().join(" | ") + ")");
	// Clear all turns the pill off: the choice is gone and Find is every category, as before.
	w.browser.onAct("clear");
	expect(w.browser.pillScope() === false && w.browser.findEverywhere() === true, "with the pill off the pill's side is gone");
	// With no pill on the switch has the two categories sides: 0 the category shown, 1 every category.
	expect(same(w.browser.scopeLabels(16), ["ENGINES", "ALL CATEGORIES"]), "the switch then reads the category and ALL CATEGORIES (" + JSON.stringify(w.browser.scopeLabels(16)) + ")");
	w.reset();
	w.browser.onAct("findscope", 0);
	expect(w.browser.findAll === false && w.browser.findEverywhere() === false && w.notes.indexOf("FIND scope=category") >= 0, "its first side is then the category shown");
	w.browser.onAct("findscope", 1);
	expect(w.browser.findAll === true && w.browser.findEverywhere() === true && w.notes.indexOf("FIND scope=categories") >= 0, "and its second every category");
	// A press on the two-sided switch is no choice to leave the pills: a pill turned on after it starts Find inside the pill.
	const fresh = reachWorld();
	fresh.add(deimosPill());
	fresh.browser.onAct("findscope", 0);
	fresh.browser.onAct("findscope", 1);
	expect(fresh.browser.findPill === true && fresh.browser.findAll === true, "with no pill on, the switch's presses leave the pills' side as it was");
	fresh.press("p1");
	expect(fresh.browser.pillScope() === true && fresh.browser.findInPills() === true, "so the pill turned on next is where Find looks first");
	expect(String(w.Browser.proto.onAct).indexOf('"scope"') < 0, "the press on the category title is gone: the switch is the one control for it");
	const src = String(w.Browser.proto.pillScope) + String(w.Browser.proto.findInPills) + String(w.Browser.proto.pillsOut) + String(w.Browser.proto.scopeLabels) + String(w.Browser.proto.paintFindScope);
	expect(!/ENTER_FRAME|Timer|addEventListener|getTimer/.test(src), "the switch adds no timer, no listener and no per-frame work");
});

scenario("single-select pills: pressing a pill switches the view to it, and pressing it again shows all parts", () => {
	const w = reachWorld();
	w.add(deimosPill());
	w.add(favoritePill());
	w.press("p1");
	w.press("p2");
	expect(!w.hub.pills.isOn("p1") && w.hub.pills.isOn("p2"), "pressing Favorites selects it and deselects Deimos");
	typeFind(w, "cockpit");
	expect(w.browser.findPillHint() === "Find looked in what the pill lists \u00B7 ALL CATEGORIES above searches without it",
		"the line under Find speaks of the one pill (" + w.browser.findPillHint() + ")");
	expect(same(w.browser.scopeLabels(16), ["FAVORITES", "HABS", "ALL CATEGORIES"]), "the switch names the one pill (" + JSON.stringify(w.browser.scopeLabels(16)) + ")");
	w.press("p2");
	expect(!w.hub.pills.isOn("p1") && !w.hub.pills.isOn("p2") && w.hub.pills.onFor("Habs").length === 0, "pressing the pill that is on again deselects it");
	w.browser.findText = "";
	w.browser.findShown = "";
	w.browser.afterFilter();
	expect(same(w.lines(), ["Hab A", "Hab B", "Hab C"]), "with no pill on the tab lists all its parts (" + w.lines().join(" | ") + ")");
});

scenario("rules inside one pill still combine with AND or OR", () => {
	const w = reachWorld();
	w.add({ id: "both", name: "Deimos favorite", match: "all", rules: [{ field: "maker", op: "anyOf", values: ["Deimos"] }, { field: "tag", op: "anyOf", values: ["Favorite"] }] });
	w.add({ id: "either", name: "Deimos or favorite", match: "any", rules: [{ field: "maker", op: "anyOf", values: ["Deimos"] }, { field: "tag", op: "anyOf", values: ["Favorite"] }] });
	w.browser.onAct("cat", String(w.tile(["Engines"]).id));
	w.press("both");
	expect(same(w.lines(), ["Engine A"]), "match all: only the engine that is Deimos and a favorite (" + w.lines().join(" | ") + ")");
	w.press("either");
	expect(!w.hub.pills.isOn("both"), "match any: pressing it replaces the pill that was on");
	expect(w.lines().indexOf("Engine B") < 0 && w.lines().indexOf("Engine A") >= 0 && w.lines().indexOf("Engine C") >= 0, "and leaves out the engine that is neither");
});

scenario("a pick from the every-category results keeps them listed on a tab where a pill is on", () => {
	const w = reachWorld();
	// A pill for the Engines tab alone, left on there. On Habs no pill is on.
	w.add(Object.assign({}, deimosPill(), { id: "eng", tabs: ["Engines"] }));
	w.hub.pills.toggle("eng");
	expect(w.browser.pillScope() === false, "on Habs no pill is on, so Find has no choice to offer");
	typeFind(w, "engine");
	expect(same(leafNames(w).sort(), ["Engine A", "Engine B", "Engine C"]), "Find lists the three engines from every category");
	const hit = w.browser.leaves.find((r) => String(r.name) === "Engine B");
	w.browser.onAct("leaf", String(hit.id));
	expect(w.game.index === 1 && String(w.browser.tabName) === "Habs" && w.browser.pillScope() === false, "the pick opens Engines in the game and leaves the window on Habs, where that pill is off");
	expect(w.browser.findPill === false && same(leafNames(w).sort(), ["Engine A", "Engine B", "Engine C"]) && w.browser.findListed() === true, "the results stay listed there: Find stays on the categories (" + w.lines().join(" | ") + ")");
});

scenario("the Upgrade Ship list has no such choice: a pill and Find both narrow the upgrades", () => {
	const w = reachWorld();
	w.add(deimosPill());
	w.press("p1");
	w.browser.onAct("findscope", 1);
	const upgrades = [part(31, "Engine A"), part(33, "Engine C"), part(32, "Engine B"), part(51, "Engine D")];
	w.game.hide();
	w.game.tabs = [{ name: "ENGINES", parts: upgrades, stat: "$THRUST" }];
	w.game.index = 0;
	w.game.upgrade = true;
	w.game.show();
	expect(w.browser.pillScope() === false && w.browser.pillsOut() === false && w.browser.findEverywhere() === false, "above the upgrades the choice is not offered");
	typeFind(w, "c");
	expect(same(w.lines(), ["Engine C"]), "the pill and the text both narrow the upgrades, whatever the switch was left on (" + w.lines().join(" | ") + ")");
});

// ---- 15. pinned pills, the More list and the header's sub-panels ---------------------------

// Purpose: reachWorld with what section 15 needs from the hub: the real sub-panel ids
//    and setFolds, a pill profile "file" that records each save, and the folds map.
// Outputs: the world; w.files is every profile text saved, w.repaints counts invalidate.
function headerWorld() {
	const w = reachWorld();
	w.env.HorizonShipBuilder = Object.assign({}, w.env.HorizonShipBuilder, {
		FOLD_CATEGORIES: w.Hub.statics.FOLD_CATEGORIES, FOLD_SEARCH: w.Hub.statics.FOLD_SEARCH, FOLD_PILLS: w.Hub.statics.FOLD_PILLS, SUBPANELS: w.Hub.statics.SUBPANELS,
	});
	// The profile's writer uses an ActionScript operator this harness does not convert,
	// so Node's own writer stands in for it; the reader is the movie's.
	const json = w.env.HsbJson;
	w.env.HsbJson = new Proxy({}, { get: (target, name) => (name === "stringify" ? (value) => JSON.stringify(value) : json[name]) });
	w.files = [];
	w.saveOk = true;
	Object.assign(w.hub, {
		collapsed: {}, rememberLayout: true, browser: w.browser, setFolds: w.Hub.proto.setFolds,
		savePills: () => { if (!w.saveOk) return false; w.files.push(w.hub.pills.save()); return true; },
	});
	// Nothing is painted in this world, so the More button has no place to hang its list from.
	if (!w.browser.hits) w.browser.hits = [];
	w.repaints = 0;
	const invalidate = w.browser.invalidate;
	w.browser.invalidate = function () { w.repaints++; invalidate.call(this); };
	// Five pills of the player's own, none pinned, after the four shipped ones.
	for (const id of ["a", "b", "c", "d", "e"]) w.add({ id, name: "Pill " + id.toUpperCase(), inRow: false, rules: [{ field: "maker", op: "anyOf", values: ["Deimos"] }] });
	w.pinnedIds = (tab) => w.hub.pills.pinned(tab || "Habs").map((p) => String(p.id));
	return w;
}

scenario("the pills bar holds three pinned pills a tab, and the pins are saved with the pills", () => {
	const w = headerWorld();
	const m = w.hub.pills;
	expect(w.Model.statics.MAX_PINNED === 3, "three pills can be pinned (" + w.Model.statics.MAX_PINNED + ")");
	expect(w.pinnedIds().length === 0 && w.Model.statics.starters().every((p) => p.inRow === false), "the shipped pills start unpinned, as before");
	expect(m.setPin("a", "Habs", true) && m.setPin("b", "Habs", true) && m.setPin("c", "Habs", true) && same(w.pinnedIds(), ["a", "b", "c"]), "three pins are taken (" + w.pinnedIds().join(",") + ")");
	expect(m.setPin("d", "Habs", true) === false && m.byId("d").inRow === false && same(w.pinnedIds(), ["a", "b", "c"]), "a fourth is refused and changes nothing");
	expect(m.isPinned("b", "Habs") === true && m.isPinned("d", "Habs") === false, "isPinned tells them apart");
	expect(m.setPin("a", "Habs", true) === false && m.setPin("d", "Habs", false) === false && m.setPin("nope", "Habs", true) === false, "a pin already as asked, or of no pill, reports no change");
	expect(m.setPin("a", "Habs", false) === true && m.setPin("d", "Habs", true) === true && same(w.pinnedIds(), ["b", "c", "d"]), "with one taken off another can be pinned; the bar keeps the pills' own order (" + w.pinnedIds().join(",") + ")");
	// The pins are the pills' inRow flags, so the profile text holds them. (The loader
	// keeps a flag as it was written, HsbPillModel.clean; this harness cannot run the
	// loader, so tests/probe_logic_test.cpp holds that line.)
	const saved = JSON.parse(m.save());
	expect(same(saved.pills.filter((p) => p.inRow === true).map((p) => p.id), ["b", "c", "d"]) && saved.pills.filter((p) => p.inRow === false).length === saved.pills.length - 3, "the saved profile flags the three pinned pills and no other (" + saved.pills.filter((p) => p.inRow === true).map((p) => p.id).join(",") + ")");
	expect(saved.version === w.Model.statics.VERSION && same(Object.keys(saved).sort(), ["pills", "type", "version"]) && saved.pills.every((p) => same(Object.keys(p).sort(), ["columns", "id", "inRow", "match", "name", "rules", "tabs"])), "the file's version and keys are unchanged: no new key and no new file");
	// A pill of one tab is pinned there only.
	w.add({ id: "eng", name: "Engines only", tabs: ["Engines"], inRow: false, rules: [{ field: "maker", op: "anyOf", values: ["Deimos"] }] });
	expect(m.setPin("eng", "Engines", true) === false, "a pill of another tab cannot be pinned past the three of that tab");
	m.setPin("b", "Engines", false);
	expect(m.setPin("eng", "Engines", true) === true && same(w.pinnedIds("Engines"), ["c", "d", "eng"]) && same(w.pinnedIds("Habs"), ["c", "d"]), "pinned on its tab, it takes no place on another (" + w.pinnedIds("Engines").join(",") + " | " + w.pinnedIds("Habs").join(",") + ")");
});

scenario("a profile from before with more than three pills flagged shows the first three", () => {
	const w = headerWorld();
	const m = w.hub.pills;
	for (const id of ["a", "b", "c", "d", "e"]) m.byId(id).inRow = true;
	expect(same(w.pinnedIds(), ["a", "b", "c"]) && m.isPinned("d", "Habs") === false, "the first three are the pinned ones (" + w.pinnedIds().join(",") + ")");
	expect(m.setPin("d", "Habs", true) === false, "the bar is full, so a fourth is refused");
	expect(m.setPin("a", "Habs", false) === true && same(w.pinnedIds(), ["b", "c"]), "taking one off leaves two: no flagged pill slips into its place (" + w.pinnedIds().join(",") + ")");
	expect(m.byId("d").inRow === false && m.byId("e").inRow === false, "the flags past the three were dropped with that change");
});

scenario("the More list has every pill of the tab with its pin, and a pin press keeps it open", () => {
	const w = headerWorld();
	const m = w.hub.pills;
	for (const id of ["a", "b", "c"]) m.setPin(id, "Habs", true);
	w.press("d");
	const rows = w.browser.moreItems();
	const heads = rows.filter((r) => r.head === true).map((r) => String(r.label));
	expect(same(heads, ["PINNED TO THE BAR", "NOT PINNED"]), "the list has its two captions (" + JSON.stringify(heads) + ")");
	const at = (list, id) => list.find((r) => r.data === id);
	const headAt = rows.findIndex((r) => r.label === "NOT PINNED");
	expect(same(rows.slice(1, headAt).map((r) => r.data), ["a", "b", "c"]) && rows.slice(1, headAt).every((r) => r.pin === "on" && r.id === "pill"), "the three pinned pills come first, each with a filled pin");
	expect(same(rows.slice(headAt + 1).map((r) => r.data), ["s-afford", "s-onship", "s-reactor", "s-class", "d", "e"]) && rows.slice(headAt + 1).every((r) => r.pin === "full"), "then every other pill of the tab, the shipped ones included; with three pinned their pins are closed");
	expect(at(rows, "d").on === true && at(rows, "a").on === false && at(rows, "s-onship").dim === true && at(rows, "s-onship").note === "Not available", "a row says whether its pill is on, and a pill with no game data behind it is dim");
	// A pin press: the pill leaves the bar, the profile is saved once, the bar is drawn again.
	w.reset();
	w.repaints = 0;
	const after = w.browser.togglePin("c");
	expect(same(w.pinnedIds(), ["a", "b"]) && w.files.length === 1 && w.repaints === 1, "unpinning saves the profile once and asks for one repaint (" + w.files.length + ", " + w.repaints + ")");
	expect(at(after, "c").pin === "off" && at(after, "e").pin === "off" && at(after, "a").pin === "on" && after.findIndex((r) => r.data === "c") > after.findIndex((r) => r.label === "NOT PINNED"), "the rows handed back have the pill under NOT PINNED and the pins open again");
	expect(same(w.notes.filter((n) => n.indexOf("PILLS pinned") === 0), ["PILLS pinned=2 of 3"]) && w.notes.join("\n").indexOf("Pill ") < 0, "the log has the count and no pill name (" + JSON.stringify(w.notes.filter((n) => n.indexOf("PILLS pinned") === 0)) + ")");
	expect(JSON.parse(w.files[0]).pills.filter((p) => p.inRow === true).map((p) => p.id).join(",") === "a,b", "and the saved profile has the two pins");
	w.browser.togglePin("d");
	expect(same(w.pinnedIds(), ["a", "b", "d"]) && w.files.length === 2, "a pin press on an open pin pins it (" + w.pinnedIds().join(",") + ")");
	const full = w.browser.togglePin("e");
	expect(same(w.pinnedIds(), ["a", "b", "d"]) && w.files.length === 2 && at(full, "e").pin === "full", "with three pinned a fourth press changes and saves nothing");
	// A profile that cannot be written now keeps no pin in memory either.
	w.saveOk = false;
	w.browser.togglePin("d");
	expect(same(w.pinnedIds(), ["a", "b", "d"]) && w.files.length === 2, "a pin the profile cannot save is put back");
	w.saveOk = true;
	// The list as the More button opens it.
	w.menus.length = 0;
	w.browser.onAct("more");
	const menu = w.menus[0];
	expect(menu !== undefined && menu.title === "PILLS" && same(menu.items.map((r) => r.data), w.browser.moreItems().map((r) => r.data)) && typeof menu.pinFn === "function", "More opens the PILLS list with the pin handler set");
	const handed = menu.pinFn("d");
	expect(same(w.pinnedIds(), ["a", "b"]) && Array.isArray(handed) && at(handed, "d").pin === "off", "the list's pin press goes through the same handler and gets the new rows");
	expect(m.isOn("d") === true, "a pin press does not turn the pill on or off");
	menu.pick("d", "pill");
	expect(m.isOn("d") === false && w.files.length === 3, "a press on the row turns the pill off, as before, and saves nothing more");
	const src = String(w.Browser.proto.moreItems) + String(w.Browser.proto.togglePin) + String(w.Browser.proto.openMore) + String(w.Model.proto.setPin) + String(w.Model.proto.pinned);
	expect(!/ENTER_FRAME|Timer|addEventListener|getTimer/.test(src), "pins add no timer, no listener and no per-frame work");
});

scenario("each header sub-panel folds on its own, all three at once, and the choice is saved", () => {
	const w = headerWorld();
	const ids = w.Hub.statics.SUBPANELS;
	expect(same(ids, ["BrowserCategories", "BrowserSearch", "BrowserPills"]), "the sub-panels are Categories, Search and Pills, in that order (" + ids.join(",") + ")");
	const panelSets = () => w.settings.filter((s) => s.section === "Panels").map((s) => s.key + "=" + s.value);
	w.reset();
	w.settings.length = 0;
	w.saves = 0;
	w.repaints = 0;
	w.browser.onAct("fold", "BrowserCategories");
	expect(w.hub.collapsed.BrowserCategories === true && w.browser.subFolded("BrowserCategories") === true && w.browser.subFolded("BrowserSearch") === false, "a press on the Categories caption folds Categories alone");
	expect(same(panelSets(), ["BrowserCategories=0"]) && w.saves === 1 && w.repaints === 1, "one setting is written, the file is saved once and one repaint is asked for (" + JSON.stringify(panelSets()) + ", " + w.saves + ", " + w.repaints + ")");
	expect(w.notes.indexOf("FOLD BrowserCategories=1") >= 0, "the log has the fold");
	w.browser.onAct("fold", "BrowserCategories");
	expect(w.hub.collapsed.BrowserCategories === undefined && same(panelSets(), ["BrowserCategories=0", "BrowserCategories=1"]) && w.saves === 2, "a press on its chip opens it again and saves that");
	// Any combination.
	w.browser.onAct("fold", "BrowserPills");
	w.browser.onAct("fold", "BrowserSearch");
	expect(w.browser.subFolded("BrowserPills") && w.browser.subFolded("BrowserSearch") && !w.browser.subFolded("BrowserCategories"), "Search and Pills fold while Categories stays open");
	// COLLAPSE ALL writes only what changes, in one save.
	w.settings.length = 0;
	w.saves = 0;
	w.repaints = 0;
	w.browser.onAct("foldall", true);
	expect(ids.every((id) => w.browser.subFolded(id)) && same(panelSets(), ["BrowserCategories=0"]) && w.saves === 1 && w.repaints === 1, "COLLAPSE ALL folds the one still open: one setting, one save, one repaint (" + JSON.stringify(panelSets()) + ")");
	w.browser.onAct("foldall", true);
	expect(w.saves === 1 && w.repaints === 1 && panelSets().length === 1, "pressed again it changes nothing, so it writes nothing and draws nothing");
	w.settings.length = 0;
	w.saves = 0;
	w.browser.onAct("foldall", false);
	expect(ids.every((id) => !w.browser.subFolded(id)) && same(panelSets(), ["BrowserCategories=1", "BrowserSearch=1", "BrowserPills=1"]) && w.saves === 1, "EXPAND ALL opens all three with one save (" + JSON.stringify(panelSets()) + ")");
	// Only the sub-panels: a window's id is not a sub-panel.
	w.hub.setFolds(["Power", "Browser"], true);
	expect(w.hub.collapsed.Power === undefined && w.hub.collapsed.Browser === undefined && w.saves === 1, "setFolds takes sub-panel ids only");
	// With Remember my layout off the folds work and nothing is written.
	w.hub.rememberLayout = false;
	w.settings.length = 0;
	w.saves = 0;
	w.browser.onAct("fold", "BrowserPills");
	expect(w.browser.subFolded("BrowserPills") && w.settings.length === 0 && w.saves === 0, "with Remember my layout off a fold is not written to the file");
	w.hub.rememberLayout = true;
	const src = String(w.Hub.proto.setFolds) + String(w.Browser.proto.foldSubs) + String(w.Browser.proto.subFolded);
	expect(!/ENTER_FRAME|Timer|addEventListener|getTimer|callDll/.test(src), "a fold adds no timer, no listener, no per-frame work and no call to the plugin beyond the settings save");
});

scenario("Find opens a folded Search, and folding Search ends typing", () => {
	const w = headerWorld();
	w.browser.onAct("fold", "BrowserSearch");
	expect(w.browser.subFolded("BrowserSearch") === true && w.browser.findOn === false, "Search is folded");
	w.browser.onAct("find");
	expect(w.browser.subFolded("BrowserSearch") === false && w.browser.findOn === true, "the Find key (or the SEARCH chip's field) opens Search and starts typing");
	w.browser.onChar("h".charCodeAt(0));
	w.browser.applyFind();
	w.browser.onAct("fold", "BrowserSearch");
	expect(w.browser.subFolded("BrowserSearch") === true && w.browser.findOn === false && w.browser.findText === "h", "folding Search ends typing and keeps the text (the SEARCH chip then says ON)");
	w.browser.onAct("foldall", true);
	w.browser.onAct("find");
	w.browser.onAct("foldall", true);
	expect(w.browser.findOn === false && w.browser.subFolded("BrowserSearch") === true, "COLLAPSE ALL ends typing too");
});

console.log("");
// ---- the pill editor's "Matches N parts" count -------------------------------------------

scenario("the pill editor's Matches count includes the parts of other tabs an ALL TABS pill brings here", () => {
	// Robert's case: on Grav Drives, "PDY with Habs" (MATCH ANY: Tag PDY or Category Habs,
	// ALL TABS) said "Matches 0 parts" beside "Adds 145 from other tabs", though turning the
	// pill on lists those parts.
	const tabs = [
		{ name: "Grav Drives", parts: [part(11, "Grav Drive A"), part(12, "Grav Drive B")] },
		{ name: "Habs", parts: [part(21, "Hab A"), part(22, "Hab B"), part(23, "Hab C")] },
		{ name: "Engines", parts: [part(31, "Engine A"), part(32, "Engine B")] },
	];
	const makers = {
		11: "Nova Galactic\tGrav Drive\t\t", 12: "Nova Galactic\tGrav Drive\t\t",
		21: "Deimos\tHab\t\t", 22: "Deimos\tHab\tPDY\t", 23: "Nova Galactic\tHab\t\t",
		31: "Deimos\tEngine\tPDY\t", 32: "Slayton Aerospace\tEngine\t\t",
	};
	const w = makeWorld({ tabs, start: 0, store: true, makers, shipped: {} });
	const Json = harness.loadClass(path.join(asDir, "HsbJson.as"), w.env);
	const Model = harness.loadClass(path.join(asDir, "HsbPillModel.as"), w.env);
	Object.assign(w.env, { HsbJson: Json.statics, HsbPillModel: Model.statics, HsbBrowser: w.Browser.statics });
	const pills = Model.create();
	pills.__super = function () {};
	pills.HsbPillModel();
	w.hub.pills = pills;
	w.game.show();
	for (const name of ["Habs", "Engines", "Grav Drives"]) w.browser.onAct("cat", String(w.tile([name]).id));
	const pdy = { id: "p1", name: "PDY with Habs", match: "any", inRow: true, columns: null, tabs: ["*"],
		rules: [{ field: "tag", op: "anyOf", values: ["PDY"] }, { field: "category", op: "anyOf", values: ["Habs"] }] };
	// Other tabs: Hab A, B, C (Habs) and Engine A (PDY) = 4; none on Grav Drives.
	expect(w.browser.countMatches(pdy) === 4, "MATCH ANY, ALL TABS: the count is the four parts of the other tabs (" + w.browser.countMatches(pdy) + ")");
	expect(w.browser.countReach(pdy, "") === 4, "the same four the line beside APPLIES TO says it adds");
	expect(w.browser.countShown(pdy, "") === 4, "and with no other filter the list shows those four (" + w.browser.countShown(pdy, "") + ")");
	pills.pills.push(pdy);
	w.browser.onAct("pill", "p1");
	const listed = w.browser.leaves.filter((r) => String(r.id).indexOf("find:p") === 0).length;
	expect(listed === 4, "turning the pill on lists those four parts (" + listed + ")");
	const hereOnly = Object.assign({}, pdy, { tabs: ["GravDrives"] });
	expect(w.browser.countMatches(hereOnly) === 0, "the same pill for this tab alone brings nothing from other tabs (" + w.browser.countMatches(hereOnly) + ")");
});

scenario("a new pill with no rules yet matches 0 parts", () => {
	const w = reachWorld();
	const empty = { id: "", name: "", match: "all", inRow: true, columns: null, tabs: ["Habs"], rules: [] };
	expect(w.browser.countMatches(empty) === 0, "no rules: Matches 0 parts, not every part of the tab (" + w.browser.countMatches(empty) + ")");
	expect(w.browser.countShown(empty, "") === 0, "and 0 with the other filters (" + w.browser.countShown(empty, "") + ")");
	const allTabs = Object.assign({}, empty, { tabs: ["*"] });
	expect(w.browser.countMatches(allTabs) === 0 && w.browser.countShown(allTabs, "") === 0, "also for a new pill set to ALL TABS");
	const one = { id: "", name: "", match: "all", inRow: true, columns: null, tabs: ["Habs"], rules: [{ field: "maker", op: "anyOf", values: ["Deimos"] }] };
	expect(w.browser.countMatches(one) === 1, "once a rule is added the count is back (" + w.browser.countMatches(one) + ")");
});

scenario("the PART MENU setting changes what the next press on a part does, without reopening the builder", () => {
	const w = menuWorld(true);
	const P = w.Hub.proto;
	// Settings, LIST, PART MENU off (the flip sets h.partMenu at once; OK saves it).
	w.hub.partMenu = false;
	w.reset();
	w.browser.onAct("leaf", "22");
	w.frame();
	expect(same(w.game.placed, [22]) && w.menus.length === 0, "off: a press places the part at once, as the game does (placed " + JSON.stringify(w.game.placed) + ")");
	w.hub.partMenu = true;
	w.reset();
	w.browser.onAct("leaf", "21");
	w.frame();
	expect(w.game.placed.length === 0 && w.menus.length === 1 && same(w.labels(), ["Place part", "Assign\u2026", "Reset part"]), "on again: the next press opens the part menu");
	const fresh = w.Hub.create();
	expect(fresh.partMenu === true, "the part menu is on by default");
	P.applyKey.call(fresh, "partmenu", "0");
	expect(fresh.partMenu === false, "Layout/PartMenu=0 in the player file turns it off");
});

// ---- category-specific sort options ------------------------------------------------------

function sortPart(id, name, stat) { return { id, name, stat: stat || 0 }; }
function sortWorld() {
	const tabs = [
		{ name: "Reactors", stat: "Power Generated", parts: [sortPart(1, "R Alpha", 20), sortPart(2, "R Beta", 40), sortPart(3, "R Gamma", 30), sortPart(4, "R Delta", 10)] },
		{ name: "Reactors (Supplemental)", stat: "Power Generated", parts: [sortPart(11, "S One", 7), sortPart(12, "S Two", 3), sortPart(13, "S Three", 5)] },
		{ name: "Habs", stat: "$VALUE", parts: [sortPart(21, "Hab A", 5), sortPart(22, "Hab B", 9), sortPart(23, "Hab C", 7)] },
		{ name: "Engines", stat: "Engine Thrust", parts: [sortPart(31, "E One", 100), sortPart(32, "E Two", 300), sortPart(33, "E Three", 200)] },
	];
	const w = makeWorld({ tabs, start: 0 });
	w.game.show();
	w.browser.anchorBelow = () => {};
	w.preview = (id, name, stats, skills, cls) => {
		w.browser.selectPart(String(id));
		const info = { bShowWidget: true, sModuleName: name, aStats: (cls ? [{ text: "$CLASS", fValue: cls.charCodeAt(0) }] : []).concat(stats.map((x) => ({ text: x[0], fValue: x[1] }))), aRequiredAttributes: (skills || []).map((x) => ({ sName: x[0], uRank: x[1], bHasSkill: true })) };
		w.hub.dModule = info;
		w.browser.learn(info);
	};
	w.order = () => w.browser.shownRows.map((r) => String(r.name)).join(", ");
	w.menu = () => { w.browser.openSort(); return w.menus[w.menus.length - 1].items.map((i) => String(i.data)); };
	w.go = (name) => { const t = w.browser.gridTiles().find((x) => String(x.name) === name); w.browser.onAct("cat", String(t.id)); };
	return w;
}

scenario("Reactors: the SORT menu offers Power Generated, Class, Crew Capacity and Required Skill once the parts carry them", () => {
	const w = sortWorld();
	const b = w.browser;
	expect(b.sortFamily() === "reactor", "the Reactors tab is the reactor family (" + b.sortFamily() + ")");
	const before = w.menu();
	expect(before.indexOf("powergenerated") >= 0 && before.indexOf("crewcapacity") < 0 && before.indexOf("reqskill") < 0,
		"before any preview, Power Generated (the tab stat) is offered, and card-only stats are not (" + before.join(",") + ")");
	w.preview(1, "R Alpha", [["POWER GENERATED", 20], ["CREW CAPACITY", 2]], [["Piloting", 4]], "B");
	w.preview(2, "R Beta", [["POWER GENERATED", 40], ["CREW CAPACITY", 6]], [["Starship Design", 1]], "A");
	w.preview(3, "R Gamma", [["POWER GENERATED", 30], ["CREW CAPACITY", 2]], [["Piloting", 2]], "C");
	const ids = w.menu();
	expect(["powergenerated", "class", "crewcapacity", "reqskill"].every((id) => ids.indexOf(id) >= 0), "after previews the menu offers all four reactor sorts (" + ids.join(",") + ")");
	expect(ids[0] === "" && ids.filter((x, i) => ids.indexOf(x) !== i).length === 0, "Game order stays first and no sort is listed twice (" + ids.join(",") + ")");
	const labels = w.menus[w.menus.length - 1].items.map((i) => String(i.label));
	expect(["Power Generated", "Class", "Crew Capacity", "Required Skill"].every((l) => labels.indexOf(l) >= 0), "with their labels (" + labels.join(", ") + ")");
	const base = ["", "mass", "value", "tag", "name"];
	expect(base.every((id) => ids.indexOf(id) >= 0), "the base sort options are unchanged (" + ids.join(",") + ")");
});

scenario("Reactors: sorting by Power Generated, Class, Crew Capacity and Required Skill with rank", () => {
	const w = sortWorld();
	const b = w.browser;
	w.preview(1, "R Alpha", [["POWER GENERATED", 20], ["CREW CAPACITY", 2]], [["Piloting", 4]], "B");
	w.preview(2, "R Beta", [["POWER GENERATED", 40], ["CREW CAPACITY", 6]], [["Starship Design", 1]], "A");
	w.preview(3, "R Gamma", [["POWER GENERATED", 30], ["CREW CAPACITY", 2]], [["Piloting", 2]], "C");
	b.setSort("powergenerated", false);
	expect(w.order() === "R Delta, R Alpha, R Gamma, R Beta", "Power Generated, low to high (" + w.order() + ")");
	b.setSort("powergenerated", true);
	expect(w.order() === "R Beta, R Gamma, R Alpha, R Delta", "Power Generated, high to low (" + w.order() + ")");
	b.setSort("class", false);
	expect(w.order() === "R Beta, R Alpha, R Gamma, R Delta", "Class A, B, C, and the part with no class last (" + w.order() + ")");
	b.setSort("crewcapacity", true);
	expect(w.order() === "R Beta, R Alpha, R Gamma, R Delta", "Crew Capacity, high to low; equal values keep game order; no value last (" + w.order() + ")");
	b.setSort("crewcapacity", false);
	expect(w.order() === "R Alpha, R Gamma, R Beta, R Delta", "Crew Capacity, low to high, no value still last (" + w.order() + ")");
	b.setSort("reqskill", false);
	expect(w.order() === "R Gamma, R Alpha, R Beta, R Delta", "Required Skill by skill name, then rank: Piloting 2, Piloting 4, Starship Design 1, none last (" + w.order() + ")");
	b.setSort("reqskill", true);
	expect(w.order() === "R Beta, R Alpha, R Gamma, R Delta", "Required Skill reversed, none still last (" + w.order() + ")");
	expect(w.settings.some((x) => x.section === "Columns" && x.key === "ReactorsSort" && x.value === "reqskill-"), "the category sort is saved for the tab like any other sort (" + JSON.stringify(w.settings) + ")");
	b.openSort();
	const on = w.menus[w.menus.length - 1].items.filter((i) => i.on).map((i) => String(i.data));
	expect(same(on, ["reqskill"]), "the menu marks Required Skill as the sort in use (" + on.join(",") + ")");
});

scenario("Supplemental and variant categories get their base category sorts, by name or by stat", () => {
	const w = sortWorld();
	const b = w.browser;
	w.go("Reactors (Supplemental)");
	expect(b.tabName === "Reactors (Supplemental)" && b.sortFamily() === "reactor", "Reactors (Supplemental) is the reactor family (" + b.sortFamily() + ")");
	w.preview(11, "S One", [["CREW CAPACITY", 3]], [["Piloting", 1]], "A");
	w.preview(12, "S Two", [["CREW CAPACITY", 1]], [], "C");
	const ids = w.menu();
	expect(["powergenerated", "class", "crewcapacity", "reqskill"].every((id) => ids.indexOf(id) >= 0), "and offers the reactor sorts (" + ids.join(",") + ")");
	b.setSort("crewcapacity", false);
	expect(w.order() === "S Two, S One, S Three", "Crew Capacity sorts the supplemental reactors (" + w.order() + ")");
	b.tabName = "Habs (Shells)";
	expect(b.sortFamily() === "hab", "Habs (Shells) is the hab family");
	b.tabName = "Fuel Tanks (Booster)";
	expect(b.sortFamily() === "fuel", "Fuel Tanks (Booster) is the fuel family");
	b.tabName = "cockpits (supplemental)";
	expect(b.sortFamily() === "cockpit", "matching ignores case");
	b.tabName = "Reaktory";
	b.statId = "hull";
	b.statLabels = {};
	for (const r of b.rows) r.stats = null;
	expect(b.sortFamily() === "", "a translated name with no family stat is not guessed (" + b.sortFamily() + ")");
	b.statId = "powergenerated";
	expect(b.sortFamily() === "reactor", "a translated name is matched by its headline stat, Power Generated");
	b.tabName = "Mod Reactors Plus";
	expect(b.sortFamily() === "reactor", "a name with the family word anywhere matches");
});

scenario("Other main categories offer their own stat sorts, only when backed by data", () => {
	const w = sortWorld();
	const b = w.browser;
	w.go("Engines");
	expect(b.sortFamily() === "engine", "Engines is the engine family");
	let ids = b.categorySorts().map((x) => String(x[0]));
	expect(same(ids, ["enginethrust"]), "before previews only Engine Thrust, the tab stat (" + ids.join(",") + ")");
	w.preview(31, "E One", [["MANEUVERING THRUST", 50], ["MAX POWER", 2]], [], "A");
	w.preview(32, "E Two", [["MANEUVERING THRUST", 30], ["MAX POWER", 3]], [["Piloting", 3]], "B");
	ids = b.categorySorts().map((x) => String(x[0]));
	expect(same(ids, ["enginethrust", "maneuveringthrust", "maxpower", "class", "reqskill"]), "after previews Engine Thrust, Maneuvering Thrust, Max Power, Class, Required Skill (" + ids.join(",") + ")");
	b.setSort("maneuveringthrust", true);
	expect(w.order() === "E One, E Two, E Three", "Maneuvering Thrust high to low, the part without it last (" + w.order() + ")");
	const cases = [
		["Grav Drives", "grav", ["gravjumpthrust", "class", "maxpower", "reqskill"], [["GRAV JUMP THRUST", 20], ["MAX POWER", 3]]],
		["Shields", "shield", ["shieldmaxhealth", "shieldregen", "maxpower", "class", "reqskill"], [["SHIELD MAX HEALTH", 500], ["SHIELD REGEN", 5], ["MAX POWER", 3]]],
		["Cargo", "cargo", ["cargo", "shieldedcargo"], [["CARGO", 300], ["SHIELDED CARGO", 40]]],
		["Weapons", "weapon", ["dps", "hulldamage", "shielddamage", "range", "maxpower", "class", "reqskill"], [["DPS", 30], ["HULL DAMAGE", 20], ["SHIELD DAMAGE", 10], ["RANGE", 4], ["MAX POWER", 2]]],
		["Fuel Tanks (Booster)", "fuel", ["fuel"], [["FUEL", 200]]],
		["Cockpits (Supplemental)", "cockpit", ["crewstations", "cargo"], [["CREW STATIONS", 2], ["CARGO", 150]]],
		["Habs (Shells)", "hab", ["crewstations", "hull"], [["CREW STATIONS", 3], ["HULL", 50]]],
	];
	for (const [name, fam, want, stats] of cases) {
		b.tabName = name;
		b.statId = "zz";
		b.statLabels = {};
		for (const r of b.rows) { r.stats = {}; for (const [label, v] of stats) r.stats[label.toLowerCase().replace(/[^a-z0-9]/g, "")] = v; r.cls = "B"; }
		if (b.seen == null) b.seen = {};
		for (const r of b.rows) b.seen[String(r.id)] = Object.assign({}, b.seen[String(r.id)], { info: { aRequiredAttributes: [{ sName: "Piloting", uRank: 1 }] } });
		const got = b.categorySorts().map((x) => String(x[0]));
		expect(b.sortFamily() === fam && same(got, want), name + ": family " + b.sortFamily() + ", sorts " + got.join(","));
	}
});

scenario("A category sort that the open category does not offer falls back to Game order", () => {
	const w = sortWorld();
	const b = w.browser;
	w.preview(1, "R Alpha", [["CREW CAPACITY", 2]], [], "B");
	w.preview(2, "R Beta", [["CREW CAPACITY", 6]], [], "A");
	b.setSort("crewcapacity", true);
	expect(String(b.sortCol) === "crewcapacity", "Reactors sorted by Crew Capacity");
	w.go("Habs");
	expect(String(b.sortCol) === "" && String(b.activeSort()) === "", "Habs has its own sort, Game order (" + b.sortCol + ")");
	b.sortCol = "crewcapacity";
	b.sortDesc = true;
	expect(String(b.activeSort()) === "", "a Crew Capacity sort saved on Habs is not in use");
	expect(w.order() === "Hab A, Hab B, Hab C", "and the list stays in game order (" + w.order() + ")");
	expect(w.menu().indexOf("crewcapacity") < 0, "Habs does not offer Crew Capacity");
	w.go("Reactors");
	expect(String(b.sortCol) === "crewcapacity" && String(b.activeSort()) === "crewcapacity" && b.sortDesc === true, "back on Reactors the saved Crew Capacity sort is in use again (" + b.sortCol + ")");
});

scenario("Category sort labels are in all 10 languages", () => {
	const w = sortWorld();
	const B = w.Browser.statics;
	const langs = ["en", "de", "fr", "it", "es", "es-mx", "ja", "pl", "pt-br", "zh-cn"];
	const keys = Object.keys(B.SORT_WORDS.en);
	expect(keys.length === 20, "20 category sort labels (" + keys.length + ")");
	for (const lang of langs) {
		const tbl = B.SORT_WORDS[lang];
		expect(tbl !== undefined && keys.every((k) => typeof tbl[k] === "string" && tbl[k].length > 0), lang + ": has all " + keys.length + " sort labels");
		if (lang !== "en") expect(keys.filter((k) => tbl[k] !== B.SORT_WORDS.en[k]).length >= keys.length - 2, lang + ": translates the labels");
	}
	expect(B.sortPhrase("xx", "reqskill") === "Required Skill" && B.sortPhrase("jp", "class") === B.SORT_WORDS.ja["class"], "an unknown language falls back to English, and jp is Japanese");
});

// ---- PART MENU off click-to-place settle frame --------------------------------------------

scenario("PART MENU off: clicking an unselected part previews first and places on the next settle frame", () => {
	const w = menuWorld(false);
	w.hub.stage = {};
	w.reset();
	// List currently stands on index 0 (form id 21); click unselected part 22.
	w.browser.onAct("leaf", "22");
	expect(w.list.sel === 1 && same(w.game.previews, [22]), "the click immediately selects and previews part 22 (sel " + w.list.sel + ", previews " + JSON.stringify(w.game.previews) + ")");
	expect(w.game.placed.length === 0 && w.hub.capturing(), "placement waits one settle frame so the game processes the preview first (placed " + JSON.stringify(w.game.placed) + ")");
	w.frame();
	expect(same(w.game.placed, [22]) && w.menus.length === 0, "the next settle frame places part 22 with no part menu opened (placed " + JSON.stringify(w.game.placed) + ")");

	// Clicking an already-selected part (e.g. after hover preview) places immediately.
	w.reset();
	w.browser.onAct("leaf", "22");
	expect(same(w.game.placed, [22]) && w.menus.length === 0, "an already-selected part places at once (placed " + JSON.stringify(w.game.placed) + ")");
});

scenario("clicking a part in an open group leaves the list where it was scrolled", () => {
	const parts = [];
	const makers = {};
	for (let i = 1; i <= 24; i++) {
		parts.push(part(100 + i, "Hab " + String(i).padStart(2, "0")));
		makers[100 + i] = (i <= 12 ? "Deimos" : "Nova Galactic") + "\tHab\t\t";
	}
	const w = makeWorld({ tabs: [{ name: "Habs", parts }], start: 0, makers, answerAll: true });
	w.hub.groupMode = "maker";
	w.hub.partMenu = true;
	const heard = [];
	w.list.addEventListener = (type, fn) => { heard.push(fn); };
	Object.defineProperty(w.list, "selectedIndex", {
		get() { return this.sel; },
		set(v) {
			this.sel = v;
			w.palette.onListSelectionChanged();
			for (const fn of heard) fn({});
		},
	});
	w.game.show();
	w.browser.listH = 400;
	w.browser.pitch = 37;
	for (const row of w.browser.flat.filter((f) => f.type !== "leaf" && f.open !== true)) w.browser.onAct("group", String(row.key));
	w.browser.listH = 400;
	w.browser.scroll = 6;
	const leaf = w.browser.flat.find((f, i) => f.type === "leaf" && i >= 8);
	const at = w.browser.flat.indexOf(leaf);
	w.browser.onAct("leaf", String(leaf.row.id));
	expect(String(w.browser.selId) === String(leaf.row.id), "the click selects the part in the open group (selected " + w.browser.selId + ")");
	expect(w.browser.scroll === 6, "the open group stays where it was scrolled (scroll " + w.browser.scroll + ", row " + at + ")");
	expect(w.game.placed.length === 0, "the part menu is on, so the click places nothing");

	// The game sending the same tab again must not jump the list back to the top.
	const data = w.game.payload();
	data.iStartingIndex = w.list.entries.findIndex((e) => String(e.uFormID) === String(leaf.row.id));
	w.browser.listH = 400;
	w.browser.onParts(data);
	expect(w.browser.scroll === 6 && String(w.browser.selId) === String(leaf.row.id), "the same tab sent again keeps the scroll and the picked part (scroll " + w.browser.scroll + ", selected " + w.browser.selId + ")");

	// Before the list height is known, ensureVisible must not yank the row to the top.
	w.browser.listH = 0;
	w.browser.scroll = 6;
	w.browser.ensureVisible(String(leaf.row.id));
	expect(w.browser.scroll === 6, "with no list height yet the scroll stays put (scroll " + w.browser.scroll + ")");

	// A row above the view still scrolls the least that brings it in, once the height is known.
	w.browser.listH = 400;
	w.browser.scroll = 6;
	const above = w.browser.flat.find((f, i) => f.type === "leaf" && i < 6);
	w.browser.ensureVisible(String(above.row.id));
	expect(w.browser.scroll === w.browser.flat.indexOf(above), "a row above the view scrolls only far enough to show it (scroll " + w.browser.scroll + ")");
});

scenario("expanding a type bucket and clicking a part leaves that bucket where it was scrolled", () => {
	// Game order is this insertion order. Type buckets sort A to Z, so a refill puts
	// the game list back in a different order from the grouped feed.
	const types = ["Weapon", "Shield", "Hab", "Engine", "Cargo", "Ballistic", "Reactor", "Structural"];
	const parts = [];
	const makers = {};
	let id = 200;
	for (const t of types) {
		for (let n = 1; n <= 6; n++) {
			parts.push(part(id, t + " Part " + n));
			makers[id] = "Deimos\t" + t + "\t\t";
			id++;
		}
	}
	const w = makeWorld({ tabs: [{ name: "Weapons", parts }], start: 0, makers, answerAll: true });
	w.hub.groupMode = "both";
	w.hub.partMenu = true;
	const heard = [];
	w.list.addEventListener = (type, fn) => { heard.push(fn); };
	const fire = () => { for (const fn of heard) fn({}); };
	Object.defineProperty(w.list, "selectedIndex", {
		get() { return this.sel; },
		set(v) { this.sel = v; w.palette.onListSelectionChanged(); fire(); },
	});
	const fill = w.list.fill.bind(w.list);
	w.list.fill = function (entries) { fill(entries); fire(); };
	const init = w.list.InitializeEntries.bind(w.list);
	w.list.InitializeEntries = function (entries) { init(entries); fire(); };
	w.game.show();
	w.browser.listH = 220;
	w.browser.pitch = 37;
	const shield = w.browser.flat.find((f) => f.type === "group" && f.label === "Shield");
	w.browser.onAct("group", String(shield.key));
	w.browser.listH = 220;
	const bucket = () => w.browser.flat.findIndex((f) => f.type === "group" && f.label === "Shield");
	w.browser.scroll = Math.max(0, bucket() - 2);
	const kept = w.browser.scroll;
	const leaf = w.browser.flat.find((f) => f.type === "leaf" && String(f.row.name) === "Shield Part 3");
	w.browser.onAct("leaf", String(leaf.row.id));
	expect(w.browser.scroll === kept && String(w.browser.selId) === String(leaf.row.id), "the click leaves the Shield bucket where it was scrolled (scroll " + w.browser.scroll + ")");
	// The game refills its list, puts the selection back on the first entry, and
	// sends the same tab again. That rewrite must not scroll the first type bucket
	// to the top.
	const data = w.game.payload();
	w.list.fill(data.aPartList);
	w.browser.listH = 220;
	w.browser.syncList();
	expect(w.browser.scroll === kept && String(w.browser.selId) === String(leaf.row.id), "a list rewrite keeps the picked part and the scroll (scroll " + w.browser.scroll + ", selected " + w.browser.selId + ")");
	w.browser.onParts(data);
	expect(w.browser.scroll === kept && String(w.browser.selId) === String(leaf.row.id) && bucket() === kept + 2, "the same tab sent again leaves the Shield bucket where it was (scroll " + w.browser.scroll + ", bucket " + bucket() + ")");
	// Expanding another bucket does not move the scroll either.
	const engine = w.browser.flat.find((f) => f.type === "group" && f.label === "Engine");
	w.browser.onAct("group", String(engine.key));
	expect(w.browser.scroll === kept, "expanding a type bucket does not move the scroll (scroll " + w.browser.scroll + ")");
	// A real move of the game's selection still follows, and only scrolls when that row is off screen.
	w.browser.scroll = kept;
	const first = w.browser.flat.find((f) => f.type === "leaf");
	w.list.sel = w.list.entries.findIndex((e) => String(e.uFormID) === String(first.row.id));
	w.browser.syncList();
	const firstAt = w.browser.flat.findIndex((f) => f.type === "leaf" && String(f.row.id) === String(first.row.id));
	expect(String(w.browser.selId) === String(first.row.id) && firstAt >= w.browser.scroll, "an arrow move of the game list still brings that row into view (scroll " + w.browser.scroll + ", row " + firstAt + ")");
});

scenario("a From Habs row cannot open Habs when that tab is not on the ring", () => {
	const habs = [];
	for (let i = 0; i < 4; i++) habs.push(part(701 + i, "Base Hab " + (i + 1)));
	const stroud = [];
	for (let i = 0; i < 8; i++) stroud.push(part(801 + i, "Stroud Hab " + (i + 1)));
	const tabs = [
		{ name: "Habs", parts: habs },
		{ name: "Habs (Stroud-Eklund)", parts: stroud },
		{ name: "Weapons", parts: [part(1, "Gun")] },
	];
	const makers = {};
	for (const p of habs.concat(stroud)) makers[p.id] = "Stroud-Eklund\tHab\t\t";
	const w = makeWorld({ tabs, start: 0, store: true, makers, shipped: {} });
	const Json = harness.loadClass(path.join(asDir, "HsbJson.as"), w.env);
	const Model = harness.loadClass(path.join(asDir, "HsbPillModel.as"), w.env);
	w.env.HsbJson = Json.statics;
	w.env.HsbPillModel = Model.statics;
	w.env.HsbBrowser = w.Browser.statics;
	const pills = Model.create();
	pills.__super = function () {};
	pills.HsbPillModel();
	w.hub.pills = pills;
	w.hub.groupMode = "type";
	w.game.show();
	// Both hab tabs were listed, so the saved lists name their parts.
	w.browser.onAct("cat", String(w.tile(["Habs (Stroud-Eklund)"]).id));
	w.browser.onAct("cat", String(w.tile(["Habs"]).id));
	w.browser.onAct("cat", String(w.tile(["Habs (Stroud-Eklund)"]).id));
	pills.pills.push({ id: "pdy", name: "PDY with Habs", match: "all", inRow: true, columns: null, tabs: ["*"], rules: [{ field: "maker", op: "anyOf", values: ["Stroud-Eklund"] }] });
	w.browser.onAct("pill", "pdy");
	const lines = () => w.browser.flat.map((f) => (f.type === "group" ? "[" + f.label + " " + f.rows.length + "]" : String(f.row.name)));
	expect(lines().some((l) => l.indexOf("From Habs") >= 0), "with both tabs on the ring the pill lists the other hab tab (" + lines().join(" | ") + ")");
	const reach = w.browser.leaves.filter((r) => String(r.id).indexOf("find:p") === 0 && String(r.findTab) === "Habs");
	expect(reach.length > 0, "those rows are saved Habs rows (" + reach.length + ")");
	w.reset();
	w.browser.onAct("leaf", String(reach[0].id));
	expect(w.game.tabs[w.game.index].name === "Habs" && String(w.browser.jumpHint || "") === "", "while Habs is on the ring the press opens it (" + w.game.tabs[w.game.index].name + ", hint " + w.browser.jumpHint + ")");
	expect(String(w.browser.tabName) === "Habs (Stroud-Eklund)", "and the window stays on the tab it was showing (" + w.browser.tabName + ")");

	// The ring now offers the Stroud tab and not base Habs, as a selected ship part
	// can narrow it. The saved Habs list is still there.
	w.browser.onAct("cat", String(w.tile(["Habs (Stroud-Eklund)"]).id));
	w.game.tabs = [{ name: "Habs (Stroud-Eklund)", parts: stroud }, { name: "Weapons", parts: [part(1, "Gun")] }];
	w.game.index = 0;
	w.game.deliver();
	if (w.browser.lap != null) w.game.pump();
	w.browser.onAct("pill", "pdy");
	if (!w.browser.leaves.some((r) => String(r.id).indexOf("find:p") === 0)) w.browser.onAct("pill", "pdy");
	const again = w.browser.leaves.filter((r) => String(r.id).indexOf("find:p") === 0);
	expect(again.length > 0, "the saved Habs parts are still listed under From Habs after the ring dropped that tab (" + lines().join(" | ") + ")");
	const local = w.browser.leaves.find((r) => String(r.id).indexOf("find:") !== 0);
	w.reset();
	w.browser.onAct("leaf", String(local.id));
	expect(w.offsets().length === 0 && w.game.tabs[w.game.index].name === "Habs (Stroud-Eklund)", "a part on the open Stroud tab selects there and sends no category change");
	w.reset();
	w.browser.onAct("leaf", String(again[0].id));
	expect(String(w.browser.jumpHint || "").indexOf("Habs is not offered for the selected part") === 0, "a From Habs press stops with the ring hint (" + w.browser.jumpHint + ")");
	expect(w.offsets().length === 0 && w.game.tabs[w.game.index].name === "Habs (Stroud-Eklund)", "and the open tab stays Habs (Stroud-Eklund)");
	expect(w.game.placed.length === 0, "the held press places nothing");

	// Horizon does not rename the tab when a list part is selected. If the game
	// then reports the same index under the name Habs, the Stroud name leaves the ring.
	const before = w.game.tabs[w.game.index].name;
	w.list.selectedIndex = 0;
	expect(w.game.tabs[w.game.index].name === before && w.offsets().length === 0, "selecting a list row does not change the category by itself");
	w.game.tabs = [{ name: "Habs", parts: habs }, { name: "Weapons", parts: [part(1, "Gun")] }];
	w.game.index = 0;
	w.game.deliver();
	expect(String(w.browser.tabName) === "Habs", "when the game reports Habs at that index the open tab is Habs (" + w.browser.tabName + ")");
	if (w.browser.lap != null) w.game.pump();
	const names = (w.browser.ringList || []).map((t) => String(t.name));
	expect(names.indexOf("Habs (Stroud-Eklund)") < 0 && names.indexOf("Habs") >= 0, "the rebuilt ring has Habs and not Habs (Stroud-Eklund) (" + names.join(", ") + ")");
});

scenario("a late category reply does not place an earlier part pick", () => {
	const w = reachWorld();
	w.add(deimosPill());
	w.press("p1");
	const engine = w.reach().find((r) => String(r.name) === "Engine C");
	const cockpit = w.reach().find((r) => String(r.name) === "Cockpit A");
	const held = w.lines().join(" | ");
	w.game.sync = false;
	w.reset();
	w.browser.onAct("leaf", String(engine.id));
	w.browser.onAct("leaf", String(cockpit.id));
	w.game.pump();
	expect(w.game.placed.length === 0, "the first reply does not place (placed " + JSON.stringify(w.game.placed) + ")");
	w.game.pump();
	expect(w.game.placed.length === 0 && String(w.browser.selId) === String(cockpit.formId), "the later pick is the one selected (selected " + w.browser.selId + ", placed " + JSON.stringify(w.game.placed) + ")");
	expect(String(w.browser.tabName) === "Habs" && w.lines().join(" | ") === held, "and the window stayed on the pill (" + w.browser.tabName + ")");
	w.game.hide();
	w.game.deliver();
	expect(w.game.placed.length === 0, "a reply after the palette closed places nothing");
});

// Click modes stay the same for a part of another category.
scenario("a cross-category pick keeps the configured click mode", () => {
	const w = reachWorld();
	w.hub.partMenu = false;
	w.hub.later = (fn) => fn();
	w.hub.openPop = () => {};
	w.add(deimosPill());
	w.press("p1");
	const engine = w.reach().find((r) => String(r.name) === "Engine C");
	w.browser.onAct("leaf", String(engine.id));
	expect(w.game.placed.length === 0 && String(w.browser.selId) === "33", "vanilla mode: the first press selects and places nothing");
	w.browser.onAct("leaf", String(engine.id));
	expect(same(w.game.placed, [33]), "vanilla mode: the next press places, as a same-tab press places when the menu is off");
	const m = reachWorld();
	m.hub.partMenu = true;
	m.hub.later = (fn) => fn();
	const menus = [];
	m.env.HsbDialog.menuLater = (kit, hsb, title, items, cb) => { menus.push({ title, items, pick: (data) => cb("part", data) }); };
	m.hub.openPop = () => {};
	m.add(deimosPill());
	m.press("p1");
	const eng = m.reach().find((r) => String(r.name) === "Engine C");
	m.browser.onAct("leaf", String(eng.id));
	expect(m.game.placed.length === 0 && menus.length === 0, "menu mode: the first press selects and opens no menu");
	m.browser.onAct("leaf", String(eng.id));
	expect(m.game.placed.length === 0 && menus.length === 1 && menus[0].items.some((it) => it.data === "place") && menus[0].items.some((it) => it.data === "assign"), "menu mode: the next press opens Place and Assign and places nothing");
	menus[0].pick("assign");
	expect(m.game.placed.length === 0, "Assign does not place the part");

	const f = makeWorld({ tabs: [
		{ name: "Habs", parts: [part(1, "Hab A"), part(2, "Door Hab")] },
		{ name: "Structural", parts: [part(3, "Wing Port"), part(4, "Door Frame"), part(5, "Door Shutter")] },
	], start: 0, byIndex: true });
	f.hub.partMenu = true;
	f.hub.later = (fn) => fn();
	const findMenus = [];
	f.env.HsbDialog.menuLater = (kit, hsb, title, items, cb) => { findMenus.push({ items, pick: (data) => cb("part", data) }); };
	f.hub.openPop = () => {};
	f.game.show();
	f.browser.onAct("cat", String(f.tile(["Structural"]).id));
	f.browser.onAct("cat", String(f.tile(["Habs"]).id));
	f.browser.onAct("find");
	for (const ch of "door") f.browser.onChar(ch.charCodeAt(0));
	f.browser.applyFind();
	const hit = (f.browser.leaves || []).find((r) => String(r.formId) === "5");
	f.browser.onAct("leaf", String(hit.id));
	expect(f.game.placed.length === 0 && findMenus.length === 0, "Find, menu on: the first press on a hit of another tab selects and opens no menu");
	f.browser.onAct("leaf", String(hit.id));
	expect(f.game.placed.length === 0 && findMenus.length === 1 && findMenus[0].items.some((it) => it.data === "place") && findMenus[0].items.some((it) => it.data === "assign"), "Find, menu on: the next press opens Place and Assign");
});

scenario("the held window owns controller steps", () => {
	const w = reachWorld();
	w.add(deimosPill());
	w.press("p1");
	const engine = w.reach().find((r) => String(r.name) === "Engine C");
	w.browser.onAct("leaf", String(engine.id));
	expect(w.browser.sessionHeld === true, "the window is held after a cross-category pick");
	const before = String(w.browser.selId);
	const took = w.browser.keyStep(-1, false);
	expect(took === true && String(w.browser.selId) !== before, "an Up step moves the visible selection (" + before + " -> " + w.browser.selId + ")");
	expect(w.game.placed.length === 0, "the step places nothing");
	expect(String(w.browser.tabName) === "Habs", "and the window stays on the pill");
});

scenario("a superseded category reply does not move the window", () => {
	const w = reachWorld();
	w.add(deimosPill());
	w.press("p1");
	const engine = w.reach().find((r) => String(r.name) === "Engine C");
	const cockpit = w.reach().find((r) => String(r.name) === "Cockpit A");
	w.game.sync = false;
	w.browser.onAct("leaf", String(engine.id));
	w.browser.onAct("leaf", String(cockpit.id));
	w.game.pump();
	w.game.pump();
	const held = w.lines().join(" | ");
	// A late reply for the superseded engines tab.
	w.game.index = 1;
	w.game.deliver();
	expect(String(w.browser.tabName) === "Habs" && w.lines().join(" | ") === held, "the late reply leaves the window on the pill");
	expect(String(w.browser.selId) === String(cockpit.formId) && w.game.placed.length === 0, "and the later pick stays selected, unplaced");
});

scenario("a second Add reuses the ring it already read", () => {
	const w = makeWorld({ tabs: modRing(), start: 2, sync: true });
	w.game.show();
	w.game.pump();
	expect(w.offsets().length === 7 && w.browser.ringClosed === true, "the first Add reads the ring (" + w.offsets().length + " steps)");
	w.game.hide();
	w.reset();
	w.game.show();
	w.game.pump();
	expect(w.offsets().length === 0 && w.browser.lap == null && w.browser.ringClosed === true, "the next Add sends no category change (offsets " + JSON.stringify(w.offsets()) + ")");
	expect(w.ringTiles().length === 7, "and the saved ring still has its tiles (" + w.ringTiles().length + ")");
	// A narrowed ring does not match, so that show reads the ring again.
	w.game.hide();
	w.game.tabs = [modRing()[0], modRing()[1], modRing()[2]];
	w.game.index = 0;
	w.reset();
	w.game.show();
	w.game.pump();
	expect(w.offsets().length === 3 && w.ringTiles().length === 3, "a narrowed ring is read again (offsets " + JSON.stringify(w.offsets()) + ")");
});

scenario("a stale parent tab yields to the live split tab that lists the part", () => {
	const tabs = [
		{ name: "Reactors", parts: [part(10, "Reactor A")] },
		{ name: "Habs (Misc)", parts: [part(90, "Battle Stations 2x2")] },
		{ name: "Weapons", parts: [part(1, "Gun")] },
	];
	const w = makeWorld({ tabs, start: 0, store: true, makers: { 90: "Deimos\tHab\t\t", 10: "Deimos\tReactor\t\t" }, shipped: {} });
	const Json = harness.loadClass(path.join(asDir, "HsbJson.as"), w.env);
	const Model = harness.loadClass(path.join(asDir, "HsbPillModel.as"), w.env);
	w.env.HsbJson = Json.statics;
	w.env.HsbPillModel = Model.statics;
	w.env.HsbBrowser = w.Browser.statics;
	const pills = Model.create();
	pills.__super = function () {};
	pills.HsbPillModel();
	w.hub.pills = pills;
	w.game.show();
	w.game.pump();
	// An earlier session saved the part under the parent name Habs.
	w.browser.partCache.Habs = { stat: "$VALUE", rows: [{ id: "90", name: "Battle Stations 2x2", stat1: 1, variants: 1, disabled: false }], byId: { 90: 0 } };
	w.browser.partCacheTabs.push("Habs");
	w.browser.partCacheN++;
	pills.pills.push({ id: "pdy", name: "PDY with Habs", match: "all", inRow: true, columns: null, tabs: ["*"], rules: [{ field: "maker", op: "anyOf", values: ["Deimos"] }] });
	w.browser.onAct("pill", "pdy");
	const reach = w.browser.leaves.filter((r) => String(r.formId) === "90");
	expect(reach.length === 1 && String(reach[0].findTab) === "Habs (Misc)", "the live split tab owns the part (" + reach.map((r) => r.findTab + ":" + r.name).join(", ") + ")");
	w.reset();
	w.browser.onAct("leaf", String(reach[0].id));
	expect(w.game.tabs[w.game.index].name === "Habs (Misc)" && String(w.browser.jumpHint || "") === "", "the press opens the live tab (tab " + w.game.tabs[w.game.index].name + ", hint " + w.browser.jumpHint + ")");
	expect(String(w.browser.tabName) === "Reactors", "and the window stays on Reactors (" + w.browser.tabName + ")");
});

// Free Add hands the picked part to the game's own select path. Add versus Attach is
// decided when the palette opens, so a pick must not send Add, and both click modes
// and the controller's Accept must still place the pressed form id.
scenario("Free Add places the picked part in both click modes and on controller Accept", () => {
	const off = menuWorld(false);
	off.reset();
	off.browser.onAct("leaf", "22");
	off.frame();
	expect(same(off.game.placed, [22]) && off.menus.length === 0, "part menu off: one press places the picked part (placed " + JSON.stringify(off.game.placed) + ")");

	const on = menuWorld(true);
	on.reset();
	on.browser.onAct("leaf", "22");
	on.frame();
	expect(on.game.placed.length === 0 && on.menus.length === 1, "part menu on: the press opens Place and places nothing yet");
	on.hub.closePop(on.menus[0]);
	on.menus[0].pick("place");
	expect(same(on.game.placed, [22]), "part menu on: Place part places the picked part (placed " + JSON.stringify(on.game.placed) + ")");

	const keyOff = menuWorld(false);
	keyOff.gameMoves(0);
	keyOff.reset();
	expect(keyOff.enterUp() === false && same(keyOff.game.placed, [21]), "controller Accept with the part menu off places the selected part (placed " + JSON.stringify(keyOff.game.placed) + ")");

	const keyOn = menuWorld(true);
	keyOn.gameMoves(1);
	keyOn.reset();
	expect(keyOn.enterUp() === true && keyOn.game.placed.length === 0 && keyOn.menus.length === 1, "controller Accept with the part menu on opens the menu and places nothing");
	keyOn.acts("place");
	keyOn.press("Accept");
	expect(same(keyOn.game.placed, [22]), "controller Accept on Place part places the selected part (placed " + JSON.stringify(keyOn.game.placed) + ")");
});

// The feed selects the row while the game list is hidden, so that selection sends
// no preview. Place must still preview the picked form before Selected, or select
// promotes the row the list previewed when it opened.
scenario("Place previews the picked part when the feed selected it with the list hidden", () => {
	const previewedBefore = (w, form) => {
		const preview = w.sent.findIndex((e) => e.name === "ShipEditor_PreviewShipPart" && Number(e.obj.uFormID) === form);
		const place = w.sent.findIndex((e) => e.name === "ShipEditor_SelectedShipPart" && Number(e.obj.uFormID) === form);
		return preview >= 0 && place >= 0 && preview < place;
	};
	// A same-tab refresh lets vanilla Update select the start row again. Horizon
	// then puts the kept row back while the list is hidden, so that selection
	// sends no preview.
	const refreshKept = (w) => {
		w.browser.onAct("leaf", "22");
		w.frame();
		if (w.menus.length > 0) w.hub.closePop(w.menus[0]);
		w.game.deliver();
		w.game.pump();
	};

	const off = menuWorld(false);
	refreshKept(off);
	expect(Number(off.list.selectedEntry.uFormID) === 22, "the refresh leaves the kept part selected (selection " + off.list.selectedEntry.uFormID + ")");
	off.reset();
	off.browser.onAct("leaf", "22");
	off.frame();
	expect(same(off.game.placed, [22]) && previewedBefore(off, 22), "part menu off: the kept part is previewed before it is placed (previews " + JSON.stringify(off.game.previews) + ", placed " + JSON.stringify(off.game.placed) + ")");

	const on = menuWorld(true);
	refreshKept(on);
	on.reset();
	on.browser.onAct("leaf", "22");
	on.frame();
	on.hub.closePop(on.menus[0]);
	on.menus[0].pick("place");
	expect(same(on.game.placed, [22]) && previewedBefore(on, 22), "part menu on: Place part previews the kept part before it places it (previews " + JSON.stringify(on.game.previews) + ")");

	const keyOn = menuWorld(true);
	refreshKept(keyOn);
	keyOn.reset();
	expect(keyOn.enterUp() === true && keyOn.labels().indexOf("Place part") >= 0, "controller Accept opens the part menu for the kept part");
	keyOn.acts("place");
	keyOn.press("Accept");
	expect(same(keyOn.game.placed, [22]) && previewedBefore(keyOn, 22), "controller Accept on Place part previews the kept part before it places it (previews " + JSON.stringify(keyOn.game.previews) + ", placed " + JSON.stringify(keyOn.game.placed) + ")");
});

// Place must preview even when the cached id already names the part. Update can
// leave the start row selected without a selection change, and the feed can
// select while the list is hidden.
scenario("Place always previews the picked part before Selected", () => {
	const previewedBefore = (w, form) => {
		const preview = w.sent.findIndex((e) => e.name === "ShipEditor_PreviewShipPart" && Number(e.obj.uFormID) === form);
		const place = w.sent.findIndex((e) => e.name === "ShipEditor_SelectedShipPart" && Number(e.obj.uFormID) === form);
		return preview >= 0 && place >= 0 && preview < place;
	};
	const off = menuWorld(false);
	off.reset();
	off.browser.onAct("leaf", "21");
	off.frame();
	expect(same(off.game.placed, [21]) && previewedBefore(off, 21), "part menu off: Place previews the start row before Selected (previews " + JSON.stringify(off.game.previews) + ")");

	const keyOff = menuWorld(false);
	keyOff.gameMoves(0);
	keyOff.reset();
	expect(keyOff.enterUp() === false && same(keyOff.game.placed, [21]) && previewedBefore(keyOff, 21), "controller Accept with the part menu off previews before the game places (previews " + JSON.stringify(keyOff.game.previews) + ")");
});

scenario("a Free Add pick leaves Attach to the snap the palette opened on", () => {
	const w = menuWorld(false);
	w.reset();
	w.browser.onAct("leaf", "22");
	w.frame();
	expect(same(w.game.placed, [22]), "the pick still places through the game's select path (placed " + JSON.stringify(w.game.placed) + ")");
	expect(w.offsets().length === 0, "the pick itself sends no category change and no Add");
});

scenario("Class rules match a letter only, classless parts never pass, and Matches counts confirmed passes only", () => {
	const tabs = [
		{ name: "Habs", parts: [part(21, "Hab A"), part(22, "Hab B")] },
		{ name: "Reactors", parts: [part(1, "R Alpha"), part(2, "R Beta"), part(3, "R Gamma")] },
	];
	const makers = {
		21: "Deimos\tHab\t\t", 22: "Deimos\tHab\t\t",
		1: "Amun Dunn\tReactor\t\t", 2: "Amun Dunn\tReactor\t\t", 3: "Amun Dunn\tReactor\t\t",
	};
	const w = makeWorld({ tabs, start: 0, store: true, makers, shipped: {} });
	const Json = harness.loadClass(path.join(asDir, "HsbJson.as"), w.env);
	const Model = harness.loadClass(path.join(asDir, "HsbPillModel.as"), w.env);
	Object.assign(w.env, { HsbJson: Json.statics, HsbPillModel: Model.statics, HsbBrowser: w.Browser.statics });
	w.game.show();
	const hab = w.browser.rows.find((r) => String(r.id) === "21");
	expect(hab && hab.cls === "" && String(hab.partType) === "Hab", "a hab is checked as having no class before any preview (" + (hab && hab.cls) + ", " + (hab && hab.partType) + ")");
	const classC = { id: "c", name: "Class C", match: "all", inRow: true, columns: null, tabs: ["Habs"], rules: [{ field: "class", op: "anyOf", values: ["C"] }] };
	expect(w.browser.countMatches(classC) === 0 && w.browser.countUnchecked(classC) === 0, "Class is any of C matches no hab, and none are left unchecked (" + w.browser.countMatches(classC) + ", " + w.browser.countUnchecked(classC) + ")");
	expect(Model.statics.test(classC, hab, w.browser.ctx()) === 0, "the hab fails the Class rule instead of passing as unknown");
	const deimosA = { id: "da", name: "Deimos A", match: "all", inRow: true, columns: null, tabs: ["Habs"], rules: [{ field: "maker", op: "anyOf", values: ["Deimos"] }, { field: "class", op: "anyOf", values: ["A"] }] };
	expect(w.browser.countMatches(deimosA) === 0 && w.browser.countUnchecked(deimosA) === 0, "Maker Deimos and Class A matches no hab (" + w.browser.countMatches(deimosA) + ", " + w.browser.countUnchecked(deimosA) + ")");
	w.browser.onAct("cat", String(w.tile(["Reactors"]).id));
	const reactor = w.browser.rows.find((r) => String(r.id) === "1");
	expect(reactor && reactor.cls == null, "an unpreviewed reactor with no index letter stays unchecked");
	const reactorC = Object.assign({}, classC, { tabs: ["Reactors"] });
	expect(w.browser.countMatches(reactorC) === 0 && w.browser.countUnchecked(reactorC) === 3, "Class C on unchecked reactors matches 0 and leaves 3 not checked yet (" + w.browser.countMatches(reactorC) + ", " + w.browser.countUnchecked(reactorC) + ")");
	w.browser.applyIndex("P\t1\tAmun Dunn\t0\tC\nP\t2\tAmun Dunn\t0\tA\n");
	expect(String(w.browser.rows.find((r) => String(r.id) === "1").cls) === "C" && String(w.browser.rows.find((r) => String(r.id) === "2").cls) === "A", "the index letter fills class once, without a preview");
	expect(w.browser.rows.find((r) => String(r.id) === "3").cls == null, "a reactor the index did not class stays unchecked");
	expect(w.browser.countMatches(reactorC) === 1 && w.browser.countUnchecked(reactorC) === 1, "Class C then matches the confirmed reactor and leaves the unchecked one named (" + w.browser.countMatches(reactorC) + ", " + w.browser.countUnchecked(reactorC) + ")");
	const reactorA = Object.assign({}, classC, { tabs: ["Reactors"], rules: [{ field: "class", op: "anyOf", values: ["A"] }] });
	expect(w.browser.countMatches(reactorA) === 1 && w.browser.countUnchecked(reactorA) === 1, "Class A matches the class A reactor and still excludes the class C reactor (" + w.browser.countMatches(reactorA) + ", " + w.browser.countUnchecked(reactorA) + ")");
	const checkedEmpty = w.browser.rows.find((r) => String(r.id) === "3");
	checkedEmpty.cls = "";
	expect(Model.statics.test(reactorA, checkedEmpty, w.browser.ctx()) === 0, "a reactor with a checked empty class still fails Class A");
	expect(w.Browser.statics.uncheckedNote("en", 2) === " + 2 not checked yet", "the English suffix names the unchecked count");
	expect(w.Browser.statics.uncheckedNote("de", 2).indexOf("noch nicht") >= 0 && w.Browser.statics.uncheckedNote("ja", 1).length > 4, "the suffix is translated");
	expect(w.Browser.statics.uncheckedNote("en", 0) === "", "no suffix when every part is checked");
});

scenario("a Class-only pill stays on this tab, and ALL TABS lists matching classed parts of every tab", () => {
	const tabs = [
		{ name: "Bays", parts: [part(51, "Bay A"), part(52, "Bay B")] },
		{ name: "Reactors", parts: [part(1, "R Alpha"), part(2, "R Beta"), part(3, "R Gamma")] },
		{ name: "Engines", parts: [part(31, "Engine A"), part(32, "Engine B")] },
	];
	const makers = {
		51: "Deimos\tBay\t\t", 52: "Nova Galactic\tBay\t\t",
		1: "Amun Dunn\tReactor\t\t", 2: "Amun Dunn\tReactor\t\t", 3: "Amun Dunn\tReactor\t\t",
		31: "Deimos\tEngine\t\t", 32: "Slayton Aerospace\tEngine\t\t",
	};
	const w = makeWorld({ tabs, start: 0, store: true, makers, shipped: {} });
	const Json = harness.loadClass(path.join(asDir, "HsbJson.as"), w.env);
	const Model = harness.loadClass(path.join(asDir, "HsbPillModel.as"), w.env);
	Object.assign(w.env, { HsbJson: Json.statics, HsbPillModel: Model.statics, HsbBrowser: w.Browser.statics });
	const pills = Model.create();
	pills.__super = function () {};
	pills.HsbPillModel();
	w.hub.pills = pills;
	w.game.show();
	for (const name of ["Reactors", "Engines", "Bays"]) w.browser.onAct("cat", String(w.tile([name]).id));
	w.browser.applyIndex("P\t1\tAmun Dunn\t0\tA\nP\t2\tAmun Dunn\t0\tB\nP\t3\tAmun Dunn\t0\tA\nP\t31\tDeimos\t0\tA\nP\t32\tSlayton Aerospace\t0\tC\n");
	const here = { id: "here", name: "Class A here", match: "all", inRow: true, columns: null, tabs: ["Bays"], rules: [{ field: "class", op: "anyOf", values: ["A"] }] };
	const all = { id: "all", name: "Class A", match: "all", inRow: true, columns: null, tabs: ["*"], rules: [{ field: "class", op: "anyOf", values: ["A"] }] };
	pills.pills.push(here);
	w.browser.onAct("pill", "here");
	expect(w.browser.shownRows.length === 0 && w.browser.leaves.filter((r) => String(r.id).indexOf("find:p") === 0).length === 0, "Class A on Bays for this tab shows nothing and reads no other tab");
	expect(w.browser.countMatches(here) === 0 && w.browser.countUnchecked(here) === 0, "this-tab Class A on Bays matches 0 (" + w.browser.countMatches(here) + ")");
	w.browser.onAct("pill", "here");
	w.browser.onAct("cat", String(w.tile(["Reactors"]).id));
	const reactorsHere = Object.assign({}, here, { tabs: ["Reactors"] });
	expect(w.browser.countMatches(reactorsHere) === 2 && w.browser.countUnchecked(reactorsHere) === 0, "this-tab Class A on Reactors matches the two class A reactors (" + w.browser.countMatches(reactorsHere) + ")");
	pills.pills.push(all);
	w.browser.onAct("cat", String(w.tile(["Bays"]).id));
	w.browser.onAct("pill", "all");
	const reached = w.browser.leaves.filter((r) => String(r.id).indexOf("find:p") === 0).map((r) => String(r.name)).sort();
	expect(w.browser.shownRows.length === 0 && reached.join(", ") === "Engine A, R Alpha, R Gamma", "ALL TABS Class A on Bays lists the class A parts of the other tabs (" + reached.join(", ") + ")");
	expect(w.browser.countMatches(all) === 3 && w.browser.countUnchecked(all) === 0, "the Matches count uses the same pooled parts (" + w.browser.countMatches(all) + ", " + w.browser.countUnchecked(all) + ")");
	expect(Model.statics.reaches(all) === true && Model.statics.reaches(here) === false, "ALL TABS reaches and this tab does not");
});

scenario("search follows BY TYPE, BY MAKER and TYPE + MAKER, and a closed search group stays closed", () => {
	const tabs = [
		{ name: "Habs", parts: [part(1, "Door Hab"), part(2, "Door Bay")] },
		{ name: "Weapons", parts: [part(3, "Door Gun"), part(4, "Door Rifle")] },
	];
	const makers = {
		1: "Deimos\tHab\t\t",
		2: "Nova Galactic\tHab\t\t",
		3: "Deimos\tWeapon\t\t",
		4: "Horizon Defense\tWeapon\t\t",
	};
	const heads = (w) => w.browser.flat.filter((f) => f.type !== "leaf").map((f) => String(f.label) + (f.open ? "" : " closed"));
	const leaves = (w) => w.browser.flat.filter((f) => f.type === "leaf").map((f) => String(f.row.name));
	const search = (w, all) => {
		w.browser.findAll = all;
		w.browser.findPill = false;
		w.browser.onAct("find");
		for (const ch of "door") w.browser.onChar(ch.charCodeAt(0));
		w.browser.applyFind();
	};
	for (const scope of [false, true]) {
		const where = scope ? "ALL CATEGORIES" : "THIS CATEGORY";
		for (const mode of ["type", "maker", "both"]) {
			const w = makeWorld({ tabs, start: 0, makers, answerAll: true });
			w.hub.groupMode = mode;
			w.game.show();
			w.browser.onAct("cat", String(w.tile(["Weapons"]).id));
			w.browser.onAct("cat", String(w.tile(["Habs"]).id));
			search(w, scope);
			const shown = heads(w);
			if (mode === "maker") expect(shown.indexOf("Deimos") >= 0 && shown.indexOf("Hab") < 0 && shown.indexOf("Habs") < 0, where + " BY MAKER lists maker headers (" + shown.join(" | ") + ")");
			if (mode === "type") expect((shown.indexOf("Hab") >= 0 || shown.indexOf("Weapon") >= 0) && shown.indexOf("Habs") < 0 && shown.indexOf("Weapons") < 0, where + " BY TYPE lists type headers (" + shown.join(" | ") + ")");
			if (mode === "both") expect(shown.some((h) => h === "Hab" || h === "Weapon") && shown.indexOf("Habs") < 0, where + " TYPE + MAKER lists type headers (" + shown.join(" | ") + ")");
			expect(leaves(w).length > 0 && shown.every((h) => h.indexOf(" closed") < 0), where + " " + mode + ": search groups start open (" + shown.join(" | ") + ")");
			const group = w.browser.flat.find((f) => f.type === "group");
			w.browser.onAct("group", String(group.key));
			const closed = w.browser.flat.find((f) => f.type === "group" && String(f.key) === String(group.key));
			expect(closed !== undefined && closed.open !== true, where + " " + mode + ": the first press closes the search group (" + heads(w).join(" | ") + ")");
			w.browser.rebuild();
			const again = w.browser.flat.find((f) => f.type === "group" && String(f.key) === String(group.key));
			expect(again !== undefined && again.open !== true, where + " " + mode + ": the closed search group stays closed on the next rebuild");
			w.browser.onAct("group", String(group.key));
			const opened = w.browser.flat.find((f) => f.type === "group" && String(f.key) === String(group.key));
			expect(opened !== undefined && opened.open === true && leaves(w).length > 0, where + " " + mode + ": the next press opens it again (" + heads(w).join(" | ") + ")");
		}
		const plain = makeWorld({ tabs, start: 0, makers, answerAll: true });
		plain.hub.groupMode = "off";
		plain.game.show();
		plain.browser.onAct("cat", String(plain.tile(["Weapons"]).id));
		plain.browser.onAct("cat", String(plain.tile(["Habs"]).id));
		search(plain, scope);
		if (scope) expect(heads(plain).indexOf("Habs") >= 0 && heads(plain).indexOf("Weapons") >= 0, "ALL CATEGORIES with grouping off falls back to category headers (" + heads(plain).join(" | ") + ")");
		const cat = plain.browser.flat.find((f) => f.type === "group");
		if (cat) {
			plain.browser.onAct("group", String(cat.key));
			expect(plain.browser.flat.find((f) => String(f.key) === String(cat.key)).open !== true, where + " grouping off: a closed search group stays closed");
		}
		plain.browser.onAct("findclear");
		expect(String(plain.browser.findText) === "" && plain.browser.findListed() === false && plain.shownIds().every((id) => String(id).indexOf("find:") !== 0), where + ": clearing Find returns the open tab list (" + JSON.stringify(plain.shownIds()) + ")");
	}
});

scenario("search collapse stays out of the tab list, and the tab list stays out of search", () => {
	const tabs = [{ name: "Habs", parts: [part(1, "Door Hab"), part(2, "Door Bay"), part(3, "Plain Hab")] }];
	const makers = { 1: "Deimos\tHab\t\t", 2: "Nova Galactic\tHab\t\t", 3: "Deimos\tHab\t\t" };
	const heads = (w) => w.browser.flat.filter((f) => f.type !== "leaf").map((f) => String(f.label) + (f.open ? "" : " closed"));
	const leaves = (w) => w.browser.flat.filter((f) => f.type === "leaf").map((f) => String(f.row.name));
	const search = (w, text) => {
		w.browser.findAll = false;
		w.browser.findPill = false;
		w.browser.onAct("find");
		w.browser.findText = "";
		for (const ch of text) w.browser.onChar(ch.charCodeAt(0));
		w.browser.applyFind();
	};

	// A group closed during search must not close the sole TYPE + MAKER group on the tab.
	const both = makeWorld({ tabs, start: 0, makers, answerAll: true });
	both.hub.groupMode = "both";
	both.game.show();
	expect(heads(both).indexOf("Hab") >= 0 && both.browser.flat.find((f) => f.type === "group").open === true, "TYPE + MAKER opens the one type on the tab (" + heads(both).join(" | ") + ")");
	search(both, "door");
	const searchHab = both.browser.flat.find((f) => f.type === "group");
	both.browser.onAct("group", String(searchHab.key));
	expect(both.browser.flat.find((f) => f.type === "group").open !== true, "the search type group closes");
	both.browser.onAct("findclear");
	const tabHab = both.browser.flat.find((f) => f.type === "group" && f.label === "Hab");
	expect(tabHab !== undefined && tabHab.open === true && leaves(both).indexOf("Plain Hab") >= 0, "clearing Find leaves the tab's one type open (" + heads(both).join(" | ") + ")");

	// A group reopened in search must not reopen the same group on the tab.
	const maker = makeWorld({ tabs, start: 0, makers, answerAll: true });
	maker.hub.groupMode = "maker";
	maker.game.show();
	const deimos = maker.browser.flat.find((f) => f.type === "group" && f.label === "Deimos");
	if (deimos.open) maker.browser.onAct("group", String(deimos.key));
	expect(maker.browser.flat.find((f) => f.label === "Deimos").open !== true, "Deimos starts closed on the tab");
	search(maker, "door");
	const searchDeimos = maker.browser.flat.find((f) => f.type === "group" && f.label === "Deimos");
	expect(searchDeimos !== undefined && searchDeimos.open === true, "the closed tab group starts open in search (" + heads(maker).join(" | ") + ")");
	maker.browser.onAct("group", String(searchDeimos.key));
	maker.browser.onAct("group", String(searchDeimos.key));
	expect(maker.browser.flat.find((f) => f.label === "Deimos").open === true, "reopening it in search leaves it open there");
	maker.browser.onAct("findclear");
	expect(maker.browser.flat.find((f) => f.label === "Deimos").open !== true && leaves(maker).indexOf("Plain Hab") < 0, "after Find, Deimos is closed on the tab again (" + heads(maker).join(" | ") + ")");

	// A group closed on the tab must not hide its matches in a new search.
	const shut = makeWorld({ tabs, start: 0, makers, answerAll: true });
	shut.hub.groupMode = "maker";
	shut.game.show();
	const closed = shut.browser.flat.find((f) => f.type === "group" && f.label === "Deimos");
	if (closed.open) shut.browser.onAct("group", String(closed.key));
	search(shut, "door");
	expect(leaves(shut).indexOf("Door Hab") >= 0 && shut.browser.flat.find((f) => f.label === "Deimos").open === true, "a tab group the player closed still shows its search matches (" + heads(shut).join(" | ") + ")");
});

scenario("catalog and previously seen hits group by type, not by tab name", () => {
	const tabs = [{ name: "Habs", parts: [part(1, "Door Hab")] }];
	const makers = { 1: "Deimos\tHab\t\t" };
	const heads = (w) => w.browser.flat.filter((f) => f.type !== "leaf").map((f) => String(f.label));
	for (const mode of ["type", "both"]) {
		const w = makeWorld({ tabs, start: 0, makers, answerAll: true });
		w.hub.groupMode = mode;
		w.game.show();
		w.browser.catalog = [
			{ name: "Door Catalog Gun", tab: "Weapons", maker: "Horizon Defense" },
			{ name: "Door Catalog Hab", tab: "Habs", maker: "Nova Galactic" },
		];
		w.browser.seenParts["door seen gun"] = { name: "Door Seen Gun", tab: "Weapons", maker: "Deimos", id: "" };
		w.browser.seenCount = 1;
		w.browser.findAll = true;
		w.browser.findPill = false;
		w.browser.onAct("find");
		for (const ch of "door") w.browser.onChar(ch.charCodeAt(0));
		w.browser.applyFind();
		const shown = heads(w);
		expect(shown.indexOf("Hab") >= 0 && shown.indexOf("Weapon") >= 0, mode + ": catalog and seen hits use type headers (" + shown.join(" | ") + ")");
		expect(shown.indexOf("Habs") < 0 && shown.indexOf("Weapons") < 0, mode + ": tab names are not type headers (" + shown.join(" | ") + ")");
		const weapon = w.browser.flat.find((f) => f.type === "group" && f.label === "Weapon");
		const names = weapon ? weapon.rows.map((r) => String(r.name)) : [];
		expect(names.indexOf("Door Catalog Gun") >= 0 && names.indexOf("Door Seen Gun") >= 0, mode + ": both weapon hits sit under Weapon (" + names.join(" | ") + ")");
	}
	const byMaker = makeWorld({ tabs, start: 0, makers, answerAll: true });
	byMaker.hub.groupMode = "maker";
	byMaker.game.show();
	byMaker.browser.catalog = [{ name: "Door Catalog Gun", tab: "Weapons", maker: "Horizon Defense" }];
	byMaker.browser.findAll = true;
	byMaker.browser.onAct("find");
	for (const ch of "door") byMaker.browser.onChar(ch.charCodeAt(0));
	byMaker.browser.applyFind();
	expect(heads(byMaker).indexOf("Horizon Defense") >= 0 && heads(byMaker).indexOf("Weapon") < 0, "BY MAKER still groups the catalog hit by maker (" + heads(byMaker).join(" | ") + ")");
});

if (failed > 0) {
	console.log("parts_view_test FAILED: " + failed + " failed, " + passed + " passed");
	process.exit(1);
}
console.log("parts_view_test passed (" + passed + " checks)");
