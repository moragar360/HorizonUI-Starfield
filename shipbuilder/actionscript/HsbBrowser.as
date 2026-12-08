package
{
   import flash.display.DisplayObjectContainer;
   import flash.display.Graphics;
   import flash.display.Sprite;
   import flash.events.Event;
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
   // Dependencies: the vanilla ModulePalette_mc and its BSScrollingContainer ModuleEntries_mc;
   //    HsbPillModel; HsbKit.
   // Backend limits shown in the interface: size comes from part names; value, mass,
   //    class and card stats are known only after a part was previewed. The maker list
   //    that ships with the mod wins, then a manufacturer keyword from the plugin.
   //    That list also carries the part type and, for a hab or a weapon, the subtype.
   //    The part list does not carry the selected card's logo id, so a row with neither
   //    uses the same leading brand as the Selected Module line under the name. A
   //    bracketed category comes before that brand. A module with none of those is Unsorted.
   //    Grouping by maker, by type, or by maker then type runs when the list rebuilds.
   //    "on ship" and "hidden by level" have no game data.
   // Author: Moragar. Last modified: 2026-12-07.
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
      // Maker rows are taller than part rows in the compact list (41 against 37 in mockup 1).
      private static const GROUP_EXTRA:Number = 4;
      // Gap under the title row (mockup 1).
      private static const TITLE_ROW_GAP:Number = 14;
      // v7 category carousel (the approved slim design): three tiles half the mockup's height,
      // icon left of the label, then the row with Q / T, the page dots, "Category X of N" and
      // the grid button.
      internal static const TILE_H:Number = 30;
      internal static const TILE_GAP:Number = 8;
      internal static const CAROUSEL_GAP:Number = 6;
      internal static const NAV_H:Number = 20;
      internal static const NAV_GAP:Number = 8;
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
      private static const PILL_ON:int = 0;
      private static const PILL_OFF:int = 1;
      private static const PILL_BUTTON:int = 2;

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
      private var seen:Object;
      private var statLabels:Object;
      // Stat ids the game marks bPercentage: cached and compared in percent, shown with "%".
      private var statPct:Object;
      private var previewId:String = "";
      private var selId:String = "";
      private var nativeSel:String = "";
      private var flat:Array;
      private var shownRows:Array;
      private var leaves:Array;
      private var scroll:int = 0;
      private var open:Object;
      private var grid:Boolean = false;
      private var findText:String = "";
      private var findOn:Boolean = false;
      // The text the list was filtered for. Keystrokes update findText at once and
      // this a few frames later, so a search does not rebuild on every character.
      private var findShown:String = "";
      // True searches every category. False stays on the open tab.
      private var findAll:Boolean = true;
      private var findWait:int = 0;
      // Name, game tab and maker from the maker list. Asked once per visit.
      private var catalog:Array = null;
      private var jumpTab:String = "";
      // The tile id of the jump. "Habs [Deimos]" and "Habs (Misc)" do not share one.
      private var jumpId:String = "";
      // "parent" or "child" once this open has shown which array the game built.
      // A Weapons next of Ballistic is the weapon group. A later weapon class
      // keeps that, so a parent offset is not sent into the group.
      private var levelNow:String = "";
      // Recipe-list tiles: id, exact name, parent ("Weapons" or "").
      private var modelTiles:Array = [];
      private var modelReady:Boolean = false;
      // Menu order from a cache that is more than the weapon group. Empty until then.
      private var cachedParent:Array = null;
      // True only while sendCategory's one offset is inside the game call. PartEntries
      // that arrive before it returns are the same jump, and only the last is built.
      private var jumpBurst:Boolean = false;
      private var jumpHeld:Object = null;
      private var jumpName:String = "";
      private var jumpFrom:String = "";
      private var jumpSeen:String = "";
      private var jumpTries:int = 0;
      // Offsets sent for the current click: the offset, one correction, and one
      // step back to the start tab when the exact tab was not reached. At most three.
      private var jumpSends:int = 0;
      // "" for a plain offset. "back" while returning to the tab the click left.
      private var jumpStage:String = "";
      // iCategoryIndex of the tab the click started on, for the step back.
      private var jumpFromIdx:int = -1;
      // A short note in the parts panel when a click could not reach its tab.
      // It stays until the player picks again or moves to another tab.
      private var jumpHint:String = "";
      private var jumpHintAt:String = "";
      // iCategoryIndex where the last offset was sent, so an echo of that tab is not
      // taken for a landing.
      private var jumpSeenIdx:int = -1;
      private var jumpEchoes:int = 0;
      // iCategoryIndex the game reported per name, one map per array. A landed name
      // is exact. A live neighbor is one step from it and never overwrites a landing.
      private var idxParent:Object = {};
      private var idxChild:Object = {};
      private var idxLanded:Object = {};
      // The tab each part was listed on this visit, by its cleaned name. A search
      // jump uses it before the maker list's base tab.
      private var tabByPart:Object = {};
      // Every part a part list has shown: lowercase name -> {name, tab}. Find with
      // every category searches this as well as the maker list, so parts the maker
      // list has no name or tab for (other plugins' parts) are found too.
      private var seenParts:Object = {};
      private var seenCount:int = 0;
      // The player's own makers (makers_user.json). null until the plugin has them.
      private var userMakers:Array = null;
      // The plugin said the recipe read failed for this visit ("F"). The one-time
      // walk is the fallback, and only when no saved ring was read.
      private var indexFailed:Boolean = false;
      private var fallbackTried:Boolean = false;
      // The category grid's tiles, rebuilt only when a category input changes.
      private var tileGen:int = 0;
      private var tileCache:Array = null;
      private var tileKey:String = "";
      private var jumpDir:int = 1;
      private var landName:String = "";
      private var colsPop:HsbColumns;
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
      private var listTop:Number = 0;
      private var listH:Number = 0;
      private var pitch:Number = 37;
      private var unchecked:int = 0;
      private var discover:Object;
      // The learned tab list is asked for once. A finished walk does not start again.
      private var catsAsked:Boolean = false;
      // True after this visit's scan. The next open reads the cache and shows no message.
      private var scanDone:Boolean = false;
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
      // The pill maker list and the state it was built from (S-4).
      private var pillMakers:Array = null;
      private var pillMakersKey:String = "";
      // Bumped when a maker name can change: a stored maker answer, a rename, a maker added
      // or removed. Part of the pill maker list key.
      private var makerGen:int = 0;
      // A game tab shown from the saved list. Empty while the game's own tab is shown.
      private var browseTab:String = "";
      // Why the saved view of browseTab is empty, when a jump to it could not be made.
      private var browseNote:String = "";
      // A saved row's form id, so a jump that cannot reach its tab still places the part.
      private var jumpFormId:String = "";
      // A category click with nothing saved. If the jump cannot reach it, it opens empty.
      private var jumpBrowse:Boolean = false;
      // A saved row was clicked: on landing it is placed, as a click on a game row is.
      // Kept apart from the jump fields, which the landing clears first.
      private var landFormId:String = "";
      private var landPlace:Boolean = false;
      // A part placed by form id, waiting for the game's ModuleInfo notice to name it.
      // placeWant is the lowercased name, placeName the name for the hint.
      private var placeWant:String = "";
      private var placeName:String = "";
      private var naming:String = "";
      private var nameText:String = "";
      // The category a jump is heading for; -1 when no jump is under way.
      private var pending:int = -1;
      private var gridFocus:int = -1;
      // How many category rows fit in the card. Set while the grid is painted.
      private var gridVis:int = 4;
      private var pendingFrom:int = -1;
      private static const CLEAN_MEMO_CAP:int = 4096;
      // Rows kept per game tab in the saved part lists; the plugin uses the same cap.
      private static const PART_CACHE_ROWS:int = 2048;
      // Category-grid labels, created once and reused. The holder is taken off the
      // card before a wipe so the wipe does not throw the fields away.
      private var gridHold:Sprite = null;
      private var gridPool:Array = null;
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
      // Menu category names, in the order PartEntries first reported them.
      // Each ring keeps its own next link. A filtered ring and the full ring share
      // names, and a name is not what was walked. The keyword list is not this set.
      private var menuNames:Array = [];
      private var menuByName:Object = {};
      private var menuRings:Array = [];
      private var liveRing:Object = null;

      public function HsbBrowser(param1:HsbKit, param2:HorizonShipBuilder)
      {
         super(param1,"HsbBrowser");
         this.hsb = param2;
         this.rows = [];
         this.menuNames = [];
         this.menuByName = {};
         this.menuRings = [];
         this.liveRing = null;
         this.modelTiles = [];
         this.cachedParent = null;
         this.makerByForm = {};
         this.typeByForm = {};
         this.subByForm = {};
         this.catByForm = {};
         this.seen = {};
         this.statLabels = {};
         this.statPct = {};
         this.flat = [];
         this.shownRows = [];
         this.leaves = [];
         this.open = {};
         this.boxW = param1.lrg ? 560 : 501;
         this.boxH = 846;
      }

      // A repaint request also arms the hub's short settle, which paints it on the next frame.
      internal function invalidate():void
      {
         this.dirty = true;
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
               var id:String = String(param1.uFormID);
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
               var clean:String = this.cleanText(String(src[i].name));
               clean = clean.split("\n").join(" ").split("\r").join(" ").split("\t").join(" ");
               if(clean.length > 96) { clean = clean.substring(0, 96); }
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
         var n:int = 0;
         while(n < lines.length)
         {
            var bits:Array = String(lines[n]).split("\t");
            // An empty maker, or a line with no maker field, is a miss. It is not stored,
            // so the bracket and the leading brand still get a turn.
            if(bits.length >= 2 && String(bits[0]).length > 0 && String(bits[1]).length > 0)
            {
               this.makerByForm[String(bits[0])] = String(bits[1]);
               this.typeByForm[String(bits[0])] = bits.length >= 3 ? String(bits[2]) : "";
               this.subByForm[String(bits[0])] = bits.length >= 4 ? String(bits[3]) : "";
               this.catByForm[String(bits[0])] = bits.length >= 5 ? String(bits[4]) : "";
               this.makerGen++;
            }
            n++;
         }
      }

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
         if(!Boolean(param1.bShowWidget))
         {
            this.previewId = "";
            this.nativeSel = "";
            this.nativeSelNum = 0;
            this.levelNow = "";
            this.idxParent = {};
            this.idxChild = {};
            this.idxLanded = {};
            this.jumpHint = "";
            this.clearLoading();
            this.invalidate();
            return;
         }
         this.upgrade = Boolean(param1.bIsUpgradeMode);
         this.inParts = true;
         var raw:String = String(param1.sCategoryName);
         var wasTab:String = this.tabName;
         this.tabName = this.cleanText(raw);
         this.tabId = HsbPillModel.tabKey(raw);
         this.statName = this.cleanText(param1.sStatName1);
         this.statId = HsbPillModel.columnId(String(param1.sStatName1)).toLowerCase();
         if(this.statId.length == 0) { this.statId = "stat1"; }
         var list:Array = param1.aPartList as Array;
         if(!this.upgrade)
         {
            this.catIndex = int(param1.iCategoryIndex);
            var lockedHere:int = 0;
            var q:int = 0;
            while(list != null && q < list.length) { if(list[q] != null && Boolean(list[q].bDisabled)) { lockedHere++; } q++; }
            // PartEntries names the open tab and the two beside it, and which
            // array is live. The recipe list names the tiles. Its index is not
            // iCategoryIndex, so those numbers are not the offset.
            this.learnMenu(this.tabName,list != null ? list.length : 0,this.menuTab(param1.sNextCategoryName),this.menuTab(param1.sPrevCategoryName),lockedHere);
            // The open tab's neighbor says which array is live. The recipe list
            // already named the tiles, so this open does not walk to learn them.
            this.noteLevel(this.tabName,this.menuTab(param1.sNextCategoryName),this.menuTab(param1.sPrevCategoryName));
            // The game's own index for this name and its two neighbors. A later
            // offset to a name seen here is exact, whatever the recipe order says.
            this.noteIndex(this.tabName,this.menuTab(param1.sNextCategoryName),this.menuTab(param1.sPrevCategoryName),this.catIndex);
         }
         this.seedCategories();
         // No recipe index this visit and no saved ring: walk once, with the Scanning card.
         this.startFallback();
         this.stepDiscovery();
         // The fallback walk takes its first step here, on this part-list update, so
         // it runs with the grid open or the panel collapsed. The paint path is only
         // a second chance. The walk's own landings come back through onParts, and
         // the last one builds the start tab, so this call builds nothing.
         if(this.discover != null && this.discover.armed != true)
         {
            this.discover.armed = true;
            this.changeCategory(1);
            this.inParts = false;
            // This path will not build a list for a click that is still waiting.
            this.clearLoading();
            this.invalidate();
            return;
         }
         // A step of a jump was just sent. The tab it lands on is built, not this one,
         // so a click builds once. The nested landing, when it came inside the call,
         // has already been built.
         if(this.stepPending()) { this.inParts = false; this.invalidate(); return; }
         // This list is the one that gets built, so the click is no longer waiting.
         this.clearLoading();
         // The hint belongs to the tab the click stopped on. Moving on drops it.
         if(this.jumpHint.length > 0 && this.jumpTab.length == 0 && this.tabName != this.jumpHintAt) { this.jumpHint = ""; }
         // A scan is still moving. The rows, the maker read, the grouping and the
         // paint wait for the tab it stops on. One step used to do all of that.
         if(this.discover != null) { this.inParts = false; return; }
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
               built.push({"id":String(e.uFormID),"name":name,"key":partKey,"raw":e,"stat1":Number(e.iStat1),"variants":int(e.iVariants),"disabled":Boolean(e.bDisabled),"order":i});
               if(!this.upgrade && partKey.length > 0)
               {
                  this.tabByPart[partKey] = this.tabName;
                  if(!this.seenParts.hasOwnProperty(partKey)) { this.seenCount++; }
                  this.seenParts[partKey] = {"name":this.cleanText(name),"tab":this.tabName,"maker":""};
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
         this.previewId = startRow != null && startRow.uFormID != null ? String(startRow.uFormID) : "";
         this.selId = this.previewId;
         this.nativeSel = this.previewId;
         this.nativeSelNum = Number(this.previewId);
         this.fedSig = "";
         this.fedCount = -1;
         this.scroll = 0;
         this.missId = "";
         if(this.jumpName.length > 0)
         {
            var here:Boolean = false;
            var want:String = this.cleanText(this.jumpName).toLowerCase();
            var j:int = 0;
            while(j < built.length)
            {
               if(String(built[j].key) == want) { here = true; break; }
               j++;
            }
            if(here && this.tabName == this.jumpTab)
            {
               this.landName = this.jumpName;
               this.findText = "";
               this.findShown = "";
               this.findWait = 0;
               this.jumpTab = "";
               this.jumpName = "";
            }
         }
         this.rebuild();
         this.noteView();
         this.refeed();
         this.ensureVisible(this.selId);
         this.selectLanded();
         this.invalidate();
         this.inParts = false;
         // The game list just changed. Read the selection here, not on a later frame.
         this.syncList();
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
      //    to another category" (listed there, not hidden), " - N unsorted", " - N in
      //    closed groups" (middle dots). Dependencies: shownCount, movedAway,
      //    unsortedShown, closedRows. Author: Moragar. Last modified: 2026-12-07.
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

      // Purpose: the game tabs whose saved rows make up one tab's view. A tab with no
      //    saved list of its own and child tabs (Weapons) uses the children's lists.
      // Inputs: the tab name. Outputs: tab names. Dependencies: childNames.
      // Author: Moragar. Last modified: 2026-12-07.
      private function homeTabs(param1:String):Array
      {
         if(this.partCache[param1] != null || param1 != "Weapons") { return [param1]; }
         var out:Array = [];
         var kids:Array = this.childNames();
         var i:int = 0;
         while(i < kids.length)
         {
            var kid:String = String(kids[i]);
            if(kid != param1 && kid != "Equipment" && kid != "Structural" && this.partCache[kid] != null) { out.push(kid); }
            i++;
         }
         return out;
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
      //    and the stats this visit read. Dependencies: makerFromIndex, sizeOf, seen.
      // Author: Moragar. Last modified: 2026-12-07.
      private function poolRow(param1:Object, param2:String, param3:int):Object
      {
         var id:String = String(param1.id);
         var name:String = String(param1.name);
         var maker:String = this.makerFromIndex(id);
         if(maker.length == 0) { maker = makerFromCategory(param2); }
         if(maker.length == 0) { maker = makerOf(name); }
         if(maker.length == 0) { maker = "Unsorted"; }
         var brand:String = makerPrefix(name);
         var r:Object = {"id":"find:c" + param3,"formId":id,"name":name,"key":name.toLowerCase(),"maker":maker,"guess":maker,"partType":this.typeFromIndex(id),"subtype":this.subFromIndex(id),"category":this.catFromIndex(id),"tab":param2,"findTab":param2,"findName":name,"order":param3,"size":sizeOf(name),"prefix":brand.length > 0 && maker.indexOf(brand) == 0 ? brand : "","stat1":Number(param1.stat1),"variants":int(param1.variants),"disabled":Boolean(param1.disabled)};
         var c:Object = this.seen[id];
         if(c != null)
         {
            r.value = c.value;
            r.mass = c.mass;
            r.cls = c.cls;
            r.stats = c.stats;
         }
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
               if(this.passes(r,c)) { out.push(r); }
            }
            i++;
         }
         return out;
      }

      // Purpose: open a game tab from the saved list, with no game call.
      // Inputs: the exact tab name. Outputs: browseTab set and the list rebuilt.
      // Dependencies: rebuildPool through rebuild. Author: Moragar. Last modified: 2026-12-07.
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

      // Purpose: place a saved part whose tab the game cannot open from here. The
      //    game's own palette sends this event with the part's form id when a part is
      //    clicked, and the editor looks the form up by id (SelectedShipPart sink,
      //    TESForm lookup), so the category does not have to be open. The plugin first
      //    confirms the id is a loaded ship module. Inputs: the decimal form id and the
      //    part's name. Outputs: true when one ShipEditor_SelectedShipPart was sent; the
      //    name then waits for the game's ModuleInfo notice (learn). Dependencies:
      //    hsb.callDll "partkind", hsb.send. Author: Moragar. Last modified: 2026-12-07.
      private function placeByForm(param1:String, param2:String = ""):Boolean
      {
         var id:Number = Number(param1);
         if(this.readOnly || isNaN(id) || id <= 0) { return false; }
         if(this.hsb.callDll("partkind",param1) != "module") { return false; }
         this.placeName = param2.length > 0 ? param2 : "The part";
         this.placeWant = this.cleanText(param2).toLowerCase();
         this.hsb.send("ShipEditor_SelectedShipPart",{"uFormID":uint(id)});
         return true;
      }

      // Purpose: place a saved part by form id and word the hint for what is known now.
      // Inputs: the form id and the name. Outputs: "Placing X..." while the game's
      //    notice is due, or "Couldn't place X." when nothing was sent.
      // Dependencies: placeByForm, invalidate. Author: Moragar. Last modified: 2026-12-07.
      private function placeSaved(param1:String, param2:String):void
      {
         var label:String = param2.length > 0 ? param2 : "The part";
         this.jumpHintAt = this.tabName;
         this.jumpHint = this.placeByForm(param1,param2) ? "Placing " + label + "..." : "Couldn't place " + label + ".";
         this.invalidate();
      }

      // Purpose: settle a placement by form id. Inputs: the module name from the game's
      //    ModuleInfo notice, or null when the player acts first. Outputs: "X was placed"
      //    only when the notice names the part; the next action with no such notice
      //    means the game ignored the event, so the hint says it could not place it.
      //    Event-driven: no timer, no frame check. Dependencies: cleanText, invalidate.
      // Author: Moragar. Last modified: 2026-12-07.
      private function settlePlace(param1:Object):void
      {
         if(this.placeName.length == 0) { return; }
         if(param1 != null)
         {
            if(!Boolean(param1.bShowWidget) || this.placeWant.length == 0 || this.cleanText(param1.sModuleName).toLowerCase() != this.placeWant) { return; }
            this.jumpHint = this.placeName + " was placed from the saved list.";
         }
         else
         {
            this.jumpHint = "Couldn't place " + this.placeName + ".";
         }
         this.hsb.note("CATEGORIES place by id " + (param1 != null ? "placed" : "no notice"));
         this.jumpHintAt = this.tabName;
         this.placeName = "";
         this.placeWant = "";
         this.invalidate();
      }

      // Purpose: move the game to another category with one offset.
      // Inputs: the signed offset. Outputs: one ChangeModuleCategory. Part lists
      //    that arrive inside the call are kept, and the last one is built once
      //    after the call. Dependencies: changeCategory, onParts.
      // Author: Moragar. Last modified: 2026-12-06.
      private function sendCategory(param1:int):void
      {
         this.jumpBurst = true;
         this.jumpHeld = null;
         this.changeCategory(param1);
         this.jumpBurst = false;
         var held:Object = this.jumpHeld;
         this.jumpHeld = null;
         if(held != null) { this.onParts(held); }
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
         // A part placed by form id is confirmed by this notice naming it.
         this.settlePlace(param1);
         if(param1 == null) { return; }
         // The card still supplies value, mass and stats. It does not choose a maker:
         // the once-per-open scan already named every part, and a click must not regroup the list.
         var id:String = this.previewId.length > 0 ? this.previewId : this.nativeSel;
         var r:Object = id.length > 0 ? this.rowById(id) : null;
         if(!Boolean(param1.bShowWidget) || this.data == null || !Boolean(this.data.bShowWidget) || r == null || this.cleanText(param1.sModuleName).toLowerCase() != this.cleanText(r.name).toLowerCase())
         {
            return;
         }
         var row:Object = this.seen[id];
         if(row == null) { row = {}; this.seen[id] = row; }
         row.stats = {};
         row.value = param1.iModuleCost != null ? Number(param1.iModuleCost) : null;
         row.mass = param1.iModuleMass != null ? Number(param1.iModuleMass) : null;
         var stats:Array = param1.aStats as Array;
         var i:int = 0;
         while(stats != null && i < stats.length)
         {
            var s:Object = stats[i];
            var raw:String = String(s.text);
            if(raw == "$CLASS") { row.cls = String.fromCharCode(s.fValue); }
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
         this.fill(r);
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

      internal function defaultColumns():Array
      {
         return [this.statId,"mass","value"];
      }

      internal function sortInfo():Object
      {
         return {"col":this.sortCol,"desc":this.sortDesc};
      }

      // Display name of a tab key, from the menu names learned so far.
      internal function tabNameFor(param1:String):String
      {
         var i:int = 0;
         while(i < this.menuNames.length)
         {
            var name:String = String(this.menuNames[i]);
            if(HsbPillModel.tabKey(name) == param1) { return name; }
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
               if(id.length > 0 && id != "name") { out.push(id); }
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

      internal function availableColumns():Array
      {
         var out:Array = [this.statId,"value","mass","variants","maker","category"];
         if(this.sizesOnTab) { out.push("size"); }
         out.push("class");
         var sid:String;
         for(sid in this.statLabels)
         {
            if(out.indexOf(sid) < 0 && sid != this.statId) { out.push(sid); }
         }
         return out;
      }

      internal function columnLabel(param1:String):String
      {
         if(param1 == this.statId) { return this.statName.length > 0 ? this.statName : "Stat"; }
         var map:Object = {"name":"Name","value":"Value","mass":"Mass","variants":"Variants","maker":"Maker","size":"Size","class":"Class","category":"Category"};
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
         if(param2 == "class") { return param1.cls; }
         if(param2 == "category") { return param1.category != null && String(param1.category).length > 0 ? param1.category : null; }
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

      internal function resetColumns():void
      {
         delete this.hsb.columnSets[this.tabId];
         this.hsb.setSetting("Columns",this.tabId,"");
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

      private function compare(param1:Object, param2:Object):int
      {
         if(this.sortCol.length == 0) { return int(param1.order) - int(param2.order); }
         var a:* = this.cellValue(param1,this.sortCol);
         var b:* = this.cellValue(param2,this.sortCol);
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
      private function rebuild():void
      {
         this.unchecked = 0;
         this.closedRows = 0;
         this.unsortedShown = 0;
         this.movedAway = 0;
         this.movedAwayAll = 0;
         if(this.findShown.length > 0 && this.findAll && this.findPool() > 0)
         {
            this.rebuildFind();
            return;
         }
         // A saved tab or a custom category is built from the saved lists, with no game call.
         if(this.browseTab.length > 0 || this.isCustom(this.horizonCat))
         {
            this.rebuildPool();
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
            var rowCat:String = this.rows[i].category != null ? String(this.rows[i].category) : "";
            if(rowCat.length > 0 && rowCat != this.tabName) { awayAll++; }
            if(this.passes(this.rows[i],c)) { shown.push(this.rows[i]); }
            i++;
         }
         this.movedAwayAll = awayAll;
         if(shown.length == 0 && this.rows.length > 0 && this.hsb.debugging) { this.notePillsEmpty(c); }
         var self:HsbBrowser = this;
         shown.sort(function(a:Object, b:Object):int { return self.compare(a,b); });
         this.shownRows = shown;
         var out:Array = [];
         var order:Array = [];
         // A part the player moved to another category leaves this tab's list and shows
         // there (and in Find). A part moved to this tab joins it from the saved lists.
         // Parts missing from both JSON files get their own group, so a new mod stays
         // visible. The game's own tab for a part does not change.
         var rest:Array = [];
         var moved:Array = this.movedHere();
         var loose:Array = [];
         i = 0;
         while(i < shown.length)
         {
            var movedRow:Object = shown[i];
            var movedCat:String = movedRow.category != null ? String(movedRow.category) : "";
            if(movedCat.length > 0 && movedCat != this.tabName) { }
            else if(String(movedRow.maker) == "Unsorted") { loose.push(movedRow); }
            else { rest.push(movedRow); }
            i++;
         }
         // Find in this tab opens every group that holds a match, so a match is never
         // only a closed header.
         var finding:Boolean = this.findText.length > 0;
         var mode:String = this.hsb.groupMode;
         if(mode != "off" && !this.grid && !this.readOnly)
         {
            var makers:Array = [];
            var groups:Object = {};
            i = 0;
            while(i < rest.length)
            {
               var m:String = mode == "type" || mode == "both" ? this.kindOf(rest[i]) : String(rest[i].maker);
               if(groups[m] == null) { groups[m] = []; makers.push(m); }
               (groups[m] as Array).push(rest[i]);
               i++;
            }
            makers.sort(function(a:String, b:String):int
            {
               if(a == "Unsorted") { return 1; }
               if(b == "Unsorted") { return -1; }
               if(a == "Other") { return 1; }
               if(b == "Other") { return -1; }
               return a.toLowerCase() < b.toLowerCase() ? -1 : (a.toLowerCase() > b.toLowerCase() ? 1 : 0);
            });
            var g:int = 0;
            while(g < makers.length)
            {
               var maker:String = String(makers[g]);
               var parts:Array = groups[maker] as Array;
               var openG:Boolean = finding || this.open["m:" + maker] == true;
               out.push({"type":"group","key":"m:" + maker,"label":maker,"rows":parts,"open":openG,"depth":0});
               var subs:Array = mode == "both" ? this.makerGroups(parts) : this.subGroups(parts);
               var s:int = 0;
               while(s < subs.length)
               {
                  var sg:Object = subs[s];
                  var nest:Boolean = mode == "maker" ? (sg.rows.length >= 2 && this.sizesOnTab) : (mode == "both" && subs.length >= 2);
                  if(nest)
                  {
                     var key:String = (mode == "maker" ? "s:" : "k:") + maker + "|" + sg.size;
                     var openS:Boolean = finding || this.open[key] == true;
                     var subName:String = mode == "maker" ? this.subLabel(sg.size) : String(sg.size);
                     if(openG) { out.push({"type":"sub","key":key,"label":subName,"rows":sg.rows,"open":openS,"depth":1}); }
                     var r:int = 0;
                     while(r < sg.rows.length)
                     {
                        order.push(sg.rows[r]);
                        if(openG && openS) { out.push({"type":"leaf","row":sg.rows[r],"depth":2,"short":this.shortName(sg.rows[r],true)}); }
                        r++;
                     }
                  }
                  else
                  {
                     var q:int = 0;
                     while(q < sg.rows.length)
                     {
                        order.push(sg.rows[q]);
                        if(openG) { out.push({"type":"leaf","row":sg.rows[q],"depth":1,"short":this.shortName(sg.rows[q],false)}); }
                        q++;
                     }
                  }
                  s++;
               }
               g++;
            }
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
      }

      // Purpose: add one group per category, or the Unsorted group. Moved-here groups
      //    are closed until opened; Unsorted is open until closed. The header's count
      //    is the number of parts.
      private function appendBucket(param1:Array, param2:Array, param3:Array, param4:String):void
      {
         if(param3 == null || param3.length == 0) { return; }
         var names:Array = [];
         var by:Object = {};
         var i:int = 0;
         while(i < param3.length)
         {
            var label:String = param4 == "u:" ? "Unsorted" : (param4 == "c:" ? "Moved here" : String(param3[i].category));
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
            // group toggle flips the same flag. Find opens it while it holds a match.
            var openG:Boolean = this.findText.length > 0 || (param4 == "u:" ? this.open[key] != true : this.open[key] == true);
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
      // selected entry); input is paused instead while nothing matches. While the game hides
      // the palette (PartEntries bShowWidget false) no preview is sent either: vanilla hides
      // only the palette clip, so the list would still send one. previewId stays empty, and
      // the next shown PartEntries previews as usual.
      private function refeed():void
      {
         // Search rows and saved rows are not game entries. Feeding them would replace
         // the tab's parts, so a saved tab leaves the game list as it is.
         if(this.findShown.length > 0 || this.browseTab.length > 0) { return; }
         var list:Object = this.nativeList();
         if(list == null || this.readOnly) { return; }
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
               list.disableInput = true;
               this.fedEmpty = true;
               this.fedSig = "empty";
               this.fedCount = 0;
               this.fedHead = 0;
               this.fedTail = 0;
               return;
            }
            if(this.fedEmpty) { list.disableInput = false; this.fedEmpty = false; }
            var current:String = "";
            var se:Object = list.selectedEntry;
            if(se != null && se.uFormID != null) { current = String(se.uFormID); }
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
            this.fedSig = "fed";
            this.fedCount = ids.length;
            this.fedHead = ids.length > 0 ? Number(ids[0]) : 0;
            this.fedTail = ids.length > 0 ? Number(ids[ids.length - 1]) : 0;
            this.selId = want;
            this.nativeSel = want;
            this.nativeSelNum = Number(want);
            if(want != this.previewId && was && this.data != null && Boolean(this.data.bShowWidget))
            {
               this.previewId = want;
               this.palette().onListSelectionChanged();
            }
         }
         catch(err:Error)
         {
            this.hsb.note("REFEED fault " + err.errorID);
         }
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
               if(d == null || d.uFormID == null || String(d.uFormID) != String(param2[i])) { return false; }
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
            var head:Number = Number(param1.GetDataForEntry(0).uFormID);
            var tail:Number = Number(param1.GetDataForEntry(n - 1).uFormID);
            return head != this.fedHead || tail != this.fedTail;
         }
         catch(err:Error)
         {
            return false;
         }
      }

      // A search hit or a saved row: shown in the list, never fed to the game's list.
      private static function isSaved(param1:Object):Boolean
      {
         return param1 != null && String(param1.id).indexOf("find:") == 0;
      }

      // Hover and click both go through the game's list, so the preview, the sound and the
      // controller state are the game's own. The index counts only the fed game rows.
      private function selectPart(param1:String):void
      {
         var list:Object = this.nativeList();
         if(list == null || this.readOnly || this.browseTab.length > 0 || param1.indexOf("find:") == 0) { return; }
         // The game list's own index for this form id. Counting Horizon's rows gave the
         // wrong index when the list was rebuilt without a new feed (a part moved to
         // another category leaves Horizon's list but stays in the game's until the
         // next feed), so a click picked the part beside it, or nothing.
         var j:int = this.listIndexOf(list,param1);
         if(j < 0)
         {
            // A part Horizon lists but the game list does not hold (fed before a rebuild):
            // feed the list once for this id and look again. A second miss on the same id
            // waits for the next part list, so a hover cannot feed it over and over.
            if(this.missId == param1 || this.rowById(param1) == null) { return; }
            this.missId = param1;
            this.fedSig = "";
            this.refeed();
            list = this.nativeList();
            j = list != null ? this.listIndexOf(list,param1) : -1;
            if(this.hsb.debugging) { this.hsb.note("SELECT miss id=" + param1 + (j >= 0 ? " fed again, found" : " fed again, still missing")); }
            if(j < 0) { return; }
         }
         try
         {
            if(int(list.selectedIndex) != j) { list.selectedIndex = j; }
            this.selId = param1;
            this.nativeSel = param1;
            this.nativeSelNum = Number(param1);
            this.previewId = param1;
         }
         catch(err:Error)
         {
            this.hsb.note("SELECT fault " + err.errorID);
         }
         this.invalidate();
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
               if(d != null && d.uFormID != null && String(d.uFormID) == param2) { return i; }
               i++;
            }
         }
         catch(err:Error) { }
         return -1;
      }

      private function placePart(param1:String):void
      {
         // Only a row in the game's list can be placed through it.
         if(this.readOnly || this.browseTab.length > 0 || param1.indexOf("find:") == 0) { return; }
         this.selectPart(param1);
         try { this.palette().onListEntrySelected(); }
         catch(err:Error) { this.hsb.note("PLACE fault " + err.errorID); }
      }

      // Purpose: follow the game list when it changes, not on a timer.
      // Inputs: none. Outputs: the highlighted row, and one refeed when the
      //    game rewrote the list. Dependencies: ModuleInfo, PartEntries, and
      //    the list's change event. No file and no per-frame read.
      // Author: Moragar. Last modified: 2026-12-06.
      private function syncList():void
      {
         if(this.syncing || !this.visible || this.readOnly || this.data == null || this.discover != null) { return; }
         var list:Object = this.nativeList();
         if(list == null) { return; }
         this.watchList(list);
         this.syncing = true;
         try
         {
            var se:Object = list.selectedEntry;
            var raw:* = se != null ? se.uFormID : null;
            var idNum:Number = raw != null ? Number(raw) : 0;
            if(idNum > 0 && idNum != this.nativeSelNum)
            {
               var id:String = String(idNum);
               this.nativeSelNum = idNum;
               this.nativeSel = id;
               this.selId = id;
               this.previewId = id;
               this.ensureVisible(id);
               this.invalidate();
            }
            if(this.fedSig == "fed" && this.listMoved(list)) { this.refeed(); }
         }
         catch(err:Error)
         {
         }
         this.syncing = false;
      }

      // Purpose: hear the game list when it changes its own selection.
      // Inputs: the list clip. Outputs: one listener. A clip that is already
      //    watched is left alone. Dependencies: syncList. Not per frame.
      // Author: Moragar. Last modified: 2026-12-06.
      private function watchList(param1:Object):void
      {
         if(param1 == null || param1 == this.watchedList) { return; }
         this.watchedList = param1;
         var self:HsbBrowser = this;
         try { param1.addEventListener(Event.CHANGE,function(param2:Event):void { self.syncList(); },false,0,true); }
         catch(err:Error) { }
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
            if(this.hoverId.indexOf("find:") != 0 && this.hoverId != this.selId && !this.hsb.holdsPointer()) { this.selectPart(this.hoverId); }
         }
         if(this.dirty) { this.paint(); }
      }

      private function ensureVisible(param1:String):void
      {
         var i:int = 0;
         while(i < this.leaves.length)
         {
            var r:Object = this.leaves[i];
            if(String(r.id) == param1)
            {
               var movedName:String = r.category != null ? String(r.category) : "";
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
                  var gname:String = mode == "type" ? this.kindOf(r) : String(r.maker);
                  var key:String = "m:" + gname;
                  if(this.open[key] != true) { this.open[key] = true; this.rebuild(); }
                  if(mode == "maker" && this.sizesOnTab)
                  {
                     var sk:String = "s:" + String(r.maker) + "|" + String(r.size);
                     if(this.open[sk] != true) { this.open[sk] = true; this.rebuild(); }
                  }
                  else if(mode == "both")
                  {
                     var kk:String = "k:" + String(r.maker) + "|" + this.kindOf(r);
                     if(this.open[kk] != true) { this.open[kk] = true; this.rebuild(); }
                  }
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
         if(at < this.scroll) { this.scroll = at; }
         else { while(this.scroll < at && !this.fits(this.scroll,at)) { this.scroll++; } }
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
         this.hsb.send("ShipEditor_ChangeModuleCategory",{"iCategoryOffset":param1});
      }

      // One signed offset. The game applies it to the category index. Stepping one
      // tab per PartEntries made a click walk the ring and read every maker list.
      private function goCategory(param1:int):void
      {
         if(param1 == this.catIndex) { return; }
         var offset:int = param1 - this.catIndex;
         if(this.catTotal > 0)
         {
            var fwd:int = ((param1 - this.catIndex) % this.catTotal + this.catTotal) % this.catTotal;
            offset = fwd <= this.catTotal / 2 ? fwd : fwd - this.catTotal;
         }
         if(offset == 0) { return; }
         this.pending = param1;
         this.pendingFrom = this.catIndex;
         this.pendingTries = 1;
         this.changeCategory(offset);
      }

      private var pendingTries:int = 0;

      // Purpose: follow a category jump on each PartEntries.
      // Inputs: the open tab and its live neighbors. Outputs: true when another
      //    offset was sent, so the caller builds nothing for this tab. False when
      //    the jump landed, was dropped, or none is under way; the jump state is
      //    clear then, so a later manual step is not taken for a correction.
      // Dependencies: jumpStep, clearJump. Not per frame.
      // Author: Moragar. Last modified: 2026-12-06.
      private function stepPending():Boolean
      {
         if(this.jumpTab.length > 0)
         {
            if(this.discover != null) { return false; }
            // The landed name has to be the tile's exact name. "Habs [Deimos]"
            // is not "Habs (Misc)", and a plural match is only for the pill.
            if(this.tabName == this.jumpTab)
            {
               if(this.jumpName.length > 0)
               {
                  this.landName = this.jumpName;
                  this.findText = "";
                  this.findShown = "";
                  this.findWait = 0;
               }
               this.clearJump();
               return false;
            }
            // A second list for the tab the offset left from is the same tab
            // again, not a landing. One echo is waited out; a second one means
            // the step did not move, and the plan is made again from here.
            if(this.jumpSends > 0 && this.jumpEchoes < 1 && this.tabName == this.jumpSeen && this.catIndex == this.jumpSeenIdx)
            {
               this.jumpEchoes++;
               return true;
            }
            return this.jumpStep();
         }
         if(this.pending < 0 || this.discover != null) { return false; }
         this.pending = -1;
         this.pendingFrom = -1;
         return false;
      }

      // Purpose: forget the jump. Inputs: none. Outputs: every jump field cleared.
      // Dependencies: none.
      // Author: Moragar. Last modified: 2026-12-06.
      private function clearJump():void
      {
         this.clearLoading();
         this.jumpTab = "";
         this.jumpName = "";
         this.jumpSeen = "";
         this.jumpTries = 0;
         this.jumpId = "";
         this.jumpSends = 0;
         this.jumpStage = "";
         this.jumpSeenIdx = -1;
         this.jumpEchoes = 0;
         this.jumpFormId = "";
         this.jumpBrowse = false;
      }

      // Purpose: send the next offset of a jump, from the tab that is open now.
      // Inputs: jumpTab (an exact tile name), the open tab, the live neighbors.
      // Outputs: true when one ChangeModuleCategory was sent. The game builds
      //    its tab ring from the category list, keeping only the categories that
      //    have parts for what is selected on the ship, and iCategoryIndex is the
      //    position on that ring. With a weapon selected the ring is the weapon
      //    group. No movie event changes which ring is built, so a tab that is
      //    not on the live ring is not reachable from here: the click stays put
      //    and the panel shows a short hint. A target on the live ring gets one
      //    offset and at most one correction. If the exact tab is still not
      //    reached, one offset back to the start tab follows, so the click never
      //    ends on a wrong tab. At most three sends per click; the last landing
      //    builds once.
      // Dependencies: categoryOffset, targetLevel, activeLevel, giveBack,
      //    holdJump, sendCategory. No file. Not per frame.
      // Author: Moragar. Last modified: 2026-12-06.
      private function jumpStep():Boolean
      {
         var target:String = this.jumpTab;
         if(target.length == 0) { return false; }
         if(this.jumpStage == "back")
         {
            this.holdJump(target,"back");
            return false;
         }
         if(this.jumpSends >= 3)
         {
            this.holdJump(target,"cap");
            return false;
         }
         var liveNext:String = this.data != null ? this.menuTab(this.data.sNextCategoryName) : "";
         var livePrev:String = this.data != null ? this.menuTab(this.data.sPrevCategoryName) : "";
         var offset:int = this.categoryOffset(target);
         var active:String = this.activeLevel(this.tabName,liveNext,livePrev);
         if(offset == 0 && this.targetLevel(target,active) != active)
         {
            // The target is not on the ring the game built for this selection.
            return this.giveBack(target,"ring");
         }
         // One correction on the live ring.
         if(offset != 0 && this.jumpTries >= 2) { offset = 0; }
         if(offset == 0) { return this.giveBack(target,"missed"); }
         this.jumpTries++;
         this.jumpStage = "";
         this.jumpSends++;
         this.jumpSeen = this.tabName;
         this.jumpSeenIdx = this.catIndex;
         this.jumpEchoes = 0;
         // The game builds the new list on its next update, not inside this call. The
         // card shows Loading now, so that wait reads as the game working.
         if(this.jumpSends == 1) { this.showLoading(target); }
         this.sendCategory(offset);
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

      // Purpose: keep settle running while Loading is up, and end it at the cap
      //    if no new part list arrived. Inputs: getTimer() now. Outputs: true
      //    when the line should still be shown, so the hub does not drop the
      //    listener. At the cap the click is given up, so the line cannot stick.
      // Dependencies: holdJump. No new listener or timer.
      // Author: Moragar. Last modified: 2026-12-07.
      internal function checkLoadingCap(param1:int):Boolean
      {
         if(this.loadingTab.length == 0) { return false; }
         if(param1 - this.loadingAt <= HorizonShipBuilder.SETTLE_CAP_MS) { return true; }
         this.holdJump(this.loadingTab,"timeout");
         return false;
      }

      // Purpose: end a click that cannot reach its exact tab without leaving the
      //    player on a wrong one. Inputs: the target and a reason for the log.
      // Outputs: true when one offset back to the start tab was sent (the same
      //    ring, so the reported index difference is exact); false when the
      //    click already stands on its start tab, and the hint is shown.
      // Dependencies: holdJump, sendCategory.
      // Author: Moragar. Last modified: 2026-12-06.
      private function giveBack(param1:String, param2:String):Boolean
      {
         var back:int = this.jumpFromIdx >= 0 && this.catIndex >= 0 ? this.jumpFromIdx - this.catIndex : 0;
         if(this.jumpSends > 0 && this.jumpSends < 3 && this.tabName != this.jumpFrom && back != 0)
         {
            this.hsb.note("CATEGORIES jump back " + param1 + " at " + this.tabName + " why=" + param2);
            this.jumpStage = "back";
            this.jumpSends++;
            this.jumpSeen = this.tabName;
            this.jumpSeenIdx = this.catIndex;
            this.jumpEchoes = 0;
            this.sendCategory(back);
            return true;
         }
         this.holdJump(param1,param2);
         return false;
      }

      // Purpose: stop a click with the short hint. Inputs: the target and a reason.
      // Outputs: the jump cleared, the hint set for the open tab, a repaint asked.
      // Dependencies: clearJump, invalidate.
      // Author: Moragar. Last modified: 2026-12-06.
      private function holdJump(param1:String, param2:String):void
      {
         this.hsb.note("CATEGORIES jump held " + param1 + " at " + this.tabName + " why=" + param2);
         // Only a saved-list row places from here; a Find hit gets the hint.
         var formId:String = this.landPlace ? this.jumpFormId : "";
         var browse:Boolean = this.jumpBrowse;
         this.landFormId = "";
         this.landPlace = false;
         var name:String = this.jumpName;
         this.jumpHint = "";
         this.jumpHintAt = this.tabName;
         this.clearJump();
         if(formId.length > 0)
         {
            // The game's list for the selected module does not offer this tab. The part
            // is placed by its form id, as the game's own palette click does. Success is
            // reported only when the game's notice names the part (settlePlace).
            this.placeSaved(formId,name);
            return;
         }
         if(browse)
         {
            // Nothing saved for this tab yet and the game would not open it here: show
            // it empty with what to do, not a fault.
            this.browseTo(param1,param1 + " has no saved parts yet. Deselect the module and open " + param1 + " once; after that it opens from the saved list.");
            return;
         }
         this.jumpHint = param2 == "ring" ? param1 + " is not offered for the selected part. Deselect it to see every category." : "Couldn't open " + param1 + " from this tab.";
         this.invalidate();
      }

      // Purpose: true when the open tab still has the weapon group's neighbors.
      // Inputs: the open name and its live next and previous names. Outputs:
      //    true when the name is on the group ring and both neighbors are the
      //    group ring's. Structural is on both arrays: in the group its previous
      //    is Equipment, on the parent array it is another parent tab.
      // Dependencies: childNames, ringNext, ringPrev.
      // Author: Moragar. Last modified: 2026-12-06.
      private function stillInGroup(param1:String, param2:String, param3:String):Boolean
      {
         var child:Array = this.childNames();
         if(!this.onRing(child,param1)) { return false; }
         var next:String = this.ringNext(child,param1);
         var prev:String = this.ringPrev(child,param1);
         return (param2.length == 0 || param2 == next) && (param3.length == 0 || param3 == prev);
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

      // "Gear" and "Landing Gear" are the same tab. The menu says Gear. The grid
      // says Landing Gear. A manufacturer bracket does not match the base.
      private function tabsMatch(param1:String, param2:String):Boolean
      {
         return HsbBrowser.sameCategory(param1, param2);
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
         return got != null ? String(got) : "";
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

      // The list's own category, used when the maker file did not name a type.
      // Weapon classes are their own tabs (Ballistic, Energy, Electromagnetic,
      // Particle, Missiles). A parenthetical or a maker bracket does not change
      // the base: "Fuel Tanks (Booster)" is a fuel tank, "Reactors (Supplemental)"
      // is a reactor, "Habs [Deimos]" is a hab.
      private function typeFromTab():String
      {
         var key:String = baseCategory(this.tabName).toLowerCase();
         if(key == "ballistic" || key == "energy" || key == "electromagnetic" || key == "particle" || key == "missiles" || key == "missile") { return "Weapon"; }
         if(key == "habs" || key == "hab") { return "Hab"; }
         if(key == "weapons" || key == "weapon") { return "Weapon"; }
         if(key == "structural" || key == "structure") { return "Structural"; }
         if(key == "engines" || key == "engine") { return "Engine"; }
         if(key == "shields" || key == "shield") { return "Shield"; }
         if(key == "reactors" || key == "reactor") { return "Reactor"; }
         if(key == "cargo") { return "Cargo"; }
         if(key == "grav drives" || key == "grav drive") { return "Grav Drive"; }
         if(key == "cockpits" || key == "cockpit") { return "Cockpit"; }
         if(key == "fuel tanks" || key == "fuel tank") { return "Fuel Tank"; }
         if(key == "gear" || key == "landing gear") { return "Landing Gear"; }
         if(key == "equipment") { return "Equipment"; }
         if(key == "dockers" || key == "docker") { return "Docker"; }
         if(key == "bays" || key == "bay") { return "Bay"; }
         return "";
      }

      // The weapon class of the current tab, in the same words the maker file uses.
      // Energy is the laser tab. Electromagnetic is EM. Empty for every other tab,
      // so a fuel-tank subtype such as Booster does not become its own group.
      private function subtypeFromTab():String
      {
         var key:String = baseCategory(this.tabName).toLowerCase();
         if(key == "ballistic") { return "Ballistic"; }
         if(key == "energy") { return "Laser"; }
         if(key == "electromagnetic") { return "EM"; }
         if(key == "particle") { return "Particle"; }
         if(key == "missiles" || key == "missile") { return "Missile"; }
         var open:int = this.tabName.indexOf(" (");
         var close:int = this.tabName.indexOf(")");
         if(open > 0 && close > open + 2)
         {
            var word:String = this.tabName.substring(open + 2,close).toLowerCase();
            if(word == "ballistic") { return "Ballistic"; }
            if(word == "laser" || word == "energy") { return "Laser"; }
            if(word == "em" || word == "electromagnetic") { return "EM"; }
            if(word == "particle") { return "Particle"; }
            if(word == "missile" || word == "missiles") { return "Missile"; }
         }
         return "";
      }

      // A hab or weapon uses its room or weapon class. Anything else uses the type.
      private function kindOf(param1:Object):String
      {
         var cat:String = param1 != null && param1.category != null ? String(param1.category) : "";
         if(cat.length > 0) { return cat; }
         if(param1 != null && String(param1.maker) == "Unsorted") { return "Unsorted"; }
         var sub:String = param1 != null && param1.subtype != null ? String(param1.subtype) : "";
         if(sub.length > 0) { return sub; }
         var kind:String = param1 != null && param1.partType != null ? String(param1.partType) : "";
         if(kind.length > 0) { return kind; }
         return "Other";
      }

      // Purpose: take the plugin's once-per-open index.
      // Inputs: C rows (category order and names) and P rows (form id, maker).
      // Outputs: cats and makerByForm. Categories are used only when the current
      //    tab name agrees. Makers stay even when the category order does not.
      // Dependencies: FormatIndex in the plugin. Does not change the category tiles.
      internal function applyIndex(param1:String):void
      {
         if(param1 == null || param1.length == 0) { return; }
         // The plugin could not read the recipe list this visit. Without tiles
         // only the live neighbors are reachable, so walk once, unless a saved
         // ring is already loaded. The walk starts on the next part-list update
         // (onParts), not from here, so no category event is sent from this call.
         if(param1 == "F")
         {
            this.indexFailed = true;
            this.hsb.note("CATEGORIES index failed");
            return;
         }
         var makers:Object = {};
         var built:Object = {};
         var count:int = 0;
         var partCount:int = 0;
         var rows:Array = param1.split("\n");
         var i:int = 0;
         while(i < rows.length)
         {
            var bits:Array = String(rows[i]).split("\t");
            if(bits.length >= 6 && String(bits[0]) == "C")
            {
               var idx:int = int(bits[1]);
               if(idx >= 0 && idx < CAT_CAP)
               {
                  built[idx] = {"id":String(bits[3]),"name":String(bits[4]),"count":int(bits[5]),"raw":String(bits[4]),"locked":-1};
                  if(idx + 1 > count) { count = idx + 1; }
               }
            }
            else if(bits.length >= 3 && String(bits[0]) == "P")
            {
               var id:String = String(bits[1]);
               var maker:String = String(bits[2]);
               if(id.length > 0 && maker.length > 0)
               {
                  makers[id] = maker;
                  partCount++;
               }
            }
            i++;
         }
         if(count == 0 && partCount == 0) { return; }
         // Fill makers the file has not already named. Do not drop the file's entries.
         if(this.makerByForm == null) { this.makerByForm = {}; }
         if(partCount > 0)
         {
            var mk:String;
            for(mk in makers)
            {
               if(this.makerByForm[mk] == null) { this.makerByForm[mk] = makers[mk]; }
            }
         }
         if(count > 0)
         {
            // iCategoryIndex is the slot in whichever array the game built for
            // this open. It is not this list's index, so the numbers are not
            // sent as offsets. The names are the tiles, with a weapon class
            // parented to Weapons. Two labels stay two tiles.
            var models:Array = [];
            var m:int = 0;
            while(m < count && models.length < 96)
            {
               var row:Object = built[m];
               if(row != null && String(row.name).length > 0 && String(row.id).length > 0)
               {
                  var label:String = String(row.name);
                  models.push({"id":String(row.id),"name":label,"parent":this.weaponChildName(label) ? "Weapons" : ""});
               }
               m++;
            }
            if(models.length > 0)
            {
               this.modelTiles = models;
               this.modelReady = true;
               this.tileGen++;
               this.invalidate();
            }
            this.hsb.note("CATEGORIES index ignored n=" + count + " model=" + models.length);
         }
         if(this.rows != null && this.rows.length > 0)
         {
            this.assignMakers();
            this.rebuild();
            this.invalidate();
         }
      }

      // Purpose: the one-time walk when the recipe read failed.
      // Inputs: indexFailed, the saved-ring read (catsAsked), the open tab.
      // Outputs: startDiscovery once per visit, which shows the Scanning card
      //    and saves the walked ring to categories_user.txt through catsave
      //    (written on the job tick). No walk when the recipe tiles arrived,
      //    when a walked ring was read from that file, before the file reply
      //    is in, or in upgrade mode. Creating a category or assigning a part
      //    never calls this.
      // Dependencies: startDiscovery. Called from onParts only.
      // Author: Moragar. Last modified: 2026-12-06.
      private function startFallback():void
      {
         if(!this.indexFailed || this.fallbackTried || this.modelReady || this.upgrade || this.discover != null) { return; }
         if(this.jumpTab.length > 0) { return; }
         if(!this.catsAsked) { return; }
         if(this.liveRing != null && this.liveRing.walked == true) { this.fallbackTried = true; return; }
         if(this.tabName.length == 0 || this.catIndex < 0) { return; }
         this.startDiscovery();
         if(this.discover != null) { this.fallbackTried = true; }
      }

      // PartEntries names only the open tab and its two neighbors. Opening the grid
      // walks the active ring once so those names are known. A new neighbor on the
      // open tab is a different ring, so a finished short ring does not block the long one.
      private function startDiscovery():void
      {
         if(this.liveRing != null && this.liveRing.walked == true)
         {
            this.hsb.note("CATEGORIES menu total=" + this.menuNames.length);
            return;
         }
         if(this.upgrade || this.discover != null || this.tabName.length == 0 || this.catIndex < 0) { return; }
         // This visit owns the list. A later cache read must not replace a walk
         // that is already going or that just finished.
         this.catsAsked = true;
         this.discover = {"startName":this.tabName,"steps":0,"seen":"","left":false,"armed":false,"phase":"forward","dir":1,"trail":[this.tabName],"echoes":0};
         this.hsb.note("CATEGORIES read start");
         // The first step waits for the banner paint, so "Scanning parts..." is on
         // screen before the walk. A walk that finishes inside one callback never
         // had a paint of its own, which is why the first open showed nothing.
         this.invalidate();
      }

      // Purpose: the words shown while categories are stepping, and after a scan.
      // Inputs: none. Outputs: "Scanning parts..." while the walk runs. After it
      //    finishes, the player is told to close and reopen. A later open that
      //    uses the cache does not call this for a scan. Dependencies: discover.
      // Author: Moragar. Last modified: 2026-12-06.
      internal function scanLine():String
      {
         if(this.discover != null) { return "Scanning parts..."; }
         if(this.jumpTab.length > 0) { return "Opening " + this.jumpTab; }
         if(this.scanDone) { return "Scan complete. Close and reopen the ship builder to see every category."; }
         return "Opening category...";
      }

      // Purpose: true while a category walk should hide the part list and the preview.
      // Inputs: none. Outputs: true during the first-open scan. A category jump uses
      //    the same cover. Dependencies: discover, jumpTab, pending.
      // Author: Moragar. Last modified: 2026-12-06.
      internal function stepping():Boolean
      {
         return this.discover != null || this.jumpTab.length > 0 || this.pending >= 0;
      }

      // Purpose: cover the part list while categories step, so the list does not
      //    bounce through every tab. Inputs: width, pad, top. Outputs: one status
      //    line. Dependencies: scanLine. Not per frame; paint runs on a change.
      // Author: Moragar. Last modified: 2026-12-06.
      // Purpose: the scan sentence in a card above the parts list, inside the view.
      // Inputs: the panel width, the content pad, and the header's bottom.
      //    Outputs: the y where the list starts. Shown while a scan is moving,
      //    then with the completion sentence. A cache hit draws nothing.
      //    The card wraps the sentence and stays below the header, so it is
      //    not clipped by the 37px gap between the view and the panel.
      // Dependencies: scanLine, HsbKit.card. Not per frame.
      // Author: Moragar. Last modified: 2026-12-06.
      private function paintScanBanner(param1:Number, param2:Number, param3:Number):Number
      {
         var line:String = this.discover != null || this.scanDone ? this.scanLine() : this.jumpHint;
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
         if(this.discover != null && this.discover.armed != true)
         {
            this.discover.armed = true;
            this.changeCategory(1);
         }
         return y + h + 8;
      }

      // Purpose: drop the finished-scan sentence when the parts selector hides.
      // Inputs: none. Outputs: a later open that uses the cache draws no banner.
      //    A walk still in progress is left alone. Dependencies: scanDone.
      // Author: Moragar. Last modified: 2026-12-06.
      internal function dismissScan():void
      {
         if(this.discover != null) { return; }
         this.scanDone = false;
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

      // Purpose: load the learned tabs once, so a later open does not walk again.
      // Inputs: the plugin reply from "cats". Outputs: a walked ring when this
      //    tab is in that list. The live neighbor is not required to match: a
      //    settled Weapons tab says Ballistic while the stored ring says Antares.
      //    An empty reply means the file is not in memory yet, and the next part
      //    list asks again.
      // Dependencies: callDll. One call per visit, not per frame, and no file here.
      // Author: Moragar. Last modified: 2026-12-06.
      private function seedCategories():void
      {
         if(this.catsAsked || this.upgrade || this.discover != null) { return; }
         if(this.liveRing != null && this.liveRing.walked == true) { this.catsAsked = true; return; }
         var text:String = this.hsb.callDll("cats","");
         if(text == null || text.length == 0) { return; }
         this.catsAsked = true;
         if(text == "-") { return; }
         var tabs:Array = [];
         var customs:Array = [];
         var lines:Array = text.split("\n");
         var i:int = 0;
         while(i < lines.length)
         {
            var line:String = String(lines[i]);
            var cut:int = line.indexOf("\t");
            if(cut == 1)
            {
               var name:String = this.cleanCatName(line.substring(2));
               if(name.length > 0 && line.charAt(0) == "T" && tabs.length < 64) { tabs.push(name); }
               else if(name.length > 0 && line.charAt(0) == "C") { customs.push(name); }
            }
            i++;
         }
         this.customNames = customs;
         this.tileGen++;
         if(tabs.length < 2 || this.tabName.length == 0) { return; }
         // The 8-name weapon group contains Weapons, so a later open used to
         // treat it as the whole menu and never learn Habs. It is only the
         // child array. A list that also names Habs is the parent order.
         if(this.weaponGroupOnly(tabs))
         {
            this.hsb.note("CATEGORIES cache group n=" + tabs.length);
            return;
         }
         var at:int = -1;
         i = 0;
         while(i < tabs.length)
         {
            if(this.tabsMatch(this.tabName, String(tabs[i]))) { at = i; break; }
            i++;
         }
         if(at < 0) { return; }
         this.cachedParent = tabs;
         var ring:Object = {"walked":true,"nexts":{},"prevs":{}};
         i = 0;
         while(i < tabs.length)
         {
            var tab:String = String(tabs[i]);
            this.ensureMenu(tab);
            var nxt:String = String(tabs[(i + 1) % tabs.length]);
            ring.nexts[tab] = nxt;
            ring.prevs[nxt] = tab;
            i++;
         }
         this.menuRings.push(ring);
         this.liveRing = ring;
         this.catTotal = tabs.length;
         this.hsb.note("CATEGORIES cache n=" + tabs.length);
      }

      // Purpose: remember the walked tabs and any custom categories.
      // Inputs: the ring and customNames. Outputs: one "catsave" call. The plugin
      //    writes categories_user.txt on the job thread. makers.json is not written.
      // Dependencies: callDll. Not called per frame.
      // Author: Moragar. Last modified: 2026-12-06.
      private function saveCategories():void
      {
         var lines:String = "";
         var ring:Object = this.liveRing;
         var name:String = ring != null ? String(ring.walked == true ? this.tabName : "") : "";
         if(ring != null && ring.walked == true && this.tabName.length > 0)
         {
            var guard:int = 0;
            var start:String = this.tabName;
            name = start;
            while(name.length > 0 && guard < 64)
            {
               var clean:String = this.cleanCatName(name);
               if(clean.length > 0) { lines += "T\t" + clean + "\n"; }
               var nxt:* = ring.nexts[name];
               name = nxt != null ? String(nxt) : "";
               guard++;
               if(name == start) { break; }
            }
         }
         var i:int = 0;
         while(i < this.customNames.length)
         {
            var custom:String = this.cleanCatName(String(this.customNames[i]));
            if(custom.length > 0) { lines += "C\t" + custom + "\n"; }
            i++;
         }
         this.hsb.callDll("catsave",lines);
      }

      // Purpose: walk every category the game will show, in this one open.
      // Inputs: the latest PartEntries. Outputs: one ChangeModuleCategory, or
      //    the finished ring. The first open of the 0.2.0.0 session started on
      //    Weapons. Its next was Ballistic, so +1 walked Ballistic, Energy,
      //    Electromagnetic, Particle, Missiles, Equipment, Structural and back
      //    to Weapons. That return used to be saved as the whole ring (8 names).
      //    Grav Drives was not in it, so the next open walked again. A return
      //    with the same next is only the group. One step the other way is
      //    still this walk: a new name, or the same name with a different part
      //    count (Structural has 1 row in the group and 215 on the parent ring),
      //    means the parent ring is reachable, and the walk follows it back to
      //    the start. That parent ring is the one a Grav Drives open walks, and
      //    it includes the names a shared category plugin adds.
      // Dependencies: changeCategory, commitDiscovery. No file. Not per frame.
      // Author: Moragar. Last modified: 2026-12-06.
      private function stepDiscovery():void
      {
         if(this.discover == null) { return; }
         var start:String = String(this.discover.startName);
         // PartEntries can arrive again before the category event lands. That echo is
         // still the start tab. Count a step only after the name has changed.
         // Stopping on the first echo would record a one-tab ring.
         var liveNext:String = this.data != null ? this.cleanText(this.data.sNextCategoryName) : "";
         var phase:String = this.discover.phase != null ? String(this.discover.phase) : "forward";
         if(this.tabName == start)
         {
            if(this.discover.left != true)
            {
               // The backward probe already sent its step. A second list for the
               // start tab means that step did not move, so the forward loop is
               // the whole array the game is using.
               if(phase == "back")
               {
                  this.discover.echoes = int(this.discover.echoes) + 1;
                  if(int(this.discover.echoes) >= 2)
                  {
                     this.commitDiscovery(this.discover.forward as Array);
                     return;
                  }
               }
               this.discover.firstNext = liveNext;
               return;
            }
            // Weapons' own next is Ballistic, then the group returns to Weapons.
            // The parent ring's next is a different name. Only the same next
            // closes the forward walk. A different next is the parent ring, so keep going.
            var firstNext:String = String(this.discover.firstNext);
            if(phase == "forward" && firstNext.length > 0 && liveNext.length > 0 && !this.tabsMatch(liveNext, firstNext))
            {
               this.discover.seen = "";
            }
            else if(phase == "forward")
            {
               this.discover.phase = "back";
               this.discover.dir = -1;
               this.discover.left = false;
               this.discover.seen = "";
               this.discover.echoes = 0;
               this.discover.forward = this.discover.trail;
               this.discover.counts = this.discoveryCounts(this.discover.trail as Array);
               this.discover.trail = [start];
               this.changeCategory(-1);
               return;
            }
            else
            {
               var done:Array = phase == "parent" ? this.parentOrder(this.discover.trail as Array) : (this.discover.forward as Array);
               this.commitDiscovery(done);
               return;
            }
         }
         // A second list for the tab we just stepped to is not another category.
         if(this.tabName == String(this.discover.seen)) { return; }
         this.discover.seen = this.tabName;
         this.discover.left = true;
         this.discover.steps = int(this.discover.steps) + 1;
         if(int(this.discover.steps) > 64)
         {
            // The cap keeps a stuck walk from spinning. Keep the longer list.
            // A backward walk is stored in reverse, so turn it forward first.
            this.hsb.note("CATEGORIES read total=" + this.menuNames.length + " ring=-1");
            var chosen:Array = this.discover.trail as Array;
            if(phase == "parent") { chosen = this.parentOrder(chosen); }
            var forwardList:Array = this.discover.forward as Array;
            if(forwardList != null && (chosen == null || forwardList.length > chosen.length)) { chosen = forwardList; }
            this.commitDiscovery(chosen);
            return;
         }
         if(phase == "back")
         {
            var counts:Object = this.discover.counts;
            var prior:int = counts != null && counts[this.tabName] != null ? int(counts[this.tabName]) : -1;
            var node:Object = this.menuByName[this.tabName];
            var now:int = node != null ? int(node.count) : -1;
            // The same name with the same part count is the group, walked backward.
            // A different count is the parent category that shares the label.
            if(prior >= 0 && now == prior)
            {
               this.commitDiscovery(this.discover.forward as Array);
               return;
            }
            this.discover.phase = "parent";
            phase = "parent";
         }
         var trail:Array = this.discover.trail as Array;
         if(trail == null) { trail = []; this.discover.trail = trail; }
         if(this.tabName.length > 0 && trail.indexOf(this.tabName) < 0) { trail.push(this.tabName); }
         var dir:int = int(this.discover.dir);
         if(dir == 0) { dir = 1; }
         this.changeCategory(dir);
      }

      // Purpose: the part count of each name already walked, before a later list overwrites it.
      // Inputs: the names in walk order. Outputs: name to count. Dependencies: menuByName.
      // Author: Moragar. Last modified: 2026-12-06.
      private function discoveryCounts(param1:Array):Object
      {
         var out:Object = {};
         if(param1 == null) { return out; }
         var i:int = 0;
         while(i < param1.length)
         {
            var name:String = String(param1[i]);
            var node:Object = this.menuByName[name];
            out[name] = node != null ? int(node.count) : -1;
            i++;
         }
         return out;
      }

      // Purpose: turn a backward walk into the forward ring order.
      // Inputs: the start tab, then each category reached by -1. Outputs: the
      //    same categories with the start first and its next last in the walk.
      //    Weapons, Structural, Shields, ..., Antares becomes Weapons, Antares,
      //    ..., Shields, Structural. Dependencies: none.
      // Author: Moragar. Last modified: 2026-12-06.
      private function parentOrder(param1:Array):Array
      {
         var out:Array = [];
         if(param1 == null || param1.length == 0) { return out; }
         out.push(String(param1[0]));
         var i:int = param1.length - 1;
         while(i >= 1)
         {
            out.push(String(param1[i]));
            i--;
         }
         return out;
      }

      // Purpose: store the walked order as the ring and write it.
      // Inputs: category names in ring order, start first. Outputs: liveRing
      //    marked walked, one catsave, and the finished-scan banner. A list
      //    shorter than two names keeps whatever ring was already learned.
      // Dependencies: saveCategories. The file write stays on the job thread.
      // Author: Moragar. Last modified: 2026-12-06.
      private function commitDiscovery(param1:Array):void
      {
         var n:int = 0;
         // A walk that only saw the weapon group must not become the cache.
         // The parent tiles already came from the recipe list.
         if(this.weaponGroupOnly(param1))
         {
            this.hsb.note("CATEGORIES group kept n=" + param1.length);
            this.discover = null;
            this.invalidate();
            return;
         }
         if(param1 != null && param1.length >= 2)
         {
            var ring:Object = {"walked":true,"nexts":{},"prevs":{}};
            var i:int = 0;
            while(i < param1.length)
            {
               var tab:String = this.cleanCatName(String(param1[i]));
               if(tab.length > 0)
               {
                  this.ensureMenu(tab);
                  var nxt:String = this.cleanCatName(String(param1[(i + 1) % param1.length]));
                  if(nxt.length > 0 && nxt != tab)
                  {
                     ring.nexts[tab] = nxt;
                     ring.prevs[nxt] = tab;
                     n++;
                  }
               }
               i++;
            }
            this.menuRings.push(ring);
            this.liveRing = ring;
            this.catTotal = n;
            // The walked order is the game's parent order for offsets.
            var order:Array = [];
            i = 0;
            while(i < param1.length)
            {
               var walkedName:String = this.cleanCatName(String(param1[i]));
               if(walkedName.length > 0 && order.indexOf(walkedName) < 0) { order.push(walkedName); }
               i++;
            }
            if(order.length >= 2) { this.cachedParent = order; }
         }
         else if(this.liveRing != null) { this.liveRing.walked = true; }
         this.hsb.note("CATEGORIES read total=" + this.menuNames.length + " ring=" + n);
         this.discover = null;
         this.scanDone = true;
         this.tileGen++;
         this.saveCategories();
         this.invalidate();
      }

      // Purpose: remember one menu tab and the neighbor the provider named.
      // Inputs: the display name, the part count when this tab is open (-1 for a
      //    neighbor), the next name, the previous name, and how many rows are locked.
      // Outputs: menuNames, menuByName, and one ring for this neighbor pair. A name
      //    already stored is not duplicated. A different next link is a new ring, so
      //    the filtered ring does not overwrite the full ring. Dependencies: PartEntries.
      //    No file and no form.
      private function learnMenu(param1:String, param2:int, param3:String, param4:String, param5:int):void
      {
         if(param1 == null || param1.length == 0) { return; }
         var node:Object = this.ensureMenu(param1);
         if(param2 >= 0) { node.count = param2; }
         if(param5 >= 0) { node.locked = param5; }
         var nextName:String = param3 != null ? param3 : "";
         var prevName:String = param4 != null ? param4 : "";
         if(param2 >= 0)
         {
            node.liveNext = nextName;
            node.livePrev = prevName;
         }
         // A finished walk owns the ring. A later neighbor, such as the weapon
         // group that follows Weapons, must not start another walk.
         if(this.liveRing != null && this.liveRing.walked == true) { return; }
         if(nextName.length == 0 && prevName.length == 0)
         {
            this.catTotal = this.menuNames.length;
            return;
         }
         if(nextName.length > 0) { this.ensureMenu(nextName); }
         if(prevName.length > 0) { this.ensureMenu(prevName); }
         var ring:Object = this.ringFor(param1, nextName, prevName);
         if(nextName.length > 0 && nextName != param1)
         {
            if(ring.nexts[param1] == null || String(ring.nexts[param1]) == nextName) { ring.nexts[param1] = nextName; }
            if(ring.prevs[nextName] == null) { ring.prevs[nextName] = param1; }
         }
         if(prevName.length > 0 && prevName != param1)
         {
            if(ring.prevs[param1] == null || String(ring.prevs[param1]) == prevName) { ring.prevs[param1] = prevName; }
            if(ring.nexts[prevName] == null) { ring.nexts[prevName] = param1; }
         }
         if(param2 >= 0) { this.liveRing = ring; }
         this.catTotal = this.menuNames.length;
      }

      // The ring is the neighbor pair, not the tab name. A ring that already has this
      // name keeps it when the next link agrees. A different next link is a new ring.
      // A name the ring does not have yet joins the ring that already points at it.
      private function ringFor(param1:String, param2:String, param3:String):Object
      {
         var i:int = 0;
         while(i < this.menuRings.length)
         {
            var ring:Object = this.menuRings[i];
            var knownNext:String = ring.nexts[param1] != null ? String(ring.nexts[param1]) : "";
            var knownPrev:String = ring.prevs[param1] != null ? String(ring.prevs[param1]) : "";
            var has:Boolean = ring.nexts[param1] != null || ring.prevs[param1] != null;
            if(has)
            {
               if(param2.length > 0 && knownNext.length > 0 && knownNext != param2) { i++; continue; }
               if(param3.length > 0 && knownPrev.length > 0 && knownPrev != param3) { i++; continue; }
               // A finished ring does not grow a new neighbor. That neighbor is another ring.
               if(ring.walked == true && ((param2.length > 0 && knownNext.length == 0) || (param3.length > 0 && knownPrev.length == 0))) { i++; continue; }
               return ring;
            }
            if(param3.length > 0 && ring.nexts[param3] != null && String(ring.nexts[param3]) == param1) { return ring; }
            if(param2.length > 0 && ring.prevs[param2] != null && String(ring.prevs[param2]) == param1) { return ring; }
            i++;
         }
         var fresh:Object = {"walked":false,"nexts":{},"prevs":{}};
         this.menuRings.push(fresh);
         return fresh;
      }

      private function ensureMenu(param1:String):Object
      {
         var node:Object = this.menuByName[param1];
         if(node != null) { return node; }
         node = {"name":param1,"count":-1,"liveNext":"","livePrev":"","locked":-1};
         this.menuByName[param1] = node;
         this.menuNames.push(param1);
         return node;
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
         if(this.findAll && this.findPool() > 0)
         {
            return "No matches for \u201C" + shown + "\u201D in any category";
         }
         var cat:String = this.tabName.length > 0 ? this.tabName.toUpperCase() : "this category";
         return "No matches for \u201C" + shown + "\u201D in " + cat;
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
      //    tab with one category event and places it there.
      // Dependencies: poolRow, askPoolMakers. Not per keystroke: after the typing pause.
      // Author: Moragar. Last modified: 2026-12-07.
      private function rebuildFind():void
      {
         var needle:String = this.findShown.toLowerCase();
         var hits:Array = [];
         var named:Object = {};
         var i:int = 0;
         if(this.partCacheN > 0) { this.askPoolMakers(); }
         var t:int = 0;
         var ids:Object = {};
         while(t < this.partCacheTabs.length && hits.length < 48)
         {
            var cacheTab:String = String(this.partCacheTabs[t]);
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
                     // The group is where Horizon lists it: a moved part under its new category.
                     if(String(hit.category).length == 0) { hit.category = cacheTab; }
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
               hits.push({"id":"find:" + i,"name":name,"maker":maker,"category":String(src.tab),"findTab":String(src.tab),"findName":name,"order":i,"size":"","partType":"","subtype":"","stat1":NaN,"variants":0,"disabled":false,"key":name.toLowerCase()});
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
            hits.push({"id":"find:s" + s,"name":String(seen.name),"maker":seenMaker,"category":String(seen.tab),"findTab":String(seen.tab),"findName":String(seen.name),"order":100000 + s,"size":"","partType":"","subtype":"","stat1":NaN,"variants":0,"disabled":false,"key":seenKey});
            s++;
         }
         this.hsb.note("FIND every category saved=" + this.partCacheN + " list=" + (this.catalog != null ? this.catalog.length : 0) + " seen=" + this.seenCount + " hits=" + hits.length);
         var out:Array = [];
         var order:Array = [];
         var names:Array = [];
         var by:Object = {};
         i = 0;
         while(i < hits.length)
         {
            var label:String = String(hits[i].category);
            if(by[label] == null) { by[label] = []; names.push(label); }
            (by[label] as Array).push(hits[i]);
            i++;
         }
         var g:int = 0;
         while(g < names.length)
         {
            var catName:String = String(names[g]);
            var parts:Array = by[catName] as Array;
            out.push({"type":"group","key":"f:" + catName,"label":catName,"rows":parts,"open":true,"depth":0});
            var r:int = 0;
            while(r < parts.length)
            {
               order.push(parts[r]);
               out.push({"type":"leaf","row":parts[r],"depth":1,"short":String(parts[r].name)});
               r++;
            }
            g++;
         }
         this.shownRows = hits;
         this.flat = out;
         this.leaves = order;
      }

      private function jumpFind(param1:String):void
      {
         var i:int = 0;
         while(i < this.leaves.length)
         {
            if(String(this.leaves[i].id) == param1)
            {
               var formId:String = this.leaves[i].formId != null ? String(this.leaves[i].formId) : "";
               this.beginJump(String(this.leaves[i].findTab), String(this.leaves[i].findName), formId, this.leaves[i].findOnly != true);
               return;
            }
            i++;
         }
      }

      private function beginJump(param1:String, param2:String, param3:String = "", param4:Boolean = false):void
      {
         if(param1 == null || param1.length == 0) { return; }
         // The maker list names a base tab ("Habs"). The jump needs one exact tile.
         var tab:String = this.resolveTab(param1, param2);
         this.clearJump();
         this.browseTab = "";
         this.browseNote = "";
         this.jumpFormId = param3 != null ? param3 : "";
         this.landFormId = this.jumpFormId;
         this.landPlace = param4 && this.jumpFormId.length > 0;
         this.jumpTab = tab;
         this.jumpName = param2 != null ? param2 : "";
         this.jumpFrom = this.tabName;
         this.jumpFromIdx = this.catIndex;
         this.jumpHint = "";
         this.jumpDir = 1;
         this.findText = "";
         this.findShown = "";
         this.findWait = 0;
         this.findOn = false;
         this.hsb.endText(this);
         // The open tab is the resolved tile: stay and select. There is no offset to send.
         // resolveTab only returns the open tab for a base match when the part is here.
         if(this.tabName == tab)
         {
            this.landName = this.jumpName;
            this.clearJump();
            this.rebuild();
            this.selectLanded();
            this.invalidate();
            return;
         }
         // One offset on the live ring, or the hint. Nothing sent leaves no jump behind.
         if(!this.jumpStep()) { this.rebuild(); this.invalidate(); }
      }

      // Purpose: the exact tile a search hit lives on.
      // Inputs: the maker list's tab and the part name. Outputs: the tab this
      //    visit listed the part on, else the maker tab when it is a tile, else
      //    the open tab or a live neighbor whose base agrees, else the first
      //    tile whose base agrees ("Habs" finds "Habs (Misc)"), else the input.
      // Dependencies: tabByPart, gridTiles, baseCategory, sameCategory.
      // Author: Moragar. Last modified: 2026-12-06.
      private function resolveTab(param1:String, param2:String):String
      {
         var key:String = param2 != null && param2.length > 0 ? this.cleanText(param2).toLowerCase() : "";
         var listed:* = key.length > 0 ? this.tabByPart[key] : null;
         if(listed != null && String(listed).length > 0) { return String(listed); }
         var tiles:Array = this.gridTiles();
         var i:int = 0;
         while(i < tiles.length)
         {
            if(tiles[i].custom != true && String(tiles[i].name) == param1) { return param1; }
            i++;
         }
         var liveNext:String = this.data != null ? this.menuTab(this.data.sNextCategoryName) : "";
         var livePrev:String = this.data != null ? this.menuTab(this.data.sPrevCategoryName) : "";
         if(this.tabName.length > 0 && sameCategory(this.tabName, param1) && (key.length == 0 || this.partHere(param2))) { return this.tabName; }
         if(liveNext.length > 0 && sameCategory(liveNext, param1) && baseCategory(liveNext) == baseCategory(param1)) { return liveNext; }
         if(livePrev.length > 0 && sameCategory(livePrev, param1) && baseCategory(livePrev) == baseCategory(param1)) { return livePrev; }
         i = 0;
         while(i < tiles.length)
         {
            var name:String = String(tiles[i].name);
            if(tiles[i].custom != true && baseCategory(name) == baseCategory(param1)) { return name; }
            i++;
         }
         i = 0;
         while(i < tiles.length)
         {
            if(tiles[i].custom != true && sameCategory(String(tiles[i].name), param1)) { return String(tiles[i].name); }
            i++;
         }
         return param1;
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

      private function selectLanded():void
      {
         var formId:String = this.landFormId;
         var place:Boolean = this.landPlace;
         this.landFormId = "";
         this.landPlace = false;
         if(this.landName.length == 0) { return; }
         var want:String = this.cleanText(this.landName).toLowerCase();
         var hit:String = "";
         var i:int = 0;
         while(i < this.rows.length)
         {
            if((formId.length > 0 && String(this.rows[i].id) == formId) || (hit.length == 0 && String(this.rows[i].key) == want))
            {
               hit = String(this.rows[i].id);
               if(formId.length == 0 || hit == formId) { break; }
            }
            i++;
         }
         var landed:String = this.cleanText(this.landName);
         this.landName = "";
         if(hit.length > 0)
         {
            this.selectPart(hit);
            this.ensureVisible(hit);
            // A saved row click places the part, as a click on a game row does.
            if(place) { this.placePart(hit); }
         }
         // The tab opened but the game left this part out for the selected module.
         else if(place) { this.placeSaved(formId,landed); }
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
         // A key before the game named a part placed by id: it was not placed.
         this.settlePlace(null);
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
         if(param1 == "del") { this.findText = ""; this.findShown = ""; this.findWait = 0; this.afterFilter(); return true; }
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
         var tiles:Array = this.gridTiles();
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
            if(this.discover == null && this.gridFocus < tiles.length) { this.pickName(String(tiles[this.gridFocus].id)); }
            return true;
         }
         return false;
      }

      // The tile of the open category, -1 when the ring has not shown it yet.
      private function gridActive():int
      {
         var tiles:Array = this.gridTiles();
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

      override internal function onHover(param1:Number, param2:Number):void
      {
         if(param1 < 0)
         {
            this.hoverId = "";
            return;
         }
         var hit:Object = this.hitAt(param1,param2);
         var id:String = hit != null && String(hit.id) == "leaf" ? String(hit.data) : "";
         if(id != this.hoverId)
         {
            this.hoverId = id;
            this.hoverAt = this.hsb.frame();
            // Keep the settle until the dwell is due (DWELL_FRAMES steps of 1/60 s, plus two).
            if(id.length > 0) { this.hsb.holdFor(int((DWELL_FRAMES + 2) * 1000 / 60)); }
         }
      }

      override internal function onWheel(param1:Number, param2:Number, param3:Number):void
      {
         if(this.grid)
         {
            var tiles:Array = this.gridTiles();
            var rows:int = int(Math.ceil(tiles.length / GRID_COLS));
            var maxScroll:int = rows > this.gridVis ? rows - this.gridVis : 0;
            this.scroll = HorizonShipBuilder.clampInt(this.scroll - int(param1),0,maxScroll);
         }
         else { this.scroll = HorizonShipBuilder.clampInt(this.scroll - int(param1) * 3,0,this.lastStart()); }
         this.invalidate();
      }

      override internal function onAct(param1:String, param2:*):void
      {
         // A click before the game named a part placed by id: it was not placed.
         this.settlePlace(null);
         if(this.discover != null && param1 != "collapse" && param1 != "grid") { return; }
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
               this.pickName(String(stepTile.id));
               break;
            case "scope":
               // The category title switches Find between this tab and every category.
               this.findAll = !this.findAll;
               this.rebuild();
               this.invalidate();
               break;
            case "grid":
               this.grid = !this.grid;
               this.makerChip = "";
               this.gridFocus = -1;
               this.afterFilter();
               break;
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
               this.pickName(String(param2));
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
               this.open[String(param2)] = this.open[String(param2)] != true;
               this.rebuild();
               this.invalidate();
               break;
            case "leaf":
               if(String(param2).indexOf("find:") == 0) { this.jumpFind(String(param2)); }
               else { this.placePart(String(param2)); }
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

      private function pickName(param1:String):void
      {
         this.grid = false;
         this.gridFocus = -1;
         this.makerChip = "";
         this.jumpName = "";
         this.jumpFrom = this.tabName;
         this.jumpFromIdx = this.catIndex;
         this.jumpHint = "";
         this.jumpDir = 1;
         var target:String = this.tileName(param1);
         this.browseNote = "";
         // Exact name. A Habs pill still groups the bracketed tabs; the jump does not.
         if(this.tabName == target)
         {
            this.browseTab = "";
            this.clearJump();
            this.afterFilter();
            return;
         }
         // A tab the game has shown before opens from the saved list at once, with no
         // category change. Picking one of its parts makes the one change it needs.
         this.askPartCache();
         if(this.savedCount(target) > 0)
         {
            this.browseTo(target,"");
            return;
         }
         this.browseTab = "";
         this.clearJump();
         this.jumpTab = target;
         this.jumpId = param1;
         this.jumpBrowse = true;
         // One offset on the live ring. Nothing sent leaves no jump behind, and a
         // tab that is not on the live ring shows the hint instead.
         if(!this.jumpStep()) { this.invalidate(); }
      }

      // Purpose: how far the live level is from the open tab to the clicked tile.
      // Inputs: a tile id or an exact name. Outputs: one signed offset, or 0
      //    when the target is on the other level. The game adds the offset to
      //    iCategoryIndex of the array it built. A parent offset sent while
      //    Weapons' next is Ballistic wraps inside the weapon group, where
      //    Habs is not a name, so that offset is not sent; jumpStep leaves the
      //    group first. The live neighbor wins when it is the exact target.
      //    SameCategory is not used.
      // Dependencies: targetLevel, activeLevel, levelOffset. Does not send.
      // Author: Moragar. Last modified: 2026-12-06.
      private function categoryOffset(param1:String):int
      {
         var target:String = this.tileName(param1);
         var liveNext:String = this.data != null ? this.menuTab(this.data.sNextCategoryName) : "";
         var livePrev:String = this.data != null ? this.menuTab(this.data.sPrevCategoryName) : "";
         var active:String = this.activeLevel(this.tabName, liveNext, livePrev);
         var level:String = this.targetLevel(target, active);
         if(liveNext.length > 0 && liveNext == target) { return 1; }
         if(livePrev.length > 0 && livePrev == target) { return -1; }
         if(level != active) { return 0; }
         return this.levelOffset(level, target);
      }

      // Purpose: which array holds a target. Inputs: the exact name and the
      //    live level. Outputs: "parent" or "child". A name on both arrays
      //    (Weapons, Equipment, Structural) is on the live one.
      // Dependencies: parentNames, childNames.
      // Author: Moragar. Last modified: 2026-12-06.
      private function targetLevel(param1:String, param2:String):String
      {
         var onParent:Boolean = this.onRing(this.parentNames(), param1);
         var onChild:Boolean = this.onRing(this.childNames(), param1);
         if(onParent && !onChild) { return "parent"; }
         if(onChild && !onParent) { return "child"; }
         return param2;
      }

      // Purpose: the offset from the open tab to a name on one array.
      // Inputs: the level and the exact name. Outputs: the game's own index
      //    difference when PartEntries already reported both names on that
      //    array (iCategoryIndex), else the step along the known order.
      //    The reported index wins, so an extra or misordered recipe name does
      //    not shift a correction.
      // Dependencies: idxParent, idxChild, exactOffset. Does not send.
      // Author: Moragar. Last modified: 2026-12-06.
      private function levelOffset(param1:String, param2:String):int
      {
         var map:Object = param1 == "child" ? this.idxChild : this.idxParent;
         var here:* = map[this.tabName];
         var there:* = map[param2];
         if(here != null && there != null && int(here) == this.catIndex && this.catIndex >= 0)
         {
            return int(there) - this.catIndex;
         }
         return this.exactOffset(param1 == "child" ? this.childNames() : this.parentNames(), this.tabName, param2);
      }

      // Purpose: record the game's index for the open tab and its neighbors.
      // Inputs: the open name, the live next and previous names, iCategoryIndex.
      // Outputs: one entry per name on the live array's map. The open name is
      //    exact. A neighbor is index plus or minus one, which is the same step
      //    the game takes, and does not replace a landed index.
      // Dependencies: activeLevel, stillInGroup. Called once per PartEntries.
      // Author: Moragar. Last modified: 2026-12-06.
      private function noteIndex(param1:String, param2:String, param3:String, param4:int):void
      {
         if(param1.length == 0 || param4 < 0) { return; }
         var level:String = this.activeLevel(param1, param2, param3);
         var map:Object = level == "child" ? this.idxChild : this.idxParent;
         var landed:String = level + "\t" + param1;
         // A stored index for a tab we already landed on that differs from the reported one
         // means the game rebuilt this ring: start this level's maps over.
         if(this.idxLanded[landed] == true && map[param1] != undefined && int(map[param1]) != param4)
         {
            var keep:Object = {};
            var key:String;
            for(key in this.idxLanded)
            {
               if(key.indexOf(level + "\t") != 0) { keep[key] = true; }
            }
            this.idxLanded = keep;
            map = {};
            if(level == "child") { this.idxChild = map; }
            else { this.idxParent = map; }
         }
         map[param1] = param4;
         this.idxLanded[landed] = true;
         if(param2.length > 0 && param2 != param1 && this.idxLanded[level + "\t" + param2] != true) { map[param2] = param4 + 1; }
         if(param3.length > 0 && param3 != param1 && this.idxLanded[level + "\t" + param3] != true) { map[param3] = param4 - 1; }
      }

      // Purpose: Ballistic, Energy, Electromagnetic, Particle, and Missiles
      //    are children of Weapons. The recipe keyword's weapon class is the
      //    same set. Inputs: a display name. Outputs: true for those five.
      // Dependencies: none.
      // Author: Moragar. Last modified: 2026-12-06.
      private function weaponChildName(param1:String):Boolean
      {
         return param1 == "Ballistic" || param1 == "Energy" || param1 == "Electromagnetic" || param1 == "Particle" || param1 == "Missiles";
      }

      // Purpose: the weapon group's order, the array the game builds when
      //    Weapons' next is Ballistic. Inputs: none. Outputs: the eight names
      //    the walk saw: Weapons, the five classes, Equipment, Structural.
      //    Equipment and Structural are on the parent array too.
      // Dependencies: none.
      // Author: Moragar. Last modified: 2026-12-06.
      private function childNames():Array
      {
         return ["Weapons","Ballistic","Energy","Electromagnetic","Particle","Missiles","Equipment","Structural"];
      }

      // Purpose: the parent array's order. A walked menu list that is more
      //    than the weapon group wins, because that order is the game's.
      //    Otherwise the recipe-list order, weapon classes included (the game's
      //    ring is the category list in order, filtered to what fits the
      //    selection; a probe log showed Equipment 0, Structural 1, Weapons 2,
      //    ..., Ballistic 5 ... Missiles 9 on one ring), plus names PartEntries
      //    reported, placed beside their learned neighbor ("Habs [Deimos]").
      // Inputs: none. Outputs: exact names. Dependencies: cachedParent,
      //    modelTiles, mergeLearned.
      // Author: Moragar. Last modified: 2026-12-06.
      private function parentNames():Array
      {
         if(this.cachedParent != null && this.cachedParent.length >= 2) { return this.cachedParent; }
         var out:Array = [];
         var i:int = 0;
         while(i < this.modelTiles.length)
         {
            var name:String = String(this.modelTiles[i].name);
            if(name.length > 0 && out.indexOf(name) < 0) { out.push(name); }
            i++;
         }
         this.mergeLearned(out);
         return out;
      }

      // Purpose: put menu names the recipe list does not have onto the parent
      //    order, at the neighbor PartEntries reported. The recipe read drops a
      //    bracketed label such as "Habs [Deimos]", so this is how that tab
      //    becomes a target. Inputs: the order so far. Outputs: the same array
      //    with each placeable learned name inserted. A name with no known
      //    neighbor on the order is left out, rather than guessed.
      // Dependencies: menuNames, menuByName, menuRings. No file.
      // Author: Moragar. Last modified: 2026-12-06.
      private function mergeLearned(param1:Array):void
      {
         var pass:int = 0;
         var added:Boolean = true;
         while(added && pass < 4)
         {
            added = false;
            var i:int = 0;
            while(i < this.menuNames.length && param1.length < 96)
            {
               var name:String = String(this.menuNames[i]);
               if(name.length > 0 && param1.indexOf(name) < 0 && !this.isCustom(name))
               {
                  var prev:String = this.learnedLink(name, false);
                  var at:int = prev.length > 0 ? param1.indexOf(prev) : -1;
                  if(at >= 0) { param1.splice(at + 1, 0, name); added = true; }
                  else
                  {
                     var next:String = this.learnedLink(name, true);
                     at = next.length > 0 ? param1.indexOf(next) : -1;
                     if(at >= 0) { param1.splice(at, 0, name); added = true; }
                  }
               }
               i++;
            }
            pass++;
         }
      }

      // Purpose: the neighbor PartEntries reported for a name.
      // Inputs: the name and true for next, false for previous. Outputs: the
      //    open tab's own live link first, then any ring's link, else "".
      //    A weapon class is not returned, so the group does not place a name.
      // Dependencies: menuByName, menuRings.
      // Author: Moragar. Last modified: 2026-12-06.
      private function learnedLink(param1:String, param2:Boolean):String
      {
         var node:Object = this.menuByName[param1];
         var own:String = node != null ? String(param2 ? node.liveNext : node.livePrev) : "";
         if(own.length > 0 && !this.weaponChildName(own)) { return own; }
         var i:int = 0;
         while(i < this.menuRings.length)
         {
            var ring:Object = this.menuRings[i];
            var got:* = param2 ? ring.nexts[param1] : ring.prevs[param1];
            if(got != null && String(got).length > 0 && !this.weaponChildName(String(got))) { return String(got); }
            i++;
         }
         return "";
      }

      // Purpose: true when a saved list is only the weapon group.
      // Inputs: category names. Outputs: true when Habs is absent and every
      //    name is Weapons, a weapon class, Equipment, or Structural.
      // Dependencies: weaponChildName.
      // Author: Moragar. Last modified: 2026-12-06.
      private function weaponGroupOnly(param1:Array):Boolean
      {
         if(param1 == null || param1.length < 2) { return false; }
         var i:int = 0;
         while(i < param1.length)
         {
            var name:String = String(param1[i]);
            if(name != "Weapons" && name != "Equipment" && name != "Structural" && !this.weaponChildName(name)) { return false; }
            i++;
         }
         return true;
      }

      private function onRing(param1:Array, param2:String):Boolean
      {
         var i:int = 0;
         while(i < param1.length)
         {
            if(String(param1[i]) == param2) { return true; }
            i++;
         }
         return false;
      }

      private function ringNext(param1:Array, param2:String):String
      {
         var i:int = 0;
         while(i < param1.length)
         {
            if(String(param1[i]) == param2) { return String(param1[(i + 1) % param1.length]); }
            i++;
         }
         return "";
      }

      private function ringPrev(param1:Array, param2:String):String
      {
         var i:int = 0;
         while(i < param1.length)
         {
            if(String(param1[i]) == param2) { return String(param1[(i - 1 + param1.length) % param1.length]); }
            i++;
         }
         return "";
      }

      // Purpose: which array is live. Weapons' next of Ballistic is the child
      //    array. When both arrays share the next name, the level already
      //    observed this open wins, so a weapon class does not pick up a
      //    parent offset inside the group.
      //    Weapons, Equipment and Structural are on both arrays, so the next name
      //    alone cannot say which one is open. The previous name too: the group's
      //    Structural follows Equipment, the main list's follows another tab.
      // Inputs: the open name and the live next and previous names. Outputs:
      //    "child" or "parent". Dependencies: childNames, parentNames, levelNow,
      //    stillInGroup.
      // Author: Moragar. Last modified: 2026-12-06.
      private function activeLevel(param1:String, param2:String, param3:String = ""):String
      {
         if((param1 == "Weapons" || param1 == "Equipment" || param1 == "Structural") && (param2.length > 0 || param3.length > 0))
         {
            return this.stillInGroup(param1,param2,param3) ? "child" : "parent";
         }
         var childNext:String = this.ringNext(this.childNames(), param1);
         var parentNext:String = this.ringNext(this.parentNames(), param1);
         if(param2.length > 0 && childNext.length > 0 && param2 == childNext && param2 != parentNext) { return "child"; }
         if(param2.length > 0 && parentNext.length > 0 && param2 == parentNext && param2 != childNext) { return "parent"; }
         if(this.levelNow == "child" || this.levelNow == "parent") { return this.levelNow; }
         if(parentNext.length > 0 && (childNext.length == 0 || param2 == parentNext))
         {
            if(!this.weaponChildName(param1) || param2 == parentNext) { return "parent"; }
         }
         if(childNext.length > 0 && parentNext.length == 0) { return "child"; }
         if(this.weaponChildName(param1)) { return "child"; }
         return "parent";
      }

      // Purpose: remember a clear signal of which array this open is using.
      // Inputs: the open name and the live next and previous. A parent tab other than
      //    Weapons, Equipment, or Structural means the parent array. Weapons
      //    whose next is Ballistic means the weapon group. A weapon class
      //    does not overwrite that.
      // Dependencies: activeLevel's neighbor test, duplicated here so a
      //    parent-only name is recorded even when the next names agree.
      // Author: Moragar. Last modified: 2026-12-06.
      private function noteLevel(param1:String, param2:String, param3:String = ""):void
      {
         if((param1 == "Weapons" || param1 == "Equipment" || param1 == "Structural") && (param2.length > 0 || param3.length > 0))
         {
            this.levelNow = this.stillInGroup(param1,param2,param3) ? "child" : "parent";
            return;
         }
         var childNext:String = this.ringNext(this.childNames(), param1);
         var parentNext:String = this.ringNext(this.parentNames(), param1);
         if(param2.length > 0 && childNext.length > 0 && param2 == childNext && param2 != parentNext) { this.levelNow = "child"; return; }
         if(param2.length > 0 && parentNext.length > 0 && param2 == parentNext && param2 != childNext) { this.levelNow = "parent"; return; }
         if(param1.length > 0 && !this.weaponChildName(param1) && param1 != "Weapons" && param1 != "Equipment" && param1 != "Structural")
         {
            this.levelNow = "parent";
         }
      }

      private function exactOffset(param1:Array, param2:String, param3:String):int
      {
         var from:int = -1;
         var to:int = -1;
         var i:int = 0;
         while(i < param1.length)
         {
            if(from < 0 && String(param1[i]) == param2) { from = i; }
            if(to < 0 && String(param1[i]) == param3) { to = i; }
            i++;
         }
         if(from < 0 || to < 0 || param1.length == 0) { return 0; }
         var n:int = param1.length;
         var fwd:int = (to - from + n) % n;
         if(fwd == 0) { return 0; }
         return fwd <= n / 2 ? fwd : fwd - n;
      }

      // Purpose: the exact name for a tile id. Inputs: an editor id, a
      //    "name:" id, or a display name. Outputs: the display name. Two ids
      //    never collapse through SameCategory.
      // Dependencies: modelTiles.
      // Author: Moragar. Last modified: 2026-12-06.
      private function tileName(param1:String):String
      {
         var i:int = 0;
         while(i < this.modelTiles.length)
         {
            if(String(this.modelTiles[i].id) == param1) { return String(this.modelTiles[i].name); }
            i++;
         }
         if(param1.indexOf("name:") == 0) { return param1.substring(5); }
         return param1;
      }

      private function ringOrder(param1:Object):Array
      {
         var out:Array = [];
         if(param1 == null) { return out; }
         var start:String = param1.nexts[this.tabName] != null ? this.tabName : "";
         if(start.length == 0)
         {
            var key:String;
            for(key in param1.nexts) { start = key; break; }
         }
         var name:String = start;
         var guard:int = 0;
         while(name.length > 0 && guard < 64)
         {
            out.push(name);
            var nxt:* = param1.nexts[name];
            name = nxt != null ? String(nxt) : "";
            guard++;
            if(name == start) { break; }
         }
         return out;
      }

      private function ringAt(param1:Array, param2:String):int
      {
         var i:int = 0;
         while(i < param1.length)
         {
            if(String(param1[i]) == param2) { return i; }
            i++;
         }
         return -1;
      }

      private function pick(param1:int):void
      {
         this.goCategory(param1);
         this.grid = false;
         this.gridFocus = -1;
         this.makerChip = "";
         // Back to the parts list in its own grouping (the overlay showed no rows).
         this.afterFilter();
      }

      // Purpose: switch the list to Flight Check's read-only view (mockup 13) or back.
      // Inputs: param1, true while Flight Check is open. Outputs: none; repaints on a change.
      // Dependencies: endFind, closeGrid, rebuild, refeed. Typing and the category grid end,
      //    since neither may change the list while Flight Check is reading it. On the way out the
      //    game has already refilled its hidden list in game order (PartEntries, then the
      //    palette's Update) while this list was still read-only, so the rows are rebuilt with
      //    their groups and fed again: a hover or click picks parts by Horizon's order.
      internal function setReadOnly(param1:Boolean):void
      {
         if(this.readOnly == param1) { return; }
         this.readOnly = param1;
         if(param1)
         {
            this.clearLoading();
            this.endFind("read only");
            this.closeGrid();
         }
         else
         {
            this.rebuild();
            this.refeed();
            this.ensureVisible(this.selId);
         }
         this.invalidate();
      }

      // The hub treats the open category grid like a popup: it captures keys and the pad, and
      // ESC, B or a press outside the browser closes it without picking a category.
      internal function get gridOpen():Boolean
      {
         return this.grid;
      }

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

      // Purpose: save one batch of assignments and regroup once.
      // Inputs: lines the movie built, "id maker type subtype category name flags".
      // Outputs: true when the plugin stored at least one. The file write happens later,
      //    on the job thread. Only the form ids the plugin returns are updated here.
      internal function saveAssign(param1:Array):Boolean
      {
         if(param1 == null || param1.length == 0) { return false; }
         var back:String = this.hsb.callDll("assign", param1.join("\n"));
         if(back == null || back.indexOf("ok") != 0) { return false; }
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
         this.assignMakers();
         this.tileGen++;
         // The moved part leaves this list, so the game list is fed again in the same
         // order; a later click or Assign then names the part it shows.
         this.rebuild();
         this.refeed();
         this.invalidate();
         if(this.selId.length > 0) { this.ensureVisible(this.selId); }
         return true;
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
         else { this.setSort(param1,param1 == "value" || param1 == "mass" || param1 == this.statId); }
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
         items.push({"label":"Name","id":"sort","data":"name","on":this.sortCol == "name"});
         var self:HsbBrowser = this;
         var menu:HsbDialog = HsbDialog.menu(this.kit,this.hsb,"SORT",items,function(param1:String, param2:*):void
         {
            if(String(param2) == "" || String(param2) == "name") { self.setSort(String(param2),false); }
            else { self.sortBy(String(param2)); }
         });
         this.popBelow(menu,"sort");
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
         var menu:HsbDialog = HsbDialog.menu(this.kit,this.hsb,"MAKER",items,function(param1:String, param2:*):void
         {
            self.makerChip = String(param2);
            self.afterFilter();
         });
         this.popBelow(menu,"makermore");
      }

      private function openMore():void
      {
         var items:Array = [];
         var list:Array = this.hsb.pills.forTab(this.tabId);
         var i:int = 0;
         while(i < list.length)
         {
            var p:Object = list[i];
            if(p.inRow != true || this.overflow.indexOf(String(p.id)) >= 0)
            {
               var ok:Boolean = HsbPillModel.usable(p);
               items.push({"label":String(p.name),"id":"pill","data":String(p.id),"on":this.hsb.pills.isOn(String(p.id)),"dim":!ok,"note":ok ? "" : "Not available"});
            }
            i++;
         }
         var self:HsbBrowser = this;
         var menu:HsbDialog = HsbDialog.menu(this.kit,this.hsb,"MORE",items,function(param1:String, param2:*):void
         {
            if(param1 == "pill") { self.hsb.pills.toggle(String(param2)); self.afterPills(); }
         });
         this.popBelow(menu,"more");
      }

      // Purpose: the pills gear: Import, Export / Share and Manage in one menu, so the More
      //    chip only lists pills that did not fit the row. Dependencies: HsbPillImport,
      //    openManage (which anchors under the same gear).
      private function openPillTools():void
      {
         var items:Array = [];
         items.push({"label":"Import pills\u2026","id":"import"});
         items.push({"label":"Export / Share\u2026","id":"export"});
         items.push({"label":"Manage pills\u2026","id":"manage"});
         var self:HsbBrowser = this;
         var menu:HsbDialog = HsbDialog.menu(this.kit,this.hsb,"PILLS",items,function(param1:String, param2:*):void
         {
            if(param1 == "import") { HsbPillImport.openFor(self.kit,self.hsb,self); }
            else if(param1 == "export" || param1 == "manage") { self.openManage(param1 == "export"); }
         });
         this.popBelow(menu,"pillgear");
      }

      internal function openManage(param1:Boolean):void
      {
         var items:Array = [];
         var list:Array = this.hsb.pills.pills;
         var i:int = 0;
         while(i < list.length)
         {
            items.push({"label":String(list[i].name),"id":param1 ? "export" : "edit","data":String(list[i].id),"right":param1 ? "EXPORT" : "EDIT"});
            i++;
         }
         var self:HsbBrowser = this;
         var menu:HsbDialog = HsbDialog.menu(this.kit,this.hsb,param1 ? "EXPORT / SHARE" : "MANAGE PILLS",items,function(param2:String, param3:*):void
         {
            var p:Object = self.hsb.pills.byId(String(param3));
            if(p == null) { return; }
            if(param2 == "export") { HsbDialog.exportPill(self.kit,self.hsb,p); }
            else { self.openEditor(p); }
         });
         this.popBelow(menu,"pillgear");
      }

      internal function openEditor(param1:Object):void
      {
         var ed:HsbPillEditor = new HsbPillEditor(this.kit,this.hsb,this,param1);
         // Mockup 2: the editor overlaps the browser, 23 px in from its right edge.
         ed.anchorX = this.x + (this.boxW - 23 - ed.boxW) * this.scaleX;
         ed.anchorY = this.y + 96 * this.scaleY;
         this.hsb.openPop(ed);
      }

      private function openColumns():void
      {
         var pop:HsbColumns = new HsbColumns(this.kit,this.hsb,this);
         // Mockup 8: the chooser hangs left of the browser, its top just under the sort row.
         pop.anchorX = this.x + (226 - pop.boxW) * this.scaleX;
         pop.anchorY = this.y + (this.ctrlY + this.kit.u(28) + 4) * this.scaleY;
         this.colsPop = pop;
         this.hsb.openPop(pop);
         this.invalidate();
      }

      private function popBelow(param1:HsbBox, param2:String):void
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
         this.hsb.openPop(param1);
      }

      // Counts for the editor's "Matches N parts" line. A pill whose every rule is skipped on
      // this tab (-1) filters nothing in the list, so it matches every part here too.
      internal function countMatches(param1:Object):int
      {
         var c:Object = this.ctx();
         var n:int = 0;
         var i:int = 0;
         while(i < this.rows.length)
         {
            var t:int = HsbPillModel.test(param1,this.rows[i],c);
            if(t != 0) { n++; }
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
            if(id != "value" && id != "mass" && id != "variants" && id != "maker" && id != "size" && id != "class" && id != "category") { out.push({"id":"stat:" + id,"label":this.columnLabel(id)}); }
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

      private var overflow:Array = [];
      private var ctrlY:Number = 0;

      internal function paint():void
      {
         this.dirty = false;
         this.parkGrid();
         this.parkRows();
         this.wipe();
         if(!this.visible) { this.clearLoading(); return; }
         var k:HsbKit = this.kit;
         var w:Number = this.clampWidth(k.lrg ? 560 : 501);
         if(this.collapsed)
         {
            this.clearLoading();
            this.paintTab(w);
            return;
         }
         var g:Graphics = this.gfx;
         var h:Number = this.fitHeight();
         k.card(this.graphics,0,0,w,h);
         var pad:Number = 16;
         var y:Number = 14;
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
         this.pitch = this.hsb.density == "detailed" || this.grid || this.readOnly ? k.u(50) : k.u(37);
         var footH:Number = k.u(30);
         this.listTop = y;
         this.listH = h - y - footH - 8;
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
      }

      // Purpose: the parts-browser width from Settings, kept on the screen.
      // Inputs: the built-in width (501, or 560 in the large movie). A saved
      //    width of 0 uses that. Outputs: never narrower than the built-in
      //    width unless the view is smaller, and never wider than the view
      //    or 980. Dependencies: browserWidth, viewRect. Not called per frame.
      // Author: Moragar. Last modified: 2026-12-06.
      private function clampWidth(param1:Number):Number
      {
         var w:Number = this.hsb.browserWidth > 0 ? this.hsb.browserWidth : param1;
         if(w < param1) { w = param1; }
         if(w > 980) { w = 980; }
         var r:Object = this.hsb.viewRect();
         var sc:Number = this.hsb.uiScale > 0 ? this.hsb.uiScale : 1;
         var maxW:Number = (r.width - this.hsb.margin * 2) / sc - 40;
         if(maxW > 980) { maxW = 980; }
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

      // Purpose: the browser's height, which the Colors card shares. Outputs: 846 (mockup 1) at
      //    most and 420 at least; in between the browser ends 10 px above the hints bar. The
      //    bars' heights come from the hub, so the large movie's taller bars, a wider screen
      //    margin and the UI scale keep that room.
      internal function fitHeight():Number
      {
         var r:Object = this.hsb.viewRect();
         var edge:Number = this.hsb.margin + 3;
         var sc:Number = this.hsb.uiScale > 0 ? this.hsb.uiScale : 1;
         var bars:Number = this.kit.u(HorizonShipBuilder.STATS_HEIGHT) + this.kit.u(HorizonShipBuilder.HINTS_HEIGHT);
         var room:Number = (r.height - edge * 2 - HorizonShipBuilder.BAR_GAP - 10) / sc - bars;
         return Math.max(420,Math.min(846,room));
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

      // Height of paintStripTop()'s tab and pager rows, which the conflict notice stands in for.
      private function stripTopHeight():Number
      {
         var k:HsbKit = this.kit;
         return this.upgrade ? 0 : k.u(TILE_H) + CAROUSEL_GAP + k.u(NAV_H) + NAV_GAP;
      }

      // "Category X of N" (N once the ring was read; mods can add categories), else "Category X".
      internal function catLabel():String
      {
         var at:int = this.catIndex + 1;
         if(this.catTotal > 0) { return "Category " + Math.min(at,this.catTotal) + " of " + this.catTotal; }
         return at > 0 ? "Category " + at : "Category";
      }

      // Page dots between param1 and param2, centered on param3: one per category (or MAX_DOTS
      // standing for them all), the current one a wide teal bar.
      private function paintDots(param1:Number, param2:Number, param3:Number):void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var total:int = this.catTotal > 0 ? this.catTotal : 14;
         var n:int = Math.min(total,MAX_DOTS);
         var at:int = this.catIndex < 0 ? -1 : Math.min(n - 1,int(Math.floor(this.catIndex * n / total)));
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

      // Mockup 1, top rows: LB, previous / current / next, RB; pager; title and find.
      // param4: the conflict notice took the tab and pager rows, so only the title row is drawn.
      private function paintStripTop(param1:Number, param2:Number, param3:Number, param4:Boolean = false):Number
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var y:Number = param3;
         var d:Object = this.data != null ? this.data : {};
         // Flight Check takes the category keys while it is open (they switch its tabs), so the
         // read-only list shows its categories without live keys or hits.
         var live:Boolean = !this.readOnly;
         var capInk:uint = live ? HsbKit.LABEL : HsbKit.DIM;
         if(!this.upgrade && !param4)
         {
            var lb:String = this.hsb.keyName("PrevCategory");
            var rb:String = this.hsb.keyName("NextCategory");
            // Carousel: previous, current and next category; a press on a side tile steps there.
            // A custom category or a saved tab is what the list shows, so the carousel
            // centers on it and steps through Horizon's category order instead of the
            // game's ring.
            var viewing:Boolean = this.viewName() != this.tabName;
            var stepAct:String = viewing ? "vstep" : "tab";
            var names:Array = viewing ? [this.viewStepName(-1),this.viewName(),this.viewStepName(1)] : [this.cleanText(d.sPrevCategoryName),this.tabName,this.cleanText(d.sNextCategoryName)];
            var tileH:Number = k.u(TILE_H);
            var tileW:Number = (param1 - param2 * 2 - TILE_GAP * 2) / 3;
            var t:int = 0;
            while(t < 3)
            {
               this.catTile(param2 + t * (tileW + TILE_GAP),y,tileW,tileH,String(names[t]),t == 1,live && t != 1,stepAct,t - 1);
               t++;
            }
            y += tileH + CAROUSEL_GAP;
            var navH:Number = k.u(NAV_H);
            var qT:TextField = k.text(13,capInk,true);
            k.put(qT,lb.length > 0 ? lb : "LB");
            k.fit(qT);
            k.icon(g,"chevL",param2,y + (navH - 12) / 2,12,capInk,1);
            this.add(qT,param2 + 14,y + (navH - qT.height) / 2);
            if(live) { this.hit(param2 - 4,y - 2,14 + qT.width + 8,navH + 4,stepAct,-1); }
            var gx:Number = param1 - param2;
            var tT:TextField = k.text(13,capInk,true);
            k.put(tT,rb.length > 0 ? rb : "RB");
            k.fit(tT);
            var tx:Number = gx - 10 - 14 - tT.width;
            this.add(tT,tx,y + (navH - tT.height) / 2);
            k.icon(g,"chevR",tx + tT.width,y + (navH - 12) / 2,12,capInk,1);
            if(live) { this.hit(tx - 4,y - 2,tT.width + 14 + 8,navH + 4,stepAct,1); }
            var cl:TextField = k.text(13,HsbKit.MUTED);
            k.put(cl,this.catLabel());
            k.fit(cl);
            var clx:Number = tx - 12 - cl.width;
            this.add(cl,clx,y + (navH - cl.height) / 2);
            this.paintDots(param2 + 14 + qT.width + 12,clx - 12,y + navH / 2);
            y += navH + NAV_GAP;
         }
         var stepLb:String = this.hsb.keyName("PrevCategory");
         var stepRb:String = this.hsb.keyName("NextCategory");
         var hint:TextField = k.text(13,HsbKit.MUTED);
         k.put(hint,"Pick a category \u00B7 " + (stepLb.length > 0 ? stepLb : "LB") + " / " + (stepRb.length > 0 ? stepRb : "RB") + " step \u00B7 Esc returns to the parts");
         k.fit(hint,param1 - param2 * 2);
         this.add(hint,param2,y);
         y += hint.height + 2;
         if(this.isCustom(this.horizonCat))
         {
            var rw:Number = k.button(this,param2,y,"Rename","outline","renamecat",null,k.u(28));
            k.button(this,param2 + rw + 8,y,"Delete","outline","deletecat",null,k.u(28));
            y += k.u(28) + 4;
         }
         var unsortedN:int = this.unsortedCount();
         if(unsortedN > 0)
         {
            var un:TextField = k.text(13,HsbKit.MUTED);
            k.put(un,unsortedN + " unsorted");
            k.fit(un,param1 - param2 * 2);
            this.add(un,param2,y);
            y += un.height + 2;
         }
         k.hline(g,param2,y,param1 - param2 * 2,HsbKit.EDGE,1);
         y += 6;
         var allW:Number = 0;
         if(!this.upgrade && live) { allW = k.button(this,param2,y + (k.u(32) - k.u(28)) / 2,"All categories","accentOutline","grid",null,k.u(28)); }
         var title:TextField = k.text(20,this.findAll ? HsbKit.TEXT : k.accent,true,3);
         var viewName:String = this.viewName();
         k.put(title,viewName.toUpperCase());
         k.fit(title,k.u(120));
         var titleX:Number = param2 + (allW > 0 ? allW + 8 : 2);
         this.add(title,titleX,y + (k.u(32) - title.height) / 2);
         if(!this.upgrade && live) { this.hit(titleX,y,title.width + 6,k.u(32),"scope"); }
         // The All categories button has no underline; the title's marks a this-tab Find.
         if(!this.findAll) { k.fill(g,titleX,y + k.u(32) - 2,title.width,2,0,k.accent,1); }
         var fx:Number = titleX + Math.max(k.u(70),title.width + 8);
         var collapseW:Number = k.u(30);
         var fw:Number = param1 - param2 - fx - collapseW - 6;
         this.findBox(fx,y,fw,k.u(32),this.findAll ? "Find every category" : (viewName.length > 0 ? "Find " + viewName.toLowerCase() : "Find parts"));
         var cb:Number = k.u(22);
         // While the player types in Find, the button beside the field applies the text (as
         // ENTER does) instead of folding the browser away: players read it as the field's
         // search button, and a press there closed the parts window.
         var applies:Boolean = this.findOn;
         k.fill(g,param1 - param2 - cb,y + (k.u(32) - cb) / 2,cb,cb,5,applies ? k.accent : 0x1A2128,1);
         k.outline(g,param1 - param2 - cb,y + (k.u(32) - cb) / 2,cb,cb,5,applies ? k.accent : HsbKit.EDGE_HI,1);
         k.icon(g,applies ? "check" : "dockR",param1 - param2 - cb + 3,y + (k.u(32) - cb) / 2 + 3,cb - 6,applies ? HsbKit.INK_ON_ACCENT : HsbKit.LABEL,1);
         this.hit(param1 - param2 - cb - 4,y,cb + 8,k.u(32),applies ? "findapply" : "collapse");
         var lineY:Number = y + k.u(32) + 4;
         k.hline(g,param2,lineY,param1 - param2 * 2,HsbKit.EDGE,1);
         return lineY + 6 + TITLE_ROW_GAP;
      }

      // Mockup 1, below the title: pills; status; sort, columns, by maker, density; column
      // headers.
      private function paintStrip(param1:Number, param2:Number, param3:Number):Number
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var y:Number = this.paintPills(param1,param2,param3);
         var showing:TextField = k.text(14,HsbKit.TEXT);
         k.put(showing,"Showing " + this.shownCount() + " of " + this.rows.length + this.hiddenText() + this.gatedText());
         k.fit(showing);
         this.add(showing,param2,y + 2);
         var on:Array = this.hsb.pills.onFor(this.tabId);
         if(on.length > 0 || this.findText.length > 0)
         {
            var clearW:Number = this.clearButton(param1 - param2,y);
            var what:TextField = k.text(13,k.accent);
            k.put(what,on.length == 1 ? String(on[0].name) + " is on" : (on.length > 1 ? on.length + " pills are on" : "Find is on"));
            k.fit(what,param1 - param2 * 2 - showing.width - clearW - 20);
            this.add(what,param1 - param2 - clearW - 10 - what.width,y + 3);
         }
         y += k.u(35);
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
         var sorted:Boolean = this.sortCol.length > 0;
         // Box chrome around the label: 11 in, the direction arrow when sorted, the chevron.
         var chrome:Number = sorted ? k.u(46) : k.u(37);
         var sortT:TextField = k.text(13,HsbKit.TEXT);
         k.put(sortT,sorted ? this.columnLabel(this.sortCol) : "Game order");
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
         var key:String = this.hsb.keyFind.length > 0 && this.hsb.keyFind != "0" ? this.hsb.keyFind : "";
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

      // Pills in the row: on pills solid, off pills dashed, then "+ N More" and "+ New pill".
      // The More chip is always there, as "+ More" when no pill is hidden: Import, Export and
      // Manage (mocks 3, 14, 15 and 16) open only from its menu.
      private function paintPills(param1:Number, param2:Number, param3:Number):Number
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var ph:Number = k.u(28);
         var list:Array = this.hsb.pills.forTab(this.tabId);
         var row:Array = [];
         var more:int = 0;
         var i:int = 0;
         while(i < list.length)
         {
            if(list[i].inRow == true) { row.push(list[i]); }
            else { more++; }
            i++;
         }
         var x:Number = param2;
         var limit:Number = param1 - param2;
         var gap:Number = 7;
         var newW:Number = this.pillWidth("New pill",PILL_BUTTON);
         // The pills gear (Import, Export / Share, Manage) is a round button after New pill.
         var gearW:Number = ph;
         this.overflow = [];
         i = 0;
         while(i < row.length)
         {
            var p:Object = row[i];
            var on:Boolean = this.hsb.pills.isOn(String(p.id));
            var pw:Number = this.pillWidth(String(p.name),on ? PILL_ON : PILL_OFF);
            var last:Boolean = i == row.length - 1 && more == 0;
            // The More chip shows only while pills are left out of the row.
            var moreW:Number = last ? 0 : this.pillWidth((more + row.length - i) + " More",PILL_BUTTON) + gap;
            if(x + pw + gap + moreW + newW + gap + gearW > limit)
            {
               var r:int = i;
               while(r < row.length) { this.overflow.push(String(row[r].id)); r++; }
               more += row.length - i;
               break;
            }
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
            k.fit(t);
            this.add(t,lx,param3 + (ph - t.height) / 2);
            if(ok) { this.hit(x,param3,pw,ph,"pill",String(p.id)); }
            x += pw + gap;
            i++;
         }
         if(more > 0)
         {
            var moreText:String = more + " More";
            var mw:Number = this.pillWidth(moreText,PILL_BUTTON);
            k.fill(g,x,param3,mw,ph,ph / 2,0x1A2128,1);
            k.outline(g,x,param3,mw,ph,ph / 2,HsbKit.EDGE_HI,1);
            k.icon(g,"plus",x + 8,param3 + (ph - 12) / 2,12,HsbKit.TEXT,1);
            var mt:TextField = k.text(13,HsbKit.TEXT);
            k.put(mt,moreText);
            k.fit(mt);
            this.add(mt,x + 24,param3 + (ph - mt.height) / 2);
            this.hit(x,param3,mw,ph,"more");
            x += mw + gap;
         }
         // A closed outline like "+ More" (the dashed edge read as a broken border); off pills
         // keep their dashes, which mark them as off.
         k.outline(g,x,param3,newW,ph,ph / 2,HsbKit.MUTED,1);
         k.icon(g,"plus",x + 8,param3 + (ph - 12) / 2,12,HsbKit.TEXT,1);
         var nt:TextField = k.text(13,HsbKit.TEXT);
         k.put(nt,"New pill");
         k.fit(nt);
         this.add(nt,x + 24,param3 + (ph - nt.height) / 2);
         this.hit(x,param3,newW,ph,"newpill");
         x += newW + gap;
         k.fill(g,x,param3,gearW,ph,ph / 2,0x1A2128,1);
         k.outline(g,x,param3,gearW,ph,ph / 2,HsbKit.EDGE_HI,1);
         k.icon(g,"gear",x + (gearW - 14) / 2,param3 + (ph - 14) / 2,14,HsbKit.TEXT,1);
         this.hit(x,param3,gearW,ph,"pillgear");
         return param3 + ph + 10;
      }

      // Mockup 1 pill sizes around the name: on pills hold a check and a diamond, off pills a
      // diamond, the More and New pill buttons a plus.
      private function pillWidth(param1:String, param2:int):Number
      {
         // One measuring field for every pill, not a new one per pill per paint.
         if(this.pillMeasure == null) { this.pillMeasure = this.kit.text(13,0); }
         var t:TextField = this.pillMeasure;
         this.kit.put(t,param1);
         if(param2 == PILL_ON) { return t.textWidth + 52; }
         if(param2 == PILL_OFF) { return t.textWidth + 36; }
         return t.textWidth + 37;
      }

      // Right edge of column param3 (-1: the end of the name area). Mockup 1 sets columns from
      // the right, leaving room for the sort arrow: Value holds credit ranges and is 110 wide,
      // the others 75. When they would leave the name under 40% of the row they shrink evenly.
      private function colX(param1:Number, param2:Number, param3:int, param4:int):Number
      {
         var cols:Array = this.columns();
         var k:HsbKit = this.kit;
         var right:Number = param1 - param2 - k.u(26);
         var sum:Number = 0;
         var i:int = 0;
         while(i < cols.length)
         {
            sum += k.u(String(cols[i]) == "value" ? 110 : 75);
            i++;
         }
         var room:Number = (param1 - param2 * 2) * 0.6 - k.u(26);
         var scale:Number = sum > room && sum > 0 ? room / sum : 1;
         var x:Number = right;
         i = cols.length - 1;
         while(i > param3 && i >= 0)
         {
            x -= k.u(String(cols[i]) == "value" ? 110 : 75) * scale;
            i--;
         }
         return x;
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
         if(this.discover != null) { return; }
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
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
               if(searching && this.findAll)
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
                  var lb:String = this.hsb.keyName("PrevCategory");
                  var rb:String = this.hsb.keyName("NextCategory");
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
               k.countChip(this,x0 + 32 + indent + gl.width + 4,y + (rowH - k.u(20)) / 2,chipText,isGroup && item.open);
               this.hit(x0,y,wRow,rowH,"group",item.key);
            }
            else
            {
               var row:Object = item.row;
               var sel:Boolean = String(row.id) == this.selId;
               // Part names under a size row line up past its chevron; under a maker they start
               // where the size rows' chevrons do.
               var nx:Number = x0 + 14 + indent + (depth >= 2 ? 6 : 0);
               if(sel)
               {
                  var hx:Number = depth > 0 ? nx - 11 : x0;
                  k.fill(g,hx,y,x0 + wRow - hx,rowH,6,HsbKit.SELECT,1);
                  k.fill(g,hx + 2,y + 8,3,rowH - 16,0,k.accent,1);
               }
               var color:uint = Boolean(row.disabled) ? HsbKit.DIM : HsbKit.TEXT;
               var nl:TextField = this.rowField(sel ? "nameSel" : "name",14,color,sel);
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
         var sel:Boolean = leaf && String(param1.row.id) == this.selId;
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
         k.fill(this.gfx,x,param3,3,trackH,1.5,0x1D2328,1);
         var thumb:Number = Math.max(24,trackH * param4 / this.flat.length);
         var at:Number = (trackH - thumb) * this.scroll / Math.max(1,this.flat.length - param4);
         k.fill(this.gfx,x,param3 + at,3,thumb,1.5,0x59626A,1);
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
            var sel:Boolean = String(row.id) == this.selId;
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

      // Purpose: the tiles of the ALL CATEGORIES overlay.
      // Rules: the active ring comes first, following that ring's own next link.
      //    A shared name does not pull in the other ring's neighbor. Names already
      //    learned on another ring follow, in the order they were first seen.
      //    A tile's name is the provider's string. The click walks by that name.
      // Outputs: [{name, index, count, locked, active}].
      // Purpose: the category grid's tiles. Rebuilt only when a category input
      //    changed (a part list, the index, a walk, the saved ring, a custom
      //    category, an assignment) or the open tab or Horizon category did.
      //    Otherwise the last list is returned, so a paint or a key does not
      //    rebuild it. Custom categories have no count cap; the grid scrolls.
      // Inputs: none. Outputs: tiles. Dependencies: buildGridTiles.
      // Author: Moragar. Last modified: 2026-12-06.
      internal function gridTiles():Array
      {
         var key:String = this.tileGen + "\t" + this.tabName + "\t" + this.horizonCat + "\t" + this.browseTab;
         if(this.tileCache != null && this.tileKey == key) { return this.tileCache; }
         this.tileCache = this.buildGridTiles();
         this.tileKey = key;
         return this.tileCache;
      }

      private function buildGridTiles():Array
      {
         // A saved tab is the one shown, so its tile is the active one.
         var shownTab:String = this.browseTab.length > 0 ? this.browseTab : (this.isCustom(this.horizonCat) ? "" : this.tabName);
         var out:Array = [];
         var seen:Object = {};
         var iTile:int = 0;
         while(iTile < this.modelTiles.length && out.length < 96)
         {
            var model:Object = this.modelTiles[iTile];
            var modelId:String = String(model.id);
            var modelName:String = String(model.name);
            if(modelId.length > 0 && modelName.length > 0 && seen[modelName] == null)
            {
               seen[modelName] = true;
               out.push({"id":modelId,"name":modelName,"index":out.length,"count":0,"locked":-1,"active":modelName == shownTab,"parent":String(model.parent)});
            }
            iTile++;
         }
         var ring:Object = this.liveRing;
         var name:String = this.tabName;
         var guard:int = 0;
         while(ring != null && name != null && name.length > 0 && seen[name] == null && guard < 64)
         {
            var node:Object = this.menuByName[name];
            if(node == null) { break; }
            seen[name] = true;
            out.push({"id":"name:" + name,"name":name,"index":out.length,"count":int(node.count),"locked":node.locked,"active":name == shownTab});
            var nxt:* = ring.nexts[name];
            name = nxt != null ? String(nxt) : "";
            guard++;
         }
         var i:int = 0;
         while(i < this.menuNames.length)
         {
            var extra:String = String(this.menuNames[i]);
            if(seen[extra] == null)
            {
               var other:Object = this.menuByName[extra];
               seen[extra] = true;
               if(other != null) { out.push({"id":"name:" + extra,"name":extra,"index":out.length,"count":int(other.count),"locked":other.locked,"active":false}); }
            }
            i++;
         }
         var c:int = 0;
         while(c < this.customNames.length)
         {
            var custom:String = String(this.customNames[c]);
            if(seen[custom] == null && custom.length > 0)
            {
               seen[custom] = true;
               out.push({"id":custom,"name":custom,"index":out.length,"count":this.countCategory(custom),"locked":-1,"active":custom == this.horizonCat,"custom":true});
            }
            c++;
         }
         return out;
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

      // Purpose: game tabs plus the player's categories, for Assign and Settings.
      // Inputs: none. Outputs: names, game tabs first (at most 64), then every
      //    custom category. Dependencies: menuNames, customNames.
      // Author: Moragar. Last modified: 2026-12-06.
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

      internal function categoryChoices():Array
      {
         var out:Array = [];
         var i:int = 0;
         while(i < this.menuNames.length && out.length < 64)
         {
            var name:String = String(this.menuNames[i]);
            if(name.length > 0 && out.indexOf(name) < 0) { out.push(name); }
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
            k.put(t,String(cat.name),ink);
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
         var lb:String = this.hsb.keyName("PrevCategory");
         var rb:String = this.hsb.keyName("NextCategory");
         k.put(hint,"Pick a category \u00B7 " + (lb.length > 0 ? lb : "LB") + " / " + (rb.length > 0 ? rb : "RB") + " step \u00B7 Esc returns to the parts");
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
