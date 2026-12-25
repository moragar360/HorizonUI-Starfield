package
{
   import flash.display.Graphics;
   import flash.text.TextField;

   // Purpose: the builder's small popups: pick menus (Sort, More, Manage, rule fields and
   //    values; gold mockup 14), the pill export note (mockup 15) and the confirm dialog
   //    (mockup 16).
   // Inputs: a title and item rows {label, id, data, on, dim, note, accent, right, head, pin}
   //    from the owner; pointer and keys routed by HorizonShipBuilder. A head row is a
   //    caption between rows and takes no press. A row with a pin ("on", "off" or "full")
   //    has a pin button at its right end, which calls pinFn and leaves the menu open; a
   //    pin the owner refused shows the owner's warning (pinNote) under the rows.
   // Outputs: the chosen row through the owner's callback(id, data); the export writes one
   //    new pill file through the DLL's file job (PILLS WRITE user <file>), never over one.
   // Dependencies: HsbBox, HsbKit, HsbPillModel (pill file text), HorizonShipBuilder (openPop,
   //    closePop, writeShare).
   // Author: Moragar. Last modified: 2026-12-13.
   public class HsbDialog extends HsbBox
   {
      private static const PILL_FOLDER:String = "Data\\Interface\\HorizonUI\\shipbuilder\\pills\\user\\";
      // The longest file name stem; the DLL refuses longer ones (kMaxFileStem).
      internal static const MAX_STEM:int = 40;

      private var hsb:HorizonShipBuilder;
      private var kind:String;
      private var title:String;
      private var items:Array;
      private var pick:Function;
      private var hoverAt:int = -1;
      private var subject:String = "";
      private var body:Array;
      private var yesLabel:String = "Yes";
      private var promptText:String = "";
      // The prompt's length cap in characters, and whether letters past ASCII are taken.
      private var promptMax:int = 24;
      private var promptWide:Boolean = false;
      // The prompt's caret, in characters from the start, as in Assign's text fields.
      private var promptCaret:int = 0;
      private var state:String = "";
      private var fileName:String = "";
      // First row drawn when a menu is longer than one page. Wheel and arrows move it.
      private var menuAt:int = 0;
      private var menuPlaced:Boolean = false;
      private static const MENU_VIS:int = 12;
      // A menu whose rows carry pins (the pills' More list): called with the row's
      // data on a pin press, it changes the pin and returns the rows as they are
      // now, which the menu draws without closing. Set by the owner before the menu
      // opens (menuLater's place function).
      internal var pinFn:Function = null;
      // The warning of the last pin press the owner refused ("Max 3 pinned ..."),
      // drawn under the rows in place of the hint; "" when the last press changed a
      // pin. Set by the owner inside pinFn.
      internal var pinNote:String = "";
      // False for a menu whose rows are pills of more than one tab (Manage Pills):
      // the "n/3 pinned" count beside the title would add up several bars, so it is
      // left out and the hint speaks of each tab's bar.
      internal var pinTally:Boolean = true;

      public function HsbDialog(param1:HsbKit, param2:HorizonShipBuilder, param3:String, param4:String)
      {
         super(param1,"HsbDialog");
         // Place part is chosen on this menu, over the same ship the browser covers.
         // The menu answers the editor's button test the same way the browser does,
         // with no mouse listener and no hand cursor.
         this.buttonMode = true;
         this.useHandCursor = false;
         this.hsb = param2;
         this.kind = param3;
         this.title = param4;
         this.items = [];
         this.body = [];
      }

      // Purpose: open a pick menu on the next settle frame. A press or a key that
      //    asks for a menu arrives inside a call from the plugin or from the game's
      //    input chain; the menu's text fields and its clip are not made there
      //    (HorizonShipBuilder.later).
      // Inputs: kit, builder, title, item rows, callback(id, data), and a function
      //    that takes the built menu before it opens, to set anchorX/anchorY or the
      //    focus (null leaves it centered and unfocused). The rows are read when the
      //    menu is built, so the caller hands over a list it no longer changes.
      // Outputs: none now; the open menu one frame later.
      // Dependencies: HorizonShipBuilder.later, trail and openPop, menu.
      // Author: Moragar. Last modified: 2026-12-11.
      internal static function menuLater(param1:HsbKit, param2:HorizonShipBuilder, param3:String, param4:Array, param5:Function, param6:Function = null):void
      {
         param2.later(function():void
         {
            // With the probe on, each step leaves a mark in the log file first.
            param2.trail("menu build");
            var d:HsbDialog = menu(param1,param2,param3,param4,param5);
            param2.trail("menu place");
            if(param6 != null) { param6(d); }
            // The menu was painted before its owner set the pin function: a menu of
            // pins is painted once more, so a pin on a full bar takes its press and
            // the pin count follows pinTally. Its size does not change.
            if(d.pinFn != null) { d.paint(); }
            param2.trail("menu open");
            param2.openPop(d);
         });
      }

      // Purpose: build a pick menu. Called on a settle frame only (menuLater).
      // Inputs: kit, builder, title, item rows, callback(id, data). Outputs: the menu,
      //    painted and not yet open. Dependencies: paint.
      private static function menu(param1:HsbKit, param2:HorizonShipBuilder, param3:String, param4:Array, param5:Function):HsbDialog
      {
         var d:HsbDialog = new HsbDialog(param1,param2,"menu",param3);
         d.items = param4 != null ? param4 : [];
         d.pick = param5;
         d.lightDismiss = true;
         d.paint();
         return d;
      }

      // Purpose: put the keyboard and controller focus on a menu's first row, so
      //    Accept acts on it without an arrow press first. A menu opens with no row
      //    focused, and Accept then does nothing (HsbBox.navKey).
      // Inputs: none. Outputs: the focus ring on the first row; a menu that already
      //    has a focused row keeps it. Dependencies: HsbBox.moveFocus.
      // Author: Moragar. Last modified: 2026-12-09.
      internal function focusFirst():void
      {
         if(this.focusAt >= 0) { return; }
         this.moveFocus(1);
      }

      // Purpose: after a pin press redrew the menu, put the keys' focus back on the
      //    row the press was on: its pin while that takes a press, else the row.
      // Inputs: the row's data (the pill id). Outputs: the focus ring there; the focus
      //    stays where the repaint left it when the row is not on the page shown.
      // Dependencies: the "pin" and "row" hits of paintMenu, HsbBox.drawFocus.
      // Author: Moragar. Last modified: 2026-12-13.
      private function focusData(param1:*):void
      {
         var rowAt:int = -1;
         var i:int = 0;
         while(i < this.hits.length)
         {
            var id:String = String(this.hits[i].id);
            var item:Object = id == "pin" || id == "row" ? this.items[int(this.hits[i].data)] : null;
            if(item != null && item.data == param1)
            {
               if(id == "pin") { rowAt = i; break; }
               rowAt = i;
            }
            i++;
         }
         if(rowAt < 0) { return; }
         this.focusAt = rowAt;
         this.drawFocus();
      }

      // Purpose: put the keyboard and controller focus on the row of one item, so a
      //    menu a key opened starts on the choice in use and Accept there changes
      //    nothing.
      // Inputs: the item's index in the menu's rows (items). Outputs: the focus ring
      //    on that row. The menu's first paint has put the page on its chosen row, so
      //    the row is drawn. For a row that is not drawn or cannot be picked (dim),
      //    the first row gets the focus, as focusFirst.
      // Dependencies: the "row" hits of paintMenu, HsbBox.focusable and drawFocus.
      // Author: Moragar. Last modified: 2026-12-11.
      internal function focusRow(param1:int):void
      {
         var i:int = 0;
         while(i < this.hits.length)
         {
            if(String(this.hits[i].id) == "row" && int(this.hits[i].data) == param1 && this.focusable(this.hits[i]))
            {
               this.focusAt = i;
               this.drawFocus();
               return;
            }
            i++;
         }
         this.focusFirst();
      }

      // Purpose: write one pill to pills\user as a shareable file and show where it went.
      // Inputs: kit, builder, pill. Outputs: the note asked for; on the next settle frame
      //    (HorizonShipBuilder.later) it opens and the PILLS WRITE requests go out, one
      //    more for each name already taken ("Name 2.json"...), so an earlier export is
      //    never replaced.
      // Dependencies: HsbPillModel.pillFile, HorizonShipBuilder.writeShare.
      // Author: Moragar. Last modified: 2026-12-10.
      internal static function exportPill(param1:HsbKit, param2:HorizonShipBuilder, param3:Object):void
      {
         param2.later(function():void { exportNow(param1,param2,param3); });
      }

      // Builds and opens the export note and starts the write. Settle frame only (exportPill).
      private static function exportNow(param1:HsbKit, param2:HorizonShipBuilder, param3:Object):void
      {
         var d:HsbDialog = new HsbDialog(param1,param2,"export","EXPORT PILL");
         d.subject = String(param3.name);
         d.state = "saving";
         var stem:String = safeFileName(String(param3.name));
         var text:String = HsbPillModel.pillFile(param3);
         d.fileName = stem + ".json";
         d.lightDismiss = true;
         if(param2.browser != null)
         {
            d.anchorX = param2.browser.x - 104 * param2.browser.scaleX;
            d.anchorY = param2.browser.y + 329 * param2.browser.scaleY;
         }
         d.paint();
         param2.openPop(d);
         param2.writeShare("PILLS",".json",1,function(param4:int):String { return HorizonShipBuilder.numberedName(stem,param4,MAX_STEM); },
            function(param4:int):String { return text; },function(param4:Boolean, param5:String, param6:int):void
         {
            d.state = param4 ? "ok" : (param6 < 0 ? "taken" : "fail");
            if(param4) { d.fileName = param5; }
            d.paint();
            param2.note("PILLS export " + (param4 ? "ok" + (param6 > 1 ? " numbered" : "") : (param6 < 0 ? "failed, every name taken" : "failed")));
         });
      }

      // Purpose: ask before a destructive step. Focus starts on No; Esc answers No.
      // Inputs: kit, builder, question, subject (shown in the accent), body lines, the yes
      //    label, callback(yes:Boolean). Outputs: the modal dialog asked for; it is
      //    built and opened on the next settle frame (HorizonShipBuilder.later).
      // Dependencies: HorizonShipBuilder.later and openPop.
      // Author: Moragar. Last modified: 2026-12-10.
      internal static function confirm(param1:HsbKit, param2:HorizonShipBuilder, param3:String, param4:String, param5:Array, param6:String, param7:Function):void
      {
         param2.later(function():void { confirmNow(param1,param2,param3,param4,param5,param6,param7); });
      }

      // Builds and opens the confirm dialog. Settle frame only (confirm).
      private static function confirmNow(param1:HsbKit, param2:HorizonShipBuilder, param3:String, param4:String, param5:Array, param6:String, param7:Function):void
      {
         var d:HsbDialog = new HsbDialog(param1,param2,"confirm",param3);
         d.subject = param4 != null ? param4 : "";
         d.body = param5 != null ? param5 : [];
         d.yesLabel = param6;
         d.pick = function(param8:String, param9:*):void { param7(param8 == "yes"); };
         d.modal = true;
         d.paint();
         var i:int = 0;
         while(i < d.hits.length)
         {
            if(String(d.hits[i].id) == "no") { d.focusAt = i; }
            i++;
         }
         d.drawFocus();
         param2.openPop(d);
      }

      // Purpose: a centered name dialog in the settings style.
      // Inputs: kit, builder, title, callback(name) on OK, the starting text, the
      //    length cap (24 by default; a maker name takes 64, the maker list's cap),
      //    and true to take letters past ASCII (accented names). Outputs: the dialog
      //    asked for; it is built and opened, and takes the keyboard, on the next
      //    settle frame (HorizonShipBuilder.later). The field shows a caret. Enter
      //    confirms. Esc cancels. Nothing blinks, so this is not per-frame work.
      // Dependencies: later, openPop, beginText. Author: Moragar. Last modified: 2026-12-10.
      internal static function askName(param1:HsbKit, param2:HorizonShipBuilder, param3:String, param4:Function, param5:String = "", param6:int = 24, param7:Boolean = false):void
      {
         param2.later(function():void { askNow(param1,param2,param3,param4,param5,param6,param7); });
      }

      // Builds and opens the name dialog. Settle frame only (askName).
      private static function askNow(param1:HsbKit, param2:HorizonShipBuilder, param3:String, param4:Function, param5:String, param6:int, param7:Boolean):void
      {
         var d:HsbDialog = new HsbDialog(param1,param2,"prompt",param3);
         d.modal = true;
         d.promptMax = param6 > 0 ? param6 : 24;
         d.promptWide = param7;
         // A rename starts from the old name, cut to the field's cap.
         d.promptText = param5 != null ? param5.substring(0,d.promptMax) : "";
         d.promptCaret = d.promptText.length;
         d.anchorX = -1;
         d.anchorY = -1;
         d.pick = function(param5:String, param6:*):void
         {
            if(param5 == "ok" && param4 != null) { param4(d.promptText); }
         };
         d.paint();
         param2.openPop(d);
         param2.beginText(d);
      }

      // File names keep letters, digits, space, dash and underscore; the DLL checks again.
      internal static function safeFileName(param1:String):String
      {
         var out:String = "";
         var i:int = 0;
         while(i < param1.length && out.length < MAX_STEM)
         {
            var c:String = param1.charAt(i);
            var n:Number = param1.charCodeAt(i);
            var ok:Boolean = (n >= 48 && n <= 57) || (n >= 65 && n <= 90) || (n >= 97 && n <= 122) || c == " " || c == "-" || c == "_";
            out += ok ? c : "_";
            i++;
         }
         out = HsbPillModel.trim(out);
         if(out.length == 0) { return "pill"; }
         // Windows opens CON, PRN, AUX, NUL, COM0-9 and LPT0-9 as devices whatever the
         // extension (the DLL refuses them), so such a name gets a trailing underscore.
         var low:String = out.toLowerCase();
         var device:Boolean = ["con","prn","aux","nul"].indexOf(low) >= 0 ||
            (low.length == 4 && (low.substr(0,3) == "com" || low.substr(0,3) == "lpt") && low.charCodeAt(3) >= 48 && low.charCodeAt(3) <= 57);
         return device ? out + "_" : out;
      }

      internal function paint():void
      {
         this.wipe();
         if(this.kind == "menu") { this.paintMenu(); }
         else if(this.kind == "export") { this.paintExport(); }
         else if(this.kind == "prompt") { this.paintPrompt(); }
         else { this.paintConfirm(); }
         this.drawFocus();
      }

      // Mockup 14: caps title, white rows, accent action rows below a rule, a check on the
      // chosen row, a muted note on a row that cannot be used. A long menu shows one
      // page. The wheel and the arrows move the page. Nothing here runs per frame.
      private function paintMenu():void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var pad:Number = 16;
         var rowH:Number = k.u(32);
         var widest:Number = k.u(200);
         var probe:TextField = k.text(14,HsbKit.TEXT);
         // A menu of pinnable rows says how many are pinned beside its title and, under
         // the rows, what a pin does.
         var pins:Boolean = false;
         var pinned:int = 0;
         var i:int = 0;
         while(i < this.items.length)
         {
            var it:Object = this.items[i];
            k.put(probe,String(it.label));
            var extra:Number = it.right != null || (it.note != null && String(it.note).length > 0) ? k.u(90) : (it.on == true ? k.u(30) : 0);
            if(it.swatch != null) { extra += 22; }
            if(it.pin != null)
            {
               extra += k.u(22) + 8 + (it.on == true ? 0 : k.u(30));
               pinned += it.pin == "on" ? 1 : 0;
               pins = true;
            }
            widest = Math.max(widest,probe.textWidth + extra);
            i++;
         }
         // The line under a menu of pins is never cut short: the menu is at least as
         // wide as its hint and as the limit's warning, so it keeps its width when a
         // refused pin shows the warning. A warning that names another tab is longer
         // and may widen it (onAct places the menu again).
         var hint:String = "";
         if(pins)
         {
            hint = this.pinTally && pinned >= HsbPillModel.MAX_PINNED ? "Unpin one to pin another." : "Pin up to " + HsbPillModel.MAX_PINNED + " pills to " + (this.pinTally ? "the bar." : "each tab's bar.");
            var foot:TextField = k.text(12,HsbKit.MUTED);
            var lines:Array = [hint,HsbPillModel.pinWarning(""),this.pinNote];
            var f:int = 0;
            while(f < lines.length)
            {
               k.put(foot,String(lines[f]));
               widest = Math.max(widest,foot.textWidth - 6);
               f++;
            }
         }
         var w:Number = Math.min(k.u(380),widest + pad * 2 + 12);
         var titleH:Number = this.title.length > 0 ? k.u(34) : 8;
         var vis:int = this.items.length < MENU_VIS ? this.items.length : MENU_VIS;
         if(!this.menuPlaced)
         {
            this.menuPlaced = true;
            var onAt:int = 0;
            var n:int = 0;
            while(n < this.items.length)
            {
               if(this.items[n].on == true) { onAt = n; break; }
               n++;
            }
            this.menuAt = onAt - int(vis / 2);
         }
         if(vis == 0) { this.menuAt = 0; }
         else if(this.menuAt > this.items.length - vis) { this.menuAt = this.items.length - vis; }
         if(this.menuAt < 0) { this.menuAt = 0; }
         var ruleAt:int = -1;
         i = this.menuAt;
         while(i < this.menuAt + vis && i < this.items.length)
         {
            if(this.items[i].accent == true && i > 0 && this.items[i - 1].accent != true) { ruleAt = i; break; }
            i++;
         }
         var footH:Number = pins ? k.u(30) : 0;
         var h:Number = titleH + (vis > 0 ? vis : 1) * rowH + (ruleAt >= 0 ? 9 : 0) + 8 + footH;
         k.card(this.graphics,0,0,w,h,10);
         if(this.title.length > 0) { k.label(this,pad,12,this.title.toUpperCase(),12,k.accent,true,2); }
         if(pins)
         {
            var full:Boolean = this.pinTally && pinned >= HsbPillModel.MAX_PINNED;
            if(this.pinTally)
            {
               var count:TextField = k.text(12,full ? k.accent : HsbKit.LABEL,true,0,"right");
               k.put(count,pinned + "/" + HsbPillModel.MAX_PINNED + " pinned");
               count.width = k.u(110);
               this.add(count,w - pad - k.u(110),12);
            }
            k.hline(g,pad,h - footH - 2,w - pad * 2,HsbKit.EDGE,1);
            // A refused pin says why, in the warning color, until the next pin press.
            var warned:Boolean = this.pinNote.length > 0;
            k.label(this,pad,h - footH + 3,warned ? this.pinNote : hint,12,warned ? HsbKit.ORANGE : HsbKit.MUTED,false,0,w - pad * 2);
         }
         var y:Number = titleH;
         if(this.items.length == 0) { k.label(this,pad,y + 6,"Nothing here yet",13,HsbKit.MUTED); }
         i = this.menuAt;
         var shown:int = 0;
         while(i < this.items.length && shown < vis)
         {
            var row:Object = this.items[i];
            if(i == ruleAt)
            {
               k.hline(g,pad,y + 4,w - pad * 2,HsbKit.EDGE,1);
               y += 9;
            }
            if(row.head == true)
            {
               // A caption between rows: it takes no press and no focus.
               k.label(this,pad,y + (rowH - k.u(22)) / 2 + 3,String(row.label),12,HsbKit.MUTED,true,1.5,w - pad * 2);
               y += rowH;
               i++;
               shown++;
               continue;
            }
            var dim:Boolean = row.dim == true;
            // The room a pin button takes at the row's right end.
            var pinS:Number = k.u(22);
            var pinRoom:Number = row.pin != null ? pinS + 8 : 0;
            if(i == this.hoverAt && !dim) { k.fill(g,6,y,w - 12,rowH,6,HsbKit.SELECT,1); }
            var color:uint = dim ? HsbKit.DIM : (row.accent == true ? k.accent : HsbKit.TEXT);
            var lx:Number = pad;
            // A color row (the accent menu) shows its swatch in front of the name.
            if(row.swatch != null)
            {
               k.fill(g,pad,y + (rowH - 14) / 2,14,14,3,uint(row.swatch),1);
               lx = pad + 22;
            }
            k.label(this,lx,y + (rowH - k.u(22)) / 2,String(row.label),14,color,row.on == true,0,w - pad * 2 - (row.pin != null && row.right == null && !dim ? k.u(30) : k.u(90)) - pinRoom - (lx - pad));
            if(row.right != null)
            {
               var rt:TextField = k.text(12,k.accent,true,1.5,"right");
               k.put(rt,String(row.right));
               rt.width = k.u(90);
               this.add(rt,w - pad - pinRoom - k.u(90),y + (rowH - rt.height) / 2 + 1);
            }
            else if(dim && row.note != null && String(row.note).length > 0)
            {
               var nt:TextField = k.text(12,HsbKit.MUTED,false,0,"right");
               k.put(nt,String(row.note));
               nt.width = k.u(120);
               this.add(nt,w - pad - pinRoom - k.u(120),y + (rowH - nt.height) / 2 + 1);
            }
            else if(row.on == true) { k.icon(g,"check",w - pad - pinRoom - 16,y + (rowH - 16) / 2,16,k.accent,1); }
            if(!dim) { this.hit(6,y,w - 12,rowH,"row",i); }
            if(row.pin != null)
            {
               // The pin: filled in the accent for a pinned row, an outline for one that
               // can be pinned, and dim while every place is taken. A dim pin still takes
               // the press: the owner refuses it and its warning shows under the rows,
               // where a dead button would leave the player guessing. It is recorded
               // after the row, so a press on it is the pin's, not the row's.
               var px:Number = w - pad - pinS;
               var py:Number = y + (rowH - pinS) / 2;
               var isPin:Boolean = row.pin == "on";
               var canPin:Boolean = isPin || row.pin == "off";
               k.fill(g,px,py,pinS,pinS,5,isPin ? k.accentDim(0.22) : 0x1A2128,1);
               k.outline(g,px,py,pinS,pinS,5,isPin ? k.accent : (canPin ? HsbKit.EDGE_HI : HsbKit.EDGE),1);
               k.icon(g,isPin ? "pin" : "pinOff",px + 4,py + 4,pinS - 8,isPin ? k.accent : (canPin ? HsbKit.LABEL : HsbKit.DIM),1);
               if(canPin || this.pinFn != null) { this.hit(px - 2,y,pinS + 4,rowH,"pin",i); }
            }
            y += rowH;
            i++;
            shown++;
         }
         if(this.focusAt >= this.hits.length) { this.focusAt = this.hits.length - 1; }
         this.boxW = w;
         this.boxH = h;
      }

      // Mockup 15: where the pill went, as a path relative to the game folder.
      private function paintExport():void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var pad:Number = 18;
         var w:Number = k.u(413);
         k.label(this,pad,16,this.title,12,k.accent,true,2);
         var capW:Number = k.closeCap(this,w - pad - k.u(40),12,this.hsb.closeCap(),k.u(22));
         this.hit(w - pad - capW - 4,8,capW + 8,k.u(30),"close");
         var y:Number = 16 + k.u(30);
         k.icon(g,"diamond",pad,y + 3,14,k.accent,1);
         var name:TextField = k.label(this,pad + 20,y,this.subject,16,HsbKit.TEXT,true,0,w - pad * 2 - 20);
         y += name.height + 10;
         var failed:Boolean = this.state == "fail" || this.state == "taken";
         k.label(this,pad,y,failed ? "Not saved to" : "Saved to",12,HsbKit.MUTED);
         y += k.u(20);
         var path:TextField = k.text(13,HsbKit.LABEL);
         path.multiline = true;
         path.wordWrap = true;
         path.width = w - pad * 2;
         k.put(path,PILL_FOLDER + this.fileName);
         path.height = path.textHeight + 6;
         this.add(path,pad,y);
         y += path.height + 10;
         var msg:String = "Saving\u2026";
         var ink:uint = HsbKit.MUTED;
         var back:uint = 0x1A2128;
         if(this.state == "ok")
         {
            msg = "Exported \u00B7 share this file";
            ink = HsbKit.GREEN;
            back = HsbKit.GREEN_BG;
         }
         else if(failed)
         {
            msg = this.state == "taken" ? "Not saved: " + HorizonShipBuilder.SHARE_TRIES + " files already use this name" : "Could not save the file";
            ink = HsbKit.RED;
            back = HsbKit.RED_BG;
         }
         var mt:TextField = k.text(13,ink,true);
         k.put(mt,msg);
         k.fit(mt);
         var chipH:Number = k.u(28);
         var chipW:Number = mt.width + (this.state == "saving" ? 20 : 40);
         k.fill(g,pad,y,chipW,chipH,7,back,1);
         if(this.state == "ok") { k.icon(g,"check",pad + 8,y + (chipH - 16) / 2,16,ink,1); }
         else if(failed) { k.icon(g,"xCircle",pad + 8,y + (chipH - 16) / 2,16,ink,1); }
         this.add(mt,pad + (this.state == "saving" ? 10 : 30),y + (chipH - mt.height) / 2);
         y += chipH + 16;
         k.card(this.graphics,0,0,w,y,12);
         this.boxW = w;
         this.boxH = y;
      }

      // Purpose: the new-category dialog. A title, a text field with a caret, OK and Cancel.
      // Inputs: none. Outputs: the dialog size. The caret is a character, not a blink.
      // Dependencies: HsbKit. Author: Moragar. Last modified: 2026-12-06.
      private function paintPrompt():void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var pad:Number = 24;
         var w:Number = k.u(420);
         var title:TextField = k.text(16,HsbKit.TEXT,true);
         k.put(title,this.title);
         k.fit(title,w - pad * 2);
         var field:TextField = k.text(14,HsbKit.TEXT);
         var at:int = Math.max(0,Math.min(this.promptCaret,this.promptText.length));
         var before:String = this.promptText.substring(0,at);
         var after:String = this.promptText.substring(at);
         k.put(field,before + "|" + after);
         // A long name keeps the caret in view: text after the caret goes first, then
         // text before it, each marked with an ellipsis.
         var room:Number = w - pad * 2 - 24;
         var tail:int = after.length;
         var cut:int = 0;
         while(field.textWidth + 6 > room && (tail > 0 || cut < before.length))
         {
            if(tail > 0) { tail--; }
            else { cut++; }
            k.put(field,(cut > 0 ? "\u2026" : "") + before.substring(cut) + "|" + after.substring(0,tail) + (tail < after.length ? "\u2026" : ""));
         }
         k.fit(field,room);
         var fieldH:Number = k.u(36);
         var bh:Number = k.u(32);
         var y:Number = 22 + title.height + 14 + fieldH + 16 + bh + 22;
         k.card(g,0,0,w,y,12);
         var ty:Number = 22;
         this.add(title,pad,ty);
         var fieldY:Number = ty + title.height + 14;
         k.fill(g,pad,fieldY,w - pad * 2,fieldH,8,0x12181E,1);
         k.outline(g,pad,fieldY,w - pad * 2,fieldH,8,k.accent,1);
         this.add(field,pad + 12,fieldY + (fieldH - field.height) / 2);
         var by:Number = fieldY + fieldH + 16;
         var cancelW:Number = k.u(88);
         var okW:Number = k.u(88);
         var okX:Number = w - pad - okW;
         k.button(this,okX - 10 - cancelW,by,"Cancel","outline","cancel",null,bh,cancelW);
         k.button(this,okX,by,"OK","accent","ok",null,bh,okW);
         this.boxW = w;
         this.boxH = y;
      }

      // Mockup 16: orange CONFIRM tag, the question, the subject in the accent, the body.
      private function paintConfirm():void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var pad:Number = 24;
         var w:Number = k.u(470);
         var y:Number = 22;
         var tag:TextField = k.text(12,HsbKit.ORANGE,true,1.5);
         k.put(tag,"CONFIRM");
         k.fit(tag);
         var tagH:Number = k.u(24);
         var tagW:Number = 30 + tag.width + 10;
         k.fill(g,pad,y,tagW,tagH,tagH / 2,HsbKit.ORANGE_BG,1);
         k.outline(g,pad,y,tagW,tagH,tagH / 2,HsbKit.ORANGE,1);
         k.icon(g,"info",pad + 8,y + (tagH - 15) / 2,15,HsbKit.ORANGE,1);
         this.add(tag,pad + 28,y + (tagH - tag.height) / 2);
         y += tagH + 14;
         var q:TextField = k.text(18,HsbKit.TEXT,true);
         q.multiline = true;
         q.wordWrap = true;
         q.width = w - pad * 2;
         k.put(q,this.title);
         q.height = q.textHeight + 6;
         this.add(q,pad,y);
         y += q.height + 6;
         if(this.subject.length > 0)
         {
            var s:TextField = k.label(this,pad,y,this.subject,15,k.accent,true,0,w - pad * 2);
            y += s.height + 10;
         }
         var i:int = 0;
         while(i < this.body.length)
         {
            var line:TextField = k.text(13,HsbKit.LABEL);
            line.multiline = true;
            line.wordWrap = true;
            line.width = w - pad * 2;
            k.put(line,String(this.body[i]));
            line.height = line.textHeight + 6;
            this.add(line,pad,y);
            y += line.height + 2;
            i++;
         }
         y += 18;
         var bh:Number = k.u(32);
         var yes:TextField = k.text(13,HsbKit.ORANGE,true,1);
         k.put(yes,this.yesLabel);
         k.fit(yes);
         var yesW:Number = Math.max(k.u(80),yes.width + 28);
         var noW:Number = k.u(80);
         var yx:Number = w - pad - yesW;
         var nx:Number = yx - 10 - noW;
         k.button(this,nx,y,"No","outline","no",null,bh,noW);
         k.button(this,yx,y,this.yesLabel,"orange","yes",null,bh,yesW);
         y += bh + 22;
         k.card(this.graphics,0,0,w,y,12);
         this.boxW = w;
         this.boxH = y;
      }

      override internal function onHover(param1:Number, param2:Number):void
      {
         if(this.kind != "menu") { return; }
         var hit:Object = param1 < 0 ? null : this.hitAt(param1,param2);
         var at:int = hit != null && String(hit.id) == "row" ? int(hit.data) : -1;
         if(at != this.hoverAt)
         {
            this.hoverAt = at;
            this.paint();
         }
      }

      // Purpose: move a long menu by one row or one page.
      // Inputs: a key token. Outputs: true when the page moved. A short menu
      //    returns false so the usual arrow walk still wraps. Not per frame.
      // Dependencies: menuAt. Author: Moragar. Last modified: 2026-12-06.
      private function scrollMenu(param1:String):Boolean
      {
         if(this.kind != "menu" || this.items.length <= MENU_VIS) { return false; }
         var maxAt:int = this.items.length - MENU_VIS;
         if(param1 == "pgdn" || param1 == "pgup")
         {
            this.menuAt += param1 == "pgdn" ? MENU_VIS : -MENU_VIS;
            if(this.menuAt > maxAt) { this.menuAt = maxAt; }
            if(this.menuAt < 0) { this.menuAt = 0; }
            this.paint();
            return true;
         }
         if((param1 == "down" || param1 == "right") && this.focusAt >= 0 && this.focusAt >= this.hits.length - 1 && this.menuAt < maxAt)
         {
            this.menuAt++;
            this.focusAt = 999;
            this.paint();
            return true;
         }
         if((param1 == "up" || param1 == "left") && this.focusAt <= 0 && this.menuAt > 0)
         {
            this.menuAt--;
            this.focusAt = 0;
            this.paint();
            return true;
         }
         return false;
      }

      override internal function onWheel(param1:Number, param2:Number, param3:Number):void
      {
         if(this.kind != "menu" || this.items.length <= MENU_VIS) { return; }
         var maxAt:int = this.items.length - MENU_VIS;
         var next:int = this.menuAt - int(param1);
         if(next < 0) { next = 0; }
         if(next > maxAt) { next = maxAt; }
         if(next == this.menuAt) { return; }
         this.menuAt = next;
         this.paint();
      }

      override internal function onChar(param1:int):void
      {
         if(this.kind != "prompt") { return; }
         if(param1 < 32 || param1 == 127 || this.promptText.length >= this.promptMax) { return; }
         // Past ASCII only where the name allows it, and never the C1 control range.
         if(param1 > 126 && (!this.promptWide || param1 < 160)) { return; }
         var ch:String = String.fromCharCode(param1);
         if(ch == "\t") { return; }
         var at:int = Math.max(0,Math.min(this.promptCaret,this.promptText.length));
         this.promptText = this.promptText.substring(0,at) + ch + this.promptText.substring(at);
         this.promptCaret = at + 1;
         this.paint();
      }

      override internal function onKey(param1:String):Boolean
      {
         if(this.kind == "prompt")
         {
            if(param1 == "cancel") { this.answer("cancel"); return true; }
            if(param1 == "ok") { this.answer("ok"); return true; }
            // Backspace and Delete remove a character and the left and right arrows move
            // the caret, as in Assign's text fields. Other keys are held, so typing does
            // not reach the game's hotkeys.
            if(param1 == "bksp" || param1 == "del" || param1 == "left" || param1 == "right")
            {
               var text:String = this.promptText;
               var at:int = Math.max(0,Math.min(this.promptCaret,text.length));
               if(param1 == "bksp" && at > 0) { text = text.substring(0,at - 1) + text.substring(at); at--; }
               else if(param1 == "del" && at < text.length) { text = text.substring(0,at) + text.substring(at + 1); }
               else if(param1 == "left") { at = Math.max(0,at - 1); }
               else if(param1 == "right") { at = Math.min(text.length,at + 1); }
               this.promptText = text;
               this.promptCaret = at;
               this.paint();
            }
            return true;
         }
         if(param1 == "cancel")
         {
            if(this.kind == "confirm") { this.answer("no"); return true; }
            return false;
         }
         if(this.scrollMenu(param1)) { return true; }
         return this.navKey(param1);
      }

      override internal function onAct(param1:String, param2:*):void
      {
         if(param1 == "close")
         {
            this.hsb.closePop(this,false);
            return;
         }
         if(this.kind == "confirm")
         {
            this.answer(param1);
            return;
         }
         if(this.kind == "prompt")
         {
            if(param1 == "ok" || param1 == "cancel") { this.answer(param1); }
            return;
         }
         if(param1 == "pin")
         {
            // The pin beside a row: the owner changes it and hands back the rows as
            // they are now. The menu stays open on the same page.
            var pinRow:Object = this.items[int(param2)];
            var next:Array = pinRow != null && this.pinFn != null ? this.pinFn(pinRow.data) as Array : null;
            if(next != null)
            {
               // The rows change places (a pinned row moves up): the keys' focus goes
               // with the row whose pin was pressed.
               var follow:Boolean = this.focusAt >= 0;
               var wide:Number = this.boxW;
               this.items = next;
               this.paint();
               // A warning that names a tab can widen the menu: it is kept on the screen.
               if(this.boxW != wide) { this.hsb.place(); }
               if(follow) { this.focusData(pinRow.data); }
            }
            return;
         }
         if(param1 != "row") { return; }
         var row:Object = this.items[int(param2)];
         if(row == null || row.dim == true || row.head == true) { return; }
         var cb:Function = this.pick;
         this.hsb.closePop(this,true);
         if(cb != null) { cb(String(row.id),row.data); }
      }

      private function answer(param1:String):void
      {
         var cb:Function = this.pick;
         this.pick = null;
         this.hsb.closePop(this,param1 == "yes" || param1 == "ok");
         if(cb != null) { cb(param1,null); }
      }
   }
}
