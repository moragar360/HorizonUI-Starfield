package
{
   import Shared.GlobalFunc;
   import flash.display.Graphics;
   import flash.display.Sprite;
   import flash.events.EventDispatcher;
   import flash.text.TextField;

   // Purpose: the hangar page (the first Ship Services screen, shown before the builder) in
   //    the builder's look, after docs/mockups/ship_services_hangar.png: a ship name card,
   //    a credits card, Ship Systems, Ship Overview (or the picked system's card) and the
   //    prompt bar. This object is the Ship Systems card (the one that takes hover); it owns
   //    the four other cards as plain boxes.
   // Inputs, all through the hub, which subscribes to the same feeds the game's own page uses:
   //    ShipNameData {sShipName, bIsHomeShip, bDisplayingVehicles}; ShipCountData
   //    {uCurrentShipCount, uCurrentShipIndex, bDisplayVehicles}; HangarData {bVehicleMode};
   //    ShipHangarPowerAllocationData {iWeapon1..3, iEngine, iShield, iGravDrive, each with
   //    a ...Diff}; ShipStatsData (see STATS_FIELDS); ShipHangarModuleInfoData {bShowWidget:
   //    the game hid its ship overview for a system}; ModuleInfo {sModuleName, aStats,
   //    sDescription, iModuleCost, iModuleMass, aRequiredAttributes: the selected system, as
   //    the game's own module card and the builder's module panel read it}; CostSummaryData
   //    {uVendorCredits, uPlayerCredits}; ShipBuilderHelpList (the prompts); ControlMapData
   //    (the bound keys).
   // Outputs: drawing only, plus the same events the game's own controls send: a prompt or a
   //    ship key cap sends ShipEditor_OnHintButtonActivated {buttonAction}; a system row
   //    rolls over or clicks the game's own (hidden) meter, so the game's code selects the
   //    system or opens its upgrades itself.
   // Keys stay with the game on this page. Which system is selected is read from the game's
   //    own meters when the card is painted (the game answers a selection with
   //    ShipHangarModuleInfoData and ModuleInfo) and compared on the hub's passes after an
   //    input event (selectionMoved); an idle frame reads nothing.
   // Fallback: gate() names what is missing; the hub then leaves the whole page to the game.
   //    The game shows its vehicles on the same panel: gate() answers "vehicle" there, so
   //    no ship card is ever drawn on the vehicle page.
   // Dependencies: HorizonShipBuilder (feeds, keyName, sendHint, overNative, clickNative,
   //    hostClip, mark, statText), HsbKit, HsbBox. The game's clips HangarInfoPanel_mc.ShipSelector_mc,
   //    .PowerPanel_mc (ComponentMeter1_mc..6_mc, ShipPower_mc, ShipOverview_mc) and .Content_mc,
   //    and the document's ModuleInfoCard_mc (through the hub, see cardOn).
   // Known limits: the clip, feed, field, event and frame label names were checked against
   //    the scripts of the current movie (game 1.16.244.0) and are checked again at run
   //    time; nothing was run in the game yet (docs/mockups/ship_services_plan.md). The
   //    game sends one number per system (bars lit of METER_SLOTS) and no vendor name, so
   //    neither an allocated-of-maximum pair nor a vendor name is drawn. The page is off
   //    unless Layout/HangarRestyle is 1.
   // Runs on a feed, a key map change or a restyle. Nothing here runs per frame, on a timer
   //    or reads a file.
   // Author: Moragar. Last modified: 2026-12-09.
   public class HsbHangar extends HsbBox
   {
      // Bars in the game's meter for one system; the value it sends is the number lit.
      internal static const METER_SLOTS:int = 12;
      // The Ship Systems rows in the game's order. clip: the game's meter for the system,
      // inside PowerPanel_mc. field: its value in ShipHangarPowerAllocationData. group: the
      // weapon group whose name is the row's label (ShipStatsData.aWeaponGroupNames), or -1
      // for a system labeled by the game's string key (word is the English fallback).
      internal static const SYSTEMS:Array = [{"clip":"ComponentMeter1_mc","field":"iWeapon1","group":0,"key":"","word":""},{"clip":"ComponentMeter2_mc","field":"iWeapon2","group":1,"key":"","word":""},{"clip":"ComponentMeter3_mc","field":"iWeapon3","group":2,"key":"","word":""},{"clip":"ComponentMeter4_mc","field":"iEngine","group":-1,"key":"$ENG","word":"ENG"},{"clip":"ComponentMeter5_mc","field":"iShield","group":-1,"key":"$SHD","word":"SHD"},{"clip":"ComponentMeter6_mc","field":"iGravDrive","group":-1,"key":"$GRV","word":"GRV"}];
      // The game's two other selectables: the reactor meter and "no system" (the overview).
      internal static const REACTOR_CLIP:String = "ShipPower_mc";
      internal static const OVERVIEW_CLIP:String = "ShipOverview_mc";
      // The frame label the game puts its selected meter on.
      internal static const HIGHLIGHT:String = "Highlight";
      // What the page needs from each feed. A missing one keeps the game's own page.
      internal static const NAME_FIELDS:Array = ["sShipName","bIsHomeShip"];
      internal static const COUNT_FIELDS:Array = ["uCurrentShipCount","uCurrentShipIndex"];
      internal static const POWER_FIELDS:Array = ["iWeapon1","iWeapon2","iWeapon3","iEngine","iShield","iGravDrive"];
      internal static const STATS_FIELDS:Array = ["iFuel","iMaxFuel","iHullHealth","iMaxHullHealth","iCargo","iMaxCargo","iReactorPower","iPowerClass","iCrew","iJumpRange","iShield","aWeaponGroupNames","aWeaponGroupsDPS","iValue","iMass","bRegistered"];
      // The game's hangar panel must hold these; the first two must also be showing (the
      // game hides them when there is no ship). The third is its overview card, which it
      // hides itself while a system's card is up.
      internal static const PANEL_CLIPS:Array = ["ShipSelector_mc","PowerPanel_mc","Content_mc"];
      internal static const PANEL_SHOWN:int = 2;
      // ShipStatsData.iPowerClass, in the game's order.
      internal static const POWER_CLASSES:Array = ["M","C","B","A"];
      // The events the game's own ship arrows send.
      internal static const PREVIOUS_SHIP:String = "PreviousShip";
      internal static const NEXT_SHIP:String = "NextShip";
      // The string key of the game's own home ship label in its ship header, so the mark is
      // in the player's language; the English words are the fallback.
      internal static const HOME_KEY:String = "$ShipInfo_HomeShip";
      // The prompt drawn as the main action (accent cap, bold label), as on the mockup.
      internal static const MAIN_EVENT:String = "ShipBuilder";
      // More ships than this and the page dots are left out; "SHIP n / m" still says it.
      internal static const MAX_DOTS:int = 12;
      // What the info card (the right one) shows: the ship overview, a system's card, or
      // nothing while the game shows neither (see infoMode).
      internal static const INFO_OVERVIEW:String = "overview";
      internal static const INFO_SYSTEM:String = "system";
      internal static const INFO_NONE:String = "none";
      // The game's system card shows at most this many stats and two required skills.
      internal static const MAX_STATS:int = 10;
      internal static const MAX_SKILLS:int = 2;

      // The mockup's measures at 1920 x 1080: card widths, the gap to the screen edge, the
      // top of the second row of cards (below the taller of the two top cards) and the gap
      // kept between cards when a top card grows (large text).
      private static const NAME_WIDTH:Number = 560;
      private static const CARD_WIDTH:Number = 380;
      private static const EDGE_X:Number = 40;
      private static const EDGE_Y:Number = 36;
      private static const SECOND_ROW:Number = 154;
      private static const CARD_GAP:Number = 12;
      private static const PAD:Number = 20;
      private static const SYSTEM_ROW:Number = 44;
      private static const STAT_ROW:Number = 34;
      private static const CREDIT_ROW:Number = 30;
      private static const PROMPT_HEIGHT:Number = 46;
      private static const PIP_EMPTY:uint = 0x1D2328;
      private static const RULE:uint = 0x2A3238;

      private var hsb:HorizonShipBuilder;
      internal var nameBox:HsbBox;
      internal var creditsBox:HsbBox;
      internal var infoBox:HsbBox;
      internal var promptBox:HsbBox;
      // Set by the hub: whether the game shows its credits and its prompt bar on this page
      // and their data is there. A card that is off leaves the game's own clip in view.
      internal var creditsOn:Boolean = false;
      internal var promptsOn:Boolean = false;
      // Set by the hub: the game shows its module card (ModuleInfoCard_mc) on this page and
      // the ModuleInfo feed has the name the system card is titled with. The system card
      // then replaces the game's; otherwise the game's own card is left in view.
      internal var cardOn:Boolean = false;
      // Which cards a feed changed since the last paint: name, credits, systems, info, prompts.
      private var stale:Object;
      internal var showing:Boolean = false;
      // The system row the pointer last rolled onto, so a move inside one row sends nothing.
      private var hoverClip:String = "";
      // The game's selected meter as the Ship Systems card last drew it.
      private var drawnPick:String = "";

      public function HsbHangar(param1:HsbKit, param2:HorizonShipBuilder)
      {
         super(param1,"HsbHangarSystems");
         this.hsb = param2;
         this.nameBox = new HsbBox(param1,"HsbHangarName");
         this.creditsBox = new HsbBox(param1,"HsbHangarCredits");
         this.infoBox = new HsbBox(param1,"HsbHangarInfo");
         this.promptBox = new HsbBox(param1,"HsbHangarPrompts");
         this.stale = {};
         this.show(false);
      }

      // Purpose: put the five cards on the hub's panel layer. Inputs: that layer.
      // Outputs: none. Dependencies: called once from the hub's build().
      internal function attach(param1:Sprite):void
      {
         param1.addChild(this.nameBox);
         param1.addChild(this.creditsBox);
         param1.addChild(this);
         param1.addChild(this.infoBox);
         param1.addChild(this.promptBox);
      }

      // ---- what the game sent (no drawing; tested under Node) -------------------------------

      // True when an object has a value for a field. A reader that throws counts as missing.
      internal static function has(param1:Object, param2:String):Boolean
      {
         try { return param1 != null && param1[param2] != null; }
         catch(err:Error) { }
         return false;
      }

      // True when an object's field is true. Missing, or a reader that throws, is false.
      internal static function flag(param1:Object, param2:String):Boolean
      {
         try { return param1 != null && param1[param2] == true; }
         catch(err:Error) { }
         return false;
      }

      // A named child of a game clip, or null.
      internal static function child(param1:Object, param2:String):Object
      {
         try { return param1 != null && param1[param2] != null ? param1[param2] : null; }
         catch(err:Error) { }
         return null;
      }

      // The game's power panel on the hangar page, or null. Inputs: the movie's document.
      internal static function powerPanel(param1:Object):Object
      {
         return child(child(param1,"HangarInfoPanel_mc"),"PowerPanel_mc");
      }

      // Purpose: whether the game is showing vehicles, not ships, on this page. The same
      //    panel and the same ship header serve both, so the page is told apart by data.
      // Inputs: the latest HangarData, ShipNameData and ShipCountData (null until sent).
      // Outputs: true when any of the three says vehicles: HangarData.bVehicleMode (the
      //    game then hides its power panel and its overview), ShipNameData.bDisplayingVehicles
      //    or ShipCountData.bDisplayVehicles (the game's header then counts vehicles).
      // Dependencies: none. A flag that is missing counts as "ships".
      // Author: Moragar. Last modified: 2026-12-09.
      internal static function vehiclePage(param1:Object, param2:Object, param3:Object):Boolean
      {
         return flag(param1,"bVehicleMode") || flag(param2,"bDisplayingVehicles") || flag(param3,"bDisplayVehicles");
      }

      // Purpose: decide whether Horizon can draw the hangar page from what the game gave.
      // Inputs: the game's HangarInfoPanel_mc clip, then the latest ShipNameData,
      //    ShipCountData, ShipStatsData, ShipHangarPowerAllocationData and HangarData (null
      //    until sent).
      // Outputs: "" when everything the cards read is there; else one word for the log:
      //    "vehicle" on the vehicle page (checked first: the cards are for ships), or the
      //    first thing missing ("clip:Content_mc", "stats:iFuel", "noship"). The hub then
      //    leaves the page to the game. Dependencies: the field lists above, vehiclePage.
      // Author: Moragar. Last modified: 2026-12-09.
      internal static function gate(param1:Object, param2:Object, param3:Object, param4:Object, param5:Object, param6:Object):String
      {
         if(vehiclePage(param6,param2,param3)) { return "vehicle"; }
         var i:int = 0;
         while(i < PANEL_CLIPS.length)
         {
            var part:Object = child(param1,String(PANEL_CLIPS[i]));
            if(part == null) { return "clip:" + PANEL_CLIPS[i]; }
            if(i < PANEL_SHOWN && part.visible == false) { return "hidden:" + PANEL_CLIPS[i]; }
            i++;
         }
         var panel:Object = child(param1,"PowerPanel_mc");
         i = 0;
         while(i < SYSTEMS.length)
         {
            if(child(panel,String(SYSTEMS[i].clip)) == null) { return "clip:" + SYSTEMS[i].clip; }
            i++;
         }
         if(child(panel,REACTOR_CLIP) == null) { return "clip:" + REACTOR_CLIP; }
         if(child(panel,OVERVIEW_CLIP) == null) { return "clip:" + OVERVIEW_CLIP; }
         var miss:String = missing(param2,NAME_FIELDS);
         if(miss.length > 0) { return "name:" + miss; }
         miss = missing(param3,COUNT_FIELDS);
         if(miss.length > 0) { return "count:" + miss; }
         miss = missing(param4,STATS_FIELDS);
         if(miss.length > 0) { return "stats:" + miss; }
         miss = missing(param5,POWER_FIELDS);
         if(miss.length > 0) { return "power:" + miss; }
         if(!(param4.aWeaponGroupNames is Array) || !(param4.aWeaponGroupsDPS is Array)) { return "stats:weapons"; }
         // No ship to show: the game has its own card for that.
         if(param4.bShowNoShip == true || !(Number(param3.uCurrentShipCount) > 0)) { return "noship"; }
         return "";
      }

      // Purpose: what the info card shows, following the game's own two cards there.
      // Inputs: whether the system card replaces the game's module card (cardOn), and the
      //    latest ShipHangarModuleInfoData, whose bShowWidget is the game's word that it
      //    hid its ship overview for a system.
      // Outputs: INFO_SYSTEM while the system card is up; INFO_NONE while the game hid its
      //    overview and Horizon has no system card to draw (the game's own module card, if
      //    it shows one, is then in view uncovered); else INFO_OVERVIEW.
      // Dependencies: none. Author: Moragar. Last modified: 2026-12-09.
      internal static function infoMode(param1:Boolean, param2:Object):String
      {
         if(param1) { return INFO_SYSTEM; }
         if(flag(param2,"bShowWidget")) { return INFO_NONE; }
         return INFO_OVERVIEW;
      }

      // The first field of a list an object lacks ("-" when the object itself is missing), or "".
      internal static function missing(param1:Object, param2:Array):String
      {
         if(param1 == null) { return "-"; }
         var i:int = 0;
         while(i < param2.length)
         {
            if(!has(param1,String(param2[i]))) { return String(param2[i]); }
            i++;
         }
         return "";
      }

      // Purpose: which of the game's meters is selected. Inputs: the game's PowerPanel_mc.
      // Outputs: the clip name of a system or of the reactor, or "" for the overview (or
      //    when the game's frames cannot be read). Dependencies: the game marks its selected
      //    meter with the frame label HIGHLIGHT.
      internal static function selectedClip(param1:Object):String
      {
         var i:int = 0;
         while(i <= SYSTEMS.length)
         {
            var name:String = i < SYSTEMS.length ? String(SYSTEMS[i].clip) : REACTOR_CLIP;
            var c:Object = child(param1,name);
            if(c != null && (String(child(c,"currentFrameLabel")) == HIGHLIGHT || String(child(c,"currentLabel")) == HIGHLIGHT)) { return name; }
            i++;
         }
         return "";
      }

      // Purpose: the Ship Systems rows. Inputs: ShipStatsData and
      //    ShipHangarPowerAllocationData. Outputs: one row per system the ship has, as
      //    {clip, label (a weapon group's own name) or key and word, lit, add, remove, value}.
      //    A system with no power is one the ship lacks, as on the game's page. A change the
      //    game previews (the ...Diff fields) shows as added or removed bars, by the game's rule.
      internal static function systemRows(param1:Object, param2:Object):Array
      {
         var out:Array = [];
         var names:Array = param1 != null ? param1.aWeaponGroupNames as Array : null;
         var i:int = 0;
         while(i < SYSTEMS.length)
         {
            var def:Object = SYSTEMS[i];
            var value:int = param2 != null ? int(param2[def.field]) : 0;
            if(value > 0)
            {
               var diff:int = int(param2[def.field + "Diff"]);
               var lit:int = diff > 0 ? value - diff : value;
               var extra:int = diff < 0 ? -diff : diff;
               if(lit > METER_SLOTS) { lit = METER_SLOTS; }
               if(lit < 0) { lit = 0; }
               if(lit + extra > METER_SLOTS) { extra = METER_SLOTS - lit; }
               var label:String = int(def.group) >= 0 && names != null && names[def.group] != null ? String(names[def.group]) : "";
               out.push({"clip":def.clip,"label":label,"key":def.key,"word":def.word,"lit":lit,"add":diff > 0 ? extra : 0,"remove":diff < 0 ? extra : 0,"value":value});
            }
            i++;
         }
         return out;
      }

      // "50" when the two are equal, else "20 / 50".
      internal static function pair(param1:*, param2:*):String
      {
         if(Number(param1) == Number(param2)) { return HsbKit.num(param2); }
         return HsbKit.num(param1) + " / " + HsbKit.num(param2);
      }

      // The reactor class letter for ShipStatsData.iPowerClass, or "".
      internal static function powerClass(param1:*):String
      {
         var n:int = int(param1);
         if(param1 == null || n < 0 || n >= POWER_CLASSES.length) { return ""; }
         return String(POWER_CLASSES[n]);
      }

      // Purpose: the Ship Overview rows, in the mockup's order. Inputs: ShipStatsData.
      // Outputs: rows as {key, word (the label: the game's string key and its English
      //    fallback), value, unit, diff (a previewed change, 0 for none), chip {key, word,
      //    tail, tone} or null, pairs [{name, value}] or null, id ("reactor" on the row that
      //    selects the reactor)}. The numbers follow the game's own card: hull counts a repair
      //    in progress, cargo shows the load only for the home ship, and a weapon group
      //    with no name is left out. Shielded cargo is a row only when the ship has some.
      // Author: Moragar. Last modified: 2026-12-09.
      internal static function overviewRows(param1:Object):Array
      {
         var d:Object = param1;
         var out:Array = [];
         out.push(row("$FUEL","FUEL",pair(d.iFuel,d.iMaxFuel)));
         var repair:Number = has(d,"iHullRepairAmount") ? Number(d.iHullRepairAmount) : 0;
         out.push(row("$HULL","HULL",pair(Math.min(Number(d.iHullHealth) + repair,Number(d.iMaxHullHealth)),d.iMaxHullHealth)));
         out.push(row("$CARGO","CARGO",d.bIsHomeShip == true ? pair(d.iCargo,d.iMaxCargo) : HsbKit.num(d.iMaxCargo)));
         if(Number(d.iShieldedCargo) > 0) { out.push(row("$shieldedcapacity","SHIELDED",HsbKit.num(d.iShieldedCargo))); }
         var reactor:Object = row("$REACTOR","REACTOR",HsbKit.num(d.iReactorPower),"",d.iReactorPowerDiff);
         var letter:String = powerClass(d.iPowerClass);
         if(letter.length > 0) { reactor.chip = {"key":"$CLASS","word":"CLASS","tail":" " + letter,"tone":"class"}; }
         reactor.id = "reactor";
         out.push(reactor);
         out.push(row("$CREW","CREW",HsbKit.num(d.iCrew),"",d.iCrewDiff));
         out.push(row("$JUMP RANGE","JUMP",HsbKit.num(d.iJumpRange),"LY",d.iJumpRangeDiff));
         out.push(row("$SHIELD","SHIELD",HsbKit.num(d.iShield),"",d.iShieldDiff));
         var weapons:Object = row("$WEAPONS","WEAPONS","");
         weapons.pairs = [];
         var names:Array = d.aWeaponGroupNames as Array;
         var dps:Array = d.aWeaponGroupsDPS as Array;
         var i:int = 0;
         while(i < names.length && i < dps.length)
         {
            if(names[i] != null && String(names[i]).length > 0) { weapons.pairs.push({"name":String(names[i]),"value":HsbKit.num(dps[i])}); }
            i++;
         }
         out.push(weapons);
         var registered:Object = row("$REGISTERED","REGISTERED","");
         registered.chip = d.bRegistered == true ? {"key":"$YES","word":"YES","tail":"","tone":"ok"} : {"key":"$NO","word":"NO","tail":"","tone":"warn"};
         out.push(registered);
         out.push(row("$VALUE","VALUE",HsbKit.num(d.iValue),"CR"));
         out.push(row("$MASS","MASS",HsbKit.num(d.iMass)));
         return out;
      }

      private static function row(param1:String, param2:String, param3:String, param4:String = "", param5:* = null):Object
      {
         var diff:Number = param5 == null ? 0 : Number(param5);
         return {"key":param1,"word":param2,"value":param3,"unit":param4,"diff":isNaN(diff) ? 0 : diff,"chip":null,"pairs":null,"id":""};
      }

      // Purpose: the field names of a feed, for a Probe=1 log line that confirms what this
      //    game version sends. Inputs: the feed's data. Outputs: its keys, sorted and joined
      //    (at most 48). Names only: no value is read, so no ship name reaches the log.
      internal static function shapeOf(param1:Object):String
      {
         if(param1 == null) { return "(null)"; }
         var names:Array = [];
         var key:String;
         for(key in param1)
         {
            names.push(key);
            if(names.length >= 48) { break; }
         }
         names.sort();
         return names.join(",");
      }

      // Purpose: the instance names inside a game clip, for the same Probe=1 line.
      // Inputs: the clip and how many names at most (32; the document has more).
      // Outputs: its children's names in order, "" for none.
      internal static function childNames(param1:Object, param2:int = 32):String
      {
         var names:Array = [];
         try
         {
            var n:int = param1 != null ? int(param1.numChildren) : 0;
            var i:int = 0;
            while(i < n && i < param2)
            {
               names.push(String(param1.getChildAt(i).name));
               i++;
            }
         }
         catch(err:Error) { }
         return names.join(",");
      }

      // ---- state ------------------------------------------------------------------------

      // One card needs a repaint: name, credits, systems, info or prompts.
      internal function touch(param1:String):void
      {
         this.stale[param1] = true;
      }

      internal function touchAll():void
      {
         this.stale = {"name":true,"credits":true,"systems":true,"info":true,"prompts":true};
      }

      // Purpose: show or hide the page. Inputs: whether Horizon draws it.
      // Outputs: the cards' visibility. Turning on marks every card for a paint; turning off
      //    empties them, so nothing of an old ship is kept. Dependencies: creditsOn, promptsOn.
      internal function show(param1:Boolean):void
      {
         if(param1 != this.showing)
         {
            this.showing = param1;
            this.hoverClip = "";
            if(param1) { this.touchAll(); }
            else
            {
               this.clear(this);
               this.clear(this.nameBox);
               this.clear(this.creditsBox);
               this.clear(this.infoBox);
               this.clear(this.promptBox);
               this.stale = {};
            }
         }
         this.visible = param1;
         this.nameBox.visible = param1;
         this.infoBox.visible = param1;
         this.creditsBox.visible = param1 && this.creditsOn;
         this.promptBox.visible = param1 && this.promptsOn;
      }

      // Purpose: catch a selection the game changed without sending a feed (a key the game
      //    handled itself). Inputs: none (the game's meters). Outputs: true when the game's
      //    selected meter is not the one the Ship Systems card drew; the card is then marked
      //    for a repaint. Dependencies: the hub asks on its settle passes after an event
      //    while the page is drawn, never on an idle frame. Seven label reads, no drawing.
      internal function selectionMoved():Boolean
      {
         if(!this.showing || selectedClip(powerPanel(this.hsb.hostClip())) == this.drawnPick) { return false; }
         this.touch("systems");
         return true;
      }

      private function clear(param1:HsbBox):void
      {
         param1.wipe();
         param1.boxW = 0;
         param1.boxH = 0;
      }

      // Purpose: repaint the cards a feed changed. Inputs: none (the hub's latest feeds).
      // Outputs: the cards redrawn and their sizes set; the hub places them next.
      // Dependencies: the hub calls this only while the page is shown and gate() passed.
      internal function paintPage():void
      {
         var s:Object = this.stale;
         this.stale = {};
         if(s.name == true) { this.paintName(); }
         if(s.credits == true) { this.paintCredits(); }
         if(s.systems == true) { this.paintSystems(); }
         if(s.info == true) { this.paintInfo(); }
         if(s.prompts == true) { this.paintPrompts(); }
      }

      // Purpose: place the cards as on the mockup. Inputs: the visible screen rectangle in
      //    the hub's units, the screen margin's change from its default, the UI scale and
      //    the height of the font test strip (0 unless that debug option is on).
      // Outputs: positions and scale of the five cards. Dependencies: called from the
      //    hub's place(), after a paint or a page change.
      internal function layout(param1:Object, param2:Number, param3:Number, param4:Number):void
      {
         if(!this.showing) { return; }
         var boxes:Array = [this.nameBox,this.creditsBox,this,this.infoBox,this.promptBox];
         var i:int = 0;
         while(i < boxes.length)
         {
            (boxes[i] as HsbBox).scaleX = param3;
            (boxes[i] as HsbBox).scaleY = param3;
            i++;
         }
         var left:Number = param1.x + EDGE_X + param2;
         var right:Number = param1.x + param1.width - EDGE_X - param2;
         var top:Number = param1.y + Math.max(0,EDGE_Y + param2) + param4;
         var bottom:Number = param1.y + param1.height - EDGE_Y - param2;
         this.nameBox.x = left;
         this.nameBox.y = top;
         this.creditsBox.x = right - this.creditsBox.boxW * param3;
         this.creditsBox.y = top;
         var tall:Number = Math.max(this.nameBox.boxH,this.creditsBox.visible ? this.creditsBox.boxH : 0) * param3;
         var second:Number = Math.max(top + SECOND_ROW * param3,top + tall + CARD_GAP);
         this.x = left;
         this.y = second;
         this.infoBox.x = right - this.infoBox.boxW * param3;
         this.infoBox.y = second;
         this.promptBox.x = left;
         this.promptBox.y = bottom - this.promptBox.boxH * param3;
      }

      // ---- cards --------------------------------------------------------------------------

      // The card title and the rule under it. Outputs: the y below the rule.
      private function head(param1:HsbBox, param2:String, param3:String, param4:Number):Number
      {
         var k:HsbKit = this.kit;
         var t:TextField = k.text(13,k.accent,true,2);
         k.putCaps(t,param2,param3);
         k.fit(t,param4 - PAD * 2);
         param1.add(t,PAD,18);
         var y:Number = 18 + t.height + 8;
         k.hline(param1.gfx,PAD,y,param4 - PAD * 2,HsbKit.EDGE,1);
         return y + 1 + 10;
      }

      // Ship name, "SHIP n / m", the Home Ship mark and the page dots; with more than one
      // ship, the keys that step through them (a press on a cap sends the game's own event).
      private function paintName():void
      {
         var b:HsbBox = this.nameBox;
         b.wipe();
         var k:HsbKit = this.kit;
         var g:Graphics = b.gfx;
         var d:Object = this.hsb.dShipName;
         var c:Object = this.hsb.dShipCount;
         var w:Number = k.u(NAME_WIDTH);
         var capH:Number = k.u(22);
         var rowH:Number = k.u(36);
         var y:Number = 16;
         var total:int = int(c.uCurrentShipCount);
         var at:int = int(c.uCurrentShipIndex);
         var left:Number = PAD;
         var right:Number = w - PAD;
         if(total > 1)
         {
            var prev:String = this.hsb.keyName(PREVIOUS_SHIP);
            var next:String = this.hsb.keyName(NEXT_SHIP);
            // No key bound (or named) for the event: an arrow still gives the mouse a target.
            if(prev.length == 0) { prev = "\u2190"; }
            if(next.length == 0) { next = "\u2192"; }
            var pw:Number = k.keycap(b,PAD,y + (rowH - capH) / 2,prev,HsbKit.LABEL);
            b.hit(PAD - 4,y,pw + 8,rowH,"hint",PREVIOUS_SHIP);
            left = PAD + pw + 14;
            var nw:Number = k.keycapWidth(next);
            k.keycap(b,w - PAD - nw,y + (rowH - capH) / 2,next,HsbKit.LABEL);
            b.hit(w - PAD - nw - 4,y,nw + 8,rowH,"hint",NEXT_SHIP);
            right = w - PAD - nw - 14;
         }
         var name:TextField = k.text(30,HsbKit.TEXT,true,3);
         k.put(name,d.sShipName);
         k.put(name,name.text.toUpperCase());
         k.fit(name,right - left);
         b.add(name,left,y + (rowH - name.height) / 2);
         y += rowH + 10;
         var x:Number = PAD;
         var ship:TextField = k.text(13,HsbKit.MUTED,false,1.5);
         k.putCaps(ship,"$SHIP","SHIP");
         k.put(ship,ship.text + " " + (at + 1) + " / " + total);
         k.fit(ship);
         b.add(ship,x,y + (capH - ship.height) / 2);
         x += ship.width + 12;
         if(d.bIsHomeShip == true)
         {
            var home:TextField = k.text(12,k.accent,true,1.5);
            k.putCaps(home,HOME_KEY,"HOME SHIP");
            k.fit(home);
            var icon:Number = k.u(12);
            var pillW:Number = 10 + icon + 6 + home.width + 8;
            k.outline(g,x,y,pillW,capH,capH / 2,k.accent,1,1);
            k.icon(g,"home",x + 10,y + (capH - icon) / 2,icon,k.accent,1);
            b.add(home,x + 10 + icon + 6,y + (capH - home.height) / 2);
         }
         if(total > 1 && total <= MAX_DOTS)
         {
            // The current ship's dot is three dots wide.
            var dx:Number = w - PAD - (total * 6 + 12 + (total - 1) * 6);
            var n:int = 0;
            while(n < total)
            {
               var dw:Number = n == at ? 18 : 6;
               k.fill(g,dx,y + (capH - 6) / 2,dw,6,3,n == at ? k.accent : HsbKit.EDGE_HI,1);
               dx += dw + 6;
               n++;
            }
         }
         y += capH + 14;
         k.card(b.graphics,0,0,w,y);
         b.boxW = w;
         b.boxH = y;
      }

      // Vendor credits (when the game sends them) and the player's, from CostSummaryData.
      private function paintCredits():void
      {
         var b:HsbBox = this.creditsBox;
         b.wipe();
         b.boxW = 0;
         b.boxH = 0;
         var d:Object = this.hsb.dCost;
         if(!this.creditsOn || d == null) { return; }
         var k:HsbKit = this.kit;
         var w:Number = k.u(CARD_WIDTH);
         var pitch:Number = k.u(CREDIT_ROW);
         var y:Number = 14;
         if(d.uVendorCredits != null)
         {
            this.creditLine(b,y,pitch,w,"$VENDOR CREDITS","VENDOR CREDITS",HsbKit.num(d.uVendorCredits),HsbKit.TEXT);
            y += pitch + 6;
            k.hline(b.gfx,PAD,y,w - PAD * 2,HsbKit.EDGE,1);
            y += 1 + 6;
         }
         this.creditLine(b,y,pitch,w,"$YOUR CREDITS","YOUR CREDITS",HsbKit.num(d.uPlayerCredits),k.accent);
         y += pitch + 14;
         k.card(b.graphics,0,0,w,y);
         b.boxW = w;
         b.boxH = y;
      }

      private function creditLine(param1:HsbBox, param2:Number, param3:Number, param4:Number, param5:String, param6:String, param7:String, param8:uint):void
      {
         var k:HsbKit = this.kit;
         var l:TextField = k.text(13,HsbKit.MUTED,false,1.5);
         k.putCaps(l,param5,param6);
         k.fit(l);
         param1.add(l,PAD,param2 + (param3 - l.height) / 2);
         this.valueAt(param1,param4 - PAD,param2,param3,param7,"CR",18,param8);
      }

      // A bold value and its small unit, ending at a right edge. Outputs: the value's left x.
      private function valueAt(param1:HsbBox, param2:Number, param3:Number, param4:Number, param5:String, param6:String, param7:Number, param8:uint):Number
      {
         var k:HsbKit = this.kit;
         var x:Number = param2;
         var v:TextField = k.text(param7,param8,true);
         k.put(v,param5);
         k.fit(v);
         if(param6.length > 0)
         {
            var u:TextField = k.text(12,HsbKit.MUTED,false,1);
            k.put(u,param6);
            k.fit(u);
            x -= u.width;
            // The unit sits on the value's baseline.
            param1.add(u,x,param3 + (param4 - v.height) / 2 + this.baseline(v) - this.baseline(u));
            x -= 2;
         }
         x -= v.width;
         param1.add(v,x,param3 + (param4 - v.height) / 2);
         return x;
      }

      // From a field's top to its text baseline (2 is the field's own gutter).
      private function baseline(param1:TextField):Number
      {
         var size:Number = Number(param1.defaultTextFormat.size);
         var asc:Number = size * 0.95;
         try
         {
            var m:Object = param1.getLineMetrics(0);
            if(m != null && m.ascent > 0) { asc = Number(m.ascent); }
         }
         catch(err:Error) { }
         return 2 + asc;
      }

      // Ship Systems: one row per system the ship has, the game's selected one marked, and
      // the keys that pick a system. A row rolls over or clicks the game's own meter.
      private function paintSystems():void
      {
         this.wipe();
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var w:Number = k.u(CARD_WIDTH);
         var inner:Number = w - PAD * 2;
         var y:Number = this.head(this,"$SHIP SYSTEMS","SHIP SYSTEMS",w);
         var rows:Array = systemRows(this.hsb.dShipStats,this.hsb.dHangarPower);
         var picked:String = selectedClip(powerPanel(this.hsb.hostClip()));
         this.drawnPick = picked;
         var pitch:Number = k.u(SYSTEM_ROW);
         var nameW:Number = k.u(52);
         var valueW:Number = k.u(56);
         var pipsW:Number = inner - nameW - valueW - 8;
         var pipW:Number = (pipsW - (METER_SLOTS - 1) * 3) / METER_SLOTS;
         var pipH:Number = k.u(12);
         var i:int = 0;
         while(i < rows.length)
         {
            var r:Object = rows[i];
            var on:Boolean = String(r.clip) == picked;
            if(on)
            {
               k.fill(g,PAD - 10,y,inner + 20,pitch,8,HsbKit.SELECT,1);
               k.fill(g,PAD - 10,y + 4,3,pitch - 8,1.5,k.accent,1);
            }
            var name:TextField = k.text(15,on ? k.accent : HsbKit.TEXT,true,1.5);
            if(String(r.label).length > 0)
            {
               k.put(name,r.label);
               k.put(name,name.text.toUpperCase());
            }
            else { k.putCaps(name,String(r.key),String(r.word)); }
            k.fit(name,nameW);
            this.add(name,PAD,y + (pitch - name.height) / 2);
            var p:int = 0;
            while(p < METER_SLOTS)
            {
               var color:uint = PIP_EMPTY;
               if(p < int(r.lit)) { color = k.accent; }
               else if(p < int(r.lit) + int(r.add)) { color = HsbKit.GREEN; }
               else if(p < int(r.lit) + int(r.remove)) { color = HsbKit.RED; }
               k.fill(g,PAD + nameW + p * (pipW + 3),y + (pitch - pipH) / 2,pipW,pipH,2,color,1);
               p++;
            }
            var value:TextField = k.text(14,HsbKit.LABEL,true,0,"right");
            k.put(value,r.value + " / " + METER_SLOTS);
            value.width = valueW;
            this.add(value,w - PAD - valueW,y + (pitch - value.height) / 2);
            this.hit(PAD - 10,y,inner + 20,pitch,"sys",String(r.clip));
            y += pitch;
            i++;
         }
         y += 10;
         k.hline(g,PAD,y,inner,HsbKit.EDGE,1);
         y += 1 + 12;
         var capH:Number = k.u(22);
         var x:Number = PAD;
         var caps:Array = this.selectCaps();
         i = 0;
         while(i < caps.length)
         {
            x += k.keycap(this,x,y,String(caps[i]),HsbKit.LABEL) + 6;
            i++;
         }
         var hint:TextField = k.text(13,HsbKit.LABEL,false,1.5);
         k.putCaps(hint,"$SELECT SYSTEM","SELECT SYSTEM");
         k.fit(hint,w - PAD - x - 3);
         this.add(hint,x + 3,y + (capH - hint.height) / 2);
         // A press here goes back to the overview, as the game's own "select system" entry.
         this.hit(PAD - 4,y - 4,inner + 8,capH + 8,"overview");
         y += capH + 16;
         k.card(this.graphics,0,0,w,y);
         this.boxW = w;
         this.boxH = y;
      }

      // The keys that pick a system: the pair bound to the game's up and down events, else
      // its "Pan" control, else the two arrows the mockup shows.
      private function selectCaps():Array
      {
         var up:String = this.hsb.keyName("PanUp");
         var down:String = this.hsb.keyName("PanDown");
         if(up.length > 0 && down.length > 0) { return [up,down]; }
         var pan:String = this.hsb.keyName("Pan");
         if(pan.length > 0) { return [pan]; }
         return ["\u2191","\u2193"];
      }

      // Ship Overview, or the card of the system the game says is picked (from ModuleInfo,
      // the feed the game's own module card on this page is filled from), or no card while
      // the game shows neither.
      private function paintInfo():void
      {
         var mode:String = infoMode(this.cardOn,this.hsb.dHangarInfo);
         if(mode == INFO_SYSTEM) { this.paintSystemCard(this.hsb.dModule); }
         else if(mode == INFO_OVERVIEW) { this.paintOverview(); }
         else { this.clear(this.infoBox); }
      }

      private function paintOverview():void
      {
         var b:HsbBox = this.infoBox;
         b.wipe();
         var k:HsbKit = this.kit;
         var w:Number = k.u(CARD_WIDTH);
         var y:Number = this.head(b,"$SHIP OVERVIEW","SHIP OVERVIEW",w);
         var rows:Array = overviewRows(this.hsb.dShipStats);
         var pitch:Number = k.u(STAT_ROW);
         var i:int = 0;
         while(i < rows.length)
         {
            this.statRow(b,y,pitch,w,rows[i],i < rows.length - 1);
            // The reactor is a system of its own in the game: its row selects it.
            if(String(rows[i].id).length > 0) { b.hit(PAD - 4,y,w - PAD * 2 + 8,pitch,String(rows[i].id)); }
            y += pitch;
            i++;
         }
         y += 14;
         k.card(b.graphics,0,0,w,y);
         b.boxW = w;
         b.boxH = y;
      }

      // One overview row: the label on the left; from the right edge, the chip or unit and the value.
      private function statRow(param1:HsbBox, param2:Number, param3:Number, param4:Number, param5:Object, param6:Boolean):void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = param1.gfx;
         var r:Object = param5;
         var l:TextField = k.text(13,HsbKit.MUTED,false,1.5);
         k.putCaps(l,String(r.key),String(r.word));
         k.fit(l);
         param1.add(l,PAD,param2 + (param3 - l.height) / 2);
         var x:Number = param4 - PAD;
         var chipH:Number = k.u(20);
         if(r.chip != null)
         {
            var tone:String = String(r.chip.tone);
            var ink:uint = tone == "ok" ? HsbKit.GREEN : (tone == "warn" ? HsbKit.ORANGE : HsbKit.LABEL);
            var bg:uint = tone == "ok" ? HsbKit.GREEN_BG : (tone == "warn" ? HsbKit.ORANGE_BG : HsbKit.HEAD);
            var ct:TextField = k.text(12,ink,true,1);
            k.putCaps(ct,String(r.chip.key),String(r.chip.word));
            k.put(ct,ct.text + String(r.chip.tail));
            k.fit(ct);
            var cw:Number = ct.width + 14;
            x -= cw;
            k.fill(g,x,param2 + (param3 - chipH) / 2,cw,chipH,5,bg,1);
            param1.add(ct,x + (cw - ct.width) / 2,param2 + (param3 - ct.height) / 2);
            x -= 8;
         }
         var pairs:Array = r.pairs as Array;
         if(pairs != null)
         {
            var p:int = pairs.length - 1;
            while(p >= 0)
            {
               x = this.valueAt(param1,x,param2,param3,String(pairs[p].value),"",16,HsbKit.TEXT);
               var pn:TextField = k.text(13,HsbKit.MUTED,false,1.5);
               k.put(pn,pairs[p].name);
               k.put(pn,pn.text.toUpperCase());
               k.fit(pn);
               x -= pn.width + 3;
               param1.add(pn,x,param2 + (param3 - pn.height) / 2);
               x -= 14;
               p--;
            }
         }
         else if(String(r.value).length > 0)
         {
            x = this.valueAt(param1,x,param2,param3,String(r.value),String(r.unit),16,HsbKit.TEXT);
         }
         var diff:Number = Number(r.diff);
         if(diff > 0 || diff < 0)
         {
            // A change the game previews sits right after the label, clear of the value.
            k.diffChip(param1,PAD + l.width + 8,param2 + (param3 - chipH) / 2,(diff > 0 ? "+" : "-") + HsbKit.num(Math.abs(diff)),diff > 0);
         }
         if(param6) { k.hline(g,PAD,param2 + param3 - 1,param4 - PAD * 2,HsbKit.EDGE,0.7); }
      }

      // The picked system, as the game's own module card words it: name, stats, mass and
      // value, description, required skills. Inputs: the ModuleInfo data, the same fields
      // the builder's module card reads. Numbers follow the builder's module card.
      private function paintSystemCard(param1:Object):void
      {
         var b:HsbBox = this.infoBox;
         b.wipe();
         var k:HsbKit = this.kit;
         var g:Graphics = b.gfx;
         var w:Number = k.u(CARD_WIDTH);
         var inner:Number = w - PAD * 2;
         var title:TextField = k.text(13,k.accent,true,2);
         title.multiline = true;
         title.wordWrap = true;
         title.width = inner;
         k.put(title,param1.sModuleName);
         k.put(title,title.text.toUpperCase());
         title.height = title.textHeight + 6;
         b.add(title,PAD,18);
         var y:Number = 18 + title.height + 8;
         k.hline(g,PAD,y,inner,HsbKit.EDGE,1);
         y += 1 + 10;
         var pitch:Number = k.u(STAT_ROW);
         var stats:Array = param1.aStats as Array;
         var count:int = stats == null ? 0 : Math.min(stats.length,MAX_STATS);
         var i:int = 0;
         while(i < count)
         {
            var stat:Object = stats[i];
            // The game's label, translated by the field, then in capitals.
            var lab:TextField = k.text(13,HsbKit.MUTED,false,1.5);
            k.put(lab,stat.text);
            if(lab.text.length > 0 && lab.text.charAt(0) != "$") { k.put(lab,lab.text.toUpperCase()); }
            k.fit(lab,inner - 110);
            b.add(lab,PAD,y + (pitch - lab.height) / 2);
            this.valueAt(b,w - PAD,y,pitch,HorizonShipBuilder.statText(stat),"",16,HsbKit.TEXT);
            k.hline(g,PAD,y + pitch - 1,inner,HsbKit.EDGE,0.7);
            y += pitch;
            i++;
         }
         this.statRow(b,y,pitch,w,row("$MASS","MASS",HsbKit.num(param1.iModuleMass)),true);
         y += pitch;
         this.statRow(b,y,pitch,w,row("$VALUE","VALUE",HsbKit.num(param1.iModuleCost),"CR"),false);
         y += pitch;
         if(param1.sDescription != null && String(param1.sDescription).length > 0)
         {
            y += 8;
            var desc:TextField = k.text(13,HsbKit.LABEL);
            desc.multiline = true;
            desc.wordWrap = true;
            desc.width = inner;
            k.put(desc,param1.sDescription);
            desc.height = desc.textHeight + 6;
            b.add(desc,PAD,y);
            y += desc.height;
         }
         var skills:Array = param1.aRequiredAttributes as Array;
         var need:int = skills == null ? 0 : Math.min(skills.length,MAX_SKILLS);
         if(need > 0)
         {
            y += 10;
            k.hline(g,PAD,y,inner,HsbKit.EDGE,1);
            y += 1 + 6;
            i = 0;
            while(i < need)
            {
               var skill:Object = skills[i];
               var owned:Boolean = skill.bHasSkill == true;
               var sk:TextField = k.text(13,owned ? HsbKit.TEXT : HsbKit.RED);
               k.put(sk,skill.sName);
               k.fit(sk,inner - 110);
               b.add(sk,PAD,y + (pitch - sk.height) / 2);
               var rk:TextField = k.text(13,owned ? HsbKit.LABEL : HsbKit.RED,false,0,"right");
               k.put(rk,"$(Rank #)");
               k.put(rk,GlobalFunc.DoSubstitutions(rk.text,[skill.uRank]));
               rk.width = 104;
               b.add(rk,w - PAD - 104,y + (pitch - rk.height) / 2);
               y += pitch;
               i++;
            }
         }
         y += 14;
         k.card(b.graphics,0,0,w,y);
         b.boxW = w;
         b.boxH = y;
      }

      // The game's prompts with the keys bound to them. A press sends the prompt's own event.
      private function paintPrompts():void
      {
         var b:HsbBox = this.promptBox;
         b.wipe();
         b.boxW = 0;
         b.boxH = 0;
         var list:Array = this.hsb.dHelp;
         if(!this.promptsOn || list == null) { return; }
         var k:HsbKit = this.kit;
         var g:Graphics = b.gfx;
         var h:Number = k.u(PROMPT_HEIGHT);
         var capH:Number = k.u(22);
         var x:Number = 18;
         var drawn:int = 0;
         var i:int = 0;
         while(i < list.length)
         {
            var hint:Object = list[i];
            if(hint != null && hint.bDisplayed != false)
            {
               if(drawn > 0)
               {
                  k.vline(g,x + 11,(h - 20) / 2,20,RULE,1);
                  x += 23;
               }
               var start:Number = x;
               var main:Boolean = String(hint.sEvent) == MAIN_EVENT;
               var cap:String = this.hsb.keyName(String(hint.sEvent));
               if(cap.length > 0) { x += k.keycap(b,x,(h - capH) / 2,cap,main ? k.accent : HsbKit.LABEL) + 9; }
               var lab:TextField = k.text(13,main ? HsbKit.TEXT : HsbKit.LABEL,main,1.5);
               k.put(lab,hint.sText);
               if(lab.text.length > 0 && lab.text.charAt(0) != "$") { k.put(lab,lab.text.toUpperCase()); }
               if(hint.sHoldText != null && String(hint.sHoldText).length > 0)
               {
                  var hold:TextField = k.text(13,HsbKit.TEXT);
                  k.put(hold,hint.sHoldText);
                  k.put(lab,lab.text + " / " + hold.text.toUpperCase());
               }
               k.fit(lab);
               b.add(lab,x,(h - lab.height) / 2);
               x += lab.width + 11;
               b.hit(start - 6,0,x - start + 6,h,"hint",String(hint.sEvent));
               drawn++;
            }
            i++;
         }
         if(drawn == 0) { return; }
         var w:Number = x + 7;
         k.card(b.graphics,0,0,w,h,10);
         b.boxW = w;
         b.boxH = h;
      }

      // ---- input (pointer only; keys stay with the game) ------------------------------------

      // True for the four plain cards, whose presses the hub hands to onAct here.
      internal function owns(param1:HsbBox):Boolean
      {
         return param1 == this.nameBox || param1 == this.creditsBox || param1 == this.infoBox || param1 == this.promptBox;
      }

      // The pointer moved over the Ship Systems card: entering a system's row selects that
      // system, as rolling onto the game's own meter does. (-1,-1) means it left the card.
      override internal function onHover(param1:Number, param2:Number):void
      {
         var r:Object = param1 < 0 && param2 < 0 ? null : this.hitAt(param1,param2);
         var clip:String = r != null && String(r.id) == "sys" ? String(r.data) : "";
         if(clip == this.hoverClip) { return; }
         this.hoverClip = clip;
         if(clip.length > 0) { this.select(clip); }
      }

      // Purpose: act on a press. Inputs: the control's id and data.
      // Outputs: "hint" sends the game's event for a prompt or a ship key; "sys" selects the
      //    system and presses the game's own meter (which opens that system's upgrades);
      //    "overview" and "reactor" select the game's two other entries.
      // Dependencies: the hub's sendHint, overNative and clickNative.
      override internal function onAct(param1:String, param2:*):void
      {
         switch(param1)
         {
            case "hint": this.hsb.sendHint(String(param2)); break;
            case "sys":
               if(this.select(String(param2))) { this.hsb.clickNative(child(powerPanel(this.hsb.hostClip()),String(param2)) as EventDispatcher); }
               break;
            case "overview": this.select(OVERVIEW_CLIP); break;
            case "reactor": this.select(REACTOR_CLIP); break;
         }
      }

      // Rolls onto one of the game's own selectables. Outputs: true when it was delivered;
      // the Ship Systems card is then repainted to show the game's new selection.
      private function select(param1:String):Boolean
      {
         if(!this.hsb.overNative(child(powerPanel(this.hsb.hostClip()),param1) as EventDispatcher)) { return false; }
         this.touch("systems");
         this.hsb.mark("Hangar");
         return true;
      }
   }
}
