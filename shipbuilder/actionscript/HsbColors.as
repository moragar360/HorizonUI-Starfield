package
{
   import flash.display.Graphics;
   import flash.system.Capabilities;
   import flash.text.TextField;

   // Purpose: the Colors panel from gold mockups 6 and 7, in the browser's slot while the game's
   //    color mode is open: the current color of each slot, a slider editor per slot, color
   //    schemes (starter, yours, imported) with preview, accept, cancel, save, import and export.
   // Inputs: ColorInitializationData (slot tabs), ColorSelectionData (selected slot, control
   //    and its hue, saturation and brightness), ColorSwatchesHue/Saturation/Brightness (the
   //    game's own slider gradients), ColorSwatchesRecentUI; scheme files via the DLL.
   // Outputs: the vanilla picker's own events: ShipEditor_OnColorPickerTabChanged {tabIndex},
   //    ShipEditor_OnColorPickerControlChanged {control}, ShipEditor_OnColorSliderMouseInput
   //    {sliderValue 0..1}, ShipEditor_OnRecentColorSwatchClicked {swatchIndex}; Accept goes
   //    through the game's hint (ShipEditor_OnHintButtonActivated). Scheme files are written to
   //    Data\Interface\HorizonUI\shipbuilder\schemes\user\ by the DLL, each as a new file.
   // Dependencies: HorizonShipBuilder (send, fileOp, writeShare, keyName, hintEvent, text
   //    input), HsbKit.
   // Backend limits shown in the panel: the game has no "apply to" choice (colors go to the
   //    parts selected before color mode, which the row states) and no way to read a part that
   //    is not selected, so TAKE FROM PART copies the colors of the parts selected now and
   //    APPLY TAKEN previews them later. Closing Colors keeps that copy, so other parts can
   //    be selected and Colors opened again. Choosing a scheme drops the copy: the scheme
   //    is then what applies, and APPLY TAKEN is hidden. Any scheme can be pinned; pinned
   //    rows sort to the top in pin order. A scheme of yours can be deleted after a
   //    confirm; a starter cannot. Pins and those deletions are kept in
   //    schemes\user\.HorizonSchemeState.ini. Scheme files are never rewritten or removed.
   //    Hex values are worked out from hue, saturation and
   //    brightness (marked with ~). Applying a scheme steps the
   //    picker through its slots one frame at a time, waits until the game reports that
   //    slot's hue, saturation and brightness (a tab index alone is not a color), then
   //    returns to the slot and control the player had, also when the walk starts while
   //    another is still running. The walk then reads each slot it set by entering it
   //    again. A report from before that read, or no report, is not a match, so the slot
   //    is sent once more and that second pass does not tour the tabs again (the tour was
   //    reverting the color on the first click). applySlots, checkApply.
   // Author: Moragar. Last modified: 2026-12-14.
   public class HsbColors extends HsbBox
   {
      // The key box inside a cap button: room around the key's name, and the widest a
      // name may get before it ends in an ellipsis.
      private static const CAP_PAD:Number = 10;
      private static const CAP_TEXT_MAX:Number = 96;

      private static const HUE:int = 0;
      private static const SATURATION:int = 1;
      private static const BRIGHTNESS:int = 2;
      private static const RECENT:int = 3;
      private static const TAB_WAIT_FRAMES:int = 20;
      // How often an apply walk sends again the slots the game does not show after it. One:
      // the walk is a few queued steps after a press, never a loop.
      private static const APPLY_RESENDS:int = 1;
      // How far red, green or blue (0..255) may be from the color asked for and still count
      // as that color: the game may round a slider value, and one hundredth of the hue
      // slider is up to 15 of 255 on one channel.
      private static const COLOR_SLACK:int = 16;
      // A second pass whose reported color already equals the target nudges the slider by
      // this much and then sends the target. The game's slider does not apply a value it
      // already shows, so an equal send is a no-op. 0.08 is past COLOR_SLACK (16 of 255),
      // so the nudge cannot be counted as the target color.
      private static const NUDGE:Number = 0.08;
      private static const SCHEME_FOLDER:String = "Data\\Interface\\HorizonUI\\shipbuilder\\schemes\\user\\";
      private static const NAME_MAX:int = 32;
      private static const STARTERS:Array = [["Frontier blue",[0x2E5E8C,0xE4E8EC,0x2B3036]],["Militia red",[0xA8322D,0xD9D4CC,0x2B2B2E]],["Stealth black",[0x1E2124,0x3A3D33,0x7A7F85]],["Corporate white",[0xF0F2F4,0x9EA4AA,0xC9A43A]]];

      private var hsb:HorizonShipBuilder;
      private var tabs:Array;
      private var sel:Object;
      private var slots:Object;
      // seen[tab] is the seenGen value at the last report that carried a real color.
      // A check trusts a slot only when its seen value is newer than the mark taken
      // after the values were sent (job.stamp). A tab-only report does not bump it.
      private var seen:Object;
      private var seenGen:int = 0;
      private var recent:Array;
      private var grads:Object;
      private var schemes:Array;
      private var chosen:int = -1;
      internal var previewing:Boolean = false;
      private var before:Object;
      private var exported:Object;
      private var steps:Array;
      // The apply walk in flight: {slots: the colors asked for, tries: resends so far}.
      // Null when no scheme, taken colors or cancel is being applied.
      private var job:Object = null;
      private var waitTab:int = -1;
      private var waitUntil:int = 0;
      // True while the wait is for a color, not merely for the tab index. A report that
      // names the tab and carries no hue must not end it: that is how COLOR 3 stayed
      // on Reading while the walk moved on.
      private var waitRead:Boolean = false;
      private var waitStep:Object = null;
      // The slot and control the player had when the running walk began. While a walk runs, sel
      // shows the slot the walk is on, so a walk started then must not take its way home from sel.
      private var walkHome:int = 0;
      private var walkCtl:int = HUE;
      private var openSlot:int = -1;
      private var naming:Boolean = false;
      // What the name field is for: "save" (SAVE AS SCHEME) or "export" (EXPORT, named copy).
      private var nameMode:String = "save";
      // The colors TAKE FROM PART copied. Kept when Colors closes, so they can be applied to
      // other parts (APPLY TAKEN). Cleared when a scheme is chosen (preview), because that
      // scheme is then what applies. Null until something was taken, and after a scheme.
      private var taken:Array = null;
      private var takenNote:String = "";
      // Pin order (scheme names) and the user scheme files removed from the list.
      // Kept in memory across a close, and in the schemes state file across a visit.
      private var pins:Array;
      private var gone:Array;
      // True while the delete question is up. The hub then holds Enter and Tab.
      internal var asking:Boolean = false;
      private var askAt:int = -1;
      private var stateReady:Boolean = false;
      // The player's language, read once. Empty until the first phrase is drawn.
      private var lang:String = "";
      private var nameText:String = "";
      private var listed:Boolean = false;
      private var note1:String = "";
      private var scroll:int = 0;
      private var rowsShown:int = 0;
      private var sliderKind:int = -1;
      private var sliderX:Number = 0;
      private var sliderW:Number = 0;
      private var pendingValue:Number = -1;
      private var wasOn:Boolean = false;

      public function HsbColors(param1:HsbKit, param2:HorizonShipBuilder)
      {
         super(param1,"HsbColors");
         this.hsb = param2;
         this.tabs = [];
         this.slots = {};
         this.seen = {};
         this.recent = [];
         this.grads = {};
         this.steps = [];
         this.schemes = [];
         this.pins = [];
         this.gone = [];
         var i:int = 0;
         while(i < STARTERS.length)
         {
            var cols:Array = STARTERS[i][1] as Array;
            this.schemes.push({"name":String(STARTERS[i][0]),"source":"starter","author":"","file":"","slots":[HsbKit.toHsb(uint(cols[0])),HsbKit.toHsb(uint(cols[1])),HsbKit.toHsb(uint(cols[2]))]});
            i++;
         }
         this.boxW = param1.lrg ? 560 : 501;
         this.boxH = 400;
      }

      // ---- game data -----------------------------------------------------------------------

      internal function onInit(param1:Object):void
      {
         var list:Array = param1.aTabs as Array;
         this.tabs = [];
         var i:int = 0;
         while(list != null && i < list.length)
         {
            var t:TextField = this.kit.text(13,0);
            this.kit.put(t,list[i].sText);
            this.tabs.push({"text":t.text,"enabled":list[i].bEnabled != false});
            i++;
         }
         var start:Object = param1.aSelection;
         if(start != null) { this.onSelection(start); }
         // The slot walk only while the game's color picker is up: tab switches sent while it
         // is hidden are never confirmed (one "slot wait timeout" per slot at every open).
         if(Boolean(param1.bVisible) && this.visible) { this.discover(); }
      }

      internal function onSelection(param1:Object):void
      {
         this.sel = param1;
         var tab:int = int(param1.iSelectedTab);
         // ColorInitializationData.aSelection carries only the tab and control (vanilla reads
         // nothing else), so a slot color is kept only when all three values are numbers.
         var hsbNow:Array = [Number(param1.fHue),Number(param1.fSaturation),Number(param1.fBrightness)];
         var got:Boolean = !isNaN(hsbNow[0]) && !isNaN(hsbNow[1]) && !isNaN(hsbNow[2]);
         if(got)
         {
            this.slots[tab] = hsbNow;
            this.seenGen++;
            this.seen[tab] = this.seenGen;
         }
         // A tab index with no color is the game acknowledging the switch, not the slot's color.
         if(this.waitTab >= 0 && tab == this.waitTab && (!this.waitRead || got))
         {
            this.waitTab = -1;
            this.waitRead = false;
            this.waitStep = null;
         }
      }

      internal function onRecent(param1:Array):void
      {
         this.recent = param1 != null ? param1 : [];
      }

      internal function onGradient(param1:int, param2:Array):void
      {
         this.grads[param1] = param2;
      }

      // Purpose: learn every enabled slot's color once, including the slot the picker
      //    opened on. The game reports a color when the picker arrives on that slot, and
      //    the opening selection often has no hue, so the open slot stays unread unless
      //    the walk leaves it and comes back. Inputs: tabs, slots, sel. Outputs: the
      //    queued visits (steps, each marked read so tick waits for a color). An apply
      //    walk in flight is left as it is. Dependencies: tick, loadSchemes. Called when
      //    the picker comes up (tick) and on ColorInitializationData (onInit); never per frame.
      // Author: Moragar. Last modified: 2026-12-13.
      private function discover():void
      {
         if(this.tabs.length == 0) { return; }
         // An apply in flight is kept. The game can send ColorInitializationData while a
         // preview's walk runs (onInit calls this); with every slot already read, the queue
         // was emptied here, and the preview then showed as running with part of it unsent.
         if(this.job != null && this.walking())
         {
            this.hsb.note("COLORS walk kept left=" + this.steps.length);
            if(!this.listed) { this.loadSchemes(); }
            return;
         }
         if(!this.walking()) { this.walkHome = this.sel != null ? int(this.sel.iSelectedTab) : 0; }
         var home:int = this.walkHome;
         this.steps = [];
         var unknown:Array = [];
         var i:int = 0;
         while(i < this.tabs.length)
         {
            if(this.tabs[i].enabled == true && this.slots[i] == null) { unknown.push(i); }
            i++;
         }
         // The only unread slot is the one already on screen: leave through another enabled
         // slot so coming back makes the game report its color. Skipping it left COLOR 3
         // on Reading for the whole visit whenever the picker opened there.
         var here:int = this.sel != null ? int(this.sel.iSelectedTab) : home;
         if(unknown.length == 1 && int(unknown[0]) == here)
         {
            var other:int = -1;
            var t:int = 0;
            while(t < this.tabs.length && other < 0)
            {
               if(t != here && this.tabs[t].enabled == true) { other = t; }
               t++;
            }
            if(other >= 0) { this.steps.push({"kind":"tab","v":other,"read":true}); }
         }
         i = 0;
         while(i < unknown.length)
         {
            this.steps.push({"kind":"tab","v":int(unknown[i]),"read":true});
            i++;
         }
         if(this.steps.length > 0 && int(this.steps[this.steps.length - 1].v) != home) { this.steps.push({"kind":"tab","v":home,"read":true}); }
         if(!this.listed) { this.loadSchemes(); }
      }

      private function walking():Boolean
      {
         return this.steps.length > 0 || this.waitTab >= 0;
      }

      // One queued step per settle frame; a slot switch waits for the game's confirmation.
      // Runs only inside the hub's settle; it re-arms the settle while work remains.
      internal function tick():void
      {
         var on:Boolean = this.visible;
         if(!on && this.wasOn) { this.closed(); }
         if(on && !this.wasOn) { this.discover(); }
         this.wasOn = on;
         if(!on) { return; }
         if(this.pendingValue >= 0)
         {
            this.hsb.send("ShipEditor_OnColorSliderMouseInput",{"sliderValue":this.pendingValue});
            this.pendingValue = -1;
         }
         if(this.waitTab >= 0)
         {
            if(this.hsb.frame() < this.waitUntil) { this.hsb.settle(); return; }
            var again:Object = this.waitStep;
            this.waitTab = -1;
            this.waitRead = false;
            this.waitStep = null;
            // One more arrival. A slot the game never colors is named once and the walk goes on.
            if(again != null && again.read == true && int(again.tries) < 1)
            {
               again.tries = 1;
               this.steps.unshift(again);
            }
            else { this.hsb.note("COLORS slot unread"); }
         }
         if(this.steps.length == 0) { return; }
         var s:Object = this.steps.shift();
         if(s.kind == "tab")
         {
            this.hsb.send("ShipEditor_OnColorPickerTabChanged",{"tabIndex":int(s.v)});
            var need:Boolean = s.read == true || this.sel == null || int(this.sel.iSelectedTab) != int(s.v);
            if(need)
            {
               this.waitTab = int(s.v);
               this.waitRead = s.read == true;
               this.waitStep = s;
               this.waitUntil = this.hsb.frame() + TAB_WAIT_FRAMES;
               this.hsb.holdFor(int((TAB_WAIT_FRAMES + 2) * 1000 / 60));
            }
         }
         else if(s.kind == "ctl") { this.hsb.send("ShipEditor_OnColorPickerControlChanged",{"control":int(s.v)}); }
         else if(s.kind == "val") { this.hsb.send("ShipEditor_OnColorSliderMouseInput",{"sliderValue":Number(s.v)}); }
         else if(s.kind == "mark") { if(this.job != null) { this.job.stamp = this.seenGen; } }
         else if(s.kind == "check") { this.checkApply(); }
         if(this.steps.length == 0) { this.hsb.mark("Colors"); }
         // One queued step per settle frame: keep the settle while steps remain.
         else { this.hsb.settle(); }
      }

      private function closed():void
      {
         this.previewing = false;
         // A walk cut short by the picker going away is named in the log (counts only).
         if(this.job != null) { this.hsb.note("COLORS apply dropped left=" + this.steps.length); }
         this.job = null;
         this.steps = [];
         this.waitTab = -1;
         this.waitRead = false;
         this.waitStep = null;
         this.seen = {};
         this.openSlot = -1;
         this.naming = false;
         this.nameMode = "save";
         // The question holds Enter and Tab. Closing the picker must let them go on the next settle.
         var wasAsking:Boolean = this.asking;
         this.asking = false;
         this.askAt = -1;
         if(wasAsking) { this.hsb.mark("Colors"); }
         this.exported = null;
         this.slots = {};
         // A slider value held for the next tick must not reach the next Colors visit.
         this.pendingValue = -1;
         this.sliderKind = -1;
         if(this.hsb.textActive(this)) { this.hsb.endText(this); }
      }

      // ---- schemes -------------------------------------------------------------------------

      private function loadSchemes():void
      {
         this.listed = true;
         this.loadState();
         var self:HsbColors = this;
         this.hsb.fileOp("SCHEMES",["LIST"],"",function(param1:Boolean, param2:String):void
         {
            if(!param1) { self.note1 = "Could not read the schemes folder"; self.hsb.mark("Colors"); return; }
            var rows:Array = param2.length > 0 ? param2.split("\n") : [];
            var i:int = 0;
            while(i < rows.length && i < 40)
            {
               var bits:Array = String(rows[i]).split("\t");
               if(bits.length >= 2) { self.readScheme(String(bits[0]),String(bits[1])); }
               i++;
            }
            self.hsb.note("SCHEMES list n=" + Math.min(rows.length,40));
         });
      }

      private function readScheme(param1:String, param2:String):void
      {
         var self:HsbColors = this;
         this.hsb.fileOp("SCHEMES",["READ",param1,param2],"",function(param3:Boolean, param4:String):void
         {
            var s:Object = param3 ? parseScheme(param4) : null;
            if(s == null) { return; }
            s.source = param1 == "user" ? "user" : "pack";
            s.file = param2;
            // A scheme the player deleted stays gone, even when its file is still in the folder.
            if(param1 == "user" && self.isGone(param2)) { return; }
            var at:int = self.schemeByName(String(s.name));
            if(at >= 0 && String(self.schemes[at].source) != "starter") { self.schemes[at] = s; }
            else if(at < 0) { self.schemes.push(s); }
            if(self.stateReady) { self.orderSchemes(); }
            self.hsb.mark("Colors");
         });
      }

      private function schemeByName(param1:String):int
      {
         var i:int = 0;
         while(i < this.schemes.length)
         {
            if(String(this.schemes[i].name).toLowerCase() == param1.toLowerCase()) { return i; }
            i++;
         }
         return -1;
      }

      // [Scheme] Name=..., Author=..., Slot1..Slot3=hue,saturation,brightness (0..1 each).
      internal static function parseScheme(param1:String):Object
      {
         if(param1 == null || param1.length == 0 || param1.length > 4000) { return null; }
         var lines:Array = param1.split("\r").join("").split("\n");
         var out:Object = {"name":"","author":"","slots":[]};
         var i:int = 0;
         while(i < lines.length)
         {
            var line:String = HsbPillModel.trim(String(lines[i]));
            var eq:int = line.indexOf("=");
            if(eq > 0 && line.charAt(0) != ";" && line.charAt(0) != "#")
            {
               var key:String = HsbPillModel.trim(line.substring(0,eq)).toLowerCase();
               var val:String = HsbPillModel.trim(line.substring(eq + 1));
               if(key == "name") { out.name = HsbPillModel.safeName(val,NAME_MAX,false); }
               else if(key == "author") { out.author = val.substring(0,32); }
               else if(key.indexOf("slot") == 0)
               {
                  var n:int = int(key.substring(4)) - 1;
                  var parts:Array = val.split(",");
                  if(n >= 0 && n < 3 && parts.length == 3)
                  {
                     var hsb3:Array = [Number(parts[0]),Number(parts[1]),Number(parts[2])];
                     if(!isNaN(hsb3[0]) && !isNaN(hsb3[1]) && !isNaN(hsb3[2])) { (out.slots as Array)[n] = [clamp01(hsb3[0]),clamp01(hsb3[1]),clamp01(hsb3[2])]; }
                  }
               }
            }
            i++;
         }
         var slots:Array = out.slots as Array;
         if(String(out.name).length == 0 || slots.length == 0 || slots[0] == null) { return null; }
         return out;
      }

      internal static function schemeText(param1:Object):String
      {
         // The name and author pass safeName, so neither can end the line or start a key.
         var out:String = "[Scheme]\nName=" + HsbPillModel.safeName(String(param1.name),NAME_MAX) + "\n";
         var author:String = param1.author != null ? HsbPillModel.safeName(String(param1.author),32) : "";
         if(author.length > 0) { out += "Author=" + author + "\n"; }
         var slots:Array = param1.slots as Array;
         var i:int = 0;
         while(i < slots.length)
         {
            if(slots[i] != null) { out += "Slot" + (i + 1) + "=" + clamp01(Number(slots[i][0])).toFixed(4) + "," + clamp01(Number(slots[i][1])).toFixed(4) + "," + clamp01(Number(slots[i][2])).toFixed(4) + "\n"; }
            i++;
         }
         return out;
      }

      private static function clamp01(param1:Number):Number
      {
         if(isNaN(param1)) { return 0; }
         return param1 < 0 ? 0 : (param1 > 1 ? 1 : param1);
      }

      private function currentSlots():Array
      {
         var out:Array = [];
         var i:int = 0;
         while(i < Math.max(1,this.tabs.length) && i < 3)
         {
            out.push(this.slots[i] != null ? (this.slots[i] as Array).slice() : null);
            i++;
         }
         return out;
      }

      // Purpose: show these slot colors on the selected parts (a scheme, the taken colors,
      //    or the colors from before a preview on CANCEL).
      // Inputs: one [hue, saturation, brightness] per slot; null leaves a slot alone.
      //    A scheme saved while a slot was unread has no color for it (schemeText omits
      //    it), so that slot is not invented here.
      // Outputs: the queue of vanilla picker inputs (steps) that sets every stored slot,
      //    reads each back, checks it (checkApply) and returns to the slot and control
      //    the player had; job holds the colors asked for until the check has passed.
      //    A second pass sets the slots the first read did not confirm and then goes
      //    home, without another tab tour: the tour after the values was reverting the
      //    part on the first click (in-game log: one slot, then two extra tab switches,
      //    then COLORS apply ok, and the part had not changed).
      // Dependencies: queueSlots, tick. Runs on a press; the queue is worked off by the
      //    hub's settle, one step per frame, and ends. No timer and no listener.
      // Author: Moragar. Last modified: 2026-12-13.
      private function applySlots(param1:Array):void
      {
         if(!this.walking())
         {
            this.walkHome = this.sel != null ? int(this.sel.iSelectedTab) : 0;
            this.walkCtl = this.sel != null ? int(this.sel.iSelectedControl) : HUE;
         }
         this.job = {"slots":param1,"tries":0};
         this.steps = [];
         this.queueSlots(param1);
      }

      // Purpose: queue one pass of an apply walk.
      // Inputs: the slot colors to set (null skips a slot). Outputs: steps gets, for each
      //    slot, its tab, then the three controls with their values; on the first pass,
      //    the read-back and the check (queueReadBack); then the way home (walkHome,
      //    walkCtl). The second pass (job.tries > 0) sets the slots and goes home with
      //    no further read: another tour was undoing the values it had just checked.
      //    A value the game already shows is nudged on that second pass only. With no
      //    way to read a slot back (one slot only) the first pass is not checked.
      //    The log gets COLORS set slots=<n>, a count only.
      // Dependencies: queueReadBack. Author: Moragar. Last modified: 2026-12-13.
      private function queueSlots(param1:Array):void
      {
         var home:int = this.walkHome;
         var ctl:int = this.walkCtl;
         var pass:int = this.job != null ? int(this.job.tries) : 0;
         var set:Array = [];
         var i:int = 0;
         while(i < param1.length && i < this.tabs.length)
         {
            var c:Array = param1[i] as Array;
            if(c != null && this.tabs[i].enabled == true)
            {
               this.steps.push({"kind":"tab","v":i});
               // The slider ignores a value it already shows. Nudge, then the target, and
               // only on the resend: the first pass's read is what decides the value missed.
               var nudge:Boolean = pass > 0 && this.slots[i] != null && sameColor(c,this.slots[i] as Array);
               var k:int = 0;
               while(k < 3)
               {
                  var sent:Number = clamp01(Number(c[k]));
                  this.steps.push({"kind":"ctl","v":k});
                  if(nudge)
                  {
                     var bump:Number = sent <= 0.5 ? sent + NUDGE : sent - NUDGE;
                     this.steps.push({"kind":"val","v":clamp01(bump)});
                  }
                  this.steps.push({"kind":"val","v":sent});
                  k++;
               }
               set.push(i);
            }
            i++;
         }
         this.hsb.note("COLORS set slots=" + set.length);
         if(pass == 0 && !this.queueReadBack(set)) { this.job = null; }
         if(pass > 0) { this.job = null; }
         this.steps.push({"kind":"tab","v":home});
         this.steps.push({"kind":"ctl","v":ctl});
      }

      // Purpose: queue the read-back of the slots a pass has set, then the check.
      // Inputs: the indexes of the slots set, in the order set. Outputs: true when the
      //    mark, the visits and the check were queued. The mark records how many color
      //    reports have arrived so far; a report from the slider sends themselves is
      //    older than that mark and cannot pass the check. The game reports a slot's
      //    colors when the picker switches to it, and the picker stands on the last
      //    slot set, so each slot is entered again from another one; a single slot is
      //    left through any other slot first. Each visit waits for a color (read).
      //    False with nothing set or no second slot to leave through.
      // Author: Moragar. Last modified: 2026-12-13.
      private function queueReadBack(param1:Array):Boolean
      {
         if(param1.length == 0) { return false; }
         if(param1.length == 1)
         {
            var other:int = -1;
            var t:int = 0;
            while(t < this.tabs.length && other < 0)
            {
               if(t != int(param1[0]) && this.tabs[t].enabled == true) { other = t; }
               t++;
            }
            if(other < 0) { return false; }
            this.steps.push({"kind":"mark"});
            this.steps.push({"kind":"tab","v":other,"read":true});
         }
         else { this.steps.push({"kind":"mark"}); }
         var i:int = 0;
         while(i < param1.length)
         {
            this.steps.push({"kind":"tab","v":int(param1[i]),"read":true});
            i++;
         }
         this.steps.push({"kind":"check"});
         return true;
      }

      // Purpose: the end of the first apply pass: does a color report from the read-back
      //    show the colors asked for?
      // Inputs: job (the colors asked for, and stamp, the seenGen at the mark) and slots
      //    (what the game reported). Outputs: nothing more when every set slot has a
      //    report newer than the mark and that report matches (sameColor). A slot with
      //    no report, or only a report from before the mark, differs: the in-game walk
      //    logged COLORS apply ok while the part had not changed, because a null slot
      //    was not a mismatch and a slider echo from before the read counted as one.
      //    Otherwise one more pass for the slots that differ, in place of the rest of
      //    the queue. The log is counts only: COLORS apply ok resends=<n>, or
      //    COLORS apply resend slots=<n>. The second pass is not checked again.
      // Dependencies: queueSlots, sameColor. Runs as one step of the walk (tick).
      // Author: Moragar. Last modified: 2026-12-13.
      private function checkApply():void
      {
         var job:Object = this.job;
         if(job == null) { return; }
         var want:Array = job.slots as Array;
         var stamp:int = int(job.stamp);
         var again:Array = [];
         var bad:int = 0;
         var i:int = 0;
         while(i < want.length && i < this.tabs.length)
         {
            var fresh:Boolean = this.slots[i] != null && int(this.seen[i]) > stamp;
            var differs:Boolean = want[i] != null && this.tabs[i].enabled == true && (!fresh || !sameColor(want[i] as Array,this.slots[i] as Array));
            again.push(differs ? want[i] : null);
            if(differs) { bad++; }
            i++;
         }
         if(bad == 0)
         {
            this.hsb.note("COLORS apply ok resends=" + int(job.tries));
            this.job = null;
            return;
         }
         // APPLY_RESENDS is 1. The resend is the last pass (queueSlots clears job), so a
         // check that still runs after it logs the miss and stops. It does not tour again.
         if(int(job.tries) >= APPLY_RESENDS)
         {
            this.hsb.note("COLORS apply differs slots=" + bad);
            this.job = null;
            return;
         }
         job.tries = int(job.tries) + 1;
         this.hsb.note("COLORS apply resend slots=" + bad);
         this.steps = [];
         this.queueSlots(again);
      }

      // Purpose: whether two slot colors are one color on screen.
      // Inputs: two [hue, saturation, brightness] arrays, each 0..1. Outputs: true when
      //    red, green and blue are each within COLOR_SLACK of 255. Compared as RGB: hue
      //    wraps (0 is 1) and means nothing for a gray or a black, and the game may round
      //    a slider value. A missing color matches nothing.
      // Dependencies: HsbKit.hsb. Author: Moragar. Last modified: 2026-12-13.
      internal static function sameColor(param1:Array, param2:Array):Boolean
      {
         if(param1 == null || param2 == null) { return false; }
         var a:uint = HsbKit.hsb(clamp01(Number(param1[0])),clamp01(Number(param1[1])),clamp01(Number(param1[2])));
         var b:uint = HsbKit.hsb(clamp01(Number(param2[0])),clamp01(Number(param2[1])),clamp01(Number(param2[2])));
         var shift:int = 0;
         while(shift <= 16)
         {
            if(Math.abs(int((a >> shift) & 255) - int((b >> shift) & 255)) > COLOR_SLACK) { return false; }
            shift += 8;
         }
         return true;
      }

      // Purpose: preview one scheme on the selected parts.
      // Inputs: the scheme's index in the list. Outputs: the apply walk (previewSlots),
      //    and the taken-colors copy dropped so APPLY TAKEN hides. Closing the palette
      //    does not do this: the copy has to survive a close so it can be applied to
      //    other parts. Cancel still restores the ship from the preview snapshot.
      // Dependencies: previewSlots. Author: Moragar. Last modified: 2026-12-14.
      private function preview(param1:int):void
      {
         var s:Object = this.schemes[param1];
         if(s == null) { return; }
         this.chosen = param1;
         // The button and its note are the taken state. A scheme replaces them; the
         // colors themselves are not logged.
         if(this.taken != null)
         {
            this.taken = null;
            this.takenNote = "";
            this.hsb.note("COLORS taken cleared");
         }
         this.previewSlots(s.slots as Array);
         this.hsb.note("COLORS preview scheme=" + param1);
      }

      // Start (or move) a preview to these slot colors; ACCEPT keeps them, CANCEL goes back.
      private function previewSlots(param1:Array):void
      {
         if(!this.previewing) { this.before = {"slots":this.currentSlots()}; }
         this.previewing = true;
         this.exported = null;
         this.applySlots(param1);
      }

      // TAKE FROM PART: the slots Colors read from the parts selected now (the game shows the
      // selected part's colors), kept for APPLY TAKEN on other parts.
      private function takeColors():void
      {
         if(!this.allKnown()) { return; }
         this.taken = this.currentSlots();
         this.takenNote = "Colors taken \u00B7 select other parts, open Colors, then APPLY TAKEN";
         this.hsb.note("COLORS taken n=" + this.taken.length);
      }

      private function applyTaken():void
      {
         if(this.taken == null || !this.allKnown()) { return; }
         this.chosen = -1;
         this.takenNote = "";
         this.previewSlots(this.taken);
         this.hsb.note("COLORS apply taken");
      }

      // EXPORT asks for the file's name first; the field starts with the chosen scheme's name.
      private function startExport():void
      {
         if(this.previewing) { this.cancelPreview(); }
         var s:Object = this.chosen >= 0 ? this.schemes[this.chosen] : null;
         if(s == null && !this.allKnown()) { this.note1 = "Reading the current colors \u00B7 try again in a moment"; return; }
         this.naming = true;
         this.nameMode = "export";
         this.nameText = s != null ? HsbPillModel.safeName(String(s.name),NAME_MAX) : "My ship colors";
         this.exported = null;
         this.note1 = "";
         this.hsb.beginText(this);
      }

      // Write the export under the typed name. The player's own scheme under its own name is
      // already its file in schemes\user, which the result box names.
      private function exportAs(param1:String):void
      {
         var name:String = HsbPillModel.safeName(param1,NAME_MAX);
         if(name.length == 0) { return; }
         var s:Object = this.chosen >= 0 ? this.schemes[this.chosen] : null;
         // The current colors are read again at confirm, so they must still all be known.
         if(s == null && !this.allKnown())
         {
            this.note1 = "Reading the current colors \u00B7 try again in a moment";
            return;
         }
         if(s != null && String(s.source) == "user" && String(s.file).length > 0 && String(s.name) == name)
         {
            this.exported = {"name":String(s.name),"file":String(s.file)};
            this.note1 = "";
            this.hsb.note("SCHEMES export own file");
            return;
         }
         var slots:Array = s != null ? s.slots as Array : this.currentSlots();
         this.writeScheme({"name":name,"source":"user","author":s != null ? s.author : "","file":"","slots":slots},false);
      }

      private function cancelPreview():void
      {
         if(this.previewing && this.before != null) { this.applySlots(this.before.slots as Array); }
         this.previewing = false;
         this.before = null;
         this.hsb.note("COLORS preview cancel");
      }

      private function acceptPreview():void
      {
         var ev:String = this.hsb.hintEvent(["Accept","ConfirmColor","Confirm"]);
         this.previewing = false;
         this.before = null;
         if(ev.length > 0) { this.hsb.sendHint(ev); }
         this.hsb.note("COLORS accept hint=" + (ev.length > 0 ? 1 : 0));
      }

      private function saveScheme(param1:String):void
      {
         var name:String = HsbPillModel.safeName(param1,NAME_MAX);
         if(name.length == 0) { return; }
         var s:Object = {"name":name,"source":"user","author":"","file":"","slots":this.currentSlots()};
         this.writeScheme(s,true);
      }

      // Purpose: write a scheme to schemes\user as a new file (HorizonShipBuilder.writeShare).
      // Inputs: the scheme; whether the list keeps it as one of the player's own. Outputs: the
      //    exported box (mockup 7) or a failure note.
      // Rule: a scheme file is never replaced. A name already taken gets the next number, in
      //    the file and the scheme alike (Name=Desert 2 in Desert 2.ini), and a scheme the list
      //    keeps also skips the names already in the list.
      private function writeScheme(param1:Object, param2:Boolean):void
      {
         var self:HsbColors = this;
         var base:String = String(param1.name);
         var nameFor:Function = function(param3:int):String { return HorizonShipBuilder.numberedName(base,param3,NAME_MAX); };
         var first:int = 1;
         while(param2 && first < HorizonShipBuilder.SHARE_TRIES && this.schemeByName(nameFor(first)) >= 0) { first++; }
         this.hsb.writeShare("SCHEMES",".ini",first,function(param3:int):String { return HsbDialog.safeFileName(nameFor(param3)); },
            function(param3:int):String { return schemeText({"name":nameFor(param3),"author":param1.author,"slots":param1.slots}); },
            function(param3:Boolean, param4:String, param5:int):void
         {
            if(!param3)
            {
               self.note1 = param5 < 0 ? "Not saved: " + HorizonShipBuilder.SHARE_TRIES + " scheme files already use this name" : "Could not save the scheme file";
               self.hsb.mark("Colors");
               self.hsb.note("SCHEMES write failed" + (param5 < 0 ? ", every name taken" : ""));
               return;
            }
            var written:String = nameFor(param5);
            if(param2)
            {
               param1.name = written;
               param1.file = param4;
               var at:int = self.schemeByName(written);
               if(at >= 0 && String(self.schemes[at].source) != "starter") { self.schemes[at] = param1; }
               else { self.schemes.push(param1); at = self.schemes.length - 1; }
               self.chosen = at;
            }
            self.exported = {"name":written,"file":param4};
            self.note1 = "";
            self.hsb.mark("Colors");
            self.hsb.note("SCHEMES write ok" + (param5 > 1 ? " numbered" : ""));
         });
      }

      // ---- pin and delete ------------------------------------------------------------------

      // The ten interface languages. American English is the source. A code the game does
      // not use falls back to English. {name} is the scheme's name.
      private static const WORDS:Object = {
         "en":{"ask":"Delete {name}?","body":"This can't be undone.","yes":"DELETE","no":"CANCEL"},
         "de":{"ask":"{name} l\u00f6schen?","body":"Das kann nicht r\u00fcckg\u00e4ngig gemacht werden.","yes":"L\u00d6SCHEN","no":"ABBRECHEN"},
         "fr":{"ask":"Supprimer {name} ?","body":"Cette action est d\u00e9finitive.","yes":"SUPPRIMER","no":"ANNULER"},
         "it":{"ask":"Eliminare {name}?","body":"L'operazione non pu\u00f2 essere annullata.","yes":"ELIMINA","no":"ANNULLA"},
         "es":{"ask":"\u00bfEliminar {name}?","body":"Esto no se puede deshacer.","yes":"ELIMINAR","no":"CANCELAR"},
         "es-mx":{"ask":"\u00bfEliminar {name}?","body":"Esto no se puede deshacer.","yes":"ELIMINAR","no":"CANCELAR"},
         "ja":{"ask":"{name} \u3092\u524a\u9664\u3057\u307e\u3059\u304b?","body":"\u3053\u306e\u64cd\u4f5c\u306f\u53d6\u308a\u6d88\u305b\u307e\u305b\u3093\u3002","yes":"\u524a\u9664","no":"\u30ad\u30e3\u30f3\u30bb\u30eb"},
         "pl":{"ask":"Usun\u0105\u0107 {name}?","body":"Tej operacji nie mo\u017cna cofn\u0105\u0107.","yes":"USU\u0143","no":"ANULUJ"},
         "pt-br":{"ask":"Excluir {name}?","body":"Isso n\u00e3o pode ser desfeito.","yes":"EXCLUIR","no":"CANCELAR"},
         "zh-cn":{"ask":"\u5220\u9664 {name}?","body":"\u6b64\u64cd\u4f5c\u65e0\u6cd5\u64a4\u9500\u3002","yes":"\u5220\u9664","no":"\u53d6\u6d88"}
      };

      // Purpose: map a game language code onto one of the ten tables.
      // Inputs: a code such as en, de, jp, ptbr, zhhans, es-mx. Outputs: a WORDS key.
      //    Unknown codes are English. Dependencies: none. Not per frame.
      // Author: Moragar. Last modified: 2026-12-14.
      internal static function mapLang(param1:String):String
      {
         var code:String = param1 == null ? "" : String(param1).toLowerCase();
         if(code == "jp") { return "ja"; }
         if(code == "pt" || code == "ptbr" || code == "pt_br") { return "pt-br"; }
         if(code == "zh" || code == "zhhans" || code == "zh_cn" || code == "zh-hans") { return "zh-cn"; }
         if(code == "esmx" || code == "latam" || code == "es_mx") { return "es-mx"; }
         return WORDS[code] != null ? code : "en";
      }

      // Purpose: one phrase in the player's language, with the scheme name filled in.
      // Inputs: language code, phrase id (ask, body, yes, no), scheme name or "".
      // Outputs: the phrase. A missing table or id uses English. Dependencies: WORDS, mapLang.
      // Author: Moragar. Last modified: 2026-12-14.
      internal static function phrase(param1:String, param2:String, param3:String):String
      {
         var table:Object = WORDS[mapLang(param1)];
         if(table == null) { table = WORDS["en"]; }
         var text:String = table[param2] != null ? String(table[param2]) : "";
         if(text.length == 0 && WORDS["en"][param2] != null) { text = String(WORDS["en"][param2]); }
         var name:String = param3 != null ? param3 : "";
         return text.split("{name}").join(name);
      }

      // The language, the first time a phrase is drawn. Capabilities is the player's
      // game language. A player without it sees English. Not read again after that.
      private function playerLang():String
      {
         if(this.lang.length > 0) { return this.lang; }
         var raw:String = "";
         try { raw = String(Capabilities.language); }
         catch(err:*) { raw = ""; }
         this.lang = mapLang(raw);
         return this.lang;
      }

      private function words(param1:String, param2:String = ""):String
      {
         return phrase(this.playerLang(),param1,param2);
      }

      // A user scheme file name: the same letters the DLL accepts, plus .ini.
      private static function fileOk(param1:String):Boolean
      {
         if(param1 == null || param1.length < 5 || param1.length > 44) { return false; }
         if(param1.substring(param1.length - 4) != ".ini") { return false; }
         var stem:String = param1.substring(0,param1.length - 4);
         if(stem.length == 0 || stem.charAt(0) == " " || stem.charAt(stem.length - 1) == " ") { return false; }
         var i:int = 0;
         while(i < stem.length)
         {
            var c:int = stem.charCodeAt(i);
            var ok:Boolean = (c >= 48 && c <= 57) || (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || c == 32 || c == 45 || c == 95;
            if(!ok) { return false; }
            i++;
         }
         return true;
      }

      private function nameAt(param1:Array, param2:String):int
      {
         if(param1 == null) { return -1; }
         var want:String = param2.toLowerCase();
         var i:int = 0;
         while(i < param1.length)
         {
            if(String(param1[i]).toLowerCase() == want) { return i; }
            i++;
         }
         return -1;
      }

      private function isGone(param1:String):Boolean
      {
         return this.nameAt(this.gone,param1) >= 0;
      }

      private function pinIndex(param1:String):int
      {
         return this.nameAt(this.pins,param1);
      }

      // Purpose: the state file text. Pin lines are scheme names in pin order. Gone
      //    lines are user scheme file names. Export of a scheme does not use this.
      // Inputs: the pin names and the gone file names. Outputs: an ini body. Names
      //    that are not safe are left out. Dependencies: fileOk, safeName.
      // Author: Moragar. Last modified: 2026-12-14.
      internal static function stateText(param1:Array, param2:Array):String
      {
         var out:String = "[State]\n";
         var i:int = 0;
         var n:int = 0;
         while(param1 != null && i < param1.length && n < 48)
         {
            var name:String = HsbPillModel.safeName(String(param1[i]),NAME_MAX);
            if(name.length > 0) { out += "Pin=" + name + "\n"; n++; }
            i++;
         }
         i = 0;
         n = 0;
         while(param2 != null && i < param2.length && n < 64)
         {
            var file:String = String(param2[i]);
            if(fileOk(file)) { out += "Gone=" + file + "\n"; n++; }
            i++;
         }
         return out;
      }

      // Purpose: read the state file text back into pin order and gone file names.
      // Inputs: the file body. Outputs: {pins, gone}. A missing or huge body is empty.
      //    Pin= and Gone= are the only keys. Dependencies: safeName, fileOk.
      // Author: Moragar. Last modified: 2026-12-14.
      internal static function parseState(param1:String):Object
      {
         var pins:Array = [];
         var gone:Array = [];
         var out:Object = {"pins":pins,"gone":gone};
         if(param1 == null || param1.length == 0 || param1.length > 8000) { return out; }
         var lines:Array = param1.split("\r").join("").split("\n");
         var i:int = 0;
         while(i < lines.length && i < 200)
         {
            var line:String = HsbPillModel.trim(String(lines[i]));
            i++;
            if(line.length == 0 || line.charAt(0) == ";" || line.charAt(0) == "[") { continue; }
            var eq:int = line.indexOf("=");
            if(eq < 1) { continue; }
            var key:String = HsbPillModel.trim(line.substring(0,eq)).toLowerCase();
            var val:String = HsbPillModel.trim(line.substring(eq + 1));
            if(key == "pin" && pins.length < 48)
            {
               var name:String = HsbPillModel.safeName(val,NAME_MAX);
               if(name.length > 0)
               {
                  var seen:Boolean = false;
                  var p:int = 0;
                  while(p < pins.length) { if(String(pins[p]).toLowerCase() == name.toLowerCase()) { seen = true; } p++; }
                  if(!seen) { pins.push(name); }
               }
            }
            else if(key == "gone" && gone.length < 64 && fileOk(val))
            {
               var have:Boolean = false;
               var g:int = 0;
               while(g < gone.length) { if(String(gone[g]).toLowerCase() == val.toLowerCase()) { have = true; } g++; }
               if(!have) { gone.push(val); }
            }
         }
         return out;
      }

      // Purpose: read the pin and deletion list once per scheme listing.
      // Inputs: none. Outputs: pins, gone, and the list reordered when the reply arrives.
      //    A missing file is an empty list. The read is one file request, not a frame.
      // Dependencies: fileOp, parseState, applyGone, orderSchemes.
      // Author: Moragar. Last modified: 2026-12-14.
      private function loadState():void
      {
         var self:HsbColors = this;
         this.hsb.fileOp("SCHEMES",["STATE","READ"],"",function(param1:Boolean, param2:String):void
         {
            if(!param1)
            {
               self.stateReady = true;
               self.hsb.note("SCHEMES state failed");
               self.hsb.mark("Colors");
               return;
            }
            var parsed:Object = parseState(param2);
            self.pins = parsed.pins as Array;
            self.gone = parsed.gone as Array;
            if(self.pins == null) { self.pins = []; }
            if(self.gone == null) { self.gone = []; }
            self.stateReady = true;
            self.applyGone();
            self.orderSchemes();
            self.hsb.mark("Colors");
            self.hsb.note("SCHEMES state n=" + self.pins.length + " gone=" + self.gone.length);
         });
      }

      // Purpose: write pins and deletions after a pin or a delete. Nothing else writes it.
      // Inputs: pins, gone. Outputs: one STATE WRITE. The DLL replaces that one file.
      //    The log is a count, never a name or the file body.
      // Dependencies: fileOp, stateText. Author: Moragar. Last modified: 2026-12-14.
      private function saveState():void
      {
         if(this.pins == null) { this.pins = []; }
         if(this.gone == null) { this.gone = []; }
         var text:String = stateText(this.pins,this.gone);
         var self:HsbColors = this;
         this.hsb.fileOp("SCHEMES",["STATE","WRITE"],text,function(param1:Boolean, param2:String):void
         {
            self.hsb.note(param1 ? "SCHEMES state saved" : "SCHEMES state failed");
         });
      }

      // Drop user schemes whose files were deleted, and keep the chosen scheme if it remains.
      private function applyGone():void
      {
         var keep:String = "";
         if(this.chosen >= 0 && this.chosen < this.schemes.length && this.schemes[this.chosen] != null && !this.isGone(String(this.schemes[this.chosen].file)))
         {
            keep = String(this.schemes[this.chosen].name);
         }
         var i:int = this.schemes.length - 1;
         while(i >= 0)
         {
            var s:Object = this.schemes[i];
            if(s != null && String(s.source) == "user" && this.isGone(String(s.file))) { this.schemes.splice(i,1); }
            i--;
         }
         this.chosen = keep.length > 0 ? this.schemeByName(keep) : -1;
      }

      // Purpose: pinned schemes first, in pin order, then the others in their old order.
      // Inputs: pins, schemes, chosen. Outputs: schemes reordered and chosen following
      //    the same scheme. Dependencies: schemeByName. Called when a pin changes, a
      //    scheme arrives, or the state file is read. Not per frame.
      // Author: Moragar. Last modified: 2026-12-14.
      private function orderSchemes():void
      {
         if(this.pins == null) { this.pins = []; }
         var keep:String = "";
         if(this.chosen >= 0 && this.chosen < this.schemes.length && this.schemes[this.chosen] != null) { keep = String(this.schemes[this.chosen].name); }
         var next:Array = [];
         var used:Object = {};
         var i:int = 0;
         while(i < this.pins.length)
         {
            var at:int = this.schemeByName(String(this.pins[i]));
            if(at >= 0 && used[at] != true)
            {
               next.push(this.schemes[at]);
               used[at] = true;
            }
            i++;
         }
         i = 0;
         while(i < this.schemes.length)
         {
            if(used[i] != true) { next.push(this.schemes[i]); }
            i++;
         }
         this.schemes = next;
         this.chosen = keep.length > 0 ? this.schemeByName(keep) : -1;
      }

      // Purpose: pin or unpin the scheme at this index. A pin is added at the end of
      //    the pin order, so the first pin stays at the top. Starters and yours both pin.
      // Inputs: the scheme index. Outputs: pins, the reordered list, one state write.
      // Dependencies: orderSchemes, saveState. Author: Moragar. Last modified: 2026-12-14.
      private function togglePin(param1:int):void
      {
         var s:Object = param1 >= 0 && param1 < this.schemes.length ? this.schemes[param1] : null;
         if(s == null) { return; }
         if(this.pins == null) { this.pins = []; }
         var name:String = String(s.name);
         var at:int = this.pinIndex(name);
         if(at >= 0) { this.pins.splice(at,1); }
         else { this.pins.push(name); }
         this.scroll = 0;
         this.orderSchemes();
         this.saveState();
         this.hsb.note("SCHEMES pin n=" + this.pins.length);
      }

      private function dropPin(param1:String):void
      {
         var at:int = this.pinIndex(param1);
         if(at >= 0) { this.pins.splice(at,1); }
      }

      private function addGone(param1:String):void
      {
         if(!fileOk(param1)) { return; }
         if(this.gone == null) { this.gone = []; }
         if(this.isGone(param1) || this.gone.length >= 64) { return; }
         this.gone.push(param1);
      }

      // Purpose: ask before deleting a scheme of yours. Starters and packs are refused.
      // Inputs: the scheme index. Outputs: the confirm card (asking). No file write yet.
      // Dependencies: fileOk. Author: Moragar. Last modified: 2026-12-14.
      private function askDelete(param1:int):void
      {
         var s:Object = param1 >= 0 && param1 < this.schemes.length ? this.schemes[param1] : null;
         if(s == null || String(s.source) != "user" || !fileOk(String(s.file))) { return; }
         if(this.naming)
         {
            this.naming = false;
            this.nameMode = "save";
            this.hsb.endText(this);
         }
         this.askAt = param1;
         this.asking = true;
         this.hsb.note("SCHEMES delete ask");
         // One settle publishes capture, so Enter and Tab reach this question. It is not a frame loop.
         this.hsb.mark("Colors");
      }

      private function dismissDelete():void
      {
         if(!this.asking) { return; }
         this.asking = false;
         this.askAt = -1;
         this.hsb.note("SCHEMES delete cancel");
         this.hsb.mark("Colors");
      }

      // Purpose: delete the scheme the player confirmed.
      // Inputs: askAt. Outputs: the scheme leaves the list; its file name is recorded
      //    as gone; one state write. When that scheme is the preview, the preview is
      //    cancelled first so the ship's colors come back. A starter never reaches here.
      // Dependencies: cancelPreview, saveState, orderSchemes.
      // Author: Moragar. Last modified: 2026-12-14.
      private function commitDelete():void
      {
         if(!this.asking) { return; }
         var at:int = this.askAt;
         this.asking = false;
         this.askAt = -1;
         var s:Object = at >= 0 && at < this.schemes.length ? this.schemes[at] : null;
         if(s == null || String(s.source) != "user" || !fileOk(String(s.file)))
         {
            this.hsb.note("SCHEMES delete refused");
            return;
         }
         var previewed:Boolean = this.previewing && this.chosen == at;
         var keep:String = "";
         if(!previewed && this.chosen >= 0 && this.chosen != at && this.schemes[this.chosen] != null) { keep = String(this.schemes[this.chosen].name); }
         var name:String = String(s.name);
         var file:String = String(s.file);
         if(previewed) { this.cancelPreview(); }
         this.chosen = -1;
         this.schemes.splice(at,1);
         this.dropPin(name);
         this.addGone(file);
         this.orderSchemes();
         if(keep.length > 0) { this.chosen = this.schemeByName(keep); }
         this.saveState();
         this.hsb.note("SCHEMES delete ok");
         // The preview restore is steps on the settle that is already used for a color walk.
         this.hsb.mark("Colors");
      }

      // ---- paint ---------------------------------------------------------------------------

      internal function paint():void
      {
         this.wipe();
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var w:Number = k.lrg ? 560 : 501;
         var h:Number = this.hsb.browser != null ? this.hsb.browser.fitHeight() : 846;
         var pad:Number = 18;
         var y:Number = 18;
         k.label(this,pad,y,"COLORS",17,HsbKit.TEXT,true,3);
         if(this.previewing)
         {
            var pv:TextField = k.text(13,HsbKit.ORANGE,true,1.5);
            k.put(pv,"PREVIEW");
            k.fit(pv);
            var pw:Number = 26 + pv.width + 10;
            var ph:Number = k.u(24);
            k.fill(g,w - pad - pw,y,pw,ph,ph / 2,HsbKit.ORANGE_BG,1);
            k.outline(g,w - pad - pw,y,pw,ph,ph / 2,HsbKit.ORANGE,1);
            k.icon(g,"dot",w - pad - pw + 7,y + (ph - 14) / 2,14,HsbKit.ORANGE,1);
            this.add(pv,w - pad - pw + 24,y + (ph - pv.height) / 2);
         }
         else if(this.hsb.dModule != null)
         {
            var part:TextField = k.text(13,HsbKit.LABEL,false,0,"right");
            k.put(part,this.hsb.dModule.sModuleName);
            part.width = w - pad * 2 - k.u(120);
            this.add(part,w - pad - part.width,y + 4);
         }
         y += k.u(42);
         // The game has no target choice (no event picks part, type or ship), so this row
         // states the target instead of offering buttons that cannot act.
         var applyL:TextField = k.label(this,pad,y + 4,"APPLIES TO",13,k.accent,true,2);
         var chip:TextField = k.text(13,HsbKit.TEXT,true,1.2);
         k.put(chip,"THE PARTS YOU SELECTED");
         k.fit(chip,w - pad * 2 - applyL.width - 40);
         var chipW:Number = chip.width + 28;
         var chipH:Number = k.u(26);
         k.fill(g,w - pad - chipW,y,chipW,chipH,chipH / 2,0x14191E,1);
         k.outline(g,w - pad - chipW,y,chipW,chipH,chipH / 2,HsbKit.EDGE_HI,1);
         this.add(chip,w - pad - chipW + 14,y + (chipH - chip.height) / 2);
         y += k.u(30);
         k.label(this,pad,y,"Not in the game: colors go to the parts you selected before Colors",13,HsbKit.ORANGE,false,0,w - pad * 2);
         y += k.u(24);
         k.label(this,pad,y,"CURRENT COLORS",13,k.accent,true,2);
         var hint:TextField = k.text(13,HsbKit.LABEL,false,0,"right");
         k.put(hint,"Click a color to change it");
         hint.width = 240;
         this.add(hint,w - pad - 240,y);
         y += k.u(22);
         y = this.paintSlots(pad,y,w - pad * 2);
         if(this.openSlot >= 0) { y = this.paintEditor(pad,y,w - pad * 2); }
         y += 10;
         if(this.naming)
         {
            var fw:Number = w - pad * 2 - k.u(170);
            var fh:Number = k.u(28);
            k.label(this,pad,y,this.nameMode == "export" ? "EXPORT AS" : "SAVE AS",13,k.accent,true,2);
            y += k.u(22);
            k.fill(g,pad,y,fw,fh,6,HsbKit.FIELD,1);
            k.outline(g,pad,y,fw,fh,6,k.accent,1);
            k.label(this,pad + 10,y + (fh - k.u(22)) / 2,this.nameText.length > 0 ? this.nameText + "|" : "|",14,HsbKit.TEXT,false,0,fw - 20);
            var nx:Number = pad + fw + 8;
            nx += k.button(this,nx,y,this.nameMode == "export" ? "EXPORT" : "SAVE","accent","namesave",null,fh) + 6;
            k.button(this,nx,y,"CANCEL","outline","namecancel",null,fh);
            y += fh + 14;
         }
         else
         {
            var bx:Number = pad;
            var known:Boolean = this.allKnown();
            bx += this.iconButton(bx,y,"save","SAVE AS SCHEME",known ? "save" : "") + 10;
            // TAKE FROM PART copies the colors of the parts selected now (the game shows the
            // selected part's colors); APPLY TAKEN previews them on the parts selected later.
            var tw:Number = this.iconButton(bx,y,"dropper","TAKE FROM PART",known ? "take" : "");
            if(this.taken != null)
            {
               var aw:Number = this.iconButtonWidth("APPLY TAKEN");
               var ax:Number = bx + tw + 10;
               var wrap:Boolean = ax + aw > w - pad;
               if(wrap) { ax = pad; y += k.u(26) + 8; }
               this.iconButton(ax,y,"check","APPLY TAKEN",known ? "applytaken" : "");
            }
            y += k.u(26) + 10;
            var takeHelp:String = this.takenNote.length > 0 ? this.takenNote : (known ? "" : "Reading the current colors\u2026");
            if(takeHelp.length > 0)
            {
               k.label(this,pad,y,takeHelp,13,HsbKit.LABEL,false,0,w - pad * 2);
               y += k.u(20);
            }
            y += 6;
         }
         k.hline(g,pad,y,w - pad * 2,HsbKit.EDGE,1);
         y += 14;
         var sl:TextField = k.label(this,pad,y + 4,"SCHEMES",13,k.accent,true,2);
         k.label(this,pad + sl.width + 10,y + 4,String(this.schemes.length),13,HsbKit.LABEL);
         var ex:Number = w - pad - this.iconButtonWidth("EXPORT");
         this.iconButton(ex,y,"export","EXPORT","export");
         this.iconButton(ex - 10 - this.iconButtonWidth("IMPORT"),y,"import","IMPORT","import");
         y += k.u(26) + 14;
         var boxH:Number = this.asking || this.previewing || this.exported != null || this.note1.length > 0 ? k.u(132) : 0;
         var listBottom:Number = h - 16 - boxH;
         var rowH:Number = k.u(52);
         this.rowsShown = Math.max(1,int((listBottom - y) / rowH));
         this.scroll = HorizonShipBuilder.clampInt(this.scroll,0,Math.max(0,this.schemes.length - this.rowsShown));
         var i:int = this.scroll;
         var drawn:int = 0;
         while(i < this.schemes.length && drawn < this.rowsShown)
         {
            this.paintScheme(i,10,y,w - 20,rowH - 4);
            y += rowH;
            drawn++;
            i++;
         }
         if(this.schemes.length > this.rowsShown)
         {
            var more:TextField = k.text(12,HsbKit.MUTED,false,0,"right");
            k.put(more,(this.scroll + 1) + "\u2013" + (this.scroll + drawn) + " of " + this.schemes.length + " \u00B7 scroll");
            more.width = 200;
            this.add(more,w - pad - 200,listBottom - k.u(18));
         }
         if(boxH > 0) { this.paintBox(10,h - 12 - boxH,w - 20,boxH); }
         k.card(this.graphics,0,0,w,h);
         this.boxW = w;
         this.boxH = h;
         this.drawFocus();
      }

      private function allKnown():Boolean
      {
         if(this.tabs.length == 0) { return false; }
         var i:int = 0;
         while(i < this.tabs.length && i < 3)
         {
            if(this.tabs[i].enabled == true && this.slots[i] == null) { return false; }
            i++;
         }
         return true;
      }

      // The width iconButton draws for a label: inset, icon, gap, caps text at 1.5 letter
      // spacing, inset. Used to right-align EXPORT and IMPORT before they are drawn.
      private function iconButtonWidth(param1:String):Number
      {
         var t:TextField = this.kit.text(13,0,true,1.5);
         this.kit.put(t,param1);
         return 12 + 16 + 8 + Math.max(4,t.textWidth + 6) + 12;
      }

      // Accent-outlined caps button with an icon; an empty id draws it unavailable.
      private function iconButton(param1:Number, param2:Number, param3:String, param4:String, param5:String):Number
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var live:Boolean = param5.length > 0;
         var bw:Number = this.iconButtonWidth(param4);
         var bh:Number = k.u(26);
         k.fill(g,param1,param2,bw,bh,bh / 2,0x14191E,1);
         k.outline(g,param1,param2,bw,bh,bh / 2,live ? k.accent : HsbKit.EDGE_HI,1);
         k.icon(g,param3,param1 + 12,param2 + (bh - 16) / 2,16,live ? k.accent : HsbKit.DIM,1);
         k.label(this,param1 + 36,param2 + (bh - k.u(20)) / 2,param4,13,live ? HsbKit.TEXT : HsbKit.DIM,true,1.5);
         if(live) { this.hit(param1,param2,bw,bh,param5); }
         return bw;
      }

      private function slotColor(param1:int):int
      {
         var c:Array = this.slots[param1] as Array;
         return c == null ? -1 : int(HsbKit.hsb(Number(c[0]),Number(c[1]),Number(c[2])));
      }

      private function paintSlots(param1:Number, param2:Number, param3:Number):Number
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var n:int = Math.min(3,Math.max(1,this.tabs.length));
         var gap:Number = 12;
         var cw:Number = (param3 - gap * (n - 1)) / n;
         var ch:Number = k.u(62);
         var current:int = this.sel != null ? int(this.sel.iSelectedTab) : -1;
         var i:int = 0;
         while(i < n)
         {
            var x:Number = param1 + i * (cw + gap);
            var tab:Object = this.tabs.length > i ? this.tabs[i] : {"text":"\u2014","enabled":false};
            var open:Boolean = i == this.openSlot;
            k.fill(g,x,param2,cw,ch,8,open ? HsbKit.SELECT : 0x13181D,1);
            k.outline(g,x,param2,cw,ch,8,open ? k.accent : (i == current ? HsbKit.EDGE_HI : HsbKit.EDGE),1);
            var color:int = this.slotColor(i);
            if(color >= 0) { k.fill(g,x + 8,param2 + 9,28,ch - 18,6,uint(color),1); }
            else { k.dashed(g,x + 8,param2 + 9,28,ch - 18,6,HsbKit.DIM,1); }
            k.outline(g,x + 8,param2 + 9,28,ch - 18,6,0x000000,0.35);
            k.label(this,x + 46,param2 + 10,String(tab.text),15,tab.enabled == true ? HsbKit.TEXT : HsbKit.DIM,false,0,cw - 52);
            // A channel the part does not use is not still being read. Painting it as
            // Reading left COLOR 3 on that word for the whole visit.
            var swatch:String = color >= 0 ? "~#" + HsbKit.hex6(uint(color)) : (tab.enabled == true ? "Reading\u2026" : "Off");
            k.label(this,x + 46,param2 + 10 + k.u(22),swatch,13,HsbKit.MUTED,false,0,cw - 52);
            if(tab.enabled == true && this.tabs.length > i) { this.hit(x,param2,cw,ch,"slot",i); }
            i++;
         }
         return param2 + ch;
      }

      // The open slot's three sliders on the game's own gradients, then the recent swatches.
      private function paintEditor(param1:Number, param2:Number, param3:Number):Number
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var y:Number = param2 + 12;
         var names:Array = [["$HUE","HUE"],["$SATURATION","SATURATION"],["$BRIGHTNESS","BRIGHTNESS"]];
         var c:Array = this.slots[this.openSlot] as Array;
         var labelW:Number = k.u(100);
         var tx:Number = param1 + labelW;
         var tw:Number = param3 - labelW - 8;
         var th:Number = k.u(12);
         var rowH:Number = k.u(28);
         this.sliderX = tx;
         this.sliderW = tw;
         var i:int = 0;
         while(i < 3)
         {
            var active:Boolean = this.sel != null && int(this.sel.iSelectedControl) == i;
            var lab:TextField = k.text(12,active ? k.accent : HsbKit.LABEL,true,1.5);
            k.putCaps(lab,String(names[i][0]),String(names[i][1]));
            k.fit(lab,labelW - 8);
            this.add(lab,param1,y + (rowH - lab.height) / 2);
            var ty:Number = y + (rowH - th) / 2;
            this.gradient(g,tx,ty,tw,th,i,c);
            k.outline(g,tx,ty,tw,th,th / 2,active ? k.accent : HsbKit.EDGE_HI,1);
            if(c != null)
            {
               var vx:Number = tx + tw * clamp01(Number(c[i]));
               k.fill(g,vx - 3,ty - 4,6,th + 8,3,HsbKit.TEXT,1);
               k.outline(g,vx - 3,ty - 4,6,th + 8,3,0x000000,0.6);
            }
            this.hit(tx - 6,y,tw + 12,rowH,"slider",i);
            y += rowH;
            i++;
         }
         if(this.recent.length > 0)
         {
            var rl:TextField = k.text(12,this.sel != null && int(this.sel.iSelectedControl) == RECENT ? k.accent : HsbKit.LABEL,true,1.5);
            k.putCaps(rl,"$RECENT","RECENT");
            k.fit(rl,labelW - 8);
            this.add(rl,param1,y + (rowH - rl.height) / 2);
            var s:Number = k.u(18);
            var rx:Number = tx;
            var r:int = 0;
            while(r < this.recent.length && rx + s <= tx + tw)
            {
               k.fill(g,rx,y + (rowH - s) / 2,s,s,4,uint(this.recent[r]),1);
               k.outline(g,rx,y + (rowH - s) / 2,s,s,4,HsbKit.EDGE_HI,1);
               this.hit(rx - 2,y,s + 4,rowH,"recent",r);
               rx += s + 6;
               r++;
            }
            y += rowH;
         }
         return y;
      }

      // The game's gradient when it sent one; otherwise drawn from the slot's own values.
      private function gradient(param1:Graphics, param2:Number, param3:Number, param4:Number, param5:Number, param6:int, param7:Array):void
      {
         var stops:Array = this.grads[param6] as Array;
         var n:int = stops != null && stops.length > 1 ? stops.length : 24;
         var bw:Number = param4 / n;
         var i:int = 0;
         while(i < n)
         {
            var color:uint;
            if(stops != null && stops.length > 1) { color = uint(stops[i]); }
            else
            {
               var f:Number = i / (n - 1);
               var hh:Number = param7 != null ? Number(param7[0]) : 0;
               var ss:Number = param7 != null ? Number(param7[1]) : 1;
               var bb:Number = param7 != null ? Number(param7[2]) : 1;
               if(param6 == HUE) { color = HsbKit.hsb(f,1,1); }
               else if(param6 == SATURATION) { color = HsbKit.hsb(hh,f,bb); }
               else { color = HsbKit.hsb(hh,ss,f); }
            }
            param1.beginFill(color,1);
            param1.drawRect(param2 + i * bw,param3 + 1,Math.ceil(bw) + 0.5,param5 - 2);
            param1.endFill();
            i++;
         }
      }

      private function paintScheme(param1:int, param2:Number, param3:Number, param4:Number, param5:Number):void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var s:Object = this.schemes[param1];
         var sel:Boolean = param1 == this.chosen && (this.previewing || this.exported != null);
         if(sel)
         {
            k.fill(g,param2,param3,param4,param5,8,HsbKit.SELECT,1);
            k.fill(g,param2 - 6,param3 + 12,3,param5 - 24,1.5,k.accent,1);
         }
         var slots:Array = s.slots as Array;
         var q:Number = k.u(18);
         var i:int = 0;
         while(i < 3)
         {
            var c:Array = slots[i] as Array;
            var sx:Number = param2 + 16 + i * (q + 3);
            var sy:Number = param3 + (param5 - q) / 2;
            if(c != null) { k.fill(g,sx,sy,q,q,4,HsbKit.hsb(Number(c[0]),Number(c[1]),Number(c[2])),1); }
            k.outline(g,sx,sy,q,q,4,HsbKit.EDGE_HI,1);
            i++;
         }
         var src:String = String(s.source) == "starter" ? "Starter" : (String(s.source) == "user" ? "Yours" : "Imported" + (String(s.author).length > 0 ? " \u00B7 by " + String(s.author) : ""));
         k.label(this,param2 + 88,param3 + 4,String(s.name),15,HsbKit.TEXT,true,0,param4 - 88 - 130);
         k.label(this,param2 + 88,param3 + 4 + k.u(21),src,13,HsbKit.MUTED,false,0,param4 - 88 - 130);
         // The pin and, for a scheme of yours, the delete mark sit in the gutter the
         // status word already reserved. The name's size and width are unchanged.
         var userRow:Boolean = String(s.source) == "user" && fileOk(String(s.file));
         var pinned:Boolean = this.pinIndex(String(s.name)) >= 0;
         var mark:Number = 14;
         var reserve:Number = mark + 8 + (userRow ? mark + 6 : 0);
         if(sel)
         {
            var tag:TextField = k.text(13,this.previewing ? k.accent : HsbKit.GREEN,true,1.5,"right");
            k.put(tag,this.previewing ? "PREVIEWING" : "EXPORTED");
            var tagW:Number = 130 - reserve;
            if(tagW < 40) { tagW = 40; }
            tag.width = tagW;
            this.add(tag,param2 + param4 - 12 - reserve - tagW,param3 + (param5 - tag.height) / 2);
         }
         var iy:Number = param3 + (param5 - mark) / 2;
         var pinX:Number = param2 + param4 - 12 - reserve;
         k.icon(g,pinned ? "pin" : "pinOff",pinX,iy,mark,pinned ? k.accent : HsbKit.MUTED,1);
         if(userRow)
         {
            k.icon(g,"x",pinX + mark + 6,iy,mark,HsbKit.RED,1);
         }
         if(this.allKnown() || this.tabs.length > 0) { this.hit(param2,param3,param4,param5,"scheme",param1); }
         this.hit(pinX - 4,param3,mark + 8,param5,"schemepin",param1);
         if(userRow) { this.hit(pinX + mark + 2,param3,mark + 10,param5,"schemedel",param1); }
      }

      // Mockup 6 (preview), mockup 7 (exported) or a failure note.
      private function paintBox(param1:Number, param2:Number, param3:Number, param4:Number):void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var pad:Number = 16;
         if(this.asking)
         {
            var target:Object = this.askAt >= 0 && this.askAt < this.schemes.length ? this.schemes[this.askAt] : null;
            var who:String = target != null ? String(target.name) : "";
            k.fill(g,param1,param2,param3,param4,10,0x14181C,1);
            k.outline(g,param1,param2,param3,param4,10,k.accentDim(0.55),1);
            k.label(this,param1 + pad,param2 + 14,this.words("ask",who),15,HsbKit.TEXT,true,0,param3 - pad * 2);
            k.label(this,param1 + pad,param2 + 14 + k.u(24),this.words("body"),13,HsbKit.LABEL,false,0,param3 - pad * 2);
            var dh:Number = k.u(30);
            var dy:Number = param2 + param4 - dh - 12;
            var dw:Number = this.capButton(param1 + param3 - pad,dy,this.hsb.keyName("Accept"),this.words("yes"),"deleteyes",true);
            this.capButton(param1 + param3 - pad - dw - 10,dy,this.hsb.keyName("Cancel"),this.words("no"),"deleteno",false);
            return;
         }
         if(this.previewing)
         {
            var what:String = this.chosen >= 0 && this.schemes[this.chosen] != null ? String(this.schemes[this.chosen].name) : "Taken colors";
            k.fill(g,param1,param2,param3,param4,10,0x14181C,1);
            k.outline(g,param1,param2,param3,param4,10,k.accentDim(0.55),1);
            k.label(this,param1 + pad,param2 + 14,what + " on the selected parts",15,HsbKit.TEXT,true,0,param3 - pad * 2);
            k.label(this,param1 + pad,param2 + 14 + k.u(24),"Nothing changes until you accept.",13,HsbKit.LABEL);
            k.label(this,param1 + pad,param2 + 14 + k.u(42),"Other parts keep their colors.",13,HsbKit.LABEL);
            var bh:Number = k.u(30);
            var by:Number = param2 + param4 - bh - 12;
            var aw:Number = this.capButton(param1 + param3 - pad,by,this.hsb.keyName("Accept"),"ACCEPT","accept",true);
            this.capButton(param1 + param3 - pad - aw - 10,by,this.hsb.keyName("Cancel"),"CANCEL","pvcancel",false);
            return;
         }
         if(this.exported != null)
         {
            k.fill(g,param1,param2,param3,param4,10,HsbKit.GREEN_BG,0.7);
            k.outline(g,param1,param2,param3,param4,10,HsbKit.mix(HsbKit.GREEN,HsbKit.FILL,0.6),1);
            k.icon(g,"checkCircle",param1 + 12,param2 + 13,20,HsbKit.GREEN,1);
            k.label(this,param1 + 40,param2 + 12,"Exported \u201C" + String(this.exported.name) + "\u201D",15,HsbKit.GREEN,true,0,param3 - 52);
            k.label(this,param1 + 40,param2 + 12 + k.u(24),SCHEME_FOLDER,13,HsbKit.LABEL,false,0,param3 - 52);
            k.label(this,param1 + 40,param2 + 12 + k.u(42),String(this.exported.file),13,HsbKit.TEXT,true,0,param3 - 52);
            k.label(this,param1 + 40,param2 + 12 + k.u(64),"Share this file. Others put it in the same folder",13,HsbKit.MUTED,false,0,param3 - 52);
            k.label(this,param1 + 40,param2 + 12 + k.u(82),"and pick it from IMPORT.",13,HsbKit.MUTED,false,0,param3 - 52);
            this.hit(param1,param2,param3,param4,"boxclose");
            return;
         }
         k.fill(g,param1,param2,param3,param4,10,HsbKit.RED_BG,0.7);
         k.outline(g,param1,param2,param3,param4,10,HsbKit.RED,0.8);
         k.label(this,param1 + pad,param2 + 14,this.note1,14,HsbKit.RED,true,0,param3 - pad * 2);
         this.hit(param1,param2,param3,param4,"boxclose");
      }

      // Purpose: a pill button with the bound key in front of its label ("Enter ACCEPT").
      // Inputs: the right edge x, y, the key label ("" for none), the button label, the
      //    hit id, and true for the accent style. Outputs: the button's width; the button
      //    is drawn right-aligned at the edge and its hit rectangle recorded.
      //    The key sits in its own rounded box, as wide as the key's name and never
      //    narrower than a circle, and the button grows with it. A fixed circle let a
      //    name such as "Enter" or "Tab" run over the button's edge and the label. An
      //    arrow or PlayStation symbol is drawn as a shape (HsbKit.capShapes).
      // Dependencies: HsbKit. Runs when the Colors card is painted. Not per frame.
      // Author: Moragar. Last modified: 2026-12-09.
      private function capButton(param1:Number, param2:Number, param3:String, param4:String, param5:String, param6:Boolean):Number
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var ink:uint = param6 ? HsbKit.INK_ON_ACCENT : HsbKit.TEXT;
         var t:TextField = k.text(13,ink,true,1.5);
         k.put(t,param4);
         k.fit(t);
         var bh:Number = k.u(30);
         var cs:Number = k.u(22);
         var side:Number = k.u(14);
         var keyW:Number = 0;
         var ct:TextField = null;
         var shapes:Array = param3.length > 0 ? HsbKit.capShapes(param3) : null;
         if(shapes != null) { keyW = Math.max(cs,shapes.length * side + (shapes.length - 1) * 2 + CAP_PAD); }
         else if(param3.length > 0)
         {
            ct = k.text(12,ink,true);
            k.put(ct,HsbKit.capWords(param3));
            k.fit(ct,k.u(CAP_TEXT_MAX));
            keyW = Math.max(cs,ct.textWidth + CAP_PAD);
         }
         var cap:Number = keyW > 0 ? keyW + 8 : 0;
         var bw:Number = 12 + cap + t.width + 14;
         var x:Number = param1 - bw;
         k.fill(g,x,param2,bw,bh,bh / 2,param6 ? k.accent : 0x262D33,1);
         if(keyW > 0)
         {
            var kx:Number = x + 8;
            k.fill(g,kx,param2 + (bh - cs) / 2,keyW,cs,cs / 2,param6 ? HsbKit.mix(k.accent,0x000000,0.75) : 0x3A4148,1);
            if(ct != null) { this.add(ct,kx + (keyW - ct.width) / 2,param2 + (bh - ct.height) / 2); }
            else
            {
               var sx:Number = kx + (keyW - (shapes.length * side + (shapes.length - 1) * 2)) / 2;
               var n:int = 0;
               while(n < shapes.length)
               {
                  k.icon(g,String(shapes[n]),sx,param2 + (bh - side) / 2,side,ink,1);
                  sx += side + 2;
                  n++;
               }
            }
         }
         this.add(t,x + 12 + cap,param2 + (bh - t.height) / 2);
         this.hit(x,param2,bw,bh,param5);
         return bw;
      }

      // ---- input ---------------------------------------------------------------------------

      override internal function onPress(param1:Object, param2:Number, param3:Number):Boolean
      {
         if(param1 == null || String(param1.id) != "slider") { return false; }
         this.sliderKind = int(param1.data);
         this.walkCtl = this.sliderKind;
         this.hsb.send("ShipEditor_OnColorPickerControlChanged",{"control":this.sliderKind});
         this.onMove(param2,param3);
         return true;
      }

      // Slider moves go out at most once per frame (tick sends the latest value).
      override internal function onMove(param1:Number, param2:Number):void
      {
         if(this.sliderKind < 0 || this.sliderW <= 0) { return; }
         var v:Number = clamp01((this.localX(param1) - this.sliderX) / this.sliderW);
         this.pendingValue = v;
         var c:Array = this.slots[this.openSlot] as Array;
         if(c != null)
         {
            c[this.sliderKind] = v;
            this.paint();
         }
      }

      override internal function onRelease(param1:Number, param2:Number):void
      {
         this.sliderKind = -1;
      }

      override internal function onWheel(param1:Number, param2:Number, param3:Number):void
      {
         if(this.asking) { return; }
         this.scroll = HorizonShipBuilder.clampInt(this.scroll - int(param1),0,Math.max(0,this.schemes.length - this.rowsShown));
         this.paint();
      }

      override internal function onChar(param1:int):void
      {
         try { this.typeChar(param1); }
         catch(err:*) { this.hsb.note("COLORS type fault " + HorizonShipBuilder.faultId(err)); }
      }

      private function typeChar(param1:int):void
      {
         if(!this.naming || param1 < 32 || param1 == 127 || this.nameText.length >= NAME_MAX) { return; }
         if(param1 != 32 && !HsbPillModel.nameChar(param1)) { return; }
         this.nameText += String.fromCharCode(param1);
         this.paint();
      }

      override internal function onKey(param1:String):Boolean
      {
         // Enter confirms the delete. Tab, Esc and the game's Cancel leave it.
         if(this.asking)
         {
            if(param1 == "ok") { this.commitDelete(); }
            else if(param1 == "cancel" || param1 == "tab" || param1 == "tabprev") { this.dismissDelete(); }
            this.paint();
            return true;
         }
         if(!this.naming) { return false; }
         if(param1 == "bksp") { this.nameText = this.nameText.substring(0,Math.max(0,this.nameText.length - 1)); }
         else if(param1 == "ok") { this.onAct("namesave",null); return true; }
         else if(param1 == "cancel") { this.onAct("namecancel",null); return true; }
         this.paint();
         return true;
      }

      override internal function onAct(param1:String, param2:*):void
      {
         if(this.asking)
         {
            if(param1 == "deleteyes") { this.commitDelete(); }
            else if(param1 == "deleteno") { this.dismissDelete(); }
            this.paint();
            return;
         }
         switch(param1)
         {
            case "slot":
               var at:int = int(param2);
               this.openSlot = this.openSlot == at ? -1 : at;
               if(this.openSlot >= 0)
               {
                  if(!this.walking()) { this.walkCtl = this.sel != null ? int(this.sel.iSelectedControl) : HUE; }
                  this.walkHome = at;
                  this.steps.push({"kind":"tab","v":at});
               }
               break;
            case "recent":
               this.hsb.send("ShipEditor_OnColorPickerControlChanged",{"control":RECENT});
               this.hsb.send("ShipEditor_OnRecentColorSwatchClicked",{"swatchIndex":int(param2)});
               break;
            case "scheme":
               if(!this.allKnown()) { this.note1 = "Reading the current colors \u00B7 try again in a moment"; break; }
               this.preview(int(param2));
               break;
            case "schemepin": this.togglePin(int(param2)); break;
            case "schemedel": this.askDelete(int(param2)); break;
            case "accept": this.acceptPreview(); break;
            case "pvcancel": this.cancelPreview(); break;
            case "save":
               this.naming = true;
               this.nameMode = "save";
               this.nameText = "";
               this.hsb.beginText(this);
               break;
            case "namesave":
               var name:String = this.nameText;
               var forExport:Boolean = this.nameMode == "export";
               this.naming = false;
               this.nameMode = "save";
               this.hsb.endText(this);
               if(forExport) { this.exportAs(name); }
               else { this.saveScheme(name); }
               break;
            case "take": this.takeColors(); break;
            case "applytaken": this.applyTaken(); break;
            case "namecancel":
               this.naming = false;
               this.nameMode = "save";
               this.hsb.endText(this);
               break;
            case "export":
               // Exporting writes the file only (mockup 7): a running preview ends first, so the
               // ship goes back to its own colors and the result box is what shows. The name
               // field opens first (startExport), and SAVE there writes the file (exportAs).
               this.startExport();
               break;
            case "import":
               this.loadSchemes();
               this.note1 = "";
               break;
            case "boxclose":
               this.exported = null;
               this.note1 = "";
               break;
         }
         this.paint();
      }
   }
}
