package
{
   import flash.display.DisplayObjectContainer;
   import flash.display.Graphics;
   import flash.display.Sprite;
   import flash.events.Event;
   import flash.system.Capabilities;
   import flash.text.TextField;

   // Purpose: the Parts Browser from gold mockups 1, 4, 5, 8, 11, 12, 13 and 14: category tabs
   //    and the category grid, find, pills, sort, columns, group by maker or type, density, collapse.
   // Inputs: PartEntries / UpgradeEntries rows (name, iStat1 named by sStatName1, iVariants,
   //    bDisabled, uFormID); ModuleInfo for the previewed part (value, mass, class and card
   //    stats, cached per part); pointer and keys routed by HorizonShipBuilder.
   // Outputs: the game's own list is re-fed in Horizon's filtered and sorted order, so arrow
   //    keys, the controller and Enter move and place exactly what is shown. Hover previews a
   //    part through the list's selection (vanilla's ShipEditor_PreviewShipPart path); a click
   //    places it through ModulePalette.onListEntrySelected (ShipEditor_SelectedShipPart).
   //    Both go by the row's own form id: when the game's list stands on another entry, the
   //    same event is sent with the pressed row's form id, never with the entry beside it
   //    (ship parts only; upgrade mode uses the game's own handlers alone).
   // Categories: the tabs are the game's own ring. Every time the palette opens, one lap of
   //    +1 steps reads each tab's name and reported index (startLap, lapStep); a tile press
   //    then sends one offset, the tile's index minus the open tab's index (goIndex). The
   //    lap is bounded: one trip round the ring, CAT_CAP steps, LAP_SHOW_CAP laps a show,
   //    and the hub's settle frame ends a lap the game stopped answering (checkLoadingCap).
   //    The player's own categories keep their saved part lists and sit beside the tabs.
   // Dependencies: the vanilla ModulePalette_mc and its BSScrollingContainer ModuleEntries_mc;
   //    HsbPillModel; HsbKit; HorizonShipBuilder (settle frame, card, DLL calls).
   // Backend limits shown in the interface: size comes from part names; value, mass
   //    and card stats are known only after a part was previewed. Class is filled once
   //    per open from the plugin index when the module carries a ShipModuleClass
   //    keyword; a previewed card still refreshes it. A part family that has no class,
   //    and a preview whose card has no $CLASS, store a checked empty class so a Class
   //    rule fails them. An unpreviewed class-bearing part with no index letter stays
   //    unchecked. The maker list
   //    that ships with the mod wins, then a manufacturer keyword from the plugin.
   //    That list also carries the part type and, for a hab or a weapon, the subtype.
   //    The part list does not carry the selected card's logo id, so a row with neither
   //    uses the same leading brand as the Selected Module line under the name. A
   //    bracketed category comes before that brand. A module with none of those is Unsorted.
   //    Grouping by maker, by type, or by maker then type runs when the list rebuilds.
   //    "on ship" and "hidden by level" have no game data.
   //    A tab's type is read from a table of the game's labels (TAB_TYPES); a tab that is
   //    not in it, a mod's own tab included, gives its label as the type.
   // Author: Moragar. Last modified: 2026-12-10.
   public class HsbBrowser extends HsbBox
   {
      // Leading brand on the part name, used only after the keyword read and a bracketed
      // tab are both empty. The display names match the logo map. This is not a table
      // from a model name to a maker.
      private static const KNOWN_MAKERS:Array = [["Nova Galactic","Nova Galactic"],["Taiyo Astroneering","Taiyo Astroneering"],["Taiyo","Taiyo Astroneering"],["Stroud-Eklund","Stroud-Eklund"],["Stroud","Stroud-Eklund"],["HopeTech","HopeTech"],["Deimos","Deimos"],["Ballistic Solutions","Ballistic Solutions"],["Amun Dunn","Amun Dunn"],["Slayton Aerospace","Slayton Aerospace"],["White Dwarf","White Dwarf"],["Protectorate Systems","Protectorate Systems"],["Light Scythe","Light Scythe"]];
      private static const DWELL_FRAMES:int = 5;
      // Mockup 1: the controls sit 16 in from the card edge, the list rows only 10.
      private static const LIST_PAD:Number = 10;
      // Space between the name area and the first column, and between two columns.
      private static const COL_GAP:Number = 10;
      // Column widths in layout units: Value holds credit ranges (mockup 1), the others
      // are narrower. A drag on a header divider changes a width between the limits.
      private static const COL_WIDE:Number = 110;
      private static const COL_PLAIN:Number = 75;
      private static const COL_MIN:Number = 48;
      private static const COL_MAX:Number = 220;
      // Half the width of the strip on a header divider that takes the drag.
      private static const COL_GRIP:Number = 4;
      // A tab's column widths are saved under its key with this suffix, beside its
      // column set and its sort ("Habs_ColW" beside "Habs" and "HabsSort"). A tab key
      // is letters and digits only, so the underscore keeps a width key apart from
      // every tab's own key: a tab named "Deck ColW" has the set "DeckColW" and the
      // widths "DeckColW_ColW". The plugin checks the same form (kWidthKeySuffix).
      internal static const WIDTH_KEY:String = "_ColW";
      // The first form of the width key, without the underscore. A file written with
      // it still loads (savedWidths), and the key is dropped when the tab's widths
      // are next saved or reset (dropOldWidths).
      internal static const OLD_WIDTH_KEY:String = "ColW";
      // The plugin keeps at most this many entries in one [Columns] value (kMaxColumns).
      private static const MAX_SAVED_WIDTHS:int = 8;
      // Maker rows are taller than part rows in the compact list (41 against 37 in mockup 1).
      private static const GROUP_EXTRA:Number = 4;
      // The parts window's built-in width in layout units, and in the large-text
      // movie. 550 since the header's sub-panels (it was 501; 560 became 615): three
      // pinned pills, More, New pill and the pills gear fit one row, and the table
      // bar (SORT, COLUMNS, NEXT, the grouping switch, density) fits at 13 px.
      // Settings' PARTS WINDOW WIDTH steps up from this to MAX_W; the plugin's
      // kBrowserWidthMin and kBrowserWidthMax are the same two ends.
      internal static const BUILT_W:int = 550;
      internal static const BUILT_W_LRG:int = 615;
      // Compact Parts Window width (~14-18% narrower than BUILT_W, leaving more of the ship visible).
      internal static const BUILT_W_COMPACT:int = 472;
      internal static const BUILT_W_COMPACT_LRG:int = 528;
      internal static const MAX_W:int = 980;
      // The parts window's height in layout units: BUILT_H is the built-in one
      // (mockup 1) and the least the PARTS WINDOW HEIGHT setting takes, MAX_H the
      // most ("Fill": taller than any view's room, so the window always ends above
      // the prompt bar), MIN_H the least the window is drawn at in a small view. The
      // plugin's kBrowserHeightMin and kBrowserHeightMax are BUILT_H and MAX_H.
      internal static const BUILT_H:int = 846;
      internal static const MAX_H:int = 2000;
      internal static const MIN_H:int = 420;
      // The gap fitHeight leaves between the window and the prompt (hints) bar.
      internal static const PROMPT_GAP:int = 10;
      // The header's sub-panels (Categories, Search, Pills): a frame FRAME_IN from the
      // panel's edge whose top line is FRAME_LINE under the sub-panel's top, so the
      // caption and the corner controls sit on the line; the contents start FRAME_TOP
      // under the line and end FRAME_BOTTOM above the frame's bottom; FRAME_GAP to the
      // next. A folded sub-panel is a chip CHIP_H high in one strip above the others.
      private static const FRAME_IN:Number = 8;
      private static const FRAME_LINE:Number = 10;
      private static const FRAME_TOP:Number = 12;
      private static const FRAME_BOTTOM:Number = 6;
      private static const FRAME_GAP:Number = 6;
      private static const FRAME_EDGE:uint = 0x2A3238;
      private static const CHIP_H:Number = 24;
      // The badge inside the More button (the name of an unpinned pill that is on):
      // as wide as its name up to MAX while the pinned pills leave the room, and cut
      // down to MIN before a pinned name is cut.
      private static const MORE_BADGE_MAX:Number = 110;
      private static const MORE_BADGE_MIN:Number = 44;
      // The narrowest a pinned pill is cut to when the bar is short of room.
      private static const PILL_MIN:Number = 60;
      // Category carousel (Option B's toolbar): the two step keys beside three tiles in
      // one row, icon left of the label; under it All categories, the page dots and
      // "Category X of N".
      internal static const TILE_H:Number = 30;
      internal static const TILE_GAP:Number = 8;
      internal static const CAROUSEL_GAP:Number = 6;
      internal static const NAV_H:Number = 20;
      // The widest a step key's name is drawn beside the tiles before it is cut.
      private static const CAP_MAX:Number = 56;
      internal static const MAX_DOTS:int = 20;
      // The design's teal for the active category (a fill at low alpha and a fine edge).
      internal static const CAT_TEAL:uint = 0x4FD1BE;
      internal static const TEAL_FILL_ALPHA:Number = 0.14;
      // ALL CATEGORIES overlay: four small tiles to a row. Every category is its own
      // tile, in list order. The rows scroll; they are not collapsed or cut off.
      internal static const GRID_HEAD_H:Number = 26;
      internal static const GRID_TILE_H:Number = 48;
      internal static const GRID_GAP:Number = 6;
      internal static const GRID_COLS:int = 4;
      internal static const GRID_MAX:int = 16;
      internal static const CAT_CAP:int = 512;
      // Laps one palette show may start: the first, and one more each time the game is
      // seen to have built another ring. A fourth is not started.
      internal static const LAP_SHOW_CAP:int = 3;
      private static const PILL_ON:int = 0;
      private static const PILL_OFF:int = 1;

      private var hsb:HorizonShipBuilder;
      internal var collapsed:Boolean = false;
      internal var readOnly:Boolean = false;
      private var data:Object;
      private var rows:Array;
      private var tabName:String = "";
      private var tabId:String = "Tab";
      private var statName:String = "";
      private var statId:String = "stat1";
      private var upgrade:Boolean = false;
      private var catIndex:int = -1;
      private var catTotal:int = -1;
      private var inParts:Boolean = false;
      private var makerByForm:Object = {};
      private var typeByForm:Object = {};
      private var subByForm:Object = {};
      private var catByForm:Object = {};
      // Form id -> A/B/C/M from the once-per-open index. Missing means the keyword
      // read found no class letter, not that the part was checked as having none.
      private var classByForm:Object = {};
      private var seen:Object;
      private var statLabels:Object;
      // Stat ids the game marks bPercentage: cached and compared in percent, shown with "%".
      private var statPct:Object;
      private var previewId:String = "";
      // The form id the game last previewed. previewId is the part the card shows,
      // and a feed can set that without the game sending a preview.
      private var nativePreviewId:String = "";
      private var selId:String = "";
      private var nativeSel:String = "";
      private var flat:Array;
      private var shownRows:Array;
      private var leaves:Array;
      private var scroll:int = 0;
      private var open:Object;
      // Search groups keep their own closed flags. A close during Find must not
      // change the tab list, and a close on the tab list must not hide a match.
      private var findShut:Object;
      private var grid:Boolean = false;
      private var findText:String = "";
      private var findOn:Boolean = false;
      // The text the list was filtered for. Keystrokes update findText at once and
      // this a few frames later, so a search does not rebuild on every character.
      private var findShown:String = "";
      // True searches every category. False stays on the open tab.
      private var findAll:Boolean = true;
      // Where Find looks (the FIND IN switch under the Find field). While a pill is on:
      // true narrows the parts the pills list, false searches the categories as
      // findAll sets them and leaves the pills out of that search. The switch's other
      // two sides set findAll. Kept in memory only, like findAll, so every visit
      // starts in the pills.
      private var findPill:Boolean = true;
      // The longest pill or category name on the FIND IN switch before it is cut, and
      // the shorter cut used when three sides still do not fit the row.
      private static const SCOPE_NAME_MAX:int = 16;
      private static const SCOPE_NAME_MIN:int = 10;
      // What passes tests when a Find search leaves the pills out.
      private static const NO_PILLS:Array = [];
      private var findWait:int = 0;
      // Name, game tab and maker from the maker list. Asked once per visit.
      private var catalog:Array = null;
      // The name of the tab a tile click is heading for, for the Loading line and the hint.
      private var jumpTab:String = "";
      // The game's category ring for this palette show, by iCategoryIndex. Each entry
      // is {index, name, count, locked, twin}; ringList holds the same entries in index
      // order. The names are the game's own text and are only shown. A tile click
      // sends the difference of two reported indices, never a counted or named step.
      // The table is emptied when the palette hides and when the game reports
      // another name at a known index (it built another ring).
      private var ring:Object = {};
      private var ringList:Array = [];
      // True once a lap came back to its start, so the table holds the whole ring.
      private var ringClosed:Boolean = false;
      // The lap under way: {start, startName, from, steps, seen}. null when none.
      private var lap:Object = null;
      // getTimer() of the lap's last step, for the stall guard in checkLoadingCap.
      private var lapAt:int = 0;
      // A lap is due: the palette was just shown, or the game built another ring.
      private var lapWanted:Boolean = false;
      // Laps started since the palette was shown. LAP_SHOW_CAP bounds them.
      private var lapsThisShow:int = 0;
      // True while lapSend's loop is inside the game call. A landing delivered inside
      // it asks the loop for the next step, so a lap never nests one call per tab.
      private var lapSending:Boolean = false;
      private var lapMore:Boolean = false;
      // The index the ring probe was sent from, or -1 (probeRing). The open tab and
      // both its neighbors carried one name, so names cannot tell a ring of one tab
      // from tabs that share a name. One +1 can: the same index answers, or another.
      private var probeAt:int = -1;
      private var probeName:String = "";
      // Part lists handed over after a category call returned (sendCategory). The
      // probe reads it to learn whether the game answered inside the call.
      private var heldCount:int = 0;
      // True while such a list is handled: it arrived inside the category call.
      private var heldFromCall:Boolean = false;
      // The palette was hidden by a list that arrived inside a category call. That
      // is the game's answer to a step, not the player closing the palette.
      private var hidInCall:Boolean = false;
      // The first tab seen under each name in this palette show: {name: index}. A
      // later tab of that name is a twin (its ring entry says so).
      private var ringFirst:Object = {};
      // The ring index a part was last listed at in this palette show, by form id
      // and by cleaned name. Written for every built tab and, during the lap, for a
      // twin, so a part on the second of two tabs that share a name is found on
      // its own tab. Emptied with the ring table.
      private var idxByForm:Object = {};
      private var idxByPart:Object = {};
      // The index a waiting retry was heading for (retryJump), or -1.
      private var retryIdx:int = -1;
      // The last PartEntries had the palette shown.
      private var paletteShown:Boolean = false;
      // The command in flight. "" when the game may update the visible session,
      // "show" for a category the player asked to see, "use" for a part whose
      // native category is being opened without moving the window.
      private var cmdKind:String = "";
      // Bumped whenever a command starts or is cancelled, so a reply that arrives
      // after that cannot place or preview.
      private var cmdGen:int = 0;
      // The generation the command in flight was started with.
      private var cmdAt:int = 0;
      // Native index and name the command is heading for.
      private var cmdIndex:int = -1;
      private var cmdName:String = "";
      // Form id a UsePart command will select or place, and whether it places.
      private var cmdForm:String = "";
      private var cmdPlace:Boolean = false;
      // Native index the command left, so one echo of that tab is not the landing.
      private var cmdFrom:int = -1;
      private var cmdEcho:int = 0;
      // Index of a UsePart that a newer UsePart replaced. Its reply is stored and
      // does not place.
      private var cmdPrev:int = -1;
      // Ring indices of UsePart commands that a newer command replaced. A late
      // reply for one of them must not place, preview, or replace the window.
      private var cmdStale:Object = {};
      // Category changes Horizon has sent since this palette show opened. Probe
      // only: 0 on the first list means Horizon had not touched the ring yet.
      private var catsThisShow:int = 0;
      // The last ring a lap read to its end. A later Add reuses it when the open
      // tab, its neighbors, and its part counts still match, so the category bar
      // is not walked again. A narrowed or renamed ring does not match.
      private var savedRing:Object = null;
      // Saved row waiting for the part menu once its UsePart selection lands.
      private var menuForm:String = "";
      private var menuRow:Object = null;
      // True after a UsePart until the player shows a category or the palette
      // hides. The game stays on the destination category; the window does not.
      private var sessionHold:Boolean = false;
      // The category name the game last reported. tabName stays the name the
      // window is showing while sessionHold is true.
      private var nativeName:String = "";
      // Part count of the first list of this palette show, for the probe line.
      private var openParts:int = -1;
      private var openIndex:int = -1;
      // Native index the window is held away from, or -1.
      private var holdIndex:int = -1;
      // Part count and locked count of the open tab, from the last PartEntries.
      private var tabCount:int = 0;
      private var tabLocked:int = 0;
      // True only while sendCategory's one offset is inside the game call. PartEntries
      // that arrive before it returns are the same jump, and only the last is built.
      private var jumpBurst:Boolean = false;
      private var jumpHeld:Object = null;
      private var jumpName:String = "";
      // iCategoryIndex a tile click is heading for. -1 when no click is under way.
      private var jumpIdx:int = -1;
      // iCategoryIndex of the tab the click left, so an echo of that tab is not
      // taken for a landing.
      private var jumpFromIdx:int = -1;
      private var jumpEchoes:int = 0;
      // The click already took its one retry: a fresh lap, then the exact name.
      private var jumpRetried:Boolean = false;
      // The exact tab name to open when that lap ends. Empty when no retry waits.
      private var retryTab:String = "";
      // A short note in the parts panel when a click could not reach its tab.
      // It stays until the player picks again or moves to another tab.
      private var jumpHint:String = "";
      private var jumpHintAt:String = "";
      // The tab each part was listed on this visit, by its cleaned name. A search
      // jump uses it before the maker list's base tab.
      private var tabByPart:Object = {};
      // The tab the game last listed a form id on. Two parts can share a name (port and
      // starboard pairs), so a part is looked up by its form id, not by its name.
      private var tabByForm:Object = {};
      // The part the player is looking at: {formId, name, key, source, row}. Written by
      // notePick; read by assignTarget.
      private var picked:Object = null;
      // The last savedNamed answer and what it was asked for.
      private var savedNamedKey:String = "";
      private var savedNamedRows:Array = null;
      // Every part a part list has shown: lowercase name -> {name, tab}. Find with
      // every category searches this as well as the maker list, so parts the maker
      // list has no name or tab for (other plugins' parts) are found too.
      private var seenParts:Object = {};
      private var seenCount:int = 0;
      // The player's own makers (makers_user.json). null until the plugin has them.
      private var userMakers:Array = null;
      // The category grid's tiles, rebuilt only when a category input changes.
      private var tileGen:int = 0;
      private var tileCache:Array = null;
      private var tileKey:String = "";
      private var landName:String = "";
      private var colsPop:HsbColumns;
      // The header of the parts with no tag when the list groups by tag.
      internal static const NO_TAG:String = "No tag";

      private var sortCol:String = "";
      private var sortDesc:Boolean = false;
      private var makerChip:String = "";
      private var dirty:Boolean = true;
      private var fedSig:String = "";
      private var fedCount:int = -1;
      private var fedHead:Number = 0;
      private var fedTail:Number = 0;
      private var nativeSelNum:Number = 0;
      // The game list object the change listener is attached to. A new list rebinds.
      private var watchedList:Object = null;
      // True while syncList is reading the game list, so its own rewrite cannot re-enter.
      private var syncing:Boolean = false;
      private var fedEmpty:Boolean = false;
      private var hoverId:String = "";
      // Time step (hsb.frame()) the hovered row changed; -1 once the dwell was decided.
      private var hoverAt:int = -1;
      // The row the Selected Module card was last told to describe (previewMoved): a
      // saved row's list id and form id, or "" for none.
      private var previewShown:String = "";
      private var listTop:Number = 0;
      private var listH:Number = 0;
      // List graphics sit on their own sprite so a wheel or a hover can clear the
      // rows without wiping the header. paintedFull is true only after a full paint.
      private var listInk:Sprite;
      // TYPE + MAKER on a tab with one named type opens that type until the player
      // closes it. The key is set while the list is rebuilt; "" when the rule is off.
      private var soleTypeKey:String = "";
      private var paintedFull:Boolean = false;
      private var listDirty:Boolean = false;
      private var chromeHits:int = 0;
      private var chipPool:Array;
      private var chipUsed:int = 0;
      private var gridPaintW:Number = 0;
      private var gridPaintPad:Number = 0;
      private var gridViewTop:Number = 0;
      private var gridTileW:Number = 0;
      private var gridTileH:Number = 0;
      private var gridHintY:Number = 0;
      private var pitch:Number = 37;
      private var unchecked:int = 0;
      // The player's own categories are asked for once per visit.
      private var catsAsked:Boolean = false;
      // The custom-category text the plugin last accepted, so an unchanged list is
      // not sent again. null until the first save.
      private var catsSent:String = null;
      private var customNames:Array = [];
      private var horizonCat:String = "";
      // Part lists the game has shown, by game tab, this visit and from parts_cache.txt:
      // {"stat":name, "rows":[{id, name, stat1, variants, disabled}], "byId":{id: index}}.
      // The list and Find read them, so a category opens with no game call.
      private var partCache:Object = {};
      private var partCacheTabs:Array = [];
      private var partCacheAsked:Boolean = false;
      private var partCacheN:int = 0;
      // Form ids already sent to the maker lookup for the saved lists, so each is asked once.
      private var poolAsked:Object = {};
      // On the open game tab: rows the game shows dimmed (bDisabled), and saved parts of
      // this tab that the game did not list this time. Counted once per part list.
      private var lockedNow:int = 0;
      private var notOffered:int = 0;
      // The last form id a click could not find in the game list; the list is fed again
      // once for it. Cleared when a new part list arrives.
      private var missId:String = "";
      // Shown rows that sit inside a closed group, from the last rebuild.
      private var closedRows:int = 0;
      // Shown rows in the Unsorted group, and rows the player moved to another category
      // (listed there, not hidden), from the last rebuild of the game tab.
      private var unsortedShown:int = 0;
      private var movedAway:int = 0;
      private var movedAwayAll:int = 0;
      // The last part-list summary logged (debugging only), so only a change is logged.
      private var viewNoted:String = "";
      private var findCapNoted:String = "";
      // The warning of the last pin press that was refused because a pills bar is
      // full; "" after a press that changed a pin. Set by togglePin for the open menu.
      internal var pinNotice:String = "";
      // The pill maker list and the state it was built from (S-4).
      private var pillMakers:Array = null;
      private var pillMakersKey:String = "";
      // Bumped when a maker name can change: a stored maker answer, a rename, a maker added
      // or removed. Part of the pill maker list key.
      private var makerGen:int = 0;
      // Bumped when the plugin answered for a part's maker, type, tag or category.
      private var formGen:int = 0;
      // Parts of other tabs listed under the open tab's own while a pill that names
      // parts on more than one tab is on (pillReach). reachPool is every saved row of
      // the other tabs as a list row, and reachMemo the rows the pills now on keep
      // ({rows, total, unsure}); each is built again only when its key changed, so
      // a preview, which builds the list again, tests no part twice.
      private static const REACH_CAP:int = 200;
      private var reachPool:Array = null;
      private var reachPoolKey:String = "";
      private var reachMemo:Object = null;
      private var reachKey:String = "";
      private var reachCountKey:String = "";
      private var reachCountN:int = 0;
      // What the list holds now: rows listed, rows found, and listed rows a pill
      // could not check yet.
      private var reachShown:int = 0;
      private var reachTotal:int = 0;
      private var reachUnsure:int = 0;
      // True when the open tab's maker request came before the plugin had read its
      // maker files. lateMakers asks once more and clears it.
      private var makersLate:Boolean = false;
      // A game tab shown from the saved list. Empty while the game's own tab is shown.
      private var browseTab:String = "";
      // Why the saved view of browseTab is empty, when a jump to it could not be made.
      private var browseNote:String = "";
      // A saved row was clicked: on landing it is placed, as a click on a game row is.
      // Kept apart from the jump fields, which the landing clears first.
      private var landFormId:String = "";
      private var landPlace:Boolean = false;
      private var naming:String = "";
      private var nameText:String = "";
      private var gridFocus:int = -1;
      // How many category rows fit in the card. Set while the grid is painted.
      private var gridVis:int = 4;
      private static const CLEAN_MEMO_CAP:int = 4096;
      // Rows kept per game tab in the saved part lists; the plugin uses the same cap.
      private static const PART_CACHE_ROWS:int = 2048;
      // Category-grid labels, created once and reused. The holder is taken off the
      // card before a wipe so the wipe does not throw the fields away.
      private var gridHold:Sprite = null;
      private var gridPool:Array = null;
      // ALL CATEGORIES pins and the alphabetical order: caches rebuilt only when the
      // tiles or the pins change, never per frame.
      private var gridSortCache:Array = null;
      private var gridSortKey:String = "";
      private var pinShowCache:Array = null;
      private var pinShowKey:String = "";
      private var pinFields:Array = null;
      private var gridLang:String = "";
      // Parts-list labels, reused across paints. One pool per role, so a row
      // only gets new text and color. The holder is taken off the card before
      // a wipe, as gridHold is.
      private var rowHold:Sprite = null;
      private var rowPool:Object = {};
      private var rowUsed:Object = {};
      // One field that only measures chip text. Never added to the card.
      private var measureTf:TextField = null;
      private var pillMeasure:TextField = null;
      // cleanText reads the game's text through one field and keeps the result.
      private var cleanTf:TextField = null;
      private var cleanMemo:Object = {};
      private var cleanMemoN:int = 0;
      // The category a click is waiting on. Set when the offset is sent, cleared
      // when the list for the new category is built or the click is given up.
      private var loadingTab:String = "";
      private var loadingAt:int = 0;
      private var gridTitle:TextField = null;
      private var gridCount:TextField = null;
      private var gridHint:TextField = null;
      private var gridUnsorted:TextField = null;
      private var lastPaint:int = -1;
      private var columnPreview:Array = null;
      private var makerRest:Array = [];

      public function HsbBrowser(param1:HsbKit, param2:HorizonShipBuilder)
      {
         super(param1,"HsbBrowser");
         // The ship editor's under-the-pointer test treats a topmost object that is
         // not a button as the ship, so a held part snaps to whatever sits under the
         // parts window. Vanilla list rows are buttons because the list adds mouse
         // handlers. Horizon rows take no mouse listener, so the browser itself
         // answers that test. The hand cursor stays off, the card is unchanged, and
         // presses still come from the DLL feed.
         this.buttonMode = true;
         this.useHandCursor = false;
         this.hsb = param2;
         this.rows = [];
         this.ring = {};
         this.ringList = [];
         this.makerByForm = {};
         this.typeByForm = {};
         this.subByForm = {};
         this.catByForm = {};
         this.classByForm = {};
         this.seen = {};
         this.statLabels = {};
         this.statPct = {};
         this.flat = [];
         this.shownRows = [];
         this.leaves = [];
         this.open = {};
         this.findShut = {};
         this.boxW = builtWidth(param1.lrg);
         this.boxH = 846;
      }

      // A repaint request also arms the hub's short settle, which paints it on the next frame.
      internal function invalidate():void
      {
         this.dirty = true;
         this.listDirty = false;
         if(this.hsb != null) { this.hsb.settle(); }
      }

      // Purpose: ask for a list-only repaint. Wheel and hover use this so the
      //    header and strip TextFields stay, and wipe() is not called.
      // Inputs: none. Outputs: listDirty, unless a full paint is already pending.
      // Dependencies: settle. Not a timer.
      internal function invalidateList():void
      {
         if(this.dirty) { return; }
         this.listDirty = true;
         if(this.hsb != null) { this.hsb.settle(); }
      }

      // ---- data ----------------------------------------------------------------------------

      // Purpose: name the rows whose form ids the once-per-open index did not already name.
      // Inputs: this.rows, each with a decimal form id. Outputs: makerByForm entries
      //    "id -> maker" for a map hit or a manufacturer keyword. An empty reply is
      //    not stored. assignMakers then tries the tab bracket, the leading brand,
      //    and only then Unsorted.
      // Dependencies: the native hsbDll on the menu's BGSCodeObj. The document forwarder
      //    is void, so this calls the native function and keeps its return. Every part
      //    list asks, including a later tab and a list that grew. A nested form id, such
      //    as a variant row carried inside the entry, is asked too. Not per frame, and a
      //    click does not ask again. At most 512 new ids.
      private function collectFormIds(param1:Object, param2:Array, param3:Object, param4:int):void
      {
         if(param1 == null || param4 > 2 || param2.length >= 512) { return; }
         try
         {
            if(param1.uFormID != null)
            {
               // A nested entry has no name of its own, so only a form id is asked.
               var id:String = formText(param1.uFormID);
               if(id.length > 0 && param3[id] == null && (this.makerByForm[id] == null || this.typeByForm[id] == null || this.catByForm[id] == null))
               {
                  param3[id] = true;
                  param2.push(id);
               }
            }
            var key:String;
            for(key in param1)
            {
               var child:* = param1[key];
               if(child is Array)
               {
                  var i:int = 0;
                  while(i < int(child.length) && param2.length < 512)
                  {
                     this.collectFormIds(child[i], param2, param3, param4 + 1);
                     i++;
                  }
               }
            }
         }
         catch(err:Error)
         {
         }
      }

      // Purpose: ask the plugin for the maker, type, tag and category of parts.
      // Inputs: rows (the open tab's rows when null). Outputs: makerByForm, typeByForm,
      //    subByForm and catByForm entries for every id the plugin answered. The
      //    plugin answers each asked id once, with an empty maker when nothing names
      //    the part, so an id is not asked again in this visit and the tab bracket and
      //    the leading brand still get a turn. It answers nothing before it has read
      //    its maker files, and it may answer only the ids already cached. makersLate
      //    then asks the open tab once more (lateMakers), including after the plugin
      //    pokes hsbMakers.
      // Dependencies: hsbDll "makers", collectFormIds. At most 512 ids per call. Runs
      //    once per built part list, not per frame. No file is opened here.
      // Author: Moragar. Last modified: 2026-12-28.
      private function askMakers(param1:Array = null):void
      {
         var src:Array = param1 != null ? param1 : this.rows;
         if(src == null || src.length == 0) { return; }
         if(this.makerByForm == null) { this.makerByForm = {}; }
         if(this.typeByForm == null) { this.typeByForm = {}; }
         if(this.subByForm == null) { this.subByForm = {}; }
         if(this.catByForm == null) { this.catByForm = {}; }
         var ask:Array = [];
         var seen:Object = {};
         var i:int = 0;
         while(i < src.length && ask.length < 512)
         {
            var id:String = String(src[i].id);
            if(id.length > 0 && seen[id] == null && (this.makerByForm[id] == null || this.typeByForm[id] == null || this.catByForm[id] == null))
            {
               seen[id] = true;
               // The form id is the load-order-safe key. The cleaned name is the
               // exact-name key, and only for this row. A nested id has no name of its own.
               // A row with a name key (no usable form id) is looked up by this name
               // alone, so it is the same text the Assign line stores (partName).
               var clean:String = this.partName(src[i]);
               ask.push(clean.length > 0 ? id + "\t" + clean : id);
            }
            this.collectFormIds(src[i].raw, ask, seen, 0);
            i++;
         }
         if(ask.length == 0) { return; }
         var host:Object = this.hostObj();
         var code:Object = null;
         try { code = host != null ? host["BGSCodeObj"] : null; } catch(err:Error) { code = null; }
         var fn:Function = code != null ? code["hsbDll"] as Function : null;
         if(fn == null) { return; }
         var back:* = null;
         try { back = fn.call(code, "makers", ask.join("\n")); } catch(err:Error) { back = null; }
         if(back == null) { return; }
         var lines:Array = String(back).split("\n");
         var answered:int = 0;
         var n:int = 0;
         while(n < lines.length)
         {
            var bits:Array = String(lines[n]).split("\t");
            if(bits.length >= 2 && String(bits[0]).length > 0)
            {
               // "Unsorted" is the name of the group for parts with no maker. As a
               // maker it would keep the tab bracket and the leading brand from naming
               // the part, so it is stored as none.
               var maker:String = String(bits[1]);
               if(maker == "Unsorted") { maker = ""; }
               this.makerByForm[String(bits[0])] = maker;
               this.typeByForm[String(bits[0])] = bits.length >= 3 ? String(bits[2]) : "";
               this.subByForm[String(bits[0])] = bits.length >= 4 ? String(bits[3]) : "";
               this.catByForm[String(bits[0])] = bits.length >= 5 ? String(bits[4]) : "";
               // The sixth field is the class letter read with the maker ask.
               // A missing or empty field leaves the part unchecked.
               if(bits.length >= 6 && this.classLetter(String(bits[5])))
               {
                  if(this.classByForm == null) { this.classByForm = {}; }
                  if(this.classByForm[String(bits[0])] == null) { this.classByForm[String(bits[0])] = String(bits[5]); }
               }
               answered++;
               // The maker groups and the maker pill follow a named part only.
               if(maker.length > 0) { this.makerGen++; }
            }
            n++;
         }
         if(answered > 0) { this.formGen++; }
         // Nothing came back for the open tab: the plugin has not read its maker
         // files yet. The tab is asked once more when it has.
         // An empty reply, or a reply that left an asked id unanswered, means
         // the maker files or the job-thread cache are not ready for every id.
         // Those ids stay unanswered, so the next ask can fill them.
         if(param1 == null)
         {
            var waiting:Boolean = answered == 0;
            var w:int = 0;
            while(!waiting && w < ask.length)
            {
               var askId:String = String(ask[w]).split("\t")[0];
               if(askId.length > 0 && this.makerByForm[askId] == null) { waiting = true; }
               w++;
            }
            if(waiting) { this.makersLate = true; }
         }
      }

      // Purpose: the plugin's one-shot notice that the maker cache, or a queued
      //    fill, is ready. Asks again only while makersLate is set.
      // Inputs: none. Outputs: lateMakers, which clears makersLate before it asks,
      //    so a second notice does not loop.
      // Dependencies: lateMakers. Called from HorizonShipBuilder.makers.
      internal function makersReady():void
      {
         this.lateMakers();
      }

      // Purpose: ask the open tab's makers once more when the first ask came before
      //    the plugin had read its maker files, so the parts are not left in the
      //    Unsorted group until another tab is opened.
      // Inputs: none. Outputs: one more askMakers and one regroup, once. The game
      //    list is fed again only when the regroup moved a row (shownOrder).
      // Dependencies: makersRead (the plugin's "makerlist" reply is empty until the
      //    files are read), askMakers. Called when the game sends a module card
      //    (learn), and when the plugin pokes hsbMakers after the cache or a
      //    queued fill is ready. Nothing polls for it.
      // Author: Moragar. Last modified: 2026-12-28.
      private function lateMakers():void
      {
         if(!this.makersLate || this.lap != null || this.data == null) { return; }
         this.makersLate = false;
         var before:String = this.shownOrder();
         this.askMakers();
         this.assignMakers();
         this.noteSeenMakers();
         this.tileGen++;
         this.rebuild();
         // A feed can preview a part, so the game list is fed only when a row moved.
         if(this.shownOrder() != before) { this.refeed(); }
         this.invalidate();
         this.hsb.note("MAKERS asked again, the maker files are read");
      }

      // Purpose: take one part list from the game.
      // Inputs: the PartEntries or UpgradeEntries payload.
      // Outputs: the ring table entry for the open tab. While a lap or a tile click is
      //    under way the landing is only a step: no rows, no maker request, no feed.
      //    Otherwise the rows, makers, groups, the game list feed and the selection
      //    are built for this tab, once. An Upgrade Ship list (bIsUpgradeMode) is
      //    always built, from every entry the game sent, and is never a step. The
      //    first Add Parts list after it, in the same palette show, asks for a lap
      //    when the ring was not read to its end.
      // Dependencies: noteRing, startLap, lapStep, jumpLanding, retryJump, upgradeList,
      //    noteUpgrade. Runs once per list the game sends. Not per frame.
      // Author: Moragar. Last modified: 2026-12-12.
      internal function onParts(param1:Object):void
      {
         // Several PartEntries can arrive inside one category offset. Keep the last
         // and build it once, after the game call returns.
         if(this.jumpBurst)
         {
            this.jumpHeld = param1;
            return;
         }
         this.data = param1;
         // Vanilla Update runs before this handler and selects the start row while
         // the list is visible, so that row is the preview the game just made.
         if(Boolean(param1.bShowWidget)) { this.noteNativePreview(); }
         if(!Boolean(param1.bShowWidget))
         {
            this.previewId = "";
            this.nativePreviewId = "";
            this.nativeSel = "";
            this.nativeSelNum = 0;
            this.endKeys("hidden");
            this.dropCommand();
            this.hidePalette();
            this.invalidate();
            return;
         }
         // The game builds one category ring per palette show (the module selected on
         // the ship narrows it), so a show starts the table over and asks for a lap.
         var shownNow:Boolean = !this.paletteShown;
         this.paletteShown = true;
         var wasUpgrade:Boolean = this.upgrade;
         this.upgrade = Boolean(param1.bIsUpgradeMode);
         if(shownNow)
         {
            this.sessionHold = false;
            this.holdIndex = -1;
            this.catsThisShow = 0;
            this.cmdStale = {};
            this.dropCommand();
            this.clearRing();
            this.lapWanted = !this.upgrade;
            // A new show gets its laps back, so closing the palette while it scans
            // never uses them up. Only a hide the game sent inside a category call
            // keeps the count: a game that hid the palette on every step could not
            // start lap after lap.
            if(!this.hidInCall) { this.lapsThisShow = 0; }
            this.hidInCall = false;
         }
         this.inParts = true;
         var raw:String = String(param1.sCategoryName);
         var wasTab:String = this.tabName;
         // The game's category. The window keeps its own name while a part is
         // being used from another tab (sessionHold).
         this.nativeName = this.cleanText(raw);
         var hold:Boolean = this.sessionHold || this.cmdKind == "use";
         if(!hold)
         {
            this.tabName = this.nativeName;
            if(this.tabName != wasTab)
            {
               this.movedSel = "";
               this.endKeys("tab");
            }
            this.tabId = HsbPillModel.tabKey(raw);
         }
         // The column name belongs to the list on screen. A held window keeps the
         // name it was showing; the game's list is recorded either way.
         if(!hold)
         {
            this.statName = this.cleanText(param1.sStatName1);
            this.statId = HsbPillModel.columnId(String(param1.sStatName1)).toLowerCase();
            if(this.statId.length == 0) { this.statId = "stat1"; }
         }
         var list:Array = param1.aPartList as Array;
         // The Upgrade Ship list is the game's own list for one system. Nothing of the
         // Add Parts view may stand in for it, narrow it or hold it back (upgradeList).
         if(this.upgrade) { this.upgradeList(shownNow || !wasUpgrade || this.tabName != wasTab); }
         else if(wasUpgrade)
         {
            // Back on an Add Parts list: a Find typed for the upgrades was for that list.
            if(this.dropFind()) { this.hsb.note("PARTS upgrade left, Find emptied"); }
            // The palette was not hidden in between, so no show asked for a lap, and
            // the ring was not read to its end: one lap is asked for now.
            if(!shownNow && !this.ringClosed) { this.lapWanted = true; }
         }
         if(!this.upgrade)
         {
            this.catIndex = int(param1.iCategoryIndex);
            var lockedHere:int = 0;
            var q:int = 0;
            while(list != null && q < list.length) { if(list[q] != null && Boolean(list[q].bDisabled)) { lockedHere++; } q++; }
            this.tabCount = list != null ? list.length : 0;
            this.tabLocked = lockedHere;
            if(shownNow)
            {
               this.openIndex = this.catIndex;
               this.openParts = this.tabCount;
               if(this.hsb.debugging)
               {
                  var nextName:String = param1.sNextCategoryName != null ? this.cleanText(param1.sNextCategoryName) : "";
                  var prevName:String = param1.sPrevCategoryName != null ? this.cleanText(param1.sPrevCategoryName) : "";
                  this.hsb.note("CATEGORIES open index=" + this.catIndex + " parts=" + this.tabCount + " locked=" + lockedHere + " next=" + (nextName.length > 0 ? 1 : 0) + " prev=" + (prevName.length > 0 ? 1 : 0) + " catsent=" + this.catsThisShow);
               }
            }
            // The ring table takes the game's own report: this index has this name. A
            // known index under another name means the game built another ring, so
            // the table starts over and one more lap is asked for.
            if(!this.noteRing(this.catIndex,this.nativeName,this.tabCount,lockedHere))
            {
               // A rename while a part is being used, or while the window is held on
               // another tab, is recorded. The visible session is left alone, and the
               // lap waits until that command has finished.
               if(this.hsb.debugging) { this.hsb.note("CATEGORIES ring renamed index=" + this.catIndex + " now=" + this.nativeName + " during=" + (this.cmdKind.length > 0 ? this.cmdKind : (this.sessionHold ? "hold" : "view"))); }
               this.endLap("ring changed");
               this.savedRing = null;
               this.clearRing();
               this.noteRing(this.catIndex,this.nativeName,this.tabCount,lockedHere);
               this.lapWanted = true;
            }
            // The ring probe's +1 reached another index: the tabs share a name, and
            // the lap goes on from here.
            if(this.probeAt >= 0 && this.lap == null && this.jumpIdx < 0 && this.catIndex != this.probeAt) { this.lapFromProbe(); }
            // The lap builds no rows, so a twin's parts are noted now.
            if(this.lap != null) { this.noteTwinParts(list); }
         }
         this.seedCategories();
         // A landing of the lap, or of a tile click, is a step and not a tab to show.
         // The next step was sent; the tab it ends on is the one that gets built. A
         // landing that came inside that call has already been built.
         if(this.lap != null)
         {
            // The lap builds no window, and it does record each tab's parts so a
            // stale parent name can be matched to the live tab that lists them.
            this.noteNative(list);
            if(this.lapStep()) { this.inParts = false; this.invalidate(); return; }
            // The lap ended on this tab. A click that was waiting for it goes on.
            if(this.retryJump()) { this.inParts = false; this.invalidate(); return; }
         }
         else if(this.jumpLanding()) { this.inParts = false; this.invalidate(); return; }
         else if(this.lapWanted && this.cmdKind != "use")
         {
            if(this.restoreRing()) { this.lapWanted = false; }
            else if(this.startLap()) { this.inParts = false; this.invalidate(); return; }
         }
         // A part pick, or a refresh of the category the game was left on, fills the
         // catalog and does not replace the window. The player moving the category
         // (Q / T) is a different index with no command in flight, and that list is shown.
         if(!this.upgrade && this.keepSession())
         {
            this.noteNative(list);
            // A reply for a category a newer pick replaced is stored and then
            // ignored. The game is treated as still on the command in flight,
            // or on the category the window is holding.
            if(this.cmdStale[this.catIndex] == true && this.catIndex != this.cmdIndex && this.catIndex != this.holdIndex)
            {
               this.catIndex = this.cmdKind == "use" ? this.cmdIndex : this.holdIndex;
               this.inParts = false;
               this.invalidate();
               return;
            }
            if(this.cmdKind == "use") { this.finishUse(list); }
            this.inParts = false;
            this.invalidate();
            return;
         }
         if(this.sessionHold)
         {
            this.sessionHold = false;
            this.holdIndex = -1;
            this.tabName = this.nativeName;
            this.tabId = HsbPillModel.tabKey(this.nativeName);
         }
         // This list is the one that gets built, so the click is no longer waiting.
         this.clearLoading();
         // The hint belongs to the tab the click stopped on. Moving on drops it.
         if(this.jumpHint.length > 0 && this.jumpIdx < 0 && this.tabName != this.jumpHintAt) { this.jumpHint = ""; }
         var built:Array = [];
         var i:int = 0;
         while(list != null && i < list.length)
         {
            var e:Object = list[i];
            if(e != null && e.uFormID != null)
            {
               var name:String = String(e.text);
               // Search and pills match on the cleaned name. The list's raw text can be a $ key
               // or carry markup. The maker list and the keyword read use the form id.
               // A leading brand on this name is only the fallback when both are empty.
               var partKey:String = this.cleanText(name).toLowerCase();
               // The row's id: the form id, or a name key when the game gave none (entryId).
               var rowId:String = this.entryId(e);
               built.push({"id":rowId,"name":name,"key":partKey,"raw":e,"stat1":Number(e.iStat1),"variants":int(e.iVariants),"disabled":Boolean(e.bDisabled),"order":i});
               if(!this.upgrade)
               {
                  this.tabByForm[rowId] = this.nativeName;
                  this.idxByForm[rowId] = this.catIndex;
                  if(partKey.length > 0)
                  {
                     this.tabByPart[partKey] = this.nativeName;
                     this.idxByPart[partKey] = this.catIndex;
                     if(!this.seenParts.hasOwnProperty(partKey)) { this.seenCount++; }
                     this.seenParts[partKey] = {"name":this.cleanText(name),"tab":this.nativeName,"maker":"","id":rowId};
                  }
               }
            }
            i++;
         }
         this.rows = built;
         if(!this.upgrade)
         {
            // The saved lists are read once per visit; this landing is merged into them.
            this.askPartCache();
            // What the game left out or dimmed, before this list is merged in: dimmed rows
            // need a skill or credits, and a saved part of this tab that the game did not
            // list is gated by level, the ship technician, or the selected module.
            this.countGated(built);
            this.notePartCache(this.tabName,this.statName,built);
            // The game's own list for the saved tab arrived, or the game moved to another
            // tab (Q / T, the carousel), so the live list is shown.
            if(this.browseTab == this.tabName || (this.browseTab.length > 0 && this.tabName != wasTab)) { this.browseTab = ""; this.browseNote = ""; }
         }
         // Tile counts and the active tile follow this list.
         this.tileGen++;
         this.askMakers();
         this.tabMaker = makerFromCategory(this.tabName);
         this.assignMakers();
         this.noteSeenMakers();
         this.applyColumnDefaults();
         var start:int = int(param1.iStartingIndex);
         var startRow:Object = list != null && start >= 0 && start < list.length ? list[start] : null;
         // A refresh of the list already on screen (a preview, a feed, the same tab
         // sent again) keeps the part the player picked and the scroll they left.
         // A new show or another tab starts on the game's own row and at the top.
         var sameList:Boolean = !shownNow && this.tabName == wasTab && this.upgrade == wasUpgrade;
         var kept:String = this.selId;
         if(sameList && kept.length > 0 && this.rowById(kept) != null)
         {
            this.previewId = kept;
            this.nativeSel = kept;
            this.nativeSelNum = formNum(kept);
         }
         else
         {
            this.previewId = this.entryId(startRow);
            this.selId = this.previewId;
            this.nativeSel = this.previewId;
            this.nativeSelNum = formNum(this.previewId);
            // The row the game starts a new list on is the part it previews.
            if(this.selId.length > 0) { this.notePick(this.selId,"start"); }
         }
         this.fedSig = "";
         this.fedCount = -1;
         // Find hits from every category are the same list on any tab: a pick that
         // opened this tab leaves the results where the player was reading them.
         // The same list sent again does the same: a click in an open group must
         // not jump the list back to the top.
         if(!this.findListed() && !sameList) { this.scroll = 0; }
         this.missId = "";
         this.rebuild();
         this.noteView();
         this.noteUpgrade(list);
         this.refeed();
         // A refresh of the list already on screen keeps the scroll. Scrolling the
         // kept pick into view would yank its type bucket to the top whenever the
         // player had scrolled that pick off the top of the list.
         if(!sameList) { this.ensureVisible(this.selId); }
         this.selectLanded();
         this.invalidate();
         this.inParts = false;
         // The game list just changed. Read the selection here, not on a later frame.
         this.syncList();
         // The Selected Module card's ASSIGN follows the part list (assignTarget).
         this.hsb.mark("Module");
      }

      // ---- the Upgrade Ship list ------------------------------------------------------------

      // The Upgrade list's groups keep their own open flags under this prefix, apart
      // from the Add Parts groups of the same makers (groupKey).
      private static const UPGRADE_GROUP:String = "up:";

      // Purpose: make the browser show the Upgrade Ship list as the game sent it.
      // Inputs: true when the list is a new one: the palette was just shown, the list
      //    before it was an Add Parts list, or the game named another system.
      // Outputs: what belongs to the Add Parts view is put away, so it can neither
      //    stand in for the upgrades nor narrow them: a saved tab or a custom category
      //    in view, the category grid and its maker chip, a lap or a tile click under
      //    way, and a pick that waited for its tab (it would be selected, or applied,
      //    in this list). For a new list the Find text is emptied too (dropFind): it
      //    was typed for another list. Find's scope is left as the player set it and
      //    is not used here (findEverywhere). Pills stay: a pill is on only by the
      //    player's own press, the status line counts what it hides and Clear turns
      //    it off. One log line names what was put away (fixed words only).
      // Dependencies: endLap, clearJump, endKeys, dropFind. Called from onParts for an
      //    upgrade list only, before its rows are built. Not per frame.
      // Author: Moragar. Last modified: 2026-12-12.
      private function upgradeList(param1:Boolean):void
      {
         var left:Array = [];
         if(this.lap != null || this.jumpIdx >= 0) { left.push("scan"); }
         this.endLap("upgrade");
         this.clearJump();
         this.jumpHint = "";
         this.lapWanted = false;
         this.probeAt = -1;
         if(this.landFormId.length > 0 || this.landName.length > 0) { left.push("pick"); }
         this.landFormId = "";
         this.landName = "";
         this.landPlace = false;
         if(this.browseTab.length > 0) { left.push("saved tab"); }
         this.browseTab = "";
         this.browseNote = "";
         if(this.horizonCat.length > 0) { left.push("category"); }
         this.horizonCat = "";
         if(this.grid || this.makerChip.length > 0) { left.push("grid"); }
         this.grid = false;
         this.gridFocus = -1;
         this.makerChip = "";
         if(param1 && this.dropFind()) { left.push("find"); }
         this.movedSel = "";
         this.endKeys("upgrade");
         if(left.length > 0) { this.hsb.note("PARTS upgrade put away " + left.join(",")); }
      }

      // Purpose: empty the Find text where the list it was typed for is gone: a new
      //    Upgrade Ship list, and the first Add Parts list after the upgrades. Find
      //    never crosses between the two, so neither opens narrowed by the other's.
      // Inputs: none. Outputs: true when there was a text or the field was being
      //    typed in; the text, its results and the typing are then ended. The caller
      //    builds the list next, so nothing is rebuilt or fed here.
      // Dependencies: stopFind. Called from onParts only. Not per frame.
      // Author: Moragar. Last modified: 2026-12-12.
      private function dropFind():Boolean
      {
         if(this.findText.length == 0 && this.findShown.length == 0 && !this.findOn) { return false; }
         this.findText = "";
         this.findShown = "";
         this.findWait = 0;
         if(this.findOn) { this.stopFind(); }
         return true;
      }

      // Purpose: one log line per Upgrade Ship list, so a list the game made short can
      //    be told from one Horizon narrowed without a debugger.
      // Inputs: the game's entry array. Outputs: one note when the line differs from
      //    the last one: the game's category name, how many entries the game sent
      //    (game), how many became rows (listed; an entry with no form id is not a
      //    row), how many pass the pills and Find (shown), how many of those sit in
      //    closed groups, how many pills are on, and whether Find is. Counts only.
      // Dependencies: rows, shownCount, closedRows, viewNoted. Called from onParts
      //    after the list is built; does nothing for an Add Parts list. Not per frame.
      // Author: Moragar. Last modified: 2026-12-12.
      private function noteUpgrade(param1:Array):void
      {
         if(!this.upgrade) { return; }
         var line:String = "PARTS upgrade tab=" + this.tabName + " game=" + (param1 != null ? param1.length : 0) + " listed=" + this.rows.length + " shown=" + this.shownCount() +
            " closed=" + this.closedRows + " pills=" + this.hsb.pills.onFor(this.tabId).length + (this.findText.length > 0 ? " find=on" : "");
         if(line == this.viewNoted) { return; }
         this.viewNoted = line;
         this.hsb.note(line);
      }

      // The flag key of a maker, type or size group: the Upgrade list's groups have
      // their own, so opening or closing one there leaves the Add Parts groups alone.
      private function groupKey(param1:String):String
      {
         return this.upgrade ? UPGRADE_GROUP + param1 : param1;
      }

      // Purpose: whether the group under a flag key (groupKey) is open.
      // Outputs: an Add Parts group is closed until the player opens it (flag true:
      //    open). A group of the Upgrade list is open until the player closes it (flag
      //    true: closed): that list is the handful of upgrades the game offers for
      //    one system, and every one of them is in view when it opens. The group
      //    toggle flips the flag in both.
      private function groupOpen(param1:String):Boolean
      {
         // A sole type group in TYPE + MAKER starts open. An unset flag means the
         // player has not closed it. BY TYPE and BY MAKER still start closed.
         if(!this.upgrade && param1 == this.soleTypeKey && this.soleTypeKey.length > 0 && this.open[param1] == null) { return true; }
         return this.upgrade ? this.open[param1] != true : this.open[param1] == true;
      }

      // Purpose: the key of a search group. The q: prefix keeps it out of the tab
      //    list's open flags, so a close in one view cannot change the other.
      // Inputs: the tab-list key. Outputs: the search key.
      // Dependencies: none. Author: Moragar. Last modified: 2026-12-28.
      private function findKey(param1:String):String
      {
         return "q:" + param1;
      }

      // Purpose: whether a search group is open. Search groups start open so a
      //    match is in view. A press writes findShut, not this.open.
      // Inputs: the search key. Outputs: true when the rows show.
      // Dependencies: findShut. Runs while Find has text, never per frame.
      // Author: Moragar. Last modified: 2026-12-28.
      private function findOpen(param1:String):Boolean
      {
         return this.findShut == null || this.findShut[param1] != true;
      }

      // Purpose: drop every search collapse. Called when Find is cleared and when
      //    a new search starts, so the next results open with their matches in view.
      // Inputs: none. Outputs: findShut is empty. this.open is left alone.
      // Dependencies: none. Not per frame.
      // Author: Moragar. Last modified: 2026-12-28.
      private function resetFindGroups():void
      {
         this.findShut = {};
      }

      // Purpose: whether a search bucket (Unsorted, Moved here, From) is open.
      // Inputs: the search key. Outputs: true when its rows show.
      // Dependencies: findOpen. Runs while Find has text.
      // Author: Moragar. Last modified: 2026-12-28.
      private function findBucketOpen(param1:String, param2:String):Boolean
      {
         return this.findOpen(param1);
      }

      // Opens the group under a flag key and builds the list again, when it was closed.
      private function openGroup(param1:String):void
      {
         if(this.groupOpen(param1)) { return; }
         this.open[param1] = !this.upgrade;
         this.rebuild();
      }

      // Whether Find looks in every category. Never for the Upgrade list: its Find
      // narrows the game's upgrades, and a part of another category is not an upgrade.
      // Not while Find is set to look in the pills that are on (findInPills).
      private function findEverywhere():Boolean
      {
         return this.findAll && !this.upgrade && !this.findInPills();
      }

      // Purpose: whether Find has the choice between the pills and the categories,
      //    which is when the FIND IN switch has its pills side.
      // Inputs: the pills on in the open tab when the caller has them, else null.
      // Outputs: true while a pill of the open tab is on and the list is one the
      //    strip draws those pills for. Not the Upgrade list (its Find narrows the
      //    upgrades, pills included), Flight Check's read-only list or a saved tab
      //    (the pills that apply there are the saved tab's, not the ones drawn).
      // Dependencies: HsbPillModel.onFor. Called on a rebuild and a paint.
      // Author: Moragar. Last modified: 2026-12-12.
      private function pillScope(param1:Array = null):Boolean
      {
         if(this.upgrade || this.readOnly || this.browseTab.length > 0) { return false; }
         return (param1 != null ? param1 : this.hsb.pills.onFor(this.tabId)).length > 0;
      }

      // True while Find narrows what the pills list: the choice is offered and set to the pills.
      private function findInPills():Boolean
      {
         return this.findPill && this.pillScope();
      }

      // True while a Find text searches the categories and leaves the pills out of it.
      // With no text the pills filter the list as always. param1 as for pillScope.
      private function pillsOut(param1:Array = null):Boolean
      {
         return !this.findPill && this.findText.length > 0 && this.pillScope(param1);
      }

      // A name cut to param2 characters, the last one an ellipsis.
      private static function cutName(param1:String, param2:int):String
      {
         return param1.length > param2 ? param1.substring(0,param2 - 1) + "\u2026" : param1;
      }

      // Purpose: the labels of the FIND IN switch, in the order of its sides.
      // Inputs: the longest a name may be, in characters. Outputs: while a pill of
      //    the open tab is on, first that pill by name, or how many are on; then the
      //    category shown (THIS CATEGORY when it has no name); then ALL CATEGORIES.
      //    Names in capitals, cut to param1.
      // Dependencies: pillScope, HsbPillModel.onFor, viewName.
      // Author: Moragar. Last modified: 2026-12-13.
      private function scopeLabels(param1:int):Array
      {
         var on:Array = this.hsb.pills.onFor(this.tabId);
         var view:String = this.viewName();
         var out:Array = [];
         if(this.pillScope(on)) { out.push(on.length == 1 ? cutName(String(on[0].name).toUpperCase(),param1) : on.length + " PILLS"); }
         out.push(view.length > 0 ? cutName(view.toUpperCase(),param1) : "THIS CATEGORY");
         out.push("ALL CATEGORIES");
         return out;
      }

      // ---- saved part lists ----------------------------------------------------------------

      // Purpose: read the saved part lists once per visit.
      // Inputs: none. Outputs: partCache filled from the plugin's reply. Each row was
      //    checked by the plugin against the loaded forms and their plugin, so a changed
      //    load order drops rows instead of showing wrong ones. A list this visit already
      //    showed wins over the saved one. An empty reply means the file is not read
      //    yet or the plugin's job tick is still checking this visit's rows; the next part
      //    list, pick or Find asks again, and that ask reads no game form. Dependencies: hsbDll "partcache",
      //    mergeCacheTab. No file is opened in the movie. Not per frame.
      // Author: Moragar. Last modified: 2026-12-07.
      private function askPartCache():void
      {
         if(this.partCacheAsked) { return; }
         var back:String = this.hsb.callDll("partcache","");
         if(back.length == 0) { return; }
         this.partCacheAsked = true;
         if(back == "-") { return; }
         var lines:Array = back.split("\n");
         var tab:String = "";
         var stat:String = "";
         var got:Array = null;
         var i:int = 0;
         while(i <= lines.length)
         {
            var bits:Array = i < lines.length ? String(lines[i]).split("\t") : ["T"];
            if(String(bits[0]) == "T")
            {
               if(got != null && tab.length > 0) { this.mergeCacheTab(tab,stat,got,false); }
               tab = bits.length >= 2 ? String(bits[1]) : "";
               stat = bits.length >= 3 ? String(bits[2]) : "";
               got = [];
            }
            else if(got != null && bits.length >= 2 && String(bits[0]).length > 0 && String(bits[1]).length > 0)
            {
               var statText:String = bits.length >= 3 ? String(bits[2]) : "";
               got.push({"id":String(bits[0]),"name":String(bits[1]),"stat1":statText.length > 0 ? Number(statText) : NaN,"variants":bits.length >= 4 ? int(bits[3]) : 0,"disabled":bits.length >= 5 && String(bits[4]) == "1"});
            }
            i++;
         }
         this.tileGen++;
         this.hsb.note("PARTS saved tabs=" + this.partCacheTabs.length + " rows=" + this.partCacheN);
      }

      private static function sameNumber(param1:Number, param2:Number):Boolean
      {
         return (isNaN(param1) && isNaN(param2)) || param1 == param2;
      }

      // Purpose: merge one list into the saved lists. Inputs: the tab, its stat name,
      //    plain rows, and true for a list the game just showed. Outputs: true when the
      //    saved list changed. A shown list adds and updates rows; it does not drop a
      //    saved row, because the game leaves out parts that do not fit the selected
      //    module. A saved row only fills gaps. Dependencies: none. Not per frame.
      // Author: Moragar. Last modified: 2026-12-07.
      private function mergeCacheTab(param1:String, param2:String, param3:Array, param4:Boolean):Boolean
      {
         if(param1.length == 0 || param3 == null) { return false; }
         var block:Object = this.partCache[param1];
         var changed:Boolean = false;
         if(block == null)
         {
            block = {"stat":param2,"rows":[],"byId":{}};
            this.partCache[param1] = block;
            this.partCacheTabs.push(param1);
            changed = true;
         }
         else if(param2.length > 0 && String(block.stat) != param2 && (param4 || String(block.stat).length == 0))
         {
            block.stat = param2;
            changed = true;
         }
         var rows:Array = block.rows as Array;
         var byId:Object = block.byId;
         var i:int = 0;
         while(i < param3.length)
         {
            var src:Object = param3[i];
            var id:String = String(src.id);
            var at:* = byId[id];
            if(at == null)
            {
               if(rows.length < PART_CACHE_ROWS)
               {
                  byId[id] = rows.length;
                  rows.push(src);
                  this.partCacheN++;
                  changed = true;
               }
            }
            else if(param4)
            {
               var old:Object = rows[int(at)];
               if(String(old.name) != String(src.name) || !sameNumber(Number(old.stat1),Number(src.stat1)) || int(old.variants) != int(src.variants) || Boolean(old.disabled) != Boolean(src.disabled))
               {
                  rows[int(at)] = src;
                  changed = true;
               }
            }
            i++;
         }
         return changed;
      }

      // Purpose: keep the list the game just showed, and send it to the plugin when it
      //    changed. Inputs: the tab, its stat name, the built rows. Outputs: the saved
      //    list and at most one "partsave" call. The plugin writes the file later, on its
      //    job thread. Dependencies: mergeCacheTab, cleanText, hsb.callDll.
      // Author: Moragar. Last modified: 2026-12-07.
      private function notePartCache(param1:String, param2:String, param3:Array):void
      {
         if(param1.length == 0 || param3 == null || param3.length == 0) { return; }
         var plain:Array = [];
         var i:int = 0;
         while(i < param3.length)
         {
            var r:Object = param3[i];
            var name:String = this.cleanText(String(r.name)).split("\t").join(" ").split("\n").join(" ").split("\r").join(" ");
            if(name.length > 0) { plain.push({"id":String(r.id),"name":name,"stat1":Number(r.stat1),"variants":int(r.variants),"disabled":Boolean(r.disabled)}); }
            i++;
         }
         if(!this.mergeCacheTab(param1,param2,plain,true)) { return; }
         var block:Object = this.partCache[param1];
         var rows:Array = block.rows as Array;
         var lines:Array = ["T\t" + param1 + "\t" + String(block.stat)];
         i = 0;
         while(i < rows.length)
         {
            var s:Object = rows[i];
            var stat:Number = Number(s.stat1);
            lines.push(String(s.id) + "\t" + String(s.name) + "\t" + (isNaN(stat) ? "" : String(stat)) + "\t" + int(s.variants) + "\t" + (Boolean(s.disabled) ? "1" : "0"));
            i++;
         }
         this.hsb.callDll("partsave",lines.join("\n"));
      }

      // Purpose: count what the game gated on the open tab. Inputs: the rows it listed.
      // Outputs: lockedNow (rows it dimmed) and notOffered (saved rows of this tab it did
      //    not list). One pass over the tab's rows, once per part list. Not per frame.
      // Author: Moragar. Last modified: 2026-12-07.
      private function countGated(param1:Array):void
      {
         this.lockedNow = 0;
         this.notOffered = 0;
         var here:Object = {};
         var i:int = 0;
         while(i < param1.length)
         {
            here[String(param1[i].id)] = true;
            if(Boolean(param1[i].disabled)) { this.lockedNow++; }
            i++;
         }
         var block:Object = this.partCache[this.tabName];
         var rows:Array = block != null ? block.rows as Array : null;
         i = 0;
         while(rows != null && i < rows.length)
         {
            if(here[String(rows[i].id)] != true) { this.notOffered++; }
            i++;
         }
      }

      // Purpose: say where listed parts are out of sight, whenever there are some.
      // Inputs: none. Outputs: "" or any of " - N hidden by pills or Find", " - N moved
      //    to another category" (listed there, not hidden), " - N unsorted", " - N
      //    from other tabs" (parts a pill names that the game lists elsewhere; "N of
      //    M" when more were found than are listed), " - N in closed groups" (middle
      //    dots). Dependencies: shownCount, movedAway, unsortedShown, reachShown,
      //    closedRows. Author: Moragar. Last modified: 2026-12-12.
      private function hiddenText():String
      {
         if(this.browseTab.length > 0 || this.isCustom(this.horizonCat)) { return ""; }
         var out:String = "";
         // Parts moved to another category are listed there; they are not hidden.
         var hidden:int = this.rows.length - this.shownCount() - (this.movedAwayAll - this.movedAway);
         if(hidden < 0) { hidden = 0; }
         var filtering:Boolean = this.hsb.pills.onFor(this.tabId).length > 0 || this.findText.length > 0;
         if(hidden > 0 && filtering) { out += " \u00B7 " + hidden + " hidden by pills or Find"; }
         if(this.movedAway > 0 && this.findShown.length == 0) { out += " \u00B7 " + this.movedAway + " moved to another category"; }
         if(this.unsortedShown > 0) { out += " \u00B7 " + this.unsortedShown + " unsorted"; }
         if(this.reachShown > 0) { out += " \u00B7 " + (this.reachTotal > this.reachShown ? this.reachShown + " of " + this.reachTotal : String(this.reachShown)) + " from other tabs"; }
         if(this.closedRows > 0) { out += " \u00B7 " + this.closedRows + " in closed groups"; }
         return out;
      }

      // Purpose: one debug line when a part list's view changes: the tab, the game's count,
      //    the shown count, the Unsorted rows and where that group sits, and the active pills.
      //    Inputs: none. Outputs: one note, only with debugging on and only when the summary
      //    differs from the last one. Dependencies: rows, shownRows, open.
      // Author: Moragar. Last modified: 2026-12-07.
      private function noteView():void
      {
         if(!this.hsb.debugging || this.upgrade) { return; }
         var names:Array = [];
         var loose:int = 0;
         var i:int = 0;
         while(i < this.shownRows.length)
         {
            if(String(this.shownRows[i].maker) == "Unsorted")
            {
               loose++;
               if(names.length < 6) { names.push(this.cleanText(String(this.shownRows[i].name)).substr(0,24)); }
            }
            i++;
         }
         var line:String = "PARTS view tab=" + this.tabName + " game=" + this.rows.length + " shown=" + this.shownCount() + " unsorted=" + loose +
            (loose > 0 ? " group=after," + (this.open["u:Unsorted"] == true ? "closed" : "open") + " names=" + names.join("|") : "") +
            " closed=" + this.closedRows + " pills=" + this.hsb.pills.onFor(this.tabId).length + (this.findText.length > 0 ? " find=on" : "");
         if(line == this.viewNoted) { return; }
         this.viewNoted = line;
         this.hsb.note(line);
      }

      // Purpose: the status line's note on parts the game gated. Inputs: none.
      // Outputs: "" or " - N locked - N not offered here" (middle dots). Dependencies: none.
      private function gatedText():String
      {
         if(this.upgrade || this.browseTab.length > 0 || this.isCustom(this.horizonCat)) { return ""; }
         var out:String = "";
         if(this.lockedNow > 0) { out += " \u00B7 " + this.lockedNow + " locked"; }
         if(this.notOffered > 0) { out += " \u00B7 " + this.notOffered + " not offered here"; }
         return out;
      }

      // Purpose: how many saved parts a category shows. Inputs: a tab or custom name.
      // Outputs: a count. Dependencies: poolSource. Not per frame.
      // Author: Moragar. Last modified: 2026-12-07.
      private function savedCount(param1:String):int
      {
         return this.poolSource(param1,this.isCustom(param1)).length;
      }

      // Purpose: the game tabs whose saved rows make up one tab's view: the tab itself.
      // Inputs: the tab name. Outputs: tab names. Dependencies: none.
      // Author: Moragar. Last modified: 2026-12-08.
      private function homeTabs(param1:String):Array
      {
         return [param1];
      }

      // Purpose: ask the maker lookup once for saved rows it has not named, so their
      //    maker, type, tag and category are known before they are shown or counted.
      // Inputs: none. Outputs: makerByForm, typeByForm, subByForm and catByForm entries.
      //    At most 512 ids per call; an id is asked when first seen and, if that ask came
      //    before the plugin read its maker files, once more after (makersRead).
      // Dependencies: askMakers. Runs on a category click, a Find or a grid paint that
      //    needs the saved rows, not per frame.
      // Author: Moragar. Last modified: 2026-12-07.
      private function askPoolMakers():void
      {
         var ask:Array = [];
         // The plugin's maker list reply is empty until its maker files are read.
         var ready:Boolean = this.makersRead();
         var t:int = 0;
         while(t < this.partCacheTabs.length)
         {
            var rows:Array = this.partCache[String(this.partCacheTabs[t])].rows as Array;
            var i:int = 0;
            while(i < rows.length)
            {
               var id:String = String(rows[i].id);
               // Asked when first seen, and once more after the plugin has read its maker
               // files if the first ask came before that. A miss after the files are read
               // is final for the visit: neither the maker list nor the part's manufacturer
               // keyword names it, so Unsorted is the true answer, not a timing gap.
               var was:String = this.poolAsked[id] != null ? String(this.poolAsked[id]) : "";
               if((this.makerByForm == null || this.makerByForm[id] == null) && (was.length == 0 || (was == "early" && ready)))
               {
                  this.poolAsked[id] = ready ? "ready" : "early";
                  ask.push(rows[i]);
                  if(ask.length >= 512) { this.askMakers(ask); ask = []; }
               }
               i++;
            }
            t++;
         }
         if(ask.length > 0) { this.askMakers(ask); }
      }

      // Purpose: the saved rows one view shows. Inputs: a game tab or custom category
      //    name, and true for a custom category. Outputs: {row, tab} items, each form
      //    id once. A tab's own rows are kept unless the player moved them to another
      //    category; a row from any tab that the player moved to this one is added.
      //    A custom category is every row moved to it.
      // Dependencies: homeTabs, catFromIndex, askPoolMakers.
      // Author: Moragar. Last modified: 2026-12-07.
      private function poolSource(param1:String, param2:Boolean):Array
      {
         this.askPoolMakers();
         var out:Array = [];
         var ids:Object = {};
         var homes:Array = param2 ? [] : this.homeTabs(param1);
         var t:int = 0;
         while(t < this.partCacheTabs.length)
         {
            var tab:String = String(this.partCacheTabs[t]);
            var home:Boolean = homes.indexOf(tab) >= 0;
            var rows:Array = this.partCache[tab].rows as Array;
            var i:int = 0;
            while(i < rows.length)
            {
               var id:String = String(rows[i].id);
               if(ids[id] != true)
               {
                  var cat:String = this.catFromIndex(id);
                  var keep:Boolean = param2 ? cat == param1 : (home ? (cat.length == 0 || cat == param1 || homes.indexOf(cat) >= 0) : cat == param1);
                  if(keep)
                  {
                     ids[id] = true;
                     out.push({"row":rows[i],"tab":tab});
                  }
               }
               i++;
            }
            t++;
         }
         return out;
      }

      // Purpose: one saved row as a list row. It is not a game entry: a click opens its
      //    tab with one category change and selects it there. Inputs: the plain row, its
      //    game tab, its order. Outputs: a row with the maker, type, tag, category, size
      //    and the stats this visit read. Dependencies: makerFromIndex, typeForTab,
      //    sizeOf, seen. Author: Moragar. Last modified: 2026-12-08.
      private function poolRow(param1:Object, param2:String, param3:int):Object
      {
         var id:String = String(param1.id);
         var name:String = String(param1.name);
         var maker:String = this.makerFromIndex(id);
         if(maker.length == 0) { maker = makerFromCategory(param2); }
         if(maker.length == 0) { maker = makerOf(name); }
         if(maker.length == 0) { maker = "Unsorted"; }
         var brand:String = makerPrefix(name);
         // The same fallback as a row of the open tab: the type of the tab the part
         // was listed on, and the weapon class of a weapon tab.
         var typed:String = this.typeFromIndex(id);
         if(typed.length == 0) { typed = typeForTab(param2); }
         var sub:String = this.subFromIndex(id);
         if(sub.length == 0 && typed == "Weapon") { sub = subtypeForTab(param2); }
         var r:Object = {"id":"find:c" + param3,"formId":id,"name":name,"key":name.toLowerCase(),"maker":maker,"guess":maker,"partType":typed,"subtype":sub,"category":this.catFromIndex(id),"tab":param2,"findTab":param2,"findName":name,"order":param3,"size":sizeOf(name),"prefix":brand.length > 0 && maker.indexOf(brand) == 0 ? brand : "","stat1":Number(param1.stat1),"variants":int(param1.variants),"disabled":Boolean(param1.disabled)};
         var c:Object = this.seen[id];
         if(c != null)
         {
            r.value = c.value;
            r.mass = c.mass;
            r.cls = c.cls;
            r.stats = c.stats;
         }
         this.applyKnownClass(r);
         return r;
      }

      // Purpose: the list for a saved tab (browseTab) or a custom category, with no
      //    game call. Rows on the open game tab stay game rows, so they preview and place
      //    as usual; the rest are saved rows. Grouped by maker for a tab and by game tab
      //    for a custom category. The pills of the viewed tab and the Find text apply.
      // Inputs: browseTab or horizonCat, partCache. Outputs: shownRows, flat, leaves.
      // Dependencies: poolSource, poolRow, passes, compare. Not per frame.
      // Author: Moragar. Last modified: 2026-12-07.
      private function rebuildPool():void
      {
         var custom:Boolean = this.browseTab.length == 0;
         var view:String = custom ? this.horizonCat : this.browseTab;
         var src:Array = this.poolSource(view,custom);
         var c:Object = this.ctx();
         var pillTab:String = custom ? this.tabId : HsbPillModel.tabKey(view);
         var shown:Array = [];
         var i:int = 0;
         while(i < src.length)
         {
            var item:Object = src[i];
            // Only a custom category mixes in game rows; a saved tab feeds nothing to the game list.
            var live:Object = custom && String(item.tab) == this.tabName ? this.rowById(String(item.row.id)) : null;
            var r:Object = live != null ? live : this.poolRow(item.row,String(item.tab),i);
            if(this.passes(r,c,pillTab)) { shown.push(r); }
            i++;
         }
         var self:HsbBrowser = this;
         this.prepareSort();
         shown.sort(function(a:Object, b:Object):int { return self.compare(a,b); });
         this.shownRows = shown;
         var out:Array = [];
         var order:Array = [];
         var names:Array = [];
         var by:Object = {};
         i = 0;
         while(i < shown.length)
         {
            var label:String = custom ? String(shown[i].tab != null && String(shown[i].tab).length > 0 ? shown[i].tab : this.tabName) : String(shown[i].maker);
            if(by[label] == null) { by[label] = []; names.push(label); }
            (by[label] as Array).push(shown[i]);
            i++;
         }
         names.sort(function(a:String, b:String):int
         {
            if(a == "Unsorted") { return 1; }
            if(b == "Unsorted") { return -1; }
            return a.toLowerCase() < b.toLowerCase() ? -1 : (a.toLowerCase() > b.toLowerCase() ? 1 : 0);
         });
         var g:int = 0;
         while(g < names.length)
         {
            var name:String = String(names[g]);
            var parts:Array = by[name] as Array;
            var key:String = "p:" + name;
            // Open until the player closes it (true here means closed), so a saved tab
            // reads like a list at once. The group toggle flips the same flag.
            var openG:Boolean = this.open[key] != true;
            out.push({"type":"group","key":key,"label":name,"rows":parts,"open":openG,"depth":0});
            var r2:int = 0;
            while(r2 < parts.length)
            {
               order.push(parts[r2]);
               if(openG) { out.push({"type":"leaf","row":parts[r2],"depth":1,"short":this.shortName(parts[r2],false)}); }
               r2++;
            }
            g++;
         }
         this.flat = out;
         this.leaves = order;
      }

      // Purpose: whether the list is one that can show parts of other tabs: the
      //    game's own tab as a plain list, with saved lists to draw on. Not the
      //    category grid, Flight Check's read-only list, the Upgrade screen, a saved
      //    tab or a category view, and not while the categories are scanned.
      // Inputs: none. Outputs: true or false. Dependencies: none.
      // Author: Moragar. Last modified: 2026-12-12.
      private function reachView():Boolean
      {
         return !this.grid && !this.readOnly && !this.upgrade && this.lap == null && this.horizonCat.length == 0 && this.browseTab.length == 0 && this.tabName.length > 0 && this.partCacheTabs.length > 0;
      }

      // Purpose: every saved row of the other tabs as a list row, for pillReach.
      // Inputs: none (partCache, the open tab's rows, the maker answers). Outputs:
      //    saved rows (poolRow) with findOnly set, so a press opens the part's tab
      //    and selects it there; from, the category or tab the part is listed
      //    under; and reachCtx, what a pill may ask of a part of that tab. Left
      //    out: a part the open tab lists itself, and a part the player moved to
      //    the open tab (it is under Moved here). Each form id once.
      //    Built again only when the saved lists, the open list or a maker answer
      //    changed (reachPoolKey); the makers are asked first, since an answer
      //    changes the key.
      // Dependencies: askPoolMakers, poolRow, catFromIndex. Called while a pill
      //    that reaches other tabs is on, or its editor is open; not per frame.
      // Author: Moragar. Last modified: 2026-12-12.
      private function reachPoolRows():Array
      {
         var key:String = this.reachPoolId();
         if(this.reachPool != null && this.reachPoolKey == key) { return this.reachPool; }
         this.askPoolMakers();
         key = this.reachPoolId();
         var out:Array = [];
         var ids:Object = {};
         var i:int = 0;
         while(i < this.rows.length)
         {
            ids[String(this.rows[i].id)] = true;
            i++;
         }
         var order:Array = this.cacheTabsLiveFirst();
         var t:int = 0;
         while(t < order.length)
         {
            var tab:String = String(order[t]);
            var block:Object = this.partCache[tab];
            var saved:Array = block != null ? block.rows as Array : null;
            if(tab != this.tabName && saved != null)
            {
               // A part of another tab has a size or is unsized, and the one stat its
               // list carries is that tab's; which other stats that tab's cards show is
               // not known here, so a rule on one is "not checked yet", never skipped.
               var c:Object = {"credits":NaN,"sizes":true,"statIds":null,"statId":HsbPillModel.columnId(String(block.stat)).toLowerCase(),"tabKey":HsbPillModel.tabKey(tab)};
               i = 0;
               while(i < saved.length)
               {
                  var id:String = String(saved[i].id);
                  if(ids[id] != true)
                  {
                     ids[id] = true;
                     if(this.catFromIndex(id) != this.tabName)
                     {
                        var r:Object = this.poolRow(saved[i],tab,out.length);
                        r.id = "find:p" + out.length;
                        r.findOnly = true;
                        r.from = String(r.category).length > 0 ? String(r.category) : tab;
                        r.reachCtx = c;
                        out.push(r);
                     }
                  }
                  i++;
               }
            }
            t++;
         }
         this.reachPool = out;
         this.reachPoolKey = key;
         return out;
      }

      // What reachPool was built from.
      private function reachPoolId():String
      {
         return this.tileGen + "|" + this.formGen + "|" + this.makerGen + "|" + this.partCacheN + "|" + this.rows.length + "|" + (this.userMakers != null ? this.userMakers.length : -1) + "|" + this.tabName;
      }

      // Purpose: the rows of reachPool a set of pills keeps.
      // Inputs: the pills (those on in the open tab, or an editor's draft with
      //    them), the pool and the player's credits. Outputs: the rows every pill
      //    applies to on their own tab and none fails, that also pass Find in this
      //    tab; unsure is set on a row a pill could not check yet, as on the open
      //    tab. A pill for the open tab alone keeps no part of another tab.
      // Dependencies: HsbPillModel.onTab and test, otherFilters.
      // Author: Moragar. Last modified: 2026-12-12.
      private function reachScan(param1:Array, param2:Array, param3:Number):Array
      {
         var out:Array = [];
         var i:int = 0;
         while(i < param2.length)
         {
            var r:Object = param2[i];
            var c:Object = r.reachCtx;
            c.credits = param3;
            var ok:Boolean = this.otherFilters(r);
            var soft:Boolean = false;
            var p:int = 0;
            while(ok && p < param1.length)
            {
               if(!HsbPillModel.onTab(param1[p],String(c.tabKey))) { ok = false; }
               else
               {
                  var t:int = HsbPillModel.test(param1[p],r,c);
                  if(t == 0) { ok = false; }
                  else if(t == 2) { soft = true; }
               }
               p++;
            }
            if(ok)
            {
               r.unsure = soft;
               out.push(r);
            }
            i++;
         }
         return out;
      }

      // One text for a set of pills, so the same set is tested once.
      private static function pillsKey(param1:Array):String
      {
         var bits:Array = [];
         var i:int = 0;
         while(i < param1.length)
         {
            bits.push(HsbPillModel.signature(param1[i]));
            i++;
         }
         return bits.join("\n\n");
      }

      // Purpose: the parts of other tabs that the pills now on name, so a press on
      //    a pill shows what the pill asks for and not only the open tab's share
      //    of it.
      // Inputs: none (the pills on in the open tab, the saved lists). Outputs: saved
      //    rows, sorted by the category or tab they are listed under and then by
      //    name, at most REACH_CAP; reachTotal and reachUnsure are set. Empty, and
      //    nothing is read, unless a pill that is on names parts on more than one
      //    tab (HsbPillModel.reaches) and the list is the game's own tab
      //    (reachView). Every pill that is on must hold for a listed part, as on
      //    the open tab. Only tabs the game has listed in this or an earlier visit
      //    are known (the saved lists).
      //    The rows are kept until the saved lists, the open list, a maker answer,
      //    the credits, Find's text or a pill that is on changed. With Probe=1 a
      //    new answer writes one line of counts, with no part or pill name.
      // Dependencies: reachPoolRows, reachScan, pillsKey, HsbPillModel.reaches.
      //    Called by rebuild, never per frame.
      // Author: Moragar. Last modified: 2026-12-12.
      private function pillReach():Array
      {
         this.reachTotal = 0;
         this.reachUnsure = 0;
         // A Find search of the categories leaves the pills out, and with them the
         // parts of other tabs that only a pill brings here.
         if(!this.reachView() || this.pillsOut()) { return []; }
         var on:Array = this.hsb.pills.onFor(this.tabId);
         var reaching:Boolean = false;
         var i:int = 0;
         while(i < on.length && !reaching)
         {
            reaching = HsbPillModel.reaches(on[i]);
            i++;
         }
         if(!reaching) { return []; }
         var pool:Array = this.reachPoolRows();
         var credits:Number = Number(this.hsb.partCredits());
         var key:String = this.reachPoolKey + "|" + credits + "|" + this.findText + "|" + pillsKey(on);
         if(this.reachMemo == null || this.reachKey != key)
         {
            var hits:Array = this.reachScan(on,pool,credits);
            hits.sort(function(a:Object, b:Object):int
            {
               var fa:String = String(a.from).toLowerCase();
               var fb:String = String(b.from).toLowerCase();
               if(fa != fb) { return fa < fb ? -1 : 1; }
               return String(a.key) < String(b.key) ? -1 : (String(a.key) > String(b.key) ? 1 : 0);
            });
            var listed:Array = hits.length > REACH_CAP ? hits.slice(0,REACH_CAP) : hits;
            var unsure:int = 0;
            i = 0;
            while(i < listed.length)
            {
               if(listed[i].unsure == true) { unsure++; }
               i++;
            }
            this.reachMemo = {"rows":listed,"total":hits.length,"unsure":unsure};
            this.reachKey = key;
            if(this.hsb.debugging) { this.hsb.note("PILLS reach on=" + on.length + " pool=" + pool.length + " hits=" + hits.length + " listed=" + listed.length + " unsure=" + unsure); }
         }
         this.reachTotal = int(this.reachMemo.total);
         this.reachUnsure = int(this.reachMemo.unsure);
         return this.reachMemo.rows as Array;
      }

      // Purpose: for the pill editor: how many parts of other tabs the list adds
      //    with this draft on.
      // Inputs: the draft and the id it replaces ("" for a new pill). Outputs: 0
      //    when the draft names no part (HsbPillModel.names), does not apply on the
      //    open tab, or the list is not the game's own tab; else the count, with
      //    the other pills that are on. A draft for the open tab alone is counted
      //    as if it were for all tabs, so the editor can say what ALL TABS adds.
      //    The count is kept until the draft, the other pills or the lists change.
      // Dependencies: reachPoolRows, reachScan, pillsKey. Called when the editor is
      //    painted, not per frame.
      // Author: Moragar. Last modified: 2026-12-12.
      internal function countReach(param1:Object, param2:String):int
      {
         if(!this.reachView() || !HsbPillModel.names(param1) || !HsbPillModel.onTab(param1,this.tabId)) { return 0; }
         var pills:Array = [HsbPillModel.reaches(param1) ? param1 : {"tabs":["*"],"match":param1.match,"rules":param1.rules}];
         var on:Array = this.hsb.pills.onFor(this.tabId);
         var i:int = 0;
         while(i < on.length)
         {
            if(String(on[i].id) != param2) { pills.push(on[i]); }
            i++;
         }
         var pool:Array = this.reachPoolRows();
         var credits:Number = Number(this.hsb.partCredits());
         var key:String = this.reachPoolKey + "|" + credits + "|" + this.findText + "|" + pillsKey(pills);
         if(key != this.reachCountKey)
         {
            this.reachCountN = this.reachScan(pills,pool,credits).length;
            this.reachCountKey = key;
         }
         return this.reachCountN;
      }

      // Purpose: saved rows from other tabs that the player moved to the open tab.
      // Inputs: none. Outputs: those rows, as saved rows. Dependencies: poolSource.
      // Author: Moragar. Last modified: 2026-12-07.
      private function movedHere():Array
      {
         var out:Array = [];
         if(this.partCacheTabs.length == 0 || this.tabName.length == 0) { return out; }
         var src:Array = this.poolSource(this.tabName,false);
         var c:Object = this.ctx();
         var i:int = 0;
         while(i < src.length)
         {
            if(String(src[i].tab) != this.tabName)
            {
               var r:Object = this.poolRow(src[i].row,String(src[i].tab),i);
               // A press on such a row opens its menu here (openMoved) instead of
               // leaving for the part's own tab.
               r.moved = true;
               if(this.passes(r,c)) { out.push(r); }
            }
            i++;
         }
         return out;
      }

      // The form id of the Moved-here row picked last, drawn selected; "" for none.
      private var movedSel:String = "";
      // The key of the Moved here group in the list (appendBucket builds it from
      // these two parts).
      private static const MOVED_GROUP:String = "c:Moved here";

      // The Moved-here row with a list id, or null: only those rows open the menu.
      private function movedRow(param1:String):Object
      {
         var i:int = 0;
         while(i < this.leaves.length)
         {
            if(String(this.leaves[i].id) == param1) { return this.leaves[i].moved == true ? this.leaves[i] : null; }
            i++;
         }
         return null;
      }

      // ---- keys on the Moved-here rows ------------------------------------------------------
      // The game's list does not hold the Moved-here rows (refeed), so its own Up and
      // Down never land on them, and the pointer was the only way to open their menu.
      // A Down at the end of the game's rows walks on into them: the browser then holds
      // the keys and the controller, as it does while the category grid is open, until
      // Up on the first of those rows, Esc or B, or any pointer press gives them back.
      //
      // The game moves its list from two places, and neither is the user event chain:
      // the list's own key handler (the arrow keys, and the D-pad where the game sends
      // it as arrow keys) and the left stick (ModulePalette.OnLeftStickInput). The list
      // wraps from its last row to its first unless the player turned list wrap off.
      // So the Down is taken in front of each of them, before the list moves:
      //    the arrow key, heard on the list's parent on the way down to the list
      //       (watchList, onListKey);
      //    the stick, from the splice (HorizonShipBuilder.wantsStick);
      //    and the Down user event (HorizonShipBuilder.wantsEvent), for a D-pad the
      //       game does not also send as an arrow key. Whether the list has already
      //       moved for that press is not known there, so it takes two presses.
      // One press can come by more than one road, here and while the keys stand on a
      // Moved-here row (the plugin's key token, the user event, the stick). Every step
      // down or up is stamped, and the same step again within TURN_FRAMES is that
      // press arriving a second time: it is not acted on (stepEcho).

      // The form id of the Moved-here row the keys stand on; "" while the game has the keys.
      private var keyRow:String = "";
      // The last game row a Down user event was seen on (keyStep); "" when none is waiting.
      // It waits through the list's wrap to its first row (syncList) and no other move.
      private var endArmed:String = "";
      // How many Moved-here rows the open tab lists (rebuild), so a Down on a tab
      // without any costs one comparison.
      private var movedShown:int = 0;
      // The last Down or Up step taken into, on or out of the Moved-here rows: when
      // (hub frames) and which way (1 down, -1 up, 0 before the first one).
      private var stepAt:int = -100;
      private var stepDir:int = 0;
      // As long as the hub's own window for a press that arrives twice (DOUBLE_FRAMES).
      // A held key repeats faster than this, so it walks one row per window.
      private static const TURN_FRAMES:int = 6;
      // The key press event (flash.events.KeyboardEvent.KEY_DOWN) and the key codes
      // of the Up and Down arrows (flash.ui.Keyboard.UP and DOWN).
      private static const KEY_PRESS:String = "keyDown";
      // The release of a key, and Enter: the game's list places its selected part on
      // the release of Enter, which is also how the controller's Accept reaches it.
      private static const KEY_RELEASE:String = "keyUp";
      private static const ENTER_KEY:uint = 13;

      // True from an Enter press that found a Horizon popup holding the input to
      // that key's release (onListKey, acceptKey).
      private var enterTaken:Boolean = false;
      private static const ARROW_UP:uint = 38;
      private static const ARROW_DOWN:uint = 40;
      // The parent of the game's list that is listened to for arrow keys, and the
      // listener, kept here so a weak listener is not dropped.
      private var keyHost:Object = null;
      private var keyHeard:Function = null;
      // The game list whose input this browser paused (syncPause); null when none is.
      // Kept so the pause is lifted from that same clip, whatever the game's list is
      // by then.
      private var pausedList:Object = null;

      // Purpose: tell the hub the browser holds the keys and the controller with no
      //    popup open. Outputs: true while the category grid is open or the keys stand
      //    on a Moved-here row. Dependencies: none. Read on input and on settle frames.
      // Author: Moragar. Last modified: 2026-12-09.
      internal function get keysHeld():Boolean
      {
         return this.grid || this.keyRow.length > 0;
      }

      // True while the open tab lists a Moved-here row: the hub's first, cheapest
      // question for a Down step (browserStep).
      internal function get movedListed():Boolean
      {
         return this.movedShown > 0;
      }

      // True while the window is showing a list the game has left.
      internal function get sessionHeld():Boolean
      {
         return this.sessionHold;
      }

      // Purpose: give the keys back: Esc, B or a press outside the browser.
      // Inputs: why, for the log. Outputs: the Moved-here key state ended and the
      //    category grid closed without a pick, whichever is on. Both hold the keys
      //    (keysHeld), so both end: one left on would go on holding them.
      // Dependencies: endKeys, closeGrid; each does nothing when its state is off.
      // Author: Moragar. Last modified: 2026-12-10.
      internal function releaseKeys(param1:String):void
      {
         this.endKeys(param1);
         this.closeGrid();
      }

      // Purpose: tell a press that already stepped from a new one. One Down or Up
      //    can reach the browser by more than one road (the plugin's key token, the
      //    user event, the stick, the arrow key on its way to the game's list), in no
      //    fixed order, and each of them would step.
      // Inputs: 1 for Down, -1 for Up. Outputs: true when a step the same way was
      //    taken less than TURN_FRAMES ago; the caller then keeps the press and does
      //    nothing, as the hub does for Accept and Cancel (acceptTop, cancelTop).
      //    With Probe=1 the log gets "MOVED step dir=<1|-1> echo=1" for a press that
      //    was not acted on again, and stepTaken logs echo=0 for each step taken, so
      //    a tester sees how many roads one press came by. No part name is logged.
      // Dependencies: stepTaken stamps every step. One comparison when no step was
      //    taken that way.
      // Author: Moragar. Last modified: 2026-12-10.
      internal function stepEcho(param1:int):Boolean
      {
         var echo:Boolean = param1 == this.stepDir && this.hsb.frame() - this.stepAt < TURN_FRAMES;
         if(echo && this.hsb.debugging) { this.hsb.note("MOVED step dir=" + param1 + " echo=1"); }
         return echo;
      }

      // Stamps a Down (1) or Up (-1) step for stepEcho, and logs it with Probe=1.
      private function stepTaken(param1:int):void
      {
         this.stepAt = this.hsb.frame();
         this.stepDir = param1;
         if(this.hsb.debugging) { this.hsb.note("MOVED step dir=" + param1 + " echo=0"); }
      }

      // Purpose: find a Moved-here row of the open tab by one pass over its rows,
      //    without building a list on every key step.
      // Inputs: the form id of a Moved-here row, and a step: 0 for that row, 1 for
      //    the Moved-here row after it, -1 for the one before it. With "" for the id
      //    the first Moved-here row is returned.
      // Outputs: the row; null when the id is not listed or there is no row that way.
      // Dependencies: leaves (list order).
      // Author: Moragar. Last modified: 2026-12-10.
      private function movedNear(param1:String, param2:int):Object
      {
         var before:Object = null;
         var passed:Boolean = false;
         var i:int = 0;
         while(i < this.leaves.length)
         {
            var row:Object = this.leaves[i];
            i++;
            if(row.moved != true) { continue; }
            if(param1.length == 0 || passed) { return row; }
            if(String(row.formId) != param1)
            {
               before = row;
               continue;
            }
            if(param2 == 0) { return row; }
            if(param2 < 0) { return before; }
            passed = true;
         }
         return null;
      }

      // The form id of the last row the game's list holds on this tab; 0 when it holds none.
      private function lastGameRow():Number
      {
         var i:int = this.leaves.length - 1;
         while(i >= 0)
         {
            if(!isSaved(this.leaves[i])) { return formNum(String(this.leaves[i].id)); }
            i--;
         }
         return 0;
      }

      // The form id of the first row the game's list holds on this tab; 0 when it holds none.
      private function firstGameRow():Number
      {
         var i:int = 0;
         while(i < this.leaves.length)
         {
            if(!isSaved(this.leaves[i])) { return formNum(String(this.leaves[i].id)); }
            i++;
         }
         return 0;
      }

      // The form id the game's list has selected; 0 when it has none or cannot be read.
      private function gameRow():Number
      {
         try
         {
            var list:Object = this.nativeList();
            var se:Object = list != null ? list.selectedEntry : null;
            return formNum(this.entryId(se));
         }
         catch(err:Error) { }
         return 0;
      }

      // Purpose: a Down or Up step while no Horizon popup holds the input. It is how
      //    the keys get from the game's rows to the Moved-here rows under them.
      // Inputs: 1 for Down, -1 for Up; and whether the caller stands in front of the
      //    game's list for this step (the arrow key on its way to the list, the stick
      //    before the game's own handler): the list has not moved yet, and does not
      //    when this returns true. false for a Down user event, where the list may
      //    already have moved for the same press.
      // Outputs: true when the keys now stand on the first Moved-here row; the caller
      //    then keeps the step from the game, and the hub sends the next ones here
      //    (onKey, stickStep). false in every other case, and the game gets the step
      //    as it always did. The step is taken only with the game's selection on its
      //    last row, so it replaces the wrap to the first row there and nothing else.
      //    From a caller in front of the list one Down is enough. From a user event
      //    one Down on the last game row only opens the Moved here group and brings it
      //    into view, and the next Down on that row moves the keys; whichever came
      //    first, the last game row can still be selected and placed.
      //    The user event cannot hold the list back. Where the list wraps to its
      //    first row for that first Down, the second finds the selection there and
      //    still moves the keys (syncList keeps the first Down waiting through
      //    exactly that move); the game's selection then stays on its first row.
      //    Any Up, a pointer press or another selection forgets the first Down.
      //    A tab with no game rows has nothing to step past: the first Down moves.
      // Dependencies: movedShown, lastGameRow, firstGameRow, gameRow, showMoved. Runs
      //    on a key, D-pad or stick step only. Nothing is sent to the game and no
      //    part name is logged.
      // Author: Moragar. Last modified: 2026-12-10.
      internal function keyStep(param1:int, param2:Boolean):Boolean
      {
         // The window is showing a different list than the game. The step walks
         // the visible rows, not the native category the game is standing on.
         if(this.sessionHold) { return this.heldStep(param1); }
         var able:Boolean = param1 > 0 && this.movedShown > 0 && this.keyRow.length == 0 && this.visible && !this.readOnly && !this.grid && this.lap == null && this.data != null && Boolean(this.data.bShowWidget);
         if(!able)
         {
            this.endArmed = "";
            return false;
         }
         var last:Number = this.lastGameRow();
         if(last > 0)
         {
            var at:Number = this.gameRow();
            // The first Down came by the user event on the last row, and the list
            // has wrapped to its first row since.
            var wrapped:Boolean = !param2 && at != last && this.endArmed == String(last) && at == this.firstGameRow();
            if(at != last && !wrapped)
            {
               this.endArmed = "";
               return false;
            }
            if(!param2 && this.endArmed != String(last))
            {
               this.endArmed = String(last);
               this.showMoved("");
               this.hsb.note("MOVED keys armed");
               this.invalidate();
               return false;
            }
         }
         var first:Object = this.movedNear("",0);
         if(first == null) { return false; }
         this.endArmed = "";
         this.keyRow = String(first.formId);
         this.stepTaken(1);
         this.syncPause();
         this.showMoved(this.keyRow);
         this.hsb.note("MOVED keys on rows=" + this.movedShown);
         this.invalidate();
         return true;
      }

      // Purpose: the keys while they stand on a Moved-here row.
      // Inputs: a key token. Outputs: true (every key is held here, so none reaches
      //    the game's hotkeys). Down and Up walk the Moved-here rows; Up on the first
      //    gives the keys back to the game's list; Accept opens the row's menu, as a
      //    pointer press on the row does. Esc and B are the hub's (releaseKeys).
      //    One press is one step, whichever roads it comes by: the token, the user
      //    event and the stick all end here, and a step the same way within
      //    TURN_FRAMES of the last one is not taken again (stepEcho).
      // Dependencies: movedNear, openMoved, endKeys, showMoved, stepEcho, stepTaken.
      // Author: Moragar. Last modified: 2026-12-10.
      private function movedKey(param1:String):Boolean
      {
         var here:Object = this.movedNear(this.keyRow,0);
         if(here == null)
         {
            this.endKeys("gone");
            return true;
         }
         if(param1 == "ok")
         {
            this.openMoved(here,true);
            return true;
         }
         if(param1 != "up" && param1 != "down") { return true; }
         var dir:int = param1 == "down" ? 1 : -1;
         // The press that took the last step, arriving a second time by another road.
         if(this.stepEcho(dir)) { return true; }
         this.stepTaken(dir);
         var to:Object = this.movedNear(this.keyRow,dir);
         if(to == null)
         {
            // No row that way: Up on the first one gives the keys back, Down on the
            // last one stays.
            if(dir < 0) { this.endKeys("up"); }
            return true;
         }
         this.keyRow = String(to.formId);
         this.showMoved(this.keyRow);
         this.invalidate();
         return true;
      }

      // Purpose: a step of the left stick while the browser holds the keys with no
      //    popup open (HorizonShipBuilder.wantsStick). Inputs: 1 for down, -1 for up.
      // Outputs: the keys walk the Moved-here rows as with the D-pad; nothing while
      //    the category grid is what holds the keys. Dependencies: movedKey.
      // Author: Moragar. Last modified: 2026-12-09.
      internal function stickStep(param1:int):void
      {
         if(this.sessionHold) { this.heldStep(param1); return; }
         if(this.keyRow.length == 0) { return; }
         this.movedKey(param1 > 0 ? "down" : "up");
      }

      // Purpose: an arrow key on its way to the game's list, heard on the list's
      //    parent before the list's own handler runs (watchList).
      // Inputs: the key event. Outputs: while the keys stand on a Moved-here row the
      //    arrow is kept from the paused list and nothing else is done (the hub's key
      //    token or user event does the walking). With the keys the game's, an arrow
      //    is kept only when the step is Horizon's: a Down on the last game row,
      //    which moves the keys to the Moved-here rows where the list would wrap to
      //    its first row, or the press that just stepped arriving a second time (an
      //    Up that gave the keys back must not also move the list). Any other arrow
      //    is the list's at once, also right after the keys changed hands. The
      //    release of Enter is kept from the list when the part menu takes it
      //    (acceptKey). An Enter pressed while a Horizon popup holds the input is
      //    remembered (enterTaken), so its release is that popup's however long the
      //    key is held; the press itself goes on. Every other key goes on to the
      //    list untouched.
      // Dependencies: HorizonShipBuilder.browserStep, partMenu and acceptBusy. One
      //    comparison for a key that is not an arrow or Enter. Runs on a key press
      //    and on a key release, never per frame.
      // Author: Moragar. Last modified: 2026-12-12.
      private function onListKey(param1:Object):void
      {
         try
         {
            var code:uint = uint(param1.keyCode);
            if(String(param1.type) == KEY_RELEASE)
            {
               // Enter let go on the list: the part menu, not the game's placement.
               if(code == ENTER_KEY && this.acceptKey()) { param1.stopImmediatePropagation(); }
               return;
            }
            if(code == ENTER_KEY)
            {
               if(this.hsb.partMenu && this.hsb.acceptBusy()) { this.enterTaken = true; }
               return;
            }
            if(code != ARROW_DOWN && code != ARROW_UP) { return; }
            if(this.sessionHold) { this.heldStep(code == ARROW_DOWN ? 1 : -1); param1.stopImmediatePropagation(); return; }
            if(this.keyRow.length > 0 || this.hsb.browserStep(code == ARROW_DOWN ? 1 : -1,true)) { param1.stopImmediatePropagation(); }
         }
         catch(err:Error) { }
      }

      // Purpose: end the Moved-here key state. Inputs: why, for the log (up, cancel,
      //    press, press outside, place, tab, hidden, list, gone, read only, stand
      //    down, callback). Outputs: the keys are the game's again and its list takes
      //    input as before. Safe to call when the state is off: it then only lifts a
      //    pause that could not be lifted the last time (syncPause), so a list that
      //    was out of reach at that moment does not stay dead.
      //    The hub calls it when the browser is folded or hidden.
      // Dependencies: syncPause.
      // Author: Moragar. Last modified: 2026-12-10.
      internal function endKeys(param1:String):void
      {
         this.endArmed = "";
         var held:Boolean = this.keyRow.length > 0;
         this.keyRow = "";
         if(held || (this.pausedList != null && !this.fedEmpty)) { this.syncPause(); }
         if(!held) { return; }
         this.hsb.note("MOVED keys off why=" + param1);
         this.invalidate();
      }

      // Purpose: the one place the game list's input switch (disableInput) is
      //    written. The list takes no input in two cases: the tab has no game rows
      //    (refeed never feeds an empty list, so the clip keeps its old rows), and the
      //    keys stand on a Moved-here row, where an Up or Down meant for that row
      //    must not also move the game's selection. Two writers that each set and
      //    cleared the switch could undo each other; here it follows both.
      // Inputs: none; reads fedEmpty and keyRow. Outputs: the game's list is paused
      //    when either holds and takes input when neither does. A pause is lifted
      //    from the clip it was set on, also when the game has replaced or dropped
      //    its list since. When that write fails the clip is kept, and the next
      //    call tries again: endKeys, refeed and every rebuild (checkKeyRow) call
      //    this. The pause is written again after each fill, in case the game's fill
      //    reset it.
      // Dependencies: nativeList. Runs on input and list changes, never per frame.
      // Author: Moragar. Last modified: 2026-12-10.
      private function syncPause():void
      {
         var want:Boolean = this.fedEmpty || this.keyRow.length > 0 || this.sessionHold;
         var list:Object = this.nativeList();
         try
         {
            if(this.pausedList != null && (!want || this.pausedList != list))
            {
               this.pausedList.disableInput = false;
               this.pausedList = null;
            }
         }
         catch(err:Error) { }
         if(!want || list == null) { return; }
         try
         {
            list.disableInput = true;
            this.pausedList = list;
         }
         catch(err2:Error) { }
      }

      // Purpose: after the list was rebuilt, end the key state when its row is no
      //    longer listed (moved back, reset, filtered out, or another view), and
      //    forget a waiting first Down when no Moved-here row is left. A pause of
      //    the game's list that is no longer wanted and could not be lifted before
      //    is tried again here.
      // Dependencies: leaves, syncPause. One pass, only while the state is on; two
      //    comparisons when it is off.
      // Author: Moragar. Last modified: 2026-12-10.
      private function checkKeyRow():void
      {
         if(this.movedShown == 0) { this.endArmed = ""; }
         if(this.keyRow.length == 0)
         {
            if(this.pausedList != null && !this.fedEmpty) { this.syncPause(); }
            return;
         }
         var i:int = 0;
         while(i < this.leaves.length)
         {
            if(this.leaves[i].moved == true && String(this.leaves[i].formId) == this.keyRow) { return; }
            i++;
         }
         this.endKeys("gone");
      }

      // Purpose: open the Moved here group and bring it, or one of its rows, into
      //    view. Inputs: the row's form id; "" for the group's header.
      // Outputs: the group open and the list scrolled. Dependencies: rebuild, showFlat.
      // Author: Moragar. Last modified: 2026-12-09.
      private function showMoved(param1:String):void
      {
         if(this.open[MOVED_GROUP] != true)
         {
            this.open[MOVED_GROUP] = true;
            this.rebuild();
         }
         var f:int = 0;
         while(f < this.flat.length)
         {
            var item:Object = this.flat[f];
            var found:Boolean = param1.length == 0 ? (String(item.type) == "group" && String(item.key) == MOVED_GROUP) : (String(item.type) == "leaf" && item.row.moved == true && String(item.row.formId) == param1);
            if(found)
            {
               this.showFlat(f);
               return;
            }
            f++;
         }
      }

      // Purpose: select a part in the tab it was moved to and offer what can be done
      //    with it there. The game does not list the part on this tab, so it cannot
      //    be previewed or picked like a row of the game's list (the Selected Module
      //    card describes it from what Horizon knows, previewCard), and it is hidden on
      //    its own tab: before this menu a press left for that tab, where the part
      //    was not in the list, and nothing could move it back.
      // Inputs: the Moved-here row (poolRow: form id, name, the tab it came from).
      //    The second input is true when a key or the controller asked (movedKey).
      // Outputs: the row drawn selected, and a menu under it asked for: place the
      //    part, open the Assign panel for it, move it back to its own tab, or reset
      //    it. This call only remembers the row and returns. The press and the
      //    Accept that ask arrive inside a call from the plugin (feed) or from the
      //    game's input chain, and a dialog built there links new clips into the
      //    display list in the middle of that call. The menu is built and opened on
      //    the next settle frame (HsbDialog.menuLater). Until then the hub holds the
      //    input (popDue).
      //    A pointer press opens the menu exactly as the Tag and maker menus of the
      //    Assign panel open, which are known to work in the game: plain rows, the
      //    rows below the rule in the accent color, no focused row and no label on
      //    the right. Only a key or the controller focuses the first row, so Accept
      //    acts without an arrow press first.
      // Dependencies: HsbDialog.menuLater and focusFirst, anchorMoved, beginJump,
      //    HsbAssign.open, moveBack. Runs on a press on the row, or on Accept while
      //    the keys stand on it (movedKey). No game call until a row of the menu is
      //    picked.
      // Author: Moragar. Last modified: 2026-12-11.
      private function openMoved(param1:Object, param8:Boolean = false):void
      {
         var home:String = String(param1.findTab);
         var self:HsbBrowser = this;
         var formId:String = String(param1.formId);
         this.movedSel = formId;
         var items:Array = [
            {"label":"Place part","id":"moved","data":"place"},
            {"label":"Assign\u2026","id":"moved","data":"assign"},
            {"label":"Move back to " + home,"id":"moved","data":"back","accent":true},
            {"label":"Reset part","id":"moved","data":"reset","accent":true}
         ];
         HsbDialog.menuLater(this.kit,this.hsb,"MOVED PART",items,function(param2:String, param3:*):void
         {
            switch(String(param3))
            {
               case "place":
                  self.movedSel = "";
                  self.endKeys("place");
                  self.beginJump(home,String(param1.findName),String(param1.formId),true);
                  break;
               case "assign":
                  HsbAssign.open(self.kit,self.hsb,self.formRow(param1));
                  break;
               case "back":
                  self.moveBack(param1,false);
                  break;
               case "reset":
                  self.moveBack(param1,true);
                  break;
            }
         },function(param9:HsbDialog):void
         {
            self.anchorMoved(param9,formId);
            if(param8) { param9.focusFirst(); }
         });
         this.hsb.note("MOVED menu from=" + home + " key=" + (param8 ? 1 : 0));
         this.invalidate();
      }

      // Purpose: hang the moved-part menu under its row, inside the browser card.
      // Inputs: the menu, built and not yet open, and the part's form id. The row is
      //    looked up again by that id, because the list may have been built again
      //    since the press. Outputs: the menu's anchor; when the row is not drawn any
      //    more the menu stays centered, and its rows still act on the part by its id.
      // Dependencies: movedNear, HsbBox.hitFor. Runs once, on the settle frame that
      //    builds the menu.
      // Author: Moragar. Last modified: 2026-12-10.
      private function anchorMoved(param1:HsbDialog, param2:String):void
      {
         var row:Object = this.movedNear(param2,0);
         if(row != null) { this.anchorUnder(param1,String(row.id)); }
      }

      // Purpose: hang a row's menu under the row, inside the browser card.
      // Inputs: the menu, built and not yet open, and the row's list id. Outputs: the
      //    menu's anchor; when the row is not drawn (scrolled away, or the list was
      //    built again without it) the menu stays centered.
      // Dependencies: HsbBox.hitFor. Runs once, on the settle frame that builds the
      //    menu. Author: Moragar. Last modified: 2026-12-12.
      private function anchorUnder(param1:HsbDialog, param2:String):void
      {
         var at:Object = this.hitFor("leaf",param2);
         if(at == null) { return; }
         var right:Number = this.x + (this.boxW - 8 - param1.boxW) * this.scaleX;
         param1.anchorX = Math.max(this.x + 8 * this.scaleX,Math.min(this.x + (Number(at.x) + 24) * this.scaleX,right));
         param1.anchorY = this.y + (Number(at.y) + Number(at.h) + 2) * this.scaleY;
      }

      // Purpose: the part menu for a part the game lists on the open tab: what the
      //    Moved-here menu offers, for every row.
      // Inputs: the row's list id (its form id), and true when a key or the
      //    controller asked. Outputs: false, and nothing done, when the menu does not
      //    apply: the setting is off (Layout/PartMenu), the list is read only, the
      //    lap or a saved tab is shown, the list is the Upgrade screen's, the id
      //    is not on the open list, or the browser is hidden (Hide all) or folded
      //    to its tab, where a menu would open under a row that is not on screen. The caller then places the part as the game
      //    does. Else true: the part is selected, so the game previews it and the
      //    Selected Module card shows it, and a menu is asked for under its row:
      //    Place part (placePart, the same call a press made before), Assign (the
      //    Assign panel for the row) and Reset part (the maker, type, tag and
      //    category the player set are dropped, as the panel's RESET). The menu is
      //    built on the next settle frame (HsbDialog.menuLater); a pointer press
      //    opens it with no row focused, a key or the controller with Place part
      //    focused, so Accept twice places the part.
      // Dependencies: selectPart, HsbDialog.menuLater and focusFirst, anchorUnder,
      //    placePart, HsbAssign.open, resetRow. Runs on a press on a row or an
      //    Accept on the game's list (acceptKey). No game call beyond the selection
      //    until a row of the menu is picked.
      // Author: Moragar. Last modified: 2026-12-12.
      // Purpose: open the part menu for a saved or Find row the window is showing.
      // Inputs: the visible row. Outputs: the part is selected, and the menu opens
      //    once that selection has landed. Dependencies: beginJump, openSavedMenu.
      // Author: Moragar. Last modified: 2026-12-21.
      private function askSavedMenu(param1:Object):void
      {
         if(param1 == null) { return; }
         var formId:String = param1.formId != null ? String(param1.formId) : "";
         if(formId.length == 0) { return; }
         this.menuForm = formId;
         this.menuRow = param1;
         if(formId == this.selId && this.nativeHas(formId)) { this.openSavedMenu(); return; }
         this.beginJump(String(param1.findTab), String(param1.findName), formId, false);
      }

      // Purpose: the part menu for the saved row whose selection just landed.
      // Inputs: menuRow. Outputs: the same Place, Assign and Reset menu a game row
      //    opens. The window is not rebuilt. Dependencies: HsbDialog.menuLater.
      // Author: Moragar. Last modified: 2026-12-21.
      private function openSavedMenu():void
      {
         var row:Object = this.menuRow;
         var formId:String = this.menuForm;
         this.menuForm = "";
         this.menuRow = null;
         if(row == null || formId.length == 0 || !this.hsb.partMenu) { return; }
         var self:HsbBrowser = this;
         var items:Array = [
            {"label":"Place part","id":"part","data":"place"},
            {"label":"Assign\u2026","id":"part","data":"assign"},
            {"label":"Reset part","id":"part","data":"reset","accent":true}
         ];
         HsbDialog.menuLater(this.kit,this.hsb,"PART",items,function(param1:String, param2:*):void
         {
            switch(String(param2))
            {
               case "place":
                  self.placeVisible(formId);
                  break;
               case "assign":
                  HsbAssign.open(self.kit,self.hsb,self.formRow(row));
                  break;
               case "reset":
                  self.resetRow(row);
                  break;
            }
         },function(param3:HsbDialog):void
         {
            self.anchorUnder(param3,String(row.id));
         });
      }

      // Purpose: place the part the visible window has selected.
      // Inputs: the form id. Outputs: the vanilla place path when the game list
      //    holds it; otherwise one UsePart that places on landing.
      // Dependencies: placePart, startUse. Author: Moragar. Last modified: 2026-12-21.
      private function placeVisible(param1:String):void
      {
         if(this.nativeHas(param1) && this.rowById(param1) != null) { this.placePart(param1); return; }
         var at:int = this.idxByForm.hasOwnProperty(param1) ? int(this.idxByForm[param1]) : this.catIndex;
         this.startUse(at,this.ring[at] != null ? String(this.ring[at].name) : "",param1,true);
      }

      // Purpose: open the part menu for the row the held window has selected.
      // Inputs: true when a key asked. Outputs: true when the menu was asked for.
      // Dependencies: rowById, askSavedMenu, openPart.
      // Author: Moragar. Last modified: 2026-12-21.
      private function openVisibleMenu(param1:Boolean):Boolean
      {
         if(this.rowById(this.selId) != null) { return this.openPart(this.selId,param1); }
         var i:int = 0;
         while(i < this.leaves.length)
         {
            var row:Object = this.leaves[i];
            if(row != null && row.formId != null && String(row.formId) == this.selId) { this.askSavedMenu(row); return true; }
            i++;
         }
         return false;
      }

      // Purpose: move the visible selection by one row while the game list is
      //    another category. Inputs: 1 for down, -1 for up. Outputs: true when the
      //    step was taken. The landed row is previewed. Nothing is placed.
      // Dependencies: leaves, selectPart, startUse, ensureVisible. Not per frame.
      // Author: Moragar. Last modified: 2026-12-21.
      private function heldStep(param1:int):Boolean
      {
         if(!this.sessionHold || this.leaves.length == 0 || this.readOnly || this.grid) { return false; }
         var at:int = -1;
         var i:int = 0;
         while(i < this.leaves.length)
         {
            var row:Object = this.leaves[i];
            var id:String = row != null && row.formId != null ? String(row.formId) : (row != null ? String(row.id) : "");
            if(id == this.selId || (row != null && String(row.id) == this.selId)) { at = i; break; }
            i++;
         }
         var to:int = at < 0 ? (param1 > 0 ? 0 : this.leaves.length - 1) : at + (param1 > 0 ? 1 : -1);
         if(to < 0 || to >= this.leaves.length) { return true; }
         var next:Object = this.leaves[to];
         var formId:String = next.formId != null ? String(next.formId) : String(next.id);
         this.selId = formId;
         this.ensureVisible(String(next.id));
         if(this.nativeHas(formId)) { this.selectNative(formId,false); }
         else
         {
            var dest:int = this.idxByForm.hasOwnProperty(formId) ? int(this.idxByForm[formId]) : -1;
            if(dest >= 0) { this.startUse(dest,this.ring[dest] != null ? String(this.ring[dest].name) : "",formId,false); }
         }
         this.invalidate();
         return true;
      }

      private function openPart(param1:String, param2:Boolean = false):Boolean
      {
         if(!this.hsb.partMenu || this.lap != null || this.readOnly || this.browseTab.length > 0 || this.upgrade) { return false; }
         if(!this.visible || this.collapsed) { return false; }
         if(this.rowById(param1) == null) { return false; }
         var self:HsbBrowser = this;
         this.movedSel = "";
         this.selectPart(param1);
         var items:Array = [
            {"label":"Place part","id":"part","data":"place"},
            {"label":"Assign\u2026","id":"part","data":"assign"},
            {"label":"Reset part","id":"part","data":"reset","accent":true}
         ];
         HsbDialog.menuLater(this.kit,this.hsb,"PART",items,function(param3:String, param4:*):void
         {
            // The list may have been built again since the press: the row is looked
            // up by its id when the pick is made.
            var row:Object = self.rowById(param1);
            switch(String(param4))
            {
               case "place":
                  self.placePart(param1);
                  break;
               case "assign":
                  if(row != null) { HsbAssign.open(self.kit,self.hsb,row); }
                  break;
               case "reset":
                  if(row != null) { self.resetRow(row); }
                  break;
            }
         },function(param5:HsbDialog):void
         {
            self.anchorUnder(param5,param1);
            if(param2) { param5.focusFirst(); }
         });
         this.hsb.note("PART menu key=" + (param2 ? 1 : 0));
         return true;
      }

      // Purpose: Enter let go on the game's list, which is also how the controller's
      //    Accept reaches it. The game's list places its selected part there.
      // Inputs: none; reads the game list's selected entry. Outputs: true when the
      //    release must not reach the list: with the part menu on, the release
      //    belongs to an open Horizon popup, to one that just acted on it
      //    (HorizonShipBuilder.acceptBusy) or to one that was open when the key
      //    went down (enterTaken; the menu's own Place part would else place twice
      //    or open the menu again), or it opened the part menu for the selected
      //    part (openPart). False leaves the game's placement as it is: always
      //    with the part menu off.
      // Dependencies: HorizonShipBuilder.partMenu and acceptBusy, enterTaken,
      //    nativeList, entryId, openPart. Runs on an Enter release only.
      // Author: Moragar. Last modified: 2026-12-12.
      private function acceptKey():Boolean
      {
         var taken:Boolean = this.enterTaken;
         this.enterTaken = false;
         if(!this.hsb.partMenu)
         {
            // Vanilla placement follows the game list. While the window is held,
            // Accept places the row the window has selected.
            if(this.sessionHold && this.selId.length > 0) { this.placeVisible(this.selId); return true; }
            // The game's list places its selected part on this release. Preview
            // that form first: the feed can leave it selected without a preview.
            var placeId:String = "";
            try
            {
               var placeList:Object = this.nativeList();
               placeId = this.entryId(placeList != null ? placeList.selectedEntry : null);
            }
            catch(errPlace:Error) { placeId = ""; }
            if(placeId.length > 0) { this.previewForPlace(placeId); }
            return false;
         }
         if(taken || this.hsb.acceptBusy()) { return true; }
         if(this.sessionHold && this.selId.length > 0) { return this.openVisibleMenu(true); }
         var id:String = "";
         try
         {
            var list:Object = this.nativeList();
            id = this.entryId(list != null ? list.selectedEntry : null);
         }
         catch(err:Error) { id = ""; }
         return id.length > 0 && this.openPart(id,true);
      }

      // Purpose: drop what the player set for a part of the open list (Reset part).
      // Inputs: the row. Outputs: one reset line, as the Assign panel's RESET writes;
      //    when the plugin did not store it, the reason shows on the hint line under
      //    the controls (assignFailed).
      // Dependencies: assignLine, saveAssign, assignFailed. The file write is the
      //    plugin's. Author: Moragar. Last modified: 2026-12-12.
      private function resetRow(param1:Object):void
      {
         if(this.saveAssign([this.assignLine(param1,"","","","","R")]))
         {
            this.hsb.note("PART reset");
            return;
         }
         this.assignFailed();
      }

      // A save from a row's menu was not stored: the reason goes on the hint line.
      private function assignFailed():void
      {
         this.jumpHintAt = this.tabName;
         this.jumpHint = this.assignFailText();
         this.invalidate();
      }

      // A saved row as the Assign panel takes it: Assign saves by form id, and a saved
      // row's list id is not one (as savedNamed).
      private function formRow(param1:Object):Object
      {
         var out:Object = {};
         var key:String;
         for(key in param1) { out[key] = param1[key]; }
         out.id = String(param1.formId);
         return out;
      }

      // Purpose: put a moved part back on its own tab, or reset it.
      // Inputs: the Moved-here row; true to reset (the maker, type, tag and category
      //    the player set are all dropped, as the Assign panel's RESET), false to
      //    clear only the category (the maker, type and tag stay).
      // Outputs: one assign line; the part leaves this list and is listed on its own
      //    tab again. When the plugin did not store it, the reason shows on the hint
      //    line under the controls.
      // Dependencies: saveAssign, assignFailText. The file write is the plugin's.
      // Author: Moragar. Last modified: 2026-12-09.
      private function moveBack(param1:Object, param2:Boolean):void
      {
         var line:String = this.assignLine(param1,"","","","",param2 ? "R" : "C");
         this.movedSel = "";
         if(this.saveAssign([line]))
         {
            this.hsb.note("MOVED " + (param2 ? "reset" : "back") + " to=" + String(param1.findTab));
            return;
         }
         this.assignFailed();
      }

      // Purpose: show the saved list of a game tab that is not on the game's ring now
      //    (the module selected on the ship narrows the ring). A tab on the ring is
      //    never shown from here: its tile opens the game's own list (pickTile).
      // Inputs: the exact tab name and a note for an empty list. Outputs: browseTab
      //    set and the list rebuilt. No game call.
      // Dependencies: rebuildPool through rebuild. Author: Moragar. Last modified: 2026-12-08.
      private function browseTo(param1:String, param2:String):void
      {
         this.clearJump();
         this.browseTab = param1;
         this.browseNote = param2;
         this.horizonCat = "";
         this.grid = false;
         this.gridFocus = -1;
         this.scroll = 0;
         this.hsb.note("CATEGORIES saved " + param1 + " rows=" + this.savedCount(param1));
         this.rebuild();
         this.invalidate();
      }

      // Purpose: move the game to another category with one offset.
      // Inputs: the signed offset. Outputs: one ChangeModuleCategory. Part lists
      //    that arrive inside the call are kept, and the last one is handled once
      //    after the call. While it is handled heldFromCall is true, so a hide the
      //    game sent in answer to the step is told from the player closing the
      //    palette (hidePalette). Dependencies: changeCategory, onParts.
      // Author: Moragar. Last modified: 2026-12-08.
      private function sendCategory(param1:int):void
      {
         this.jumpBurst = true;
         this.jumpHeld = null;
         this.changeCategory(param1);
         this.jumpBurst = false;
         var held:Object = this.jumpHeld;
         this.jumpHeld = null;
         if(held != null)
         {
            var was:Boolean = this.heldFromCall;
            this.heldCount++;
            this.heldFromCall = true;
            this.onParts(held);
            this.heldFromCall = was;
         }
      }

      // Purpose: the game's text as a field shows it ($ keys translated, markup
      //    dropped). Inputs: any value. Outputs: the plain text. One field is
      //    reused and each result is kept, so a part list of N rows makes no new
      //    field (it made one per call: three per row on every landing).
      // Dependencies: HsbKit.text, HsbKit.put. The memo is capped and then
      //    started over. Not per frame.
      // Author: Moragar. Last modified: 2026-12-07.
      private function cleanText(param1:*):String
      {
         if(param1 == null) { return ""; }
         var raw:String = String(param1);
         var known:* = this.cleanMemo[raw];
         if(known is String) { return String(known); }
         if(this.cleanTf == null) { this.cleanTf = this.kit.text(13,0); }
         this.kit.put(this.cleanTf,raw);
         var out:String = this.cleanTf.text;
         if(this.cleanMemoN >= CLEAN_MEMO_CAP) { this.cleanMemo = {}; this.cleanMemoN = 0; }
         this.cleanMemo[raw] = out;
         this.cleanMemoN++;
         return out;
      }

      // ModuleInfo describes the part the game previews; cache its numbers for columns and pills.
      // Purpose: cache the numbers the game's card shows (ModuleInfo) under the previewed row,
      //    so the list can show and sort Value, Mass and stat columns for parts already seen.
      // Rules: ModuleInfo also arrives for modules picked on the ship while the palette is closed,
      //    and a late one can describe the previous preview, so it is kept only while the palette
      //    and the card are shown and only when its name is the previewed row's name. A part
      //    with no match keeps a dash rather than another part's numbers.
      internal function learn(param1:Object):void
      {
         // ModuleInfo is the game's notice that the highlighted part changed.
         // The selection is read here, once per notice, instead of every frame.
         this.syncList();
         this.lateMakers();
         if(param1 == null) { return; }
         // A card whose name is not the previewed row is not cached. Probe builds
         // record that once per notice, so a narrowed ring can be told from a late card.
         if(this.hsb.debugging && Boolean(param1.bShowWidget) && this.data != null && Boolean(this.data.bShowWidget))
         {
            var seenId:String = this.previewId.length > 0 ? this.previewId : this.nativeSel;
            var seenRow:Object = seenId.length > 0 ? this.rowById(seenId) : null;
            if(seenRow == null || this.cleanText(param1.sModuleName).toLowerCase() != this.cleanText(seenRow.name).toLowerCase())
            {
               this.hsb.note("CATEGORIES card match=0 hold=" + (this.sessionHold ? 1 : 0));
            }
         }
         // The card still supplies value, mass and stats. It does not choose a maker:
         // the once-per-open scan already named every part, and a click must not regroup the list.
         var id:String = this.previewId.length > 0 ? this.previewId : this.nativeSel;
         var r:Object = id.length > 0 ? this.rowById(id) : null;
         // The window can be showing another tab than the game. The card still
         // belongs to the previewed form id when that id is on the game's list.
         if(r == null && id.length > 0 && this.nativeHas(id))
         {
            var nativeAt:int = this.listIndexOf(this.nativeList(),id);
            var nativeEntry:Object = nativeAt >= 0 ? this.nativeList().GetDataForEntry(nativeAt) : null;
            if(nativeEntry != null) { r = {"id":id,"name":String(nativeEntry.text)}; }
         }
         if(!Boolean(param1.bShowWidget) || this.data == null || !Boolean(this.data.bShowWidget) || r == null || this.cleanText(param1.sModuleName).toLowerCase() != this.cleanText(r.name).toLowerCase())
         {
            return;
         }
         var row:Object = this.seen[id];
         if(row == null) { row = {}; this.seen[id] = row; }
         row.stats = {};
         // The whole notice is kept too: the card can then describe this part again
         // from a row the game is not listing on the open tab (previewCard).
         row.info = param1;
         row.value = param1.iModuleCost != null ? Number(param1.iModuleCost) : null;
         row.mass = param1.iModuleMass != null ? Number(param1.iModuleMass) : null;
         var stats:Array = param1.aStats as Array;
         var i:int = 0;
         var sawClass:Boolean = false;
         while(stats != null && i < stats.length)
         {
            var s:Object = stats[i];
            var raw:String = String(s.text);
            if(raw == "$CLASS") { row.cls = String.fromCharCode(s.fValue); sawClass = true; }
            else
            {
               var sid:String = HsbPillModel.columnId(raw).toLowerCase();
               if(sid.length > 0)
               {
                  var pct:Boolean = Boolean(s.bPercentage);
                  row.stats[sid] = pct ? Number(s.fValue) * 100 : Number(s.fValue);
                  if(pct) { this.statPct[sid] = true; }
                  if(this.statLabels[sid] == null) { this.statLabels[sid] = this.cleanText(raw); }
               }
            }
            i++;
         }
         // The card finished with no $CLASS. Keep a class letter the plugin index
         // already stored. An empty card must not wipe that letter. Only a part
         // with no stored letter is a checked "no class".
         if(!sawClass)
         {
            var kept:String = "";
            if(this.classByForm != null && id.length > 0 && this.classByForm[id] != null)
            {
               kept = String(this.classByForm[id]);
            }
            if(this.classLetter(kept)) { row.cls = kept; }
            else { row.cls = ""; }
         }
         this.fill(r);
         // rebuild reads the visible rows, which a held window keeps. The feed
         // stays off while the game list is the destination category.
         this.rebuild();
         this.invalidate();
      }

      // Logo ids are "ShipModuleManufacturer" plus a maker key, or a mod keyword that
      // contains that text (DM_KYWD_ShipModuleManufacturerAntares). Scaleform does not
      // turn $1 and $2 in a replace string into the captured letters, so capitals are
      // split by walking the characters.
      private static const LOGO_MARK:String = "ShipModuleManufacturer";
      private static const LOGO_MAKERS:Object = {"AmunDunn":"Amun Dunn","Ballistic":"Ballistic Solutions","DeepCore":"Deep Core","Deimos":"Deimos","Dogstar":"Dogstar","Hopetech":"HopeTech","HorizonDefense":"Horizon Defense","LightScythe":"Light Scythe","Nautilus":"Nautilus","NovaGalactic":"Nova Galactic","Panoptes":"Panoptes","Protectorate":"Protectorate Systems","Reladyne":"Reladyne","Sextant":"Sextant","Shinigami":"Shinigami","Slayton":"Slayton Aerospace","StroudEklund":"Stroud-Eklund","Taiyo":"Taiyo Astroneering","Trident":"Trident","Xiang":"Xiang","Starborn":"Starborn"};

      // Purpose: the maker's display name for a logo keyword id; "" when there is none.
      // Inputs: an editor id such as "ShipModuleManufacturerDeimos" or
      //    "DM_KYWD_ShipModuleManufacturerAntares". Outputs: the display name.
      //    An unknown key is split at a lower-case letter followed by a capital.
      internal static function makerFromLogo(param1:*):String
      {
         var id:String = param1 == null ? "" : String(param1);
         var at:int = id.indexOf(LOGO_MARK);
         if(at >= 0) { id = id.substring(at + LOGO_MARK.length); }
         if(id.length == 0 || id == "None" || id == "Empty" || id == "undefined" || id == "null") { return ""; }
         if(LOGO_MAKERS[id] != null) { return String(LOGO_MAKERS[id]); }
         return splitCapitals(id);
      }

      // Purpose: put a space before each capital that follows a lower-case letter.
      // Inputs: a maker key. Outputs: the spaced name. Does not use String.replace,
      //    because a replacement of $1 and $2 is copied literally in this player.
      internal static function splitCapitals(param1:String):String
      {
         var text:String = param1 == null ? "" : param1;
         var out:String = "";
         var i:int = 0;
         while(i < text.length)
         {
            var ch:String = text.charAt(i);
            if(i > 0 && ch >= "A" && ch <= "Z")
            {
               var prev:String = text.charAt(i - 1);
               if(prev >= "a" && prev <= "z") { out += " "; }
            }
            out += ch;
            i++;
         }
         return out;
      }

      // Categories that carry a maker in brackets, "Bays [DerreTech]", name it for every part
      // in them (the naming used by the community category resource for modded makers).
      internal static function makerFromCategory(param1:String):String
      {
         var s:String = param1 == null ? "" : param1;
         var open:int = s.lastIndexOf("[");
         var close:int = s.lastIndexOf("]");
         if(open < 0 || close < open + 2 || close != s.length - 1) { return ""; }
         var m:String = s.substring(open + 1,close);
         return m.replace(/^\s+|\s+$/g,"");
      }

      // The base category of a name: "Weapons (Laser) [VTI]" is "Weapons".
      internal static function baseCategory(param1:String):String
      {
         var s:String = param1 == null ? "" : param1;
         var cut:int = s.length;
         var p:int = s.indexOf(" (");
         if(p > 0 && p < cut) { cut = p; }
         var q:int = s.indexOf(" [");
         if(q > 0 && q < cut) { cut = q; }
         return s.substring(0,cut);
      }

      // Purpose: one category label matches another, including a maker bracket,
      //    a parenthetical, and a plural. "Habs" matches "Habs [Deimos]",
      //    "Habs (Misc)" and "Hab". It does not match "Weapons".
      // Inputs: two labels. Outputs: false when either base name is empty.
      // Dependencies: baseCategory, namesAgree. Author: Moragar. Last modified: 2026-12-06.
      internal static function sameCategory(param1:String, param2:String):Boolean
      {
         var a:String = HsbBrowser.baseCategory(param1);
         var b:String = HsbBrowser.baseCategory(param2);
         if(a.length == 0 || b.length == 0) { return false; }
         if(HsbBrowser.namesAgree(a,b)) { return true; }
         var x:String = a.toLowerCase();
         var y:String = b.toLowerCase();
         return (x == "gear" && y == "landing gear") || (x == "landing gear" && y == "gear");
      }

      // First words that name the kind of part, never its maker ("Cargo Hold", "Landing Gear").
      private static const NOT_MAKERS:Array = ["bay","bays","cargo","cockpit","cockpits","docker","dockers","engine","engines","equipment","fuel","gear","grav","hab","habs","landing","reactor","reactors","shield","shields","structural","structure","tank","weapon","weapons","class","small","medium","large","all","the","a"];

      private var tabMaker:String = "";

      private function fill(param1:Object):void
      {
         var c:Object = this.seen[param1.id];
         if(c == null) { return; }
         param1.value = c.value;
         param1.mass = c.mass;
         param1.cls = c.cls;
         param1.stats = c.stats;
      }

      // Purpose: the form id a class lookup uses. A find row's id is a list key;
      //    its form id is the module. Outputs: the form id string.
      private function classFormId(param1:Object):String
      {
         if(param1 != null && param1.formId != null && String(param1.formId).length > 0) { return String(param1.formId); }
         return param1 != null ? String(param1.id) : "";
      }

      // Purpose: true when the text is one reactor class letter.
      // Inputs: a letter from the index or a card. Outputs: true for A, B, C or M.
      private function classLetter(param1:String):Boolean
      {
         return param1 == "A" || param1 == "B" || param1 == "C" || param1 == "M";
      }

      // Purpose: families that have no reactor class. A Class rule fails them
      //    before any preview. Reactors, engines, shields, grav drives and weapons
      //    are not in this list: without a letter they stay unchecked.
      // Inputs: the row's part type. Outputs: true for a no-class family.
      private function noClassFamily(param1:Object):Boolean
      {
         var kind:String = param1 != null && param1.partType != null ? String(param1.partType) : "";
         return kind == "Cockpit" || kind == "Bay" || kind == "Docker" || kind == "Hab" || kind == "Structural" || kind == "Landing Gear" || kind == "Fuel Tank" || kind == "Cargo";
      }

      // Purpose: set the row's class once the type and the index are known.
      // Inputs: one row. Outputs: row.cls. A preview already stored on the part wins,
      //    including the checked empty class. Otherwise the index letter is used.
      //    A no-class family with no letter becomes "". A class-bearing part with
      //    neither stays null. Called when makers are assigned, never per frame.
      // Author: Moragar. Last modified: 2026-12-28.
      private function applyKnownClass(param1:Object):void
      {
         if(param1 == null) { return; }
         var id:String = this.classFormId(param1);
         var cached:Object = id.length > 0 && this.seen != null ? this.seen[id] : null;
         if(cached != null && cached.cls != null)
         {
            var seenCls:String = String(cached.cls);
            if(this.classLetter(seenCls)) { param1.cls = seenCls; return; }
            // An empty card class must not hide a letter the plugin index stored.
            if(this.classByForm != null && id.length > 0 && this.classByForm[id] != null)
            {
               var stored:String = String(this.classByForm[id]);
               if(this.classLetter(stored)) { param1.cls = stored; return; }
            }
            param1.cls = seenCls;
            return;
         }
         if(this.classByForm != null && id.length > 0 && this.classByForm[id] != null)
         {
            var letter:String = String(this.classByForm[id]);
            if(this.classLetter(letter)) { param1.cls = letter; return; }
         }
         if(this.noClassFamily(param1)) { param1.cls = ""; return; }
      }

      // Ten interface languages for the Edit Pill "not checked yet" count.
      // American English is the source. The Matches line itself stays as it was.
      internal static const UNCHECKED_WORDS:Object = {
         "en":"not checked yet",
         "de":"noch nicht gepr\u00fcft",
         "fr":"pas encore v\u00e9rifi\u00e9",
         "it":"non ancora verificato",
         "es":"a\u00fan no comprobado",
         "es-mx":"a\u00fan no revisado",
         "ja":"\u672a\u78ba\u8a8d",
         "pl":"jeszcze niesprawdzone",
         "pt-br":"ainda n\u00e3o verificado",
         "zh-cn":"\u5c1a\u672a\u68c0\u67e5"
      };

      // Purpose: the suffix beside Matches N when some parts are still unchecked.
      // Inputs: a language code and the unchecked count. Outputs: "" when the count
      //    is 0, otherwise " + M " and the localized words.
      // Author: Moragar. Last modified: 2026-12-28.
      internal static function uncheckedNote(param1:String, param2:int):String
      {
         if(param2 <= 0) { return ""; }
         var code:String = sortLang(param1);
         var words:String = UNCHECKED_WORDS[code] != null ? String(UNCHECKED_WORDS[code]) : String(UNCHECKED_WORDS["en"]);
         return " + " + param2 + " " + words;
      }

      // ---- part ids ------------------------------------------------------------------------

      // The start of a row id that is a name key, not a form id (entryId).
      internal static const NAME_KEY:String = "n:";
      // The most characters of a part name that go to the plugin: in a name key, in
      // a maker request and in an Assign line (the plugin's kMakerNameCap).
      private static const PART_NAME_CAP:int = 96;
      private static const FORM_ID_MAX:Number = 4294967295;

      // Purpose: the game's form id as the text every row, map and plugin line uses.
      // Inputs: uFormID as the game handed it over (a number, or text).
      // Outputs: the unsigned decimal id, "1" to "4294967295"; "" when the value is
      //    no usable id (missing, 0, not a whole number, out of range).
      //    A negative whole number down to -2147483648 is the same 32 bits read as a
      //    signed value: an id at or above 0x80000000, which the ids of light and
      //    medium plugins are, comes out negative when a signed value carries it.
      //    The plugin takes only digits, so such an id as text ("-33493316") was
      //    refused in every line: no maker answer, no saved list row and no Assign.
      //    It is turned back into the unsigned id here, once, where the id is read.
      // Dependencies: none. Author: Moragar. Last modified: 2026-12-10.
      internal static function formText(param1:*):String
      {
         if(param1 == null) { return ""; }
         var n:Number = Number(param1);
         if(isNaN(n) || n != Math.floor(n) || n < -2147483648 || n > FORM_ID_MAX) { return ""; }
         if(n < 0) { n += FORM_ID_MAX + 1; }
         return n > 0 ? String(n) : "";
      }

      // True for text that is a form id: digits only, 1 to 10 of them.
      internal static function isFormId(param1:String):Boolean
      {
         if(param1 == null || param1.length == 0 || param1.length > 10) { return false; }
         var i:int = 0;
         while(i < param1.length)
         {
            var c:Number = param1.charCodeAt(i);
            if(c < 48 || c > 57) { return false; }
            i++;
         }
         return true;
      }

      // The number of a row id for the game: the form id, or 0 for a name key. The
      // game is sent 0 for such a row, which is what it gave for it.
      internal static function formNum(param1:String):Number
      {
         return isFormId(param1) ? Number(param1) : 0;
      }

      // Purpose: the id of one entry of the game's list: what a row is known by in
      //    the list, in the maps and in the plugin's lines.
      // Inputs: a PartEntries / UpgradeEntries entry (uFormID, text).
      // Outputs: the form id (formText). For an entry whose uFormID is no usable id,
      //    a name key: NAME_KEY and the lower-cased name, cut at PART_NAME_CAP. The
      //    plugin stores and looks up such a part by its exact name (hsb
      //    StoreNameKey), so Assign, a tag and a category still save and load; every
      //    part of that name with no id shares them. "" for no entry or one with no
      //    uFormID at all, which is not listed. An entry with neither a usable id nor
      //    a name keeps the text of what the game gave, as before.
      // Dependencies: formText, cleanText (kept per name, so a second call for the
      //    same entry builds nothing). Runs where an entry's id is read: per row of
      //    a part list, and per entry of a compare on a click or a landing. Not per
      //    frame.
      // Author: Moragar. Last modified: 2026-12-10.
      private function entryId(param1:Object):String
      {
         if(param1 == null || param1.uFormID == null) { return ""; }
         var id:String = formText(param1.uFormID);
         if(id.length > 0) { return id; }
         var key:String = oneLine(this.cleanText(param1.text)).toLowerCase();
         if(key.length > PART_NAME_CAP) { key = key.substring(0,PART_NAME_CAP); }
         return key.length > 0 ? NAME_KEY + key : String(param1.uFormID);
      }

      // Text as one field of a line for the plugin: a tab, a line feed or a carriage
      // return becomes a space. The plugin splits lines on line feeds and fields on
      // tabs, and a carriage return inside a name used to end its line early.
      internal static function oneLine(param1:String):String
      {
         if(param1 == null) { return ""; }
         return param1.split("\t").join(" ").split("\n").join(" ").split("\r").join(" ");
      }

      // Purpose: a row's part name as the plugin gets it, in a maker request and in
      //    an Assign line alike, so a part stored under its name is found by the
      //    same text. Inputs: a row (name). Outputs: the cleaned name on one line,
      //    cut at PART_NAME_CAP. Dependencies: cleanText, oneLine.
      // Author: Moragar. Last modified: 2026-12-10.
      internal function partName(param1:Object):String
      {
         var name:String = oneLine(this.cleanText(param1 != null ? param1.name : null));
         return name.length > PART_NAME_CAP ? name.substring(0,PART_NAME_CAP) : name;
      }

      // Purpose: one line of the plugin's "assign" call. Every caller builds its
      //    line here, so the fields are cleaned in one place.
      // Inputs: the row; maker, type, tag and category; the flags (M, T, S, C for
      //    each field the line sets, or R for a reset).
      // Outputs: "key<tab>maker<tab>type<tab>tag<tab>category<tab>name<tab>flags".
      //    The key is the row's form id: formId on a saved row, whose list id is not
      //    one, else id. For a row with no usable form id it is the row's name key,
      //    and the plugin stores the part under the name in the line.
      // Dependencies: partName, oneLine; the plugin's hsb::ParseAssignLine.
      // Author: Moragar. Last modified: 2026-12-10.
      internal function assignLine(param1:Object, param2:String, param3:String, param4:String, param5:String, param6:String):String
      {
         var key:String = param1.formId != null && String(param1.formId).length > 0 ? String(param1.formId) : String(param1.id);
         return oneLine(key) + "\t" + oneLine(param2) + "\t" + oneLine(param3) + "\t" + oneLine(param4) + "\t" + oneLine(param5) + "\t" + this.partName(param1) + "\t" + param6;
      }

      private function rowById(param1:String):Object
      {
         var i:int = 0;
         while(i < this.rows.length)
         {
            if(String(this.rows[i].id) == param1) { return this.rows[i]; }
            i++;
         }
         return null;
      }

      internal static function makerOf(param1:String):String
      {
         var i:int = 0;
         while(i < KNOWN_MAKERS.length)
         {
            var p:String = String(KNOWN_MAKERS[i][0]);
            if(param1.indexOf(p) == 0 && (param1.length == p.length || param1.charAt(p.length) == " ")) { return String(KNOWN_MAKERS[i][1]); }
            i++;
         }
         return "";
      }

      private static function makerPrefix(param1:String):String
      {
         var i:int = 0;
         while(i < KNOWN_MAKERS.length)
         {
            var p:String = String(KNOWN_MAKERS[i][0]);
            if(param1.indexOf(p) == 0 && (param1.length == p.length || param1.charAt(p.length) == " ")) { return p; }
            i++;
         }
         return "";
      }

      internal static function sizeOf(param1:String):String
      {
         var m:Array = param1.match(/(\d+)\s*x\s*(\d+)(\s*x\s*(\d+))?/);
         if(m == null) { return ""; }
         return String(m[0]).split(" ").join("");
      }

      // Maker order: the plugin reply (user override, then makers.json, then the
      // keyword read), then the category's bracketed maker ("Bays [DerreTech]"), then
      // the leading brand on the row name. That brand is the line under the name on
      // the Selected Module card, and every part row already carries the name. The
      // card's logo id arrives for the selected module only, so it is not read here.
      // A click or a hover does not change this. Unsorted is only this last step.
      // A leading brand word is removed from the row label only when it is the maker
      // named here.
      private function assignMakers():void
      {
         var sized:int = 0;
         var scanned:int = 0;
         var other:int = 0;
         var missed:Array = [];
         var i:int = 0;
         while(i < this.rows.length)
         {
            var r:Object = this.rows[i];
            var clean:String = this.cleanText(String(r.name));
            var fromIndex:String = this.makerFromIndex(String(r.id));
            var maker:String = fromIndex.length > 0 ? fromIndex : this.tabMaker;
            if(maker.length == 0) { maker = makerOf(clean); }
            if(maker.length == 0) { maker = "Unsorted"; other++; if(missed.length < 6 && clean.length > 0) { missed.push(clean.length > 24 ? clean.substring(0,23) + "\u2026" : clean); } }
            else if(fromIndex.length > 0) { scanned++; }
            r.guess = maker;
            r.maker = maker;
            var typed:String = this.typeFromIndex(String(r.id));
            r.partType = typed.length > 0 ? typed : this.typeFromTab();
            var sub:String = this.subFromIndex(String(r.id));
            // A shipped subtype is already in the index, including a hab room.
            // An empty one falls back on a weapon tab. A hab with no shipped
            // room stays empty, the same as a hab that was never edited.
            if(sub.length == 0 && String(r.partType) == "Weapon") { sub = this.subtypeFromTab(); }
            r.subtype = sub;
            r.category = this.catFromIndex(String(r.id));
            r.tab = this.tabName;
            var brand:String = makerPrefix(clean);
            r.prefix = brand.length > 0 && maker.indexOf(brand) == 0 ? brand : "";
            r.size = sizeOf(clean);
            if(String(r.size).length > 0) { sized++; }
            this.fill(r);
            this.applyKnownClass(r);
            i++;
         }
         this.sizesOnTab = sized * 2 >= this.rows.length && this.rows.length > 0;
         var icon:String = this.rows.length > 0 && this.rows[0].raw != null ? String(this.rows[0].raw.iconImage) : "-";
         if(this.hsb.debugging) { this.hsb.note("MAKER tab=" + this.tabName + " rows=" + this.rows.length + " scan=" + scanned + " other=" + other + " cat=" + (this.tabMaker.length > 0 ? this.tabMaker : "-") + " icon=" + icon.substr(0,60) + " makers=" + this.makerNames().join("|") + (missed.length > 0 ? " miss=" + missed.join("|") : "")); }
      }

      // A first word that names the kind of part or a word of this category's name.
      private function kindWord(param1:String):Boolean
      {
         var w:String = param1.toLowerCase();
         if(NOT_MAKERS.indexOf(w) >= 0) { return true; }
         var words:Array = baseCategory(this.tabName).toLowerCase().split(" ");
         return words.indexOf(w) >= 0 || words.indexOf(w + "s") >= 0;
      }

      private var sizesOnTab:Boolean = false;

      internal function makerFor(param1:String):String
      {
         var r:Object = this.rowByName(param1);
         if(r != null && String(r.maker) != "Other") { return String(r.maker); }
         return makerOf(param1);
      }

      private function rowByName(param1:String):Object
      {
         var i:int = 0;
         while(i < this.rows.length)
         {
            if(String(this.rows[i].name) == param1) { return this.rows[i]; }
            i++;
         }
         return null;
      }

      internal function variantLine():String
      {
         var r:Object = this.rowById(this.selId);
         if(r == null || int(r.variants) <= 1) { return ""; }
         var v:Object = this.hsb.dVariant;
         var at:int = v != null ? int(v.iVariantDirection) : -1;
         if(at >= 0 && at < int(r.variants)) { return "variant " + (at + 1) + " of " + int(r.variants); }
         return int(r.variants) + " variants";
      }

      // ---- columns -------------------------------------------------------------------------

      // A pill that is on and brings columns wins; otherwise the tab's own set.
      internal function columns():Array
      {
         var pill:Object = this.pillColumns();
         if(pill != null) { return (pill.columns as Array).slice(0,HsbPillModel.MAX_COLUMNS); }
         return this.tabColumns();
      }

      // The column chooser shows its changes live; null ends the preview.
      internal function previewColumns(param1:Array):void
      {
         this.columnPreview = param1;
         this.rebuild();
         this.invalidate();
      }

      // Purpose: the columns a tab shows until the player picks a set.
      // Outputs: the tab's own stat, Mass and Value, each once. On a tab whose stat is
      //    the value (Habs) the stat and Value are one column, so it is listed once.
      internal function defaultColumns():Array
      {
         return uniqueIds([this.statId,"mass","value"]);
      }

      // Purpose: a column list with each id once, in first-seen order.
      // Inputs: column ids. Outputs: a new array. Two entries with one id would draw
      //    the same column twice and list it twice in the chooser.
      internal static function uniqueIds(param1:Array):Array
      {
         var out:Array = [];
         var i:int = 0;
         while(i < param1.length)
         {
            var id:String = String(param1[i]);
            if(out.indexOf(id) < 0) { out.push(id); }
            i++;
         }
         return out;
      }

      internal function sortInfo():Object
      {
         return {"col":this.sortCol,"desc":this.sortDesc};
      }

      // Display name of a tab key, from the tabs the game named this visit: the ring
      // first, then the saved lists.
      internal function tabNameFor(param1:String):String
      {
         var i:int = 0;
         while(i < this.ringList.length)
         {
            var name:String = String(this.ringList[i].name);
            if(HsbPillModel.tabKey(name) == param1) { return name; }
            i++;
         }
         i = 0;
         while(i < this.partCacheTabs.length)
         {
            var saved:String = String(this.partCacheTabs[i]);
            if(HsbPillModel.tabKey(saved) == param1) { return saved; }
            i++;
         }
         // A tab the builder has not visited yet reads from its key: "GravDrives" as "Grav Drives".
         return param1 == "*" ? "All tabs" : HsbPillModel.words(param1,true);
      }

      internal function tabColumns():Array
      {
         if(this.columnPreview != null) { return this.columnPreview.slice(); }
         var raw:String = this.hsb.columnSets[this.tabId] != null ? String(this.hsb.columnSets[this.tabId]) : "";
         if(raw.length > 0)
         {
            var out:Array = [];
            var bits:Array = raw.split(",");
            var k:int = 0;
            while(k < bits.length && out.length < HsbPillModel.MAX_COLUMNS)
            {
               var id:String = HsbPillModel.columnId(String(bits[k]));
               // A set saved while the tab's stat and Value were listed apart may name
               // one column twice: it is shown once.
               if(id.length > 0 && id != "name" && out.indexOf(id) < 0) { out.push(id); }
               k++;
            }
            if(out.length > 0) { return out; }
         }
         return this.defaultColumns();
      }

      internal function pillColumns():Object
      {
         var on:Array = this.hsb.pills.onFor(this.tabId);
         var i:int = 0;
         while(i < on.length)
         {
            if(on[i].columns is Array && (on[i].columns as Array).length > 0) { return on[i]; }
            i++;
         }
         return null;
      }

      // Purpose: every column the chooser can offer on this tab.
      // Outputs: column ids, each once: the tab's stat, the fixed columns (Tag is the
      //    text the tag editor saves), then one per stat the tab's parts carry.
      //    The tab's stat can be one of the fixed columns (Habs lists its parts by
      //    value), which used to put VALUE in the chooser twice.
      // Dependencies: statId, sizesOnTab, statLabels (filled by learn).
      // Author: Moragar. Last modified: 2026-12-09.
      internal function availableColumns():Array
      {
         var out:Array = [this.statId,"value","mass","variants","maker","category","tag"];
         if(this.sizesOnTab) { out.push("size"); }
         out.push("class");
         var sid:String;
         for(sid in this.statLabels)
         {
            if(out.indexOf(sid) < 0 && sid != this.statId) { out.push(sid); }
         }
         return uniqueIds(out);
      }

      internal function columnLabel(param1:String):String
      {
         if(param1 == "reqskill") { return this.sortWord("reqskill"); }
         if(isCategorySort(param1) && param1 != this.statId && this.statLabels[param1] == null && param1 != "class") { return this.sortWord(param1); }
         if(param1 == this.statId) { return this.statName.length > 0 ? this.statName : "Stat"; }
         var map:Object = {"name":"Name","value":"Value","mass":"Mass","variants":"Variants","maker":"Maker","size":"Size","class":"Class","category":"Category","tag":"Tag"};
         if(map[param1] != null) { return String(map[param1]); }
         if(this.statLabels[param1] != null)
         {
            var s:String = String(this.statLabels[param1]);
            return s.charAt(0).toUpperCase() + s.substring(1).toLowerCase();
         }
         return HsbPillModel.spokenName(param1);
      }

      internal function cellValue(param1:Object, param2:String):*
      {
         if(param2 == "name") { return String(param1.name); }
         if(param2 == this.statId) { return isNaN(Number(param1.stat1)) ? null : Number(param1.stat1); }
         if(param2 == "value") { return param1.value; }
         if(param2 == "mass") { return param1.mass; }
         if(param2 == "variants") { return int(param1.variants); }
         if(param2 == "maker") { return param1.maker; }
         if(param2 == "size") { return String(param1.size).length > 0 ? param1.size : null; }
         if(param2 == "class") { return param1.cls != null && String(param1.cls).length > 0 ? param1.cls : null; }
         if(param2 == "category") { return param1.category != null && String(param1.category).length > 0 ? param1.category : null; }
         // The tag is the part's subtype: a shipped hab room or weapon class, or the
         // text the tag editor saved.
         if(param2 == "tag") { return param1.subtype != null && String(param1.subtype).length > 0 ? String(param1.subtype) : null; }
         return param1.stats != null ? param1.stats[param2] : null;
      }

      internal function tabKeyNow():String
      {
         return this.tabId;
      }

      internal function tabLabel():String
      {
         return this.tabName;
      }

      internal function saveColumns(param1:Array):void
      {
         this.hsb.columnSets[this.tabId] = param1.join(",");
         this.hsb.setSetting("Columns",this.tabId,param1.join(","));
         this.hsb.saveSettings();
         this.rebuild();
         this.invalidate();
      }

      // Reset to default puts the tab's columns and their widths back.
      internal function resetColumns():void
      {
         delete this.hsb.columnSets[this.tabId];
         this.hsb.setSetting("Columns",this.tabId,"");
         if(this.hsb.columnSets[this.tabId + WIDTH_KEY] != null)
         {
            delete this.hsb.columnSets[this.tabId + WIDTH_KEY];
            this.hsb.setSetting("Columns",this.tabId + WIDTH_KEY,"");
         }
         this.dropOldWidths();
         this.widthMap = null;
         this.hsb.saveSettings();
         this.rebuild();
         this.invalidate();
      }

      // Each tab keeps its own sort. "Game order" is saved as an empty value, the same as no
      // saved sort, so both show the game's order rather than the last tab's sort.
      private function applyColumnDefaults():void
      {
         var raw:String = this.hsb.columnSets[this.tabId + "Sort"] != null ? String(this.hsb.columnSets[this.tabId + "Sort"]) : "";
         if(raw.length > 0)
         {
            this.sortDesc = raw.charAt(raw.length - 1) == "-";
            this.sortCol = HsbPillModel.columnId(raw);
         }
         else
         {
            this.sortCol = "";
            this.sortDesc = false;
         }
      }

      // ---- model ---------------------------------------------------------------------------

      private function ctx():Object
      {
         return {"credits":this.hsb.partCredits(),"sizes":this.sizesOnTab,"statIds":this.availableColumns(),"statId":this.statId};
      }

      private function passes(param1:Object, param2:Object, param3:String = null):Boolean
      {
         var on:Array = this.hsb.pills.onFor(param3 != null ? param3 : this.tabId);
         if(this.pillsOut(on)) { on = NO_PILLS; }
         var i:int = 0;
         var unknown:Boolean = false;
         while(i < on.length)
         {
            var t:int = HsbPillModel.test(on[i],param1,param2);
            if(t == 0) { return false; }
            if(t == 2) { unknown = true; }
            i++;
         }
         if(this.findText.length > 0)
         {
            var needle:String = this.findText.toLowerCase();
            if(String(param1.name).toLowerCase().indexOf(needle) < 0 && String(param1.maker).toLowerCase().indexOf(needle) < 0) { return false; }
         }
         if(this.grid && this.makerChip.length > 0 && String(param1.maker) != this.makerChip) { return false; }
         if(this.horizonCat.length > 0 && String(param1.category) != this.horizonCat) { return false; }
         if(unknown) { this.unchecked++; }
         return true;
      }

      // Probe=1: which filter emptied the list (pill ids and how many rows each keeps alone).
      private function notePillsEmpty(param1:Object):void
      {
         var on:Array = this.hsb.pills.onFor(this.tabId);
         var bits:Array = [];
         var i:int = 0;
         while(i < on.length)
         {
            var keep:int = 0;
            var r:int = 0;
            while(r < this.rows.length) { if(HsbPillModel.test(on[i],this.rows[r],param1) != 0) { keep++; } r++; }
            var tabs:Array = on[i].tabs as Array;
            bits.push(String(on[i].id) + (tabs != null && tabs.indexOf("*") >= 0 ? "*" : "") + "=" + keep);
            i++;
         }
         this.hsb.note("PILLS empty tab=" + this.tabId + " rows=" + this.rows.length + " on=" + bits.join(",") + " find=" + this.findText.length + " chip=" + (this.grid && this.makerChip.length > 0 ? 1 : 0));
      }

      // ---- category-specific sorts ---------------------------------------------------------

      // Sort ids for stats the card of a part shows, by the English stat name as the
      // column id (HsbPillModel.columnId). "class" is the class letter of the part, and
      // "reqskill" is the required skill and rank from the card (aRequiredAttributes).
      // Each family lists [sort id, English label]. A family is recognized by its
      // English category name, or by a stat only that family of parts carries.
      private static const SORT_FAMILIES:Object = {
         "reactor":[["powergenerated","Power Generated"],["class","Class"],["crewcapacity","Crew Capacity"],["reqskill","Required Skill"]],
         "grav":[["gravjumpthrust","Grav Jump Thrust"],["class","Class"],["maxpower","Max Power"],["reqskill","Required Skill"]],
         "engine":[["enginethrust","Engine Thrust"],["maneuveringthrust","Maneuvering Thrust"],["maxpower","Max Power"],["class","Class"],["reqskill","Required Skill"]],
         "shield":[["shieldmaxhealth","Shield Max Health"],["shieldregen","Shield Regen"],["maxpower","Max Power"],["class","Class"],["reqskill","Required Skill"]],
         "cargo":[["cargo","Cargo"],["shieldedcargo","Shielded Cargo"]],
         "weapon":[["dps","DPS"],["hulldamage","Hull Damage"],["shielddamage","Shield Damage"],["range","Range"],["maxpower","Max Power"],["class","Class"],["reqskill","Required Skill"]],
         "fuel":[["fuel","Fuel"]],
         "cockpit":[["crewstations","Crew Stations"],["cargo","Cargo"]],
         "hab":[["crewstations","Crew Stations"],["hull","Hull"],["crew","Crew"]]
      };
      private static const SORT_FAMILY_NAMES:Object = {"reactor":"reactor","grav":"grav","engine":"engine","thruster":"engine","shield":"shield","cargo":"cargo","weapon":"weapon","fuel":"fuel","cockpit":"cockpit","hab":"hab"};
      // Stats that name one family. Stats shared by several families (max power, class) do not.
      private static const SORT_FAMILY_STATS:Object = {"powergenerated":"reactor","gravjumpthrust":"grav","enginethrust":"engine","maneuveringthrust":"engine","shieldmaxhealth":"shield","shieldhealth":"shield","shieldedcargo":"cargo","hulldamage":"weapon","shielddamage":"weapon","dps":"weapon","fuel":"fuel"};
      private static const SORT_STAT_ALIASES:Object = {"shieldregen":["shieldregen","shieldregeneration","regen","regeneration","shieldregenrate"],"shieldmaxhealth":["shieldmaxhealth","shieldhealth","maxshieldhealth"],"crewcapacity":["crewcapacity","crew"],"fuel":["fuel","fuelcapacity"],"range":["range","weaponrange"],"enginethrust":["enginethrust","thrust"]};

      // Ten interface languages for the category-specific sort labels. American English is the source.
      internal static const SORT_WORDS:Object = {
         "en":{"powergenerated":"Power Generated","class":"Class","crewcapacity":"Crew Capacity","reqskill":"Required Skill","gravjumpthrust":"Grav Jump Thrust","maxpower":"Max Power","enginethrust":"Engine Thrust","maneuveringthrust":"Maneuvering Thrust","shieldmaxhealth":"Shield Max Health","shieldregen":"Shield Regen","cargo":"Cargo","shieldedcargo":"Shielded Cargo","dps":"DPS","hulldamage":"Hull Damage","shielddamage":"Shield Damage","range":"Range","fuel":"Fuel","crewstations":"Crew Stations","hull":"Hull","crew":"Crew"},
         "de":{"powergenerated":"Erzeugte Energie","class":"Klasse","crewcapacity":"Crew-Kapazit\u00e4t","reqskill":"Ben\u00f6tigte F\u00e4higkeit","gravjumpthrust":"Grav-Sprungschub","maxpower":"Max. Energie","enginethrust":"Triebwerksschub","maneuveringthrust":"Man\u00f6vrierschub","shieldmaxhealth":"Max. Schildst\u00e4rke","shieldregen":"Schildregeneration","cargo":"Fracht","shieldedcargo":"Abgeschirmte Fracht","dps":"DPS","hulldamage":"H\u00fcllenschaden","shielddamage":"Schildschaden","range":"Reichweite","fuel":"Treibstoff","crewstations":"Crew-Stationen","hull":"H\u00fclle","crew":"Crew"},
         "fr":{"powergenerated":"\u00c9nergie g\u00e9n\u00e9r\u00e9e","class":"Classe","crewcapacity":"Capacit\u00e9 d'\u00e9quipage","reqskill":"Comp\u00e9tence requise","gravjumpthrust":"Pouss\u00e9e de saut grav","maxpower":"\u00c9nergie max.","enginethrust":"Pouss\u00e9e moteur","maneuveringthrust":"Pouss\u00e9e de man\u0153uvre","shieldmaxhealth":"Sant\u00e9 max. du bouclier","shieldregen":"R\u00e9g\u00e9n. du bouclier","cargo":"Soute","shieldedcargo":"Soute blind\u00e9e","dps":"DPS","hulldamage":"D\u00e9g\u00e2ts de coque","shielddamage":"D\u00e9g\u00e2ts de bouclier","range":"Port\u00e9e","fuel":"Carburant","crewstations":"Postes d'\u00e9quipage","hull":"Coque","crew":"\u00c9quipage"},
         "it":{"powergenerated":"Energia generata","class":"Classe","crewcapacity":"Capacit\u00e0 equipaggio","reqskill":"Abilit\u00e0 richiesta","gravjumpthrust":"Spinta salto grav","maxpower":"Energia max.","enginethrust":"Spinta motore","maneuveringthrust":"Spinta di manovra","shieldmaxhealth":"Salute max. scudo","shieldregen":"Rigenerazione scudo","cargo":"Carico","shieldedcargo":"Carico schermato","dps":"DPS","hulldamage":"Danni scafo","shielddamage":"Danni scudo","range":"Gittata","fuel":"Carburante","crewstations":"Postazioni equipaggio","hull":"Scafo","crew":"Equipaggio"},
         "es":{"powergenerated":"Energ\u00eda generada","class":"Clase","crewcapacity":"Capacidad de tripulaci\u00f3n","reqskill":"Habilidad requerida","gravjumpthrust":"Empuje de salto grav","maxpower":"Energ\u00eda m\u00e1x.","enginethrust":"Empuje de motor","maneuveringthrust":"Empuje de maniobra","shieldmaxhealth":"Salud m\u00e1x. del escudo","shieldregen":"Regeneraci\u00f3n del escudo","cargo":"Carga","shieldedcargo":"Carga blindada","dps":"DPS","hulldamage":"Da\u00f1o al casco","shielddamage":"Da\u00f1o al escudo","range":"Alcance","fuel":"Combustible","crewstations":"Puestos de tripulaci\u00f3n","hull":"Casco","crew":"Tripulaci\u00f3n"},
         "es-mx":{"powergenerated":"Energ\u00eda generada","class":"Clase","crewcapacity":"Capacidad de tripulaci\u00f3n","reqskill":"Habilidad requerida","gravjumpthrust":"Empuje de salto grav","maxpower":"Energ\u00eda m\u00e1x.","enginethrust":"Empuje de motor","maneuveringthrust":"Empuje de maniobra","shieldmaxhealth":"Salud m\u00e1x. del escudo","shieldregen":"Regeneraci\u00f3n del escudo","cargo":"Carga","shieldedcargo":"Carga blindada","dps":"DPS","hulldamage":"Da\u00f1o al casco","shielddamage":"Da\u00f1o al escudo","range":"Alcance","fuel":"Combustible","crewstations":"Puestos de tripulaci\u00f3n","hull":"Casco","crew":"Tripulaci\u00f3n"},
         "ja":{"powergenerated":"\u751f\u6210\u30d1\u30ef\u30fc","class":"\u30af\u30e9\u30b9","crewcapacity":"\u30af\u30eb\u30fc\u5b9a\u54e1","reqskill":"\u5fc5\u8981\u30b9\u30ad\u30eb","gravjumpthrust":"\u30b0\u30e9\u30f4\u30b8\u30e3\u30f3\u30d7\u63a8\u529b","maxpower":"\u6700\u5927\u30d1\u30ef\u30fc","enginethrust":"\u30a8\u30f3\u30b8\u30f3\u63a8\u529b","maneuveringthrust":"\u6a5f\u52d5\u63a8\u529b","shieldmaxhealth":"\u30b7\u30fc\u30eb\u30c9\u6700\u5927\u5024","shieldregen":"\u30b7\u30fc\u30eb\u30c9\u56de\u5fa9","cargo":"\u8ca8\u7269","shieldedcargo":"\u906e\u853d\u8ca8\u7269","dps":"DPS","hulldamage":"\u8239\u4f53\u30c0\u30e1\u30fc\u30b8","shielddamage":"\u30b7\u30fc\u30eb\u30c9\u30c0\u30e1\u30fc\u30b8","range":"\u5c04\u7a0b","fuel":"\u71c3\u6599","crewstations":"\u30af\u30eb\u30fc\u30b9\u30c6\u30fc\u30b7\u30e7\u30f3","hull":"\u8239\u4f53","crew":"\u30af\u30eb\u30fc"},
         "pl":{"powergenerated":"Wytwarzana energia","class":"Klasa","crewcapacity":"Pojemno\u015b\u0107 za\u0142ogi","reqskill":"Wymagana umiej\u0119tno\u015b\u0107","gravjumpthrust":"Ci\u0105g skoku grav","maxpower":"Maks. energia","enginethrust":"Ci\u0105g silnika","maneuveringthrust":"Ci\u0105g manewrowy","shieldmaxhealth":"Maks. wytrzyma\u0142o\u015b\u0107 tarczy","shieldregen":"Regeneracja tarczy","cargo":"\u0141adunek","shieldedcargo":"\u0141adunek ekranowany","dps":"DPS","hulldamage":"Obra\u017cenia kad\u0142uba","shielddamage":"Obra\u017cenia tarczy","range":"Zasi\u0119g","fuel":"Paliwo","crewstations":"Stanowiska za\u0142ogi","hull":"Kad\u0142ub","crew":"Za\u0142oga"},
         "pt-br":{"powergenerated":"Energia gerada","class":"Classe","crewcapacity":"Capacidade da tripula\u00e7\u00e3o","reqskill":"Habilidade necess\u00e1ria","gravjumpthrust":"Impulso de salto grav","maxpower":"Energia m\u00e1x.","enginethrust":"Impulso do motor","maneuveringthrust":"Impulso de manobra","shieldmaxhealth":"Sa\u00fade m\u00e1x. do escudo","shieldregen":"Regenera\u00e7\u00e3o do escudo","cargo":"Carga","shieldedcargo":"Carga blindada","dps":"DPS","hulldamage":"Dano ao casco","shielddamage":"Dano ao escudo","range":"Alcance","fuel":"Combust\u00edvel","crewstations":"Postos da tripula\u00e7\u00e3o","hull":"Casco","crew":"Tripula\u00e7\u00e3o"},
         "zh-cn":{"powergenerated":"\u751f\u6210\u80fd\u91cf","class":"\u7b49\u7ea7","crewcapacity":"\u8239\u5458\u5bb9\u91cf","reqskill":"\u6240\u9700\u6280\u80fd","gravjumpthrust":"\u5f15\u529b\u8df3\u8dc3\u63a8\u529b","maxpower":"\u6700\u5927\u80fd\u91cf","enginethrust":"\u5f15\u64ce\u63a8\u529b","maneuveringthrust":"\u673a\u52a8\u63a8\u529b","shieldmaxhealth":"\u62a4\u76fe\u6700\u5927\u503c","shieldregen":"\u62a4\u76fe\u6062\u590d","cargo":"\u8d27\u8231","shieldedcargo":"\u5c4f\u853d\u8d27\u8231","dps":"DPS","hulldamage":"\u8239\u4f53\u4f24\u5bb3","shielddamage":"\u62a4\u76fe\u4f24\u5bb3","range":"\u5c04\u7a0b","fuel":"\u71c3\u6599","crewstations":"\u8239\u5458\u5c97\u4f4d","hull":"\u8239\u4f53","crew":"\u8239\u5458"}
      };

      internal static function sortLang(param1:String):String
      {
         var code:String = param1 == null ? "" : String(param1).toLowerCase();
         if(code == "jp") { return "ja"; }
         if(code == "pt" || code == "ptbr" || code == "pt_br") { return "pt-br"; }
         if(code == "zh" || code == "zhhans" || code == "zh_cn" || code == "zh-hans") { return "zh-cn"; }
         if(code == "esmx" || code == "latam" || code == "es_mx") { return "es-mx"; }
         return SORT_WORDS[code] != null ? code : "en";
      }

      internal static function sortPhrase(param1:String, param2:String):String
      {
         var table:Object = SORT_WORDS[sortLang(param1)];
         if(table == null) { table = SORT_WORDS["en"]; }
         var text:String = table[param2] != null ? String(table[param2]) : "";
         if(text.length == 0 && SORT_WORDS["en"][param2] != null) { text = String(SORT_WORDS["en"][param2]); }
         return text;
      }

      private function sortWord(param1:String):String
      {
         if(this.gridLang.length == 0)
         {
            var raw:String = "";
            try { raw = String(Capabilities.language); }
            catch(err:Error) { raw = ""; }
            this.gridLang = sortLang(raw);
         }
         return sortPhrase(this.gridLang,param1);
      }

      // Purpose: the category family of the open list, or "".
      //    1. The English category name, by word: "Reactors", "Reactors (Supplemental)",
      //       "Fuel Tanks (Booster)", "Habs (Shells)" and the like share the family
      //       sorts. "Shielded Cargo" is cargo.
      //    2. Otherwise a stat the parts of the list carry that only one family has (the
      //       headline stat of the tab, or a card stat read this visit), so a category with
      //       another name, a translated one included, still gets the sorts of its family.
      // Inputs: tabName, statId, statLabels, rows. Outputs: a SORT_FAMILIES key or "".
      // Dependencies: SORT_FAMILY_NAMES, SORT_FAMILY_STATS. Called when the sort menu
      //    opens, the sort label is drawn, or a saved sort is checked. Not per frame.
      // Author: Moragar. Last modified: 2026-12-19.
      // The lower-case letter runs of a category name: "Reactors (Supplemental)" gives
      // ["reactors","supplemental"].
      private static function nameWords(param1:String):Array
      {
         var out:Array = [];
         var cur:String = "";
         var lower:String = param1.toLowerCase();
         var i:int = 0;
         while(i <= lower.length)
         {
            var c:String = i < lower.length ? lower.charAt(i) : " ";
            if(c >= "a" && c <= "z") { cur += c; }
            else if(cur.length > 0) { out.push(cur); cur = ""; }
            i++;
         }
         return out;
      }

      internal function sortFamily():String
      {
         var words:Array = HsbBrowser.nameWords(String(this.tabName));
         var w:int = 0;
         while(w < words.length)
         {
            var word:String = String(words[w]);
            if(word.length > 3 && word.charAt(word.length - 1) == "s") { word = word.substr(0,word.length - 1); }
            if(SORT_FAMILY_NAMES[word] != null) { return String(SORT_FAMILY_NAMES[word]); }
            w++;
         }
         if(SORT_FAMILY_STATS[this.statId] != null) { return String(SORT_FAMILY_STATS[this.statId]); }
         var sid:String;
         for(sid in this.statLabels)
         {
            if(SORT_FAMILY_STATS[sid] != null) { return String(SORT_FAMILY_STATS[sid]); }
         }
         var i:int = 0;
         while(i < this.rows.length)
         {
            var st:Object = this.rows[i].stats;
            if(st != null)
            {
               for(sid in st)
               {
                  if(SORT_FAMILY_STATS[sid] != null) { return String(SORT_FAMILY_STATS[sid]); }
               }
            }
            i++;
         }
         return "";
      }

      // The card notice kept for a row, or null when the part was not previewed yet.
      private function rowInfo(param1:Object):Object
      {
         if(param1 == null || this.seen == null) { return null; }
         var c:Object = this.seen[String(param1.id)];
         if(c == null && param1.formId != null) { c = this.seen[String(param1.formId)]; }
         return c != null && c.info != null ? c.info : null;
      }

      // Purpose: the required skill and rank as one sortable text: the skill
      //    name, then the rank padded to 3 digits, so Piloting 2 comes before
      //    Piloting 4 and skills group by name. Inputs: a row. Outputs: the text,
      //    or null when the part needs no skill or was not previewed yet.
      private function skillKey(param1:Object):*
      {
         var info:Object = this.rowInfo(param1);
         var skills:Array = info != null ? info.aRequiredAttributes as Array : null;
         if(skills == null || skills.length == 0 || skills[0] == null) { return null; }
         var name:String = skills[0].sName != null ? String(skills[0].sName) : "";
         if(name.length == 0) { return null; }
         var rank:int = int(skills[0].uRank);
         var pad:String = rank < 10 ? "00" : (rank < 100 ? "0" : "");
         return name.toLowerCase() + "\t" + pad + rank;
      }

      // True when any part of the list was previewed and needs a skill.
      private function anySkill():Boolean
      {
         var i:int = 0;
         while(i < this.rows.length)
         {
            if(this.skillKey(this.rows[i]) != null) { return true; }
            i++;
         }
         return false;
      }

      // Purpose: the category-specific sorts the open list offers, as [id, label].
      //    A stat sort is offered only when it is backed by data: it is the tab
      //    headline stat, or some part of the list carries it from its card. Class
      //    is offered when the class of a part is known, Required Skill when the required skill of a part is known. A sort the menu already lists is left out.
      // Inputs: the family, rows, statId. Outputs: [[id, label]]. Not per frame.
      // Author: Moragar. Last modified: 2026-12-19.
      internal function categorySorts():Array
      {
         var out:Array = [];
         var fam:String = this.sortFamily();
         if(fam.length == 0) { return out; }
         var list:Array = SORT_FAMILIES[fam] as Array;
         var i:int = 0;
         while(list != null && i < list.length)
         {
            var id:String = String(list[i][0]);
            if(this.sortBacked(id)) { out.push([id,this.sortWord(id)]); }
            i++;
         }
         return out;
      }

      private function sortBacked(param1:String):Boolean
      {
         if(param1 == "reqskill") { return this.anySkill(); }
         if(param1 == "class")
         {
            var c:int = 0;
            while(c < this.rows.length)
            {
               if(this.rows[c].cls != null && String(this.rows[c].cls).length > 0) { return true; }
               c++;
            }
            return false;
         }
         var ids:Array = SORT_STAT_ALIASES[param1] != null ? SORT_STAT_ALIASES[param1] as Array : [param1];
         var a:int = 0;
         while(a < ids.length)
         {
            if(String(ids[a]) == this.statId) { return true; }
            a++;
         }
         var i:int = 0;
         while(i < this.rows.length)
         {
            var st:Object = this.rows[i].stats;
            if(st != null)
            {
               a = 0;
               while(a < ids.length)
               {
                  if(st[String(ids[a])] != null) { return true; }
                  a++;
               }
            }
            i++;
         }
         return false;
      }

      // The stat id a category sort reads on this list: the alias some part carries,
      // else the sort id itself.
      private function sortStatId(param1:String):String
      {
         var ids:Array = SORT_STAT_ALIASES[param1] != null ? SORT_STAT_ALIASES[param1] as Array : null;
         if(ids == null) { return param1; }
         var a:int = 0;
         while(a < ids.length)
         {
            if(String(ids[a]) == this.statId) { return String(ids[a]); }
            a++;
         }
         var i:int = 0;
         while(i < this.rows.length)
         {
            var st:Object = this.rows[i].stats;
            if(st != null)
            {
               a = 0;
               while(a < ids.length)
               {
                  if(st[String(ids[a])] != null) { return String(ids[a]); }
                  a++;
               }
            }
            i++;
         }
         return param1;
      }

      internal static function isCategorySort(param1:String):Boolean
      {
         var fam:String;
         for(fam in SORT_FAMILIES)
         {
            var list:Array = SORT_FAMILIES[fam] as Array;
            var i:int = 0;
            while(i < list.length)
            {
               if(String(list[i][0]) == param1) { return true; }
               i++;
            }
         }
         return false;
      }

      // Purpose: a saved category sort that the open list does not offer (another
      //    sort of another category, or its stats not read yet) shows and sorts as Game order,
      //    without changing what is saved. Outputs: the sort id in use.
      private function activeSort():String
      {
         if(this.sortCol.length == 0 || !isCategorySort(this.sortCol)) { return this.sortCol; }
         var cols:Array = this.columns();
         if(cols.indexOf(this.sortCol) >= 0 || (this.sortCol == "class" && cols.indexOf("class") >= 0)) { return this.sortCol; }
         var offered:Array = this.categorySorts();
         var i:int = 0;
         while(i < offered.length)
         {
            if(String(offered[i][0]) == this.sortCol) { return this.sortCol; }
            i++;
         }
         return "";
      }

      // The value a category sort compares for one row.
      private function categorySortValue(param1:Object, param2:String):*
      {
         if(param2 == "reqskill") { return this.skillKey(param1); }
         if(param2 == "class") { return param1.cls != null && String(param1.cls).length > 0 ? param1.cls : null; }
         var sid:String = this.sortNowStat;
         if(sid == this.statId) { return isNaN(Number(param1.stat1)) ? null : Number(param1.stat1); }
         return param1.stats != null && param1.stats[sid] != null ? param1.stats[sid] : null;
      }

      // Resolves the sort in use once before a sort, so each comparison only reads it.
      private var sortNow:String = "";
      private var sortNowStat:String = "";

      private function prepareSort():void
      {
         this.sortNow = this.activeSort();
         this.sortNowStat = isCategorySort(this.sortNow) && this.sortNow != "reqskill" && this.sortNow != "class" ? this.sortStatId(this.sortNow) : this.sortNow;
      }

      private function compare(param1:Object, param2:Object):int
      {
         var sortId:String = this.sortNow;
         if(sortId.length == 0) { return int(param1.order) - int(param2.order); }
         var catSort:Boolean = isCategorySort(sortId);
         var a:* = catSort ? this.categorySortValue(param1,sortId) : this.cellValue(param1,sortId);
         var b:* = catSort ? this.categorySortValue(param2,sortId) : this.cellValue(param2,sortId);
         if(a == null && b == null) { return int(param1.order) - int(param2.order); }
         if(a == null) { return 1; }
         if(b == null) { return -1; }
         var out:int = 0;
         if(a is String || b is String)
         {
            var sa:String = String(a).toLowerCase();
            var sb:String = String(b).toLowerCase();
            out = sa < sb ? -1 : (sa > sb ? 1 : 0);
         }
         else { out = Number(a) < Number(b) ? -1 : (Number(a) > Number(b) ? 1 : 0); }
         if(out == 0) { return int(param1.order) - int(param2.order); }
         return this.sortDesc ? -out : out;
      }

      // Builds the display list (groups, size sub-groups, parts) and the order the game's list
      // is fed in (every matching part, even inside closed groups, so arrows reach them).
      // After the open tab's own parts come the parts of other tabs that a pill names
      // (pillReach): saved rows, never fed to the game's list.
      // The Upgrade list is the game's entries alone: none is left out for the category
      // the player gave it, no saved row joins it, and its groups start open (groupOpen).
      private function rebuild():void
      {
         this.reachShown = 0;
         this.unchecked = 0;
         this.closedRows = 0;
         this.unsortedShown = 0;
         this.movedAway = 0;
         this.movedAwayAll = 0;
         this.movedShown = 0;
         if(this.findListed())
         {
            this.rebuildFind();
            this.checkKeyRow();
            return;
         }
         // A saved tab or a custom category is built from the saved lists, with no game call.
         if(this.browseTab.length > 0 || this.isCustom(this.horizonCat))
         {
            this.rebuildPool();
            this.checkKeyRow();
            return;
         }
         var c:Object = this.ctx();
         var shown:Array = [];
         var i:int = 0;
         // Rows of this tab listed under another category, counted whether or not a filter
         // keeps them, so the hidden count does not call them hidden.
         var awayAll:int = 0;
         while(i < this.rows.length)
         {
            // An upgrade is listed here whatever category the player gave the part:
            // the Upgrade list has no other category to show it under.
            var rowCat:String = !this.upgrade && this.rows[i].category != null ? String(this.rows[i].category) : "";
            if(rowCat.length > 0 && rowCat != this.tabName) { awayAll++; }
            if(this.passes(this.rows[i],c)) { shown.push(this.rows[i]); }
            i++;
         }
         this.movedAwayAll = awayAll;
         if(shown.length == 0 && this.rows.length > 0 && this.hsb.debugging && !this.pillsOut()) { this.notePillsEmpty(c); }
         var self:HsbBrowser = this;
         this.prepareSort();
         shown.sort(function(a:Object, b:Object):int { return self.compare(a,b); });
         this.shownRows = shown;
         var out:Array = [];
         var order:Array = [];
         // A part the player moved to another category leaves this tab's list and shows
         // there (and in Find). A part moved to this tab joins it from the saved lists.
         // Parts missing from both JSON files get their own group, so a new mod stays
         // visible. The game's own tab for a part does not change.
         var rest:Array = [];
         // A part moved to a category of this name is not one of the game's upgrades.
         var moved:Array = this.upgrade ? [] : this.movedHere();
         this.movedShown = moved.length;
         var loose:Array = [];
         i = 0;
         while(i < shown.length)
         {
            var movedRow:Object = shown[i];
            var movedCat:String = !this.upgrade && movedRow.category != null ? String(movedRow.category) : "";
            if(movedCat.length > 0 && movedCat != this.tabName) { }
            else if(String(movedRow.maker) == "Unsorted") { loose.push(movedRow); }
            else { rest.push(movedRow); }
            i++;
         }
         // Find in this tab opens every group that holds a match, so a match is never
         // only a closed header. A group the player then closes stays closed.
         var finding:Boolean = this.findText.length > 0;
         var mode:String = this.hsb.groupMode;
         this.soleTypeKey = "";
         if(mode != "off" && !this.grid && !this.readOnly)
         {
            this.appendModeGroups(out,order,rest,mode,finding);
         }
         else
         {
            i = 0;
            while(i < rest.length)
            {
               out.push({"type":"leaf","row":rest[i],"depth":0,"short":String(rest[i].name)});
               order.push(rest[i]);
               i++;
            }
         }
         // Parts no maker list, keyword, tab or brand names keep their place after the
         // maker groups and before the saved rows; the group is open until closed.
         this.appendBucket(out,order,loose,"u:");
         this.unsortedShown = loose.length;
         this.movedAway = shown.length - rest.length - loose.length;
         // Saved rows go last, so the game rows keep their positions in the fed list.
         this.appendBucket(out,order,moved,"c:");
         var reach:Array = this.pillReach();
         this.reachShown = reach.length;
         this.unchecked += this.reachUnsure;
         this.appendBucket(out,order,reach,"t:");
         this.flat = out;
         this.leaves = order;
         var leafN:int = 0;
         i = 0;
         while(i < out.length)
         {
            if(String(out[i].type) == "leaf") { leafN++; }
            i++;
         }
         this.closedRows = order.length - leafN;
         this.checkKeyRow();
      }

      // Purpose: list rows under the headers the group mode names. rebuild and
      //    rebuildFind both call this, so BY TYPE, BY MAKER, TYPE + MAKER and BY TAG
      //    draw the same headers in the tab list and in an every-category search.
      // Inputs: the output list, the leaf order, the rows, the mode, and whether
      //    Find is narrowing the list. Outputs: headers and the rows of open groups.
      //    A search group starts open while its flag is unset.
      // Dependencies: groupName, groupKey, groupOpen, findOpen, makerGroups, subGroups.
      // Author: Moragar. Last modified: 2026-12-28.
      private function appendModeGroups(param1:Array, param2:Array, param3:Array, param4:String, param5:Boolean):void
      {
         var makers:Array = [];
         var groups:Object = {};
         var i:int = 0;
         while(i < param3.length)
         {
            var m:String = this.groupName(param3[i],param4);
            if(groups[m] == null) { groups[m] = []; makers.push(m); }
            (groups[m] as Array).push(param3[i]);
            i++;
         }
         makers.sort(function(a:String, b:String):int
         {
            if(a == "Unsorted") { return 1; }
            if(b == "Unsorted") { return -1; }
            if(a == "Other" || a == NO_TAG) { return 1; }
            if(b == "Other" || b == NO_TAG) { return -1; }
            return a.toLowerCase() < b.toLowerCase() ? -1 : (a.toLowerCase() > b.toLowerCase() ? 1 : 0);
         });
         // One named type, such as every weapon on WEAPONS: open that type so the
         // maker subgroups are in the list. Unsorted stays its own group. A flag
         // the player already set is left alone, including an explicit close.
         this.soleTypeKey = "";
         if(param4 == "both" && !this.upgrade && makers.length == 1)
         {
            this.soleTypeKey = this.groupKey("m:" + String(makers[0]));
         }
         var g:int = 0;
         while(g < makers.length)
         {
            var maker:String = String(makers[g]);
            var parts:Array = groups[maker] as Array;
            var makerKey:String = this.groupKey("m:" + maker);
            if(param5) { makerKey = this.findKey(makerKey); }
            var openG:Boolean = param5 ? this.findOpen(makerKey) : this.groupOpen(makerKey);
            param1.push({"type":"group","key":makerKey,"label":maker,"rows":parts,"open":openG,"depth":0});
            var subs:Array = param4 == "both" ? this.makerGroups(parts) : this.subGroups(parts);
            var s:int = 0;
            while(s < subs.length)
            {
               var sg:Object = subs[s];
               var nest:Boolean = param4 == "maker" ? (sg.rows.length >= 2 && this.sizesOnTab) : (param4 == "both" && subs.length >= 2);
               if(nest)
               {
                  var key:String = this.groupKey((param4 == "maker" ? "s:" : "k:") + maker + "|" + sg.size);
                  if(param5) { key = this.findKey(key); }
                  var openS:Boolean = param5 ? this.findOpen(key) : this.groupOpen(key);
                  var subName:String = param4 == "maker" ? this.subLabel(sg.size) : String(sg.size);
                  if(openG) { param1.push({"type":"sub","key":key,"label":subName,"rows":sg.rows,"open":openS,"depth":1}); }
                  var r:int = 0;
                  while(r < sg.rows.length)
                  {
                     param2.push(sg.rows[r]);
                     if(openG && openS) { param1.push({"type":"leaf","row":sg.rows[r],"depth":2,"short":this.shortName(sg.rows[r],true)}); }
                     r++;
                  }
               }
               else
               {
                  var q:int = 0;
                  while(q < sg.rows.length)
                  {
                     param2.push(sg.rows[q]);
                     if(openG) { param1.push({"type":"leaf","row":sg.rows[q],"depth":1,"short":this.shortName(sg.rows[q],false)}); }
                     q++;
                  }
               }
               s++;
            }
            g++;
         }
      }

      // Purpose: add one group per category, or the Unsorted group. Moved-here groups
      //    are closed until opened; Unsorted is open until closed, and so are the
      //    groups of parts a pill names on other tabs ("t:", one per category or tab,
      //    headed "From <name>"). The header's count is the number of parts.
      private function appendBucket(param1:Array, param2:Array, param3:Array, param4:String):void
      {
         if(param3 == null || param3.length == 0) { return; }
         var names:Array = [];
         var by:Object = {};
         var i:int = 0;
         while(i < param3.length)
         {
            var label:String = param4 == "u:" ? "Unsorted" : (param4 == "c:" ? "Moved here" : (param4 == "t:" ? "From " + String(param3[i].from) : String(param3[i].category)));
            if(by[label] == null) { by[label] = []; names.push(label); }
            (by[label] as Array).push(param3[i]);
            i++;
         }
         var g:int = 0;
         while(g < names.length)
         {
            var name:String = String(names[g]);
            var parts:Array = by[name] as Array;
            var key:String = param4 + name;
            // Unsorted is open until the player closes it (true here means closed); the
            // group toggle flips the same flag. Find opens it while it holds a match,
            // under a search key, and a close during Find stays closed until the next press.
            if(this.findText.length > 0) { key = this.findKey(key); }
            var openG:Boolean = this.findText.length > 0 ? this.findBucketOpen(key,param4) : (param4 == "u:" || param4 == "t:" ? this.open[key] != true : this.open[key] == true);
            param1.push({"type":"group","key":key,"label":name,"rows":parts,"open":openG,"depth":0});
            var r:int = 0;
            while(r < parts.length)
            {
               param2.push(parts[r]);
               if(openG) { param1.push({"type":"leaf","row":parts[r],"depth":1,"short":this.shortName(parts[r],false)}); }
               r++;
            }
            g++;
         }
      }

      // Makers inside one type. The size field is the maker name, which the group
      // loop already prints.
      private function makerGroups(param1:Array):Array
      {
         var out:Array = [];
         var by:Object = {};
         var i:int = 0;
         while(i < param1.length)
         {
            var maker:String = String(param1[i].maker);
            if(by[maker] == null)
            {
               by[maker] = {"size":maker,"rows":[]};
               out.push(by[maker]);
            }
            by[maker].rows.push(param1[i]);
            i++;
         }
         return out;
      }

      private function kindGroups(param1:Array):Array
      {
         var out:Array = [];
         var by:Object = {};
         var i:int = 0;
         while(i < param1.length)
         {
            var kind:String = this.kindOf(param1[i]);
            if(by[kind] == null)
            {
               by[kind] = {"size":kind,"rows":[]};
               out.push(by[kind]);
            }
            by[kind].rows.push(param1[i]);
            i++;
         }
         return out;
      }

      private function subGroups(param1:Array):Array
      {
         var out:Array = [];
         var by:Object = {};
         var i:int = 0;
         while(i < param1.length)
         {
            var size:String = String(param1[i].size);
            var key:String = size.length > 0 ? size : "-";
            if(by[key] == null)
            {
               by[key] = {"size":size,"rows":[]};
               out.push(by[key]);
            }
            by[key].rows.push(param1[i]);
            i++;
         }
         return out;
      }

      private function subLabel(param1:String):String
      {
         var word:String = this.tabName;
         if(word.length > 3 && word.charAt(word.length - 1).toLowerCase() == "s") { word = word.substring(0,word.length - 1); }
         word = word.charAt(0).toUpperCase() + word.substring(1).toLowerCase();
         return word + " " + param1;
      }

      private function shortName(param1:Object, param2:Boolean):String
      {
         var name:String = String(param1.name);
         var prefix:String = String(param1.prefix);
         if(prefix.length > 0 && name.indexOf(prefix) == 0) { name = name.substring(prefix.length); }
         if(param2 && String(param1.size).length > 0) { name = name.split(String(param1.size)).join(""); }
         name = HsbPillModel.trim(name.split("  ").join(" "));
         return name.length > 0 ? name : String(param1.name);
      }

      // ---- the game's list -----------------------------------------------------------------

      private function palette():Object
      {
         var p:Object = null;
         try { p = this.hsb.kit != null ? this.hostObj()["ModulePalette_mc"] : null; } catch(err:Error) { p = null; }
         return p;
      }

      private function hostObj():Object
      {
         return this.hsb.hostClip();
      }

      private function nativeList():Object
      {
         var p:Object = this.palette();
         if(p == null) { return null; }
         var l:Object = null;
         try { l = p["ModuleEntries_mc"]; } catch(err:Error) { l = null; }
         return l;
      }

      // Feeds the game's list in Horizon's order. The list's own visible flag is false for the
      // duration: vanilla's onListSelectionChanged returns early then, so the re-feed sends no
      // preview of its own. Never feeds an empty list (vanilla's handlers dereference the
      // selected entry); input is paused instead while nothing matches. The pause is
      // written in one place (syncPause), which also keeps the list paused through a feed
      // while the keys stand on a Moved-here row. While the game hides
      // the palette (PartEntries bShowWidget false) no preview is sent either: vanilla hides
      // only the palette clip, so the list would still send one. previewId stays empty, and
      // the next shown PartEntries previews as usual.
      private function refeed():void
      {
         // Search rows and saved rows are not game entries. Feeding them would replace
         // the tab's parts, so a saved tab leaves the game list as it is.
         if(this.findShown.length > 0 || this.browseTab.length > 0 || this.sessionHold || this.cmdKind == "use") { return; }
         // InitializeEntries resets the game list's selection and can fire CHANGE.
         // syncList must not treat that reset as the player moving the selection.
         var held:Boolean = this.syncing;
         this.syncing = true;
         var list:Object = this.nativeList();
         if(list == null || this.readOnly)
         {
            if(!held) { this.syncing = false; }
            return;
         }
         var ids:Array = [];
         var entries:Array = [];
         var i:int = 0;
         while(i < this.leaves.length)
         {
            if(!isSaved(this.leaves[i]))
            {
               ids.push(String(this.leaves[i].id));
               entries.push(this.leaves[i].raw);
            }
            i++;
         }
         try
         {
            if(entries.length == 0)
            {
               this.fedEmpty = true;
               this.syncPause();
               this.fedSig = "empty";
               this.fedCount = 0;
               this.fedHead = 0;
               this.fedTail = 0;
               if(!held) { this.syncing = false; }
               return;
            }
            if(this.fedEmpty)
            {
               this.fedEmpty = false;
               this.syncPause();
            }
            var current:String = "";
            var se:Object = list.selectedEntry;
            current = this.entryId(se);
            var want:String = ids.indexOf(this.selId) >= 0 ? this.selId : (ids.indexOf(current) >= 0 ? current : String(ids[0]));
            var j:int = ids.indexOf(want);
            var was:Boolean = Boolean(list.visible);
            // The game just filled the list in its own order. When Horizon's order is the
            // same (no grouping or sort moved a row), a second fill only redraws the same
            // rows and icons, so only the selection is set.
            var same:Boolean = this.listHolds(list,ids);
            list.visible = false;
            if(!same) { list.InitializeEntries(entries); }
            if(!same || int(list.selectedIndex) != j) { list.selectedIndex = j; }
            list.visible = was;
            // The keys stand on a Moved-here row: the list stays paused through the
            // feed, whether the fill reset its input switch or the clip is a new one.
            if(this.keyRow.length > 0) { this.syncPause(); }
            this.fedSig = "fed";
            this.fedCount = ids.length;
            this.fedHead = ids.length > 0 ? formNum(String(ids[0])) : 0;
            this.fedTail = ids.length > 0 ? formNum(String(ids[ids.length - 1])) : 0;
            this.selId = want;
            this.nativeSel = want;
            this.nativeSelNum = formNum(want);
            this.notePick(want,"list");
            // The feed sets the selection while the list is hidden, so the game sends
            // no preview of its own. A preview here would fire on every rebuild. The
            // player's hover, click and the game's own selection still preview.
         }
         catch(err:Error)
         {
            this.hsb.note("REFEED fault " + err.errorID);
         }
         if(!held) { this.syncing = false; }
      }

      // Purpose: true when the game list already holds these form ids in this order.
      // Inputs: the game list and Horizon's ids. Outputs: a Boolean; a read fault
      //    is false, so the list is fed as before. Dependencies: entryCount,
      //    GetDataForEntry. One pass of N reads, no allocation. Not per frame.
      // Author: Moragar. Last modified: 2026-12-07.
      private function listHolds(param1:Object, param2:Array):Boolean
      {
         try
         {
            var n:int = int(param1.entryCount);
            if(n != param2.length || n == 0) { return false; }
            var i:int = 0;
            while(i < n)
            {
               var d:Object = param1.GetDataForEntry(i);
               if(d == null || d.uFormID == null || this.entryId(d) != String(param2[i])) { return false; }
               i++;
            }
            return true;
         }
         catch(err:Error) { }
         return false;
      }

      // Compares the game list to the last feed by count and the two endpoint form ids.
      // Numbers, not a new signature string. Called when the list can have changed
      // (a part list, a module card, or the list's own change event), not on a frame.
      private function listMoved(param1:Object):Boolean
      {
         try
         {
            var n:int = int(param1.entryCount);
            if(n != this.fedCount) { return true; }
            if(n <= 0) { return false; }
            var head:Number = formNum(this.entryId(param1.GetDataForEntry(0)));
            var tail:Number = formNum(this.entryId(param1.GetDataForEntry(n - 1)));
            if(head != this.fedHead || tail != this.fedTail) { return true; }
            // A grouped list can keep the same ends and still be rewritten in the
            // middle. One pass, only when the list reports a change.
            return !this.listHolds(param1,this.fedIds());
         }
         catch(err:Error)
         {
            return false;
         }
      }

      // The form ids of the last feed, in Horizon's order. Empty before the first feed.
      private function fedIds():Array
      {
         var ids:Array = [];
         var i:int = 0;
         while(i < this.leaves.length)
         {
            if(!isSaved(this.leaves[i])) { ids.push(String(this.leaves[i].id)); }
            i++;
         }
         return ids;
      }

      // A search hit or a saved row: shown in the list, never fed to the game's list.
      private static function isSaved(param1:Object):Boolean
      {
         return param1 != null && String(param1.id).indexOf("find:") == 0;
      }

      // Purpose: make one part the selected one: the highlight, the game's preview and
      //    the game list's own selection.
      // Inputs: the row's form id. Outputs: the game list's selection set to the entry
      //    with that form id, which previews it with the game's own sound and
      //    controller state. When the game list does not hold the id (it was fed
      //    before a rebuild), the list is fed once and searched again; when it still
      //    does not, the preview is sent for the form id itself (previewById), so
      //    the part shown is the part pointed at and never the entry beside it.
      //    Nothing while the lap runs: the game is on another tab at each step.
      //    A Moved-here row picked earlier is no longer the marked one.
      // Dependencies: listIndexOf, refeed, previewById, notePick. Runs on a click, a
      //    rested hover or a landing. Not per frame.
      // Author: Moragar. Last modified: 2026-12-20.
      private function selectPart(param1:String):void
      {
         // The lap is stepping the game through its tabs. A selection now would send a
         // preview for a list that is not the one shown.
         if(this.lap != null || this.cmdKind == "use") { return; }
         var list:Object = this.nativeList();
         if(list == null || this.readOnly || this.browseTab.length > 0 || param1.indexOf("find:") == 0) { return; }
         // The window is showing another tab than the game. A hover or a pick of a
         // part the game is not listing opens that part's category and leaves the
         // window. The game list is not fed with the window's rows.
         if(this.sessionHold && !this.nativeHas(param1))
         {
            var at:int = this.idxByForm.hasOwnProperty(param1) ? int(this.idxByForm[param1]) : -1;
            if(at >= 0) { this.startUse(at,this.ring[at] != null ? String(this.ring[at].name) : "",param1,false); }
            return;
         }
         // The game list's own index for this form id. Counting Horizon's rows gave the
         // wrong index when the list was rebuilt without a new feed (a part moved to
         // another category leaves Horizon's list but stays in the game's until the
         // next feed), so a click picked the part beside it, or nothing.
         var j:int = this.listIndexOf(list,param1);
         if(j < 0)
         {
            if(this.rowById(param1) == null) { return; }
            // One feed per id: a second miss on the same id does not feed again, so a
            // hover cannot feed the list over and over.
            if(this.missId != param1)
            {
               this.missId = param1;
               this.fedSig = "";
               this.refeed();
               list = this.nativeList();
               j = list != null ? this.listIndexOf(list,param1) : -1;
               if(this.hsb.debugging) { this.hsb.note("SELECT miss id=" + param1 + (j >= 0 ? " fed again, found" : " fed again, still missing")); }
            }
            if(j < 0)
            {
               this.previewById(param1);
               return;
            }
         }
         try
         {
            // Publish the pick before the game list moves. Setting selectedIndex fires
            // CHANGE, and syncList would otherwise treat Horizon's own pick as the game
            // moving its selection and scroll that row into view.
            this.selId = param1;
            this.nativeSel = param1;
            this.nativeSelNum = formNum(param1);
            this.previewId = param1;
            var changed:Boolean = int(list.selectedIndex) != j;
            if(changed) { list.selectedIndex = j; }
            // The list sends its own preview only when the selection changes and
            // the list is visible. A feed can leave this row selected with the
            // list hidden, so that change never happens. Place then has to send
            // the preview itself, or select promotes the row the game previewed
            // when the list opened.
            if(changed && Boolean(list.visible)) { this.nativePreviewId = param1; }
            else if(this.nativePreviewId != param1) { this.previewById(param1); }
            this.notePick(param1,"list");
            // The part looked at is this one now, not a Moved-here row picked earlier.
            this.movedSel = "";
         }
         catch(err:Error)
         {
            this.hsb.note("SELECT fault " + err.errorID);
         }
         this.invalidateList();
      }

      // Purpose: remember the form the game list is standing on after vanilla
      //    Update. Update runs first and selects that row while the list is
      //    visible, so the game has previewed it. A later feed can move the
      //    selection with the list hidden and leave this preview in place.
      // Inputs: none. Outputs: nativePreviewId. Dependencies: nativeList.
      //    Called from onParts when the palette is shown. Not per frame.
      private function noteNativePreview():void
      {
         var list:Object = this.nativeList();
         var id:String = "";
         try { id = list != null ? this.entryId(list.selectedEntry) : ""; }
         catch(err:Error) { id = ""; }
         this.nativePreviewId = id;
      }

      // Purpose: send the game's own preview event for one form id.
      // Inputs: the form id. Outputs: one ShipEditor_PreviewShipPart. The only
      //    send site, so a hover and a Place use the same payload.
      // Dependencies: hsb.send. Not per frame.
      private function sendPreview(param1:String):void
      {
         this.hsb.send("ShipEditor_PreviewShipPart",{"uFormID":uint(formNum(param1))});
      }

      // Purpose: preview a listed part the game list cannot select.
      // Inputs: the form id of a row on the open list. Outputs: one
      //    ShipEditor_PreviewShipPart with that form id, the event and payload the
      //    game's own list sends for a selection. Sent once per id: a repeat for
      //    the id already previewed does nothing. Not in upgrade mode: the upgrade
      //    list goes through the game's own handlers only. Not while the lap runs.
      //    Place does not use this path: Place always previews, because
      //    nativePreviewId can name a row SetSelectedIndex never previewed.
      // Dependencies: sendPreview, notePick. Not per frame.
      // Author: Moragar. Last modified: 2026-12-23.
      private function previewById(param1:String):void
      {
         if(this.lap != null) { return; }
         if(this.upgrade || this.nativePreviewId == param1) { return; }
         if(this.data == null || !Boolean(this.data.bShowWidget)) { return; }
         this.selId = param1;
         this.previewId = param1;
         this.nativePreviewId = param1;
         this.notePick(param1,"id");
         this.sendPreview(param1);
         if(this.hsb.debugging) { this.hsb.note("SELECT by id " + param1); }
         this.invalidate();
      }

      // Purpose: preview the exact part Place is about to select.
      // Inputs: the form id being placed. Outputs: one ShipEditor_PreviewShipPart
      //    for that form, sent even when nativePreviewId already names it.
      //    SetSelectedIndex fires no change when the index stays put, and a feed
      //    can select while the list is hidden, so the cached id is not proof the
      //    game previewed this form. Select promotes the current preview, so Place
      //    sends the preview itself immediately before Selected. Not in upgrade
      //    mode, and not while the lap runs or the palette is hidden.
      // Dependencies: sendPreview, notePick. Runs on a Place only. Not per frame.
      // Author: Moragar. Last modified: 2026-12-23.
      private function previewForPlace(param1:String):void
      {
         if(this.lap != null || this.upgrade) { return; }
         if(this.data == null || !Boolean(this.data.bShowWidget)) { return; }
         if(param1.length == 0) { return; }
         this.selId = param1;
         this.previewId = param1;
         this.nativePreviewId = param1;
         this.notePick(param1,"place");
         this.sendPreview(param1);
         if(this.hsb.debugging) { this.hsb.note("PLACE preview " + param1); }
      }

      // Purpose: where a form id sits in the game list. Inputs: the list and the id.
      // Outputs: the entry index, or -1. One pass over the list's entries, on a click
      //    or a landing only. Dependencies: entryCount, GetDataForEntry.
      // Author: Moragar. Last modified: 2026-12-07.
      private function listIndexOf(param1:Object, param2:String):int
      {
         try
         {
            var n:int = int(param1.entryCount);
            var i:int = 0;
            while(i < n)
            {
               var d:Object = param1.GetDataForEntry(i);
               if(d != null && d.uFormID != null && this.entryId(d) == param2) { return i; }
               i++;
            }
         }
         catch(err:Error) { }
         return -1;
      }

      // Purpose: place the pressed part.
      // Inputs: the pressed row's form id. Outputs: one ShipEditor_SelectedShipPart
      //    for exactly that form id. When the game list stands on the pressed
      //    part, the game's own handler sends it, as before. When it does not (the
      //    selection did not follow, or the list does not hold the row), the event
      //    is sent with the pressed form id, the same payload the game's handler
      //    sends. The entry the game list happens to stand on is never placed in
      //    its stead. A part that is not on the open tab's list is not placed: the
      //    game is not offering it. In upgrade mode only the game's own handler
      //    is used; when the list stands on another entry nothing is applied.
      // Dependencies: rowById, selectPart, palette().onListEntrySelected, hsb.send.
      //    Runs on a click or Enter. Not per frame.
      //    This is the vanilla list click, not Add. Add versus Attach is decided
      //    when the player opens the palette: cursor in open space opens Add and
      //    the part is held in open space; a snap under the cursor opens Attach
      //    and the part joins that snap. Horizon does not send Add here.
      // Author: Moragar. Last modified: 2026-12-20.
      private function placePart(param1:String):void
      {
         if(this.lap != null || this.readOnly || this.browseTab.length > 0 || param1.indexOf("find:") == 0) { return; }
         if(this.sessionHold && !this.nativeHas(param1))
         {
            var placeAt:int = this.idxByForm.hasOwnProperty(param1) ? int(this.idxByForm[param1]) : -1;
            if(placeAt >= 0) { this.startUse(placeAt,this.ring[placeAt] != null ? String(this.ring[placeAt].name) : "",param1,true); }
            return;
         }
         if(this.rowById(param1) == null)
         {
            this.hsb.note("PLACE skipped, not on the open list");
            return;
         }
         var wasHeld:String = "";
         try
         {
            var list0:Object = this.nativeList();
            wasHeld = this.entryId(list0 != null ? list0.selectedEntry : null);
         }
         catch(err0:Error) { wasHeld = ""; }
         this.selectPart(param1);
         var self:HsbBrowser = this;
         var finish:Function = function():void
         {
            if(self.lap != null || self.readOnly || self.browseTab.length > 0 || self.rowById(param1) == null) { return; }
            var held:String = "";
            try
            {
               var list:Object = self.nativeList();
               var se:Object = list != null ? list.selectedEntry : null;
               held = self.entryId(se);
            }
            catch(err:Error) { held = ""; }
            if(held == param1)
            {
               // Select promotes the current preview. The cached id is not proof
               // the game previewed this form, so Place always sends it first.
               self.previewForPlace(param1);
               try { self.palette().onListEntrySelected(); }
               catch(err2:Error) { self.hsb.note("PLACE fault " + err2.errorID); }
               return;
            }
            if(self.upgrade)
            {
               self.hsb.note("PLACE skipped, the upgrade list stands on another entry");
               return;
            }
            self.previewForPlace(param1);
            self.notePick(param1,"id");
            self.hsb.send("ShipEditor_SelectedShipPart",{"uFormID":uint(formNum(param1))});
            if(self.hsb.debugging) { self.hsb.note("PLACE by id, the game list stood on another entry"); }
         };
         if(wasHeld != param1 && this.hsb.stage != null) { this.hsb.later(finish); }
         else { finish(); }
      }

      // Purpose: keep the one record of the part the player is looking at.
      // Inputs: the form id of a row on the open list, and how it was picked ("list":
      //    the game list's selection, "id": sent by form id, "start": the row a new
      //    list starts on, "game": the game moved its own selection).
      // Outputs: picked = {formId, name, key, source, row}. The row is kept so the
      //    record still describes the part after the game closes the palette or
      //    moves to another tab (a placed part is then held on the pointer).
      // Dependencies: rowById, cleanText. Runs on the events that change the
      //    selection. Not per frame.
      // Author: Moragar. Last modified: 2026-12-08.
      private function notePick(param1:String, param2:String):void
      {
         var r:Object = this.rowById(param1);
         if(r == null) { return; }
         var name:String = this.cleanText(String(r.name));
         this.picked = {"formId":param1,"name":name,"key":name.toLowerCase(),"source":param2,"row":r};
      }

      // Where the last pick came from ("list", "id", "game", "start"), or "-". For
      // the log line the hub writes when the Assign panel opens.
      internal function pickSource():String
      {
         return this.picked != null && this.picked.source != null ? String(this.picked.source) : "-";
      }

      // Purpose: the part an Assign press is about: the part the Selected Module
      //    card shows. A card with a part name always has one, so ASSIGN is never
      //    dim for a module selected on the ship.
      // Inputs: true when the Assign panel is about to open for the answer (the
      //    plugin may then be asked what a part known by name alone has saved);
      //    false when the card is only painted. Reads hsb.cardData, picked, the
      //    open list and the saved lists.
      // Outputs: a row, or null when the card shows no part name.
      //    0. The card describes a saved row (previewCard): that row, by its form id.
      //    1. The card's name is the picked part's name: the picked part. This is
      //       the case after a click, a hover that rested, a landing, or a placed
      //       part held on the pointer.
      //    2. Else the card shows a module the player selected on the ship; the
      //       game's card carries a name and no form id. It is the one part of
      //       the open list with that name,
      //    3. or else the one part of the open and saved lists with that name
      //       (savedNamed), by its form id.
      //    4. Several parts have the name: a row for all of them (twins: their
      //       form ids). The module is one of them and the card cannot say which,
      //       so a save writes every one, and the panel says so (assignNote).
      //       Picking the part in the list still assigns it alone (rule 1).
      //    5. No list has the name (the game is not offering the part anywhere
      //       Horizon has looked): a row known by its name key, which the plugin
      //       stores under the exact name (nameTarget), and the panel says so.
      // Dependencies: cleanText, picked, rows, savedNamed, twinTarget, nameTarget,
      //    formRow. Runs on an Assign press and when the card is painted (a
      //    ModuleInfo, a part list or another described row), not per frame.
      // Author: Moragar. Last modified: 2026-12-11.
      internal function assignTarget(param1:Boolean = false):Object
      {
         var card:Object = this.hsb.cardData();
         if(card == null || !Boolean(card.bShowWidget)) { return null; }
         // The card describes a saved row (previewCard): that row is the part.
         if(card.hsbRow != null) { return this.formRow(card.hsbRow); }
         var want:String = this.cleanText(card.sModuleName).toLowerCase();
         if(want.length == 0) { return null; }
         if(this.picked != null && String(this.picked.key) == want)
         {
            var live:Object = this.rowById(String(this.picked.formId));
            return live != null ? live : this.picked.row;
         }
         var same:Array = [];
         var ids:Object = {};
         var i:int = 0;
         while(i < this.rows.length)
         {
            if(String(this.rows[i].key) == want)
            {
               same.push(this.rows[i]);
               ids[String(this.rows[i].id)] = true;
            }
            i++;
         }
         if(same.length == 1) { return same[0]; }
         var saved:Array = this.savedNamed(want);
         i = 0;
         while(i < saved.length)
         {
            if(ids[String(saved[i].id)] != true) { same.push(saved[i]); }
            i++;
         }
         if(same.length == 1) { return same[0]; }
         return same.length > 1 ? this.twinTarget(same) : this.nameTarget(this.cleanText(card.sModuleName),param1);
      }

      // Purpose: every saved part with a name, for a module selected on the ship
      //    whose tab is not the open one.
      // Inputs: the lower-cased name. Outputs: rows carrying each part's form id as
      //    its id (a saved row's list id is not one), each form id once; [] for
      //    none. The last answer is kept, so repainting the same card does not
      //    search again.
      // Dependencies: partCache, poolRow. One pass over the saved rows per new card
      //    name. Not per frame.
      // Author: Moragar. Last modified: 2026-12-11.
      private function savedNamed(param1:String):Array
      {
         var memo:String = param1 + "\n" + this.partCacheN;
         if(memo == this.savedNamedKey) { return this.savedNamedRows; }
         this.savedNamedKey = memo;
         var out:Array = [];
         var seenIds:Object = {};
         var t:int = 0;
         while(t < this.partCacheTabs.length)
         {
            var tab:String = String(this.partCacheTabs[t]);
            var rows:Array = this.partCache[tab].rows as Array;
            var i:int = 0;
            while(i < rows.length)
            {
               var id:String = String(rows[i].id);
               if(seenIds[id] != true && String(rows[i].name).toLowerCase() == param1)
               {
                  seenIds[id] = true;
                  var r:Object = this.poolRow(rows[i],tab,out.length);
                  r.id = id;
                  out.push(r);
               }
               i++;
            }
            t++;
         }
         this.savedNamedRows = out;
         return out;
      }

      // Purpose: one Assign row for several parts of one name.
      // Inputs: their rows (two or more). Outputs: a copy of the first, with twins
      //    (every row's key for an Assign line: the form id, or a name key) and
      //    assignNote, the line the panel shows under the part's name. The panel
      //    starts from the first part's maker, type, tag and category.
      // Dependencies: assignLines writes one line per twin.
      // Author: Moragar. Last modified: 2026-12-11.
      private function twinTarget(param1:Array):Object
      {
         var out:Object = {};
         var key:String;
         for(key in param1[0]) { out[key] = param1[0][key]; }
         var ids:Array = [];
         var i:int = 0;
         while(i < param1.length)
         {
            ids.push(param1[i].formId != null && String(param1[i].formId).length > 0 ? String(param1[i].formId) : String(param1[i].id));
            i++;
         }
         out.id = String(ids[0]);
         out.twins = ids;
         out.assignNote = ids.length + " parts have this name. A save here changes all of them; pick one in the parts list to change it alone.";
         return out;
      }

      // Purpose: an Assign row for a module no list names.
      // Inputs: the card's part name as shown; true to ask the plugin what is saved
      //    under that name (the panel is opening). Outputs: a row whose id is the
      //    name key (as entryId builds it for a part with no usable form id), with
      //    the maker, type, tag and category already saved under the name, and
      //    assignNote for the panel. The plugin stores such a row under the exact
      //    name; a part that the maker files name by its form id keeps that row
      //    until it is assigned from the parts list.
      // Dependencies: oneLine, askMakers (one "makers" call for one id, on the
      //    press that opens the panel), the *FromIndex maps.
      // Author: Moragar. Last modified: 2026-12-11.
      private function nameTarget(param1:String, param2:Boolean):Object
      {
         var key:String = oneLine(param1).toLowerCase();
         if(key.length > PART_NAME_CAP) { key = key.substring(0,PART_NAME_CAP); }
         var row:Object = {"id":NAME_KEY + key,"name":param1,"key":param1.toLowerCase()};
         if(param2) { this.askMakers([row]); }
         var maker:String = this.makerFromIndex(String(row.id));
         row.maker = maker;
         row.guess = maker;
         row.partType = this.typeFromIndex(String(row.id));
         row.subtype = this.subFromIndex(String(row.id));
         row.category = this.catFromIndex(String(row.id));
         row.assignNote = "No parts list has shown this part yet, so it is saved under its name.";
         return row;
      }

      // Purpose: the lines of one Assign save.
      // Inputs: as assignLine. Outputs: one line; for a row that stands for several
      //    parts of one name (twinTarget) one line per part, with the same fields.
      // Dependencies: assignLine. Author: Moragar. Last modified: 2026-12-11.
      internal function assignLines(param1:Object, param2:String, param3:String, param4:String, param5:String, param6:String):Array
      {
         var twins:Array = param1 != null && param1.twins is Array ? param1.twins as Array : null;
         if(twins == null || twins.length == 0) { return [this.assignLine(param1,param2,param3,param4,param5,param6)]; }
         var out:Array = [];
         var i:int = 0;
         while(i < twins.length)
         {
            out.push(this.assignLine({"id":String(twins[i]),"name":param1.name},param2,param3,param4,param5,param6));
            i++;
         }
         return out;
      }

      // Purpose: the row the Assign panel shows after a reset. Inputs: the panel's
      //    row. Outputs: for a row Horizon built for the card (twinTarget,
      //    nameTarget) the same part resolved again, so the panel shows what the
      //    reset left; any other row as it is (the list refreshes it in place).
      // Dependencies: assignTarget. Author: Moragar. Last modified: 2026-12-11.
      internal function assignRefresh(param1:Object):Object
      {
         if(param1 == null || param1.assignNote == null) { return param1; }
         var now:Object = this.assignTarget(true);
         return now != null && now.assignNote != null && String(now.key) == String(param1.key) ? now : param1;
      }

      // Purpose: follow the game list when it changes, not on a timer.
      // Inputs: none. Outputs: the highlighted row, and one refeed when the
      //    game rewrote the list. Dependencies: ModuleInfo, PartEntries, and
      //    the list's change event. No file and no per-frame read. A moved
      //    selection gives the keys back from a Moved-here row (endKeys); a first
      //    Down that waits on the last row goes on waiting through the list's wrap
      //    to its first row (keyStep).
      // Author: Moragar. Last modified: 2026-12-10.
      private function syncList():void
      {
         if(this.syncing || !this.visible || this.readOnly || this.data == null || this.lap != null || this.sessionHold || this.cmdKind == "use") { return; }
         var list:Object = this.nativeList();
         if(list == null) { return; }
         this.watchList(list);
         this.syncing = true;
         try
         {
            // The game rewrites its list in its own order and puts the selection back
            // on the first entry. That is not the player moving the selection. Feeding
            // Horizon's order and pick back leaves the scroll where the player left it.
            // Following the reset first would scroll that first part, and its type
            // bucket, to the top of the list.
            if(this.fedSig == "fed" && this.listMoved(list))
            {
               this.refeed();
            }
            else
            {
               var se:Object = list.selectedEntry;
               var id:String = this.entryId(se);
               var idNum:Number = formNum(id);
               if(idNum > 0 && idNum != this.nativeSelNum)
               {
                  this.nativeSelNum = idNum;
                  this.nativeSel = id;
                  this.selId = id;
                  this.previewId = id;
                  this.notePick(id,"game");
                  // The game's selection moved: the keys are its list's again. A first
                  // Down that waits on the last row (keyStep) goes on waiting when the
                  // move is the list's wrap to its first row, which that same Down made.
                  var armed:String = this.endArmed;
                  this.endKeys("list");
                  if(armed.length > 0 && armed != id && idNum == this.firstGameRow()) { this.endArmed = armed; }
                  this.ensureVisible(id);
                  this.invalidate();
               }
            }
         }
         catch(err:Error)
         {
         }
         this.syncing = false;
      }

      // Purpose: hear the game list when it changes its own selection, and hear an
      //    arrow key and the release of Enter before the list does.
      // Inputs: the list clip. Outputs: one listener on the list, and on its parent
      //    one for key presses and one for key releases, both in the capture phase,
      //    which runs before the list's own key handlers whatever the listener order
      //    (onListKey). A clip that is
      //    already watched is left alone. When the list has another parent than the
      //    one listened to, the listener is taken off the old parent first, so only
      //    one parent is ever listened to. Dependencies: syncList, onListKey. Not per
      //    frame.
      // Author: Moragar. Last modified: 2026-12-10.
      private function watchList(param1:Object):void
      {
         if(param1 == null || param1 == this.watchedList) { return; }
         this.watchedList = param1;
         var self:HsbBrowser = this;
         try { param1.addEventListener(Event.CHANGE,function(param2:Event):void { self.syncList(); },false,0,true); }
         catch(err:Error) { }
         var host:Object = null;
         try { host = param1.parent; } catch(err2:Error) { host = null; }
         if(host == this.keyHost) { return; }
         try
         {
            if(this.keyHost != null && this.keyHeard != null)
            {
               this.keyHost.removeEventListener(KEY_PRESS,this.keyHeard,true);
               this.keyHost.removeEventListener(KEY_RELEASE,this.keyHeard,true);
            }
         }
         catch(err3:Error) { }
         this.keyHost = null;
         if(host == null) { return; }
         try
         {
            if(this.keyHeard == null) { this.keyHeard = function(param2:Event):void { self.onListKey(param2); }; }
            host.addEventListener(KEY_PRESS,this.keyHeard,true,0,true);
            host.addEventListener(KEY_RELEASE,this.keyHeard,true,0,true);
            this.keyHost = host;
         }
         catch(err4:Error) { }
      }

      internal function tick():void
      {
         if(!this.visible || this.data == null)
         {
            if(this.dirty && this.visible) { this.paint(); }
            return;
         }
         // Under a popup, a name field or Arrange a hover never picks a part (only Find leaves
         // the list live).
         if(this.findWait > 0 && this.hsb.frame() - this.findWait >= 9)
         {
            this.findWait = 0;
            this.applyFind();
         }
         // The dwell is decided once, on the first settle frame at or after DWELL_FRAMES steps.
         if(this.hoverAt >= 0 && this.hoverId.length > 0 && this.hsb.frame() - this.hoverAt >= DWELL_FRAMES)
         {
            this.hoverAt = -1;
            // A hover that rested while the lap runs previews nothing.
            if(this.lap == null && this.hoverId.indexOf("find:") != 0 && this.hoverId != this.selId && !this.hsb.holdsPointer())
            {
               this.selectPart(this.hoverId);
               // Whether the game's list took the row: the card follows the game from here.
               if(this.hsb.debugging) { this.hsb.note("HOVER pick took=" + (this.selId == this.hoverId ? 1 : 0)); }
            }
         }
         if(this.dirty) { this.paint(); }
         else if(this.listDirty) { this.paintListOnly(); }
      }

      private function ensureVisible(param1:String):void
      {
         var i:int = 0;
         while(i < this.leaves.length)
         {
            var r:Object = this.leaves[i];
            if(String(r.id) == param1)
            {
               var movedName:String = !this.upgrade && r.category != null ? String(r.category) : "";
               if(movedName.length > 0)
               {
                  var ck:String = "c:" + movedName;
                  if(this.open[ck] != true) { this.open[ck] = true; this.rebuild(); }
               }
               else if(String(r.maker) == "Unsorted")
               {
                  if(this.open["u:Unsorted"] == true) { this.open["u:Unsorted"] = false; this.rebuild(); }
               }
               var mode:String = this.hsb.groupMode;
               if(movedName.length == 0 && String(r.maker) != "Unsorted" && mode != "off" && !this.grid)
               {
                  // The same names and keys rebuild gives its groups: the top group by
                  // the mode's column, then the size or the maker group inside it.
                  var gname:String = this.groupName(r,mode);
                  this.openGroup(this.groupKey("m:" + gname));
                  if(mode == "maker" && this.sizesOnTab) { this.openGroup(this.groupKey("s:" + gname + "|" + String(r.size))); }
                  else if(mode == "both") { this.openGroup(this.groupKey("k:" + gname + "|" + String(r.maker))); }
               }
               break;
            }
            i++;
         }
         var at:int = -1;
         var f:int = 0;
         while(f < this.flat.length)
         {
            if(this.flat[f].type == "leaf" && String(this.flat[f].row.id) == param1) { at = f; break; }
            f++;
         }
         if(at < 0) { return; }
         this.showFlat(at);
      }

      // Scrolls the least that brings row param1 of the drawn list into view.
      // Before the first paint the list height is still 0, so every row fails to
      // fit and the walk would yank that row to the top. Leave the scroll alone
      // until the height is known; a later ensureVisible can then scroll only
      // when the row is actually off screen.
      private function showFlat(param1:int):void
      {
         if(this.listH <= 0) { return; }
         if(param1 < this.scroll) { this.scroll = param1; }
         else { while(this.scroll < param1 && !this.fits(this.scroll,param1)) { this.scroll++; } }
      }

      private function perPage():int
      {
         return Math.max(1,int(this.listH / this.pitch));
      }

      private function rowPitch(param1:Object):Number
      {
         var tall:Boolean = param1 != null && param1.type == "group" && this.hsb.density != "detailed" && !this.grid && !this.readOnly;
         return tall ? this.pitch + this.kit.u(GROUP_EXTRA) : this.pitch;
      }

      // True when rows from..to of the tree all show at once.
      private function fits(param1:int, param2:int):Boolean
      {
         var used:Number = 0;
         var i:int = param1;
         while(i <= param2 && i < this.flat.length)
         {
            used += this.rowPitch(this.flat[i]);
            i++;
         }
         return used <= this.listH;
      }

      // The highest scroll position that still fills the list: the last row shows at the bottom.
      private function lastStart():int
      {
         var room:Number = this.listH;
         var i:int = this.flat.length - 1;
         while(i >= 0)
         {
            room -= this.rowPitch(this.flat[i]);
            if(room < 0) { break; }
            i--;
         }
         return Math.max(0,i + 1);
      }

      // ---- categories ----------------------------------------------------------------------

      private function changeCategory(param1:int):void
      {
         if(param1 == 0 || this.upgrade) { return; }
         this.catsThisShow++;
         this.hsb.send("ShipEditor_ChangeModuleCategory",{"iCategoryOffset":param1});
      }

      // Purpose: forget the command in flight. Inputs: none. Outputs: no UsePart or
      //    ShowCategory is waiting, and the generation moves on so a late reply
      //    cannot place or preview. The visible session is not changed here.
      // Dependencies: none. Called when the palette hides, a new show starts, or a
      //    newer command replaces this one.
      // Author: Moragar. Last modified: 2026-12-21.
      private function dropCommand():void
      {
         this.cmdGen++;
         this.cmdKind = "";
         this.cmdIndex = -1;
         this.cmdName = "";
         this.cmdForm = "";
         this.cmdPlace = false;
         this.cmdFrom = -1;
         this.cmdEcho = 0;
         this.cmdPrev = -1;
         this.menuForm = "";
         this.menuRow = null;
      }

      // Purpose: true when this part list must not replace the window.
      // Inputs: the category the game just reported (catIndex) and the command in
      //    flight. Outputs: true for a UsePart landing, one echo of the tab it left,
      //    a stale reply of a replaced UsePart, and a refresh of the category the
      //    game was left on. false when the player moved the category, so the
      //    caller shows that list.
      // Dependencies: dropCommand. Not per frame.
      // Author: Moragar. Last modified: 2026-12-21.
      private function keepSession():Boolean
      {
         if(this.cmdKind == "use")
         {
            if(this.catIndex == this.cmdIndex) { return true; }
            if(this.cmdEcho < 1 && this.catIndex == this.cmdFrom) { this.cmdEcho++; return true; }
            if(this.cmdStale[this.catIndex] == true) { return true; }
            // The game moved somewhere this command did not ask for.
            this.dropCommand();
            this.sessionHold = false;
            this.holdIndex = -1;
            return false;
         }
         if(this.sessionHold && this.cmdStale[this.catIndex] == true) { return true; }
         return this.sessionHold && this.catIndex == this.holdIndex;
      }

      // Purpose: record the game's list in the catalog without touching the window.
      // Inputs: the part list the game just sent. Outputs: idxByForm, the saved
      //    list, and the ring counts. No rebuild, no feed, no preview.
      // Dependencies: notePartCache, askPartCache. Not per frame.
      // Author: Moragar. Last modified: 2026-12-21.
      private function noteNative(param1:Array):void
      {
         var built:Array = [];
         var i:int = 0;
         while(param1 != null && i < param1.length)
         {
            var e:Object = param1[i];
            if(e != null && e.uFormID != null)
            {
               var name:String = String(e.text);
               var partKey:String = this.cleanText(name).toLowerCase();
               var rowId:String = this.entryId(e);
               built.push({"id":rowId,"name":name,"key":partKey,"raw":e,"stat1":Number(e.iStat1),"variants":int(e.iVariants),"disabled":Boolean(e.bDisabled),"order":i});
               this.tabByForm[rowId] = this.nativeName;
               this.idxByForm[rowId] = this.catIndex;
               if(partKey.length > 0)
               {
                  this.tabByPart[partKey] = this.nativeName;
                  this.idxByPart[partKey] = this.catIndex;
               }
            }
            i++;
         }
         this.askPartCache();
         this.notePartCache(this.nativeName,this.cleanText(this.data != null ? this.data.sStatName1 : ""),built);
      }

      // Purpose: true when the game's list holds this form id.
      // Inputs: the form id. Outputs: a Boolean. One pass of the game list.
      // Dependencies: nativeList, listIndexOf. Not per frame.
      // Author: Moragar. Last modified: 2026-12-21.
      private function nativeHas(param1:String):Boolean
      {
         var list:Object = this.nativeList();
         return list != null && param1.length > 0 && this.listIndexOf(list,param1) >= 0;
      }

      // Purpose: select, and optionally place, a form id on the game's current list.
      // Inputs: the form id and true to place it. Outputs: true when the list holds
      //    the id. The selection change is the game's own preview. The window is
      //    not scrolled and not rebuilt. A part the list does not hold is not sent.
      // Dependencies: nativeList, listIndexOf, onListEntrySelected. Not per frame.
      // Author: Moragar. Last modified: 2026-12-21.
      private function selectNative(param1:String, param2:Boolean):Boolean
      {
         var list:Object = this.nativeList();
         var j:int = list != null ? this.listIndexOf(list,param1) : -1;
         if(j < 0) { return false; }
         this.selId = param1;
         this.nativeSel = param1;
         this.nativeSelNum = formNum(param1);
         this.previewId = param1;
         try
         {
            var changed:Boolean = int(list.selectedIndex) != j;
            if(changed) { list.selectedIndex = j; }
            if(changed && Boolean(list.visible)) { this.nativePreviewId = param1; }
            else if(!this.upgrade && this.nativePreviewId != param1) { this.previewById(param1); }
            if(param2)
            {
               var held:String = this.entryId(list.selectedEntry);
               // Place always previews the form it is about to select.
               this.previewForPlace(param1);
               if(held == param1) { this.palette().onListEntrySelected(); }
               else if(!this.upgrade) { this.hsb.send("ShipEditor_SelectedShipPart",{"uFormID":uint(formNum(param1))}); }
            }
         }
         catch(err:Error)
         {
            this.hsb.note("SELECT fault " + err.errorID);
            return false;
         }
         return true;
      }

      // Purpose: select the first game-list entry whose cleaned name matches.
      // Inputs: the part name of a maker-list hit, which has no form id.
      // Outputs: true when an entry matched. Never places. Dependencies: nativeList.
      // Author: Moragar. Last modified: 2026-12-21.
      private function selectNativeName(param1:String):Boolean
      {
         var want:String = this.cleanText(param1).toLowerCase();
         var list:Object = this.nativeList();
         if(list == null || want.length == 0) { return false; }
         try
         {
            var n:int = int(list.entryCount);
            var i:int = 0;
            while(i < n)
            {
               var d:Object = list.GetDataForEntry(i);
               if(d != null && this.cleanText(String(d.text)).toLowerCase() == want) { return this.selectNative(this.entryId(d),false); }
               i++;
            }
         }
         catch(err:Error) { }
         return false;
      }

      // Purpose: open the native category of a part and leave the window as it is.
      // Inputs: the ring index, the tab name, the form id, and true to place on landing.
      // Outputs: one category offset, or none when the game is already there. The
      //    reply is handled by finishUse. A newer call replaces this one; the old
      //    reply is stored and does not place.
      // Dependencies: sendCategory, selectNative. Not per frame.
      // Author: Moragar. Last modified: 2026-12-21.
      private function startUse(param1:int, param2:String, param3:String, param4:Boolean):void
      {
         // The game may already have been sent to the previous pick's tab, while
         // catIndex still names the tab of the last reply. The next offset starts
         // from the tab that command asked for.
         var from:int = this.cmdKind == "use" ? this.cmdIndex : this.catIndex;
         if(this.cmdKind == "use")
         {
            this.cmdPrev = this.cmdIndex;
            this.cmdStale[this.cmdIndex] = true;
         }
         else { this.cmdPrev = -1; }
         this.cmdGen++;
         this.cmdAt = this.cmdGen;
         this.cmdKind = "use";
         this.cmdIndex = param1;
         this.cmdName = param2 != null ? param2 : "";
         this.cmdForm = param3 != null ? param3 : "";
         this.cmdPlace = param4;
         this.cmdFrom = from;
         this.cmdEcho = 0;
         if(this.hsb.debugging) { this.hsb.note("CATEGORIES use index=" + param1 + " place=" + (param4 ? 1 : 0)); }
         if(param1 == from)
         {
            this.finishUse(this.data != null ? this.data.aPartList as Array : null);
            return;
         }
         this.sendCategory(param1 - from);
      }

      // Purpose: the UsePart reply. Inputs: the game's list, already filled.
      // Outputs: the part selected, and placed when the command asked for that,
      //    but only when this reply is still the command in flight and the list
      //    holds the form id. The window stays. The game stays on this category.
      // Dependencies: selectNative, startLap. Not per frame.
      // Author: Moragar. Last modified: 2026-12-21.
      private function finishUse(param1:Array):void
      {
         if(this.cmdKind != "use" || this.cmdAt != this.cmdGen) { return; }
         if(this.catIndex != this.cmdIndex) { return; }
         var formId:String = this.cmdForm;
         var place:Boolean = this.cmdPlace;
         var name:String = this.cmdName;
         this.cmdKind = "";
         this.cmdForm = "";
         this.cmdPlace = false;
         this.cmdPrev = -1;
         delete this.cmdStale[this.catIndex];
         // Hold the window only when the game is now on another tab than the one
         // on screen. A pick on the open tab leaves the window free to refresh.
         if(this.tabName != this.nativeName)
         {
            this.sessionHold = true;
            this.holdIndex = this.catIndex;
         }
         var picked:Boolean = false;
         if(formId.length > 0) { picked = this.selectNative(formId,place); }
         else if(name.length > 0) { picked = this.selectNativeName(name); }
         if(!picked && (formId.length > 0 || name.length > 0))
         {
            this.jumpHintAt = this.tabName;
            this.jumpHint = (name.length > 0 ? name : "The part") + " is not offered here.";
         }
         if(this.lapWanted && this.lap == null) { this.startLap(); }
         this.syncPause();
         if(picked && this.menuForm.length > 0 && this.menuForm == formId) { this.openSavedMenu(); }
      }

      // Purpose: forget the tile click under way. Inputs: none. Outputs: every jump
      //    field cleared. Dependencies: clearLoading.
      // Author: Moragar. Last modified: 2026-12-08.
      private function clearJump():void
      {
         this.clearLoading();
         this.jumpTab = "";
         this.jumpName = "";
         this.jumpIdx = -1;
         this.jumpFromIdx = -1;
         this.jumpEchoes = 0;
         this.jumpRetried = false;
         this.retryTab = "";
         this.retryIdx = -1;
      }

      // Purpose: record what the game reported for one tab of its ring.
      // Inputs: iCategoryIndex, the tab name as the game sent it, the part count and
      //    the locked count.
      // Outputs: true when the entry is stored or refreshed. false when this index is
      //    already known under another name: the game built another ring, and the
      //    caller starts the table over. The first tab seen under a name answers for
      //    that name (ringFirst); a later tab of the same name is marked a twin.
      // Dependencies: none. One small object per tab.
      // Author: Moragar. Last modified: 2026-12-08.
      private function noteRing(param1:int, param2:String, param3:int, param4:int):Boolean
      {
         if(param1 < 0 || param1 >= CAT_CAP || param2.length == 0) { return true; }
         var e:Object = this.ring[param1];
         if(e != null && String(e.name) != param2) { return false; }
         if(e == null)
         {
            e = {"index":param1,"name":param2,"count":param3,"locked":param4,"twin":false};
            if(this.ringFirst.hasOwnProperty(param2)) { e.twin = true; }
            else { this.ringFirst[param2] = param1; }
            this.ring[param1] = e;
            var at:int = this.ringList.length;
            while(at > 0 && int(this.ringList[at - 1].index) > param1) { at--; }
            this.ringList.splice(at,0,e);
            if(this.ringClosed) { this.catTotal = this.ringList.length; }
         }
         else
         {
            e.count = param3;
            e.locked = param4;
         }
         if(this.data != null)
         {
            e.next = this.menuTab(this.data.sNextCategoryName);
            e.prev = this.menuTab(this.data.sPrevCategoryName);
         }
         return true;
      }

      // Purpose: empty the ring table. Inputs: none. Outputs: no tab is known, no
      //    part has a ring index, no probe waits; the tiles are rebuilt on their
      //    next use. Dependencies: none.
      // Author: Moragar. Last modified: 2026-12-08.
      private function clearRing():void
      {
         this.ring = {};
         this.ringList = [];
         this.ringFirst = {};
         this.idxByForm = {};
         this.idxByPart = {};
         this.probeAt = -1;
         this.ringClosed = false;
         this.catTotal = -1;
         this.tileGen++;
      }

      // Purpose: the ring index of a tab by its exact name. Inputs: the name.
      // Outputs: iCategoryIndex of the first tab seen under that name, or -1 when
      //    the ring has no such tab. A name is the last resort: a tile carries its
      //    index, a retry keeps the index it was for (retryIdx), and a part goes by
      //    the index it was listed at (idxByForm, idxByPart), so the second of two
      //    tabs that share a name is not lost. Dependencies: ringFirst.
      // Author: Moragar. Last modified: 2026-12-08.
      private function ringIndexOf(param1:String):int
      {
         return this.ringFirst.hasOwnProperty(param1) ? int(this.ringFirst[param1]) : -1;
      }

      // Purpose: keep the ring a lap just closed. Inputs: the live ring tables.
      // Outputs: savedRing, copied so a later clearRing does not erase it.
      // Dependencies: ringClosed. Once per closed lap. Not per frame.
      // Author: Moragar. Last modified: 2026-12-22.
      private function rememberRing():void
      {
         if(!this.ringClosed || this.ringList.length == 0) { return; }
         var ring:Object = {};
         var list:Array = [];
         var i:int = 0;
         while(i < this.ringList.length)
         {
            var src:Object = this.ringList[i];
            var e:Object = {"index":int(src.index),"name":String(src.name),"count":int(src.count),"locked":int(src.locked),"twin":src.twin == true,"next":src.next != null ? String(src.next) : "","prev":src.prev != null ? String(src.prev) : ""};
            ring[int(e.index)] = e;
            list.push(e);
            i++;
         }
         var forms:Object = {};
         var key:String;
         for(key in this.idxByForm) { forms[key] = this.idxByForm[key]; }
         var parts:Object = {};
         for(key in this.idxByPart) { parts[key] = this.idxByPart[key]; }
         var first:Object = {};
         for(key in this.ringFirst) { first[key] = this.ringFirst[key]; }
         this.savedRing = {"ring":ring,"list":list,"first":first,"forms":forms,"parts":parts,"total":this.ringList.length};
      }

      // Purpose: reuse the saved ring when this Add opened on the same ring.
      // Inputs: the open tab the game just reported. Outputs: true when the saved
      //    ring was restored and no lap is needed. The open name, neighbors, part
      //    count and locked count must match the saved tab at this index.
      // Dependencies: savedRing, menuTab. Once per palette show. Not per frame.
      // Author: Moragar. Last modified: 2026-12-22.
      private function restoreRing():Boolean
      {
         if(this.savedRing == null || this.upgrade || this.data == null) { return false; }
         var saved:Object = this.savedRing.ring[this.catIndex];
         if(saved == null || String(saved.name) != this.nativeName) { return false; }
         if(int(saved.count) != this.tabCount || int(saved.locked) != this.tabLocked) { return false; }
         var next:String = this.menuTab(this.data.sNextCategoryName);
         var prev:String = this.menuTab(this.data.sPrevCategoryName);
         if(String(saved.next) != next || String(saved.prev) != prev) { return false; }
         // Copy the snapshot. noteRing writes count and neighbors into the live
         // entry, and a shared object would change the saved ring under the next check.
         var ring:Object = {};
         var list:Array = [];
         var i:int = 0;
         while(i < this.savedRing.list.length)
         {
            var src:Object = this.savedRing.list[i];
            var e:Object = {"index":int(src.index),"name":String(src.name),"count":int(src.count),"locked":int(src.locked),"twin":src.twin == true,"next":src.next != null ? String(src.next) : "","prev":src.prev != null ? String(src.prev) : ""};
            ring[int(e.index)] = e;
            list.push(e);
            i++;
         }
         var forms:Object = {};
         var parts:Object = {};
         var first:Object = {};
         var key:String;
         for(key in this.savedRing.forms) { forms[key] = this.savedRing.forms[key]; }
         for(key in this.savedRing.parts) { parts[key] = this.savedRing.parts[key]; }
         for(key in this.savedRing.first) { first[key] = this.savedRing.first[key]; }
         this.ring = ring;
         this.ringList = list;
         this.ringFirst = first;
         this.idxByForm = forms;
         this.idxByPart = parts;
         this.ringClosed = true;
         this.catTotal = int(this.savedRing.total);
         this.tileGen++;
         this.retireStaleTabs();
         if(this.hsb.debugging) { this.hsb.note("CATEGORIES ring reused tabs=" + this.ringList.length + " catsent=" + this.catsThisShow); }
         return true;
      }

      // Purpose: cache tabs with the live ring first. Inputs: none. Outputs: tab
      //    names, live ring tabs before leftover cache tabs, so a form id listed
      //    on a live split tab is not claimed by a stale parent name.
      // Dependencies: ringList, partCacheTabs. Called when a pool or Find is built.
      // Author: Moragar. Last modified: 2026-12-22.
      private function cacheTabsLiveFirst():Array
      {
         var out:Array = [];
         var seen:Object = {};
         var i:int = 0;
         while(i < this.ringList.length)
         {
            var name:String = String(this.ringList[i].name);
            if(this.partCache[name] != null && seen[name] != true)
            {
               seen[name] = true;
               out.push(name);
            }
            i++;
         }
         i = 0;
         while(i < this.partCacheTabs.length)
         {
            var tab:String = String(this.partCacheTabs[i]);
            if(seen[tab] != true)
            {
               seen[tab] = true;
               out.push(tab);
            }
            i++;
         }
         return out;
      }

      // Purpose: the live ring index whose saved list holds this form id.
      // Inputs: the form id. Outputs: the index, or -1. Dependencies: ringList, partCache.
      // Author: Moragar. Last modified: 2026-12-22.
      private function liveIndexForForm(param1:String):int
      {
         var i:int = 0;
         while(i < this.ringList.length)
         {
            var name:String = String(this.ringList[i].name);
            var block:Object = this.partCache[name];
            if(block != null && block.byId != null && block.byId[param1] != null) { return int(this.ringList[i].index); }
            i++;
         }
         return -1;
      }

      // Purpose: drop stale cache rows that a live ring tab now lists.
      // Inputs: the closed ring and the saved lists. Outputs: a cache tab whose
      //    exact name is absent from the ring loses each row a same-base live tab
      //    holds. An emptied stale tab is removed. A part no live tab lists stays,
      //    so a narrowed Attach ring can still say that tab is not offered.
      // Dependencies: ringIndexOf, sameCategory, saveCacheTab. Once per closed lap.
      // Author: Moragar. Last modified: 2026-12-22.
      private function retireStaleTabs():void
      {
         if(!this.ringClosed) { return; }
         var t:int = this.partCacheTabs.length - 1;
         while(t >= 0)
         {
            var tab:String = String(this.partCacheTabs[t]);
            if(this.ringIndexOf(tab) < 0)
            {
               var block:Object = this.partCache[tab];
               var rows:Array = block != null ? block.rows as Array : null;
               if(rows != null)
               {
                  var kept:Array = [];
                  var byId:Object = {};
                  var i:int = 0;
                  var moved:Boolean = false;
                  while(i < rows.length)
                  {
                     var id:String = String(rows[i].id);
                     var live:int = this.liveIndexForForm(id);
                     var liveName:String = live >= 0 && this.ring[live] != null ? String(this.ring[live].name) : "";
                     if(live >= 0 && sameCategory(liveName,tab))
                     {
                        this.tabByForm[id] = liveName;
                        moved = true;
                     }
                     else
                     {
                        byId[id] = kept.length;
                        kept.push(rows[i]);
                     }
                     i++;
                  }
                  if(moved)
                  {
                     block.rows = kept;
                     block.byId = byId;
                     if(kept.length == 0)
                     {
                        delete this.partCache[tab];
                        this.partCacheTabs.splice(t,1);
                     }
                     else { this.saveCacheTab(tab); }
                     this.partCacheN = this.countCacheRows();
                     this.reachPool = null;
                  }
               }
            }
            t--;
         }
      }

      private function countCacheRows():int
      {
         var n:int = 0;
         var t:int = 0;
         while(t < this.partCacheTabs.length)
         {
            var rows:Array = this.partCache[String(this.partCacheTabs[t])].rows as Array;
            if(rows != null) { n += rows.length; }
            t++;
         }
         return n;
      }

      // Purpose: write one saved tab. Inputs: the tab name. Outputs: one partsave.
      //    The plugin writes the file later. Dependencies: hsb.callDll.
      // Author: Moragar. Last modified: 2026-12-22.
      private function saveCacheTab(param1:String):void
      {
         var block:Object = this.partCache[param1];
         if(block == null) { return; }
         var rows:Array = block.rows as Array;
         var lines:Array = ["T\t" + param1 + "\t" + String(block.stat)];
         var i:int = 0;
         while(rows != null && i < rows.length)
         {
            var s:Object = rows[i];
            var stat:Number = Number(s.stat1);
            lines.push(String(s.id) + "\t" + String(s.name) + "\t" + (isNaN(stat) ? "" : String(stat)) + "\t" + int(s.variants) + "\t" + (Boolean(s.disabled) ? "1" : "0"));
            i++;
         }
         this.hsb.callDll("partsave",lines.join("\n"));
      }

      // Purpose: remember where a twin's parts are. Two tabs can share a name, and a
      //    name finds only the first, so the parts of a later tab of that name are
      //    kept by ring index.
      // Inputs: the part list of the open tab. Outputs: idxByForm and idxByPart
      //    entries, only when the open tab is a twin. A ring with no shared name
      //    costs one check per landing. Dependencies: ring, cleanText.
      // Author: Moragar. Last modified: 2026-12-08.
      private function noteTwinParts(param1:Array):void
      {
         var here:Object = this.ring[this.catIndex];
         if(here == null || here.twin != true || param1 == null) { return; }
         var i:int = 0;
         while(i < param1.length)
         {
            var e:Object = param1[i];
            if(e != null && e.uFormID != null)
            {
               this.idxByForm[this.entryId(e)] = this.catIndex;
               var key:String = this.cleanText(String(e.text)).toLowerCase();
               if(key.length > 0) { this.idxByPart[key] = this.catIndex; }
            }
            i++;
         }
      }

      // Purpose: the game hid the palette. The ring belongs to one palette show, so
      //    the table, a lap and a click under way all end here.
      // Inputs: none. Outputs: the ring emptied, no lap, no jump, and hidInCall: true
      //    when this hide arrived inside a category call. The next show then keeps
      //    the count of laps started (onParts), so a game that hid the palette on
      //    every category step could not start lap after lap. Any other hide is the
      //    player closing the palette, and the next show starts counting anew.
      // Dependencies: endLap, clearRing, clearJump.
      // Author: Moragar. Last modified: 2026-12-08.
      private function hidePalette():void
      {
         if(this.paletteShown) { this.hidInCall = this.heldFromCall; }
         this.paletteShown = false;
         this.sessionHold = false;
         this.holdIndex = -1;
         this.dropCommand();
         this.endLap("hidden");
         // A lap that finished stays available for the next Add. An unfinished
         // lap is not saved, and the next show reads the ring again.
         if(this.ringClosed) { this.rememberRing(); }
         this.clearRing();
         this.clearJump();
         this.jumpHint = "";
         this.lapWanted = false;
      }

      // Purpose: read the game's whole category ring: one forward lap, run each time
      //    the palette opens. The game only names the open tab and its two neighbors,
      //    so every tab is visited once and the ring table is filled from what the
      //    game itself reports.
      // Inputs: the open tab (catIndex, tabName) and its neighbors in this.data.
      // Outputs: true when the lap started and its first step was sent; the caller
      //    then builds nothing for this tab. false when no lap is needed or allowed:
      //    upgrade mode, a tab with no neighbor, Flight Check open (the lap waits), or
      //    LAP_SHOW_CAP laps already started in this palette show. When the open tab
      //    and both neighbors carry one name, probeRing sends the one step instead.
      // Bounds: one ring trip. Each landing sends one +1 (lapStep) until the start
      //    index returns, at most CAT_CAP steps. A game that stops answering is
      //    caught by checkLoadingCap. No timer, no polling, no file.
      // Dependencies: lapSend, paint, hsb.settle. Author: Moragar. Last modified: 2026-12-08.
      private function startLap():Boolean
      {
         if(this.lap != null) { return true; }
         if(this.upgrade || this.catIndex < 0 || (this.sessionHold ? this.nativeName : this.tabName).length == 0)
         {
            this.lapWanted = false;
            return false;
         }
         // Flight Check takes the category keys while it is open. The lap waits.
         if(this.readOnly) { return false; }
         this.lapWanted = false;
         var next:String = this.data != null ? this.menuTab(this.data.sNextCategoryName) : "";
         var prev:String = this.data != null ? this.menuTab(this.data.sPrevCategoryName) : "";
         // No neighbor: a ring of one tab.
         if(next.length == 0)
         {
            this.ringClosed = true;
            this.catTotal = this.ringList.length;
            return false;
         }
         if(this.lapsThisShow >= LAP_SHOW_CAP)
         {
            this.hsb.note("CATEGORIES lap cap reached");
            return false;
         }
         this.lapsThisShow++;
         // The tab is its own neighbor on both sides by name. That is a ring of one
         // tab, or tabs that share a name; the index tells them apart.
         var lapName:String = this.sessionHold ? this.nativeName : this.tabName;
         if(next == lapName && prev == lapName) { return this.probeRing(); }
         this.lap = {"start":this.catIndex,"startName":lapName,"from":this.catIndex,"steps":0,"seen":{}};
         this.lap.seen[this.catIndex] = true;
         this.lapAt = getTimer();
         this.hsb.note("CATEGORIES lap start at=" + this.catIndex + " " + lapName);
         // "Scanning parts..." is drawn before the first step, so it is on screen
         // while the game builds its lists. The settle keeps the stall guard alive.
         this.hsb.settle();
         if(this.visible && !this.collapsed && !this.sessionHold) { this.paint(); }
         this.lapSend();
         return true;
      }

      // Purpose: tell a ring of one tab from tabs that share one name, when the open
      //    tab and both its neighbors carry that name.
      // Inputs: the open tab. Outputs: one +1. Until the game answers, the ring is
      //    taken as one tab and the open tab is built and usable: nothing waits, no
      //    line is shown, and a game that says nothing costs nothing. The answer
      //    comes as a part list (onParts): the same index is a ring of one tab;
      //    another index is a ring of several, and lapFromProbe goes on as a lap.
      //    Returns true when the game answered inside the call, so that answer was
      //    already built and the caller builds nothing.
      // Bounds: one event. It counts as one of the show's laps (startLap).
      // Dependencies: sendCategory, onParts, lapFromProbe.
      // Author: Moragar. Last modified: 2026-12-08.
      private function probeRing():Boolean
      {
         this.probeAt = this.catIndex;
         this.probeName = this.tabName;
         this.ringClosed = true;
         this.catTotal = this.ringList.length;
         this.hsb.note("CATEGORIES probe at=" + this.catIndex + " " + this.tabName);
         var seen:int = this.heldCount;
         this.sendCategory(1);
         return this.heldCount != seen;
      }

      // Purpose: the probe's +1 landed on another index, so the ring has several
      //    tabs under one name. The landing is the lap's first step.
      // Inputs: probeAt and probeName (the tab the probe left), and the open tab.
      // Outputs: a lap that started at the probe's tab; onParts hands this landing
      //    to lapStep, which sends the next +1. The lap ends on the tab the probe
      //    left, as any lap does. Dependencies: lapStep (through onParts), hsb.settle.
      // Author: Moragar. Last modified: 2026-12-08.
      private function lapFromProbe():void
      {
         var from:int = this.probeAt;
         this.probeAt = -1;
         this.ringClosed = false;
         this.catTotal = -1;
         this.lap = {"start":from,"startName":this.probeName,"from":from,"steps":0,"seen":{}};
         this.lap.seen[from] = true;
         this.lapAt = getTimer();
         this.hsb.note("CATEGORIES lap start at=" + from + " " + this.probeName + " after the probe");
         this.hsb.settle();
         if(this.visible && !this.collapsed) { this.paint(); }
      }

      // Purpose: send the lap's next +1. Inputs: none. Outputs: one
      //    ChangeModuleCategory per turn of the loop. When the game answers inside
      //    the call, that landing runs lapStep, which asks this loop for the next
      //    step instead of calling down again, so the call depth does not grow with
      //    the number of tabs. Dependencies: sendCategory.
      // Author: Moragar. Last modified: 2026-12-08.
      private function lapSend():void
      {
         if(this.lapSending)
         {
            this.lapMore = true;
            return;
         }
         this.lapSending = true;
         do
         {
            this.lapMore = false;
            this.sendCategory(1);
         }
         while(this.lapMore && this.lap != null);
         this.lapSending = false;
      }

      // Purpose: one landing of the lap. Inputs: the open tab, already recorded in
      //    the ring table by onParts. Outputs: true while the lap goes on (the next
      //    +1 was sent, or this list is an echo of the tab the step left). false
      //    when the lap ended on this tab, which the caller then builds:
      //    - the start index came back with the start name: the ring is complete;
      //    - the start index came back under another name, or an index came round a
      //      second time first: the ring changed under the lap, so the table starts
      //      over and one more lap is tried (LAP_SHOW_CAP bounds that);
      //    - CAT_CAP steps were taken.
      // Dependencies: lapSend, endLap, startLap. Not per frame.
      // Author: Moragar. Last modified: 2026-12-08.
      private function lapStep():Boolean
      {
         var lap:Object = this.lap;
         // A second list for the tab the step left is an echo, not a landing. A step
         // that never moves is ended by the stall guard.
         if(this.catIndex == int(lap.from)) { return true; }
         lap.steps = int(lap.steps) + 1;
         var home:Boolean = this.catIndex == int(lap.start);
         if(home && (this.sessionHold ? this.nativeName : this.tabName) == String(lap.startName))
         {
            this.endLap("closed");
            this.ringClosed = true;
            this.catTotal = this.ringList.length;
            this.rememberRing();
            this.retireStaleTabs();
            return false;
         }
         if(home || lap.seen[this.catIndex] == true)
         {
            this.endLap("changed");
            this.clearRing();
            this.noteRing(this.catIndex,this.nativeName,this.tabCount,this.tabLocked);
            this.lapWanted = true;
            return this.startLap();
         }
         if(int(lap.steps) >= CAT_CAP)
         {
            this.endLap("cap");
            return false;
         }
         lap.seen[this.catIndex] = true;
         lap.from = this.catIndex;
         this.lapAt = getTimer();
         this.lapSend();
         return true;
      }

      // Purpose: end the lap. Inputs: the reason, for the log. Outputs: lap cleared
      //    and the tiles marked for a rebuild. Safe to call with no lap running.
      // Author: Moragar. Last modified: 2026-12-08.
      private function endLap(param1:String):void
      {
         if(this.lap == null) { return; }
         this.hsb.note("CATEGORIES lap end " + param1 + " tabs=" + this.ringList.length + " steps=" + int(this.lap.steps));
         if(this.hsb.debugging && param1 == "closed") { this.hsb.note("CATEGORIES open ring=" + this.ringList.length + " first=" + this.openParts + " catsent=" + this.catsThisShow); }
         this.lap = null;
         this.lapMore = false;
         this.tileGen++;
      }

      // Purpose: open one tab of the ring by its reported index.
      // Inputs: the target iCategoryIndex and its name (for the Loading line).
      // Outputs: one ChangeModuleCategory whose offset is the target index minus the
      //    open index. The landing is checked by jumpLanding. Dependencies:
      //    showLoading, sendCategory. Author: Moragar. Last modified: 2026-12-08.
      private function goIndex(param1:int, param2:String):void
      {
         var from:int = this.cmdKind == "use" ? this.cmdIndex : this.catIndex;
         this.sessionHold = false;
         this.holdIndex = -1;
         this.dropCommand();
         this.cmdKind = "show";
         this.jumpTab = param2;
         this.jumpIdx = param1;
         this.jumpFromIdx = from;
         this.jumpEchoes = 0;
         // The game builds the new list on its next update, not inside this call. The
         // card shows Loading now, so that wait reads as the game working.
         this.showLoading(param2);
         this.sendCategory(param1 - from);
      }

      // Purpose: check a part list against the tile click under way.
      // Inputs: the open tab's reported index and name. Outputs: false when no click
      //    is under way or it just landed (the caller builds this tab). true when
      //    this list is not the landing: one echo of the tab the click left is
      //    waited out; anything else means the ring is not the one the table
      //    describes, and jumpAgain takes the click's one retry.
      // Dependencies: clearJump, jumpAgain. Not per frame.
      // Author: Moragar. Last modified: 2026-12-08.
      private function jumpLanding():Boolean
      {
         if(this.jumpIdx < 0) { return false; }
         if(this.catIndex == this.jumpIdx && this.tabName == this.jumpTab)
         {
            this.landJump();
            return false;
         }
         if(this.jumpEchoes < 1 && this.catIndex == this.jumpFromIdx)
         {
            this.jumpEchoes++;
            return true;
         }
         return this.jumpAgain();
      }

      // Purpose: the click reached its tab. Inputs: jumpName, the part a Find hit or
      //    a saved row asked for. Outputs: that part is selected once the list is
      //    built (selectLanded); the jump is cleared. The Find text is not touched.
      // Dependencies: clearJump. Author: Moragar. Last modified: 2026-12-10.
      private function landJump():void
      {
         if(this.jumpName.length > 0) { this.landName = this.jumpName; }
         this.clearJump();
      }

      // Purpose: the one retry of a click that landed somewhere else: the game built
      //    another ring since the lap. The table starts over, one lap reads the new
      //    ring, and the click is sent again for the same index, or by the tab's
      //    exact name when that index now carries another tab (retryJump).
      // Inputs: jumpTab, jumpIdx. Outputs: true when a lap or the retry was sent. false when
      //    the click was given up with the hint, so the open tab is built.
      // Dependencies: startLap, retryJump, holdJump. Author: Moragar. Last modified: 2026-12-08.
      private function jumpAgain():Boolean
      {
         var name:String = this.jumpTab;
         if(this.jumpRetried)
         {
            this.holdJump(name,"ring");
            return false;
         }
         this.hsb.note("CATEGORIES ring changed at=" + this.catIndex + " want=" + name);
         this.jumpRetried = true;
         this.retryIdx = this.jumpIdx;
         this.jumpIdx = -1;
         this.retryTab = name;
         this.clearRing();
         this.noteRing(this.catIndex,this.nativeName,this.tabCount,this.tabLocked);
         this.lapWanted = true;
         if(this.startLap()) { return true; }
         return this.retryJump();
      }

      // Purpose: send a waiting click again once the ring was read anew.
      // Inputs: retryTab, the exact name, and retryIdx, the index the click was for.
      //    Outputs: true when one offset was sent. The target is that index when the
      //    new ring has the name there, so the second of two tabs that share a name
      //    is reached again; else the first tab of that name. false when nothing
      //    waits, when the open tab is the target, or when the new ring has no tab
      //    of that name (the hint is shown).
      // Dependencies: ring, ringIndexOf, sendCategory, holdJump.
      // Author: Moragar. Last modified: 2026-12-08.
      private function retryJump():Boolean
      {
         var name:String = this.retryTab;
         if(name.length == 0) { return false; }
         var idx:int = this.retryIdx;
         this.retryTab = "";
         this.retryIdx = -1;
         var kept:Object = idx >= 0 ? this.ring[idx] : null;
         if(kept == null || String(kept.name) != name) { idx = this.ringIndexOf(name); }
         if(idx < 0)
         {
            this.holdJump(name,"ring");
            return false;
         }
         if(idx == this.catIndex)
         {
            this.landJump();
            return false;
         }
         this.jumpIdx = idx;
         this.jumpFromIdx = this.catIndex;
         this.jumpEchoes = 0;
         // The Loading cap counts from this send, not from the click before the lap.
         this.loadingAt = getTimer();
         this.sendCategory(idx - this.catIndex);
         return true;
      }

      // Purpose: mark the list as waiting for a category and draw that now.
      // Inputs: the target tab. Outputs: loadingTab set and one paint, so the
      //    frame drawn before the game's rebuild already shows it. Cleared by
      //    onParts on landing, by clearJump, when the panel is folded or
      //    read-only, and when the settle cap is reached with no new list.
      //    The cap uses getTimer inside the existing settle; no new listener.
      // Dependencies: paint, settle, checkLoadingCap.
      // Author: Moragar. Last modified: 2026-12-07.
      private function showLoading(param1:String):void
      {
         this.loadingTab = param1;
         this.loadingAt = getTimer();
         this.hsb.settle();
         if(this.visible && !this.collapsed) { this.paint(); }
      }

      // Purpose: drop the Loading line. Inputs: none. Outputs: the flag cleared.
      // Dependencies: none. Author: Moragar. Last modified: 2026-12-07.
      private function clearLoading():void
      {
         this.loadingTab = "";
         this.loadingAt = 0;
      }

      // Purpose: keep settle running while a lap or Loading is up, and end either
      //    at the cap if no new part list arrived. Inputs: getTimer() now. Outputs:
      //    true while the wait is inside the cap, so the hub does not drop its
      //    listener. At the cap a lap is ended and the open tab is built from the
      //    last part list (the tabs seen so far stay as tiles), and a click is given
      //    up, so neither line can stick. This is the lap's stall guard: one
      //    comparison on the hub's existing settle frame, bounded by SETTLE_CAP_MS
      //    after the last landing.
      // Dependencies: endLap, holdJump, onParts. No new listener or timer.
      // Author: Moragar. Last modified: 2026-12-08.
      internal function checkLoadingCap(param1:int):Boolean
      {
         if(this.lap != null)
         {
            if(param1 - this.lapAt <= HorizonShipBuilder.SETTLE_CAP_MS) { return true; }
            this.endLap("stall");
            if(this.retryTab.length > 0) { this.holdJump(this.retryTab,"timeout"); }
            if(this.data != null && Boolean(this.data.bShowWidget)) { this.onParts(this.data); }
            return false;
         }
         if(this.loadingTab.length == 0) { return false; }
         if(param1 - this.loadingAt <= HorizonShipBuilder.SETTLE_CAP_MS) { return true; }
         // No landing came. A stale offset can wrap onto the tab the press left, which
         // looks like an echo, so the press takes its one retry (a lap, then the
         // same index or the exact name) before it is given up.
         if(this.jumpIdx >= 0 && !this.jumpRetried && this.data != null && Boolean(this.data.bShowWidget))
         {
            this.jumpAgain();
            return this.lap != null || this.loadingTab.length > 0;
         }
         this.holdJump(this.loadingTab,"timeout");
         return false;
      }

      // Purpose: stop a click with the short hint. Inputs: the target and a reason:
      //    "ring" when the game's ring has no such tab for what is selected on the
      //    ship, anything else when the game did not answer.
      // Outputs: the jump cleared, the hint set for the open tab, a repaint asked.
      //    The open tab stays the game's own list. Nothing is placed from here.
      // Dependencies: clearJump, invalidate.
      // Author: Moragar. Last modified: 2026-12-08.
      private function holdJump(param1:String, param2:String):void
      {
         this.hsb.note("CATEGORIES jump held " + param1 + " at " + this.tabName + " why=" + param2);
         this.landFormId = "";
         this.landPlace = false;
         this.landName = "";
         this.clearJump();
         this.jumpHintAt = this.tabName;
         this.jumpHint = param2 == "ring" ? param1 + " is not offered for the selected part. Deselect it to see every category." : "Couldn't open " + param1 + " from this tab.";
         this.invalidate();
      }

      // "Bays" agrees with "Bay", and "Grav Drives" with "Grav Drive", because each word
      // is compared whole and a trailing s is only a plural. "Habs" does not agree with
      // "Habs [Deimos]": the bracket is its own token. A substring is never enough.
      private static function typeTokens(param1:String):Array
      {
         var s:String = param1 == null ? "" : param1.toLowerCase();
         var out:Array = [];
         var word:String = "";
         var i:int = 0;
         while(i <= s.length)
         {
            var ch:String = i < s.length ? s.charAt(i) : " ";
            var letter:Boolean = (ch >= "a" && ch <= "z") || (ch >= "0" && ch <= "9");
            if(letter) { word += ch; }
            else if(word.length > 0)
            {
               if(word.length > 3 && word.charAt(word.length - 1) == "s") { word = word.substr(0, word.length - 1); }
               out.push(word);
               word = "";
            }
            i++;
         }
         return out;
      }

      private static function namesAgree(param1:String, param2:String):Boolean
      {
         var x:Array = typeTokens(param1);
         var y:Array = typeTokens(param2);
         // A label with no word does not match another label. Returning true here
         // made a blank category agree with Habs, so the pill kept the wrong rows.
         if(x.length == 0 || y.length == 0) { return false; }
         if(x.length != y.length) { return false; }
         var i:int = 0;
         while(i < x.length)
         {
            if(String(x[i]) != String(y[i])) { return false; }
            i++;
         }
         return true;
      }

      private function menuTab(param1:*):String
      {
         if(param1 == null) { return ""; }
         var raw:String = String(param1);
         if(raw.length == 0) { return ""; }
         return this.cleanText(param1);
      }

      private function makerFromIndex(param1:String):String
      {
         if(this.makerByForm == null) { return ""; }
         var got:* = this.makerByForm[param1];
         // "Unsorted" is the group for parts with no maker, never a maker.
         return got != null && String(got) != "Unsorted" ? String(got) : "";
      }

      private function typeFromIndex(param1:String):String
      {
         if(this.typeByForm == null) { return ""; }
         var got:* = this.typeByForm[param1];
         return got != null ? String(got) : "";
      }

      private function subFromIndex(param1:String):String
      {
         if(this.subByForm == null) { return ""; }
         var got:* = this.subByForm[param1];
         return got != null ? String(got) : "";
      }

      private function catFromIndex(param1:String):String
      {
         if(this.catByForm == null) { return ""; }
         var got:* = this.catByForm[param1];
         return got != null ? String(got) : "";
      }

      // The part type a game tab stands for, keyed by the tab label's base in lower
      // case (the text before " (" or " ["). The weapon classes are their own tabs.
      // A tab that is not here gives its own label as the type (typeForTab), so a
      // part on a tab a mod added is never left without a type.
      private static const TAB_TYPES:Object = {"habs":"Hab","hab":"Hab","weapons":"Weapon","weapon":"Weapon","ballistic":"Weapon","energy":"Weapon","electromagnetic":"Weapon","particle":"Weapon","missiles":"Weapon","missile":"Weapon","structural":"Structural","structure":"Structural","engines":"Engine","engine":"Engine","shields":"Shield","shield":"Shield","reactors":"Reactor","reactor":"Reactor","cargo":"Cargo","grav drives":"Grav Drive","grav drive":"Grav Drive","cockpits":"Cockpit","cockpit":"Cockpit","fuel tanks":"Fuel Tank","fuel tank":"Fuel Tank","gear":"Landing Gear","landing gear":"Landing Gear","equipment":"Equipment","dockers":"Docker","docker":"Docker","bays":"Bay","bay":"Bay","thrusters":"Thruster","thruster":"Thruster","utility":"Utility","miscellaneous":"Miscellaneous","misc":"Miscellaneous","class m":"Class M"};

      // Purpose: the type of a part from the tab the game lists it on, used when the
      //    maker list did not name a type. One rule for the open tab's rows, the
      //    saved rows and Assign.
      // Inputs: the tab label as the game sends it. Outputs: the type. A
      //    parenthetical or a maker bracket does not change the base: "Fuel Tanks
      //    (Booster)" is a fuel tank, "Habs [Deimos]" is a hab. A tab that is not in
      //    the table gives its own base label ("Connectors", "Large Elevators",
      //    "Antares Fulcrum Components", "Mod"); "" only for an empty label.
      // Dependencies: TAB_TYPES, baseCategory. Author: Moragar. Last modified: 2026-12-08.
      internal static function typeForTab(param1:String):String
      {
         var base:String = baseCategory(param1);
         var known:* = TAB_TYPES[base.toLowerCase()];
         if(known is String) { return String(known); }
         return base;
      }

      private function typeFromTab():String
      {
         return typeForTab(this.tabName);
      }

      // Purpose: the weapon class of a tab, in the same words the maker file uses.
      // Inputs: the tab label. Outputs: Energy is the laser tab, Electromagnetic is
      //    EM. Empty for every other tab, so a fuel-tank subtype such as Booster
      //    does not become its own group.
      // Dependencies: baseCategory. Author: Moragar. Last modified: 2026-12-08.
      internal static function subtypeForTab(param1:String):String
      {
         var tab:String = param1 == null ? "" : param1;
         var key:String = baseCategory(tab).toLowerCase();
         if(key == "ballistic") { return "Ballistic"; }
         if(key == "energy") { return "Laser"; }
         if(key == "electromagnetic") { return "EM"; }
         if(key == "particle") { return "Particle"; }
         if(key == "missiles" || key == "missile") { return "Missile"; }
         var open:int = tab.indexOf(" (");
         var close:int = tab.indexOf(")");
         if(open > 0 && close > open + 2)
         {
            var word:String = tab.substring(open + 2,close).toLowerCase();
            if(word == "ballistic") { return "Ballistic"; }
            if(word == "laser" || word == "energy") { return "Laser"; }
            if(word == "em" || word == "electromagnetic") { return "EM"; }
            if(word == "particle") { return "Particle"; }
            if(word == "missile" || word == "missiles") { return "Missile"; }
         }
         return "";
      }

      private function subtypeFromTab():String
      {
         return subtypeForTab(this.tabName);
      }

      // Purpose: the Type group of a part, for the BY TYPE and TYPE + MAKER modes.
      // Inputs: a row. Outputs: the part's type, the word Assign shows as its Type
      //    ("Hab", "Weapon"); "Other" when it has none. A part the player
      //    gave a category goes by that name, and a part with no maker by "Unsorted".
      // The tag (subtype) is not used here. It was once, when a part had one, so a
      //    hab tagged "Mercury Mod" stood under a MERCURY MOD header beside the HAB
      //    group of the untagged habs, in a mode named for the type. A header now
      //    always comes from the one field the mode names; tags have BY TAG (tagOf).
      // Dependencies: none. Author: Moragar. Last modified: 2026-12-13.
      private function kindOf(param1:Object):String
      {
         var cat:String = param1 != null && param1.category != null ? String(param1.category) : "";
         if(cat.length > 0) { return cat; }
         if(param1 != null && String(param1.maker) == "Unsorted") { return "Unsorted"; }
         var kind:String = param1 != null && param1.partType != null ? String(param1.partType) : "";
         if(kind.length > 0) { return kind; }
         return "Other";
      }

      // Purpose: the Tag group of a part, for the BY TAG mode.
      // Inputs: a row. Outputs: its tag (the Tag column: a hab's room, a weapon's
      //    class, or the tag the player gave it in Assign), or NO_TAG, the last group.
      // Dependencies: none. Author: Moragar. Last modified: 2026-12-13.
      private function tagOf(param1:Object):String
      {
         var tag:String = param1 != null && param1.subtype != null ? String(param1.subtype) : "";
         return tag.length > 0 ? tag : NO_TAG;
      }

      // Purpose: the name of the top group a part stands in. Inputs: a row and the
      //    group mode (HorizonShipBuilder.GROUP_MODES). Outputs: the value of the one
      //    field the mode names (Maker, Type or Tag), so a header is never a mix of two.
      // rebuild and ensureVisible both ask here, so the group the list builds and the
      //    group a selection opens are always the same one.
      // Dependencies: kindOf, tagOf. Author: Moragar. Last modified: 2026-12-13.
      private function groupName(param1:Object, param2:String):String
      {
         if(param2 == "tag") { return this.tagOf(param1); }
         if(param2 == "type" || param2 == "both") { return this.kindOf(param1); }
         return String(param1.maker);
      }

      // Purpose: take the plugin's once-per-open index.
      // Inputs: C rows and P rows (form id, maker), or "F" when the plugin could not
      //    read the recipe list.
      // Outputs: makerByForm entries for parts no maker reply has answered yet. A
      //    stored empty maker is an answer (the maker files, or the player, say the
      //    part has none) and is kept. The game list is fed again only when the new
      //    makers moved a row, because a feed can preview a part. The C rows
      //    (categories rebuilt from the recipe list) are not used: the category
      //    tiles are the game's own ring, read by the lap (startLap), so a tile and
      //    its offset never come from a second source.
      // Dependencies: FormatIndex in the plugin, assignMakers, shownOrder, refeed.
      // Author: Moragar. Last modified: 2026-12-08.
      internal function applyIndex(param1:String):void
      {
         // The index arrives after the job thread has filled the maker cache.
         // Ask again for any row the earlier makers reply left unanswered.
         if(param1 == "F")
         {
            if(this.rows != null && this.rows.length > 0 && this.lap == null) { this.askMakers(); this.assignMakers(); }
            return;
         }
         if(param1 == null || param1.length == 0) { return; }
         if(this.makerByForm == null) { this.makerByForm = {}; }
         if(this.classByForm == null) { this.classByForm = {}; }
         var partCount:int = 0;
         var rows:Array = param1.split("\n");
         var i:int = 0;
         while(i < rows.length)
         {
            var bits:Array = String(rows[i]).split("\t");
            if(bits.length >= 3 && String(bits[0]) == "P")
            {
               var id:String = String(bits[1]);
               var maker:String = String(bits[2]);
               // Fill only a part with no answer yet. Do not drop the file's entries,
               // an empty one included.
               if(id.length > 0 && maker.length > 0 && this.makerByForm[id] == null)
               {
                  this.makerByForm[id] = maker;
                  partCount++;
               }
               // The fifth field is the class letter from the ShipModuleClass keyword.
               // A missing field leaves the part unchecked. It is not "no class".
               if(id.length > 0 && bits.length >= 5 && this.classByForm[id] == null)
               {
                  var letter:String = String(bits[4]);
                  if(this.classLetter(letter))
                  {
                     this.classByForm[id] = letter;
                     partCount++;
                  }
               }
            }
            i++;
         }
         if(this.rows != null && this.rows.length > 0 && this.lap == null) { this.askMakers(); }
         if(partCount == 0 && (this.rows == null || this.rows.length == 0)) { return; }
         this.makerGen++;
         if(this.rows != null && this.rows.length > 0 && this.lap == null)
         {
            var before:String = this.shownOrder();
            this.assignMakers();
            this.rebuild();
            // The groups can change with the makers. Only then is the game list fed
            // again, in the order shown.
            if(this.shownOrder() != before) { this.refeed(); }
            this.invalidate();
         }
      }

      // Purpose: the order of the rows shown, to tell whether a regroup moved one.
      // Inputs: none. Outputs: the shown rows' ids, joined. One pass over the shown
      //    rows; called when makers arrive (applyIndex, lateMakers), never per
      //    frame. Dependencies: leaves.
      // Author: Moragar. Last modified: 2026-12-08.
      private function shownOrder():String
      {
         var ids:Array = [];
         var i:int = 0;
         while(this.leaves != null && i < this.leaves.length)
         {
            ids.push(String(this.leaves[i].id));
            i++;
         }
         return ids.join(",");
      }

      // Purpose: one sentence in a card above the parts list, inside the view:
      //    "Scanning parts..." while the lap runs, else the hint of a click that
      //    could not reach its tab.
      // Inputs: the panel width, the content pad, and the header's bottom.
      //    Outputs: the y where the list starts. Nothing is drawn with no sentence.
      //    The card wraps the sentence and stays below the header, so it is
      //    not clipped by the 37px gap between the view and the panel.
      // Dependencies: HsbKit.card. Draws only; it sends nothing. Not per frame.
      // Author: Moragar. Last modified: 2026-12-08.
      private function paintScanBanner(param1:Number, param2:Number, param3:Number):Number
      {
         var line:String = this.lap != null && !this.sessionHold ? "Scanning parts..." : this.jumpHint;
         if(line.length == 0) { return param3; }
         var k:HsbKit = this.kit;
         var t:TextField = k.text(13,HsbKit.TEXT,true);
         t.multiline = true;
         t.wordWrap = true;
         var room:Number = param1 - param2 * 2;
         var w:Number = room < 420 ? room : 420;
         if(w < 80) { w = room; }
         t.width = w - 24;
         k.put(t,line);
         t.height = t.textHeight + 6;
         var h:Number = t.height + 16;
         var y:Number = param3;
         if(y < 0) { y = 0; }
         k.card(this.graphics,param2,y,w,h,8);
         this.add(t,param2 + 12,y + 8);
         return y + h + 8;
      }

      // Purpose: a category name safe to store. Inputs: raw text. Outputs: at most
      //    96 characters, with tabs and line breaks removed. Dependencies: none.
      // Author: Moragar. Last modified: 2026-12-06.
      private function cleanCatName(param1:String):String
      {
         var out:String = "";
         var i:int = 0;
         while(i < param1.length && out.length < 96)
         {
            var ch:String = param1.charAt(i);
            if(ch != "\t" && ch != "\n" && ch != "\r") { out += ch; }
            i++;
         }
         while(out.length > 0 && out.charAt(0) == " ") { out = out.substr(1); }
         while(out.length > 0 && out.charAt(out.length - 1) == " ") { out = out.substr(0,out.length - 1); }
         return out;
      }

      // Purpose: load the player's own categories once per visit.
      // Inputs: the plugin reply from "cats". Outputs: customNames, from the "C" lines.
      //    The "T" lines an earlier version stored (a walked tab list) are not read:
      //    the tabs are read from the game on every palette show. An empty reply
      //    means the file is not in memory yet, and the next part list asks again.
      // Dependencies: callDll. One call per visit, not per frame, and no file here.
      // Author: Moragar. Last modified: 2026-12-08.
      private function seedCategories():void
      {
         if(this.catsAsked || this.upgrade) { return; }
         var text:String = this.hsb.callDll("cats","");
         if(text == null || text.length == 0) { return; }
         this.catsAsked = true;
         if(text == "-") { return; }
         var customs:Array = [];
         var lines:Array = text.split("\n");
         var i:int = 0;
         while(i < lines.length)
         {
            var line:String = String(lines[i]);
            if(line.indexOf("\t") == 1 && line.charAt(0) == "C")
            {
               var name:String = this.cleanCatName(line.substring(2));
               if(name.length > 0 && customs.indexOf(name) < 0) { customs.push(name); }
            }
            i++;
         }
         this.customNames = customs;
         this.catsSent = this.customText();
         this.tileGen++;
      }

      // Purpose: the player's own categories as the plugin stores them.
      // Inputs: customNames. Outputs: one "C<tab>name" line each. Dependencies: cleanCatName.
      // Author: Moragar. Last modified: 2026-12-08.
      private function customText():String
      {
         var lines:String = "";
         var i:int = 0;
         while(i < this.customNames.length)
         {
            var custom:String = this.cleanCatName(String(this.customNames[i]));
            if(custom.length > 0) { lines += "C\t" + custom + "\n"; }
            i++;
         }
         return lines;
      }

      // Purpose: remember the player's own categories.
      // Inputs: customNames. Outputs: one "catsave" call when the list changed since
      //    the plugin last took it; an unchanged list is not sent. The plugin writes
      //    categories_user.txt on the job thread and keeps any tab lines an earlier
      //    version stored there. makers.json is not written.
      // Dependencies: callDll, customText. Not called per frame.
      // Author: Moragar. Last modified: 2026-12-08.
      private function saveCategories():void
      {
         var lines:String = this.customText();
         if(this.catsSent != null && lines == this.catsSent) { return; }
         if(this.hsb.callDll("catsave",lines) == "ok") { this.catsSent = lines; }
      }

      private function catIcon(param1:String):String
      {
         var n:String = param1.toLowerCase();
         var map:Array = [["weapon","cat:weapons"],["engine","cat:engines"],["reactor","cat:reactors"],["grav","cat:gravdrives"],["shield","cat:shields"],["fuel","cat:fueltanks"],["cargo","cat:cargo"],["cockpit","cat:cockpits"],["hab","cat:habs"],["bay","cat:bays"],["dock","cat:dockers"],["gear","cat:gear"],["struct","cat:structural"],["equip","cat:equipment"]];
         var i:int = 0;
         while(i < map.length)
         {
            if(n.indexOf(String(map[i][0])) >= 0) { return String(map[i][1]); }
            i++;
         }
         return "cat:other";
      }

      // ---- find ----------------------------------------------------------------------------

      // Purpose: keep each listed part's maker for Find with every category.
      // Inputs: rows after assignMakers. Outputs: seenParts makers. One pass of
      //    the open tab's rows per landing. Dependencies: seenParts.
      // Author: Moragar. Last modified: 2026-12-07.
      private function noteSeenMakers():void
      {
         if(this.upgrade) { return; }
         var i:int = 0;
         while(i < this.rows.length)
         {
            var seen:Object = this.seenParts[String(this.rows[i].key)];
            if(seen != null && this.rows[i].maker != null) { seen.maker = String(this.rows[i].maker); }
            i++;
         }
      }

      // Purpose: whether the list shows Find hits from every category and not the
      //    open tab's rows. Inputs: findShown, findAll, findPool. Outputs: true or false;
      //    never true for the Upgrade Ship list (findEverywhere).
      // Dependencies: findEverywhere, findPool. Author: Moragar. Last modified: 2026-12-12.
      private function findListed():Boolean
      {
         return this.findShown.length > 0 && this.findEverywhere() && this.findPool() > 0;
      }

      // Purpose: whether a list row is drawn as the selected part.
      // Inputs: the row. Outputs: true for the game row the selection stands on, and
      //    for the Find hit of that same part while Find hits are listed, so a pick
      //    stays marked in the results that are kept. Dependencies: findListed.
      // Author: Moragar. Last modified: 2026-12-10.
      private function rowSelected(param1:Object):Boolean
      {
         if(param1 == null || this.selId.length == 0) { return false; }
         if(String(param1.id) == this.selId) { return true; }
         return isSaved(param1) && param1.formId != null && String(param1.formId) == this.selId;
      }

      // Purpose: how many names Find with every category can search.
      // Inputs: none. Outputs: the saved part lists, the maker list rows and the
      //    parts seen this session. Zero means only the open tab's list can be searched.
      // Dependencies: partCacheN, catalog, seenCount.
      // Author: Moragar. Last modified: 2026-12-07.
      private function findPool():int
      {
         return this.partCacheN + (this.catalog != null ? this.catalog.length : 0) + this.seenCount;
      }

      // The list's empty-state line when the Find text matches nothing in this category.
      internal function findMissText():String
      {
         var shown:String = this.findText.length > 24 ? this.findText.substring(0,23) + "\u2026" : this.findText;
         if(this.findInPills())
         {
            var on:Array = this.hsb.pills.onFor(this.tabId);
            return "No matches for \u201C" + shown + "\u201D in " + (on.length == 1 ? cutName(String(on[0].name),24) : "the " + on.length + " pills that are on");
         }
         if(this.findEverywhere() && this.findPool() > 0)
         {
            return "No matches for \u201C" + shown + "\u201D in any category";
         }
         var cat:String = this.tabName.length > 0 ? this.tabName.toUpperCase() : "this category";
         return "No matches for \u201C" + shown + "\u201D in " + cat;
      }

      // Purpose: the second line of the empty list while Find looked inside the pills
      //    that are on: it names the FIND IN side that searches without them.
      // Inputs: none. Outputs: the sentence. It names the switch's last side (every
      //    category): the part is not in the pills, so the widest search is the one
      //    most likely to find it.
      // Dependencies: scopeLabels, HsbPillModel.onFor.
      // Author: Moragar. Last modified: 2026-12-13.
      internal function findPillHint():String
      {
         var onePill:Boolean = this.hsb.pills.onFor(this.tabId).length == 1;
         var sides:Array = this.scopeLabels(SCOPE_NAME_MAX);
         return "Find looked in what the " + (onePill ? "pill lists" : "pills list") + " \u00B7 " + String(sides[sides.length - 1]) + " above searches without " + (onePill ? "it" : "them");
      }

      // Purpose: ask once for the maker list's names and game tabs.
      // Inputs: none. Outputs: catalog, or null when the plugin has no rows.
      // Dependencies: hsbDll "catalog". No file is opened here. Not per keystroke.
      private function askCatalog():void
      {
         if(this.catalog != null) { return; }
         var host:Object = this.hostObj();
         var code:Object = null;
         try { code = host != null ? host["BGSCodeObj"] : null; } catch(err:Error) { code = null; }
         var fn:Function = code != null ? code["hsbDll"] as Function : null;
         if(fn == null) { this.catalog = []; return; }
         var back:* = null;
         try { back = fn.call(code, "catalog", ""); } catch(err:Error) { back = null; }
         // An empty reply means the maker file is not in memory yet. Leave catalog
         // unset so the next pause asks again. A reply with rows is kept for the visit.
         if(back == null || String(back).length == 0) { return; }
         var rows:Array = [];
         if(back != null)
         {
            var lines:Array = String(back).split("\n");
            var i:int = 0;
            while(i < lines.length)
            {
               var bits:Array = String(lines[i]).split("\t");
               if(bits.length >= 2 && String(bits[0]).length > 0 && String(bits[1]).length > 0)
               {
                  rows.push({"name":String(bits[0]),"tab":String(bits[1]),"maker":bits.length >= 3 ? String(bits[2]) : ""});
               }
               i++;
            }
         }
         this.catalog = rows;
      }

      // The typed text stays in the field. The list waits until typing pauses.
      private function scheduleFind():void
      {
         var now:int = this.hsb.frame();
         this.findWait = now == 0 ? 1 : now;
         // The typing pause is 9 steps of 1/60 s; the settle is held until it is due.
         this.hsb.holdFor(int(11 * 1000 / 60));
         this.invalidate();
      }

      private function applyFind():void
      {
         var text:String = this.findText;
         while(text.length > 0 && (text.charAt(0) == " " || text.charAt(0) == "\t")) { text = text.substr(1); }
         while(text.length > 0 && (text.charAt(text.length - 1) == " " || text.charAt(text.length - 1) == "\t")) { text = text.substr(0,text.length - 1); }
         // A new query starts with every search group open. The same query applied
         // again keeps a group the player closed.
         if(text != this.findShown) { this.resetFindGroups(); }
         this.findShown = text;
         this.askCatalog();
         this.askPartCache();
         this.rebuild();
         this.scroll = 0;
         this.invalidate();
      }

      // Purpose: matches from every category, grouped by the category the part shows in.
      // Inputs: findShown, the saved part lists, catalog, seenParts. Outputs: flat and
      //    leaves. At most 48 hits. The saved lists come first: they hold every tab the
      //    game has shown, with form ids, and a part the player moved is listed under its
      //    new category. These rows are not fed to the game. A click opens the part's
      //    tab with one category event and selects it there; a click on the hit of
      //    the selected part places it (jumpFind). The hits stay listed after either.
      // Dependencies: poolRow, askPoolMakers. Not per keystroke: after the typing pause.
      // Author: Moragar. Last modified: 2026-12-10.
      private function rebuildFind():void
      {
         var needle:String = this.findShown.toLowerCase();
         var hits:Array = [];
         var named:Object = {};
         var i:int = 0;
         if(this.partCacheN > 0) { this.askPoolMakers(); }
         var order:Array = this.cacheTabsLiveFirst();
         var t:int = 0;
         var ids:Object = {};
         while(t < order.length && hits.length < 48)
         {
            var cacheTab:String = String(order[t]);
            var cacheRows:Array = this.partCache[cacheTab].rows as Array;
            var c:int = 0;
            while(c < cacheRows.length && hits.length < 48)
            {
               var cached:Object = cacheRows[c];
               var cachedKey:String = String(cached.name).toLowerCase();
               if(ids[String(cached.id)] != true)
               {
                  ids[String(cached.id)] = true;
                  named[cachedKey] = true;
                  var cachedMaker:String = this.makerFromIndex(String(cached.id));
                  if(cachedKey.indexOf(needle) >= 0 || cachedMaker.toLowerCase().indexOf(needle) >= 0)
                  {
                     var hit:Object = this.poolRow(cached,cacheTab,hits.length);
                     hit.id = "find:c" + hits.length;
                     // A Find hit selects on landing, as before; only a saved-list row places.
                     hit.findOnly = true;
                     // Leave category as the player's category. BY TYPE reads partType
                     // when category is empty. The category fallback uses findTab.
                     hits.push(hit);
                  }
               }
               c++;
            }
            t++;
         }
         while(this.catalog != null && i < this.catalog.length)
         {
            var src:Object = this.catalog[i];
            var name:String = String(src.name);
            var maker:String = String(src.maker);
            if(named[name.toLowerCase()] == true) { i++; continue; }
            named[name.toLowerCase()] = true;
            if(hits.length < 48 && (name.toLowerCase().indexOf(needle) >= 0 || maker.toLowerCase().indexOf(needle) >= 0))
            {
               // The tab name is not a type. BY TYPE reads partType, the same word
               // the tab list uses. Category stays empty unless the player moved the part.
               hits.push({"id":"find:" + i,"name":name,"maker":maker,"category":"","findTab":String(src.tab),"findName":name,"order":i,"size":"","partType":typeForTab(String(src.tab)),"subtype":"","stat1":NaN,"variants":0,"disabled":false,"key":name.toLowerCase()});
            }
            i++;
         }
         // Find across categories stops at 48 hits; say so once per search in the log.
         if(hits.length >= 48 && this.hsb.debugging && this.findCapNoted != this.findShown)
         {
            this.findCapNoted = this.findShown;
            this.hsb.note("FIND cap 48 reached before the parts seen this visit; type more letters");
         }
         // Parts a part list showed that the maker list does not name. Their tab is
         // the exact tab they were listed on.
         var s:int = 0;
         for(var seenKey:String in this.seenParts)
         {
            if(hits.length >= 48) { break; }
            var seen:Object = this.seenParts[seenKey];
            if(seen == null || named[seenKey] == true || seenKey.indexOf(needle) < 0) { continue; }
            var seenMaker:String = seen.maker != null ? String(seen.maker) : "";
            // The form id the part list gave, so the landing finds this part and not a
            // part with the same name. A Find hit selects on landing; it does not place.
            var seenId:String = seen.id != null ? String(seen.id) : "";
            var seenType:String = seenId.length > 0 ? this.typeFromIndex(seenId) : "";
            if(seenType.length == 0) { seenType = typeForTab(String(seen.tab)); }
            hits.push({"id":"find:s" + s,"formId":seenId,"findOnly":true,"name":String(seen.name),"maker":seenMaker,"category":"","findTab":String(seen.tab),"findName":String(seen.name),"order":100000 + s,"size":"","partType":seenType,"subtype":"","stat1":NaN,"variants":0,"disabled":false,"key":seenKey});
            s++;
         }
         this.hsb.note("FIND every category saved=" + this.partCacheN + " list=" + (this.catalog != null ? this.catalog.length : 0) + " seen=" + this.seenCount + " hits=" + hits.length);
         var out:Array = [];
         var order:Array = [];
         var mode:String = this.hsb.groupMode;
         // Grouping off keeps the category headers. Any other mode uses the same
         // headers the tab list uses, so BY MAKER during a search is still BY MAKER.
         if(mode != "off" && !this.grid && !this.readOnly)
         {
            var rest:Array = [];
            var loose:Array = [];
            i = 0;
            while(i < hits.length)
            {
               var hitMaker:String = hits[i].maker != null ? String(hits[i].maker) : "";
               if(hitMaker.length == 0 || hitMaker == "Unsorted") { loose.push(hits[i]); }
               else { rest.push(hits[i]); }
               i++;
            }
            this.appendModeGroups(out,order,rest,mode,true);
            this.appendBucket(out,order,loose,"u:");
         }
         else
         {
            var names:Array = [];
            var by:Object = {};
            i = 0;
            while(i < hits.length)
            {
               var label:String = String(hits[i].category).length > 0 ? String(hits[i].category) : String(hits[i].findTab);
               if(by[label] == null) { by[label] = []; names.push(label); }
               (by[label] as Array).push(hits[i]);
               i++;
            }
            var g:int = 0;
            while(g < names.length)
            {
               var catName:String = String(names[g]);
               var parts:Array = by[catName] as Array;
               var catKey:String = this.findKey("f:" + catName);
               // Search groups start open so the matches are in view. A press closes
               // the header in findShut, and the group stays closed until pressed again.
               var openG:Boolean = this.findOpen(catKey);
               out.push({"type":"group","key":catKey,"label":catName,"rows":parts,"open":openG,"depth":0});
               var r:int = 0;
               while(r < parts.length)
               {
                  order.push(parts[r]);
                  if(openG) { out.push({"type":"leaf","row":parts[r],"depth":1,"short":String(parts[r].name)}); }
                  r++;
               }
               g++;
            }
         }
         this.shownRows = hits;
         this.flat = out;
         this.leaves = order;
      }

      // Purpose: a press on a Find hit or a saved row.
      // Inputs: the row's id. Outputs: the part's tab is opened and the part selected
      //    there (beginJump). A saved-list row is placed too. A Find hit is placed by
      //    a press on the hit that is already the selected part: the results stay
      //    listed after a pick, so the game's own row is not there to press.
      // Dependencies: beginJump, findListed, rowById. On a press only.
      // Author: Moragar. Last modified: 2026-12-10.
      private function jumpFind(param1:String):void
      {
         var i:int = 0;
         while(i < this.leaves.length)
         {
            if(String(this.leaves[i].id) == param1)
            {
               var formId:String = this.leaves[i].formId != null ? String(this.leaves[i].formId) : "";
               var again:Boolean = formId.length > 0 && formId == this.selId && (this.findListed() || this.leaves[i].findOnly == true);
               // The results of a search of every category stay listed on the tab the
               // pick opens: with a pill on there, Find stays on the categories.
               if(this.findListed()) { this.findPill = false; }
               // The first press selects, as before. The next press uses the same
               // mode as a row of the open tab: the part menu, or placement.
               if(again && this.hsb.partMenu) { this.askSavedMenu(this.leaves[i]); return; }
               this.beginJump(String(this.leaves[i].findTab), String(this.leaves[i].findName), formId, this.leaves[i].findOnly != true || again);
               return;
            }
            i++;
         }
      }

      // Purpose: go to the part of a Find hit or a saved row.
      // Inputs: the tab the part was listed on, its name, its form id ("" for a maker
      //    list hit, which has only a name), and true when a landing places it.
      // Outputs: the part selected on the open tab when it is listed here; else one
      //    category change by ring index (goIndex) and the selection on landing; else
      //    the hint, when the game's ring has no such tab for what is selected on the
      //    ship. The Find text and its results stay as they are: only the field's
      //    clear (x) or Esc while typing empties them. Typing ends, as ENTER ends it,
      //    so the keys and the scene are the game's again for the part just picked.
      // Dependencies: resolveIndex, goIndex, selectLanded.
      // Author: Moragar. Last modified: 2026-12-10.
      private function beginJump(param1:String, param2:String, param3:String = "", param4:Boolean = false):void
      {
         if(param1 == null || param1.length == 0) { return; }
         var name:String = param2 != null ? param2 : "";
         var formId:String = param3 != null ? param3 : "";
         this.clearJump();
         this.jumpHint = "";
         if(this.findOn && this.hsb.debugging) { this.hsb.note("FIND end why=pick kept=" + (this.findText.length > 0 ? 1 : 0)); }
         this.findOn = false;
         this.hsb.endText(this);
         var idx:int = this.resolveIndex(param1,name,formId);
         if(idx < 0)
         {
            this.holdJump(param1,"ring");
            return;
         }
         // UsePart: the game opens the part's category. The window, its pill, its
         // scroll and its groups stay. The game is left on that category.
         var dest:String = this.ring[idx] != null ? String(this.ring[idx].name) : param1;
         this.startUse(idx,dest,formId,param4 && formId.length > 0);
      }

      // Purpose: the ring index of the tab a Find hit or a saved row lives on.
      // Inputs: the tab named by the hit, the part name, and the form id ("" for a
      //    maker list hit). Outputs: iCategoryIndex, the open index when the part is
      //    on the open list, or -1 when the ring has no such tab.
      //    The index the part was listed at in this palette show comes first
      //    (idxByForm, idxByPart): with two tabs of one name, a name finds only the
      //    first. With a form id the tab is then the one a part list showed that id
      //    on, then the exact name; nothing is guessed. A maker list hit names only a base tab
      //    ("Habs"), so the tab the name was last listed on comes first, then the
      //    exact name, then the first ring tab with the same base, then a plural or
      //    bracket match.
      // Dependencies: idxByForm, idxByPart, tabByForm, tabByPart, ringIndexOf,
      //    baseCategory, sameCategory.
      // Author: Moragar. Last modified: 2026-12-08.
      private function resolveIndex(param1:String, param2:String, param3:String):int
      {
         if(param3.length > 0 && this.nativeHas(param3)) { return this.catIndex; }
         var key:String = param2.length > 0 ? this.cleanText(param2).toLowerCase() : "";
         var seenAt:int = -1;
         if(param3.length > 0) { if(this.idxByForm.hasOwnProperty(param3)) { seenAt = int(this.idxByForm[param3]); } }
         else if(key.length > 0 && this.idxByPart.hasOwnProperty(key)) { seenAt = int(this.idxByPart[key]); }
         if(seenAt >= 0 && this.ring[seenAt] != null) { return seenAt; }
         var listed:* = param3.length > 0 ? this.tabByForm[param3] : (key.length > 0 ? this.tabByPart[key] : null);
         var at:int = listed != null ? this.ringIndexOf(String(listed)) : -1;
         if(at >= 0) { return at; }
         // The saved name can be a parent tab a category mod later split. The live
         // tab that lists this form id wins over that missing name.
         if(param3.length > 0)
         {
            at = this.liveIndexForForm(param3);
            if(at >= 0) { return at; }
         }
         at = this.ringIndexOf(param1);
         if(at >= 0 || param3.length > 0) { return at; }
         if(key.length > 0 && sameCategory(this.tabName,param1) && this.partHere(param2)) { return this.catIndex; }
         var i:int = 0;
         while(i < this.ringList.length)
         {
            if(baseCategory(String(this.ringList[i].name)) == baseCategory(param1)) { return int(this.ringList[i].index); }
            i++;
         }
         i = 0;
         while(i < this.ringList.length)
         {
            if(sameCategory(String(this.ringList[i].name),param1)) { return int(this.ringList[i].index); }
            i++;
         }
         return -1;
      }

      private function partHere(param1:String):Boolean
      {
         var want:String = this.cleanText(param1).toLowerCase();
         if(want.length == 0) { return false; }
         var i:int = 0;
         while(i < this.rows.length)
         {
            if(String(this.rows[i].key) == want) { return true; }
            i++;
         }
         return false;
      }

      // Purpose: select the part a Find hit or a saved row asked for, on the tab that
      //    was just built.
      // Inputs: landFormId (the part's form id, "" for a maker list hit), landName,
      //    and landPlace (a saved row was clicked, so the part is placed too).
      // Outputs: with a form id the row is found by that id or not at all; a part
      //    with the same name is never taken for it. A maker list hit has only a
      //    name and selects the first part of that name; it is never placed. A part
      //    the game left out of this list (level, vendor, or the module selected on
      //    the ship) gets a hint and is not placed: nothing is sent for a part the
      //    game is not offering.
      // Dependencies: rowById, selectPart, placePart. Author: Moragar. Last modified: 2026-12-08.
      private function selectLanded():void
      {
         var formId:String = this.landFormId;
         var place:Boolean = this.landPlace;
         this.landFormId = "";
         this.landPlace = false;
         if(this.landName.length == 0 && formId.length == 0) { return; }
         var landed:String = this.cleanText(this.landName);
         this.landName = "";
         var hit:String = "";
         if(formId.length > 0)
         {
            if(this.rowById(formId) != null) { hit = formId; }
         }
         else
         {
            var want:String = landed.toLowerCase();
            var i:int = 0;
            while(i < this.rows.length)
            {
               if(String(this.rows[i].key) == want) { hit = String(this.rows[i].id); break; }
               i++;
            }
         }
         if(hit.length > 0)
         {
            this.selectPart(hit);
            this.ensureVisible(hit);
            // A saved row click places the part, as a click on a game row does.
            if(place) { this.placePart(hit); }
            return;
         }
         this.jumpHintAt = this.tabName;
         this.jumpHint = (landed.length > 0 ? landed : "The part") + " is not offered here.";
         this.invalidate();
      }

      // The key that closes the category grid, as a word in a hint line: Esc with the
      // keyboard, the game's Cancel button with a controller (hsb.closeCap).
      private function closeWord():String
      {
         return this.hsb.padOn ? HsbKit.capWords(this.hsb.closeCap()) : "Esc";
      }

      internal function startFind():void
      {
         if(this.readOnly) { return; }
         // The overlay covers the Find field and its results. Typing from it searches
         // every category, so it closes and the scope is every category.
         if(this.grid)
         {
            this.grid = false;
            this.gridFocus = -1;
            this.findAll = true;
         }
         // The Find key and the SEARCH chip both land here: typing needs the field on
         // screen, so a folded Search sub-panel opens first.
         if(this.subFolded(HorizonShipBuilder.FOLD_SEARCH)) { this.hsb.setFolds([HorizonShipBuilder.FOLD_SEARCH],false); }
         this.findOn = true;
         this.hsb.beginText(this);
         this.invalidate();
      }

      // The field's clear (x): empties the text and the filter and ends typing, as Esc does.
      private function clearFind():void
      {
         this.findText = "";
         this.findShown = "";
         this.findWait = 0;
         this.resetFindGroups();
         if(this.findOn) { this.stopFind(); }
         this.afterFilter();
      }

      private function stopFind():void
      {
         this.findOn = false;
         this.hsb.endText(this);
         this.invalidate();
      }

      // Ends typing and keeps the text as a filter, as ENTER does. Find holds the keyboard and,
      // through capture, every press on screen, so the hub ends it whenever the field leaves the
      // screen, a popup opens or the player presses outside the browser.
      internal function endFind(param1:String = ""):void
      {
         if(this.findOn && this.hsb.debugging) { this.hsb.note("FIND end why=" + param1); }
         if(this.findOn) { this.stopFind(); }
      }

      override internal function onKey(param1:String):Boolean
      {
         if(this.naming.length > 0)
         {
            if(param1 == "cancel")
            {
               this.naming = "";
               this.nameText = "";
               this.hsb.endText(this);
               this.invalidate();
               return true;
            }
            if(param1 == "ok") { this.commitName(); return true; }
            if(param1 == "bksp" && this.nameText.length > 0)
            {
               this.nameText = this.nameText.substring(0,this.nameText.length - 1);
               this.invalidate();
               return true;
            }
            return true;
         }
         if(!this.findOn)
         {
            if(this.grid) { return this.gridKey(param1); }
            if(this.keyRow.length > 0) { return this.movedKey(param1); }
            return false;
         }
         if(param1 == "cancel")
         {
            if(this.hsb.debugging) { this.hsb.note("FIND end why=key cancel"); }
            this.clearFind();
            return true;
         }
         if(param1 == "ok" || param1 == "tab")
         {
            if(this.hsb.debugging) { this.hsb.note("FIND end why=key " + param1); }
            this.stopFind();
            return true;
         }
         if(param1 == "bksp" && this.findText.length > 0)
         {
            this.findText = this.findText.substring(0,this.findText.length - 1);
            this.scheduleFind();
            return true;
         }
         if(param1 == "del") { this.findText = ""; this.findShown = ""; this.findWait = 0; this.resetFindGroups(); this.afterFilter(); return true; }
         return true;
      }

      override internal function onChar(param1:int):void
      {
         if(this.naming.length > 0)
         {
            if(param1 < 32 || this.nameText.length >= 24) { return; }
            var ch:String = String.fromCharCode(param1);
            if(ch == "\t") { return; }
            this.nameText += ch;
            this.invalidate();
            return;
         }
         if(!this.findOn || param1 < 32 || this.findText.length >= 32) { return; }
         this.findText += String.fromCharCode(param1);
         this.scheduleFind();
      }

      private function gridKey(param1:String):Boolean
      {
         var tiles:Array = this.gridTilesSorted();
         if(tiles.length == 0) { return false; }
         if(this.gridFocus < 0) { this.gridFocus = Math.max(0,this.gridActive()); }
         var step:int = 0;
         if(param1 == "left" || param1 == "tabprev") { step = -1; }
         else if(param1 == "right" || param1 == "tab") { step = 1; }
         else if(param1 == "up") { step = -GRID_COLS; }
         else if(param1 == "down") { step = GRID_COLS; }
         if(step != 0)
         {
            this.gridFocus = HorizonShipBuilder.clampInt(this.gridFocus + step,0,tiles.length - 1);
            var row:int = int(this.gridFocus / GRID_COLS);
            if(row < this.scroll) { this.scroll = row; }
            else if(this.gridVis > 0 && row >= this.scroll + this.gridVis) { this.scroll = row - this.gridVis + 1; }
            this.invalidate();
            return true;
         }
         if(param1 == "ok" && this.gridFocus >= 0)
         {
            // The same path as a press on the tile, so a custom category opens too.
            if(this.gridFocus < tiles.length) { this.onAct("cat",String(tiles[this.gridFocus].id)); }
            return true;
         }
         return false;
      }

      // The tile of the open category, -1 when the ring has not shown it yet.
      private function gridActive():int
      {
         var tiles:Array = this.gridTilesSorted();
         var i:int = 0;
         while(i < tiles.length)
         {
            if(tiles[i].active == true) { return i; }
            i++;
         }
         return -1;
      }

      private function afterFilter():void
      {
         this.rebuild();
         this.scroll = 0;
         this.refeed();
         this.invalidate();
      }

      internal function afterPills():void
      {
         this.afterFilter();
      }

      // ---- input ---------------------------------------------------------------------------

      // Purpose: follow the pointer over the list. Inputs: the pointer, or -1 when it
      //    left the box. Outputs: hoverId, the row under the pointer ("" for none),
      //    and a settle when it changed. A row of the game's list is then selected
      //    after a short rest (tick), which makes the game describe it on the
      //    Selected Module card. A row the game is not listing on the open tab (a
      //    Moved-here row, a saved row, a Find hit from another tab) is described on
      //    the card by Horizon on the next settle frame (previewRow), with no rest:
      //    nothing is sent to the game for it.
      // Dependencies: hitAt, hsb.holdFor and settle. Runs on a pointer move the
      //    plugin fed; does nothing while the row under the pointer is the same.
      // Author: Moragar. Last modified: 2026-12-11.
      override internal function onHover(param1:Number, param2:Number):void
      {
         var id:String = "";
         if(param1 >= 0)
         {
            var hit:Object = this.hitAt(param1,param2);
            if(hit != null && String(hit.id) == "leaf") { id = String(hit.data); }
         }
         if(id == this.hoverId) { return; }
         var saved:Boolean = id.indexOf("find:") == 0 || this.hoverId.indexOf("find:") == 0;
         this.hoverId = id;
         if(param1 < 0)
         {
            // The card stops describing a saved row the pointer left.
            if(saved) { this.hsb.settle(); }
            return;
         }
         this.hoverAt = this.hsb.frame();
         // Keep the settle until the dwell is due (DWELL_FRAMES steps of 1/60 s, plus two).
         if(id.length > 0) { this.hsb.holdFor(int((DWELL_FRAMES + 2) * 1000 / 60)); }
         else if(saved) { this.hsb.settle(); }
      }

      // Purpose: the listed part the Selected Module card describes in the game's
      //    stead: a row the game is not listing on the open tab, so the game sends
      //    no card for it.
      // Inputs: none (hoverId, keyRow, movedSel, leaves).
      // Outputs: the saved row under the pointer; else the Moved-here row the keys
      //    or the controller stand on; else the Moved-here row picked last (its menu
      //    is open, or was closed without a choice); null when there is none, the
      //    list is not shown, or the lap runs. A row of the game's own list is never
      //    returned: the game describes it.
      // Dependencies: leaves, movedNear. One pass over the listed rows; called on a
      //    settle frame and when the card is painted, not per frame.
      // Author: Moragar. Last modified: 2026-12-11.
      internal function previewRow():Object
      {
         if(!this.visible || this.readOnly || this.grid || this.lap != null || this.data == null || !Boolean(this.data.bShowWidget)) { return null; }
         if(this.hoverId.indexOf("find:") == 0)
         {
            var i:int = 0;
            while(i < this.leaves.length)
            {
               if(String(this.leaves[i].id) == this.hoverId) { return this.leaves[i]; }
               i++;
            }
         }
         var id:String = this.keyRow.length > 0 ? this.keyRow : this.movedSel;
         return id.length > 0 ? this.movedNear(id,0) : null;
      }

      // Purpose: tell the hub, once, that the row the card describes changed.
      // Inputs: none. Outputs: true when previewRow is another row than at the last
      //    call (or none now); the hub then paints the card again.
      // Dependencies: previewRow. Called from the hub's adapt, which runs on settle
      //    frames only; a text compare, nothing drawn or sent.
      // Author: Moragar. Last modified: 2026-12-11.
      internal function previewMoved():Boolean
      {
         var row:Object = this.previewRow();
         var now:String = row != null ? String(row.id) + "\n" + String(row.formId) : "";
         if(now == this.previewShown) { return false; }
         this.previewShown = now;
         if(row != null && this.hsb.debugging)
         {
            var c:Object = this.seen[String(row.formId)];
            this.hsb.note("HOVER card seen=" + (c != null && c.info != null ? 1 : 0) + " moved=" + (row.moved == true ? 1 : 0));
         }
         return true;
      }

      // Purpose: what the Selected Module card shows for previewRow, in the shape of
      //    the game's own ModuleInfo, so one painter draws both.
      // Inputs: none. Outputs: null with no such row. Else the part's name; the
      //    stats, description, skills, value and mass the game's card showed for
      //    this part earlier in this visit (learn keeps them), or, for a part not
      //    seen yet, the one number the part list carries for it under its tab's
      //    stat name; hsbRow, the row itself (it marks the card as Horizon's own and
      //    is the part ASSIGN acts on); hsbLine, the maker, type and tag; hsbNote,
      //    the tab the game lists the part on, and for a part not seen yet that its
      //    stats show after it was previewed there.
      //    Nothing is asked of the game: it is not offering the part on the open tab.
      // Dependencies: previewRow, seen, partCache (the tab's stat name).
      // Author: Moragar. Last modified: 2026-12-11.
      internal function previewCard():Object
      {
         var row:Object = this.previewRow();
         if(row == null) { return null; }
         var c:Object = this.seen[String(row.formId)];
         var info:Object = c != null ? c.info : null;
         var home:String = String(row.findTab);
         var bits:Array = [];
         if(row.maker != null && String(row.maker).length > 0 && String(row.maker) != "Unsorted") { bits.push(String(row.maker)); }
         if(row.partType != null && String(row.partType).length > 0) { bits.push(String(row.partType)); }
         if(row.subtype != null && String(row.subtype).length > 0) { bits.push(String(row.subtype)); }
         var note:String = (row.moved == true ? "Moved here from " : "Listed on ") + home + ".";
         var stats:Array = [];
         if(info != null)
         {
            if(info.aStats is Array) { stats = info.aStats as Array; }
         }
         else
         {
            note += " Its stats show here once it has been previewed on that tab.";
            var block:Object = this.partCache[home];
            var label:String = block != null && block.stat != null ? String(block.stat) : "";
            if(label.length > 0 && !isNaN(Number(row.stat1))) { stats = [{"text":label,"fValue":Number(row.stat1)}]; }
         }
         return {
            "bShowWidget":true,
            "sModuleName":String(row.name),
            "aStats":stats,
            "sDescription":info != null && info.sDescription != null ? info.sDescription : "",
            "aRequiredAttributes":info != null ? info.aRequiredAttributes : null,
            "iModuleCost":info != null ? info.iModuleCost : null,
            "iModuleMass":info != null ? info.iModuleMass : null,
            "hsbRow":row,
            "hsbLine":bits.join(" \u00B7 "),
            "hsbNote":note
         };
      }

      override internal function onWheel(param1:Number, param2:Number, param3:Number):void
      {
         if(this.grid)
         {
            var tiles:Array = this.gridTilesSorted();
            var rows:int = int(Math.ceil(tiles.length / GRID_COLS));
            var maxScroll:int = rows > this.gridVis ? rows - this.gridVis : 0;
            this.scroll = HorizonShipBuilder.clampInt(this.scroll - int(param1),0,maxScroll);
         }
         else { this.scroll = HorizonShipBuilder.clampInt(this.scroll - int(param1) * 3,0,this.lastStart()); }
         this.invalidateList();
      }

      override internal function onAct(param1:String, param2:*):void
      {
         // The lap owns the category for its one trip: a press waits for the tab it ends on.
         if(this.lap != null && param1 != "collapse" && param1 != "grid") { return; }
         switch(param1)
         {
            case "expand": this.hsb.setCollapsed("Browser",false); break;
            case "collapse": this.hsb.setCollapsed("Browser",true); break;
            case "tab":
               // A step leaves the saved view: the game's own next tab is shown.
               if(this.browseTab.length > 0 || this.horizonCat.length > 0)
               {
                  this.browseTab = "";
                  this.browseNote = "";
                  this.horizonCat = "";
                  this.afterFilter();
               }
               // The game's own step to its neighbor: the landing fills the ring table.
               this.clearJump();
               this.changeCategory(int(param2));
               break;
            case "vstep":
               // A step from a custom category or a saved tab goes to the next category in
               // Horizon's order: a custom one opens at once, a game tab as a tile pick does.
               var stepTile:Object = this.viewStep(int(param2));
               if(stepTile == null) { break; }
               if(stepTile.custom == true)
               {
                  this.horizonCat = String(stepTile.name);
                  this.browseTab = "";
                  this.browseNote = "";
                  this.grid = false;
                  this.afterFilter();
                  break;
               }
               this.horizonCat = "";
               this.pickTile(String(stepTile.id));
               break;
            case "findscope":
               // The FIND IN switch. Its sides are 0 the pills that are on, 1 the
               // category shown and 2 every category. With no pill on, the pills'
               // side is not drawn and the press counts from the second; findPill is
               // then left alone, so a pill turned on later still starts Find inside it.
               var withPills:Boolean = this.pillScope();
               var side:int = int(param2) + (withPills ? 0 : 1);
               var wasAll:Boolean = this.findAll;
               if(withPills) { this.findPill = side == 0; }
               if(side > 0) { this.findAll = side == 2; }
               if(this.hsb.debugging) { this.hsb.note("FIND scope=" + (side == 0 ? "pills" : (side == 2 ? "categories" : "category"))); }
               // With no text the list is the same on the pills' side: only the switch
               // is drawn again. A change between the category and every category is
               // a new search.
               if(this.findText.length > 0 || wasAll != this.findAll) { this.afterFilter(); }
               else { this.invalidate(); }
               break;
            case "fold":
               // A sub-panel's caption folds it; its chip in the strip opens it again.
               this.foldSubs([String(param2)],!this.subFolded(String(param2)));
               break;
            case "foldall":
               // COLLAPSE ALL (true) and EXPAND ALL (false).
               this.foldSubs(HorizonShipBuilder.SUBPANELS,param2 == true);
               break;
            case "grid":
               this.grid = !this.grid;
               this.makerChip = "";
               this.gridFocus = -1;
               this.afterFilter();
               break;
            case "catpin":
               this.toggleCatPin(String(param2));
               break;
            case "pinunpin":
            {
               var shownPins:Array = this.pinnedShown();
               var slotAt:int = int(param2);
               if(slotAt >= 0 && slotAt < shownPins.length) { this.toggleCatPin(String(shownPins[slotAt].pin)); }
               break;
            }
            case "pinopen":
            {
               var openPins:Array = this.pinnedShown();
               var openAt:int = int(param2);
               if(openAt >= 0 && openAt < openPins.length) { this.onAct("cat",String(openPins[openAt].tile.id)); }
               break;
            }
            case "cat":
               if(this.isCustom(String(param2)))
               {
                  this.horizonCat = this.horizonCat == String(param2) ? "" : String(param2);
                  this.browseTab = "";
                  this.browseNote = "";
                  this.grid = false;
                  this.afterFilter();
                  break;
               }
               this.horizonCat = "";
               this.pickTile(String(param2));
               break;
            case "newcat":
               this.promptCategory();
               break;
            case "renamecat":
               if(!this.isCustom(this.horizonCat)) { break; }
               this.naming = "rename";
               this.nameText = this.horizonCat;
               this.hsb.beginText(this);
               this.invalidate();
               break;
            case "deletecat": this.askDeleteCategory(); break;
            case "maker":
               this.makerChip = String(param2);
               this.afterFilter();
               break;
            case "makermore": this.openMakers(); break;
            case "find": this.startFind(); break;
            case "findclear": this.clearFind(); break;
            case "findapply": this.endFind("apply"); break;
            case "pill":
               this.hsb.pills.toggle(String(param2));
               this.afterPills();
               break;
            case "more": this.openMore(); break;
            case "pillgear": this.openPillTools(); break;
            case "newpill": this.openEditor(null); break;
            case "clear":
               this.hsb.pills.clearTab(this.tabId);
               this.findText = "";
               this.findShown = "";
               this.findWait = 0;
               this.resetFindGroups();
               if(this.findOn) { this.stopFind(); }
               this.afterPills();
               break;
            case "sort": this.openSort(); break;
            case "head": this.sortBy(String(param2)); break;
            case "columns": this.openColumns(); break;
            case "bymaker":
               this.hsb.nextGroup(1);
               this.hsb.saveSettings();
               this.afterFilter();
               this.ensureVisible(this.selId);
               break;
            case "nextunsorted":
               this.nextUnsorted();
               break;
            case "density":
               this.hsb.density = String(param2);
               this.hsb.setSetting("Layout","Density",this.hsb.density);
               this.hsb.saveSettings();
               this.invalidate();
               break;
            case "group":
               // The sole TYPE + MAKER type starts open with no flag. The first press
               // closes it; a later press uses the same flip as every other group.
               // A search group uses its own q: key and findShut. The press does not
               // write this.open, so the tab list keeps the flags it had.
               var groupId:String = String(param2);
               if(groupId.indexOf("q:") == 0)
               {
                  if(this.findShut == null) { this.findShut = {}; }
                  this.findShut[groupId] = this.findShut[groupId] != true;
               }
               else if(!this.upgrade && this.open[groupId] == null && groupId == this.soleTypeKey && this.soleTypeKey.length > 0)
               {
                  this.open[groupId] = false;
               }
               else
               {
                  this.open[groupId] = this.open[groupId] != true;
               }
               this.rebuild();
               this.invalidate();
               break;
            case "leaf":
               if(String(param2).indexOf("find:") == 0)
               {
                  // A part moved to this tab is picked here; any other saved row or
                  // Find hit goes to the tab the game lists it on.
                  var movedPick:Object = this.movedRow(String(param2));
                  if(movedPick != null) { this.openMoved(movedPick); }
                  else { this.jumpFind(String(param2)); }
               }
               else if(!this.openPart(String(param2)))
               {
                  // The part menu is off or does not apply: one press places the
                  // part, as the game does.
                  this.movedSel = "";
                  this.placePart(String(param2));
               }
               break;
            case "banner.dismiss": this.hsb.dismissBanner(false); break;
            case "banner.never": this.hsb.dismissBanner(true); break;
         }
      }

      private function commitName():void
      {
         var was:String = this.naming;
         var old:String = this.horizonCat;
         var text:String = this.nameText;
         this.naming = "";
         this.nameText = "";
         this.hsb.endText(this);
         if(was == "rename") { this.renameCustom(old,text); }
         else { this.addCustom(text); }
      }

      private function askDeleteCategory():void
      {
         if(!this.isCustom(this.horizonCat)) { return; }
         var name:String = this.horizonCat;
         var self:HsbBrowser = this;
         HsbDialog.confirm(this.kit,this.hsb,"Delete category?",name,["Parts stay on the game's tab.","This only removes the Horizon grouping."],"Delete",function(param1:Boolean):void
         {
            if(param1) { self.deleteCustom(name); }
         });
      }

      // Purpose: open the category of a pressed tile.
      // Inputs: the tile id. Outputs: for a tab on the game's ring, the game's own
      //    list: the open tab is shown as it is, any other tab gets one category
      //    change whose offset is the tile's reported index minus the open index
      //    (goIndex). A saved list never stands in for a tab the game offers. Only a
      //    tab that is not on the ring now is shown from its saved list (browseTo).
      // Dependencies: tileById, goIndex, browseTo. Author: Moragar. Last modified: 2026-12-08.
      private function pickTile(param1:String):void
      {
         var tile:Object = this.tileById(param1);
         this.grid = false;
         this.gridFocus = -1;
         this.makerChip = "";
         this.jumpHint = "";
         this.browseNote = "";
         this.clearJump();
         if(tile == null)
         {
            this.afterFilter();
            return;
         }
         var name:String = String(tile.name);
         var idx:int = int(tile.index);
         if(idx < 0)
         {
            this.askPartCache();
            this.browseTo(name,"");
            return;
         }
         this.browseTab = "";
         if(idx == this.catIndex)
         {
            // The game is already on this tab. After a part pick the window may
            // still be showing another tab, so the player asking for this one
            // shows the game's list.
            if(this.sessionHold && this.nativeName != this.tabName && this.data != null)
            {
               this.sessionHold = false;
               this.holdIndex = -1;
               this.onParts(this.data);
               return;
            }
            this.afterFilter();
            return;
         }
         this.goIndex(idx,name);
      }

      // Purpose: the tile with an id. Inputs: the id. Outputs: the tile, or null.
      // Dependencies: gridTiles (cached). Author: Moragar. Last modified: 2026-12-08.
      private function tileById(param1:String):Object
      {
         var tiles:Array = this.gridTiles();
         var i:int = 0;
         while(i < tiles.length)
         {
            if(String(tiles[i].id) == param1) { return tiles[i]; }
            i++;
         }
         return null;
      }

      // Purpose: switch the list to Flight Check's read-only view (mockup 13) or back.
      // Inputs: param1, true while Flight Check is open. Outputs: none; repaints on a change.
      // Dependencies: endFind, endKeys, closeGrid, rebuild, refeed. Typing, the category grid
      //    and the keys on a Moved-here row end,
      //    since none may change the list while Flight Check is reading it. On the way out the
      //    game has already refilled its hidden list in game order (PartEntries, then the
      //    palette's Update) while this list was still read-only, so the rows are rebuilt with
      //    their groups and fed again: a hover or click picks parts by Horizon's order.
      internal function setReadOnly(param1:Boolean):void
      {
         if(this.readOnly == param1) { return; }
         this.readOnly = param1;
         if(param1)
         {
            // Flight Check takes the category keys. A lap under way stops on the tab
            // it reached, which is built, and starts again when Flight Check closes.
            if(this.lap != null)
            {
               this.endLap("read only");
               this.lapWanted = true;
               if(this.data != null && Boolean(this.data.bShowWidget)) { this.onParts(this.data); }
            }
            this.clearLoading();
            this.endFind("read only");
            this.endKeys("read only");
            this.closeGrid();
         }
         else
         {
            this.rebuild();
            this.refeed();
            this.ensureVisible(this.selId);
            // A lap that waited for Flight Check to close starts now.
            if(this.lapWanted && this.paletteShown && this.data != null && Boolean(this.data.bShowWidget)) { this.startLap(); }
         }
         this.invalidate();
      }

      // The hub treats the open category grid like a popup: it captures keys and the pad, and
      // ESC, B or a press outside the browser closes it without picking a category
      // (keysHeld, releaseKeys).
      internal function closeGrid():void
      {
         if(!this.grid) { return; }
         this.grid = false;
         this.gridFocus = -1;
         this.makerChip = "";
         this.afterFilter();
      }

      // Purpose: parts on this tab, for the bulk assign list. The private row array
      //    stays private. Outputs: a copy of the current rows.
      internal function partRows():Array
      {
         var out:Array = [];
         var i:int = 0;
         while(i < this.rows.length) { out.push(this.rows[i]); i++; }
         return out;
      }

      // Purpose: the open game tab's parts as its list shows them, for Bulk Assign.
      // Inputs: none. Outputs: the open tab's rows without parts the player moved to
      //    another category, then the saved rows moved here from other tabs, each
      //    form id once. Dependencies: catFromIndex, poolSource, poolRow. Not per frame.
      // Author: Moragar. Last modified: 2026-12-19.
      private function bulkOpenRows():Array
      {
         var out:Array = [];
         var seen:Object = {};
         var i:int = 0;
         while(i < this.rows.length)
         {
            var r:Object = this.rows[i];
            var id:String = String(r.id);
            var cat:String = this.catFromIndex(id);
            if(cat.length == 0 || cat == this.tabName)
            {
               if(seen[id] != true) { seen[id] = true; out.push(r); }
            }
            i++;
         }
         if(this.partCacheTabs.length > 0 && this.tabName.length > 0)
         {
            var src:Array = this.poolSource(this.tabName,false);
            i = 0;
            while(i < src.length)
            {
               var sid:String = String(src[i].row.id);
               if(String(src[i].tab) != this.tabName && sid.length > 0 && seen[sid] != true)
               {
                  seen[sid] = true;
                  var pr:Object = this.poolRow(src[i].row,String(src[i].tab),out.length);
                  pr.id = sid;
                  pr.formId = sid;
                  out.push(pr);
               }
               i++;
            }
         }
         return out;
      }

      // Purpose: every part Bulk Assign can reach, each form id once: the open game
      //    tab's rows as its list shows them, then the saved rows of the other tabs.
      // Inputs: none. Outputs: rows with live maker, type, tag and category fields.
      // Dependencies: bulkOpenRows, poolRow, askPoolMakers. Runs on demand, not per frame.
      // Author: Moragar. Last modified: 2026-12-20.
      private function bulkEveryRow():Array
      {
         var out:Array = [];
         var seenId:Object = {};
         this.askPoolMakers();
         var open:Array = this.bulkOpenRows();
         var i:int = 0;
         while(i < open.length)
         {
            var id0:String = open[i].formId != null && String(open[i].formId).length > 0 ? String(open[i].formId) : String(open[i].id);
            if(id0.length > 0 && seenId[id0] != true) { seenId[id0] = true; out.push(open[i]); }
            i++;
         }
         var t:int = 0;
         while(t < this.partCacheTabs.length)
         {
            var tname:String = String(this.partCacheTabs[t]);
            var blk:Object = this.partCache[tname] != null ? this.partCache[tname] : null;
            var saved:Array = blk != null ? blk.rows as Array : null;
            i = 0;
            while(saved != null && i < saved.length)
            {
               var sid:String = String(saved[i].id);
               if(sid.length > 0 && seenId[sid] != true)
               {
                  seenId[sid] = true;
                  var pr:Object = this.poolRow(saved[i],tname,out.length);
                  pr.id = sid;
                  pr.formId = sid;
                  out.push(pr);
               }
               i++;
            }
            t++;
         }
         return out;
      }

      // A row's tag: its own subtype, else the tag the maker list read for it.
      private function bulkTagOf(param1:Object):String
      {
         var own:String = param1.subtype != null ? String(param1.subtype) : "";
         if(own.length > 0) { return own; }
         var id:String = param1.formId != null && String(param1.formId).length > 0 ? String(param1.formId) : String(param1.id);
         return this.subFromIndex(id);
      }

      // Purpose: tags used by parts across all categories, with part counts, for the
      //    Bulk Assign TAG dropdown.
      // Inputs: none. Outputs: [{name, count}], sorted by name ignoring case. Empty
      //    when no part has a tag. Dependencies: bulkEveryRow, bulkTagOf.
      //    One pass over the parts, on demand, not per frame.
      // Author: Moragar. Last modified: 2026-12-20.
      internal function bulkTags():Array
      {
         var all:Array = this.bulkEveryRow();
         var names:Array = [];
         var counts:Object = {};
         var spell:Object = {};
         var i:int = 0;
         while(i < all.length)
         {
            var tag:String = this.bulkTagOf(all[i]);
            if(tag.length > 0)
            {
               var key:String = tag.toLowerCase();
               if(counts[key] == null) { counts[key] = 0; spell[key] = tag; names.push(key); }
               counts[key] = int(counts[key]) + 1;
            }
            i++;
         }
         names.sort(Array.CASEINSENSITIVE);
         var out:Array = [];
         i = 0;
         while(i < names.length)
         {
            out.push({"name":String(spell[names[i]]),"count":int(counts[names[i]])});
            i++;
         }
         return out;
      }

      // Purpose: whether a pill or Find text is active in the Parts Window, so Bulk
      //    Assign can offer the PILL / FIND scope only when it narrows the list.
      // Inputs: none. Outputs: true while a pill of the open tab is on or Find has text.
      // Dependencies: HsbPillModel.onFor. Author: Moragar. Last modified: 2026-12-20.
      internal function hasBulkFilter():Boolean
      {
         if(this.findText.length > 0) { return true; }
         return this.hsb != null && this.hsb.pills != null && this.hsb.pills.onFor(this.tabId).length > 0;
      }

      // Purpose: short text naming the active pills and Find text, for the Bulk
      //    Assign list header. Inputs: none. Outputs: "" when nothing is active,
      //    else the pill names joined by " + ", the Find text in quotes, or both.
      // Dependencies: HsbPillModel.onFor. Author: Moragar. Last modified: 2026-12-20.
      internal function bulkFilterLabel():String
      {
         var parts:Array = [];
         if(this.hsb != null && this.hsb.pills != null)
         {
            var on:Array = this.hsb.pills.onFor(this.tabId);
            var i:int = 0;
            while(i < on.length)
            {
               var nm:String = on[i] != null && on[i].name != null ? String(on[i].name) : "";
               if(nm.length > 0) { parts.push(nm.toUpperCase()); }
               i++;
            }
         }
         var out:String = parts.join(" + ");
         if(this.findText.length > 0)
         {
            var q:String = "\"" + this.findText + "\"";
            out = out.length > 0 ? out + " \u00B7 " + q : q;
         }
         return out;
      }

      // Purpose: tabs and custom categories with counts for the Bulk Assign TAB dropdown.
      // Inputs: none. Outputs: [{name, count}], open tab included. Not per frame.
      internal function bulkTabs():Array
      {
         var choices:Array = this.categoryChoices();
         if(this.tabName.length > 0 && choices.indexOf(this.tabName) < 0) { choices.unshift(this.tabName); }
         var out:Array = [];
         var i:int = 0;
         while(i < choices.length)
         {
            var name:String = String(choices[i]);
            var cnt:int = name == this.tabName ? this.bulkOpenRows().length : this.poolSource(name,this.isCustom(name)).length;
            out.push({"name":name,"count":cnt});
            i++;
         }
         return out;
      }

      // Purpose: part rows for Bulk Assign scopes ("tab", "filtered", "all").
      // Inputs: scope and optional tab name (for "tab"). Outputs: rows with stable
      //    form ids and live maker/type/tag/category fields. Not per frame.
      internal function bulkRows(param1:String, param2:String = ""):Array
      {
         var out:Array = [];
         var seenId:Object = {};
         var i:int = 0;
         if(param1 == "filtered")
         {
            while(i < this.leaves.length)
            {
               var lf:Object = this.leaves[i];
               var fid:String = lf.formId != null && String(lf.formId).length > 0 ? String(lf.formId) : String(lf.id);
               if(fid.length > 0 && seenId[fid] != true)
               {
                  seenId[fid] = true;
                  var live:Object = this.rowById(fid);
                  if(live != null) { out.push(live); }
                  else
                  {
                     var tabSrc:String = lf.findTab != null ? String(lf.findTab) : (lf.tab != null ? String(lf.tab) : this.tabName);
                     var pr:Object = this.poolRow({"id":fid,"name":String(lf.name),"stat1":Number(lf.stat1),"variants":int(lf.variants),"disabled":Boolean(lf.disabled)},tabSrc,out.length);
                     pr.id = fid;
                     pr.formId = fid;
                     out.push(pr);
                  }
               }
               i++;
            }
            return out;
         }
         if(param1 == "all")
         {
            this.askPoolMakers();
            while(i < this.rows.length)
            {
               var r0:Object = this.rows[i];
               var id0:String = String(r0.id);
               if(id0.length > 0 && seenId[id0] != true) { seenId[id0] = true; out.push(r0); }
               i++;
            }
            var t:int = 0;
            while(t < this.partCacheTabs.length)
            {
               var tname:String = String(this.partCacheTabs[t]);
               var blk:Object = this.partCache[tname];
               var saved:Array = blk != null ? blk.rows as Array : null;
               i = 0;
               while(saved != null && i < saved.length)
               {
                  var sid:String = String(saved[i].id);
                  if(sid.length > 0 && seenId[sid] != true)
                  {
                     seenId[sid] = true;
                     var pr2:Object = this.poolRow(saved[i],tname,out.length);
                     pr2.id = sid;
                     pr2.formId = sid;
                     out.push(pr2);
                  }
                  i++;
               }
               t++;
            }
            return out;
         }
         if(param1 == "tag")
         {
            var wantTag:String = param2 != null ? param2.toLowerCase() : "";
            if(wantTag.length == 0) { return out; }
            var every:Array = this.bulkEveryRow();
            i = 0;
            while(i < every.length)
            {
               if(this.bulkTagOf(every[i]).toLowerCase() == wantTag) { out.push(every[i]); }
               i++;
            }
            return out;
         }
         var want:String = param2 != null && param2.length > 0 ? param2 : this.tabName;
         if(want.length == 0 || want == this.tabName) { return this.bulkOpenRows(); }
         var src:Array = this.poolSource(want,this.isCustom(want));
         i = 0;
         while(i < src.length)
         {
            var entry:Object = src[i];
            var eid:String = String(entry.row.id);
            if(eid.length > 0 && seenId[eid] != true)
            {
               seenId[eid] = true;
               var pr3:Object = this.poolRow(entry.row,String(entry.tab),out.length);
               pr3.id = eid;
               pr3.formId = eid;
               out.push(pr3);
            }
            i++;
         }
         return out;
      }

      internal function selectedRow():Object
      {
         var i:int = 0;
         while(i < this.rows.length)
         {
            if(String(this.rows[i].id) == this.selId) { return this.rows[i]; }
            i++;
         }
         return null;
      }

      private function unsortedCount():int
      {
         var n:int = 0;
         var i:int = 0;
         while(i < this.rows.length)
         {
            var cat:String = this.rows[i].category != null ? String(this.rows[i].category) : "";
            if(String(this.rows[i].maker) == "Unsorted" && cat.length == 0) { n++; }
            i++;
         }
         return n;
      }

      private function nextUnsorted():void
      {
         if(this.leaves.length == 0) { return; }
         var start:int = 0;
         var i:int = 0;
         while(i < this.leaves.length)
         {
            if(String(this.leaves[i].id) == this.selId) { start = i + 1; break; }
            i++;
         }
         var step:int = 0;
         while(step < this.leaves.length)
         {
            var r:Object = this.leaves[(start + step) % this.leaves.length];
            var cat:String = r.category != null ? String(r.category) : "";
            if(String(r.maker) == "Unsorted" && cat.length == 0)
            {
               this.selectPart(String(r.id));
               return;
            }
            step++;
         }
      }

      // Why the last saveAssign was not stored: the plugin's reason word ("form",
      // "plugin", ...), "none" when it gave no answer, or "" after a save that worked.
      internal var assignFail:String = "";

      // Purpose: save one batch of assignments and regroup once.
      // Inputs: lines the movie built, "id maker type subtype category name flags".
      // Outputs: true when the plugin stored at least one; else false, with the
      //    reason in assignFail and one log note. The file write happens later, on
      //    the job thread. Only the form ids the plugin returns are updated here.
      //    Once the plugin has stored the edit the answer is true whatever the list
      //    refresh does: a fault in the refresh is noted and the list repainted, so
      //    the caller still closes its panel instead of leaving it open over a
      //    change that was saved.
      // Dependencies: callDll("assign") (hsb StoreAssignments), assignMakers,
      //    rebuild, refeed. Runs on a Save, a menu pick or a bulk apply. Not per frame.
      // Author: Moragar. Last modified: 2026-12-09.
      internal function saveAssign(param1:Array):Boolean
      {
         this.assignFail = "";
         if(param1 == null || param1.length == 0)
         {
            this.assignFail = "line";
            return false;
         }
         var back:String = this.hsb.callDll("assign", param1.join("\n"));
         if(back == null || back.indexOf("ok") != 0)
         {
            this.assignFail = failWord(back);
            this.hsb.note("ASSIGN not stored why=" + this.assignFail + " lines=" + param1.length);
            return false;
         }
         var stored:Object = {};
         var lines:Array = back.split("\n");
         var i:int = 1;
         while(i < lines.length)
         {
            var line:String = String(lines[i]);
            if(line.length > 0)
            {
               var cut:int = line.indexOf("\t");
               stored[cut < 0 ? line : line.substring(0,cut)] = line;
            }
            i++;
         }
         if(this.catByForm == null) { this.catByForm = {}; }
         i = 0;
         while(i < param1.length)
         {
            var bits:Array = String(param1[i]).split("\t");
            if(bits.length >= 7 && stored[String(bits[0])] != null)
            {
               var id:String = String(bits[0]);
               var flags:String = String(bits[6]);
               if(flags.indexOf("R") >= 0)
               {
                  var got:Array = String(stored[id]).split("\t");
                  this.keepOrDrop(this.makerByForm,id,got.length > 1 ? String(got[1]) : "");
                  this.keepOrDrop(this.typeByForm,id,got.length > 2 ? String(got[2]) : "");
                  this.keepOrDrop(this.subByForm,id,got.length > 3 ? String(got[3]) : "");
                  this.keepOrDrop(this.catByForm,id,got.length > 4 ? String(got[4]) : "");
               }
               else
               {
                  if(flags.indexOf("M") >= 0) { this.makerByForm[id] = String(bits[1]); }
                  if(flags.indexOf("T") >= 0) { this.typeByForm[id] = String(bits[2]); }
                  if(flags.indexOf("S") >= 0) { this.subByForm[id] = String(bits[3]); }
                  if(flags.indexOf("C") >= 0) { this.catByForm[id] = String(bits[4]); }
               }
            }
            i++;
         }
         try
         {
            this.assignMakers();
            this.tileGen++;
            // The moved part leaves this list, so the game list is fed again in the same
            // order; a later click or Assign then names the part it shows.
            this.rebuild();
            this.refeed();
            this.invalidate();
            if(this.selId.length > 0) { this.ensureVisible(this.selId); }
         }
         catch(err:Error)
         {
            this.hsb.note("ASSIGN stored, list refresh fault " + err.errorID);
            this.invalidate();
         }
         this.hsb.note("ASSIGN stored lines=" + param1.length);
         return true;
      }

      // Purpose: the reason word in the plugin's answer to a save it did not store.
      // Inputs: the answer: "fail <word>", "fail" from an older plugin, or "" when
      //    the call did not reach the plugin. Outputs: the word in lower-case letters
      //    (at most 12), "unknown" or "none". Only letters are kept, so the answer
      //    cannot put other text into the log or the panel.
      internal static function failWord(param1:String):String
      {
         if(param1 == null || param1.length == 0) { return "none"; }
         var at:int = param1.indexOf("fail ");
         if(at != 0) { return "unknown"; }
         var out:String = "";
         var i:int = 5;
         while(i < param1.length && out.length < 12)
         {
            var c:String = param1.charAt(i);
            if(c < "a" || c > "z") { break; }
            out += c;
            i++;
         }
         return out.length > 0 ? out : "unknown";
      }

      // Purpose: the last save failure as a sentence for the player.
      // Inputs: assignFail. Outputs: the sentence; "" when the last save worked.
      // Dependencies: the reason words of hsb::AssignFailWord.
      // Author: Moragar. Last modified: 2026-12-09.
      internal function assignFailText():String
      {
         if(this.assignFail.length == 0) { return ""; }
         var why:Object = {
            "none":"Not saved: the Horizon plugin did not answer. Close this panel and try again.",
            "closed":"Not saved: the plugin does not see the ship builder as open. Close this panel and try again.",
            "files":"Not saved: the maker files are not loaded yet. Try again in a moment.",
            "line":"Not saved: this part has no id to save under. Select it in the list and try again.",
            "form":"Not saved: the game could not find this part. Select it in the list and try again.",
            "plugin":"Not saved: the name of this part's plugin file has characters Horizon cannot store.",
            "store":"Not saved: the part needs a maker name the maker file can hold."
         };
         return why[this.assignFail] != null ? String(why[this.assignFail]) : "Not saved. Close this panel and try again.";
      }

      // Purpose: keep a restored field, or drop it so the tab fallback can run.
      // Inputs: the map, the form id, and the shipped text. Outputs: the map entry.
      //    An empty text removes the override. Dependencies: none.
      // Author: Moragar. Last modified: 2026-12-06.
      private function keepOrDrop(param1:Object, param2:String, param3:String):void
      {
         if(param3.length > 0) { param1[param2] = param3; }
         else { delete param1[param2]; }
      }

      private function sortBy(param1:String):void
      {
         if(this.sortCol == param1) { this.setSort(param1,!this.sortDesc); }
         else { this.setSort(param1,param1 == "value" || param1 == "mass" || param1 == this.statId || (isCategorySort(param1) && param1 != "class" && param1 != "reqskill")); }
      }

      // Purpose: set the tab's sort and remember it. Inputs: param1, a column id, "name", or ""
      //    for game order; param2, high to low. Outputs: none; the list re-sorts.
      // Every way to sort comes through here: each PartEntries re-applies the saved sort, so an
      // unsaved choice would flip back on the game's next update.
      private function setSort(param1:String, param2:Boolean):void
      {
         this.sortCol = param1;
         this.sortDesc = param1.length > 0 && param2;
         this.hsb.columnSets[this.tabId + "Sort"] = this.sortCol + (this.sortDesc ? "-" : "");
         this.hsb.setSetting("Columns",this.tabId + "Sort",this.sortCol.length > 0 ? this.sortCol + (this.sortDesc ? "-" : "") : "");
         this.hsb.saveSettings();
         this.afterFilter();
      }

      private function openSort():void
      {
         var items:Array = [{"label":"Game order","id":"sort","data":"","on":this.sortCol.length == 0}];
         var cols:Array = this.columns();
         var i:int = 0;
         while(i < cols.length)
         {
            items.push({"label":this.columnLabel(String(cols[i])),"id":"sort","data":String(cols[i]),"on":this.sortCol == String(cols[i])});
            i++;
         }
         // Tag is always offered, as Name is: a tab that does not show the Tag column
         // can still be sorted by it. Parts with no tag come last either way (compare).
         if(cols.indexOf("tag") < 0) { items.push({"label":this.columnLabel("tag"),"id":"sort","data":"tag","on":this.sortCol == "tag"}); }
         items.push({"label":"Name","id":"sort","data":"name","on":this.sortCol == "name"});
         // Category-specific sorts backed by data on this list, not already listed.
         var extra:Array = this.categorySorts();
         var e:int = 0;
         while(e < extra.length)
         {
            var eid:String = String(extra[e][0]);
            var listed:Boolean = false;
            var m:int = 0;
            while(m < items.length) { if(String(items[m].data) == eid) { listed = true; } m++; }
            if(!listed) { items.push({"label":String(extra[e][1]),"id":"sort","data":eid,"on":this.activeSort() == eid}); }
            e++;
         }
         var self:HsbBrowser = this;
         HsbDialog.menuLater(this.kit,this.hsb,"SORT",items,function(param1:String, param2:*):void
         {
            if(String(param2) == "" || String(param2) == "name") { self.setSort(String(param2),false); }
            else { self.sortBy(String(param2)); }
         },function(param9:HsbDialog):void { self.anchorBelow(param9,"sort"); });
      }

      // The makers that did not fit on the grid's maker row (mockup 4 shows three).
      private function openMakers():void
      {
         var items:Array = [];
         var i:int = 0;
         while(i < this.makerRest.length)
         {
            var mname:String = String(this.makerRest[i]);
            items.push({"label":mname,"id":"maker","data":mname,"on":this.makerChip == mname,"right":String(this.countMaker(mname))});
            i++;
         }
         var self:HsbBrowser = this;
         HsbDialog.menuLater(this.kit,this.hsb,"MAKER",items,function(param1:String, param2:*):void
         {
            self.makerChip = String(param2);
            self.afterFilter();
         },function(param9:HsbDialog):void { self.anchorBelow(param9,"makermore"); });
      }

      // Purpose: the rows of the More list: every pill of the open tab, the pinned
      //    ones first under PINNED TO THE BAR, the others under NOT PINNED.
      // Inputs: none. Outputs: menu rows for HsbDialog. A pill row toggles the pill
      //    ("pill" with its id) and carries its pin: "on" for a pinned pill, "off"
      //    for one that can be pinned, "full" while a bar it would show on has no
      //    place left (a press on that pin shows the warning, pinWarning).
      // Dependencies: HsbPillModel.forTab, pinned, pinBlock, isOn and usable.
      // Author: Moragar. Last modified: 2026-12-13.
      private function moreItems():Array
      {
         var items:Array = [];
         var list:Array = this.hsb.pills.forTab(this.tabId);
         var pins:Array = this.hsb.pills.pinned(this.tabId);
         var pass:int = 0;
         while(pass < 2)
         {
            var want:Boolean = pass == 0;
            var headed:Boolean = false;
            var i:int = 0;
            while(i < list.length)
            {
               var p:Object = list[i];
               if((pins.indexOf(p) >= 0) == want)
               {
                  if(!headed)
                  {
                     items.push({"label":want ? "PINNED TO THE BAR" : "NOT PINNED","head":true});
                     headed = true;
                  }
                  var ok:Boolean = HsbPillModel.usable(p);
                  items.push({"label":String(p.name),"id":"pill","data":String(p.id),"on":this.hsb.pills.isOn(String(p.id)),"dim":!ok,"note":ok ? "" : "Not available","pin":want ? "on" : (this.hsb.pills.pinBlock(p,this.tabId) != null ? "full" : "off")});
               }
               i++;
            }
            pass++;
         }
         return items;
      }

      // Purpose: the pin beside a pill in the More list or in Manage Pills: pin the
      //    pill to the pills bar, or take it off.
      // Inputs: the pill id; true when the press came from Manage Pills. Outputs: the
      //    list's rows as they are now, for the open menu to draw (it stays open),
      //    and pinNotice: "" after a change, or the warning to show when the pin was
      //    refused because a bar is full (pinWarning). A change is saved with the pill
      //    profile and the bar is painted again; a refused pin changes nothing, and
      //    neither does one the profile cannot save now.
      //    With the probe on, one log line with counts only:
      //    PILLS pinned=<n> of <max>, or PILLS pin refused full=<max>. A pill's name
      //    is never logged.
      // Dependencies: HsbPillModel.setPin, isPinned, pinTab and pinBlock,
      //    HorizonShipBuilder.savePills. Runs on a press only.
      // Author: Moragar. Last modified: 2026-12-13.
      private function togglePin(param1:String, param2:Boolean = false):Array
      {
         var pills:HsbPillModel = this.hsb.pills;
         var p:Object = pills.byId(param1);
         this.pinNotice = "";
         if(p != null)
         {
            // A pill of another tab (Manage Pills lists them all) is pinned on its own tab.
            var tab:String = HsbPillModel.pinTab(p,this.tabId);
            var want:Boolean = !pills.isPinned(param1,tab);
            var block:String = want ? pills.pinBlock(p,tab) : null;
            if(block != null)
            {
               this.pinNotice = this.pinWarning(block);
               if(this.hsb.debugging) { this.hsb.note("PILLS pin refused full=" + HsbPillModel.MAX_PINNED); }
            }
            else if(pills.setPin(param1,tab,want))
            {
               // The profile cannot be written while it is still loading or was set
               // aside (the hub then shows its warning): the pin is put back, so the bar
               // never shows what the file does not hold.
               if(!this.hsb.savePills()) { pills.setPin(param1,tab,!want); }
               else if(this.hsb.debugging) { this.hsb.note("PILLS pinned=" + pills.pinned(tab).length + " of " + HsbPillModel.MAX_PINNED); }
               this.invalidate();
            }
         }
         return param2 ? this.manageItems(false) : this.moreItems();
      }

      // Purpose: the words shown when a pin is refused because a pills bar is full.
      //    One wording for the More list, Manage Pills and the pill editor.
      // Inputs: the key of the full tab (HsbPillModel.pinBlock). Outputs: the
      //    warning; it names the tab when that is not the open one, so the player
      //    knows where to unpin. Dependencies: HsbPillModel.pinWarning, tabNameFor.
      // Author: Moragar. Last modified: 2026-12-13.
      internal function pinWarning(param1:String):String
      {
         var where:String = "";
         if(param1 != this.tabId) { where = param1.length > 0 ? " on " + this.tabNameFor(param1) : " on another tab"; }
         return HsbPillModel.pinWarning(where);
      }

      // Purpose: open the More list under its button: the tab's pills, each with
      //    its pin. A row turns its pill on or off and closes the list; a pin
      //    changes the bar and leaves the list open (HsbDialog.pinFn).
      // Dependencies: moreItems, togglePin, HsbDialog.menuLater, anchorBelow.
      // Author: Moragar. Last modified: 2026-12-13.
      private function openMore():void
      {
         var self:HsbBrowser = this;
         HsbDialog.menuLater(this.kit,this.hsb,"PILLS",this.moreItems(),function(param1:String, param2:*):void
         {
            if(param1 == "pill") { self.hsb.pills.toggle(String(param2)); self.afterPills(); }
         },function(param9:HsbDialog):void
         {
            param9.pinFn = function(param3:*):Array
            {
               var rows:Array = self.togglePin(String(param3));
               param9.pinNote = self.pinNotice;
               return rows;
            };
            self.anchorBelow(param9,"more");
         });
      }

      // Purpose: the pills gear: Import, Export / Share and Manage in one menu, so the More
      //    list holds only pills and their pins. Dependencies: HsbPillImport,
      //    openManage (which anchors under the same gear).
      private function openPillTools():void
      {
         var items:Array = [];
         items.push({"label":"Import pills\u2026","id":"import"});
         items.push({"label":"Export / Share\u2026","id":"export"});
         items.push({"label":"Manage pills\u2026","id":"manage"});
         var self:HsbBrowser = this;
         HsbDialog.menuLater(this.kit,this.hsb,"PILLS",items,function(param1:String, param2:*):void
         {
            if(param1 == "import") { HsbPillImport.openFor(self.kit,self.hsb,self); }
            else if(param1 == "export" || param1 == "manage") { self.openManage(param1 == "export"); }
         },function(param9:HsbDialog):void { self.anchorBelow(param9,"pillgear"); });
      }

      // Purpose: the rows of Manage Pills and of Export / Share: every pill of
      //    every tab.
      // Inputs: true for the export list. Outputs: menu rows for HsbDialog. A Manage
      //    row opens the pill editor ("edit") and carries the pill's pin beside EDIT,
      //    as the More list does: "on", "off", or "full" while a bar the pill would
      //    show on has no place left. An export row has no pin.
      // Dependencies: HsbPillModel.pinTab, isPinned and pinBlock.
      // Author: Moragar. Last modified: 2026-12-13.
      private function manageItems(param1:Boolean):Array
      {
         var items:Array = [];
         var pills:HsbPillModel = this.hsb.pills;
         var list:Array = pills.pills;
         var i:int = 0;
         while(i < list.length)
         {
            var p:Object = list[i];
            var row:Object = {"label":String(p.name),"id":param1 ? "export" : "edit","data":String(p.id),"right":param1 ? "EXPORT" : "EDIT"};
            if(!param1)
            {
               var tab:String = HsbPillModel.pinTab(p,this.tabId);
               row.pin = pills.isPinned(String(p.id),tab) ? "on" : (pills.pinBlock(p,tab) != null ? "full" : "off");
            }
            items.push(row);
            i++;
         }
         return items;
      }

      // Purpose: open Manage Pills (or Export / Share) under the pills gear. A
      //    Manage row opens the pill editor; the pin beside EDIT pins the pill or
      //    takes it off and leaves the list open (HsbDialog.pinFn), and a pin
      //    refused because the bar is full shows the warning under the rows.
      // Inputs: true for the export list. Dependencies: manageItems, togglePin,
      //    HsbDialog.menuLater, anchorBelow.
      // Author: Moragar. Last modified: 2026-12-13.
      internal function openManage(param1:Boolean):void
      {
         var self:HsbBrowser = this;
         HsbDialog.menuLater(this.kit,this.hsb,param1 ? "EXPORT / SHARE" : "MANAGE PILLS",this.manageItems(param1),function(param2:String, param3:*):void
         {
            var p:Object = self.hsb.pills.byId(String(param3));
            if(p == null) { return; }
            if(param2 == "export") { HsbDialog.exportPill(self.kit,self.hsb,p); }
            else { self.openEditor(p); }
         },function(param9:HsbDialog):void
         {
            if(!param1)
            {
               // The rows are pills of every tab, so the list shows no pin count.
               param9.pinTally = false;
               param9.pinFn = function(param4:*):Array
               {
                  var rows:Array = self.togglePin(String(param4),true);
                  param9.pinNote = self.pinNotice;
                  return rows;
               };
            }
            self.anchorBelow(param9,"pillgear");
         });
      }

      // Purpose: open the pill editor. Inputs: the pill to edit, or null for a new
      //    one. Outputs: the editor asked for; it is built and opened on the next
      //    settle frame (HorizonShipBuilder.later), not inside the press or the menu
      //    pick that asked. Author: Moragar. Last modified: 2026-12-10.
      internal function openEditor(param1:Object):void
      {
         var self:HsbBrowser = this;
         this.hsb.later(function():void
         {
            var ed:HsbPillEditor = new HsbPillEditor(self.kit,self.hsb,self,param1);
            // Mockup 2: the editor overlaps the browser, 23 px in from its right edge.
            ed.anchorX = self.x + (self.boxW - 23 - ed.boxW) * self.scaleX;
            ed.anchorY = self.y + 96 * self.scaleY;
            self.hsb.openPop(ed);
         });
      }

      // Purpose: open the column chooser. Outputs: the chooser asked for; it is
      //    built and opened on the next settle frame (HorizonShipBuilder.later).
      // Author: Moragar. Last modified: 2026-12-10.
      private function openColumns():void
      {
         var self:HsbBrowser = this;
         this.hsb.later(function():void
         {
            var pop:HsbColumns = new HsbColumns(self.kit,self.hsb,self);
            // Mockup 8: the chooser hangs left of the browser, its top just under the sort row.
            pop.anchorX = self.x + (226 - pop.boxW) * self.scaleX;
            pop.anchorY = self.y + (self.ctrlY + self.kit.u(28) + 4) * self.scaleY;
            self.colsPop = pop;
            self.hsb.openPop(pop);
            self.invalidate();
         });
      }

      // Purpose: hang a popup under one of the browser's controls. Inputs: the popup,
      //    built and not yet open, and the control's id. Outputs: its anchor; a control
      //    that is no longer drawn leaves the popup centered. Runs when the popup is
      //    built, on a settle frame (HsbDialog.menuLater), so it reads the controls as
      //    they are drawn then. Author: Moragar. Last modified: 2026-12-10.
      private function anchorBelow(param1:HsbBox, param2:String):void
      {
         var at:Object = null;
         var i:int = 0;
         while(i < this.hits.length)
         {
            if(String(this.hits[i].id) == param2) { at = this.hits[i]; }
            i++;
         }
         if(at != null)
         {
            // Mockup 14: the menu hangs under its button but stays inside the browser card.
            // Popups take the panels' scale when they open, so the browser's scale applies.
            var left:Number = this.x + Number(at.x) * this.scaleX;
            var right:Number = this.x + (this.boxW - 8 - param1.boxW) * this.scaleX;
            param1.anchorX = Math.max(this.x + 8 * this.scaleX,Math.min(left,right));
            param1.anchorY = this.y + (Number(at.y) + Number(at.h) + 6) * this.scaleY;
         }
      }

      // Counts for the editor's "Matches N parts" line. A pill whose every rule is skipped on
      // this tab (-1) filters nothing in the list, so it matches every part here too.
      internal function countMatches(param1:Object):int
      {
         // A draft with no rules yet matches nothing: the pill is not saved until it
         // has a rule (Add at least one rule), so the count must not promise every part.
         var rules:Array = param1 != null ? param1.rules as Array : null;
         if(rules == null || rules.length == 0) { return 0; }
         var c:Object = this.ctx();
         var n:int = 0;
         var i:int = 0;
         while(i < this.rows.length)
         {
            var t:int = HsbPillModel.test(param1,this.rows[i],c);
            // Confirmed passes only. An unchecked part (2) stays in the list until
            // it is known, and the editor names those separately.
            if(t == 1) { n++; }
            i++;
         }
         // A pill that reaches other tabs lists their parts too when it is on, so
         // they are part of what selecting it matches.
         return n + this.countReachOwn(param1);
      }

      // Purpose: how many parts the Matches line leaves as not checked yet.
      // Inputs: the draft. Outputs: rows on this tab, and on other tabs the draft
      //    reaches, whose test is 2. Called when the editor is painted, not per frame.
      // Dependencies: ctx, reachView, reachPoolRows, HsbPillModel.test.
      // Author: Moragar. Last modified: 2026-12-28.
      internal function countUnchecked(param1:Object):int
      {
         var rules:Array = param1 != null ? param1.rules as Array : null;
         if(rules == null || rules.length == 0) { return 0; }
         var c:Object = this.ctx();
         var n:int = 0;
         var i:int = 0;
         while(i < this.rows.length)
         {
            if(HsbPillModel.test(param1,this.rows[i],c) == 2) { n++; }
            i++;
         }
         if(!this.reachView() || !HsbPillModel.reaches(param1) || !HsbPillModel.onTab(param1,this.tabId)) { return n; }
         var pool:Array = this.reachPoolRows();
         var credits:Number = Number(this.hsb.partCredits());
         i = 0;
         while(i < pool.length)
         {
            var r:Object = pool[i];
            var rc:Object = r.reachCtx;
            rc.credits = credits;
            if(HsbPillModel.onTab(param1,String(rc.tabKey)) && HsbPillModel.test(param1,r,rc) == 2) { n++; }
            i++;
         }
         return n;
      }

      // Purpose: for the editor's "Matches N parts" line: the parts of other tabs the
      //    draft itself names, without the other pills or Find (those belong to the
      //    "with your other filters" count). Inputs: the draft. Outputs: 0 unless the
      //    draft reaches other tabs (HsbPillModel.reaches) and applies on the open
      //    tab; else how many pool rows of the draft's tabs pass it. Dependencies:
      //    reachView, reachPoolRows, HsbPillModel.onTab and test. Called when the
      //    editor is painted, not per frame.
      // Author: Moragar. Last modified: 2026-12-19.
      private function countReachOwn(param1:Object):int
      {
         if(!this.reachView() || !HsbPillModel.reaches(param1) || !HsbPillModel.onTab(param1,this.tabId)) { return 0; }
         var pool:Array = this.reachPoolRows();
         var credits:Number = Number(this.hsb.partCredits());
         var n:int = 0;
         var i:int = 0;
         while(i < pool.length)
         {
            var r:Object = pool[i];
            var c:Object = r.reachCtx;
            c.credits = credits;
            if(HsbPillModel.onTab(param1,String(c.tabKey)) && HsbPillModel.test(param1,r,c) == 1) { n++; }
            i++;
         }
         return n;
      }

      // Purpose: how many parts the list will show with this pill on. The list keeps a part
      //    only when it passes every pill on in this tab (an "All tabs" pill included), Find's
      //    text and the grid's maker chip, so a pill that matches parts alone can still leave
      //    the list empty; the editor says so instead of promising parts the list won't show.
      // Inputs: the draft and the id it replaces ("" for a new pill, which the save turns on).
      // Parts the list would show with this draft and the other filters; -1 when the draft's
      // tabs leave this tab out, so it would not filter here at all.
      internal function countShown(param1:Object, param2:String):int
      {
         if(!HsbPillModel.onTab(param1,this.tabId)) { return -1; }
         var rules:Array = param1 != null ? param1.rules as Array : null;
         if(rules == null || rules.length == 0) { return 0; }
         var c:Object = this.ctx();
         var on:Array = this.hsb.pills.onFor(this.tabId);
         var n:int = 0;
         var i:int = 0;
         while(i < this.rows.length)
         {
            var row:Object = this.rows[i];
            var ok:Boolean = HsbPillModel.test(param1,row,c) != 0 && this.otherFilters(row);
            var p:int = 0;
            while(ok && p < on.length)
            {
               if(String(on[p].id) != param2 && HsbPillModel.test(on[p],row,c) == 0) { ok = false; }
               p++;
            }
            if(ok) { n++; }
            i++;
         }
         // With a pill that reaches other tabs on, the list also shows the parts of
         // other tabs it names that pass the other pills and Find (countReach).
         if(HsbPillModel.reaches(param1)) { n += this.countReach(param1,param2); }
         return n;
      }

      // Find's text and the grid's maker chip, as passes applies them.
      private function otherFilters(param1:Object):Boolean
      {
         if(this.findText.length > 0)
         {
            var needle:String = this.findText.toLowerCase();
            if(String(param1.name).toLowerCase().indexOf(needle) < 0 && String(param1.maker).toLowerCase().indexOf(needle) < 0) { return false; }
         }
         if(this.grid && this.makerChip.length > 0 && String(param1.maker) != this.makerChip) { return false; }
         return true;
      }

      internal function makerNames():Array
      {
         var out:Array = [];
         var i:int = 0;
         while(i < this.rows.length)
         {
            var m:String = String(this.rows[i].maker);
            if(out.indexOf(m) < 0) { out.push(m); }
            i++;
         }
         out.sort();
         return out;
      }

      // Purpose: every maker a pill rule can name. The open tab's rows alone gave two or
      //    three makers; a pill is for every tab. Inputs: none. Outputs: sorted names:
      //    the open rows, every saved row (as the saved views name it), the shipped list
      //    and the player's own makers. Unsorted is not a maker and is left out.
      // Dependencies: partCache, makerFromIndex, makerFromCategory, makerOf, HsbAssign.MAKERS,
      //    customMakerNames. Runs when the value menu opens, not per frame.
      // Author: Moragar. Last modified: 2026-12-07.
      internal function pillMakerNames():Array
      {
         // Built again only when the saved parts, the open list or the player's makers
         // changed; opening the menu again reuses it.
         var key:String = this.tileGen + "|" + this.partCacheN + "|" + this.rows.length + "|" + (this.userMakers != null ? this.userMakers.length : -1) + "|" + this.tabName + "|" + this.makerGen;
         if(this.pillMakers != null && this.pillMakersKey == key) { return this.pillMakers.concat(); }
         var seen:Object = {};
         var out:Array = [];
         var addName:Function = function(param1:String):void
         {
            if(param1 == null || param1.length == 0 || param1 == "Unsorted" || seen[param1] == true) { return; }
            seen[param1] = true;
            out.push(param1);
         };
         var i:int = 0;
         while(i < this.rows.length)
         {
            addName(String(this.rows[i].maker));
            i++;
         }
         var t:int = 0;
         while(t < this.partCacheTabs.length)
         {
            var tab:String = String(this.partCacheTabs[t]);
            var rows:Array = this.partCache[tab].rows as Array;
            var tabMaker:String = makerFromCategory(tab);
            i = 0;
            while(i < rows.length)
            {
               var m:String = this.makerFromIndex(String(rows[i].id));
               if(m.length == 0) { m = tabMaker; }
               if(m.length == 0) { m = makerOf(String(rows[i].name)); }
               addName(m);
               i++;
            }
            t++;
         }
         var fixed:Array = HsbAssign.MAKERS.concat(this.customMakerNames());
         i = 0;
         while(i < fixed.length)
         {
            addName(String(fixed[i]));
            i++;
         }
         out.sort(Array.CASEINSENSITIVE);
         this.pillMakers = out;
         this.pillMakersKey = key;
         return out.concat();
      }

      internal function sizeNames():Array
      {
         var out:Array = [];
         var i:int = 0;
         while(i < this.rows.length)
         {
            var s:String = String(this.rows[i].size);
            if(s.length > 0 && out.indexOf(s) < 0) { out.push(s); }
            i++;
         }
         out.sort();
         out.push("Unsized");
         return out;
      }

      internal function statChoices():Array
      {
         var out:Array = [];
         var cols:Array = this.availableColumns();
         var i:int = 0;
         while(i < cols.length)
         {
            var id:String = String(cols[i]);
            if(id != "value" && id != "mass" && id != "variants" && id != "maker" && id != "size" && id != "class" && id != "category" && id != "tag") { out.push({"id":"stat:" + id,"label":this.columnLabel(id)}); }
            i++;
         }
         return out;
      }

      internal function statNames():Object
      {
         var out:Object = {};
         out[this.statId] = this.statName;
         var sid:String;
         for(sid in this.statLabels) { out[sid] = this.columnLabel(sid); }
         return out;
      }

      // ---- paint ---------------------------------------------------------------------------

      private var ctrlY:Number = 0;
      // The sub-panel frame being painted: its top line's y, and the two openings in
      // that line (the caption's, and the corner controls' when it carries them).
      // Set by frameHead and read by frameEnd within one paint.
      private var frameY:Number = 0;
      private var frameCap0:Number = 0;
      private var frameCap1:Number = 0;
      private var frameCorner0:Number = 0;
      private var frameCorner1:Number = 0;

      internal function paint():void
      {
         this.dirty = false;
         this.listDirty = false;
         this.paintedFull = false;
         // Saved column widths are read again on each paint: the settings window and a
         // pack import can change them.
         this.widthMap = null;
         this.parkGrid();
         this.parkRows();
         this.wipe();
         // wipe() takes the old list sprite off the card. Drop it so the next paint
         // starts a list layer with no strokes from the rows that were just closed.
         this.listInk = null;
         if(!this.visible) { this.clearLoading(); return; }
         var k:HsbKit = this.kit;
         var cmp:Boolean = this.compactOn();
         var w:Number = this.clampWidth(builtWidth(k.lrg,cmp));
         if(this.collapsed)
         {
            this.clearLoading();
            this.paintTab(w);
            return;
         }
         var g:Graphics = this.gfx;
         var h:Number = this.fitHeight();
         k.card(this.graphics,0,0,w,h);
         var pad:Number = cmp ? 12 : 16;
         var y:Number = cmp ? 8 : 14;
         // List ink goes on before the grid holder and the row holder, so tile
         // and row labels stay above the row graphics.
         this.ensureListInk();
         this.listInk.graphics.clear();
         if(this.grid) { y = this.paintGridTop(w,pad,y,h - k.u(30) - 8); }
         else
         {
            // The notice stands in for the category tabs only: the title and the Find field stay
            // in the panel header under it (it used to cover them too). It still yields while Find
            // is typing.
            var banner:Boolean = this.hsb.bannerWanted() && !this.findOn;
            if(banner) { y = this.paintBanner(w,pad,y,this.stripTopHeight()); }
            y = this.paintStripTop(w,pad,y,banner);
            // Mockup 13: while Flight Check reads the list there are no pills, sort or columns.
            if(!this.readOnly) { y = this.paintStrip(w,pad,y); }
         }
         if(this.readOnly) { y = this.paintNoteLine(w,pad,y,"Read-only while Flight Check is open",HsbKit.MUTED); }
         var pillsWarn:String = this.hsb.pillsWarning();
         if(pillsWarn.length > 0 && !this.grid && !this.readOnly)
         {
            var warnLines:Array = pillsWarn.split("\n");
            var wl:int = 0;
            while(wl < warnLines.length) { y = this.paintNoteLine(w,pad,y,String(warnLines[wl]),HsbKit.ORANGE); wl++; }
         }
         // The card sits under the category header and above the parts list.
         // A negative y is above the panel, and the panel's top is 37px from
         // the view, so that card was clipped off the screen.
         if(!this.grid) { y = this.paintScanBanner(w,pad,y); }
         var detailed:Boolean = this.hsb.density == "detailed" || this.grid || this.readOnly;
         // Detailed rows draw two lines (name, then maker, size and variants), so Compact keeps
         // the Normal detailed pitch: with k.u(42) the second line ran into the next row.
         this.pitch = cmp ? (detailed ? k.u(50) : k.u(29)) : (detailed ? k.u(50) : k.u(37));
         var footH:Number = k.u(cmp ? 24 : 30);
         this.listTop = y;
         this.listH = h - y - footH - 8;
         if(!this.grid) { this.chromeHits = this.hits.length; }
         // The ALL CATEGORIES overlay stands in for the list until a tile is picked.
         if(!this.grid && this.readOnly) { this.paintSimpleList(w,LIST_PAD,y); }
         else if(!this.grid && this.loadingTab.length > 0) { this.paintLoading(w,LIST_PAD,y); }
         else if(!this.grid) { this.paintList(w,LIST_PAD,y); }
         var foot:TextField = k.text(13,HsbKit.MUTED);
         var footText:String = "Group rows show ranges \u00B7 open one for single values";
         if(this.grid) { footText = "The parts list returns when you pick a category"; }
         else if(this.unchecked > 0 && !this.readOnly) { footText = this.unchecked + " parts not checked yet \u00B7 preview a part to check it"; }
         else if(this.grid || this.readOnly || !this.hsb.groupsBy()) { footText = this.shownCount() + " of " + this.rows.length + " shown" + (this.flat.length > this.perPage() ? " \u00B7 scroll for more" : ""); }
         var unsortedN:int = this.unsortedCount();
         if(unsortedN > 0) { footText += " \u00B7 " + unsortedN + " unsorted"; }
         k.put(foot,footText);
         k.fit(foot,w - pad * 2);
         this.add(foot,pad,h - footH);
         this.sized(w,h);
         this.lastPaint = this.hsb.frame();
         this.paintedFull = this.visible && !this.collapsed && !this.readOnly && this.loadingTab.length == 0;
      }

      // Purpose: redraw only the parts list or the category tiles.
      // Inputs: none. Outputs: pooled row fields moved, list graphics redrawn.
      //    Header and strip TextFields stay. wipe() is not called.
      //    Falls back to a full paint when the card has not been fully painted,
      //    or when the list is empty, loading, read-only, or collapsed.
      // Dependencies: paintList, paintGridTiles, ensureListInk.
      private function paintListOnly():void
      {
         this.listDirty = false;
         if(!this.paintedFull || !this.visible || this.collapsed || this.readOnly || this.loadingTab.length > 0)
         {
            this.paint();
            return;
         }
         if(!this.grid && this.flat.length == 0)
         {
            this.paint();
            return;
         }
         this.ensureListInk();
         this.listInk.graphics.clear();
         if(this.hits.length > this.chromeHits) { this.hits.length = this.chromeHits; }
         if(this.grid) { this.paintGridTiles(); }
         else
         {
            this.parkRows();
            this.paintList(this.clampWidth(builtWidth(this.kit.lrg,this.compactOn())),LIST_PAD,this.listTop);
         }
         this.lastPaint = this.hsb.frame();
      }

      // Purpose: the sprite that holds list and tile graphics, above the header ink.
      // Inputs: none. Outputs: listInk on the card, with no leftover strokes when the
      //    sprite is new or was taken off the card by wipe().
      // Dependencies: wipe recreates ink and clears the old listInk.
      private function ensureListInk():void
      {
         if(this.listInk == null)
         {
            this.listInk = new Sprite();
            this.listInk.name = "listInk";
            this.listInk.mouseEnabled = false;
         }
         if(this.listInk.parent != this)
         {
            this.listInk.graphics.clear();
            this.addChild(this.listInk);
         }
      }

      private function get listGfx():Graphics
      {
         this.ensureListInk();
         return this.listInk.graphics;
      }

      // Purpose: the parts window's built-in width.
      // Inputs: true in the large-text movie (HsbKit.lrg). Outputs: BUILT_W or
      //    BUILT_W_LRG, in layout units. The one place the width is chosen: the
      //    browser, Settings' PARTS WINDOW WIDTH row and the hub's layout (the credits
      //    card sits left of it) all ask here.
      // Dependencies: none. Author: Moragar. Last modified: 2026-12-13.
      internal static function builtWidth(param1:Boolean, param2:Boolean = false):int
      {
         if(param2) { return param1 ? BUILT_W_COMPACT_LRG : BUILT_W_COMPACT; }
         return param1 ? BUILT_W_LRG : BUILT_W;
      }

      private function compactOn():Boolean
      {
         return this.hsb != null && this.hsb.isCompact != null && this.hsb.isCompact("Browser");
      }

      private function statsCompactOn():Boolean
      {
         return this.hsb != null && this.hsb.isCompact != null && this.hsb.isCompact("Stats");
      }

      // Purpose: the parts-browser width from Settings, kept on the screen.
      // Inputs: the built-in width (builtWidth). A saved width of 0 uses that.
      //    Outputs: never narrower than the built-in width unless the view is
      //    smaller, and never wider than the view or MAX_W.
      //    Dependencies: browserWidth, viewRect. Not called per frame.
      // Author: Moragar. Last modified: 2026-12-13.
      private function clampWidth(param1:Number):Number
      {
         var w:Number = this.hsb.browserWidth > 0 ? this.hsb.browserWidth : param1;
         if(w < param1) { w = param1; }
         if(w > MAX_W) { w = MAX_W; }
         var r:Object = this.hsb.viewRect();
         var sc:Number = this.hsb.uiScale > 0 ? this.hsb.uiScale : 1;
         var maxW:Number = (r.width - this.hsb.margin * 2) / sc - 40;
         if(maxW > MAX_W) { maxW = MAX_W; }
         if(maxW < 280) { maxW = 280; }
         if(w > maxW) { w = maxW; }
         return Math.round(w);
      }

      // The builder places panels by their painted size; a new size needs a new spot.
      private function sized(param1:Number, param2:Number):void
      {
         var moved:Boolean = param1 != this.boxW || param2 != this.boxH;
         this.boxW = param1;
         this.boxH = param2;
         if(moved) { this.hsb.place(); }
      }

      // Purpose: the browser's height, which the Colors card shares.
      // Inputs: none. Outputs: the height the player chose (Layout/BrowserHeight,
      //    PARTS WINDOW HEIGHT in Settings), or BUILT_H (846, mockup 1) when none is
      //    chosen; never more than the room above the prompt bar (heightRoom), so a
      //    taller choice, "Fill" included, ends 10 px above that bar; MIN_H at least.
      // Dependencies: heightRoom, the hub's browserHeight. Asked when the window is
      //    painted, not per frame.
      // Author: Moragar. Last modified: 2026-12-13.
      internal function fitHeight():Number
      {
         var want:Number = this.hsb.browserHeight > BUILT_H ? Math.min(Number(this.hsb.browserHeight),MAX_H) : BUILT_H;
         return Math.max(MIN_H,Math.min(want,this.heightRoom()));
      }

      // Purpose: the most height the parts window can take in this view.
      // Inputs: none. Outputs: layout units from the window's top edge down to
      //    PROMPT_GAP above the prompt (hints) bar. The bars' heights come from the
      //    hub, so the large movie's taller bars, a wider screen margin and the UI
      //    scale keep that room. With the Stats bar folded to its tab the prompt bar
      //    sits on the bottom edge (HorizonShipBuilder.place), and the room reaches
      //    down to it there; the hub repaints this window when that fold changes.
      // Dependencies: viewRect, margin, uiScale, the fold map. Not called per frame.
      // Author: Moragar. Last modified: 2026-12-13.
      internal function heightRoom():Number
      {
         var r:Object = this.hsb.viewRect();
         var edge:Number = this.hsb.margin + 3;
         var sc:Number = this.hsb.uiScale > 0 ? this.hsb.uiScale : 1;
         var bars:Number = this.kit.u(HorizonShipBuilder.HINTS_HEIGHT);
         if(!this.subFolded("Stats")) { bars += this.kit.u(this.statsCompactOn() ? HorizonShipBuilder.STATS_HEIGHT_COMPACT : HorizonShipBuilder.STATS_HEIGHT) + HorizonShipBuilder.BAR_GAP / sc; }
         return (r.height - edge * 2 - PROMPT_GAP) / sc - bars;
      }

      private function shownCount():int
      {
         return this.shownRows.length;
      }

      // Mockup 12: the collapsed browser is a slim tab on the right edge.
      private function paintTab(param1:Number):void
      {
         var k:HsbKit = this.kit;
         var tw:Number = k.u(36);
         var label:TextField = k.text(13,HsbKit.TEXT,true,2);
         k.put(label,this.tabName.toUpperCase());
         k.fit(label);
         var count:TextField = k.text(13,HsbKit.LABEL);
         k.put(count," \u00B7 " + this.shownCount() + " of " + this.rows.length);
         k.fit(count);
         var len:Number = label.width + count.width;
         var th:Number = len + k.u(80);
         k.card(this.graphics,0,0,tw,th,10);
         var s:Number = k.u(22);
         k.fill(this.gfx,(tw - s) / 2,10,s,s,5,0x1A2128,1);
         k.outline(this.gfx,(tw - s) / 2,10,s,s,5,HsbKit.EDGE_HI,1);
         k.icon(this.gfx,"chevL",(tw - s) / 2 + 3,13,s - 6,HsbKit.LABEL,1);
         // Measured before turning: a field turned -90 degrees reads upward from its origin, so
         // it spans its line height across and its text width up.
         var lw:Number = label.width;
         var lh:Number = label.height;
         var ch:Number = count.height;
         this.add(k.turnUp(label),(tw - lh) / 2,th - 30);
         this.add(k.turnUp(count),(tw - ch) / 2,th - 30 - lw);
         if(this.hsb.pills.onFor(this.tabId).length > 0) { k.icon(this.gfx,"diamond",(tw - 10) / 2,th - 20,10,k.accent,1); }
         this.hit(0,0,tw,th,"expand");
         this.sized(tw,th);
      }

      // Mockup 11: the notice takes the place of the category tabs and the title row while it
      // is up, so the pills and the list keep their mockup 1 places. param4 is the height of
      // the rows it covers; a longer message grows the notice instead of clipping it.
      private function paintBanner(param1:Number, param2:Number, param3:Number, param4:Number):Number
      {
         var k:HsbKit = this.kit;
         var w:Number = param1 - param2 * 2;
         var textX:Number = param2 + 38;
         var btnH:Number = k.u(28);
         var neverW:Number = k.buttonWidth("Don't show");
         var dismissW:Number = k.buttonWidth("Dismiss");
         var neverX:Number = param2 + w - 12 - neverW;
         var dismissX:Number = neverX - 8 - dismissW;
         var tag:TextField = k.text(12,HsbKit.ORANGE,true,1.5);
         k.put(tag,"WARNING");
         k.fit(tag);
         this.add(tag,textX,param3 + 10);
         var t1:TextField = k.text(14,HsbKit.TEXT,true);
         k.put(t1,"StarUI Ship Builder files found");
         k.fit(t1,w - 50);
         this.add(t1,textX,tag.y + tag.height + 2);
         var t2:TextField = k.text(13,HsbKit.LABEL);
         t2.multiline = true;
         t2.wordWrap = true;
         t2.width = dismissX - 12 - textX;
         k.put(t2,"Horizon is active. If the builder looks wrong, disable one mod and restart.");
         t2.height = t2.textHeight + 6;
         this.add(t2,textX,t1.y + t1.height);
         var h:Number = Math.max(param4 - 10,t2.y + t2.height + 8 - param3);
         k.fill(this.gfx,param2,param3,w,h,8,HsbKit.ORANGE_BG,1);
         k.outline(this.gfx,param2,param3,w,h,8,HsbKit.ORANGE,1);
         k.icon(this.gfx,"alert",param2 + 12,param3 + 10,18,HsbKit.ORANGE,1);
         var by:Number = param3 + h - btnH - 10;
         k.button(this,dismissX,by,"Dismiss","outline","banner.dismiss");
         k.button(this,neverX,by,"Don't show","orange","banner.never");
         return param3 + h + 10;
      }

      private function button(param1:Number, param2:Number, param3:String, param4:String, param5:Boolean, param6:* = null):Number
      {
         return this.kit.button(this,param1,param2,param3,param5 ? "accent" : "outline",param4,param6);
      }

      private function paintNoteLine(param1:Number, param2:Number, param3:Number, param4:String, param5:uint):Number
      {
         var t:TextField = this.kit.text(13,param5);
         this.kit.put(t,param4);
         this.kit.fit(t,param1 - param2 * 2);
         this.add(t,param2,param3);
         return param3 + t.height + 6;
      }

      // Purpose: the list area while a category click waits for the game.
      // Inputs: width, pad, top. Outputs: one accent line and one muted line.
      //    The old tab's rows are not drawn, so they are not mistaken for the
      //    new tab's. Dependencies: paintNoteLine.
      // Author: Moragar. Last modified: 2026-12-07.
      private function paintLoading(param1:Number, param2:Number, param3:Number):void
      {
         var y:Number = this.paintNoteLine(param1,param2 + 14,param3 + 12,"Loading " + this.loadingTab + "\u2026",this.kit.accent);
         this.paintNoteLine(param1,param2 + 14,y,"The game is building this category's list",HsbKit.MUTED);
      }

      // Purpose: every tag the player or the maker list gave a part, for a Tag pill.
      // Inputs: none. Outputs: distinct tags, sorted. Dependencies: subByForm, rows.
      //    Not per frame: the pill editor asks when its value menu opens.
      // Author: Moragar. Last modified: 2026-12-07.
      internal function tagNames():Array
      {
         var out:Array = [];
         var seenTag:Object = {};
         var id:String;
         for(id in (this.subByForm != null ? this.subByForm : {}))
         {
            var tag:String = String(this.subByForm[id]);
            if(tag.length > 0 && seenTag[tag.toLowerCase()] != true) { seenTag[tag.toLowerCase()] = true; out.push(tag); }
         }
         var i:int = 0;
         while(i < this.rows.length)
         {
            var own:String = this.rows[i].subtype != null ? String(this.rows[i].subtype) : "";
            if(own.length > 0 && seenTag[own.toLowerCase()] != true) { seenTag[own.toLowerCase()] = true; out.push(own); }
            i++;
         }
         out.sort(Array.CASEINSENSITIVE);
         return out;
      }

      // Purpose: the name the list is showing: a custom category, a saved tab, or the
      //    game's open tab. Inputs: none. Outputs: the name. Dependencies: isCustom.
      // Author: Moragar. Last modified: 2026-12-07.
      // Purpose: the category beside the shown one in Horizon's order (the All
      //    categories grid: game tabs, then custom categories), wrapping at the ends.
      // Inputs: -1 or 1. Outputs: the tile, or null with fewer than two tiles.
      // Dependencies: gridTiles (cached), viewName. Not per frame.
      // Author: Moragar. Last modified: 2026-12-07.
      private function viewStep(param1:int):Object
      {
         var tiles:Array = this.gridTiles();
         if(tiles == null || tiles.length < 2) { return null; }
         var cur:String = this.viewName();
         var at:int = -1;
         var i:int = 0;
         while(i < tiles.length)
         {
            if(String(tiles[i].name) == cur) { at = i; break; }
            i++;
         }
         if(at < 0) { return null; }
         return tiles[(at + param1 + tiles.length) % tiles.length];
      }

      private function viewStepName(param1:int):String
      {
         var tile:Object = this.viewStep(param1);
         return tile != null ? String(tile.name) : "";
      }

      internal function viewName():String
      {
         if(this.isCustom(this.horizonCat)) { return this.horizonCat; }
         if(this.browseTab.length > 0) { return this.browseTab; }
         return this.tabName;
      }

      // Height of the Categories sub-panel (paintCats: frame, tiles and pager row), which
      // the conflict notice stands in for. None above the Upgrade list or while folded.
      private function stripTopHeight():Number
      {
         var k:HsbKit = this.kit;
         if(this.upgrade || this.subFolded(HorizonShipBuilder.FOLD_CATEGORIES)) { return 0; }
         return FRAME_LINE + FRAME_TOP + k.u(TILE_H) + CAROUSEL_GAP + k.u(NAV_H) + FRAME_BOTTOM + FRAME_GAP;
      }

      // "Category X of N" (N once the ring was read; mods can add categories), else "Category X".
      internal function catLabel():String
      {
         var at:int = this.tilePlace() + 1;
         if(this.catTotal > 0 && at > 0) { return "Category " + Math.min(at,this.catTotal) + " of " + this.catTotal; }
         return at > 0 ? "Category " + at : "Category";
      }

      // Purpose: where the open tab sits among the ring's tabs, counted in index
      //    order. Inputs: none. Outputs: 0 for the first tab; the reported index
      //    itself while the ring table does not hold the tab. Dependencies: ringList.
      // Author: Moragar. Last modified: 2026-12-08.
      private function tilePlace():int
      {
         var i:int = 0;
         while(i < this.ringList.length)
         {
            if(int(this.ringList[i].index) == this.catIndex) { return i; }
            i++;
         }
         return this.catIndex;
      }

      // Page dots between param1 and param2, centered on param3: one per category (or MAX_DOTS
      // standing for them all), the current one a wide teal bar.
      private function paintDots(param1:Number, param2:Number, param3:Number):void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var total:int = this.catTotal > 0 ? this.catTotal : 14;
         var n:int = Math.min(total,MAX_DOTS);
         var at:int = this.catIndex < 0 ? -1 : Math.min(n - 1,int(Math.floor(this.tilePlace() * n / total)));
         var dot:Number = 5;
         var wide:Number = 16;
         var gap:Number = 4;
         var room:Number = param2 - param1;
         var need:Number = (n - 1) * (dot + gap) + wide;
         if(need > room && n > 1) { gap = Math.max(1,(room - wide - (n - 1) * dot) / (n - 1)); need = (n - 1) * (dot + gap) + wide; }
         var x:Number = param1 + Math.max(0,(room - need) / 2);
         var i:int = 0;
         while(i < n)
         {
            var w:Number = i == at ? wide : dot;
            k.fill(g,x,param3 - dot / 2,w,dot,dot / 2,i == at ? CAT_TEAL : 0x3A4248,1);
            x += w + gap;
            i++;
         }
      }

      // One category tile: icon left of the label in one row, centered; the current category
      // has the design's subtle teal fill and edge. An empty name draws a dash and no hit.
      private function catTile(param1:Number, param2:Number, param3:Number, param4:Number, param5:String, param6:Boolean, param7:Boolean, param8:String, param9:*):void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var empty:Boolean = param5 == null || param5.length == 0;
         if(param6)
         {
            k.fill(g,param1,param2,param3,param4,8,CAT_TEAL,TEAL_FILL_ALPHA);
            k.outline(g,param1,param2,param3,param4,8,CAT_TEAL,0.8);
         }
         else
         {
            k.fill(g,param1,param2,param3,param4,8,0x1A2128,1);
            k.outline(g,param1,param2,param3,param4,8,HsbKit.EDGE_HI,1);
         }
         var ink:uint = param6 ? HsbKit.TEXT : (empty ? HsbKit.DIM : HsbKit.LABEL);
         var iconS:Number = 16;
         var tab:TextField = k.text(13,ink,param6,1);
         k.retag(tab,"tab");
         k.put(tab,empty ? "\u2014" : param5.toUpperCase());
         k.fit(tab,param3 - iconS - 22);
         var gw:Number = (empty ? 0 : iconS + 6) + tab.width;
         var gx:Number = param1 + (param3 - gw) / 2;
         if(!empty) { k.icon(g,this.catIcon(param5),gx,param2 + (param4 - iconS) / 2,iconS,param6 ? CAT_TEAL : ink,1); }
         this.add(tab,gx + (empty ? 0 : iconS + 6),param2 + (param4 - tab.height) / 2);
         if(param7 && !empty) { this.hit(param1,param2,param3,param4,param8,param9); }
      }

      // True while the player has folded a header sub-panel (HorizonShipBuilder.SUBPANELS).
      private function subFolded(param1:String):Boolean
      {
         return this.hsb.collapsed != null && this.hsb.collapsed[param1] == true;
      }

      // Purpose: fold or open header sub-panels on a press.
      // Inputs: the sub-panel ids and true to fold. Outputs: the state, through
      //    HorizonShipBuilder.setFolds, which keeps it in the player file and asks
      //    for the repaint. Folding Search ends typing in Find first: a folded
      //    sub-panel has no field, and Find would hold the keys with none on screen.
      // Dependencies: endFind, HorizonShipBuilder.setFolds. Runs on a press only.
      // Author: Moragar. Last modified: 2026-12-13.
      private function foldSubs(param1:Array, param2:Boolean):void
      {
         if(param2 && this.findOn && param1.indexOf(HorizonShipBuilder.FOLD_SEARCH) >= 0) { this.endFind("folded"); }
         this.hsb.setFolds(param1,param2);
      }

      // Purpose: the header above the pills. First the strip of folded sub-panels,
      //    when one is folded; then Categories and Search, each in its frame while
      //    open. Categories comes first, Search second; Pills (paintStrip) third.
      // Inputs: the panel width, the side padding, the y to start at, and true while
      //    the conflict notice stands in for the Categories sub-panel (param4).
      // Outputs: the y under what was drawn. The Upgrade list has no Categories
      //    sub-panel and Flight Check's read-only list no Pills one, so neither is
      //    drawn or offered as a chip there. The corner controls (COLLAPSE ALL,
      //    EXPAND ALL and the button that folds the whole window) go on the first
      //    thing drawn: the strip, else the first open frame.
      // Dependencies: subFolded, paintChips, paintCats, paintFind. On a paint only.
      // Author: Moragar. Last modified: 2026-12-13.
      private function paintStripTop(param1:Number, param2:Number, param3:Number, param4:Boolean = false):Number
      {
         var y:Number = param3;
         var cats:Boolean = !this.upgrade && !param4;
         var pills:Boolean = !this.readOnly;
         var catsOpen:Boolean = cats && !this.subFolded(HorizonShipBuilder.FOLD_CATEGORIES);
         var findOpen:Boolean = !this.subFolded(HorizonShipBuilder.FOLD_SEARCH);
         var pillsOpen:Boolean = pills && !this.subFolded(HorizonShipBuilder.FOLD_PILLS);
         var corner:Boolean = true;
         if((cats && !catsOpen) || !findOpen || (pills && !pillsOpen))
         {
            y = this.paintChips(param1,param2,y,cats && !catsOpen,!findOpen,pills && !pillsOpen,catsOpen || findOpen || pillsOpen);
            corner = false;
         }
         if(catsOpen)
         {
            y = this.paintCats(param1,param2,y,corner);
            corner = false;
         }
         if(findOpen) { y = this.paintFind(param1,param2,y,corner); }
         return y;
      }

      // Purpose: start a header sub-panel: its caption and fold arrow on the frame's
      //    top line and, on the first frame drawn, the corner controls.
      // Inputs: the panel width, the sub-panel's top y, the caption, the sub-panel id
      //    (the "fold" press sends it) and whether this frame carries the corner
      //    controls.
      // Outputs: the y the contents start at. The frame is drawn by frameEnd once
      //    the contents' height is known; the openings in its top line are kept for
      //    it in frameCap0 to frameCorner1.
      // Dependencies: paintCorner, HsbKit.icon. Called on a paint only.
      // Author: Moragar. Last modified: 2026-12-13.
      private function frameHead(param1:Number, param2:Number, param3:String, param4:String, param5:Boolean):Number
      {
         var k:HsbKit = this.kit;
         var lineY:Number = param2 + FRAME_LINE;
         var cx:Number = FRAME_IN + 10;
         var cap:TextField = k.text(12,HsbKit.LABEL,true,1.5);
         k.put(cap,param3);
         k.fit(cap);
         k.icon(this.gfx,"chevD",cx,lineY - 6,12,HsbKit.LABEL,1);
         this.add(cap,cx + 14,lineY - cap.height / 2);
         this.hit(cx - 4,param2,cap.width + 22,FRAME_LINE * 2,"fold",param4);
         this.frameY = lineY;
         this.frameCap0 = cx - 4;
         this.frameCap1 = cx + 14 + cap.width + 4;
         this.frameCorner1 = param1 - FRAME_IN - 6;
         this.frameCorner0 = param5 ? this.paintCorner(param1 - FRAME_IN - 8,lineY,true,false,this.frameCap1 + 8) : this.frameCorner1;
         return lineY + (this.compactOn() ? 7 : FRAME_TOP);
      }

      // Purpose: close the sub-panel frameHead started: draw its frame around the
      //    contents. Inputs: the panel width and the y the contents end at.
      // Outputs: the y the next sub-panel starts at. Dependencies: HsbKit.frame.
      // Author: Moragar. Last modified: 2026-12-13.
      private function frameEnd(param1:Number, param2:Number):Number
      {
         var cmp:Boolean = this.compactOn();
         var bottom:Number = param2 + (cmp ? 4 : FRAME_BOTTOM);
         this.kit.frame(this.gfx,FRAME_IN,this.frameY,param1 - FRAME_IN * 2,bottom - this.frameY,8,FRAME_EDGE,this.frameCap0,this.frameCap1,this.frameCorner0,this.frameCorner1);
         return bottom + (cmp ? 4 : FRAME_GAP);
      }

      // Purpose: the header's corner controls, laid out leftward from a right edge:
      //    the button that folds the whole parts window to its tab, then COLLAPSE
      //    ALL while a sub-panel is open and EXPAND ALL while one is folded.
      // Inputs: the right edge, the y they are centered on, whether to draw
      //    COLLAPSE ALL and EXPAND ALL, and the x their words must stay right of.
      // Outputs: the x left of the controls. Presses: "collapse" for the window's
      //    button (as before), "foldall" with true to fold every sub-panel and false
      //    to open them all.
      // Dependencies: cornerButton. Called on a paint only.
      // Author: Moragar. Last modified: 2026-12-13.
      private function paintCorner(param1:Number, param2:Number, param3:Boolean, param4:Boolean, param5:Number):Number
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var cb:Number = k.u(20);
         var x:Number = param1 - cb;
         k.fill(g,x,param2 - cb / 2,cb,cb,5,0x1A2128,1);
         k.outline(g,x,param2 - cb / 2,cb,cb,5,HsbKit.EDGE_HI,1);
         k.icon(g,"dockR",x + 3,param2 - cb / 2 + 3,cb - 6,HsbKit.LABEL,1);
         this.hit(x - 3,param2 - cb / 2,cb + 6,cb,"collapse");
         x -= 10;
         if(param3) { x = this.cornerButton(x,param2,"COLLAPSE ALL","chevUU",true,param5); }
         if(param4) { x = this.cornerButton(x,param2,"EXPAND ALL","chevDD",false,param5); }
         return x + 4;
      }

      // One of the two fold-all controls: its words with a double arrow after them
      // or, when the words would cross param6 (the chips took the room), the arrow
      // alone in a box like the window's button beside it. Returns the x left of it.
      private function cornerButton(param1:Number, param2:Number, param3:String, param4:String, param5:Boolean, param6:Number):Number
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var s:Number = 14;
         var t:TextField = k.text(12,HsbKit.LABEL,true,1);
         k.put(t,param3);
         k.fit(t);
         var left:Number = param1 - s - 2 - t.width;
         if(left >= param6)
         {
            k.icon(g,param4,param1 - s,param2 - s / 2,s,HsbKit.LABEL,1);
            this.add(t,left,param2 - t.height / 2);
            this.hit(left - 3,param2 - 10,param1 - left + 6,20,"foldall",param5);
            return left - 10;
         }
         var cb:Number = k.u(20);
         left = param1 + 4 - cb;
         k.fill(g,left,param2 - cb / 2,cb,cb,5,0x1A2128,1);
         k.outline(g,left,param2 - cb / 2,cb,cb,5,HsbKit.EDGE_HI,1);
         k.icon(g,param4,left + (cb - s) / 2,param2 - s / 2,s,HsbKit.LABEL,1);
         this.hit(left - 3,param2 - cb / 2,cb + 6,cb,"foldall",param5);
         return left - 10;
      }

      // A chip's text: 12 px bold with the chips' letter spacing, fitted to its text.
      private function chipText(param1:String, param2:uint):TextField
      {
         var t:TextField = this.kit.text(12,param2,true,1);
         this.kit.put(t,param1);
         this.kit.fit(t);
         return t;
      }

      // The width paintChip gives these fields (the count and the badge may be null).
      private static function chipWidth(param1:TextField, param2:TextField, param3:TextField):Number
      {
         return 19 + param1.width + (param2 != null ? 2 + param2.width : 0) + (param3 != null ? 4 + param3.width + 8 : 0) + 8;
      }

      // One chip of the folded strip: an arrow, the sub-panel's name, a muted count
      // and an accent badge (either may be null). A press opens the sub-panel.
      private function paintChip(param1:Number, param2:Number, param3:Number, param4:TextField, param5:TextField, param6:TextField, param7:String):Number
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var w:Number = chipWidth(param4,param5,param6);
         k.fill(g,param1,param2,w,param3,6,0x1A2128,1);
         k.outline(g,param1,param2,w,param3,6,HsbKit.EDGE_HI,1);
         k.icon(g,"chevR",param1 + 5,param2 + (param3 - 12) / 2,12,HsbKit.LABEL,1);
         var lx:Number = param1 + 19;
         this.add(param4,lx,param2 + (param3 - param4.height) / 2);
         lx += param4.width;
         if(param5 != null)
         {
            this.add(param5,lx + 2,param2 + (param3 - param5.height) / 2);
            lx += 2 + param5.width;
         }
         if(param6 != null)
         {
            k.fill(g,lx + 4,param2 + 3,param6.width + 8,param3 - 6,(param3 - 6) / 2,k.accent,1);
            this.add(param6,lx + 8,param2 + (param3 - param6.height) / 2);
         }
         this.hit(param1,param2,w,param3,"fold",param7);
         return w;
      }

      // Purpose: the strip of folded sub-panels: one chip each, in the sub-panels'
      //    order, and the corner controls at its right end.
      // Inputs: the panel width, the side padding, the y, which of Categories,
      //    Search and Pills are folded (param4 to param6), and whether a sub-panel
      //    is still open (COLLAPSE ALL is drawn then).
      // Outputs: the y under the strip. The Categories chip names the category
      //    shown and its place ("9/20"); the Search chip has an ON badge while Find
      //    holds text; the Pills chip counts the pills that are on ("2 ON"). A long
      //    category name is cut to the room the other chips and the corner leave.
      // Dependencies: chipText, chipWidth, paintChip, paintCorner. On a paint only.
      // Author: Moragar. Last modified: 2026-12-13.
      private function paintChips(param1:Number, param2:Number, param3:Number, param4:Boolean, param5:Boolean, param6:Boolean, param7:Boolean):Number
      {
         var k:HsbKit = this.kit;
         var h:Number = k.u(CHIP_H);
         var gap:Number = 6;
         var catT:TextField = null;
         var catN:TextField = null;
         if(param4)
         {
            var view:String = this.viewName();
            catT = this.chipText(view.length > 0 ? view.toUpperCase() : "CATEGORIES",HsbKit.TEXT);
            var at:int = this.tilePlace() + 1;
            if(this.catTotal > 0 && at > 0) { catN = this.chipText(Math.min(at,this.catTotal) + "/" + this.catTotal,HsbKit.MUTED); }
         }
         var findT:TextField = param5 ? this.chipText("SEARCH",HsbKit.TEXT) : null;
         var findB:TextField = param5 && this.findText.length > 0 ? this.chipText("ON",HsbKit.INK_ON_ACCENT) : null;
         var pillT:TextField = param6 ? this.chipText("PILLS",HsbKit.TEXT) : null;
         var onN:int = param6 ? this.hsb.pills.onFor(this.tabId).length : 0;
         var pillB:TextField = onN > 0 ? this.chipText(onN + " ON",HsbKit.INK_ON_ACCENT) : null;
         var rest:Number = (findT != null ? chipWidth(findT,null,findB) + gap : 0) + (pillT != null ? chipWidth(pillT,null,pillB) + gap : 0);
         var chipsEnd:Number = param2 + rest + (catT != null ? chipWidth(catT,catN,null) + gap : 0);
         var right:Number = this.paintCorner(param1 - param2,param3 + h / 2,param7,true,chipsEnd + 4);
         var x:Number = param2;
         if(catT != null)
         {
            // The name gives way to the other chips and the corner controls.
            var room:Number = right - 4 - param2 - rest - (chipWidth(catT,catN,null) - catT.width);
            if(catT.width > room) { k.fit(catT,Math.max(k.u(30),room)); }
            x += this.paintChip(x,param3,h,catT,catN,null,HorizonShipBuilder.FOLD_CATEGORIES) + gap;
         }
         if(findT != null) { x += this.paintChip(x,param3,h,findT,null,findB,HorizonShipBuilder.FOLD_SEARCH) + gap; }
         if(pillT != null) { x += this.paintChip(x,param3,h,pillT,null,pillB,HorizonShipBuilder.FOLD_PILLS) + gap; }
         return param3 + h + 8;
      }

      // Purpose: the Categories sub-panel (Option B's toolbar). One row: the key
      //    that steps back, the previous, current and next category, the key that
      //    steps on. Under it: All categories, the page dots and "Category X of N"
      //    with the count of unsorted parts. A custom category adds Rename and Delete.
      // Inputs: the panel width, the side padding, the sub-panel's top y, and
      //    whether its frame carries the corner controls.
      // Outputs: the y the next sub-panel starts at. Flight Check takes the category
      //    keys while it is open (they switch its tabs), so the read-only list shows
      //    its categories without live keys, hits or the All categories press.
      // Dependencies: frameHead, frameEnd, catTile, paintDots, catLabel.
      // Author: Moragar. Last modified: 2026-12-13.
      private function paintCats(param1:Number, param2:Number, param3:Number, param4:Boolean):Number
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var d:Object = this.data != null ? this.data : {};
         var live:Boolean = !this.readOnly;
         var capInk:uint = live ? HsbKit.LABEL : HsbKit.DIM;
         var y:Number = this.frameHead(param1,param3,"CATEGORIES",HorizonShipBuilder.FOLD_CATEGORIES,param4);
         // These key names go into text fields, so a symbol is spelled out (capWords).
         var lb:String = HsbKit.capWords(this.hsb.keyName("PrevCategory"));
         var rb:String = HsbKit.capWords(this.hsb.keyName("NextCategory"));
         // Carousel: previous, current and next category; a press on a side tile steps there.
         // A custom category or a saved tab is what the list shows, so the carousel
         // centers on it and steps through Horizon's category order instead of the
         // game's ring.
         var viewing:Boolean = this.viewName() != this.tabName;
         var stepAct:String = viewing ? "vstep" : "tab";
         var names:Array = viewing ? [this.viewStepName(-1),this.viewName(),this.viewStepName(1)] : [this.cleanText(d.sPrevCategoryName),this.tabName,this.cleanText(d.sNextCategoryName)];
         var cmp:Boolean = this.compactOn();
         var tileH:Number = k.u(cmp ? 24 : TILE_H);
         var qT:TextField = k.text(13,capInk,true);
         k.put(qT,lb.length > 0 ? lb : "LB");
         k.fit(qT,k.u(CAP_MAX));
         k.icon(g,"chevL",param2,y + (tileH - 12) / 2,12,capInk,1);
         this.add(qT,param2 + 14,y + (tileH - qT.height) / 2);
         if(live) { this.hit(param2 - 4,y,14 + qT.width + 6,tileH,stepAct,-1); }
         var tT:TextField = k.text(13,capInk,true);
         k.put(tT,rb.length > 0 ? rb : "RB");
         k.fit(tT,k.u(CAP_MAX));
         var tx:Number = param1 - param2 - 12 - tT.width;
         this.add(tT,tx,y + (tileH - tT.height) / 2);
         k.icon(g,"chevR",tx + tT.width,y + (tileH - 12) / 2,12,capInk,1);
         if(live) { this.hit(tx - 2,y,tT.width + 12 + 6,tileH,stepAct,1); }
         var tilesX:Number = param2 + 14 + qT.width + TILE_GAP;
         var tileW:Number = (tx - TILE_GAP - tilesX - TILE_GAP * 2) / 3;
         var t:int = 0;
         while(t < 3)
         {
            this.catTile(tilesX + t * (tileW + TILE_GAP),y,tileW,tileH,String(names[t]),t == 1,live && t != 1,stepAct,t - 1);
            t++;
         }
         y += tileH + (cmp ? 3 : CAROUSEL_GAP);
         var navH:Number = k.u(cmp ? 16 : NAV_H);
         var navX:Number = param2;
         if(live)
         {
            k.icon(g,"grid4",param2,y + (navH - 14) / 2,14,k.accent,1);
            var all:TextField = k.text(13,k.accent,true);
            k.put(all,"All categories");
            k.fit(all);
            this.add(all,param2 + 18,y + (navH - all.height) / 2);
            this.hit(param2 - 4,y - 2,18 + all.width + 8,navH + 4,"grid");
            navX = param2 + 18 + all.width + 12;
         }
         var unsortedN:int = this.unsortedCount();
         var cl:TextField = k.text(13,HsbKit.MUTED);
         k.put(cl,this.catLabel() + (unsortedN > 0 ? " \u00B7 " + unsortedN + " unsorted" : ""));
         k.fit(cl,param1 - param2 - navX);
         var clx:Number = param1 - param2 - cl.width;
         this.add(cl,clx,y + (navH - cl.height) / 2);
         this.paintDots(navX,clx - 12,y + navH / 2);
         y += navH;
         if(this.isCustom(this.horizonCat))
         {
            y += 6;
            var rw:Number = k.button(this,param2,y,"Rename","outline","renamecat",null,k.u(28));
            k.button(this,param2 + rw + 8,y,"Delete","outline","deletecat",null,k.u(28));
            y += k.u(28);
         }
         return this.frameEnd(param1,y);
      }

      // Purpose: the Search sub-panel: the Find field over its whole width and,
      //    under it, the FIND IN switch.
      // Inputs: the panel width, the side padding, the sub-panel's top y, and
      //    whether its frame carries the corner controls.
      // Outputs: the y the next sub-panel starts at. The Upgrade list has no
      //    category tiles, so its name is drawn left of the field. While the player
      //    types, a check button at the field's end applies the text as ENTER does;
      //    the button that folds the window is on the header's corner, away from it
      //    (beside the field, players read it as the search button and a press there
      //    closed the parts window).
      // Dependencies: frameHead, frameEnd, findBox, paintFindScope.
      // Author: Moragar. Last modified: 2026-12-13.
      private function paintFind(param1:Number, param2:Number, param3:Number, param4:Boolean):Number
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var y:Number = this.frameHead(param1,param3,"SEARCH",HorizonShipBuilder.FOLD_SEARCH,param4);
         var viewName:String = this.viewName();
         var fx:Number = param2;
         if(this.upgrade)
         {
            var title:TextField = k.text(20,HsbKit.TEXT,true,3);
            k.put(title,viewName.toUpperCase());
            k.fit(title,k.u(160));
            this.add(title,param2 + 2,y + (k.u(32) - title.height) / 2);
            fx = param2 + 2 + Math.max(k.u(70),title.width + 8);
         }
         var applies:Boolean = this.findOn;
         var cb:Number = k.u(22);
         var fw:Number = param1 - param2 - fx - (applies ? cb + 6 : 0);
         // The field names where Find looks: the Upgrade list's Find looks in that list,
         // and with the FIND IN switch on the pills it looks in what they list.
         var findHint:String = this.findEverywhere() ? "Find every category" : (viewName.length > 0 ? "Find " + viewName.toLowerCase() : "Find parts");
         if(this.findInPills())
         {
            var pillsOn:Array = this.hsb.pills.onFor(this.tabId);
            findHint = "Find in " + (pillsOn.length == 1 ? String(pillsOn[0].name) : pillsOn.length + " pills");
         }
         this.findBox(fx,y,fw,k.u(32),findHint);
         if(applies)
         {
            k.fill(g,param1 - param2 - cb,y + (k.u(32) - cb) / 2,cb,cb,5,k.accent,1);
            k.icon(g,"check",param1 - param2 - cb + 3,y + (k.u(32) - cb) / 2 + 3,cb - 6,HsbKit.INK_ON_ACCENT,1);
            this.hit(param1 - param2 - cb - 4,y,cb + 8,k.u(32),"findapply");
         }
         y += k.u(32);
         var scopeY:Number = y + 6;
         var scopeEnd:Number = this.paintFindScope(param1,param2,scopeY);
         if(scopeEnd > scopeY) { y = scopeEnd; }
         return this.frameEnd(param1,y);
      }

      // Purpose: the FIND IN switch under the Find field: one three-way control
      //    that says where Find looks. Its sides are the pills that are on (only
      //    while one is), the category shown, and ALL CATEGORIES.
      // Inputs: the panel width, the side padding and the y to draw at. Outputs: the
      //    y under the row; the same y, with nothing drawn, above the Upgrade list
      //    and Flight Check's read-only list, whose Find has no such choice. The row
      //    is the caption, the kit's segmented control (the chosen side filled; a
      //    press sends "findscope" with the side's place in the row) and, while a
      //    pill is on and it fits whole, a short note of what the chosen side does
      //    with the pills. Long names tighten the segments, then are cut shorter.
      // Dependencies: pillScope, scopeLabels, HsbKit.segments and segmentsWidth.
      //    Called by paintFind, so on a paint only.
      // Author: Moragar. Last modified: 2026-12-13.
      private function paintFindScope(param1:Number, param2:Number, param3:Number):Number
      {
         if(this.upgrade || this.readOnly) { return param3; }
         var on:Array = this.hsb.pills.onFor(this.tabId);
         var withPills:Boolean = this.pillScope(on);
         var k:HsbKit = this.kit;
         var h:Number = k.u(24);
         var cap:TextField = k.text(13,HsbKit.LABEL,false,1);
         k.put(cap,"FIND IN");
         k.fit(cap);
         this.add(cap,param2,param3 + (h - cap.height) / 2);
         var labels:Array = this.scopeLabels(SCOPE_NAME_MAX);
         var sx:Number = param2 + cap.width + 8;
         var segPad:Number = 20;
         var segSpace:Number = 1.2;
         // A long pill name beside a long category name: tighter segments, as the
         // pill import dialog does, then shorter names, before anything runs past
         // the panel.
         if(k.segmentsWidth(labels) > param1 - param2 - sx)
         {
            segPad = 14;
            segSpace = 0.6;
            if(k.segmentsWidth(labels,segPad,segSpace) > param1 - param2 - sx) { labels = this.scopeLabels(SCOPE_NAME_MIN); }
         }
         var chosen:int = this.findInPills() ? 0 : (withPills ? 1 : 0) + (this.findAll ? 1 : 0);
         var sw:Number = k.segments(this,sx,param3,labels,chosen,"findscope",h,true,segPad,segSpace);
         if(withPills)
         {
            var one:Boolean = on.length == 1;
            var note:TextField = k.text(13,HsbKit.MUTED);
            k.put(note,this.findPill ? (one ? "Within this pill" : "Within these pills") : (one ? "Pill left out" : "Pills left out"));
            k.fit(note);
            if(sx + sw + 10 + note.width <= param1 - param2) { this.add(note,sx + sw + 10,param3 + (h - note.height) / 2); }
         }
         return param3 + h;
      }

      // Purpose: the Pills sub-panel: the pills bar, and under it what the list
      //    shows ("Showing N of M"), what narrows it and CLEAR ALL.
      // Inputs: the panel width, the side padding and the sub-panel's top y.
      // Outputs: the y the table bar starts at.
      // Dependencies: frameHead, frameEnd, paintPills, clearButton.
      // Author: Moragar. Last modified: 2026-12-13.
      private function paintPillBox(param1:Number, param2:Number, param3:Number):Number
      {
         var k:HsbKit = this.kit;
         var y:Number = this.paintPills(param1,param2,this.frameHead(param1,param3,"PILLS",HorizonShipBuilder.FOLD_PILLS,false)) + 8;
         var rowH:Number = k.u(24);
         var avail:Number = param1 - param2 * 2;
         var on:Array = this.hsb.pills.onFor(this.tabId);
         var narrowed:Boolean = on.length > 0 || this.findText.length > 0;
         var showing:TextField = k.text(14,HsbKit.TEXT);
         k.put(showing,"Showing " + this.shownCount() + " of " + this.rows.length + this.hiddenText() + this.gatedText());
         k.fit(showing);
         if(!narrowed)
         {
            k.fit(showing,avail);
            this.add(showing,param2,y + (rowH - showing.height) / 2);
            return this.frameEnd(param1,y + rowH);
         }
         var what:TextField = k.text(13,k.accent);
         k.put(what,on.length == 1 ? String(on[0].name) + " is on" : (on.length > 1 ? on.length + " pills are on" : "Find is on"));
         k.fit(what);
         var clearMeasure:TextField = k.text(12,HsbKit.TEXT,true,1.5);
         k.put(clearMeasure,"CLEAR ALL");
         k.fit(clearMeasure);
         var clearNeed:Number = 10 + 10 + 6 + clearMeasure.width + 10 + 10;
         if(showing.width + 12 + what.width + clearNeed <= avail)
         {
            var clearW:Number = this.clearButton(param1 - param2,y) + 10;
            this.add(showing,param2,y + (rowH - showing.height) / 2);
            this.add(what,param1 - param2 - clearW - what.width,y + (rowH - what.height) / 2);
            return this.frameEnd(param1,y + rowH);
         }
         // Stack onto two rows when the status line, active pill name and CLEAR ALL
         // do not all fit whole on one row, so none of them are clipped or crowded.
         k.fit(showing,avail);
         this.add(showing,param2,y + (rowH - showing.height) / 2);
         var y2:Number = y + rowH + 4;
         var clearW2:Number = this.clearButton(param1 - param2,y2) + 10;
         k.fit(what,Math.max(k.u(60),avail - clearW2));
         this.add(what,param2,y2 + (rowH - what.height) / 2);
         return this.frameEnd(param1,y2 + rowH);
      }

      // The header under Search: the Pills sub-panel while it is open; then the table
      // bar (sort, columns, next unsorted, grouping, density) and the column headers.
      private function paintStrip(param1:Number, param2:Number, param3:Number):Number
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var y:Number = param3;
         if(!this.subFolded(HorizonShipBuilder.FOLD_PILLS)) { y = this.paintPillBox(param1,param2,y); }
         y += 2;
         this.ctrlY = y;
         var rh:Number = k.u(28);
         // Laid out from the right edge first (density pair, BY MAKER switch, its label) so the
         // sort and columns boxes take only the room left and can never run into it.
         var dw:Number = k.u(58);
         var dx:Number = param1 - param2 - dw;
         k.outline(g,dx,y,dw,rh,6,HsbKit.EDGE_HI,1);
         var bs:Number = (dw - 6) / 2;
         var dens:Array = ["compact","detailed"];
         var dd:int = 0;
         while(dd < 2)
         {
            var on2:Boolean = this.hsb.density == String(dens[dd]);
            var bx:Number = dx + 2 + dd * (bs + 2);
            if(on2) { k.fill(g,bx,y + 2,bs,rh - 4,5,k.accent,1); }
            k.icon(g,dd == 0 ? "rows" : "compact",bx + (bs - 18) / 2,y + (rh - 18) / 2,18,on2 ? HsbKit.INK_ON_ACCENT : HsbKit.TEXT,1);
            this.hit(bx,y,bs,rh,"density",String(dens[dd]));
            dd++;
         }
         var tgx:Number = dx - 16 - k.u(38);
         k.toggle(g,tgx,y + (rh - k.u(18)) / 2,this.hsb.groupsBy());
         var bm:TextField = k.text(13,HsbKit.LABEL,false,1);
         k.put(bm,this.hsb.groupLabel());
         k.fit(bm);
         var bmx:Number = tgx - 7 - bm.width;
         this.add(bm,bmx,y + (rh - bm.height) / 2);
         this.hit(bmx - 4,y,tgx + k.u(38) - bmx + 4,rh,"bymaker");
         if(this.unsortedCount() > 0)
         {
            var nx:TextField = k.text(13,HsbKit.LABEL,false,1);
            k.putCaps(nx,"$HSB Next","NEXT");
            k.fit(nx);
            var nxX:Number = bmx - 12 - nx.width;
            this.add(nx,nxX,y + (rh - nx.height) / 2);
            this.hit(nxX - 4,y,nx.width + 8,rh,"nextunsorted");
            bmx = nxX;
         }
         // Mockup 8: the button stays lit while its chooser is open.
         var colsOpen:Boolean = this.colsPop != null && this.colsPop.parent != null;
         var colT:TextField = k.text(13,colsOpen ? k.accent : HsbKit.TEXT,true,1);
         k.put(colT,"COLUMNS");
         k.fit(colT);
         var colN:TextField = k.text(13,k.accent,true);
         k.put(colN,String(this.columns().length));
         k.fit(colN);
         var cw:Number = k.u(22) + colT.textWidth + 7 + colN.textWidth + 8;
         var sortShown:String = this.activeSort();
         var sorted:Boolean = sortShown.length > 0;
         // Box chrome around the label: 11 in, the direction arrow when sorted, the chevron.
         var chrome:Number = sorted ? k.u(46) : k.u(37);
         var sortT:TextField = k.text(13,HsbKit.TEXT);
         k.put(sortT,sorted ? this.columnLabel(sortShown) : "Game order");
         k.fit(sortT);
         var sl:TextField = k.text(13,HsbKit.LABEL,false,1);
         k.put(sl,"SORT");
         k.fit(sl);
         var sx:Number = param2 + sl.textWidth + 7;
         var room:Number = bmx - 9 - cw - 10 - chrome + 6;
         // The SORT caption gives way before the chosen sort is cut short.
         if(sortT.width > room - sx) { sx = param2; }
         else { this.add(sl,param2,y + (rh - sl.height) / 2); }
         k.fit(sortT,Math.max(k.u(30),room - sx));
         var sw:Number = Math.min(sortT.width - 6,sortT.textWidth) + chrome;
         this.fieldBox(sx,y,sw,rh);
         this.add(sortT,sx + 9,y + (rh - sortT.height) / 2);
         // Arrows meet the middle of the words beside them (k.iconY), not the field's middle.
         if(sorted) { k.icon(g,this.sortDesc ? "sortDown" : "sortUp",sx + 11 + Math.min(sortT.width - 6,sortT.textWidth),k.iconY(sortT,14),14,k.accent,1); }
         k.icon(g,"chevD",sx + sw - 21,k.iconY(sortT,14),14,HsbKit.LABEL,1);
         this.hit(sx,y,sw,rh,"sort");
         var cx:Number = sx + sw + 10;
         this.fieldBox(cx,y,cw,rh);
         if(colsOpen) { k.outline(g,cx,y,cw,rh,6,k.accent,1); }
         k.icon(g,"columns",cx + 4,y + (rh - 18) / 2,18,colsOpen ? k.accent : HsbKit.TEXT,1);
         this.add(colT,cx + k.u(22) - 2,y + (rh - colT.height) / 2);
         this.add(colN,cx + k.u(22) + colT.textWidth + 7 - 2,y + (rh - colN.height) / 2);
         this.hit(cx,y,cw,rh,"columns");
         y += rh + 13;
         k.hline(g,LIST_PAD,y,param1 - LIST_PAD * 2,0x1D2328,1);
         y += 12;
         return this.paintHeader(param1,LIST_PAD,y);
      }

      private function fieldBox(param1:Number, param2:Number, param3:Number, param4:Number):void
      {
         this.kit.fill(this.gfx,param1,param2,param3,param4,6,HsbKit.FIELD,1);
         this.kit.outline(this.gfx,param1,param2,param3,param4,6,HsbKit.EDGE_HI,1);
      }

      private function findBox(param1:Number, param2:Number, param3:Number, param4:Number, param5:String):void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         // startFind refuses while Flight Check reads the list, so the field is drawn inert then.
         var live:Boolean = !this.readOnly;
         k.fill(g,param1,param2,param3,param4,8,HsbKit.FIELD,1);
         k.outline(g,param1,param2,param3,param4,8,this.findOn ? k.accent : (live ? HsbKit.EDGE_HI : HsbKit.EDGE),1);
         k.icon(g,"search",param1 + 10,param2 + (param4 - 16) / 2,16,live ? HsbKit.LABEL : HsbKit.DIM,1);
         var t:TextField = k.text(14,this.findText.length > 0 ? HsbKit.TEXT : (live ? HsbKit.MUTED : HsbKit.DIM));
         k.put(t,this.findText.length > 0 ? this.findText + (this.findOn ? "|" : "") : (this.findOn ? "|" : param5));
         var hasText:Boolean = this.findText.length > 0 && live;
         var clearS:Number = k.u(22);
         k.fit(t,param3 - 80 - (hasText ? clearS + 6 : 0));
         this.add(t,param1 + 34,param2 + (param4 - t.height) / 2);
         // Find has a keyboard key and no controller button: no cap with a controller.
         var key:String = !this.hsb.padOn && this.hsb.keyFind.length > 0 && this.hsb.keyFind != "0" ? this.hsb.keyFind : "";
         var capX:Number = param1 + param3 - 10 - k.u(26);
         if(key.length > 0 && live) { k.keycap(this,capX,param2 + (param4 - k.u(22)) / 2,key,HsbKit.LABEL); }
         if(live) { this.hit(param1,param2,param3,param4,"find"); }
         // A clear (x) inside the field while it holds text; it empties the field like Esc.
         if(hasText)
         {
            var clx:Number = (key.length > 0 ? capX - 6 : param1 + param3 - 8) - clearS;
            var cly:Number = param2 + (param4 - clearS) / 2;
            k.fill(g,clx,cly,clearS,clearS,clearS / 2,0x1A2128,1);
            k.outline(g,clx,cly,clearS,clearS,clearS / 2,HsbKit.EDGE_HI,1);
            k.icon(g,"x",clx + (clearS - 12) / 2,cly + (clearS - 12) / 2,12,HsbKit.TEXT,1);
            this.hit(clx - 2,param2,clearS + 4,param4,"findclear");
         }
      }

      private function clearButton(param1:Number, param2:Number):Number
      {
         var k:HsbKit = this.kit;
         var t:TextField = k.text(12,HsbKit.TEXT,true,1.5);
         k.put(t,"CLEAR ALL");
         k.fit(t);
         var bh:Number = k.u(24);
         var bw:Number = 10 + 10 + 6 + t.width + 10;
         var x:Number = param1 - bw;
         k.outline(this.gfx,x,param2,bw,bh,bh / 2,HsbKit.EDGE_HI,1);
         k.icon(this.gfx,"x",x + 8,param2 + (bh - 12) / 2,12,HsbKit.TEXT,1);
         this.add(t,x + 24,param2 + (bh - t.height) / 2);
         this.hit(x,param2,bw,bh,"clear");
         return bw;
      }

      // Purpose: the pills bar: the tab's pinned pills (HsbPillModel.MAX_PINNED at
      //    most), then More, and at the row's end the round New pill and gear buttons.
      // Inputs: the panel width, the side padding and the y. Outputs: the y under the
      //    row. On pills are solid, off pills dashed, as before. Every other pill of
      //    the tab is in the More list. A pill that is on and not pinned gets no
      //    chip of its own (two controls side by side read as two menus): More shows
      //    it instead, in an accent badge with its name, or "N on" for several, and
      //    More's edge and arrow take the accent. A tab with no pill has no More.
      //    When the row is short of room the longest pinned names are cut; no pill
      //    drops out of the row. The two round buttons keep their place at the
      //    right end whatever the pills are.
      // Dependencies: HsbPillModel.pinned and forTab, pillWidth, pillCap. Hits: "pill"
      //    with the id, "more", "newpill", "pillgear". Called on a paint only.
      // Author: Moragar. Last modified: 2026-12-13.
      private function paintPills(param1:Number, param2:Number, param3:Number):Number
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var ph:Number = k.u(28);
         var gap:Number = 7;
         var list:Array = this.hsb.pills.forTab(this.tabId);
         var row:Array = this.hsb.pills.pinned(this.tabId);
         // The pills gear (Import, Export / Share, Manage) is the last button of the row.
         var gearX:Number = param1 - param2 - ph;
         k.fill(g,gearX,param3,ph,ph,ph / 2,0x1A2128,1);
         k.outline(g,gearX,param3,ph,ph,ph / 2,HsbKit.EDGE_HI,1);
         k.icon(g,"gear",gearX + (ph - 14) / 2,param3 + (ph - 14) / 2,14,HsbKit.TEXT,1);
         // New pill is a round plus, left of the gear.
         var plusX:Number = gearX - gap - ph;
         k.fill(g,plusX,param3,ph,ph,ph / 2,0x1A2128,1);
         k.outline(g,plusX,param3,ph,ph,ph / 2,HsbKit.MUTED,1);
         k.icon(g,"plus",plusX + (ph - 14) / 2,param3 + (ph - 14) / 2,14,HsbKit.TEXT,1);
         if(list.length == 0)
         {
            this.hit(plusX,param3,ph,ph,"newpill");
            this.hit(gearX,param3,ph,ph,"pillgear");
            return param3 + ph;
         }
         // The pills that are on with no place on the bar: More stands for them.
         var loose:int = 0;
         var looseName:String = "";
         var i:int = 0;
         while(i < list.length)
         {
            if(row.indexOf(list[i]) < 0 && this.hsb.pills.isOn(String(list[i].id)))
            {
               loose++;
               if(loose == 1) { looseName = String(list[i].name); }
            }
            i++;
         }
         var moreT:TextField = k.text(13,HsbKit.TEXT);
         k.put(moreT,"More");
         k.fit(moreT);
         // More without a badge: its ends, its word and its arrow.
         var moreW:Number = 10 + moreT.width + 16 + 6;
         // The room the pinned pills and More's badge share.
         var room:Number = plusX - gap - moreW - param2 - row.length * gap;
         var badgeT:TextField = null;
         if(loose > 0)
         {
            // The badge's name gives way before a pinned name is cut: it has what the
            // pinned pills leave, between MORE_BADGE_MIN and MORE_BADGE_MAX.
            var natural:Number = 0;
            i = 0;
            while(i < row.length)
            {
               natural += this.pillWidth(String(row[i].name),this.hsb.pills.isOn(String(row[i].id)) ? PILL_ON : PILL_OFF);
               i++;
            }
            badgeT = k.text(12,HsbKit.INK_ON_ACCENT,true);
            k.put(badgeT,loose == 1 ? looseName : loose + " on");
            k.fit(badgeT,Math.max(k.u(MORE_BADGE_MIN),Math.min(k.u(MORE_BADGE_MAX),room - natural - 10)));
            moreW += 2 + badgeT.width + 8;
            room -= 2 + badgeT.width + 8;
         }
         var cap:Number = this.pillCap(row,room);
         var x:Number = param2;
         i = 0;
         while(i < row.length)
         {
            var p:Object = row[i];
            var on:Boolean = this.hsb.pills.isOn(String(p.id));
            var pw:Number = Math.min(cap,this.pillWidth(String(p.name),on ? PILL_ON : PILL_OFF));
            var ok:Boolean = HsbPillModel.usable(p);
            if(on) { k.fill(g,x,param3,pw,ph,ph / 2,k.accent,1); }
            else { k.dashed(g,x,param3,pw,ph,ph / 2,ok ? k.accent : HsbKit.DIM,1); }
            // Glyph boxes are wider than the glyphs: the check starts 2 px and the diamond
            // 2 px inside their boxes, so the boxes sit 2 px left of where the shapes show.
            var lx:Number = x + 10;
            if(on)
            {
               k.icon(g,"check",lx,param3 + (ph - 12) / 2,12,HsbKit.INK_ON_ACCENT,1);
               lx += 15;
            }
            k.icon(g,"diamond",lx,param3 + (ph - 10) / 2,10,on ? HsbKit.INK_ON_ACCENT : (ok ? k.accent : HsbKit.DIM),1);
            lx += 13;
            var t:TextField = k.text(13,on ? HsbKit.INK_ON_ACCENT : (ok ? HsbKit.TEXT : HsbKit.DIM));
            k.put(t,String(p.name));
            // The name's room is the pill less its glyphs and ends; a whole pill is not cut.
            k.fit(t,pw - (lx - x) - 6);
            this.add(t,lx,param3 + (ph - t.height) / 2);
            if(ok) { this.hit(x,param3,pw,ph,"pill",String(p.id)); }
            x += pw + gap;
            i++;
         }
         var lit:Boolean = loose > 0;
         k.fill(g,x,param3,moreW,ph,ph / 2,0x1A2128,1);
         k.outline(g,x,param3,moreW,ph,ph / 2,lit ? k.accent : HsbKit.EDGE_HI,1);
         this.add(moreT,x + 10,param3 + (ph - moreT.height) / 2);
         if(badgeT != null)
         {
            var bx:Number = x + 10 + moreT.width + 2;
            k.fill(g,bx,param3 + 4,badgeT.width + 8,ph - 8,(ph - 8) / 2,k.accent,1);
            this.add(badgeT,bx + 4,param3 + (ph - badgeT.height) / 2);
         }
         k.icon(g,"chevD",x + moreW - 6 - 14,param3 + (ph - 14) / 2,14,lit ? k.accent : HsbKit.LABEL,1);
         this.hit(x,param3,moreW,ph,"more");
         // After More, so the arrows and Tab reach the row's controls left to right.
         this.hit(plusX,param3,ph,ph,"newpill");
         this.hit(gearX,param3,ph,ph,"pillgear");
         return param3 + ph;
      }

      // Purpose: the widest a pinned pill may be so the pinned pills fit the bar.
      // Inputs: the pinned pills and the room they share (gaps taken off). Outputs:
      //    a width no pill is drawn past: Number.MAX_VALUE when they fit as they
      //    are; else the cap that shares the room, where a pill narrower than its
      //    share leaves the rest to the longer ones; never under PILL_MIN.
      // Dependencies: pillWidth, HsbPillModel.isOn. At most MAX_PINNED pills, so the
      //    passes are a handful of sums. Called by paintPills, on a paint only.
      // Author: Moragar. Last modified: 2026-12-13.
      private function pillCap(param1:Array, param2:Number):Number
      {
         var n:int = param1.length;
         if(n == 0) { return Number.MAX_VALUE; }
         var cap:Number = Number.MAX_VALUE;
         var pass:int = 0;
         while(pass <= n)
         {
            var kept:Number = 0;
            var wide:int = 0;
            var i:int = 0;
            while(i < n)
            {
               var w:Number = this.pillWidth(String(param1[i].name),this.hsb.pills.isOn(String(param1[i].id)) ? PILL_ON : PILL_OFF);
               if(w <= cap) { kept += w; }
               else { wide++; }
               i++;
            }
            // First pass: everything fits as it is. Later passes: the pills wider
            // than the cap share what the narrower ones leave, until that settles.
            if(pass == 0)
            {
               if(kept <= param2) { return Number.MAX_VALUE; }
               cap = param2 / n;
            }
            else
            {
               if(wide == 0) { break; }
               var next:Number = (param2 - kept) / wide;
               if(next <= cap + 0.01) { break; }
               cap = next;
            }
            pass++;
         }
         return Math.max(this.kit.u(PILL_MIN),cap);
      }

      // Mockup 1 pill sizes around the name: on pills hold a check and a diamond, off
      // pills a diamond.
      private function pillWidth(param1:String, param2:int):Number
      {
         // One measuring field for every pill, not a new one per pill per paint.
         if(this.pillMeasure == null) { this.pillMeasure = this.kit.text(13,0); }
         var t:TextField = this.pillMeasure;
         this.kit.put(t,param1);
         if(param2 == PILL_ON) { return t.textWidth + 52; }
         return t.textWidth + 36;
      }

      // ---- column widths --------------------------------------------------------------------

      // The tab's saved widths, read once per paint (paint clears it): column id to
      // layout units. The column being dragged is held apart in widthDrag until release.
      private var widthMap:Object = null;
      private var widthDrag:Object = null;

      // Purpose: read a saved width list. Inputs: "mass w 90" entries without the
      //    spaces, joined by commas ("massw90,valuew130"): a column id, the letter w
      //    and the width in layout units. Outputs: column id to width, each within
      //    COL_MIN..COL_MAX; an entry that does not parse is skipped.
      // Dependencies: none. The plugin checks the same format (hsb::ValidWidthValue).
      // Author: Moragar. Last modified: 2026-12-09.
      internal static function parseWidths(param1:String):Object
      {
         var out:Object = {};
         if(param1 == null || param1.length == 0) { return out; }
         var bits:Array = param1.split(",");
         var i:int = 0;
         while(i < bits.length)
         {
            var entry:Object = widthEntry(String(bits[i]));
            if(entry != null) { out[String(entry.id)] = Number(entry.units); }
            i++;
         }
         return out;
      }

      // Purpose: one entry of a width list. Inputs: "massw90": a column id, the
      //    letter w and one to three digits. Outputs: {id, units, plain}, or null
      //    when the text has another form or the width is outside COL_MIN..COL_MAX.
      //    plain is true when the id is letters and digits only, as the plugin
      //    requires of a saved entry. Dependencies: HsbPillModel.columnId.
      // Author: Moragar. Last modified: 2026-12-09.
      private static function widthEntry(param1:String):Object
      {
         var d:int = param1.length;
         while(d > 0 && param1.charAt(d - 1) >= "0" && param1.charAt(d - 1) <= "9") { d--; }
         if(d < 2 || d >= param1.length || param1.length - d > 3 || param1.charAt(d - 1) != "w") { return null; }
         var raw:String = param1.substring(0,d - 1);
         var id:String = HsbPillModel.columnId(raw);
         var units:Number = Number(param1.substring(d));
         if(id.length == 0 || units < COL_MIN || units > COL_MAX) { return null; }
         return {"id":id,"units":units,"plain":id.toLowerCase() == raw.toLowerCase()};
      }

      // Purpose: tell a saved width list from a column set, for a key in the first
      //    form of the width key ("<tab>ColW"), which a tab can have as its own key.
      // Inputs: the saved value. Outputs: true when every entry is a width entry as
      //    the plugin wrote it (hsb::ValidWidthValue): at most MAX_SAVED_WIDTHS of
      //    them, each a plain id, w and a width in range. A column set is a list of
      //    column ids, and no column id the game names ends in w and such a number.
      // Dependencies: widthEntry.
      // Author: Moragar. Last modified: 2026-12-09.
      internal static function isWidthList(param1:String):Boolean
      {
         if(param1 == null || param1.length == 0) { return false; }
         var bits:Array = param1.split(",");
         if(bits.length > MAX_SAVED_WIDTHS) { return false; }
         var i:int = 0;
         while(i < bits.length)
         {
            var entry:Object = widthEntry(String(bits[i]));
            if(entry == null || entry.plain != true) { return false; }
            i++;
         }
         return true;
      }

      // Purpose: whether a [Columns] entry holds column widths, so the column
      //    chooser does not name it as a tab with a set of its own.
      // Inputs: the key and its value. Outputs: true for a key in the width form
      //    ("<tab>_ColW"), and for a key in the first form ("<tab>ColW") whose value
      //    is a width list; false for a tab's column set, also when the tab's own
      //    key ends in ColW. Dependencies: isWidthList.
      // Author: Moragar. Last modified: 2026-12-09.
      internal static function holdsWidths(param1:String, param2:String):Boolean
      {
         if(param1 == null) { return false; }
         if(param1.length > WIDTH_KEY.length && param1.substr(-WIDTH_KEY.length) == WIDTH_KEY) { return true; }
         return param1.length > OLD_WIDTH_KEY.length && param1.substr(-OLD_WIDTH_KEY.length) == OLD_WIDTH_KEY && isWidthList(param2);
      }

      // Purpose: the open tab's saved widths. Inputs: none. Outputs: the width list
      //    under "<tab>_ColW"; when the tab has none, the list a file from the first
      //    form holds under "<tab>ColW"; else "". Dependencies: hub.columnSets.
      // Author: Moragar. Last modified: 2026-12-09.
      private function savedWidths():String
      {
         var now:* = this.hsb.columnSets[this.tabId + WIDTH_KEY];
         if(now != null) { return String(now); }
         var old:* = this.hsb.columnSets[this.tabId + OLD_WIDTH_KEY];
         return old != null && isWidthList(String(old)) ? String(old) : "";
      }

      // Purpose: remove the open tab's widths in the first key form, so they do not
      //    come back after a reset and the file keeps one form. Called when the
      //    tab's widths are saved or reset; the caller saves the settings.
      // Outputs: hub.columnSets and one cleared [Columns] key. A value under that
      //    key that is not a width list is another tab's column set and is kept.
      // Dependencies: isWidthList, setSetting.
      // Author: Moragar. Last modified: 2026-12-09.
      private function dropOldWidths():void
      {
         var key:String = this.tabId + OLD_WIDTH_KEY;
         var old:* = this.hsb.columnSets[key];
         if(old == null || !isWidthList(String(old))) { return; }
         delete this.hsb.columnSets[key];
         this.hsb.setSetting("Columns",key,"");
      }

      // Purpose: a width list for the settings file. Inputs: column id to width, and
      //    the columns shown now (kept first when the list is cut to the plugin's limit
      //    of MAX_SAVED_WIDTHS entries). Outputs: the text; "" when every
      //    width is the default. Dependencies: defaultUnits.
      private function widthText(param1:Object, param2:Array):String
      {
         var ids:Array = [];
         var i:int = 0;
         while(i < param2.length)
         {
            if(param1[String(param2[i])] != null && ids.indexOf(String(param2[i])) < 0) { ids.push(String(param2[i])); }
            i++;
         }
         var rest:Array = [];
         var id:String;
         for(id in param1) { if(ids.indexOf(id) < 0) { rest.push(id); } }
         rest.sort();
         ids = ids.concat(rest);
         var out:Array = [];
         i = 0;
         while(i < ids.length && out.length < MAX_SAVED_WIDTHS)
         {
            var units:Number = Math.round(Number(param1[ids[i]]));
            if(units != defaultUnits(String(ids[i]))) { out.push(String(ids[i]) + "w" + units); }
            i++;
         }
         return out.join(",");
      }

      private static function defaultUnits(param1:String):Number
      {
         return param1 == "value" ? COL_WIDE : COL_PLAIN;
      }

      // Purpose: a column's width in layout units. Inputs: the column id. Outputs: the
      //    width being dragged, else the tab's saved width, else the default.
      // Dependencies: hub.columnSets (read once per paint into widthMap).
      private function colUnits(param1:String):Number
      {
         if(this.widthDrag != null && String(this.widthDrag.id) == param1) { return Number(this.widthDrag.units); }
         if(this.widthMap == null)
         {
            this.widthMap = parseWidths(this.savedWidths());
         }
         var saved:* = this.widthMap[param1];
         return saved != null ? Number(saved) : defaultUnits(param1);
      }

      // How much the columns shrink so the name keeps 40% of the row; 1 when they fit.
      private function colScale(param1:Number, param2:Number, param3:Array):Number
      {
         var k:HsbKit = this.kit;
         var sum:Number = 0;
         var i:int = 0;
         while(i < param3.length)
         {
            sum += k.u(this.colUnits(String(param3[i])));
            i++;
         }
         var room:Number = (param1 - param2 * 2) * 0.6 - k.u(26);
         return sum > room && sum > 0 ? room / sum : 1;
      }

      // Right edge of column param3 (-1: the end of the name area). Mockup 1 sets columns from
      // the right, leaving room for the sort arrow: Value holds credit ranges and is 110 wide,
      // the others 75, unless the player dragged a header divider (colUnits). When they would
      // leave the name under 40% of the row they shrink evenly.
      private function colX(param1:Number, param2:Number, param3:int, param4:int):Number
      {
         var cols:Array = this.columns();
         var k:HsbKit = this.kit;
         var scale:Number = this.colScale(param1,param2,cols);
         var x:Number = param1 - param2 - k.u(26);
         var i:int = cols.length - 1;
         while(i > param3 && i >= 0)
         {
            x -= k.u(this.colUnits(String(cols[i]))) * scale;
            i--;
         }
         return x;
      }

      // Purpose: start a column resize. Inputs: the pressed control and the pointer.
      // Outputs: true for a press on a header divider (the hub then sends this box the
      //    moves and the release); false for any other control, which acts as before.
      // Dependencies: paintHeader records the "colsize" strips with the column, its
      //    width and the shrink factor at the time of the paint.
      // Author: Moragar. Last modified: 2026-12-09.
      override internal function onPress(param1:Object, param2:Number, param3:Number):Boolean
      {
         // Any pointer press takes the keys off the Moved-here rows; the press then
         // acts as it always does.
         this.endKeys("press");
         if(param1 == null || String(param1.id) != "colsize" || param1.data == null) { return false; }
         var d:Object = param1.data;
         this.widthDrag = {"id":String(d.id),"from":this.localX(param2),"start":Number(d.units),"units":Number(d.units),"perUnit":Number(d.perUnit)};
         return true;
      }

      // Purpose: follow the pointer while a divider is held. The divider is the
      //    column's left edge and the columns are set from the right, so moving left
      //    widens the column. Repaints only when the width changes by a whole unit.
      //    Runs on pointer moves during the drag. No timer, nothing saved here.
      override internal function onMove(param1:Number, param2:Number):void
      {
         if(this.widthDrag == null) { return; }
         var per:Number = Number(this.widthDrag.perUnit) > 0 ? Number(this.widthDrag.perUnit) : 1;
         var units:Number = Math.round(Number(this.widthDrag.start) + (Number(this.widthDrag.from) - this.localX(param1)) / per);
         units = Math.max(COL_MIN,Math.min(COL_MAX,units));
         if(units != Number(this.widthDrag.units))
         {
            this.widthDrag.units = units;
            this.invalidate();
         }
      }

      // Purpose: end the drag and save the width. One settings write per drag that
      //    changed a width, as the column set and the sort are saved; a press without
      //    a move writes nothing.
      // Outputs: hub.columnSets and the [Columns] key "<tab>_ColW". Widths a file
      //    held in the first key form are carried over and that key is cleared.
      // Dependencies: savedWidths, dropOldWidths, setSetting, saveSettings (the
      //    plugin writes the file off the UI thread).
      override internal function onRelease(param1:Number, param2:Number):void
      {
         var drag:Object = this.widthDrag;
         if(drag == null) { return; }
         this.widthDrag = null;
         if(Number(drag.units) == Number(drag.start)) { return; }
         var key:String = this.tabId + WIDTH_KEY;
         var map:Object = parseWidths(this.savedWidths());
         map[String(drag.id)] = Number(drag.units);
         var text:String = this.widthText(map,this.columns());
         this.dropOldWidths();
         if(text.length > 0) { this.hsb.columnSets[key] = text; }
         else { delete this.hsb.columnSets[key]; }
         this.widthMap = null;
         this.hsb.setSetting("Columns",key,text);
         this.hsb.saveSettings();
         this.hsb.note("COLUMNS width " + String(drag.id) + "=" + Number(drag.units));
         this.invalidate();
      }

      private function paintHeader(param1:Number, param2:Number, param3:Number):Number
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var hh:Number = k.u(32);
         k.fill(g,param2,param3,param1 - param2 * 2,hh,6,HsbKit.HEAD,1);
         var byName:Boolean = this.sortCol == "name";
         var nt:TextField = k.text(13,byName ? k.accent : HsbKit.LABEL,byName);
         k.put(nt,"Name");
         k.fit(nt);
         this.add(nt,param2 + 14,param3 + (hh - nt.height) / 2);
         if(byName)
         {
            k.icon(g,this.sortDesc ? "sortDown" : "sortUp",nt.x + nt.textWidth + 4,k.iconY(nt,14),14,k.accent,1);
            k.fill(g,nt.x + 2,param3 + hh - 5,nt.textWidth,2,0,k.accent,1);
         }
         this.hit(param2,param3,nt.width + 30,hh,"head","name");
         var cols:Array = this.columns();
         var i:int = 0;
         while(i < cols.length)
         {
            var id:String = String(cols[i]);
            var right:Number = this.colX(param1,param2,i,cols.length);
            var left:Number = this.colX(param1,param2,i - 1,cols.length);
            var sorted:Boolean = this.sortCol == id;
            var t:TextField = k.text(13,sorted ? k.accent : HsbKit.LABEL,sorted,0,"right");
            k.put(t,this.columnLabel(id));
            // A label stays inside its column box like the values under it.
            var prevEnd:Number = i == 0 ? Math.max(left,nt.x + nt.width + (byName ? 26 : 12)) : left + (this.sortCol == String(cols[i - 1]) ? 18 : COL_GAP);
            k.fit(t,Math.max(12,right - prevEnd + 2));
            this.add(t,right + 2 - t.width,param3 + (hh - t.height) / 2);
            if(sorted)
            {
               var tw:Number = Math.min(t.width - 6,t.textWidth);
               k.icon(g,this.sortDesc ? "sortDown" : "sortUp",right + 2,k.iconY(t,14),14,k.accent,1);
               k.fill(g,right - tw,param3 + hh - 5,tw,2,0,k.accent,1);
            }
            this.hit(left,param3,right - left + (i == cols.length - 1 ? k.u(26) : 0),hh,"head",id);
            i++;
         }
         // Dividers: a thin line on each column's left edge, and over it a strip that
         // takes a drag to resize that column. Recorded after the labels, so the strip
         // wins over the sort press beside it. perUnit is the pixels one layout unit
         // takes now (the large-text factor and the shrink), so a drag tracks the pointer.
         var scale:Number = this.colScale(param1,param2,cols);
         i = 0;
         while(i < cols.length)
         {
            var cid:String = String(cols[i]);
            var edge:Number = this.colX(param1,param2,i - 1,cols.length);
            var held:Boolean = this.widthDrag != null && String(this.widthDrag.id) == cid;
            k.fill(g,edge - 0.5,param3 + 8,1,hh - 16,0,held ? k.accent : HsbKit.EDGE_HI,held ? 1 : 0.7);
            this.hit(edge - COL_GRIP,param3,COL_GRIP * 2,hh,"colsize",{"id":cid,"units":this.colUnits(cid),"perUnit":k.u(100) / 100 * scale});
            i++;
         }
         return param3 + hh + 8;
      }

      private function cellText(param1:*, param2:String):String
      {
         if(param1 == null) { return "\u2014"; }
         if(param1 is String) { return String(param1); }
         return HsbKit.num(param1,this.placesOf(param2)) + this.unitOf(param2);
      }

      private function unitOf(param1:String):String
      {
         return param1 != this.statId && this.statPct[param1] === true ? "%" : "";
      }

      // Decimal places for a column, as the part card shows them (statText): up to 2 for a part
      // stat, none for a percentage or for the game's whole numbers (value, mass, variants and
      // the tab's own stat).
      private function placesOf(param1:String):uint
      {
         if(param1 == this.statId || param1 == "value" || param1 == "mass" || param1 == "variants") { return 0; }
         return this.statPct[param1] === true ? 0 : 2;
      }

      private function rangeText(param1:Array, param2:String):String
      {
         var lo:Number = NaN;
         var hi:Number = NaN;
         var text:String = "";
         var i:int = 0;
         while(i < param1.length)
         {
            var v:* = this.cellValue(param1[i],param2);
            if(v != null)
            {
               if(v is String) { text = text.length == 0 ? String(v) : (text == String(v) ? text : "mixed"); }
               else
               {
                  var n:Number = Number(v);
                  if(isNaN(lo) || n < lo) { lo = n; }
                  if(isNaN(hi) || n > hi) { hi = n; }
               }
            }
            i++;
         }
         if(text.length > 0) { return text; }
         return isNaN(lo) ? HsbKit.range(lo,hi) : HsbKit.range(lo,hi,this.placesOf(param2)) + this.unitOf(param2);
      }

      private function paintList(param1:Number, param2:Number, param3:Number):void
      {
         // The lap is stepping through the tabs: no rows are drawn until it ends.
         if(this.lap != null) { return; }
         var k:HsbKit = this.kit;
         var g:Graphics = this.listGfx;
         var cols:Array = this.columns();
         var max:int = this.lastStart();
         if(this.scroll > max) { this.scroll = max; }
         var y:Number = param3;
         var bottom:Number = param3 + this.listH;
         var detailed:Boolean = this.hsb.density == "detailed";
         this.beginRows();
         if(this.flat.length == 0)
         {
            this.endRows();
            var none:TextField = k.text(14,HsbKit.LABEL);
            var searching:Boolean = this.findShown.length > 0 && this.findPool() > 0;
            var findMiss:Boolean = this.findText.length > 0 && (this.rows.length > 0 || searching);
            var saved:Boolean = !searching && (this.browseTab.length > 0 || this.isCustom(this.horizonCat));
            var noneText:String = !searching && this.rows.length == 0 ? "No parts in this tab" : (findMiss ? this.findMissText() : "No parts match \u00B7 CLEAR ALL shows every part");
            if(saved && !findMiss) { noneText = this.browseTab.length > 0 ? "No saved parts in " + this.browseTab : "No parts in " + this.horizonCat + " yet"; }
            k.put(none,noneText);
            k.fit(none,param1 - param2 * 2);
            this.add(none,param2 + 14,y + 12);
            // The game sent an empty tab: say why instead of looking broken. Its own
            // recipe check leaves out parts above the player's level or not sold by this
            // ship technician; parts that need a skill come through dimmed.
            if(!searching && !saved && this.rows.length == 0 && !this.upgrade)
            {
               var gate:TextField = k.text(13,HsbKit.MUTED);
               k.put(gate,"The game lists only the parts this ship technician sells at your level. With a part selected on the ship, it lists only parts that fit it; deselect it to see the rest." + (this.notOffered > 0 ? " " + this.notOffered + " saved parts from this tab are not offered here." : ""));
               gate.wordWrap = true;
               gate.multiline = true;
               gate.width = param1 - param2 * 2 - 14;
               gate.height = gate.textHeight + 6;
               this.add(gate,param2 + 14,y + 12 + none.height + 4);
               return;
            }
            if(saved && !findMiss)
            {
               var why:TextField = k.text(13,HsbKit.MUTED);
               k.put(why,this.browseNote.length > 0 ? this.browseNote : (this.browseTab.length > 0 ? "Open " + this.browseTab + " once with no module selected; after that it opens from the saved list." : "Assign parts to " + this.horizonCat + " from the Assign panel."));
               why.wordWrap = true;
               why.multiline = true;
               why.width = param1 - param2 * 2 - 14;
               why.height = why.textHeight + 6;
               this.add(why,param2 + 14,y + 12 + none.height + 4);
               return;
            }
            if(findMiss)
            {
               var how:TextField = k.text(13,HsbKit.MUTED);
               if(this.findInPills())
               {
                  k.put(how,this.findPillHint());
               }
               else if(searching && this.findEverywhere())
               {
                  k.put(how,"Searched every category: the maker list and every tab opened");
               }
               else if(searching)
               {
                  k.put(how,"Searched this category only");
               }
               else
               {
                  // The maker list has no names yet, so this pass is the open category only.
                  var lb:String = HsbKit.capWords(this.hsb.keyName("PrevCategory"));
                  var rb:String = HsbKit.capWords(this.hsb.keyName("NextCategory"));
                  k.put(how,"Find looks in this category only \u00B7 " + (lb.length > 0 ? lb : "LB") + " / " + (rb.length > 0 ? rb : "RB") + " for the others, or clear the text");
               }
               k.fit(how,param1 - param2 * 2);
               this.add(how,param2 + 14,y + 12 + none.height + 4);
            }
            return;
         }
         var x0:Number = param2;
         var wRow:Number = param1 - param2 * 2;
         var shown:int = 0;
         var i:int = this.scroll;
         while(i < this.flat.length)
         {
            var item:Object = this.flat[i];
            var rp:Number = this.rowPitch(item);
            if(shown > 0 && y + rp > bottom) { break; }
            var rowH:Number = rp - 3;
            var depth:int = int(item.depth);
            var indent:Number = depth * k.u(20);
            // Tree guides (mockup 1): one line per open level, running through its children.
            var lv:int = 0;
            while(lv < depth)
            {
               k.vline(g,x0 + 18 + lv * 24,y,rp,0x2A3238,1);
               lv++;
            }
            var cells:Array = this.paintCells(item,cols,param1,param2,y,rowH);
            // Names end before the first column's box, so a long name is cut with an ellipsis
            // instead of running into the values (it used to reach to the first value's text).
            var nameEnd:Number = (cells.length > 0 ? this.colX(param1,param2,-1,cols.length) - COL_GAP : x0 + wRow - 14);
            if(item.type == "group" || item.type == "sub")
            {
               var isGroup:Boolean = item.type == "group";
               if(isGroup) { k.fill(g,x0,y,wRow,rowH,6,item.open ? HsbKit.ROW_OPEN : HsbKit.ROW,1); }
               var chevAt:Number = x0 + 12 + indent;
               var chipText:String = isGroup ? String((item.rows as Array).length) : (item.rows as Array).length + " variants";
               if(this.measureTf == null) { this.measureTf = k.text(12,0,true); }
               var chipT:TextField = this.measureTf;
               k.put(chipT,chipText);
               var chipW:Number = Math.max(k.u(20),chipT.textWidth + k.u(12));
               var gl:TextField = isGroup ? this.rowField("group",13,HsbKit.TEXT,true,2) : this.rowField("sub",14,HsbKit.TEXT,true);
               k.put(gl,isGroup ? String(item.label).toUpperCase() : String(item.label),HsbKit.TEXT);
               k.fit(gl,Math.max(k.u(40),nameEnd - (x0 + 32 + indent) - 6 - chipW));
               gl.x = x0 + 32 + indent;
               gl.y = y + (rowH - gl.height) / 2;
               k.icon(g,item.open ? "chevD" : "chevR",chevAt,k.iconY(gl,14),14,item.open && isGroup ? k.accent : HsbKit.TEXT,1);
               this.placeChip(x0 + 32 + indent + gl.width + 4,y + (rowH - k.u(20)) / 2,chipText,isGroup && item.open);
               this.hit(x0,y,wRow,rowH,"group",item.key);
            }
            else
            {
               var row:Object = item.row;
               var sel:Boolean = this.rowSelected(row);
               // Part names under a size row line up past its chevron; under a maker they start
               // where the size rows' chevrons do.
               var nx:Number = x0 + 14 + indent + (depth >= 2 ? 6 : 0);
               // A Moved-here row picked for its menu, or the one the keys stand on, is
               // drawn like the selected part.
               var marked:Boolean = sel || (row.moved == true && ((this.movedSel.length > 0 && String(row.formId) == this.movedSel) || (this.keyRow.length > 0 && String(row.formId) == this.keyRow)));
               if(marked)
               {
                  var hx:Number = depth > 0 ? nx - 11 : x0;
                  k.fill(g,hx,y,x0 + wRow - hx,rowH,6,HsbKit.SELECT,1);
                  k.fill(g,hx + 2,y + 8,3,rowH - 16,0,k.accent,1);
               }
               var color:uint = Boolean(row.disabled) ? HsbKit.DIM : HsbKit.TEXT;
               var nl:TextField = this.rowField(marked ? "nameSel" : "name",14,color,marked);
               k.put(nl,String(item.short),color);
               k.fit(nl,Math.max(k.u(40),nameEnd - nx));
               var ny:Number = detailed ? y + 4 : y + (rowH - nl.height) / 2;
               nl.x = nx;
               nl.y = ny;
               if(detailed)
               {
                  var sub:TextField = this.rowField("line",12,HsbKit.MUTED);
                  var line:Array = [String(row.maker)];
                  if(String(row.size).length > 0) { line.push(String(row.size)); }
                  if(sel && this.variantLine().length > 0) { line.push(this.variantLine()); }
                  else if(int(row.variants) > 1) { line.push(int(row.variants) + " variants"); }
                  k.put(sub,line.join(" \u00B7 "),HsbKit.MUTED);
                  k.fit(sub,Math.max(k.u(40),nameEnd - nx));
                  sub.x = nx;
                  sub.y = ny + nl.height - 2;
               }
               this.hit(x0,y,wRow,rowH,"leaf",String(row.id));
            }
            y += rp;
            shown++;
            i++;
         }
         this.endRows();
         this.scrollBar(param1,param2,param3,shown);
      }

      // The column cells of one tree row, right-aligned to the header labels: ranges on maker
      // and size rows, values on part rows (bold when selected or in the sorted column).
      private function paintCells(param1:Object, param2:Array, param3:Number, param4:Number, param5:Number, param6:Number):Array
      {
         var k:HsbKit = this.kit;
         var out:Array = [];
         var leaf:Boolean = param1.type == "leaf";
         var sel:Boolean = leaf && this.rowSelected(param1.row);
         var color:uint = leaf && Boolean(param1.row.disabled) ? HsbKit.DIM : HsbKit.TEXT;
         var c:int = 0;
         while(c < param2.length)
         {
            var id:String = String(param2[c]);
            var tf:TextField;
            if(leaf)
            {
               var v:* = this.cellValue(param1.row,id);
               var ink:uint = v == null ? HsbKit.DIM : color;
               var strong:Boolean = sel || id == this.sortCol;
               tf = this.rowField(strong ? "cellStrong" : "cell",14,ink,strong,0,"right");
               k.put(tf,this.cellText(v,id),ink);
            }
            else
            {
               tf = this.rowField("range",13,0xB8BEC2,false,0,"right");
               k.put(tf,this.rangeText(param1.rows as Array,id),0xB8BEC2);
            }
            // Each value stays inside its own column box: cut with an ellipsis to the box, then
            // set against the box's right edge by its fitted width.
            var boxR:Number = this.colX(param3,param4,c,param2.length);
            var boxL:Number = this.colX(param3,param4,c - 1,param2.length) + (c == 0 ? 0 : COL_GAP);
            k.fit(tf,Math.max(12,boxR - boxL + 2));
            tf.x = boxR + 2 - tf.width;
            tf.y = param5 + (param6 - tf.height) / 2;
            out.push(tf);
            c++;
         }
         return out;
      }

      private function scrollBar(param1:Number, param2:Number, param3:Number, param4:int):void
      {
         if(this.flat.length <= param4) { return; }
         var k:HsbKit = this.kit;
         var trackH:Number = this.listH;
         var x:Number = param1 - 8;
         k.fill(this.listGfx,x,param3,3,trackH,1.5,0x1D2328,1);
         var thumb:Number = Math.max(24,trackH * param4 / this.flat.length);
         var at:Number = (trackH - thumb) * this.scroll / Math.max(1,this.flat.length - param4);
         k.fill(this.listGfx,x,param3 + at,3,thumb,1.5,0x59626A,1);
      }

      // Mockup 4 (grid) and mockup 13 (read-only) use two-line rows: name, then maker and the
      // headline stat; value on the right.
      private function paintSimpleList(param1:Number, param2:Number, param3:Number):void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var y:Number = param3;
         var hn:TextField = k.text(12,HsbKit.MUTED,false,1.5);
         k.put(hn,"NAME");
         k.fit(hn);
         this.add(hn,param2 + 10,y);
         var hv:TextField = k.text(12,HsbKit.MUTED,false,1.5,"right");
         k.put(hv,"VALUE");
         hv.width = 100;
         this.add(hv,param1 - param2 - 110,y);
         y += hn.height + 8;
         this.listTop = y;
         this.listH = Math.max(40,this.listH - hn.height - 8);
         var per:int = this.perPage();
         var max:int = Math.max(0,this.shownRows.length - per);
         if(this.scroll > max) { this.scroll = max; }
         var rowH:Number = this.pitch - 4;
         var i:int = this.scroll;
         while(i < this.shownRows.length && i < this.scroll + per)
         {
            var row:Object = this.shownRows[i];
            var sel:Boolean = this.rowSelected(row);
            if(sel)
            {
               k.fill(g,param2,y,param1 - param2 * 2,rowH,6,HsbKit.SELECT,1);
               k.fill(g,param2,y + 8,3,rowH - 16,0,k.accent,1);
            }
            var nl:TextField = k.text(14,Boolean(row.disabled) ? HsbKit.DIM : HsbKit.TEXT,sel);
            k.put(nl,String(row.name));
            k.fit(nl,param1 - param2 * 2 - 140);
            this.add(nl,param2 + 14,y + 5);
            var sub:TextField = k.text(12,HsbKit.MUTED);
            var bits:Array = [String(row.maker)];
            if(!isNaN(Number(row.stat1)) && this.statName.length > 0) { bits.push(this.statName.toLowerCase() + " " + HsbKit.num(row.stat1)); }
            else if(int(row.variants) > 1) { bits.push(int(row.variants) + " variants"); }
            k.put(sub,bits.join(" \u00B7 "));
            k.fit(sub,param1 - param2 * 2 - 140);
            this.add(sub,param2 + 14,y + 5 + nl.height - 2);
            var vt:TextField = k.text(14,row.value == null ? HsbKit.DIM : HsbKit.TEXT,true,0,"right");
            k.put(vt,row.value == null ? "\u2014" : HsbKit.num(row.value));
            vt.width = 100;
            this.add(vt,param1 - param2 - 110,y + (rowH - vt.height) / 2);
            if(!this.readOnly) { this.hit(param2,y,param1 - param2 * 2,rowH,"leaf",String(row.id)); }
            y += this.pitch;
            i++;
         }
      }

      // Purpose: the tiles of the ALL CATEGORIES overlay, rebuilt only when a category
      //    input changed (a part list, the lap, the saved lists, a custom category,
      //    an assignment) or the open tab or Horizon category did. Otherwise the
      //    last list is returned, so a paint or a key does not rebuild it. Custom
      //    categories have no count cap; the grid scrolls.
      // Inputs: none. Outputs: tiles. Dependencies: buildGridTiles.
      // Author: Moragar. Last modified: 2026-12-08.
      internal function gridTiles():Array
      {
         var key:String = this.tileGen + "\t" + this.tabName + "\t" + this.horizonCat + "\t" + this.browseTab + "\t" + this.catIndex;
         if(this.tileCache != null && this.tileKey == key) { return this.tileCache; }
         this.tileCache = this.buildGridTiles();
         this.tileKey = key;
         return this.tileCache;
      }

      // Purpose: the ALL CATEGORIES tiles in display order: alphabetical by the label
      //    the tile shows, ignoring case, ties kept in the original order (a stable
      //    sort). Each tile keeps its own id and game index, so a press still opens
      //    the category it names. gridTiles itself keeps the game's order, which the
      //    category step (viewStep) follows.
      // Inputs: none. Outputs: a sorted copy of gridTiles. Cached per tile list.
      // Dependencies: gridTiles. Called when the overlay paints or takes a key.
      // Author: Moragar. Last modified: 2026-12-19.
      internal function gridTilesSorted():Array
      {
         var tiles:Array = this.gridTiles();
         var key:String = this.tileKey;
         if(this.gridSortCache != null && this.gridSortKey == key) { return this.gridSortCache; }
         var deco:Array = [];
         var i:int = 0;
         while(i < tiles.length)
         {
            var t:Object = tiles[i];
            deco.push({"t":t,"k":String(t.label != null ? t.label : t.name).toLowerCase(),"i":i});
            i++;
         }
         deco.sort(HsbBrowser.compareTiles);
         var out:Array = [];
         i = 0;
         while(i < deco.length) { out.push(deco[i].t); i++; }
         this.gridSortCache = out;
         this.gridSortKey = key;
         return out;
      }

      private static function compareTiles(param1:Object, param2:Object):Number
      {
         var a:String = String(param1.k);
         var b:String = String(param2.k);
         if(a < b) { return -1; }
         if(a > b) { return 1; }
         return int(param1.i) - int(param2.i);
      }

      // ---- ALL CATEGORIES pins -------------------------------------------------------------

      internal static const PIN_SLOTS:int = 4;
      private static const PIN_LABEL_H:Number = 20;

      // Ten interface languages for the ALL CATEGORIES pinned bar. American English is the source.
      internal static const PIN_WORDS:Object = {
         "en":{"pinned":"PINNED","empty":"Empty","full":"4 of 4 pinned","hint":"Pin icon pins a category"},
         "de":{"pinned":"ANGEHEFTET","empty":"Leer","full":"4 von 4 angeheftet","hint":"Stecknadel heftet eine Kategorie an"},
         "fr":{"pinned":"\u00c9PINGL\u00c9S","empty":"Vide","full":"4 sur 4 \u00e9pingl\u00e9es","hint":"L'\u00e9pingle fixe une cat\u00e9gorie"},
         "it":{"pinned":"FISSATE","empty":"Vuoto","full":"4 di 4 fissate","hint":"La puntina fissa una categoria"},
         "es":{"pinned":"FIJADAS","empty":"Vac\u00edo","full":"4 de 4 fijadas","hint":"El pin fija una categor\u00eda"},
         "es-mx":{"pinned":"FIJADAS","empty":"Vac\u00edo","full":"4 de 4 fijadas","hint":"El pin fija una categor\u00eda"},
         "ja":{"pinned":"\u30d4\u30f3\u7559\u3081","empty":"\u7a7a\u304d","full":"4/4 \u30d4\u30f3\u7559\u3081","hint":"\u30d4\u30f3\u3067\u30ab\u30c6\u30b4\u30ea\u3092\u56fa\u5b9a"},
         "pl":{"pinned":"PRZYPI\u0118TE","empty":"Puste","full":"Przypi\u0119te 4 z 4","hint":"Pinezka przypina kategori\u0119"},
         "pt-br":{"pinned":"FIXADAS","empty":"Vazio","full":"4 de 4 fixadas","hint":"O alfinete fixa uma categoria"},
         "zh-cn":{"pinned":"\u5df2\u56fa\u5b9a","empty":"\u7a7a","full":"\u5df2\u56fa\u5b9a 4/4","hint":"\u70b9\u51fb\u56fe\u9489\u56fa\u5b9a\u7c7b\u522b"}
      };

      internal static function pinPhrase(param1:String, param2:String):String
      {
         var code:String = HsbSettings.mapLang(param1);
         var table:Object = PIN_WORDS[code];
         if(table == null) { table = PIN_WORDS["en"]; }
         var text:String = table[param2] != null ? String(table[param2]) : "";
         if(text.length == 0 && PIN_WORDS["en"][param2] != null) { text = String(PIN_WORDS["en"][param2]); }
         return text;
      }

      // The player's game language, read once. English when it cannot be read.
      private function pinWord(param1:String):String
      {
         if(this.gridLang.length == 0)
         {
            var raw:String = "";
            try { raw = String(Capabilities.language); }
            catch(err:Error) { raw = ""; }
            this.gridLang = sortLang(raw);
         }
         return pinPhrase(this.gridLang,param1);
      }

      // Purpose: a category name as stored in the user ini. "%", ";" and outer spaces
      //    are percent-encoded, so the ini reader never cuts the name at a comment.
      internal static function encodePin(param1:String):String
      {
         var s:String = param1 == null ? "" : String(param1);
         var out:String = "";
         var i:int = 0;
         while(i < s.length)
         {
            var c:String = s.charAt(i);
            var edge:Boolean = c == " " && (i == 0 || i == s.length - 1);
            if(c == "%") { out += "%25"; }
            else if(c == ";") { out += "%3B"; }
            else if(edge) { out += "%20"; }
            else { out += c; }
            i++;
         }
         return out;
      }

      internal static function decodePin(param1:String):String
      {
         var s:String = param1 == null ? "" : String(param1);
         var out:String = "";
         var i:int = 0;
         while(i < s.length)
         {
            if(s.charAt(i) == "%" && i + 2 < s.length)
            {
               var hex:String = s.substr(i + 1,2).toUpperCase();
               if(hex == "25") { out += "%"; i += 3; continue; }
               if(hex == "3B") { out += ";"; i += 3; continue; }
               if(hex == "20") { out += " "; i += 3; continue; }
            }
            out += s.charAt(i);
            i++;
         }
         return out;
      }

      // True when the list holds the name, ignoring case.
      internal static function pinListed(param1:Array, param2:String):Boolean
      {
         return pinIndexOf(param1,param2) >= 0;
      }

      private static function pinIndexOf(param1:Array, param2:String):int
      {
         if(param1 == null || param2 == null) { return -1; }
         var want:String = String(param2).toLowerCase();
         var i:int = 0;
         while(i < param1.length)
         {
            if(String(param1[i]).toLowerCase() == want) { return i; }
            i++;
         }
         return -1;
      }

      private function savedPins():Array
      {
         if(this.hsb == null || this.hsb.catPins == null) { return []; }
         return this.hsb.catPins;
      }

      // Purpose: the pinned categories that are tiles now, in pin order, at most 4.
      //    A saved pin whose category is not offered now is left out of the bar and
      //    kept in the saved list. Outputs: [{pin, tile}]. Cached per tile list and pins.
      // Dependencies: gridTiles, savedPins. Called when the overlay paints.
      // Author: Moragar. Last modified: 2026-12-19.
      private function pinnedShown():Array
      {
         var tiles:Array = this.gridTiles();
         var pins:Array = this.savedPins();
         var key:String = this.tileKey + "\t" + pins.join("\u0001");
         if(this.pinShowCache != null && this.pinShowKey == key) { return this.pinShowCache; }
         var out:Array = [];
         var p:int = 0;
         while(p < pins.length && out.length < PIN_SLOTS)
         {
            var i:int = 0;
            while(i < tiles.length)
            {
               if(String(tiles[i].name).toLowerCase() == String(pins[p]).toLowerCase())
               {
                  out.push({"pin":String(pins[p]),"tile":tiles[i]});
                  break;
               }
               i++;
            }
            p++;
         }
         this.pinShowCache = out;
         this.pinShowKey = key;
         return out;
      }

      // Purpose: pin or unpin one category by name, then save the pins.
      //    Unpinning removes the saved name. Pinning a name not saved yet adds it at
      //    the end, unless 4 shown pins already fill the bar: then nothing changes.
      //    Saved pins whose category is not offered now are kept.
      // Inputs: the category name. Outputs: pins changed and saved, or not.
      // Dependencies: savedPins, pinnedShown, savePins. On a press only.
      // Author: Moragar. Last modified: 2026-12-19.
      internal function toggleCatPin(param1:String):Boolean
      {
         var name:String = param1 == null ? "" : String(param1);
         if(name.length == 0 || this.hsb == null) { return false; }
         var pins:Array = this.savedPins().concat();
         var at:int = pinIndexOf(pins,name);
         if(at >= 0) { pins.splice(at,1); }
         else
         {
            if(this.pinnedShown().length >= PIN_SLOTS) { return false; }
            if(pins.length < PIN_SLOTS) { pins.push(name); }
            else
            {
               // Four saved pins, fewer shown: a saved pin whose category is not
               // offered now gives up its slot, and only then.
               var gone:int = this.firstMissingPin(pins);
               if(gone < 0) { return false; }
               pins[gone] = name;
            }
         }
         this.hsb.catPins = pins;
         this.pinShowCache = null;
         this.savePins();
         this.invalidate();
         return true;
      }

      // The first saved pin whose category is not a tile now, or -1.
      private function firstMissingPin(param1:Array):int
      {
         var tiles:Array = this.gridTiles();
         var p:int = 0;
         while(p < param1.length)
         {
            var found:Boolean = false;
            var i:int = 0;
            while(i < tiles.length)
            {
               if(String(tiles[i].name).toLowerCase() == String(param1[p]).toLowerCase()) { found = true; break; }
               i++;
            }
            if(!found) { return p; }
            p++;
         }
         return -1;
      }

      // Purpose: write the saved pins as [Categories] Pin1..Pin4 in the user ini.
      //    Slots past the last pin are written empty, which removes them. Runs only
      //    after a pin or unpin, on the plugin's job thread later; never per frame.
      private function savePins():void
      {
         var pins:Array = this.savedPins();
         var slot:int = 0;
         while(slot < PIN_SLOTS)
         {
            this.hsb.setSetting("Categories","Pin" + (slot + 1),slot < pins.length ? encodePin(String(pins[slot])) : "");
            slot++;
         }
         this.hsb.saveSettings();
      }

      // Purpose: build the category tiles.
      // Inputs: the ring table, the saved lists, customNames.
      // Outputs: [{id, name, label, index, count, locked, active, custom?}] in this order:
      //    - one tile per tab of the game's ring, in index order, with the game's own
      //      name. Its id is "idx:" plus the reported index, which is what a press
      //      sends, so two tabs with one name stay two tiles;
      //    - tabs the game listed earlier that are not on this ring (index -1). They
      //      open their saved list. Left out while a lap is still reading the ring;
      //    - the player's own categories, with their saved part counts.
      // Dependencies: countCategory, tileLabel. Called through gridTiles (cached).
      // Author: Moragar. Last modified: 2026-12-08.
      private function buildGridTiles():Array
      {
         var custom:Boolean = this.isCustom(this.horizonCat);
         var live:Boolean = !custom && this.browseTab.length == 0;
         var out:Array = [];
         var seen:Object = {};
         var i:int = 0;
         while(i < this.ringList.length)
         {
            var e:Object = this.ringList[i];
            var name:String = String(e.name);
            seen[name] = true;
            out.push({"id":"idx:" + int(e.index),"name":name,"label":tileLabel(name),"index":int(e.index),"count":int(e.count),"locked":int(e.locked),"active":live && int(e.index) == this.catIndex});
            i++;
         }
         i = 0;
         while(this.lap == null && i < this.partCacheTabs.length)
         {
            var saved:String = String(this.partCacheTabs[i]);
            if(saved.length > 0 && seen[saved] == null && !this.isCustom(saved))
            {
               seen[saved] = true;
               out.push({"id":"tab:" + saved,"name":saved,"label":tileLabel(saved),"index":-1,"count":(this.partCache[saved].rows as Array).length,"locked":-1,"active":!custom && this.browseTab == saved});
            }
            i++;
         }
         var c:int = 0;
         while(c < this.customNames.length)
         {
            var own:String = String(this.customNames[c]);
            if(seen[own] == null && own.length > 0)
            {
               seen[own] = true;
               out.push({"id":own,"name":own,"label":own,"index":-1,"count":this.countCategory(own),"locked":-1,"active":own == this.horizonCat,"custom":true});
            }
            c++;
         }
         return out;
      }

      // Purpose: the text a tile shows for a game tab. The game's names are shown as
      //    sent; its one all-capitals label, "CARGO", reads "Cargo" beside the others.
      // Inputs: the tab name. Outputs: the label. The name itself is never changed.
      // Author: Moragar. Last modified: 2026-12-08.
      internal static function tileLabel(param1:String):String
      {
         return param1 == "CARGO" ? "Cargo" : param1;
      }

      // Purpose: how many parts are in one Horizon category: every saved part moved
      //    there, else (nothing saved yet) the open tab's rows.
      // Inputs: the category name. Outputs: a count. Dependencies: savedCount, rows.
      // Author: Moragar. Last modified: 2026-12-07.
      private function countCategory(param1:String):int
      {
         if(this.partCacheN > 0) { return this.savedCount(param1); }
         var n:int = 0;
         var i:int = 0;
         while(i < this.rows.length)
         {
            if(String(this.rows[i].category) == param1) { n++; }
            i++;
         }
         return n;
      }

      private function isCustom(param1:String):Boolean
      {
         var i:int = 0;
         while(i < this.customNames.length)
         {
            if(String(this.customNames[i]) == param1) { return true; }
            i++;
         }
         return false;
      }

      // Purpose: the player's own category names, for the assign menu label.
      // Inputs: none. Outputs: every name, no cap. Dependencies: customNames.
      // Author: Moragar. Last modified: 2026-12-06.
      // Purpose: the player's own makers. Inputs: none. Outputs: a copy of the
      //    list, read once from the plugin ("makerlist"). An empty reply means
      //    the maker files are not read yet, so the next call asks again.
      // Dependencies: callDll. No file is opened here.
      // Author: Moragar. Last modified: 2026-12-07.
      // Purpose: whether the plugin has read its maker files this visit. Inputs: none.
      // Outputs: true once the player's maker list came back (customMakerNames asks the
      //    plugin until it does; no file is opened here). Not per frame.
      // Author: Moragar. Last modified: 2026-12-07.
      private function makersRead():Boolean
      {
         if(this.userMakers == null) { this.customMakerNames(); }
         return this.userMakers != null;
      }

      internal function customMakerNames():Array
      {
         if(this.userMakers == null)
         {
            var back:String = this.hsb.callDll("makerlist","");
            if(back == null || back.length == 0) { return []; }
            var got:Array = [];
            if(back != "-")
            {
               var lines:Array = back.split("\n");
               var i:int = 0;
               while(i < lines.length)
               {
                  var line:String = this.cleanMakerName(String(lines[i]));
                  if(line.length > 0) { got.push(line); }
                  i++;
               }
            }
            this.userMakers = got;
         }
         return this.userMakers.concat();
      }

      // Purpose: a typed maker name as stored. Inputs: raw text. Outputs: no
      //    tabs or controls, no outer spaces, at most kMakerLabelCap characters,
      //    the same cap the plugin applies to UTF-8 text. Non-ASCII is kept
      //    when the face can draw it; the name dialog itself still types
      //    printable ASCII, like New Category.
      // Author: Moragar. Last modified: 2026-12-07.
      private function cleanMakerName(param1:String):String
      {
         var out:String = "";
         var i:int = 0;
         while(param1 != null && i < param1.length && out.length < HorizonShipBuilder.MAKER_NAME_CAP)
         {
            if(param1.charCodeAt(i) >= 32 && param1.charCodeAt(i) != 127) { out += param1.charAt(i); }
            i++;
         }
         while(out.length > 0 && out.charAt(0) == " ") { out = out.substr(1); }
         while(out.length > 0 && out.charAt(out.length - 1) == " ") { out = out.substr(0,out.length - 1); }
         return out;
      }

      // Purpose: true when a maker name is already on either list (any case).
      // Inputs: the name and one name to ignore (a rename's old name).
      // Dependencies: HsbAssign.MAKERS, userMakers.
      // Author: Moragar. Last modified: 2026-12-07.
      private function makerTaken(param1:String, param2:String):Boolean
      {
         var low:String = param1.toLowerCase();
         if(low == "unsorted") { return true; }
         var all:Array = HsbAssign.MAKERS.concat(this.userMakers != null ? this.userMakers : []);
         var i:int = 0;
         while(i < all.length)
         {
            var have:String = String(all[i]);
            if(have != param2 && have.toLowerCase() == low) { return true; }
            i++;
         }
         return false;
      }

      // Purpose: add one of the player's makers. Inputs: the typed name.
      // Outputs: the stored name, or "" (empty, taken, or not saved). No count
      //    cap. Dependencies: saveMakers. The file write is on the job tick.
      // Author: Moragar. Last modified: 2026-12-07.
      internal function addMaker(param1:String):String
      {
         this.customMakerNames();
         if(this.userMakers == null) { return ""; }
         var name:String = this.cleanMakerName(param1);
         if(name.length == 0 || this.makerTaken(name,"")) { return ""; }
         this.userMakers.push(name);
         if(!this.saveMakers("","")) { this.userMakers.pop(); return ""; }
         this.makerGen++;
         return name;
      }

      // Purpose: rename one of the player's makers. Inputs: old and typed name.
      // Outputs: the stored name, or "". Every part saved with the old maker
      //    moves to the new one, here and in the plugin's user table.
      // Dependencies: saveMakers, assignMakers.
      // Author: Moragar. Last modified: 2026-12-07.
      internal function renameMaker(param1:String, param2:String):String
      {
         this.customMakerNames();
         if(this.userMakers == null) { return ""; }
         var at:int = this.userMakers.indexOf(param1);
         var name:String = this.cleanMakerName(param2);
         if(at < 0 || name.length == 0 || this.makerTaken(name,param1)) { return ""; }
         if(name == param1) { return name; }
         this.userMakers[at] = name;
         if(!this.saveMakers(param1,name)) { this.userMakers[at] = param1; return ""; }
         if(this.makerByForm != null)
         {
            for(var id:String in this.makerByForm)
            {
               if(String(this.makerByForm[id]) == param1) { this.makerByForm[id] = name; }
            }
         }
         this.assignMakers();
         this.rebuild();
         this.makerGen++;
         this.invalidate();
         return name;
      }

      // Purpose: take one of the player's makers off the list. Inputs: the name.
      // Outputs: true when the shorter list was stored. This removes the entry
      //    from the data only; parts keep the maker text they were saved with.
      // Dependencies: saveMakers.
      // Author: Moragar. Last modified: 2026-12-07.
      internal function deleteMaker(param1:String):Boolean
      {
         this.customMakerNames();
         if(this.userMakers == null) { return false; }
         var at:int = this.userMakers.indexOf(param1);
         if(at < 0) { return false; }
         var kept:Array = this.userMakers.concat();
         kept.splice(at,1);
         var was:Array = this.userMakers;
         this.userMakers = kept;
         if(!this.saveMakers("","")) { this.userMakers = was; return false; }
         this.makerGen++;
         this.invalidate();
         return true;
      }

      // Purpose: send the whole maker list, and a rename, to the plugin.
      // Inputs: the old and new name of a rename, or two empty strings.
      // Outputs: true on "ok". The plugin keeps it in memory and writes
      //    makers_user.json on the job tick. Dependencies: callDll "makersave".
      // Author: Moragar. Last modified: 2026-12-07.
      private function saveMakers(param1:String, param2:String):Boolean
      {
         var lines:String = param1.length > 0 ? "R\t" + param1 + "\t" + param2 + "\n" : "";
         var i:int = 0;
         while(i < this.userMakers.length)
         {
            lines += "M\t" + String(this.userMakers[i]) + "\n";
            i++;
         }
         var back:String = this.hsb.callDll("makersave",lines);
         var ok:Boolean = back != null && back.indexOf("ok") == 0;
         this.hsb.note("MAKERS save " + (ok ? "ok" : "failed") + " n=" + this.userMakers.length);
         return ok;
      }

      internal function customCategoryNames():Array
      {
         var out:Array = [];
         var i:int = 0;
         while(i < this.customNames.length) { out.push(String(this.customNames[i])); i++; }
         return out;
      }

      // Purpose: game tabs plus the player's categories, for Assign and Settings.
      // Inputs: none. Outputs: names: the ring's tabs, then tabs with a saved list,
      //    then every custom category, each once. Dependencies: ringList,
      //    partCacheTabs, customNames. Author: Moragar. Last modified: 2026-12-08.
      internal function categoryChoices():Array
      {
         var out:Array = [];
         var i:int = 0;
         while(i < this.ringList.length)
         {
            var name:String = String(this.ringList[i].name);
            if(name.length > 0 && out.indexOf(name) < 0) { out.push(name); }
            i++;
         }
         i = 0;
         while(i < this.partCacheTabs.length)
         {
            var saved:String = String(this.partCacheTabs[i]);
            if(saved.length > 0 && out.indexOf(saved) < 0) { out.push(saved); }
            i++;
         }
         i = 0;
         while(i < this.customNames.length)
         {
            var custom:String = String(this.customNames[i]);
            if(custom.length > 0 && out.indexOf(custom) < 0) { out.push(custom); }
            i++;
         }
         return out;
      }

      // Purpose: ask for a custom category in a centered dialog.
      // Inputs: none. Outputs: the dialog. Enter stores the name. Esc closes it.
      // Dependencies: HsbDialog.askName, addCustom. The name is not typed into the grid header.
      // Author: Moragar. Last modified: 2026-12-06.
      internal function promptCategory():void
      {
         var self:HsbBrowser = this;
         HsbDialog.askName(this.kit,this.hsb,"New category",function(param1:String):void
         {
            self.addCustom(param1);
         });
      }

      // Purpose: add a custom category to the user file.
      // Inputs: the name the player typed. Outputs: true when it was stored.
      //    The shipped maker list is not written. Dependencies: saveCategories.
      // Author: Moragar. Last modified: 2026-12-06.
      internal function addCustom(param1:String):Boolean
      {
         var name:String = this.cleanCatName(param1);
         // No count cap. The grid scrolls, and the file write is on the job tick.
         if(name.length == 0 || this.isCustom(name)) { return false; }
         this.customNames.push(name);
         this.tileGen++;
         this.saveCategories();
         this.invalidate();
         return true;
      }

      internal function customLabel():String
      {
         if(this.customNames.length == 0) { return "None yet"; }
         var out:String = "";
         var i:int = 0;
         while(i < this.customNames.length && out.length < 80)
         {
            if(out.length > 0) { out += ", "; }
            out += String(this.customNames[i]);
            i++;
         }
         return out;
      }

      internal function renameCustom(param1:String, param2:String):Boolean
      {
         var next:String = this.cleanCatName(param2);
         if(next.length == 0 || !this.isCustom(param1) || (next != param1 && this.isCustom(next))) { return false; }
         var i:int = 0;
         while(i < this.customNames.length)
         {
            if(String(this.customNames[i]) == param1) { this.customNames[i] = next; }
            i++;
         }
         if(this.horizonCat == param1) { this.horizonCat = next; }
         this.tileGen++;
         this.saveCategories();
         this.invalidate();
         return true;
      }

      internal function deleteCustom(param1:String):void
      {
         var kept:Array = [];
         var i:int = 0;
         while(i < this.customNames.length)
         {
            if(String(this.customNames[i]) != param1) { kept.push(this.customNames[i]); }
            i++;
         }
         this.customNames = kept;
         if(this.horizonCat == param1) { this.horizonCat = ""; }
         this.tileGen++;
         this.saveCategories();
         this.rebuild();
         this.invalidate();
      }

      // Purpose: take the parts-list labels off the card before a wipe.
      // Inputs: none. Outputs: the holder is parented nowhere, so forget keeps
      //    its fields. Dependencies: wipe. Called once per paint.
      // Author: Moragar. Last modified: 2026-12-07.
      private function parkRows():void
      {
         if(this.rowHold != null && this.rowHold.parent != null) { this.rowHold.parent.removeChild(this.rowHold); }
      }

      // Purpose: start a list paint. Inputs: none. Outputs: every pooled label
      //    free again and the holder on the card. Dependencies: rowField.
      // Author: Moragar. Last modified: 2026-12-07.
      private function beginRows():void
      {
         if(this.rowHold == null)
         {
            this.rowHold = new Sprite();
            this.rowHold.mouseEnabled = false;
            this.rowHold.mouseChildren = false;
         }
         this.rowUsed = {};
         this.chipUsed = 0;
         this.addChild(this.rowHold);
      }

      // Purpose: end a list paint. Inputs: none. Outputs: labels the visible
      //    rows did not use are hidden, not thrown away. Dependencies: rowPool.
      // Author: Moragar. Last modified: 2026-12-07.
      private function endRows():void
      {
         for(var role:String in this.rowPool)
         {
            var pool:Array = this.rowPool[role] as Array;
            var i:int = int(this.rowUsed[role]);
            while(pool != null && i < pool.length)
            {
               (pool[i] as TextField).visible = false;
               i++;
            }
         }
         var c:int = this.chipUsed;
         while(this.chipPool != null && c < this.chipPool.length)
         {
            (this.chipPool[c] as TextField).visible = false;
            c++;
         }
      }

      // Purpose: one pooled count chip beside a group name.
      // Inputs: position, text, and whether the group is open.
      // Outputs: the chip width. The field is reused; a new TextField is made
      //    only when the visible rows need one more chip than before.
      // Dependencies: rowHold, listGfx. Called from paintList, not per frame.
      private function placeChip(param1:Number, param2:Number, param3:String, param4:Boolean):Number
      {
         var k:HsbKit = this.kit;
         if(this.chipPool == null) { this.chipPool = []; }
         var tf:TextField;
         if(this.chipUsed < this.chipPool.length)
         {
            tf = this.chipPool[this.chipUsed] as TextField;
            k.reuse(tf);
         }
         else
         {
            tf = k.text(12,param4 ? k.accent : HsbKit.LABEL,true);
            this.chipPool.push(tf);
            this.rowHold.addChild(tf);
         }
         this.chipUsed++;
         tf.visible = true;
         k.put(tf,param3,param4 ? k.accent : HsbKit.LABEL);
         k.fit(tf);
         var h:Number = k.u(20);
         var w:Number = Math.max(h,tf.textWidth + k.u(12));
         k.fill(this.listGfx,param1,param2,w,h,5,param4 ? HsbKit.mix(k.accent,HsbKit.FILL,0.22) : 0x262D33,1);
         tf.x = param1 + (w - tf.width) / 2;
         tf.y = param2 + (h - tf.height) / 2;
         return w;
      }

      // Purpose: the next free list label of one role. Inputs: role key, size,
      //    color, bold, spacing, alignment (fixed per role). Outputs: a visible
      //    field on rowHold. A field is made only the first time a role needs
      //    one more than before; later paints only set its text and color.
      // Dependencies: HsbKit.text, HsbKit.reuse. The caller places it.
      // Author: Moragar. Last modified: 2026-12-07.
      private function rowField(param1:String, param2:Number, param3:uint, param4:Boolean = false, param5:Number = 0, param6:String = "left"):TextField
      {
         var pool:Array = this.rowPool[param1] as Array;
         if(pool == null) { pool = []; this.rowPool[param1] = pool; }
         var n:int = int(this.rowUsed[param1]);
         this.rowUsed[param1] = n + 1;
         var tf:TextField;
         if(n < pool.length)
         {
            tf = pool[n] as TextField;
            this.kit.reuse(tf);
         }
         else
         {
            tf = this.kit.text(param2,param3,param4,param5,param6);
            pool.push(tf);
            this.rowHold.addChild(tf);
         }
         tf.visible = true;
         return tf;
      }

      // Purpose: take the category-grid labels off the card before a wipe.
      // Inputs: none. Outputs: the holder is parented nowhere, so forget keeps its
      //    fields. Dependencies: wipe. Called once per paint, not per frame.
      private function parkGrid():void
      {
         if(this.gridHold != null && this.gridHold.parent != null) { this.gridHold.parent.removeChild(this.gridHold); }
      }

      // Purpose: create the category-grid labels once.
      // Inputs: none. Outputs: gridHold, the header fields, and an empty tile pool.
      // Dependencies: HsbKit.text. A later paint reuses these fields.
      private function ensureGridChrome():void
      {
         if(this.gridHold != null) { return; }
         var k:HsbKit = this.kit;
         this.gridHold = new Sprite();
         this.gridHold.mouseEnabled = false;
         this.gridHold.mouseChildren = false;
         this.gridTitle = k.text(14,HsbKit.TEXT,true,1.5);
         this.gridCount = k.text(13,HsbKit.MUTED);
         this.gridHint = k.text(13,HsbKit.MUTED);
         this.gridUnsorted = k.text(13,HsbKit.MUTED);
         this.gridHold.addChild(this.gridTitle);
         this.gridHold.addChild(this.gridCount);
         this.gridHold.addChild(this.gridHint);
         this.gridHold.addChild(this.gridUnsorted);
         this.gridPool = [];
      }

      // Purpose: the text fields for one visible category tile.
      // Inputs: the slot in the visible window. Outputs: {label, lock}, or null
      //    past the cap. A slot is created the first time that position is drawn.
      // Dependencies: ensureGridChrome. The cap is more tiles than the card can show.
      private function gridSlot(param1:int):Object
      {
         this.ensureGridChrome();
         while(this.gridPool.length <= param1 && this.gridPool.length < 96)
         {
            var label:TextField = this.kit.text(13,HsbKit.LABEL,false,0.5);
            var lock:TextField = this.kit.text(13,HsbKit.LABEL,true);
            this.gridHold.addChild(label);
            this.gridHold.addChild(lock);
            this.gridPool.push({"label":label,"lock":lock});
         }
         if(param1 < 0 || param1 >= this.gridPool.length) { return null; }
         return this.gridPool[param1];
      }

      // Purpose: the PINNED bar at the top of ALL CATEGORIES: a caption row, then 4
      //    slots. A filled slot shows its category; a press on its body opens that
      //    category (its own tile id and game index), and the x in its top right
      //    corner unpins it. An empty slot says so. When all 4 are filled the caption
      //    says "4 of 4 pinned", and the tiles' pin icons are dimmed.
      // Inputs: width, pad, top, and the tile size of the grid below.
      // Outputs: the y under the bar. Dependencies: pinnedShown, pinWord.
      //    Drawn only when the overlay paints.
      // Author: Moragar. Last modified: 2026-12-19.
      private function paintPinnedBar(param1:Number, param2:Number, param3:Number, param4:Number, param5:Number):Number
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         this.ensureGridChrome();
         if(this.pinFields == null)
         {
            this.pinFields = [];
            var f:int = 0;
            while(f < PIN_SLOTS + 2)
            {
               var nf:TextField = k.text(13,HsbKit.LABEL,false,0.5);
               this.gridHold.addChild(nf);
               this.pinFields.push(nf);
               f++;
            }
         }
         var shown:Array = this.pinnedShown();
         var y:Number = param3;
         var labelH:Number = k.u(PIN_LABEL_H);
         var cap:TextField = this.pinFields[0] as TextField;
         k.put(cap,this.pinWord("pinned"),HsbKit.MUTED);
         k.fit(cap);
         cap.x = param2;
         cap.y = y + (labelH - cap.height) / 2;
         var note:TextField = this.pinFields[1] as TextField;
         k.put(note,shown.length >= PIN_SLOTS ? this.pinWord("full") : this.pinWord("hint"),shown.length >= PIN_SLOTS ? k.accent : HsbKit.MUTED);
         k.fit(note,param1 - param2 * 2 - cap.width - 12);
         note.x = param1 - param2 - note.width;
         note.y = y + (labelH - note.height) / 2;
         y += labelH + 2;
         var slotH:Number = param5;
         var s:int = 0;
         while(s < PIN_SLOTS)
         {
            var sx:Number = param2 + s * (param4 + GRID_GAP);
            var tf:TextField = this.pinFields[2 + s] as TextField;
            if(s < shown.length)
            {
               var cat:Object = shown[s].tile;
               var active:Boolean = cat.active == true;
               k.fill(g,sx,y,param4,slotH,8,active ? CAT_TEAL : k.accent,active ? TEAL_FILL_ALPHA : 0.10);
               k.outline(g,sx,y,param4,slotH,8,active ? CAT_TEAL : k.accent,0.7);
               k.icon(g,"pin",sx + 4,y + 3,14,k.accent,1);
               var ink:uint = active ? HsbKit.TEXT : HsbKit.LABEL;
               k.icon(g,this.catIcon(String(cat.name)),sx + (param4 - 18) / 2,y + 5,18,active ? CAT_TEAL : ink,1);
               tf.visible = true;
               k.put(tf,String(cat.label != null ? cat.label : cat.name),ink);
               k.fit(tf,param4 - 8);
               tf.x = sx + (param4 - tf.width) / 2;
               tf.y = y + slotH - tf.height - 2;
               if(int(cat.count) >= 0) { this.hit(sx,y,param4,slotH,"pinopen",s); }
               var ux:Number = sx + param4 - 18;
               k.icon(g,"x",ux + 2,y + 3,12,HsbKit.MUTED,1);
               this.hit(ux - 2,y,20,20,"pinunpin",s);
            }
            else
            {
               k.outline(g,sx,y,param4,slotH,8,HsbKit.EDGE_HI,0.6);
               tf.visible = true;
               k.put(tf,this.pinWord("empty"),HsbKit.DIM);
               k.fit(tf,param4 - 8);
               tf.x = sx + (param4 - tf.width) / 2;
               tf.y = y + (slotH - tf.height) / 2;
            }
            s++;
         }
         return y + slotH + GRID_GAP + 4;
      }

      // Purpose: the ALL CATEGORIES overlay inside the browser.
      //    A header, then small icon tiles, four to a row. Rows past the card scroll
      //    on the wheel and on arrow keys. A tile opens its category. The tile
      //    labels are reused across paints.
      // Inputs: width, pad, top, and the y the footer starts at.
      private function paintGridTop(param1:Number, param2:Number, param3:Number, param4:Number):Number
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         this.ensureGridChrome();
         if(this.gridHold.parent != this) { this.addChild(this.gridHold); }
         var y:Number = param3;
         var headH:Number = k.u(GRID_HEAD_H);
         var title:TextField = this.gridTitle;
         k.put(title,"ALL CATEGORIES");
         k.fit(title);
         title.x = param2;
         title.y = y + (headH - title.height) / 2;
         var allW:Number = k.buttonWidth("Close");
         k.button(this,param1 - param2 - allW,y + (headH - k.u(28)) / 2,"Close","accentOutline","grid",null,k.u(28));
         var tiles:Array = this.gridTiles();
         var pinsShown:int = this.pinnedShown().length;
         var count:TextField = this.gridCount;
         k.put(count,this.naming.length > 0 ? (this.naming == "rename" ? "Rename: " : "Name: ") + this.nameText : (this.catTotal > 0 ? this.catTotal : tiles.length) + " categories");
         k.fit(count);
         count.x = param1 - param2 - allW - 10 - count.width;
         count.y = y + (headH - count.height) / 2;
         var newW:Number = k.buttonWidth("New category");
         var newX:Number = param2 + title.width + 8;
         if(newX + newW < count.x - 6) { k.button(this,newX,y + (headH - k.u(28)) / 2,"New category","outline","newcat",null,k.u(28)); }
         y += headH + 10;
         var tileH:Number = k.u(GRID_TILE_H);
         var tileW:Number = (param1 - param2 * 2 - GRID_GAP * (GRID_COLS - 1)) / GRID_COLS;
         var pitch:Number = tileH + GRID_GAP;
         y = this.paintPinnedBar(param1,param2,y,tileW,tileH);
         tiles = this.gridTilesSorted();
         var viewTop:Number = y;
         var viewH:Number = param4 - viewTop - 28;
         if(viewH < tileH) { viewH = tileH; }
         var vis:int = int(viewH / pitch);
         if(vis < 1) { vis = 1; }
         this.gridVis = vis;
         var rows:int = int(Math.ceil(tiles.length / GRID_COLS));
         var maxScroll:int = rows > vis ? rows - vis : 0;
         if(this.scroll > maxScroll) { this.scroll = maxScroll; }
         if(this.scroll < 0) { this.scroll = 0; }
         this.gridPaintW = param1;
         this.gridPaintPad = param2;
         this.gridViewTop = viewTop;
         this.gridTileW = tileW;
         this.gridTileH = tileH;
         this.chromeHits = this.hits.length;
         return this.paintGridTiles();
      }

      // Purpose: draw the visible category tiles and the hint under them.
      // Inputs: the metrics saved by paintGridTop. Outputs: the y under the hint.
      //    Tile graphics go on listInk so a wheel can redraw them without wipe().
      // Dependencies: gridTilesSorted, gridSlot, listGfx.
      private function paintGridTiles():Number
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.listGfx;
         var param1:Number = this.gridPaintW;
         var param2:Number = this.gridPaintPad;
         var tileW:Number = this.gridTileW;
         var tileH:Number = this.gridTileH;
         var viewTop:Number = this.gridViewTop;
         var pitch:Number = tileH + GRID_GAP;
         var vis:int = this.gridVis;
         var tiles:Array = this.gridTilesSorted();
         var pinsShown:int = this.pinnedShown().length;
         var y:Number = viewTop;
         var i:int = this.scroll * GRID_COLS;
         var n:int = 0;
         while(i < tiles.length && n < vis * GRID_COLS)
         {
            var cat:Object = tiles[i];
            var tx:Number = param2 + (n % GRID_COLS) * (tileW + GRID_GAP);
            var ty:Number = viewTop + int(n / GRID_COLS) * pitch;
            var active:Boolean = cat.active == true;
            var empty:Boolean = int(cat.count) < 0;
            var focus:Boolean = i == this.gridFocus;
            if(active)
            {
               k.fill(g,tx,ty,tileW,tileH,8,CAT_TEAL,TEAL_FILL_ALPHA);
               k.outline(g,tx,ty,tileW,tileH,8,CAT_TEAL,0.8);
            }
            else
            {
               k.fill(g,tx,ty,tileW,tileH,8,0x1A2128,empty ? 0.6 : 1);
               k.outline(g,tx,ty,tileW,tileH,8,focus ? HsbKit.TEXT : HsbKit.EDGE_HI,1,focus ? 2 : 1);
            }
            var ink:uint = active ? HsbKit.TEXT : (empty ? HsbKit.DIM : HsbKit.LABEL);
            var iconS:Number = 18;
            k.icon(g,this.catIcon(String(cat.name)),tx + (tileW - iconS) / 2,ty + 5,iconS,active ? CAT_TEAL : ink,1);
            var slot:Object = this.gridSlot(n);
            if(slot == null) { break; }
            var t:TextField = slot.label as TextField;
            t.visible = true;
            k.put(t,String(cat.label != null ? cat.label : cat.name),ink);
            k.fit(t,tileW - 8);
            t.x = tx + (tileW - t.width) / 2;
            t.y = ty + tileH - t.height - 2;
            // Parts the game sends as unavailable: a lock and "+N" in the tile's corner.
            var lt:TextField = slot.lock as TextField;
            var lockN:int = cat.locked != null ? int(cat.locked) : -1;
            if(lockN > 0)
            {
               lt.visible = true;
               k.put(lt,"+" + lockN);
               k.fit(lt);
               var lockInk:uint = active ? HsbKit.TEXT : HsbKit.LABEL;
               var lx:Number = tx + tileW - 4 - lt.width - 12;
               lt.x = lx + 12;
               lt.y = ty + 2;
               k.icon(g,"lock",lx,k.iconY(lt,14),14,lockInk,1);
            }
            else { lt.visible = false; }
            if(!empty) { this.hit(tx,ty,tileW,tileH,"cat",String(cat.id)); }
            // The pin target sits in the tile's top left corner, over the tile, so a
            // press there pins or unpins and does not open the category.
            var pinnedHere:Boolean = pinListed(this.savedPins(),String(cat.name));
            var pinS:Number = 14;
            var canPin:Boolean = pinnedHere || pinsShown < PIN_SLOTS;
            k.icon(g,pinnedHere ? "pin" : "pinOff",tx + 4,ty + 3,pinS,pinnedHere ? k.accent : (canPin ? HsbKit.MUTED : HsbKit.DIM),canPin ? 1 : 0.45);
            if(canPin) { this.hit(tx,ty,pinS + 8,pinS + 6,"catpin",String(cat.name)); }
            i++;
            n++;
         }
         var hide:int = n;
         while(hide < this.gridPool.length)
         {
            var spare:Object = this.gridPool[hide];
            (spare.label as TextField).visible = false;
            (spare.lock as TextField).visible = false;
            hide++;
         }
         y = viewTop + vis * pitch + 4;
         var hint:TextField = this.gridHint;
         var lb:String = HsbKit.capWords(this.hsb.keyName("PrevCategory"));
         var rb:String = HsbKit.capWords(this.hsb.keyName("NextCategory"));
         k.put(hint,"Pick a category \u00B7 " + (lb.length > 0 ? lb : "LB") + " / " + (rb.length > 0 ? rb : "RB") + " step \u00B7 " + this.closeWord() + " returns to the parts");
         k.fit(hint,param1 - param2 * 2);
         hint.x = param2;
         hint.y = y;
         y += hint.height + 4;
         var unsortedHere:int = this.unsortedCount();
         this.gridUnsorted.visible = unsortedHere > 0;
         if(unsortedHere > 0)
         {
            k.put(this.gridUnsorted,unsortedHere + " unsorted");
            k.fit(this.gridUnsorted,param1 - param2 * 2);
            this.gridUnsorted.x = param2;
            this.gridUnsorted.y = y;
            y += this.gridUnsorted.height + 4;
         }
         k.hline(g,param2,y,param1 - param2 * 2,HsbKit.EDGE,1);
         y += 8;
         return y;
      }

      private function countMaker(param1:String):int
      {
         var n:int = 0;
         var i:int = 0;
         while(i < this.rows.length)
         {
            if(String(this.rows[i].maker) == param1) { n++; }
            i++;
         }
         return n;
      }

      private function availableCount():int
      {
         var n:int = 0;
         var i:int = 0;
         while(i < this.rows.length)
         {
            if(!Boolean(this.rows[i].disabled)) { n++; }
            i++;
         }
         return n;
      }

      internal function frameOf():int
      {
         return this.lastPaint;
      }

      internal function asContainer():DisplayObjectContainer
      {
         return this;
      }
   }
}
