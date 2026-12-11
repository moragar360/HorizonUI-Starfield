package
{
   import flash.display.Graphics;
   import flash.events.EventDispatcher;
   import flash.text.TextField;

   // Purpose: the system strip of the Upgrade Ship screen (the row of the ship's systems the
   //    game shows at the bottom of the builder after "Upgrade Ship" on the hangar page) in
   //    the builder's look: one cell per system the game has in view, with its type and its
   //    name, the selected one marked, and the two keys that step through them at the ends.
   // Inputs, through the hub: SystemUpgradeData {aSystemEntries: [{sSystemName, sSystemType,
   //    bSystemDisabled}]}; ShipBuilderHelpList and ControlMapData (the two step keys); and
   //    the game's own strip, SystemUpgrade_mc, whose entry clips (ENTRY_CLIPS) say which
   //    systems are in view (each one's Index into the list) and which one is selected (the
   //    frame label SELECTED). The game scrolls that window itself; this strip only reads it.
   // Outputs: drawing only, plus the same events the game's own controls send: a press on a
   //    cell clicks the game's own (hidden) entry, whose handler selects the system and tells
   //    the game; a press on a step key sends that prompt's own event
   //    (ShipEditor_OnHintButtonActivated), as the prompt bar does.
   // Keys stay with the game on this strip. A selection the game moved without a feed is
   //    caught on the hub's passes after an input event (selectionMoved); an idle frame
   //    reads nothing.
   // Fallback: gate() names what is missing; the hub then leaves the strip to the game.
   // Dependencies: HorizonShipBuilder (dUpgrade, dHelp, keyName, sendHint, clickNative,
   //    hostClip, mark), HsbHangar (its readers of a game clip), HsbKit, HsbBox.
   // Known limits: the document's clip, feed and field names were checked against the
   //    scripts of the current movie (game 1.16.244.0). The strip's own entry clips, their
   //    Index and their frame label are checked at run time only (gate). Nothing was run in
   //    the game yet. The strip is off when Layout/HangarRestyle is 0, with the hangar page.
   // Runs on a feed, a key map change, a restyle or a selection the game moved. Nothing here
   //    runs per frame, on a timer or reads a file.
   // Author: Moragar. Last modified: 2026-12-11.
   public class HsbUpgrade extends HsbBox
   {
      // The game's strip on the document, and the entries it shows at most at one time.
      internal static const CLIP:String = "SystemUpgrade_mc";
      internal static const ENTRY_CLIPS:Array = ["SystemEntry1_mc","SystemEntry2_mc","SystemEntry3_mc","SystemEntry4_mc","SystemEntry5_mc"];
      // The frame label the game gives its selected entry.
      internal static const SELECTED:String = "Selected";
      // The game's events that step to the previous and the next system.
      internal static const PREVIOUS:String = "PrevCategory";
      internal static const NEXT:String = "NextCategory";
      // Mockup lengths at 1920x1080 (grown with the text in the large-text movie).
      private static const CELL_WIDTH:Number = 176;
      // A cell with a one-line name, and what a second name line adds.
      private static const CELL_HEIGHT:Number = 52;
      private static const NAME_LINE:Number = 18;
      private static const CELL_GAP:Number = 6;
      private static const CELL_PAD:Number = 10;
      private static const PAD:Number = 10;
      private static const CAP_GAP:Number = 10;

      private var hsb:HorizonShipBuilder;
      internal var showing:Boolean = false;
      // What the strip last drew (stamp): compared with the game's entries after an input event.
      private var drawn:String = "";

      public function HsbUpgrade(param1:HsbKit, param2:HorizonShipBuilder)
      {
         super(param1,"HsbUpgrade");
         this.hsb = param2;
         this.show(false);
      }

      // ---- what the game shows (no drawing; tested under Node) ------------------------------

      // True when the game marks an entry clip as the selected one.
      internal static function selected(param1:Object):Boolean
      {
         return String(HsbHangar.child(param1,"currentFrameLabel")) == SELECTED || String(HsbHangar.child(param1,"currentLabel")) == SELECTED;
      }

      // Purpose: decide whether Horizon can draw the strip from what the game gave.
      // Inputs: the game's SystemUpgrade_mc clip and the latest SystemUpgradeData (null
      //    until sent).
      // Outputs: "" when everything the strip reads is there; else one word for the log:
      //    the first thing missing ("clip:SystemEntry3_mc", "data:aSystemEntries", "empty",
      //    "index:SystemEntry1_mc" for an entry that does not say which system it shows,
      //    "range:..." for one that names a system the list lacks, "entry:sSystemName",
      //    "noentry" when the game shows no entry). The hub then leaves the strip to the game.
      // Dependencies: ENTRY_CLIPS, HsbHangar.child and has.
      // Author: Moragar. Last modified: 2026-12-11.
      internal static function gate(param1:Object, param2:Object):String
      {
         if(param1 == null) { return "clip:" + CLIP; }
         if(param2 == null) { return "data:-"; }
         if(!(param2.aSystemEntries is Array)) { return "data:aSystemEntries"; }
         var list:Array = param2.aSystemEntries as Array;
         if(list.length == 0) { return "empty"; }
         var inView:int = 0;
         var i:int = 0;
         while(i < ENTRY_CLIPS.length)
         {
            var name:String = String(ENTRY_CLIPS[i]);
            var c:Object = HsbHangar.child(param1,name);
            if(c == null) { return "clip:" + name; }
            if(c.visible != false)
            {
               if(!HsbHangar.has(c,"Index")) { return "index:" + name; }
               var at:int = int(c.Index);
               if(at < 0 || at >= list.length || list[at] == null) { return "range:" + name; }
               if(!HsbHangar.has(list[at],"sSystemName")) { return "entry:sSystemName"; }
               inView++;
            }
            i++;
         }
         return inView > 0 ? "" : "noentry";
      }

      // Purpose: the cells to draw. Inputs: the game's SystemUpgrade_mc clip and the latest
      //    SystemUpgradeData. Outputs: one row per entry the game has in view, in its order:
      //    {clip (the entry's name), index (into the list), name, type, off (the game
      //    disabled it), on (the game's selected one)}. An entry the gate would refuse is
      //    left out. Dependencies: ENTRY_CLIPS, selected.
      // Author: Moragar. Last modified: 2026-12-11.
      internal static function rows(param1:Object, param2:Object):Array
      {
         var out:Array = [];
         if(param1 == null || param2 == null || !(param2.aSystemEntries is Array)) { return out; }
         var list:Array = param2.aSystemEntries as Array;
         var i:int = 0;
         while(i < ENTRY_CLIPS.length)
         {
            var c:Object = HsbHangar.child(param1,String(ENTRY_CLIPS[i]));
            if(c != null && c.visible != false && HsbHangar.has(c,"Index"))
            {
               var at:int = int(c.Index);
               var e:Object = at >= 0 && at < list.length ? list[at] : null;
               if(e != null && HsbHangar.has(e,"sSystemName"))
               {
                  out.push({
                     "clip":String(ENTRY_CLIPS[i]),
                     "index":at,
                     "name":String(e.sSystemName),
                     "type":HsbHangar.has(e,"sSystemType") ? String(e.sSystemType) : "",
                     "off":HsbHangar.flag(e,"bSystemDisabled"),
                     "on":selected(c)
                  });
               }
            }
            i++;
         }
         return out;
      }

      // The systems in view and the selected one, as one word: "0,1+,2-" (+ selected, - disabled).
      internal static function stamp(param1:Array):String
      {
         var out:Array = [];
         var i:int = 0;
         while(i < param1.length)
         {
            out.push(int(param1[i].index) + (param1[i].on == true ? "+" : "") + (param1[i].off == true ? "-" : ""));
            i++;
         }
         return out.join(",");
      }

      // ---- state ------------------------------------------------------------------------

      // Purpose: show or hide the strip. Inputs: whether Horizon draws it.
      // Outputs: the strip's visibility. Turning off empties it, so nothing of an old ship
      //    is kept and it takes no press.
      internal function show(param1:Boolean):void
      {
         if(!param1 && this.showing)
         {
            this.wipe();
            this.boxW = 0;
            this.boxH = 0;
            this.drawn = "";
         }
         this.showing = param1;
         this.visible = param1;
      }

      // Purpose: catch a selection the game changed without sending a feed (a key the game
      //    handled itself, or its own answer to a press here). Inputs: none (the game's
      //    entry clips). Outputs: true when they no longer show what the strip drew.
      // Dependencies: the hub asks on its settle passes after an event while the strip is
      //    drawn, never on an idle frame. Five clips are read, nothing is drawn.
      internal function selectionMoved():Boolean
      {
         return this.showing && stamp(rows(HsbHangar.child(this.hsb.hostClip(),CLIP),this.hsb.dUpgrade)) != this.drawn;
      }

      // ---- drawing ------------------------------------------------------------------------

      // The key cap of one step event, or "" when the game's prompts do not offer that step
      // (the strip then draws no cap, so a press never sends an event the game did not list).
      private function stepCap(param1:String, param2:String):String
      {
         var list:Array = this.hsb.dHelp;
         var i:int = 0;
         while(list != null && i < list.length)
         {
            var hint:Object = list[i];
            if(hint != null && hint.bDisplayed != false && String(hint.sEvent) == param1)
            {
               var cap:String = this.hsb.keyName(param1);
               // No key bound (or named) for the event: an arrow still gives the mouse a target.
               return cap.length > 0 ? cap : param2;
            }
            i++;
         }
         return "";
      }

      // Purpose: a system's name as one or two lines that fit a cell, so a long name is
      //    read whole where it can be. Inputs: the name, its color, the room.
      // Outputs: one field when the name fits; else two, broken between words, the second
      //    ending in an ellipsis when even two lines are short. A first word wider than the
      //    room gives one line with an ellipsis. Dependencies: HsbKit.text, put, fit.
      //    Measures at most one text per word, when the strip is painted.
      private function nameLines(param1:String, param2:uint, param3:Number):Array
      {
         var k:HsbKit = this.kit;
         var first:TextField = k.text(14,param2,true);
         k.put(first,param1);
         k.put(first,first.text.toUpperCase());
         var whole:String = first.text;
         if(k.fit(first) <= param3) { return [first]; }
         var words:Array = whole.split(" ");
         var n:int = words.length - 1;
         while(n > 0)
         {
            k.put(first,words.slice(0,n).join(" "));
            if(k.fit(first) <= param3) { break; }
            n--;
         }
         if(n <= 0)
         {
            k.put(first,whole);
            k.fit(first,param3);
            return [first];
         }
         var second:TextField = k.text(14,param2,true);
         k.put(second,words.slice(n).join(" "));
         k.fit(second,param3);
         return [first,second];
      }

      // Purpose: draw the strip from the game's entries. Inputs: none (the hub's latest
      //    SystemUpgradeData and the game's clip). Outputs: the strip redrawn and its size
      //    set; the hub places it next. Dependencies: the hub calls this only while the
      //    strip is shown and gate() passed.
      // Author: Moragar. Last modified: 2026-12-11.
      internal function paintStrip():void
      {
         this.wipe();
         this.boxW = 0;
         this.boxH = 0;
         var list:Array = rows(HsbHangar.child(this.hsb.hostClip(),CLIP),this.hsb.dUpgrade);
         this.drawn = stamp(list);
         if(list.length == 0) { return; }
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var cellW:Number = k.u(CELL_WIDTH);
         var room:Number = cellW - CELL_PAD * 2;
         // Every cell is as tall as the one whose name needs two lines.
         var names:Array = [];
         var tall:Boolean = false;
         var n:int = 0;
         while(n < list.length)
         {
            names.push(this.nameLines(String(list[n].name),list[n].off == true ? HsbKit.DIM : HsbKit.TEXT,room));
            if((names[n] as Array).length > 1) { tall = true; }
            n++;
         }
         var cellH:Number = k.u(CELL_HEIGHT + (tall ? NAME_LINE : 0));
         var capH:Number = k.u(22);
         var h:Number = cellH + PAD * 2;
         var x:Number = PAD;
         var prev:String = this.stepCap(PREVIOUS,"\u2190");
         var next:String = this.stepCap(NEXT,"\u2192");
         if(prev.length > 0)
         {
            var pw:Number = k.keycap(this,x + 2,(h - capH) / 2,prev,HsbKit.LABEL);
            this.hit(0,0,x + 2 + pw + CAP_GAP / 2,h,"step",PREVIOUS);
            x += 2 + pw + CAP_GAP;
         }
         var i:int = 0;
         while(i < list.length)
         {
            var r:Object = list[i];
            var on:Boolean = r.on == true;
            var off:Boolean = r.off == true;
            k.fill(g,x,PAD,cellW,cellH,8,on ? HsbKit.SELECT : HsbKit.ROW,1);
            if(on)
            {
               k.outline(g,x,PAD,cellW,cellH,8,k.accent,1,1);
               k.fill(g,x + 4,PAD + 8,3,cellH - 16,1.5,k.accent,1);
            }
            var type:TextField = k.text(12,off ? HsbKit.DIM : (on ? k.accent : HsbKit.MUTED),false,1.5);
            k.put(type,r.type);
            k.put(type,type.text.toUpperCase());
            k.fit(type,room);
            var lines:Array = names[i] as Array;
            var lineH:Number = (lines[0] as TextField).height - 4;
            var typeH:Number = type.text.length > 0 ? type.height : 0;
            var top:Number = PAD + (cellH - (typeH + lineH * lines.length + 4)) / 2;
            if(typeH > 0) { this.add(type,x + CELL_PAD,top); }
            var l:int = 0;
            while(l < lines.length)
            {
               this.add(lines[l] as TextField,x + CELL_PAD,top + typeH + l * lineH);
               l++;
            }
            // A system the game disabled takes no press, as on the game's own strip.
            if(!off) { this.hit(x,PAD,cellW,cellH,"sys",String(r.clip)); }
            x += cellW;
            if(i < list.length - 1) { x += CELL_GAP; }
            i++;
         }
         if(next.length > 0)
         {
            x += CAP_GAP;
            var nw:Number = k.keycap(this,x,(h - capH) / 2,next,HsbKit.LABEL);
            this.hit(x - CAP_GAP / 2,0,nw + 2 + CAP_GAP / 2 + PAD,h,"step",NEXT);
            x += nw + 2;
         }
         var w:Number = x + PAD;
         k.card(this.graphics,0,0,w,h,12);
         this.boxW = w;
         this.boxH = h;
      }

      // ---- input (pointer only; keys stay with the game) ------------------------------------

      // Purpose: act on a press. Inputs: the control's id and data.
      // Outputs: "sys" clicks the game's own entry for that cell (the game selects the
      //    system and opens its upgrades); "step" sends the game's own event for the
      //    previous or the next system. The strip is then marked, so it is redrawn from what
      //    the game shows after it answered.
      // Dependencies: the hub's clickNative, sendHint and mark.
      // Author: Moragar. Last modified: 2026-12-11.
      override internal function onAct(param1:String, param2:*):void
      {
         switch(param1)
         {
            case "sys":
               if(this.hsb.clickNative(HsbHangar.child(HsbHangar.child(this.hsb.hostClip(),CLIP),String(param2)) as EventDispatcher)) { this.hsb.mark("Upgrade"); }
               break;
            case "step":
               this.hsb.sendHint(String(param2));
               this.hsb.mark("Upgrade");
               break;
         }
      }
   }
}
