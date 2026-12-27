      // ===================== Horizon UI Crew Assign (0.45.0 Phase 1.1) =====================
      // Spliced into vanilla ShipCrewAssignMenu (shipcrewassignmenu.swf / _lrg, game 1.16.244).
      // Native AssignmentCategoryA, capacity checks, ConfirmFunc, and
      // ShipCrewAssignMenu_Assign / ShipCrewAssignMenu_Unassign stay on the host.
      // This block hides the vanilla popup chrome and draws a Horizon card.
      private static const HZCA_LRG:Boolean = __HZCA_LRG__;
      private var hzcaOn:Boolean = false;
      private var hzcaRoot:Sprite = null;
      private var hzcaL10n:Object = null;
      private var hzcaAccent:uint = 0xC5CDDA;
      private var hzcaCard:uint = 0x0B1218;
      private var hzcaCardA:Number = 0.94;
      private var hzcaFont:String = "$MAIN_Font";
      private var hzcaFontPushed:String = "";
      private var hzcaRows:Array = null;
      private var hzcaCats:Array = null;
      private var hzcaSel:int = 0;
      private var hzcaSX:Number = 0;
      private var hzcaSY:Number = 0;
      private var hzcaSW:Number = 1920;
      private var hzcaSH:Number = 1080;

      private function hzcaT(k:String, fb:String) : String
      {
         if(this.hzcaL10n != null)
         {
            var v:* = this.hzcaL10n["crew." + k];
            if(v != null && String(v).length > 0) { return String(v); }
         }
         return fb;
      }

      public function hzcaSetL10n(s:String) : void
      {
         this.hzcaL10n = {};
         if(s == null || s.length == 0) { return; }
         var lines:Array = String(s).split("\n");
         if(lines.length == 0 || String(lines[0]).indexOf("#l10n1") != 0) { return; }
         var i:int = 1;
         while(i < lines.length)
         {
            var line:String = String(lines[i]);
            if(line.length > 0 && line.charAt(line.length - 1) == "\r") { line = line.substr(0, line.length - 1); }
            var tab:int = line.indexOf("\t");
            if(tab > 0) { this.hzcaL10n[line.substring(0, tab)] = line.substring(tab + 1); }
            i++;
         }
         if(this.hzcaOn) { this.hzcaDraw(); }
      }

      // Purpose: public DLL entry. Same accent|card|opacity|fontFace payload as the roster.
      public function hzcaSetStyle(s:String) : void
      {
         if(s == null || s.length == 0) { return; }
         var p:Array = s.split("|");
         if(p.length > 0 && String(p[0]).length > 0) { this.hzcaAccent = uint(parseInt(String(p[0]), 16)); }
         if(p.length > 1 && String(p[1]).length > 0) { this.hzcaCard = uint(parseInt(String(p[1]), 16)); }
         if(p.length > 2)
         {
            var op:Number = Number(p[2]);
            if(op >= 20 && op <= 100) { this.hzcaCardA = op / 100; }
         }
         if(p.length > 3 && String(p[3]).length > 0)
         {
            this.hzcaFontPushed = String(p[3]) == "02" ? "$MAIN_Font" : String(p[3]);
            this.hzcaFont = this.hzcaFontPushed;
         }
         if(this.hzcaOn) { this.hzcaDraw(); }
      }

      private function hzcaBoot() : void
      {
         if(this.hzcaOn) { return; }
         this.hzcaOn = true;
         if(this.hzcaFontPushed.length == 0) { this.hzcaFont = "$MAIN_Font"; }
         this.hzcaRoot = new Sprite();
         this.hzcaRoot.name = "HorizonCrewAssign_mc";
         addChild(this.hzcaRoot);
         this.hzcaHideVanilla();
         addEventListener(Event.REMOVED_FROM_STAGE, this.hzcaOnGone);
         this.hzcaDraw();
      }

      private function hzcaOnGone(e:Event) : void { this.hzcaDrop(); }

      private function hzcaDrop() : void
      {
         removeEventListener(Event.REMOVED_FROM_STAGE, this.hzcaOnGone);
         if(this.hzcaRoot && this.hzcaRoot.parent) { this.hzcaRoot.parent.removeChild(this.hzcaRoot); }
         this.hzcaRoot = null;
         this.hzcaOn = false;
         this.hzcaRows = null;
      }

      private function hzcaHideVanilla() : void
      {
         if(this.PopupAssign_mc)
         {
            this.PopupAssign_mc.alpha = 0;
            this.PopupAssign_mc.mouseEnabled = false;
            this.PopupAssign_mc.mouseChildren = false;
         }
         if(this.PopupUnassign_mc)
         {
            this.PopupUnassign_mc.alpha = 0;
            this.PopupUnassign_mc.mouseEnabled = false;
            this.PopupUnassign_mc.mouseChildren = false;
         }
         var i:int = 0;
         while(i < this.numChildren)
         {
            var ch:* = this.getChildAt(i);
            if(ch != null && ch != this.hzcaRoot && ch != this.PopupAssign_mc && ch != this.PopupUnassign_mc)
            {
               ch.visible = false;
            }
            i++;
         }
      }

      private function hzcaMeasure() : void
      {
         this.hzcaSX = 0;
         this.hzcaSY = 0;
         this.hzcaSW = 1920;
         this.hzcaSH = 1080;
         if(stage == null) { return; }
         try
         {
            var tl:Point = this.globalToLocal(new Point(0, 0));
            var br:Point = this.globalToLocal(new Point(stage.stageWidth, stage.stageHeight));
            if(br.x - tl.x >= 640 && br.y - tl.y >= 360)
            {
               this.hzcaSX = tl.x;
               this.hzcaSY = tl.y;
               this.hzcaSW = br.x - tl.x;
               this.hzcaSH = br.y - tl.y;
            }
         }
         catch(eFit:Error) { }
      }

      // Purpose: collect the same destinations the native assign filter keeps.
      // Vanilla AssignmentFilterComparitor keeps uAvailableCrewSlots > 0.
      private function hzcaTakeRows() : void
      {
         this.hzcaRows = [];
         var cats:Array = this.hzcaCats;
         if(cats == null) { return; }
         var c:int = 0;
         while(c < cats.length)
         {
            var rows:Array = cats[c] != null ? cats[c].AssignmentInfoA as Array : null;
            if(rows != null)
            {
               var r:int = 0;
               while(r < rows.length)
               {
                  var d:Object = rows[r];
                  if(d != null && Number(d.uAvailableCrewSlots) > 0) { this.hzcaRows.push(d); }
                  r++;
               }
            }
            c++;
         }
         if(this.hzcaSel >= this.hzcaRows.length) { this.hzcaSel = 0; }
         this.hzcaSyncNative();
      }

      // Purpose: keep the native selected entry in step so capacity checks stay native.
      private function hzcaSyncNative() : void
      {
         if(this.PopupAssign_mc == null || this.PopupAssign_mc.AssignmentList_mc == null) { return; }
         if(this.hzcaRows == null || this.hzcaSel < 0 || this.hzcaSel >= this.hzcaRows.length) { return; }
         var want:Object = this.hzcaRows[this.hzcaSel];
         var list:* = this.PopupAssign_mc.AssignmentList_mc;
         var n:int = int(list.entryCount);
         var i:int = 0;
         while(i < n)
         {
            list.selectedIndex = i;
            if(list.selectedEntry == want) { return; }
            i++;
         }
      }

      private function hzcaText(p:Sprite, txt:String, x:Number, y:Number, w:Number, size:int, col:uint, bold:Boolean) : void
      {
         var tf:TextField = new TextField();
         var fmt:TextFormat = new TextFormat(this.hzcaFont, size, col, bold);
         tf.defaultTextFormat = fmt;
         tf.embedFonts = true;
         tf.selectable = false;
         tf.mouseEnabled = false;
         tf.x = x;
         tf.y = y;
         tf.width = w;
         tf.height = size + 10;
         tf.text = txt;
         tf.setTextFormat(fmt);
         p.addChild(tf);
      }

      private function hzcaDraw() : void
      {
         if(!this.hzcaOn || this.hzcaRoot == null) { return; }
         this.hzcaHideVanilla();
         this.hzcaMeasure();
         this.hzcaRoot.x = this.hzcaSX;
         this.hzcaRoot.y = this.hzcaSY;
         while(this.hzcaRoot.numChildren > 0) { this.hzcaRoot.removeChildAt(0); }
         this.hzcaRoot.graphics.clear();
         var assignOn:Boolean = this.PopupAssign_mc != null && this.PopupAssign_mc.visible;
         var unassignOn:Boolean = this.PopupUnassign_mc != null && this.PopupUnassign_mc.visible;
         if(!assignOn && !unassignOn) { return; }
         this.hzcaRoot.graphics.beginFill(0x000000, 0.45);
         this.hzcaRoot.graphics.drawRect(0, 0, this.hzcaSW, this.hzcaSH);
         this.hzcaRoot.graphics.endFill();
         var cardW:Number = 720;
         var cardH:Number = assignOn ? 560 : 280;
         var cardX:Number = (this.hzcaSW - cardW) / 2;
         var cardY:Number = (this.hzcaSH - cardH) / 2;
         var card:Sprite = new Sprite();
         card.graphics.lineStyle(1, this.hzcaAccent, 0.9);
         card.graphics.beginFill(this.hzcaCard, this.hzcaCardA);
         card.graphics.drawRoundRect(0, 0, cardW, cardH, 10, 10);
         card.graphics.endFill();
         card.x = cardX;
         card.y = cardY;
         this.hzcaRoot.addChild(card);
         var crew:Object = this.SelectedCrew;
         var crewName:String = crew != null && crew.sName != null ? String(crew.sName) : "";
         if(unassignOn)
         {
            this.hzcaText(card, this.hzcaT("unassign", "UNASSIGN"), 24, 20, 400, 20, this.hzcaAccent, true);
            var where:String = crew != null && crew.sAssignment != null ? String(crew.sAssignment) : "";
            this.hzcaText(card, crewName + "  ·  " + where, 24, 64, cardW - 48, 16, 0xE8F2F5, false);
            this.hzcaText(card, this.hzcaT("unassignAsk", "Remove this crew member from the current assignment?"), 24, 100, cardW - 48, 14, 0xC5CDDA, false);
         }
         else
         {
            this.hzcaTakeRows();
            this.hzcaText(card, this.hzcaT("assign", "ASSIGN"), 24, 18, 400, 20, this.hzcaAccent, true);
            this.hzcaText(card, crewName, 24, 50, cardW - 48, 14, 0xC5CDDA, false);
            var y:Number = 84;
            var i:int = 0;
            if(this.hzcaRows == null || this.hzcaRows.length == 0)
            {
               this.hzcaText(card, this.hzcaT("noAssign", "No assignment has a free slot."), 24, y, cardW - 48, 14, 0x8A9BA8, false);
            }
            while(this.hzcaRows != null && i < this.hzcaRows.length && y < cardH - 90)
            {
               var d:Object = this.hzcaRows[i];
               var sel:Boolean = i == this.hzcaSel;
               var row:Sprite = new Sprite();
               row.graphics.lineStyle(1, sel ? this.hzcaAccent : 0x2A3A44, 0.9);
               row.graphics.beginFill(sel ? 0x1A242C : 0x101820, 0.95);
               row.graphics.drawRoundRect(0, 0, cardW - 48, 44, 6, 6);
               row.graphics.endFill();
               row.x = 24;
               row.y = y;
               row.name = "dest" + i;
               row.addEventListener(MouseEvent.CLICK, this.hzcaClickRow);
               card.addChild(row);
               var slots:String = "";
               if(d != null && d.uOccupiedCrewSlots !== undefined && d.uTotalCrewSlots !== undefined)
               {
                  slots = String(d.uOccupiedCrewSlots) + "/" + String(d.uTotalCrewSlots);
               }
               this.hzcaText(row, String(d != null && d.sName != null ? d.sName : ""), 12, 4, 420, 14, 0xE8F2F5, true);
               this.hzcaText(row, slots, cardW - 160, 12, 100, 13, this.hzcaAccent, false);
               y += 50;
               i++;
            }
            var blocked:Boolean = this.hzcaAssignBlocked();
            if(blocked)
            {
               this.hzcaText(card, this.hzcaT("capBlock", "Not enough free slots for this crew member."), 24, cardH - 84, cardW - 48, 12, 0xE0A0A0, false);
            }
         }
         var ok:Sprite = new Sprite();
         ok.graphics.lineStyle(1, this.hzcaAccent, 1);
         ok.graphics.beginFill(this.hzcaAccent, 0.25);
         ok.graphics.drawRoundRect(0, 0, 140, 32, 6, 6);
         ok.graphics.endFill();
         ok.x = cardW - 312;
         ok.y = cardH - 48;
         ok.addEventListener(MouseEvent.CLICK, this.hzcaClickConfirm);
         card.addChild(ok);
         this.hzcaText(ok, this.hzcaT("confirm", "CONFIRM"), 16, 6, 110, 13, 0xE8F2F5, true);
         var cancel:Sprite = new Sprite();
         cancel.graphics.lineStyle(1, 0x2A3A44, 0.9);
         cancel.graphics.beginFill(this.hzcaCard, 0.9);
         cancel.graphics.drawRoundRect(0, 0, 140, 32, 6, 6);
         cancel.graphics.endFill();
         cancel.x = cardW - 160;
         cancel.y = cardH - 48;
         cancel.addEventListener(MouseEvent.CLICK, this.hzcaClickCancel);
         card.addChild(cancel);
         this.hzcaText(cancel, this.hzcaT("cancel", "CANCEL"), 16, 6, 110, 13, 0xE8F2F5, true);
      }

      // Purpose: same capacity rule as ShipCrewAssignMenu.onAssignConfirm.
      private function hzcaAssignBlocked() : Boolean
      {
         if(this.SelectedCrew == null || this.hzcaRows == null || this.hzcaSel < 0 || this.hzcaSel >= this.hzcaRows.length) { return true; }
         var d:Object = this.hzcaRows[this.hzcaSel];
         if(d == null || this.SelectedCrew.uSlotCost === undefined) { return false; }
         return Number(d.uOccupiedCrewSlots) + Number(this.SelectedCrew.uSlotCost) > Number(d.uAvailableCrewSlots);
      }

      private function hzcaClickRow(e:MouseEvent) : void
      {
         this.hzcaSel = int(String(e.currentTarget.name).substr(4));
         this.hzcaSyncNative();
         this.hzcaDraw();
      }

      // Purpose: confirm through the native popup functions. Does not dispatch assign events itself.
      private function hzcaClickConfirm(e:MouseEvent) : void
      {
         if(this.PopupUnassign_mc != null && this.PopupUnassign_mc.visible)
         {
            if(this.PopupUnassign_mc.ConfirmFunc != null) { this.PopupUnassign_mc.ConfirmFunc(); }
            return;
         }
         this.hzcaSyncNative();
         if(this.hzcaAssignBlocked()) { return; }
         if(this.PopupAssign_mc != null && this.PopupAssign_mc.ConfirmFunc != null)
         {
            this.PopupAssign_mc.ConfirmFunc();
         }
      }

      private function hzcaClickCancel(e:MouseEvent) : void
      {
         if(this.PopupUnassign_mc != null && this.PopupUnassign_mc.visible && this.PopupUnassign_mc.CancelFunc != null)
         {
            this.PopupUnassign_mc.CancelFunc();
            return;
         }
         if(this.PopupAssign_mc != null && this.PopupAssign_mc.CancelFunc != null)
         {
            this.PopupAssign_mc.CancelFunc();
         }
      }

      private function hzcaProcess(ev:String, down:Boolean) : Boolean
      {
         if(!this.hzcaOn || !down) { return false; }
         if(ev == "Cancel") { this.hzcaClickCancel(null); return true; }
         if(ev == "Accept") { this.hzcaClickConfirm(null); return true; }
         if(ev == "Up" || ev == "Forward")
         {
            if(this.hzcaSel > 0) { this.hzcaSel--; this.hzcaSyncNative(); this.hzcaDraw(); }
            return true;
         }
         if(ev == "Down" || ev == "Back")
         {
            if(this.hzcaRows != null && this.hzcaSel + 1 < this.hzcaRows.length) { this.hzcaSel++; this.hzcaSyncNative(); this.hzcaDraw(); }
            return true;
         }
         return true;
      }
      // =================== end Horizon UI Crew Assign ===================
