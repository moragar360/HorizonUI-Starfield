package
{
   import flash.display.Graphics;
   import flash.text.TextField;

   // Purpose: the column chooser from gold mockup 8. Up to four columns after Name, one set per
   //    tab; drag a row to reorder, switch a row to show or hide it.
   //    The available columns are a window of rows sized to the screen: a tab whose
   //    parts carry many stats lists more columns than fit, so the window scrolls with
   //    the wheel, a scrollbar, the arrow keys or D-pad at its edges, and Page Up/Down.
   // Inputs: the browser's live column list, the columns available on this tab and the pill
   //    that brings its own columns; pointer, wheel and keys routed by HorizonShipBuilder.
   // Outputs: changes apply to the list at once; Done or a click outside saves the set for
   //    this tab (Columns.<tab> in the user ini); Esc puts the old set back.
   // Dependencies: HsbBrowser (columns, availableColumns, columnLabel, previewColumns,
   //    saveColumns, resetColumns, pillColumns, tabLabel, sortInfo), HorizonShipBuilder
   //    (viewRect, uiScale: the room on screen), HsbBox, HsbKit.
   // Performance: painted when opened and on a press, drag step, wheel step or key.
   //    No timer and no per-frame work.
   // Author: Moragar. Last modified: 2026-12-09.
   public class HsbColumns extends HsbBox
   {
      private var hsb:HorizonShipBuilder;
      private var browser:HsbBrowser;
      private var before:Array;
      private var shown:Array;
      private var dragId:String = "";
      private var dragFrom:Number = 0;
      private var rowTop:Number = 0;
      private var rowPitch:Number = 39;
      private var cancelled:Boolean = false;
      private var reset:Boolean = false;
      // The available rows: the fewest the window ever shows, the first row shown, how
      // many are shown and exist (set by paint), and the scrollbar's track for a drag.
      private static const AVAIL_MIN:int = 3;
      private static const VIEW_MARGIN:Number = 16;
      private static const BAR_W:Number = 4;
      private var availAt:int = 0;
      private var availVis:int = 0;
      private var availCount:int = 0;
      private var barTop:Number = 0;
      private var barH:Number = 0;
      private var barDrag:Boolean = false;

      public function HsbColumns(param1:HsbKit, param2:HorizonShipBuilder, param3:HsbBrowser)
      {
         super(param1,"HsbColumns");
         this.hsb = param2;
         this.browser = param3;
         this.before = param3.tabColumns();
         this.shown = this.before.slice();
         this.lightDismiss = true;
         this.paint();
      }

      private function available():Array
      {
         var out:Array = [];
         var all:Array = this.browser.availableColumns();
         var i:int = 0;
         while(i < all.length)
         {
            if(this.shown.indexOf(String(all[i])) < 0) { out.push(String(all[i])); }
            i++;
         }
         return out;
      }

      internal function paint():void
      {
         this.wipe();
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var w:Number = k.u(416);
         var pad:Number = 22;
         var inset:Number = 10;
         var tab:String = this.browser.tabLabel();
         var y:Number = 18;
         var title:TextField = k.label(this,pad,y,"COLUMNS",17,HsbKit.TEXT,true,3);
         var saved:Boolean = this.hsb.columnSets[this.browser.tabKeyNow()] != null && String(this.hsb.columnSets[this.browser.tabKeyNow()]).length > 0;
         var chip:TextField = k.text(13,k.accent,true);
         k.put(chip,(saved ? "Saved for " : "Default for ") + tab);
         k.fit(chip,k.u(200));
         var chipH:Number = k.u(22);
         var chipX:Number = pad + title.width + 10;
         var chipY:Number = y + (title.height - chipH) / 2;
         k.fill(g,chipX,chipY,chip.width + 16,chipH,chipH / 2,k.accentDim(0.18),1);
         k.outline(g,chipX,chipY,chip.width + 16,chipH,chipH / 2,k.accent,saved ? 1 : 0.5);
         this.add(chip,chipX + 8,chipY + (chipH - chip.height) / 2);
         var capW:Number = k.closeCap(this,w - pad - k.u(38),chipY - 1,this.hsb.closeCap(),k.u(24));
         this.hit(w - pad - capW - 4,chipY - 5,capW + 8,k.u(32),"close");
         y += title.height + 10;
         k.label(this,pad,y,"Pick up to " + HsbPillModel.MAX_COLUMNS + ". Drag to reorder. Name is always first.",13,HsbKit.LABEL,false,0,w - pad * 2);
         y += k.u(26);
         k.hline(g,pad,y,w - pad * 2,HsbKit.EDGE,1);
         y += 14;
         k.label(this,pad,y,"SHOWN",13,k.accent,true,2);
         var count:TextField = k.text(13,HsbKit.MUTED,false,0,"right");
         k.put(count,this.shown.length + " of " + HsbPillModel.MAX_COLUMNS);
         count.width = 80;
         this.add(count,w - pad - 80,y);
         y += k.u(24);
         var rowH:Number = k.u(34);
         this.rowPitch = rowH + 5;
         this.rowTop = y;
         var sortInfo:Object = this.browser.sortInfo();
         var i:int = 0;
         while(i < this.shown.length)
         {
            var id:String = String(this.shown[i]);
            var dragging:Boolean = id == this.dragId;
            var ry:Number = y;
            if(dragging)
            {
               k.fill(g,inset,ry,w - inset * 2,rowH,7,HsbKit.SELECT,1);
               k.fill(g,inset + 1,ry + 9,3,rowH - 18,1.5,k.accent,1);
            }
            else { k.fill(g,inset,ry,w - inset * 2,rowH,7,HsbKit.ROW,1); }
            k.icon(g,"handle",inset + 12,ry + (rowH - 16) / 2,16,HsbKit.LABEL,1);
            var lab:TextField = k.label(this,inset + 40,ry + (rowH - k.u(24)) / 2,this.browser.columnLabel(id),15,HsbKit.TEXT,false,0,k.u(180));
            if(String(sortInfo.col) == id && !dragging)
            {
               k.label(this,lab.x + lab.width + 4,ry + (rowH - k.u(20)) / 2 + 1,sortInfo.desc == true ? "Sorted, high to low" : "Sorted, low to high",13,k.accent,false,0,k.u(150));
            }
            var tx:Number = w - inset - 14 - k.u(38);
            if(dragging)
            {
               var dt:TextField = k.text(13,k.accent,true,1.5,"right");
               k.put(dt,"DRAGGING");
               dt.width = 110;
               this.add(dt,tx - 10 - 110,ry + (rowH - dt.height) / 2);
            }
            var lastOne:Boolean = this.shown.length <= 1;
            k.toggle(g,tx,ry + (rowH - k.u(18)) / 2,true,!lastOne);
            this.hit(inset,ry,tx - inset - 8,rowH,"grip",id);
            if(!lastOne) { this.hit(tx - 6,ry,k.u(38) + 12,rowH,"toggle",id); }
            y += this.rowPitch;
            i++;
         }
         y += 8;
         var avail:Array = this.available();
         var headT:TextField = k.label(this,pad,y,"AVAILABLE FOR " + tab.toUpperCase(),13,k.accent,true,2,w - pad * 2 - k.u(90));
         y += k.u(26);
         // Everything under the rows is measured before they are drawn, so the rows get
         // exactly the height the screen has left and the card never runs off its edge.
         var others:String = this.otherTabs();
         var ot:TextField = k.text(13,HsbKit.MUTED);
         ot.multiline = true;
         ot.wordWrap = true;
         ot.width = w - pad * 2;
         k.put(ot,others);
         ot.height = ot.textHeight + 6;
         var btnH:Number = k.u(30);
         var foot:Number = 6 + 12 + ot.height + 8 + 14 + btnH + 18;
         var pill:Object = this.browser.pillColumns();
         var l1:TextField = null;
         var l2:TextField = null;
         var bx:Number = inset;
         var bw:Number = w - inset * 2;
         var bh:Number = 0;
         if(pill != null)
         {
            var cols:Array = pill.columns as Array;
            var names:Array = [];
            var c:int = 0;
            while(c < cols.length)
            {
               names.push(this.browser.columnLabel(HsbPillModel.columnId(String(cols[c]))));
               c++;
            }
            l1 = k.text(13,HsbKit.TEXT,true);
            k.put(l1,String(pill.name) + " brings its own columns:");
            k.fit(l1,bw - 44);
            l2 = k.text(13,HsbKit.LABEL);
            l2.multiline = true;
            l2.wordWrap = true;
            l2.width = bw - 44;
            k.put(l2,names.join(", ") + ". Used while that pill is on.");
            l2.height = l2.textHeight + 6;
            bh = 12 + l1.height + l2.height + 8;
            foot += bh + 10;
         }
         var full:Boolean = this.shown.length >= HsbPillModel.MAX_COLUMNS;
         this.availCount = avail.length;
         this.availVis = Math.min(avail.length,this.rowsThatFit(y,foot));
         this.availAt = HorizonShipBuilder.clampInt(this.availAt,0,Math.max(0,avail.length - this.availVis));
         var scrolls:Boolean = avail.length > this.availVis;
         if(scrolls)
         {
            // Which rows of how many: the list is longer than the window.
            var span:TextField = k.text(13,HsbKit.MUTED,false,0,"right");
            k.put(span,(this.availAt + 1) + "\u2013" + (this.availAt + this.availVis) + " of " + avail.length);
            span.width = k.u(90);
            this.add(span,w - pad - k.u(90),headT.y);
         }
         this.barTop = y;
         this.barH = this.availVis * this.rowPitch - 5;
         i = this.availAt;
         while(i < this.availAt + this.availVis)
         {
            var aid:String = String(avail[i]);
            k.icon(g,"handle",inset + 12,y + (rowH - 16) / 2,16,HsbKit.DIM,1);
            k.label(this,inset + 40,y + (rowH - k.u(24)) / 2,this.browser.columnLabel(aid),15,full ? HsbKit.MUTED : HsbKit.TEXT,false,0,k.u(220));
            var ax:Number = w - inset - 14 - k.u(38);
            k.toggle(g,ax,y + (rowH - k.u(18)) / 2,false,!full);
            // A row is a control also when four columns are shown (the press then adds
            // nothing): the keys and the D-pad walk the rows to scroll the list.
            this.hit(inset,y,w - inset * 2 - (scrolls ? 12 : 0),rowH,"toggle",aid);
            y += this.rowPitch;
            i++;
         }
         if(scrolls)
         {
            var barX:Number = w - inset - 8;
            k.fill(g,barX,this.barTop,BAR_W,this.barH,BAR_W / 2,0x1D2328,1);
            var thumb:Number = Math.max(24,this.barH * this.availVis / avail.length);
            var thumbAt:Number = (this.barH - thumb) * this.availAt / Math.max(1,avail.length - this.availVis);
            k.fill(g,barX,this.barTop + thumbAt,BAR_W,thumb,BAR_W / 2,this.barDrag ? k.accent : 0x59626A,1);
            // "_" keeps the bar out of the key focus walk; a press on it starts a drag.
            this.hit(barX - 4,this.barTop,BAR_W + 12,this.barH,"_bar");
         }
         if(avail.length == 0)
         {
            k.label(this,pad,y + 6,"Every column for this tab is shown.",13,HsbKit.MUTED);
            y += rowH;
         }
         y += 6;
         k.hline(g,pad,y,w - pad * 2,HsbKit.EDGE,1);
         y += 12;
         this.add(ot,pad,y);
         y += ot.height + 8;
         if(pill != null)
         {
            k.fill(g,bx,y,bw,bh,8,HsbKit.HEAD,1);
            k.icon(g,"diamond",bx + 12,y + 13,12,k.accent,1);
            this.add(l1,bx + 32,y + 10);
            this.add(l2,bx + 32,y + 10 + l1.height);
            y += bh + 10;
         }
         y += 14;
         k.button(this,pad,y,"RESET TO DEFAULT","outline","reset",null,btnH);
         k.button(this,w - pad - k.u(80),y,"DONE","accent","done",null,btnH,k.u(80));
         y += btnH + 18;
         k.card(this.graphics,0,0,w,y,14);
         this.boxW = w;
         this.boxH = y;
         this.drawFocus();
      }

      // Purpose: how many available rows the screen has room for.
      // Inputs: the y where the rows start and the height of everything under them,
      //    both in the card's units. Outputs: the row count, never under AVAIL_MIN.
      // Dependencies: HorizonShipBuilder.viewRect and uiScale (popups are drawn at
      //    that scale); rowPitch.
      private function rowsThatFit(param1:Number, param2:Number):int
      {
         var view:Object = this.hsb.viewRect();
         var scale:Number = this.hsb.uiScale > 0 ? this.hsb.uiScale : 1;
         var room:Number = Number(view.height) / scale - VIEW_MARGIN - param1 - param2;
         return Math.max(AVAIL_MIN,int(Math.floor(room / this.rowPitch)));
      }

      // Purpose: scroll the available rows. Inputs: rows to move, down when positive.
      // Outputs: true when the window moved (and was repainted); false at either end.
      private function scrollAvail(param1:int):Boolean
      {
         var to:int = HorizonShipBuilder.clampInt(this.availAt + param1,0,Math.max(0,this.availCount - this.availVis));
         if(to == this.availAt) { return false; }
         this.availAt = to;
         this.paint();
         return true;
      }

      // The scrollbar under the pointer at a local y: the thumb's middle follows it.
      private function barTo(param1:Number):void
      {
         var last:int = Math.max(0,this.availCount - this.availVis);
         if(last == 0 || this.barH <= 0) { return; }
         var thumb:Number = Math.max(24,this.barH * this.availVis / this.availCount);
         var span:Number = Math.max(1,this.barH - thumb);
         var to:int = HorizonShipBuilder.clampInt(int(Math.round((param1 - this.barTop - thumb / 2) / span * last)),0,last);
         if(to != this.availAt)
         {
            this.availAt = to;
            this.paint();
         }
      }

      // Mockup 8's "Other tabs" line: tabs that keep a set of their own.
      private function otherTabs():String
      {
         var names:Array = [];
         var key:String;
         for(key in this.hsb.columnSets)
         {
            // A tab's sort and its column widths are saved beside its set, under the tab's
            // key with a suffix: they are not tabs. A tab whose own key ends in ColW is
            // one (HsbBrowser.holdsWidths tells its set from widths saved in the first
            // key form).
            if(key == this.browser.tabKeyNow() || (key.length > 4 && key.substr(-4) == "Sort") || HsbBrowser.holdsWidths(key,String(this.hsb.columnSets[key]))) { continue; }
            if(String(this.hsb.columnSets[key]).length == 0) { continue; }
            names.push(this.browser.tabNameFor(key));
         }
         if(names.length == 0) { return "Each tab keeps its own set."; }
         names.sort();
         var text:String = names.slice(0,5).join(", ");
         return "Other tabs with their own set: " + text + (names.length > 5 ? "\u2026" : ".");
      }

      private function apply():void
      {
         this.browser.previewColumns(this.shown.slice());
         this.paint();
      }

      override internal function onPress(param1:Object, param2:Number, param3:Number):Boolean
      {
         if(param1 != null && String(param1.id) == "_bar")
         {
            this.barDrag = true;
            this.barTo(this.localY(param3));
            this.paint();
            return true;
         }
         if(param1 == null || String(param1.id) != "grip") { return false; }
         this.dragId = String(param1.data);
         this.dragFrom = this.localY(param3);
         this.paint();
         return true;
      }

      override internal function onMove(param1:Number, param2:Number):void
      {
         if(this.barDrag)
         {
            this.barTo(this.localY(param2));
            return;
         }
         if(this.dragId.length == 0) { return; }
         var ly:Number = this.localY(param2);
         var at:int = HorizonShipBuilder.clampInt(int(Math.floor((ly - this.rowTop) / this.rowPitch)),0,this.shown.length - 1);
         var now:int = this.shown.indexOf(this.dragId);
         if(now >= 0 && at != now)
         {
            this.shown.splice(now,1);
            this.shown.splice(at,0,this.dragId);
            this.apply();
         }
      }

      override internal function onRelease(param1:Number, param2:Number):void
      {
         this.dragId = "";
         this.barDrag = false;
         this.paint();
      }

      // The wheel scrolls the available rows wherever the pointer is on the card: the
      // card has no other list. One row per wheel step.
      override internal function onWheel(param1:Number, param2:Number, param3:Number):void
      {
         this.scrollAvail(-int(param1));
      }

      // Purpose: whether the focused control is the first (param1 < 0) or last
      //    (param1 > 0) available row in the window, where a step scrolls instead.
      private function atAvailEdge(param1:int):Boolean
      {
         var r:Object = this.focusedHit();
         if(r == null || String(r.id) != "toggle" || this.availVis == 0) { return false; }
         var avail:Array = this.available();
         var at:int = avail.indexOf(String(r.data));
         if(at < 0) { return false; }
         return param1 < 0 ? at == this.availAt : at == this.availAt + this.availVis - 1;
      }

      override internal function onKey(param1:String):Boolean
      {
         if(param1 == "cancel")
         {
            this.cancelled = true;
            return false;
         }
         var r:Object = this.focusedHit();
         // Shoulder buttons and tab move the focused shown row; arrows walk the controls.
         if(r != null && (String(r.id) == "grip" || String(r.id) == "toggle") && (param1 == "tabprev" || param1 == "tab"))
         {
            var id:String = String(r.data);
            var at:int = this.shown.indexOf(id);
            // On an available row the shoulder buttons page the list: a controller has
            // no Page Up or Page Down.
            if(at < 0)
            {
               this.scrollAvail(param1 == "tab" ? Math.max(1,this.availVis) : -Math.max(1,this.availVis));
               return true;
            }
            var to:int = HorizonShipBuilder.clampInt(at + (param1 == "tab" ? 1 : -1),0,this.shown.length - 1);
            if(to != at)
            {
               this.shown.splice(at,1);
               this.shown.splice(to,0,id);
               this.apply();
            }
            return true;
         }
         if(param1 == "ok" && r == null)
         {
            this.hsb.closePop(this,true);
            return true;
         }
         // Page keys move the window a page. An arrow or D-pad step from the row at
         // the window's edge scrolls one row and the ring stays on that edge, so
         // walking down reaches every column; at the list's end the ring moves on.
         if(param1 == "pgdn" || param1 == "pgup")
         {
            this.scrollAvail(param1 == "pgdn" ? Math.max(1,this.availVis) : -Math.max(1,this.availVis));
            return true;
         }
         if((param1 == "down" || param1 == "right") && this.atAvailEdge(1) && this.scrollAvail(1)) { return true; }
         if((param1 == "up" || param1 == "left") && this.atAvailEdge(-1) && this.scrollAvail(-1)) { return true; }
         if(r != null && String(r.id) == "grip" && (param1 == "ok" || param1 == "x"))
         {
            this.onAct("toggle",r.data);
            return true;
         }
         return this.navKey(param1);
      }

      override internal function onAct(param1:String, param2:*):void
      {
         switch(param1)
         {
            case "close":
               this.cancelled = true;
               this.hsb.closePop(this,false);
               break;
            case "toggle":
               var id:String = String(param2);
               var at:int = this.shown.indexOf(id);
               if(at >= 0)
               {
                  if(this.shown.length > 1) { this.shown.splice(at,1); }
               }
               else if(this.shown.length < HsbPillModel.MAX_COLUMNS) { this.shown.push(id); }
               this.reset = false;
               this.apply();
               break;
            case "reset":
               this.browser.previewColumns(null);
               this.reset = true;
               this.shown = this.browser.defaultColumns();
               this.apply();
               break;
            case "done":
               this.hsb.closePop(this,true);
               break;
         }
      }

      override internal function onClose(param1:Boolean):void
      {
         this.browser.previewColumns(null);
         if(this.cancelled)
         {
            this.hsb.note("COLUMNS cancel");
            return;
         }
         if(this.reset) { this.browser.resetColumns(); }
         else if(this.shown.join(",") != this.before.join(",")) { this.browser.saveColumns(this.shown.slice()); }
         this.hsb.note("COLUMNS saved n=" + this.shown.length);
      }
   }
}
