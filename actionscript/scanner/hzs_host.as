      // ===================== Horizon UI Scanner (monoclemenu) =====================
      // Thin vanilla host. Horizon draws scanner cards on the persistent HUD movie.
      // POI world markers stay on this movie, as in 0.43.4. HUDMenu AdvanceFrame can
      // stop while MonocleMenu is open, and a HUD Invoke is refused unless HUDMenu is
      // the movie currently advancing, so a C++ relay cannot move those markers then.
      // This movie hides the game's scanner clips and answers a small bridge pack:
      // pick fields the HUD movie does not own, button-bar state, the close flag,
      // the applied pick, the ScanMapMarkerHolder transform, and the four Monocle
      // providers HUDMenu does not receive. Compass, environment, location, and
      // frequent env stay live on the HUD. Heading never enters this pack. Marker
      // screen percents and scan distance do not bump the content revision. The
      // existing frame tick reads the live MonocleMenuFreqData payload and moves the
      // existing POI marker sprites. Marker layers are named so the unnamed-clip hide
      // cannot set their alpha to 0. A still camera writes no sprite fields. Marker
      // Distance text probes the face on this movie, matching 0.43.4, and falls back to the
      // vanilla scanner font when the HUD face is not embedded here. A meter change updates
      // the existing distance field only. No panels and no settings file read.
      // Author: Moragar. Last modified: 2026-12-27.
      private static const HZS_VERSION:String = "0.44.4.0";
      private static const HZS_LRG:Boolean = __HZS_LRG__;
      private static const HZS_HIDE:Array = ["RightInfoDisplay_mc","PlanetInfo_mc","range_mc","MaxScannerRange_mc","ButtonBar_mc","NearbyPOIDisplay_mc","TraitIcon_mc","ResourceArc_mc","ScanMapMarkerHolder_mc","OuterCircle_mc"];
      private static const HZS_BTNS:Array = ["AButton_mc","XButton_mc","SurfaceMapButton_mc","PhotoModeButton_mc","ZoomButton_mc","BackButton_mc"];
      private var hzsHostOn:Boolean = false;
      private var hzsHostRevN:int = 0;
      private var hzsHostCacheRev:int = -1;
      private var hzsHostCache:String = null;
      private var hzsHostPA:Object = null;
      private var hzsHostMD:Object = null;
      private var hzsHostFD:Object = null;
      private var hzsHostPD:Object = null;
      private var hzsHostRD:Object = null;
      private var hzsHostMdSig:String = "";
      private var hzsHostFdSig:String = "";
      private var hzsHostPdSig:String = "";
      private var hzsHostRdSig:String = "";
      private var hzsHostFlash:int = 0;
      private var hzsHostGame:String = null;
      private var hzsHostSig:String = "";
      private var hzsHostHoldA:Number = 1;
      private var hzsHostHoldB:Number = 0;
      private var hzsHostHoldC:Number = 0;
      private var hzsHostHoldD:Number = 1;
      private var hzsHostHoldX:Number = 0;
      private var hzsHostHoldY:Number = 0;
      private var hzsHostHoldOk:Boolean = false;
      private var hzsHostMkI:Sprite = null;
      private var hzsHostMkT:Sprite = null;
      private var hzsHostMkK:Array = [];
      private var hzsHostMkD:Array = [];
      private var hzsHostMkX:Array = [];
      private var hzsHostMkY:Array = [];
      private var hzsHostMkV:Array = [];
      private var hzsHostMarksOn:Boolean = true;
      private var hzsHostAcc:uint = 0x3FD0E0;
      private var hzsHostFace:String = null;
      private var hzsHostUnitM:String = "m";
      private var hzsHostUnitKm:String = "km";
      private var hzsHostUnits:int = 0;
      private var hzsHostMkShown:int = 0;
      private var hzsHostTickN:int = 0;
      private var hzsHostMoveN:int = 0;
      private var hzsHostRebuildN:int = 0;
      private var hzsHostXMin:int = -1;
      private var hzsHostXMax:int = -1;
      private var hzsHostDistN:int = -1;
      private var hzsHostDistRevN:int = 0;
      private var hzsHostPt:Point = null;
      private var hzsHostFontOkMap:Object = {};

      // Purpose: start the thin host when the scanner movie is created.
      // Inputs: none. Outputs: hidden vanilla clips, and a bridge revision for the HUD.
      // Dependencies: the game's MonocleMenu clips and BSUIDataManager. Author: Moragar. Last modified: 2026-12-24.
      private function hzsInit() : void
      {
         this.hzsHostOn = true;
         this.hzsHostSub("MonocleMenuData",this.hzsHostOnMD);
         this.hzsHostSub("MonocleMenuFreqData",this.hzsHostOnFD);
         this.hzsHostSub("MonoclePickRefData",this.hzsHostOnPD);
         this.hzsHostSub("MonocleKnownResourcesData",this.hzsHostOnRD);
         this.hzsHostSub("MonocleEventsData",this.hzsHostOnEv);
         addEventListener(Event.ENTER_FRAME,this.hzsHostTick);
         this.hzsHostBump();
      }
      private function hzsHostSub(n:String, f:Function) : void
      {
         try { BSUIDataManager.Subscribe(n,f); } catch(e:Error) { }
      }
      // Purpose: the open-complete frame. Settings already live on the HUD, so this frame does not read files.
      // Inputs: none. Outputs: one host revision bump. Author: Moragar. Last modified: 2026-12-23.
      private function hzsOnOpened() : void
      {
         this.hzsHostBump();
      }
      // Purpose: localization stamp kept so an older DLL Invoke still finds the function. Drawing reads the HUD table.
      // Inputs: the localization payload. Outputs: none. Author: Moragar. Last modified: 2026-12-20.
      public function hzsSetL10n(s:String) : void
      {
         if(s == null) { return; }
      }
      private function hzsHostBump() : void
      {
         this.hzsHostRevN++;
         this.hzsHostCache = null;
      }
      // Purpose: bump the RANGE revision when the whole-meter scan distance changed.
      // Marker screen percents stay on this movie and never enter a C++ motion relay.
      // Inputs: hzsHostFD. Outputs: one distance revision bump when the meter value changed.
      // Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostDistSample() : void
      {
         var d:Object = this.hzsHostFD;
         var n:int = d != null && d.iScanDistance != undefined ? int(d.iScanDistance) : -1;
         if(n != this.hzsHostDistN) { this.hzsHostDistN = n; this.hzsHostDistRevN++; }
      }
      // Purpose: read the live MonocleMenuFreqData payload. Watch() reuses that same object,
      // and FromClientDataEvent.data returns it. 0.43.4 stored e.data and drew from it every frame.
      // Inputs: the MonocleMenuFreqData provider. Outputs: hzsHostFD points at the live payload.
      // Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostFdLive() : void
      {
         try
         {
            var prov:* = BSUIDataManager.GetDataFromClient("MonocleMenuFreqData");
            if(prov != null && prov.data != null) { this.hzsHostFD = prov.data; }
         }
         catch(eFd:Error) { }
      }
      // Purpose: one close-log snapshot. Counters stay in memory during the scan.
      // Inputs: host ticks, marker moves, marker rebuilds, first-marker X range, and marker-layer visibility.
      // Outputs: "ticks,moves,rebuilds,xMin,xMax,rootVis,rootAlpha". Author: Moragar. Last modified: 2026-12-27.
      public function hzsHostDiag() : String
      {
         // Close hides the layers. Report whether markers were shown during the scan.
         var vis:int = this.hzsHostMkShown;
         var alp:int = this.hzsHostMkI != null ? int(this.hzsHostMkI.alpha * 100) : -1;
         if(vis == 1 && alp < 0) { alp = 100; }
         return String(this.hzsHostTickN) + "," + String(this.hzsHostMoveN) + "," + String(this.hzsHostRebuildN) + "," + String(this.hzsHostXMin) + "," + String(this.hzsHostXMax) + "," + String(vis) + "," + String(alp);
      }
      // Purpose: POI MARKERS and WORLD TAGS live on the HUD. The DLL copies that flag here
      // on the scanner movie's own AdvanceFrame. Default on matches HorizonUI.default.ini.
      // Inputs: true when both settings are on. Outputs: host marker drawing enabled or hidden.
      // Author: Moragar. Last modified: 2026-12-27.
      public function hzsHostSetMarks(on:Boolean) : void
      {
         this.hzsHostMarksOn = on === true;
      }
      // Purpose: take the HUD accent, HUD scanner face, and distance units.
      // The scanner movie does not read settings. It probes the face on this movie
      // before drawing distance text. The DLL copies this once from HUD AdvanceFrame,
      // then only again when the style string changes.
      // Inputs: "accent\tface\tm\tkm\tunits". Outputs: marker style for the next icon paint.
      // Author: Moragar. Last modified: 2026-12-27.
      public function hzsHostSetStyle(s:String) : void
      {
         if(s == null || s.length == 0) { return; }
         var p:Array = String(s).split("\t");
         if(p.length < 5) { return; }
         var acc:uint = uint(p[0]);
         var face:String = String(p[1]);
         var um:String = String(p[2]);
         var uk:String = String(p[3]);
         var units:int = int(p[4]);
         if(acc == this.hzsHostAcc && face == this.hzsHostFace && um == this.hzsHostUnitM && uk == this.hzsHostUnitKm && units == this.hzsHostUnits) { return; }
         this.hzsHostAcc = acc;
         this.hzsHostFace = face.length > 0 ? face : null;
         this.hzsHostUnitM = um.length > 0 ? um : "m";
         this.hzsHostUnitKm = uk.length > 0 ? uk : "km";
         this.hzsHostUnits = units;
         this.hzsHostMkK = [];
         this.hzsHostFontOkMap = {};
      }
      // Purpose: keep the latest Monocle payload and bump only when card content changed.
      // Heading, marker screen percents, and scan distance never bump on their own.
      // Inputs: the provider event. Outputs: stored payload, and one revision bump on a content change.
      // Author: Moragar. Last modified: 2026-12-24.
      private function hzsHostOnMD(e:FromClientDataEvent) : void
      {
         try
         {
            this.hzsHostMD = e.data;
            var sig:String = this.hzsHostMdSigOf(e.data);
            if(sig != this.hzsHostMdSig) { this.hzsHostMdSig = sig; this.hzsHostBump(); }
         }
         catch(x:Error) { }
      }
      private function hzsHostOnFD(e:FromClientDataEvent) : void
      {
         try
         {
            this.hzsHostFD = e.data;
            var sig:String = this.hzsHostFdSigOf(e.data);
            if(sig != this.hzsHostFdSig) { this.hzsHostFdSig = sig; this.hzsHostBump(); }
            // Camera turns change screen percents. Those stay on this movie.
            // Whole-meter scan distance bumps only the RANGE revision.
            this.hzsHostDistSample();
         }
         catch(x:Error) { }
      }
      private function hzsHostOnPD(e:FromClientDataEvent) : void
      {
         try
         {
            this.hzsHostPD = e.data;
            var sig:String = this.hzsHostPdSigOf(e.data);
            if(sig != this.hzsHostPdSig) { this.hzsHostPdSig = sig; this.hzsHostBump(); }
         }
         catch(x:Error) { }
      }
      private function hzsHostOnRD(e:FromClientDataEvent) : void
      {
         try
         {
            this.hzsHostRD = e.data;
            var sig:String = this.hzsHostSer(e.data);
            if(sig != this.hzsHostRdSig) { this.hzsHostRdSig = sig; this.hzsHostBump(); }
         }
         catch(x:Error) { }
      }
      private function hzsHostOnEv(e:FromClientDataEvent) : void
      {
         try
         {
            if(e.data != null && uint(e.data.uType) == this.EVENT_TYPE_SCAN_FULLY_COMPLETE) { this.hzsHostFlash = 1; this.hzsHostBump(); }
         }
         catch(x:Error) { }
      }
      // Purpose: cheap planet-card signature. Survey counts, traits, and social spells bump; clocks do not.
      // Inputs: MonocleMenuData. Outputs: a short signature. Author: Moragar. Last modified: 2026-12-24.
      private function hzsHostMdSigOf(d:Object) : String
      {
         if(d == null) { return ""; }
         var s:String = String(d.bShowPlanetInfo) + "|" + String(d.fSurveyPercentage) + "|" + String(d.uMaxScanDistance);
         s += "|" + String(d.uFaunaCurrent) + "/" + String(d.uFaunaMax) + "|" + String(d.uFloraCurrent) + "/" + String(d.uFloraMax);
         s += "|" + String(d.uResourcesCurrent) + "/" + String(d.uResourcesMax);
         s += "|" + String(d.bBiomeFloraComplete) + "|" + String(d.bBiomeFaunaComplete);
         s += "|" + String(d.uLocationTraitRefsScanned) + "/" + String(d.uLocationTraitRefsRequired);
         try { if(d.aPlanetTraits is Array) { s += "|t" + (d.aPlanetTraits as Array).join(","); } } catch(eT:Error) { }
         try
         {
            if(d.aSocialSpells is Array)
            {
               for each(var o:Object in d.aSocialSpells)
               {
                  if(o == null) { s += "|n"; continue; }
                  s += "|" + String(o.uSpellIndex) + "," + String(o.bVisible) + "," + String(o.uPercentSuccess) + "," + String(o.sName);
               }
            }
         }
         catch(eS:Error) { }
         return s;
      }
      // Purpose: marker-list signature without screen percents. A look or a one-meter pick-range change does not bump.
      // Inputs: MonocleMenuFreqData. Outputs: a short signature. Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostFdSigOf(d:Object) : String
      {
         if(d == null || !(d.aScannableMarkers is Array)) { return ""; }
         var s:String = "";
         for each(var o:Object in d.aScannableMarkers)
         {
            if(o == null) { s += "n;"; continue; }
            s += String(o.uiHandle) + "," + String(o.uRangeM) + "," + (o.bIsDiscovered === true ? "1" : "0") + "," + String(o.uCategory) + "," + String(o.uType) + "," + String(o.uLocationMarkerState) + ";";
         }
         return s;
      }
      // Purpose: live-pick identity for the world-tag stale check. Inputs: MonoclePickRefData. Outputs: a short signature.
      // Author: Moragar. Last modified: 2026-12-24.
      private function hzsHostPdSigOf(d:Object) : String
      {
         if(d == null) { return ""; }
         return String(d.uPickRefType) + "|" + String(d.uFormID) + "|" + String(d.uHandle);
      }
      // Purpose: compact freq snapshot for Signals, RANGE, and world markers. Percents and distance are copied, not signed.
      // Inputs: the latest MonocleMenuFreqData. Outputs: a plain object the HUD parser can read. Author: Moragar. Last modified: 2026-12-24.
      private function hzsHostFdPack() : Object
      {
         var d:Object = this.hzsHostFD;
         if(d == null) { return null; }
         var out:Object = {"iScanDistance":d.iScanDistance,"aScannableMarkers":[]};
         try
         {
            if(d.aScannableMarkers is Array)
            {
               var arr:Array = [];
               for each(var o:Object in d.aScannableMarkers)
               {
                  if(o == null) { arr.push(null); continue; }
                  arr.push({
                     "uiHandle":o.uiHandle,
                     "uRangeM":o.uRangeM,
                     "bIsDiscovered":o.bIsDiscovered,
                     "uCategory":o.uCategory,
                     "uType":o.uType,
                     "uLocationMarkerState":o.uLocationMarkerState,
                     "fScreenXPct":o.fScreenXPct,
                     "fScreenYPct":o.fScreenYPct
                  });
               }
               out.aScannableMarkers = arr;
            }
         }
         catch(e0:Error) { }
         return out;
      }
      // Purpose: compact live-pick snapshot. Inputs: MonoclePickRefData. Outputs: type, form, and handle.
      // Author: Moragar. Last modified: 2026-12-24.
      private function hzsHostPdPack() : Object
      {
         var d:Object = this.hzsHostPD;
         if(d == null) { return null; }
         return {"uPickRefType":d.uPickRefType,"uFormID":d.uFormID,"uHandle":d.uHandle};
      }
      // Purpose: freeze the pick the game applied, without unused legendary-mod rows.
      // Inputs: the applied pick object. Outputs: hzsHostPA. Author: Moragar. Last modified: 2026-12-23.
      private function hzsOnPickApplied(d:Object) : void
      {
         try
         {
            if(d == null) { return; }
            var c:Object = {};
            for(var k:String in d)
            {
               if(k == "aLegendaryMods") { continue; }
               var v:* = d[k];
               c[k] = v is Array ? (v as Array).slice() : v;
            }
            if(c.uPickRefType === undefined) { c = d; }
            else if((c.sName == null || String(c.sName).length == 0) && d.sName != null && String(d.sName).length > 0) { c.sName = String(d.sName); }
            this.hzsHostPA = c;
            this.hzsHostBump();
         }
         catch(e0:*) { }
      }
      // Purpose: hide vanilla clips, draw POI markers, and bump the bridge only when scanner-movie state changed.
      // Heading stays on the HUD. Marker screen percents stay on this movie. Whole-meter scan
      // distance is sampled here and bumps only the RANGE revision.
      // Inputs: the current frame. Outputs: one content bump when the mirror changes, and one
      // distance bump when the whole-meter scan distance changed.
      // Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostTick(e:Event) : void
      {
         this.hzsHostTickN++;
         try { this.hzsHideVanilla(); } catch(e0:Error) { }
         try { this.hzsHostFdLive(); } catch(eL:Error) { }
         try { this.hzsHostDistSample(); } catch(eM:Error) { }
         try { this.hzsHostDrawMarks(); } catch(eD:Error) { }
         var sig:String = (this.isMenuClosing ? "1" : "0") + "|" + uint(this.CurrentPickRefType) + "|" + (this.bDoingSocialScan ? "1" : "0");
         try { sig += "|" + (this.bPickHasBounty ? "1" : "0") + (this.bPickBountyAccepted ? "1" : "0"); } catch(eB:Error) { }
         try { if(this.bDoingSocialScan && this.socialSpellList != null && this.socialSpellList.selectedEntry != null) { sig += "|" + int(this.socialSpellList.selectedEntry.uSpellIndex); } } catch(eS:Error) { }
         try { sig += "|" + (this.ResourceArc_mc != null && this.ResourceArc_mc.visible ? "1" : "0"); } catch(eA:Error) { }
         sig += "|" + this.hzsHostHoldSig();
         sig += "|" + this.hzsHostBtnSig();
         if(sig != this.hzsHostSig) { this.hzsHostSig = sig; this.hzsHostBump(); }
      }
      // Purpose: draw POI world markers on the scanner movie from the live freq payload.
      // Same placement as 0.43.4: holder local point, then stage position. A still camera
      // writes no sprite fields. A marker that only moved changes sprite x/y. The slot is
      // redrawn only when discovered state or range changed.
      // Inputs: hzsHostFD and ScanMapMarkerHolder_mc. Outputs: marker sprites on this movie.
      // Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostDrawMarks() : void
      {
         if(this.stage == null) { return; }
         if(this.hzsHostMarksOn === false || this.isMenuClosing === true)
         {
            if(this.hzsHostMkI != null && this.hzsHostMkI.visible) { this.hzsHostMkI.visible = false; }
            if(this.hzsHostMkT != null && this.hzsHostMkT.visible) { this.hzsHostMkT.visible = false; }
            return;
         }
         if(this.hzsHostMkI == null || this.hzsHostMkI.parent !== this)
         {
            this.hzsHostMkI = new Sprite();
            this.hzsHostMkI.name = "hzsHostMarksI";
            this.hzsHostMkI.mouseEnabled = false;
            this.hzsHostMkI.mouseChildren = false;
            this.hzsHostMkT = new Sprite();
            this.hzsHostMkT.name = "hzsHostMarksT";
            this.hzsHostMkT.mouseEnabled = false;
            this.hzsHostMkT.mouseChildren = false;
            addChild(this.hzsHostMkI);
            addChild(this.hzsHostMkT);
            this.hzsHostMkK = [];
            this.hzsHostMkD = [];
            this.hzsHostMkX = [];
            this.hzsHostMkY = [];
            this.hzsHostMkV = [];
         }
         if(!this.hzsHostMkI.visible) { this.hzsHostMkI.visible = true; }
         if(!this.hzsHostMkT.visible) { this.hzsHostMkT.visible = true; }
         if(this.hzsHostMkI.alpha != 1) { this.hzsHostMkI.alpha = 1; }
         if(this.hzsHostMkT.alpha != 1) { this.hzsHostMkT.alpha = 1; }
         this.hzsHostMkShown = 1;
         var hold:DisplayObject = null;
         try { hold = this.ScanMapMarkerHolder_mc as DisplayObject; } catch(eH:Error) { hold = null; }
         if(this.hzsHostPt == null) { this.hzsHostPt = new Point(); }
         var i:int = 0;
         var d:Object = this.hzsHostFD;
         if(d != null && d.aScannableMarkers is Array)
         {
            for each(var o:Object in d.aScannableMarkers)
            {
               if(o == null) { continue; }
               var fx:Number = Number(o.fScreenXPct);
               var fy:Number = Number(o.fScreenYPct);
               if(isNaN(fx) || isNaN(fy) || fx < 0 || fx > 1 || fy < 0 || fy > 1) { continue; }
               this.hzsHostPt.x = (fx - 0.5) * this.stage.stageWidth;
               this.hzsHostPt.y = (fy - 0.5) * this.stage.stageHeight;
               var gp:Point = hold != null ? hold.localToGlobal(this.hzsHostPt) : this.hzsHostPt;
               var px:int = Math.round(hold != null ? gp.x : fx * this.stage.stageWidth);
               var py:int = Math.round(hold != null ? gp.y : fy * this.stage.stageHeight);
               if(px < 24 || px > this.stage.stageWidth - 24 || py < 24 || py > this.stage.stageHeight - 24) { continue; }
               if(this.hzsHostXMin < 0 || px < this.hzsHostXMin) { this.hzsHostXMin = px; }
               if(px > this.hzsHostXMax) { this.hzsHostXMax = px; }
               var seen:int = o.bIsDiscovered === true ? 1 : 0;
               var dist:String = this.hzsHostDistText(Number(o.uRangeM));
               var kind:String = this.hzsHostMkKind(o);
               var key:String = String(seen) + "|" + kind + "|" + String(this.hzsHostAcc) + "|" + this.hzsHostFaceOf();
               var si:Sprite = this.hzsHostMkSlot(this.hzsHostMkI,i);
               var sx:Sprite = this.hzsHostMkSlot(this.hzsHostMkT,i);
               if(this.hzsHostMkK[i] !== key)
               {
                  this.hzsHostMkK[i] = key;
                  this.hzsHostMkPaint(si,sx,seen,kind,dist);
                  this.hzsHostMkD[i] = dist;
                  this.hzsHostRebuildN++;
               }
               else if(this.hzsHostMkD[i] !== dist)
               {
                  this.hzsHostMkText(sx,dist);
                  this.hzsHostMkD[i] = dist;
               }
               if(this.hzsHostMkX[i] !== px || this.hzsHostMkY[i] !== py)
               {
                  si.x = sx.x = px;
                  si.y = sx.y = py;
                  this.hzsHostMkX[i] = px;
                  this.hzsHostMkY[i] = py;
                  this.hzsHostMoveN++;
               }
               if(this.hzsHostMkV[i] !== true)
               {
                  si.visible = sx.visible = true;
                  this.hzsHostMkV[i] = true;
               }
               i++;
            }
         }
         while(i < this.hzsHostMkI.numChildren)
         {
            if(this.hzsHostMkV[i] !== false)
            {
               this.hzsHostMkI.getChildAt(i).visible = false;
               this.hzsHostMkT.getChildAt(i).visible = false;
               this.hzsHostMkV[i] = false;
            }
            i++;
         }
      }
      private function hzsHostMkSlot(layer:Sprite, i:int) : Sprite
      {
         if(i < layer.numChildren) { return layer.getChildAt(i) as Sprite; }
         var s:Sprite = new Sprite();
         s.mouseEnabled = false;
         s.mouseChildren = false;
         layer.addChild(s);
         return s;
      }
      // Purpose: 0.43.4 distance text. Under 1000 m, or when ScanUnits is meters, use whole meters.
      // Inputs: range in meters. Outputs: "91 m" or the kilometer form. Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostDistText(m:Number) : String
      {
         if(isNaN(m) || m < 0) { return ""; }
         if(this.hzsHostUnits == 1 || m < 1000) { return String(int(Math.round(m))) + " " + this.hzsHostUnitM; }
         return (Math.round(m / 100) / 10).toFixed(1) + " " + this.hzsHostUnitKm;
      }
      // Purpose: 0.43.4 world-marker icon. Ships and vehicles keep their outline. Every other POI is a hex.
      // Inputs: one aScannableMarkers row. Outputs: "ship", "vehicle", or "hex".
      // Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostMkKind(o:Object) : String
      {
         try
         {
            if(uint(o.uLocationMarkerState) == MapMarkerUtils.LMS_UNKNOWN) { return "hex"; }
            if(o.uType != undefined && uint(o.uType) == MapMarkerUtils.MARKER_VEHICLE) { return "vehicle"; }
            if(uint(o.uCategory) == MapMarkerUtils.MARKER_TYPE_SHIP) { return "ship"; }
         }
         catch(eK:Error) { }
         return "hex";
      }
      // Purpose: a face counts on this movie only when embedded glyphs really render.
      // HUD can probe $Horizon_Font on HUDMenu. That result does not mean MonocleMenu has the face.
      // 0.43.4 probed on MonocleMenu itself and fell back to the vanilla scanner font.
      // Inputs: a font face name. Outputs: true when the embedded face renders and is not a silent fallback.
      // Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostFontOk(n:String) : Boolean
      {
         if(n == null || n.length == 0) { return false; }
         if(this.hzsHostFontOkMap[n] != undefined) { return this.hzsHostFontOkMap[n] == 1; }
         var ok:Boolean = false;
         try
         {
            var t:TextField = new TextField();
            t.embedFonts = true;
            var tf:TextFormat = new TextFormat(n,20,0xFFFFFF);
            t.defaultTextFormat = tf;
            t.text = "WMW";
            t.setTextFormat(tf);
            ok = t.textWidth > 8;
            if(ok)
            {
               var b:TextField = new TextField();
               b.embedFonts = true;
               var bf:TextFormat = new TextFormat("$Horizon_NoSuchFace_x",20,0xFFFFFF);
               b.defaultTextFormat = bf;
               b.text = "WMW";
               b.setTextFormat(bf);
               if(b.textWidth > 0 && Math.abs(b.textWidth - t.textWidth) < 0.01) { ok = false; }
            }
         }
         catch(eP:Error) { ok = false; }
         this.hzsHostFontOkMap[n] = ok ? 1 : 0;
         return ok;
      }
      private function hzsHostFontListed(n:String) : Boolean
      {
         try
         {
            var fonts:Array = flash.text.Font.enumerateFonts(false);
            var i:int = 0;
            while(i < fonts.length)
            {
               if(fonts[i] != null && String(fonts[i].fontName) == n) { return true; }
               i++;
            }
         }
         catch(eL:Error) { }
         return false;
      }
      // Purpose: choose a marker face that MonocleMenu can actually draw.
      // Inputs: the HUD face, then the vanilla scanner font. Outputs: the face used for distance text.
      // Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostFaceOf() : String
      {
         var want:String = this.hzsHostFace;
         if(want != null && want.length > 0 && this.hzsHostFontOk(want)) { return want; }
         var game:String = this.hzsHostGameFont();
         if(this.hzsHostFontOk(game)) { return game; }
         if(game != "$MAIN_Font" && this.hzsHostFontOk("$MAIN_Font")) { return "$MAIN_Font"; }
         return game;
      }
      // Purpose: one scanner-open font proof. Inputs: the chosen face. Outputs: "face,listed,embedFonts,want,wantOk".
      // Author: Moragar. Last modified: 2026-12-27.
      public function hzsHostFontDiag() : String
      {
         var face:String = this.hzsHostFaceOf();
         var want:String = this.hzsHostFace != null ? this.hzsHostFace : "";
         var embed:int = 1;
         try
         {
            if(this.hzsHostMkT != null && this.hzsHostMkT.numChildren > 0)
            {
               var slot:Sprite = this.hzsHostMkT.getChildAt(0) as Sprite;
               if(slot != null && slot.numChildren > 0)
               {
                  var live:TextField = slot.getChildAt(0) as TextField;
                  if(live != null) { embed = live.embedFonts ? 1 : 0; }
               }
            }
         }
         catch(eE:Error) { embed = 1; }
         return face + "," + (this.hzsHostFontListed(face) ? "1" : "0") + "," + String(embed) + "," + want + "," + (want.length > 0 && this.hzsHostFontOk(want) ? "1" : "0");
      }
      // Purpose: paint one marker slot. Called only when discovered state, icon, accent, or face changed.
      // Inputs: icon sprite, text sprite, discovered flag, icon kind, range text.
      // Outputs: 0.43.4 icon graphics and one reused text field. Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostMkPaint(si:Sprite, sx:Sprite, seen:int, kind:String, dist:String) : void
      {
         var c:uint = seen == 1 ? this.hzsHostAcc : 0x96A6AE;
         var g:* = si.graphics;
         var k:Number = 1.15;
         g.clear();
         if(kind == "ship")
         {
            var q:Number = 1.3 * k;
            g.beginFill(c,1);
            g.moveTo(0,-6 * q); g.lineTo(2 * q,-1.6 * q); g.lineTo(6 * q,1.4 * q); g.lineTo(6 * q,3 * q); g.lineTo(1.6 * q,2.2 * q); g.lineTo(1.2 * q,5 * q);
            g.lineTo(-1.2 * q,5 * q); g.lineTo(-1.6 * q,2.2 * q); g.lineTo(-6 * q,3 * q); g.lineTo(-6 * q,1.4 * q); g.lineTo(-2 * q,-1.6 * q); g.lineTo(0,-6 * q);
            g.endFill();
         }
         else if(kind == "vehicle")
         {
            g.beginFill(c,1); g.drawRoundRect(-8 * k,-2 * k,16 * k,6 * k,3 * k,3 * k); g.drawRoundRect(-3 * k,-6 * k,8 * k,5 * k,2 * k,2 * k); g.endFill();
            g.beginFill(c,1); g.drawCircle(-5 * k,5 * k,2.6 * k); g.drawCircle(5 * k,5 * k,2.6 * k); g.endFill();
         }
         else
         {
            var i:int = 0;
            g.lineStyle(1.4,c,1,true);
            while(i <= 6)
            {
               var an:Number = (60 * i + 30) * Math.PI / 180;
               var hx:Number = 7 * k * Math.cos(an);
               var hy:Number = 7 * k * Math.sin(an);
               if(i == 0) { g.moveTo(hx,hy); } else { g.lineTo(hx,hy); }
               i++;
            }
            g.lineStyle();
            g.beginFill(c,1);
            g.drawCircle(0,0,2.5);
            g.endFill();
         }
         var tf:TextField = sx.numChildren > 0 ? sx.getChildAt(0) as TextField : null;
         if(tf == null)
         {
            tf = new TextField();
            tf.mouseEnabled = false;
            tf.selectable = false;
            tf.embedFonts = true;
            tf.autoSize = TextFieldAutoSize.CENTER;
            sx.addChild(tf);
         }
         var fmt:TextFormat = new TextFormat(this.hzsHostFaceOf(),13,c);
         tf.embedFonts = true;
         tf.defaultTextFormat = fmt;
         tf.text = dist;
         tf.setTextFormat(fmt);
         tf.x = -Math.round(tf.width / 2);
         tf.y = 12;
      }
      // Purpose: a whole-meter change updates the existing distance field only.
      // Inputs: text sprite and the new distance text. Outputs: tf.text and centered x. No graphics clear.
      // Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostMkText(sx:Sprite, dist:String) : void
      {
         if(sx == null || sx.numChildren == 0) { return; }
         var tf:TextField = sx.getChildAt(0) as TextField;
         if(tf == null || tf.text == dist) { return; }
         tf.text = dist;
         tf.setTextFormat(tf.defaultTextFormat);
         tf.x = -Math.round(tf.width / 2);
      }
      private function hzsHideVanilla() : void
      {
         for each(var n:String in HZS_HIDE)
         {
            var d:DisplayObject = null;
            try { d = this[n] as DisplayObject; } catch(e:Error) { d = null; }
            if(d != null && d.alpha != 0) { d.alpha = 0; }
         }
         var i:int = 0;
         while(i < numChildren)
         {
            var c:DisplayObject = getChildAt(i);
            // Unnamed Scaleform children are named instanceN. Named Horizon marker layers stay visible.
            if(c != null && c !== this.hzsHostMkI && c !== this.hzsHostMkT && c.name != null && c.name.indexOf("instance") == 0 && c.alpha != 0) { c.alpha = 0; }
            i++;
         }
      }
      // Purpose: revision of the host snapshot. The DLL reads this before it copies the pack.
      // Inputs: none. Outputs: the revision. Author: Moragar. Last modified: 2026-12-20.
      public function hzsHostRev() : int
      {
         return this.hzsHostRevN;
      }
      // Purpose: revision of the RANGE distance. The DLL reads this before it copies the meter value.
      // Inputs: none. Outputs: the distance revision. Author: Moragar. Last modified: 2026-12-27.
      public function hzsHostDistRev() : int
      {
         return this.hzsHostDistRevN;
      }
      // Purpose: whole-meter scan distance for the HUD RANGE pill. Marker percents stay on this movie.
      // Inputs: the latest MonocleMenuFreqData. Outputs: the distance, or -1 when unknown.
      // Author: Moragar. Last modified: 2026-12-27.
      public function hzsHostDist() : int
      {
         return this.hzsHostDistN;
      }
      // Purpose: one small snapshot for scanner-movie-only state. Rebuilt only when the revision changed.
      // Inputs: pick fields, buttons, applied pick, close flag, marker-holder transform, and compact Monocle card data.
      // Outputs: the pack string. Dependencies: hzsHostSer. Author: Moragar. Last modified: 2026-12-24.
      public function hzsHostPack() : String
      {
         if(this.hzsHostCache != null && this.hzsHostCacheRev == this.hzsHostRevN) { return this.hzsHostCache; }
         var a:Array = [];
         a.push("#hzs1");
         a.push("rev\t" + this.hzsHostRevN);
         a.push("close\t" + (this.isMenuClosing ? 1 : 0));
         a.push("pick\t" + uint(this.CurrentPickRefType));
         a.push("none\t" + int(this.PICK_TYPE_NONE));
         a.push("res\t" + int(this.PICK_TYPE_RESOURCE));
         a.push("flo\t" + int(this.PICK_TYPE_FLORA));
         a.push("fau\t" + int(this.PICK_TYPE_FAUNA));
         a.push("npc\t" + int(this.PICK_TYPE_NPC));
         a.push("mrk\t" + int(this.PICK_TYPE_MAP_MARKER));
         a.push("soc\t" + (this.bDoingSocialScan ? 1 : 0));
         a.push("bty\t" + (this.bPickHasBounty ? 1 : 0));
         a.push("bac\t" + (this.bPickBountyAccepted ? 1 : 0));
         var sel:int = -1;
         try { if(this.bDoingSocialScan && this.socialSpellList != null && this.socialSpellList.selectedEntry != null) { sel = int(this.socialSpellList.selectedEntry.uSpellIndex); } } catch(eS:Error) { sel = -1; }
         a.push("sel\t" + sel);
         var tunk:int = 0;
         try { tunk = int(TraitsIcon.TRAIT_UNKNOWN); } catch(eT:Error) { tunk = 0; }
         a.push("tunk\t" + tunk);
         var ra:int = 0;
         try { ra = this.ResourceArc_mc != null && this.ResourceArc_mc.visible ? 1 : 0; } catch(eR:Error) { ra = 0; }
         a.push("arc\t" + ra);
         a.push("flash\t" + this.hzsHostFlash);
         this.hzsHostFlash = 0;
         a.push("font\t" + this.hzsHostGameFont());
         a.push("md\t" + this.hzsHostSer(this.hzsHostMD));
         a.push("fd\t" + this.hzsHostSer(this.hzsHostFdPack()));
         a.push("pd\t" + this.hzsHostSer(this.hzsHostPdPack()));
         a.push("rd\t" + this.hzsHostSer(this.hzsHostRD));
         a.push("pa\t" + this.hzsHostSer(this.hzsHostPA));
         a.push("btn\t" + this.hzsHostSer(this.hzsHostButtons()));
         this.hzsHostHoldRead();
         a.push("hold\t" + (this.hzsHostHoldOk ? 1 : 0) + "," + this.hzsHostHoldA + "," + this.hzsHostHoldB + "," + this.hzsHostHoldC + "," + this.hzsHostHoldD + "," + this.hzsHostHoldX + "," + this.hzsHostHoldY);
         this.hzsHostCache = a.join("\n");
         this.hzsHostCacheRev = this.hzsHostRevN;
         return this.hzsHostCache;
      }
      private function hzsHostGameFont() : String
      {
         if(this.hzsHostGame != null) { return this.hzsHostGame; }
         var f:String = "$MAIN_Font";
         try { var t:TextField = this.range_mc.range_tf as TextField; if(t != null && t.getTextFormat().font) { f = String(t.getTextFormat().font); } } catch(e:Error) { }
         this.hzsHostGame = f;
         return f;
      }
      private function hzsHostButtons() : Object
      {
         var o:Object = {};
         for each(var n:String in HZS_BTNS) { o[n] = this.hzsHostBtn(n); }
         return o;
      }
      private function hzsHostBtn(n:String) : Object
      {
         var o:Object = {"vis":false,"en":false,"lab":"","key":"","font":null};
         var b:* = null;
         try { b = this.ButtonBar_mc[n]; } catch(e0:Error) { b = null; }
         if(b == null) { return o; }
         try { o.vis = Boolean(b.Visible); } catch(e1:Error) { try { o.vis = Boolean(b.visible); } catch(e2:Error) { } }
         try { o.en = Boolean(b.Enabled); } catch(e3:Error) { }
         var lt:TextField = this.hzsHostTf(b,["Label_mc","LabelInstance_mc","Label_tf"]);
         if(lt == null) { lt = this.hzsHostTf(b,["Label_mc","Label_tf"]); }
         if(lt != null && lt.text != null) { o.lab = lt.text.replace(/^\s+|\s+$/g,""); }
         var ct:TextField = this.hzsHostTf(b,["ConsoleButton_mc","ButtonInstance_mc","ConsoleButton_tf"]);
         if(ct == null) { ct = this.hzsHostTf(b,["ConsoleButton_mc","ConsoleButton_tf"]); }
         var pt:TextField = this.hzsHostTf(b,["PCButton_mc","ButtonInstance_mc","PCButton_tf"]);
         if(pt == null) { pt = this.hzsHostTf(b,["PCButton_mc","PCButton_tf"]); }
         var cs:String = ct != null && ct.text != null ? ct.text.replace(/^\s+|\s+$/g,"") : "";
         var ps:String = pt != null && pt.text != null ? pt.text.replace(/^\s+|\s+$/g,"") : "";
         if(cs.length > 0) { o.key = cs; try { o.font = ct.getTextFormat().font; } catch(e4:Error) { o.font = null; } }
         else if(ps.length > 0) { o.key = ps.toUpperCase(); }
         if(o.lab.length == 0 || o.key.length == 0) { o.vis = false; }
         return o;
      }
      private function hzsHostTf(b:*, path:Array) : TextField
      {
         var o:* = b;
         var i:int = 0;
         while(i < path.length)
         {
            if(o == null) { return null; }
            try { o = o[path[i]]; } catch(e:Error) { return null; }
            i++;
         }
         return o as TextField;
      }
      // Purpose: read the marker holder transform once. Marker percents stay on this movie.
      // Inputs: ScanMapMarkerHolder_mc. Outputs: cached matrix numbers. Author: Moragar. Last modified: 2026-12-23.
      private function hzsHostHoldRead() : void
      {
         this.hzsHostHoldOk = false;
         this.hzsHostHoldA = 1;
         this.hzsHostHoldB = 0;
         this.hzsHostHoldC = 0;
         this.hzsHostHoldD = 1;
         this.hzsHostHoldX = 0;
         this.hzsHostHoldY = 0;
         try
         {
            var hold:DisplayObject = this.ScanMapMarkerHolder_mc as DisplayObject;
            if(hold == null || hold.transform == null || hold.transform.concatenatedMatrix == null) { return; }
            var m:* = hold.transform.concatenatedMatrix;
            this.hzsHostHoldA = Number(m.a);
            this.hzsHostHoldB = Number(m.b);
            this.hzsHostHoldC = Number(m.c);
            this.hzsHostHoldD = Number(m.d);
            this.hzsHostHoldX = Number(m.tx);
            this.hzsHostHoldY = Number(m.ty);
            this.hzsHostHoldOk = true;
         }
         catch(e0:Error) { this.hzsHostHoldOk = false; }
      }
      // Purpose: cheap signature of the marker holder transform. A still holder does not bump.
      // Inputs: the holder matrix. Outputs: a short signature. Author: Moragar. Last modified: 2026-12-23.
      private function hzsHostHoldSig() : String
      {
         this.hzsHostHoldRead();
         if(!this.hzsHostHoldOk) { return ""; }
         return int(this.hzsHostHoldA * 1000) + "," + int(this.hzsHostHoldB * 1000) + "," + int(this.hzsHostHoldC * 1000) + "," + int(this.hzsHostHoldD * 1000) + "," + int(this.hzsHostHoldX) + "," + int(this.hzsHostHoldY);
      }
      private function hzsHostBtnSig() : String
      {
         var s:String = "";
         for each(var n:String in HZS_BTNS)
         {
            var b:Object = this.hzsHostBtn(n);
            s += (b.vis ? "1" : "0") + String(b.lab) + String(b.key) + ";";
         }
         return s;
      }
      // Purpose: serialize a bridge object for the HUD. Depth is capped so a cyclic game object cannot hang the frame.
      // Inputs: any value. Outputs: a tagged string. Author: Moragar. Last modified: 2026-12-20.
      private function hzsHostSer(v:*) : String
      {
         return this.hzsHostSerAt(v,0);
      }
      private function hzsHostSerAt(v:*, d:int) : String
      {
         if(v == null) { return "n"; }
         if(d > 6) { return "n"; }
         if(v is Array)
         {
            var a:Array = v as Array;
            var bits:Array = [];
            var i:int = 0;
            while(i < a.length) { bits.push(this.hzsHostSerAt(a[i],d + 1)); i++; }
            return "a[" + bits.join(",") + "]";
         }
         var t:String = typeof v;
         if(t == "boolean") { return v ? "b1" : "b0"; }
         if(t == "number") { return "d" + String(v); }
         if(t == "string") { return "s" + this.hzsHostEsc(String(v)); }
         if(t == "object")
         {
            var ks:Array = [];
            for(var k:String in v)
            {
               if(k == "aLegendaryMods") { continue; }
               ks.push(this.hzsHostEsc(k) + "=" + this.hzsHostSerAt(v[k],d + 1));
            }
            return "o{" + ks.join(";") + "}";
         }
         return "n";
      }
      private function hzsHostEsc(s:String) : String
      {
         if(s == null) { return ""; }
         return s.split("\\").join("\\\\").split("\n").join("\\n").split("\t").join("\\t").split(";").join("\\;").split("=").join("\\=").split(",").join("\\,").split("[").join("\\[").split("]").join("\\]").split("{").join("\\{").split("}").join("\\}");
      }
      // =================== end shared settings reader ===================
