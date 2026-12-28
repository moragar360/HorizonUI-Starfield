      // ===================== Horizon UI Crew Assign (0.45.0 Unified Polish Step 2) =====================
      // Spliced into vanilla ShipCrewAssignMenu (shipcrewassignmenu.swf / _lrg, game 1.16.244).
      // Native AssignmentCategoryA, capacity checks, ConfirmFunc, and
      // ShipCrewAssignMenu_Assign / ShipCrewAssignMenu_Unassign stay on the host.
      // This block hides the vanilla popup chrome and draws a compact Horizon card.
      private static const HZCA_LRG:Boolean = __HZCA_LRG__;
      private var hzcaOn:Boolean = false;
      private var hzcaRoot:Sprite = null;
      private var hzcaL10n:Object = null;
      private var hzcaAccent:uint = 0xC5CDDA;
      private var hzcaCard:uint = 0x0B1218;
      private var hzcaCardA:Number = 0.94;
      private var hzcaFont:String = "$MAIN_Font";
      private var hzcaFontPushed:String = "";
      private var hzcaTextCol:uint = 0xE8F2F5;
      private var hzcaMute:uint = 0x8AA0A8;
      private var hzcaBorder:uint = 0x2A3A44;
      private var hzcaSelBg:uint = 0xC5CDDA;
      private var hzcaPanel:uint = 0x0B1218;
      private var hzcaRows:Array = null;
      private var hzcaCats:Array = null;
      private var hzcaSel:int = 0;
      private var hzcaConfirmLock:Boolean = false;
      private var hzcaCancelLock:Boolean = false;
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

      // Purpose: public DLL entry. Same nine-field Horizon style payload as the roster.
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
         if(p.length > 4 && String(p[4]).length > 0) { this.hzcaTextCol = uint(parseInt(String(p[4]), 16)); }
         if(p.length > 5 && String(p[5]).length > 0) { this.hzcaMute = uint(parseInt(String(p[5]), 16)); }
         if(p.length > 6 && String(p[6]).length > 0) { this.hzcaBorder = uint(parseInt(String(p[6]), 16)); }
         if(p.length > 7 && String(p[7]).length > 0) { this.hzcaSelBg = uint(parseInt(String(p[7]), 16)); }
         if(p.length > 8 && String(p[8]).length > 0) { this.hzcaPanel = uint(parseInt(String(p[8]), 16)); }
         else { this.hzcaPanel = this.hzcaCard; this.hzcaSelBg = this.hzcaAccent; this.hzcaBorder = this.hzcaAccent; }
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
         addEventListener(Event.ADDED_TO_STAGE, this.hzcaOnAdded);
         this.hzcaBindStage();
         this.hzcaDraw();
      }

      private function hzcaOnAdded(e:Event) : void
      {
         this.hzcaBindStage();
         if(this.hzcaOn) { this.hzcaDraw(); }
      }

      // Purpose: stage mouse-up still reaches the menu when a child misses the hit.
      // Confirm uses the same validated path as Enter.
      private function hzcaBindStage() : void
      {
         if(stage == null) { return; }
         stage.addEventListener(MouseEvent.MOUSE_UP, this.hzcaOnStageUp);
      }

      private function hzcaOnStageUp(e:MouseEvent) : void
      {
         if(!this.hzcaOn || this.hzcaRoot == null) { return; }
         var btn:* = this.hzcaFind(this.hzcaRoot, "hzcaConfirmBtn");
         if(btn != null && btn.hitTestPoint(e.stageX, e.stageY, false)) { this.hzcaClickConfirm(e); return; }
         var cancel:* = this.hzcaFind(this.hzcaRoot, "hzcaCancelBtn");
         if(cancel != null && cancel.hitTestPoint(e.stageX, e.stageY, false)) { this.hzcaClickCancel(e); return; }
         var i:int = 0;
         while(i < 7)
         {
            var row:* = this.hzcaFind(this.hzcaRoot, "dest" + i);
            if(row != null && row.hitTestPoint(e.stageX, e.stageY, false))
            {
               this.hzcaSel = i;
               this.hzcaSyncNative();
               this.hzcaDraw();
               return;
            }
            i++;
         }
      }

      private function hzcaFind(node:*, name:String) : *
      {
         if(node == null) { return null; }
         if(String(node.name) == name) { return node; }
         var i:int = 0;
         while(node.numChildren != null && i < node.numChildren)
         {
            var hit:* = this.hzcaFind(node.getChildAt(i), name);
            if(hit != null) { return hit; }
            i++;
         }
         return null;
      }

      private function hzcaOnGone(e:Event) : void { this.hzcaDrop(); }

      private function hzcaDrop() : void
      {
         removeEventListener(Event.REMOVED_FROM_STAGE, this.hzcaOnGone);
         removeEventListener(Event.ADDED_TO_STAGE, this.hzcaOnAdded);
         if(stage != null) { stage.removeEventListener(MouseEvent.MOUSE_UP, this.hzcaOnStageUp); }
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
         // Show() leaves the native popup visible. Keep the Horizon card above it so
         // Confirm receives the mouse. Enter already reached the Horizon path.
         if(this.hzcaRoot != null && this.hzcaRoot.parent == this)
         {
            this.setChildIndex(this.hzcaRoot, this.numChildren - 1);
         }
         var i:int = 0;
         while(i < this.numChildren)
         {
            var ch:* = this.getChildAt(i);
            if(ch != null && ch != this.hzcaRoot && ch != this.PopupAssign_mc && ch != this.PopupUnassign_mc)
            {
               ch.visible = false;
               ch.mouseEnabled = false;
               ch.mouseChildren = false;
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

      // Purpose: collect destinations from the live AssignmentCategoryA payload.
      // Unavailable rows stay visible. Confirm still uses the native available-slot filter.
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
                  if(d != null) { this.hzcaRows.push(d); }
                  r++;
               }
            }
            c++;
         }
         if(this.hzcaSel >= this.hzcaRows.length) { this.hzcaSel = 0; }
         this.hzcaSyncNative();
      }

      // Purpose: keep the native selected entry in step by assignment handle.
      // Object identity can fail after the list rebuilds, which left Confirm on a stale entry.
      private function hzcaSyncNative() : Boolean
      {
         if(this.PopupAssign_mc == null || this.PopupAssign_mc.AssignmentList_mc == null) { return false; }
         if(this.hzcaRows == null || this.hzcaSel < 0 || this.hzcaSel >= this.hzcaRows.length) { return false; }
         var want:Object = this.hzcaRows[this.hzcaSel];
         if(want == null || want.uHandle == null) { return false; }
         var list:* = this.PopupAssign_mc.AssignmentList_mc;
         var n:int = int(list.entryCount);
         var i:int = 0;
         while(i < n)
         {
            list.selectedIndex = i;
            var cur:Object = list.selectedEntry;
            if(cur != null && uint(cur.uHandle) == uint(want.uHandle))
            {
               return this.PopupAssign_mc.SelectedEntry != null && uint(this.PopupAssign_mc.SelectedEntry.uHandle) == uint(want.uHandle);
            }
            i++;
         }
         return false;
      }

      private function hzcaAlready(d:Object) : Boolean
      {
         if(d == null || this.SelectedCrew == null) { return false; }
         if(this.SelectedCrew.uAssignmentHandle !== undefined && d.uHandle !== undefined)
         {
            return uint(this.SelectedCrew.uAssignmentHandle) == uint(d.uHandle);
         }
         return String(this.SelectedCrew.sAssignment) == String(d.sName) && String(d.sName).length > 0;
      }

      private function hzcaState(d:Object) : String
      {
         if(d == null) { return this.hzcaT("unavailable", "UNAVAILABLE"); }
         if(this.hzcaAlready(d)) { return this.hzcaT("alreadyAssigned", "ALREADY ASSIGNED"); }
         if(d.uAvailableCrewSlots === undefined || Number(d.uAvailableCrewSlots) <= 0) { return this.hzcaT("unavailable", "UNAVAILABLE"); }
         return this.hzcaT("available", "AVAILABLE");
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

      // Purpose: closed rounded ring. A stroked drawRoundRect loses its right edge in Scaleform.
      private function hzcaRing(g:*, x:Number, y:Number, w:Number, h:Number, r:Number, col:uint, a:Number) : void
      {
         if(g == null || a <= 0 || w <= 2 || h <= 2) { return; }
         var t:Number = 1;
         r = Math.max(t, Math.min(r, Math.min(w, h) / 2));
         g.lineStyle();
         g.beginFill(col, a); g.drawRect(x + r, y, w - 2 * r, t); g.endFill();
         g.beginFill(col, a); g.drawRect(x + r, y + h - t, w - 2 * r, t); g.endFill();
         g.beginFill(col, a); g.drawRect(x, y + r, t, h - 2 * r); g.endFill();
         g.beginFill(col, a); g.drawRect(x + w - t, y + r, t, h - 2 * r); g.endFill();
         this.hzcaQuarter(g, x + r, y + r, r, t, 180, col, a);
         this.hzcaQuarter(g, x + w - r, y + r, r, t, 270, col, a);
         this.hzcaQuarter(g, x + w - r, y + h - r, r, t, 0, col, a);
         this.hzcaQuarter(g, x + r, y + h - r, r, t, 90, col, a);
      }

      private function hzcaQuarter(g:*, cx:Number, cy:Number, r:Number, t:Number, a0:Number, col:uint, a:Number) : void
      {
         var n:int = 8;
         var ri:Number = Math.max(0, r - t);
         var i:int = 0;
         var ang:Number = 0;
         g.beginFill(col, a);
         while(i <= n)
         {
            ang = (a0 + 90 * i / n) * Math.PI / 180;
            if(i == 0) { g.moveTo(cx + Math.cos(ang) * r, cy + Math.sin(ang) * r); }
            else { g.lineTo(cx + Math.cos(ang) * r, cy + Math.sin(ang) * r); }
            i++;
         }
         i = n;
         while(i >= 0)
         {
            ang = (a0 + 90 * i / n) * Math.PI / 180;
            g.lineTo(cx + Math.cos(ang) * ri, cy + Math.sin(ang) * ri);
            i--;
         }
         g.endFill();
      }

      private function hzcaEdge() : uint
      {
         if(this.hzcaBorder != this.hzcaAccent) { return this.hzcaBorder; }
         return 0x2A3A44;
      }

      private function hzcaIcon(p:Sprite, kind:String, x:Number, y:Number, size:Number, col:uint) : void
      {
         var s:Sprite = new Sprite();
         s.mouseEnabled = false;
         var inset:Number = Math.max(2, size * 0.12);
         s.x = x + inset;
         s.y = y + inset;
         var g:* = s.graphics;
         var m:Number = size - inset * 2;
         if(m < 8) { m = 8; }
         g.lineStyle(Math.max(1.2, m / 14), col, 1);
         if(kind == "ship")
         {
            var u:Number = m / 14;
            var cx:Number = m * 0.50;
            var cy:Number = m * 0.52;
            var sx:Array = [0,1.4,1.9,6.7,6.7,2.1,2.3,0.8,0,-0.8,-2.3,-2.1,-6.7,-6.7,-1.9,-1.4];
            var sy:Array = [-6.8,-4.4,-1.2,2.6,4.5,3.5,6.4,6.4,5.3,6.4,6.4,3.5,4.5,2.6,-1.2,-4.4];
            g.moveTo(cx + Number(sx[0]) * u, cy + Number(sy[0]) * u);
            var si:int = 1;
            while(si < sx.length) { g.lineTo(cx + Number(sx[si]) * u, cy + Number(sy[si]) * u); si++; }
            g.lineTo(cx + Number(sx[0]) * u, cy + Number(sy[0]) * u);
            g.moveTo(cx, cy - 4.2 * u);
            g.lineTo(cx + 0.9 * u, cy - 3.3 * u);
            g.lineTo(cx + 0.9 * u, cy - 2.0 * u);
            g.lineTo(cx, cy - 1.3 * u);
            g.lineTo(cx - 0.9 * u, cy - 2.0 * u);
            g.lineTo(cx - 0.9 * u, cy - 3.3 * u);
            g.lineTo(cx, cy - 4.2 * u);
         }
         else if(kind == "outpost")
         {
            g.drawRect(m * 0.22, m * 0.42, m * 0.56, m * 0.36);
            g.moveTo(m * 0.18, m * 0.42);
            g.lineTo(m * 0.50, m * 0.18);
            g.lineTo(m * 0.82, m * 0.42);
         }
         else
         {
            g.drawCircle(m * 0.50, m * 0.50, m * 0.28);
         }
         p.addChild(s);
      }

      private function hzcaDestKind(d:Object) : String
      {
         if(d != null && d.uAssignmentType !== undefined)
         {
            if(int(d.uAssignmentType) == 1) { return "outpost"; }
            if(int(d.uAssignmentType) == 0) { return "ship"; }
         }
         return "ship";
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
         this.hzcaConfirmLock = false;
         this.hzcaCancelLock = false;
         if(!assignOn && !unassignOn) { return; }
         this.hzcaRoot.graphics.beginFill(0x000000, 0.45);
         this.hzcaRoot.graphics.drawRect(0, 0, this.hzcaSW, this.hzcaSH);
         this.hzcaRoot.graphics.endFill();
         var crew:Object = this.SelectedCrew;
         var crewName:String = crew != null && crew.sName != null ? String(crew.sName) : "";
         var cardW:Number = 560;
         var rowsN:int = 1;
         if(assignOn)
         {
            this.hzcaTakeRows();
            rowsN = this.hzcaRows != null && this.hzcaRows.length > 0 ? this.hzcaRows.length : 1;
            if(rowsN > 7) { rowsN = 7; }
         }
         var cardH:Number = assignOn ? (148 + rowsN * 52 + 78) : 220;
         var cardX:Number = (this.hzcaSW - cardW) / 2;
         var cardY:Number = (this.hzcaSH - cardH) / 2;
         var card:Sprite = new Sprite();
         var sh:int = 0;
         while(sh < 5)
         {
            card.graphics.beginFill(0x000000, 0.07);
            card.graphics.drawRoundRect(-sh * 0.8, 2 + sh * 1.6, cardW + sh * 1.6, cardH + sh * 0.6, 28 + sh, 28 + sh);
            card.graphics.endFill();
            sh++;
         }
         card.graphics.beginFill(this.hzcaCard, this.hzcaCardA);
         card.graphics.drawRoundRect(0, 0, cardW, cardH, 28, 28);
         card.graphics.endFill();
         this.hzcaRing(card.graphics, 0, 0, cardW, cardH, 14, this.hzcaEdge(), 0.7);
         this.hzcaRing(card.graphics, 2, 2, cardW - 4, cardH - 4, 12, 0xFFFFFF, 0.06);
         card.graphics.beginFill(this.hzcaAccent, 1);
         card.graphics.drawRect(16, 20, 3, 14);
         card.graphics.endFill();
         card.x = cardX;
         card.y = cardY;
         this.hzcaRoot.addChild(card);
         var confirmOn:Boolean = true;
         var reason:String = "";
         if(unassignOn)
         {
            this.hzcaText(card, this.hzcaT("unassign", "UNASSIGN"), 28, 18, 400, 20, this.hzcaAccent, true);
            var where:String = crew != null && crew.sAssignment != null ? String(crew.sAssignment) : "";
            this.hzcaText(card, crewName + "  ·  " + where, 24, 56, cardW - 48, 16, this.hzcaTextCol, false);
            this.hzcaText(card, this.hzcaT("unassignAsk", "Remove this crew member from the current assignment?"), 24, 92, cardW - 48, 14, this.hzcaMute, false);
         }
         else
         {
            this.hzcaText(card, this.hzcaT("assign", "ASSIGN"), 28, 16, 400, 20, this.hzcaAccent, true);
            this.hzcaText(card, crewName, 24, 46, cardW - 48, 14, this.hzcaMute, false);
            var y:Number = 76;
            var i:int = 0;
            if(this.hzcaRows == null || this.hzcaRows.length == 0)
            {
               this.hzcaText(card, this.hzcaT("noAssign", "No assignment has a free slot."), 24, y, cardW - 48, 14, this.hzcaMute, false);
               confirmOn = false;
            }
            while(this.hzcaRows != null && i < this.hzcaRows.length && i < 7)
            {
               var d:Object = this.hzcaRows[i];
               var sel:Boolean = i == this.hzcaSel;
               var row:Sprite = new Sprite();
               row.graphics.beginFill(sel ? 0x142D33 : this.hzcaPanel, sel ? 0.96 : 0.95);
               row.graphics.drawRoundRect(0, 0, cardW - 48, 46, 6, 6);
               row.graphics.endFill();
               this.hzcaRing(row.graphics, 0, 0, cardW - 48, 46, 3, sel ? this.hzcaAccent : this.hzcaEdge(), 0.9);
               row.x = 24;
               row.y = y;
               row.name = "dest" + i;
               row.buttonMode = true;
               row.mouseEnabled = true;
               row.mouseChildren = false;
               row.tabEnabled = false;
               row.addEventListener(MouseEvent.CLICK, this.hzcaClickRow);
               card.addChild(row);
               var well:Sprite = new Sprite();
               well.mouseEnabled = false;
               well.mouseChildren = false;
               well.graphics.beginFill(this.hzcaPanel, 0.95);
               well.graphics.drawRoundRect(0, 0, 28, 28, 6, 6);
               well.graphics.endFill();
               this.hzcaRing(well.graphics, 0, 0, 28, 28, 3, this.hzcaEdge(), 0.85);
               well.x = 8;
               well.y = 9;
               row.addChild(well);
               this.hzcaIcon(well, this.hzcaDestKind(d), 3, 3, 22, this.hzcaTextCol);
               var slots:String = "";
               if(d != null && d.uOccupiedCrewSlots !== undefined && d.uTotalCrewSlots !== undefined)
               {
                  slots = String(d.uOccupiedCrewSlots) + "/" + String(d.uTotalCrewSlots);
               }
               if(d != null && d.uAvailableCrewSlots !== undefined)
               {
                  slots += "  " + this.hzcaT("free", "FREE") + " " + String(d.uAvailableCrewSlots);
               }
               var loc:String = "";
               if(d != null && d.sLocationName != null) { loc = String(d.sLocationName); }
               else if(d != null && d.sFallbackLocationName != null) { loc = String(d.sFallbackLocationName); }
               var state:String = sel ? this.hzcaT("selected", "SELECTED") : this.hzcaState(d);
               this.hzcaText(row, String(d != null && d.sName != null ? d.sName : ""), 44, 4, 280, 14, this.hzcaTextCol, true);
               this.hzcaText(row, (loc.length > 0 ? loc + "   " : "") + state, 44, 24, 280, 11, this.hzcaMute, false);
               this.hzcaText(row, slots, cardW - 168, 4, 112, 12, this.hzcaTextCol, false);
               if(d != null && d.uOccupiedCrewSlots !== undefined && d.uTotalCrewSlots !== undefined && Number(d.uTotalCrewSlots) > 0)
               {
                  var fillW:Number = 80 * Number(d.uOccupiedCrewSlots) / Number(d.uTotalCrewSlots);
                  if(fillW < 0) { fillW = 0; }
                  if(fillW > 80) { fillW = 80; }
                  this.hzcaRing(row.graphics, cardW - 150, 26, 80, 8, 4, this.hzcaEdge(), 0.8);
                  row.graphics.beginFill(this.hzcaTextCol, 0.45);
                  row.graphics.drawRoundRect(cardW - 150, 26, fillW, 8, 6, 6);
                  row.graphics.endFill();
               }
               var hi:int = 0;
               while(hi < row.numChildren)
               {
                  row.getChildAt(hi).mouseEnabled = false;
                  hi++;
               }
               row.mouseChildren = false;
               y += 52;
               i++;
            }
            var blocked:Boolean = this.hzcaAssignBlocked();
            if(blocked)
            {
               confirmOn = false;
               reason = this.hzcaBlockReason();
            }
            if(reason.length > 0)
            {
               this.hzcaText(card, reason, 24, cardH - 78, cardW - 48, 12, 0xE0A0A0, false);
            }
         }
         var ok:Sprite = new Sprite();
         ok.name = "hzcaConfirmBtn";
         ok.graphics.beginFill(this.hzcaAccent, confirmOn ? 0.25 : 0.08);
         ok.graphics.drawRoundRect(0, 0, 140, 32, 6, 6);
         ok.graphics.endFill();
         this.hzcaRing(ok.graphics, 0, 0, 140, 32, 3, this.hzcaAccent, confirmOn ? 1 : 0.4);
         ok.x = cardW - 312;
         ok.y = cardH - 48;
         ok.buttonMode = true;
         ok.mouseChildren = false;
         // Stay hittable when blocked. The click uses the same validated path as Enter,
         // which returns without assigning when the destination is not allowed.
         ok.mouseEnabled = true;
         ok.tabEnabled = false;
         ok.addEventListener(MouseEvent.CLICK, this.hzcaClickConfirm);
         ok.addEventListener(MouseEvent.MOUSE_UP, this.hzcaClickConfirm);
         card.addChild(ok);
         this.hzcaText(ok, this.hzcaT("confirm", "CONFIRM"), 12, 6, 80, 13, this.hzcaTextCol, true);
         ok.mouseChildren = false;
         this.hzcaRing(ok.graphics, 107, 6, 24, 20, 5, this.hzcaTextCol, 0.85);
         this.hzcaText(ok, "E", 112, 6, 16, 11, this.hzcaTextCol, true);
         ok.mouseChildren = false;
         var oi:int = 0;
         while(oi < ok.numChildren) { ok.getChildAt(oi).mouseEnabled = false; oi++; }
         var cancel:Sprite = new Sprite();
         cancel.name = "hzcaCancelBtn";
         cancel.graphics.beginFill(this.hzcaCard, 0.9);
         cancel.graphics.drawRoundRect(0, 0, 140, 32, 6, 6);
         cancel.graphics.endFill();
         this.hzcaRing(cancel.graphics, 0, 0, 140, 32, 3, this.hzcaEdge(), 0.9);
         cancel.x = cardW - 160;
         cancel.y = cardH - 48;
         cancel.buttonMode = true;
         cancel.mouseChildren = false;
         cancel.addEventListener(MouseEvent.CLICK, this.hzcaClickCancel);
         cancel.addEventListener(MouseEvent.MOUSE_UP, this.hzcaClickCancel);
         card.addChild(cancel);
         this.hzcaText(cancel, this.hzcaT("cancel", "CANCEL"), 12, 6, 72, 13, this.hzcaTextCol, true);
         cancel.mouseChildren = false;
         this.hzcaRing(cancel.graphics, 96, 6, 34, 20, 5, this.hzcaMute, 0.85);
         this.hzcaText(cancel, "ESC", 100, 6, 28, 11, this.hzcaMute, true);
         cancel.mouseChildren = false;
         var ci:int = 0;
         while(ci < cancel.numChildren) { cancel.getChildAt(ci).mouseEnabled = false; ci++; }
         this.hzcaText(card, this.hzcaT("confirmHint", "A / ENTER  CONFIRM") + "    " + this.hzcaT("cancelHint", "B / ESC  CANCEL"), 24, cardH - 78, 280, 11, this.hzcaMute, false);
      }

      // Purpose: same capacity rule as ShipCrewAssignMenu.onAssignConfirm.
      private function hzcaAssignBlocked() : Boolean
      {
         if(this.SelectedCrew == null || this.hzcaRows == null || this.hzcaSel < 0 || this.hzcaSel >= this.hzcaRows.length) { return true; }
         var d:Object = this.hzcaRows[this.hzcaSel];
         if(d == null) { return true; }
         if(this.hzcaAlready(d)) { return true; }
         if(d.uAvailableCrewSlots === undefined || Number(d.uAvailableCrewSlots) <= 0) { return true; }
         if(this.SelectedCrew.uSlotCost === undefined) { return false; }
         return Number(d.uOccupiedCrewSlots) + Number(this.SelectedCrew.uSlotCost) > Number(d.uAvailableCrewSlots);
      }

      private function hzcaBlockReason() : String
      {
         if(this.hzcaRows == null || this.hzcaSel < 0 || this.hzcaSel >= this.hzcaRows.length) { return this.hzcaT("noAssign", "No assignment has a free slot."); }
         var d:Object = this.hzcaRows[this.hzcaSel];
         if(this.hzcaAlready(d)) { return this.hzcaT("alreadyAssigned", "ALREADY ASSIGNED"); }
         if(d != null && d.uTotalCrewSlots !== undefined && d.uAvailableCrewSlots !== undefined && Number(d.uOccupiedCrewSlots) >= Number(d.uAvailableCrewSlots) && Number(d.uTotalCrewSlots) > Number(d.uAvailableCrewSlots))
         {
            return this.hzcaT("commandBlock", "Raise command skill to use this slot.");
         }
         if(d == null || d.uAvailableCrewSlots === undefined || Number(d.uAvailableCrewSlots) <= 0) { return this.hzcaT("unavailable", "UNAVAILABLE"); }
         return this.hzcaT("capBlock", "Not enough free slots for this crew member.");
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
         // CLICK and MOUSE_UP can both arrive for one press. Confirm once.
         if(this.hzcaConfirmLock) { return; }
         this.hzcaConfirmLock = true;
         if(this.PopupUnassign_mc != null && this.PopupUnassign_mc.visible)
         {
            if(this.PopupUnassign_mc.ConfirmFunc != null) { this.PopupUnassign_mc.ConfirmFunc(); }
            return;
         }
         if(this.hzcaAssignBlocked()) { this.hzcaConfirmLock = false; return; }
         if(!this.hzcaSyncNative()) { this.hzcaConfirmLock = false; return; }
         if(this.PopupAssign_mc == null || this.PopupAssign_mc.ConfirmFunc == null) { this.hzcaConfirmLock = false; return; }
         if(this.PopupAssign_mc.SelectedEntry == null) { this.hzcaConfirmLock = false; return; }
         this.PopupAssign_mc.ConfirmFunc();
      }

      private function hzcaClickCancel(e:MouseEvent) : void
      {
         // CLICK, button MOUSE_UP, and stage MOUSE_UP can all arrive for one press.
         if(this.hzcaCancelLock) { return; }
         this.hzcaCancelLock = true;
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
