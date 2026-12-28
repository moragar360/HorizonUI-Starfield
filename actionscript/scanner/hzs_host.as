      // ===================== Horizon UI Scanner (monoclemenu) =====================
      // Thin vanilla host. Horizon draws the scanner on the persistent HUD movie.
      // This movie hides the game's scanner clips and answers a small bridge pack:
      // pick fields the HUD movie does not own, button-bar state, the close flag,
      // the applied pick, the ScanMapMarkerHolder transform, and the four Monocle
      // providers HUDMenu does not receive. Compass, environment, location, and
      // frequent env stay live on the HUD. Heading never enters this pack. Marker
      // screen percents and scan distance do not bump the content revision. They
      // ride a motion-only snapshot so the HUD can move POI markers and RANGE
      // without rebuilding scanner cards. The existing frame tick reads the live freq
      // object, because those percents change while the camera turns even when no new
      // freq event arrives. No panels, no settings file read, no font probe.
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
      private var hzsHostMotRevN:int = 0;
      private var hzsHostMotSig:String = "";
      private var hzsHostMotCache:String = null;
      private var hzsHostMotCacheRev:int = -1;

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
      // Purpose: bump the motion revision when marker percents or scan distance change.
      // Inputs: none. Outputs: a new motion revision and a cleared motion cache.
      // Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostMotBump() : void
      {
         this.hzsHostMotRevN++;
         this.hzsHostMotCache = null;
      }
      // Purpose: read the live MonocleMenuFreqData object already stored by the freq handler.
      // The game updates fScreenXPct, fScreenYPct, and iScanDistance on that object while the
      // camera turns. A new FromClientDataEvent is not required for those fields to change.
      // 0.43.4 drew markers from this same live object every scanner frame. Sampling it on the
      // existing host tick keeps POI markers locked to the world without a content rebuild.
      // Inputs: hzsHostFD. Outputs: one motion revision bump when the motion signature changed.
      // Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostMotSample() : void
      {
         var mot:String = this.hzsHostMotSigOf(this.hzsHostFD);
         if(mot != this.hzsHostMotSig) { this.hzsHostMotSig = mot; this.hzsHostMotBump(); }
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
            // Camera turns change screen percents and scan distance. Those stay off
            // the content signature so a look does not rebuild scanner cards.
            this.hzsHostMotSample();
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
      // Purpose: motion signature of marker screen percents and scan distance.
      // A camera turn changes this string and does not change the content signature.
      // Inputs: MonocleMenuFreqData. Outputs: a short signature. Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostMotSigOf(d:Object) : String
      {
         if(d == null) { return ""; }
         var s:String = String(d.iScanDistance);
         try
         {
            if(d.aScannableMarkers is Array)
            {
               for each(var o:Object in d.aScannableMarkers)
               {
                  if(o == null) { s += ";n"; continue; }
                  s += ";" + String(o.uiHandle) + "," + String(o.fScreenXPct) + "," + String(o.fScreenYPct);
               }
            }
         }
         catch(eM:Error) { }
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
      // Purpose: hide vanilla clips, and bump the bridge only when scanner-movie state changed.
      // Heading stays on the HUD. Marker screen percents and scan distance are sampled here
      // from the live freq object and bump only the motion revision.
      // Inputs: the current frame. Outputs: one content bump when the mirror changes, and one
      // motion bump when POI screen percents or scan distance changed.
      // Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostTick(e:Event) : void
      {
         try { this.hzsHideVanilla(); } catch(e0:Error) { }
         try { this.hzsHostMotSample(); } catch(eM:Error) { }
         var sig:String = (this.isMenuClosing ? "1" : "0") + "|" + uint(this.CurrentPickRefType) + "|" + (this.bDoingSocialScan ? "1" : "0");
         try { sig += "|" + (this.bPickHasBounty ? "1" : "0") + (this.bPickBountyAccepted ? "1" : "0"); } catch(eB:Error) { }
         try { if(this.bDoingSocialScan && this.socialSpellList != null && this.socialSpellList.selectedEntry != null) { sig += "|" + int(this.socialSpellList.selectedEntry.uSpellIndex); } } catch(eS:Error) { }
         try { sig += "|" + (this.ResourceArc_mc != null && this.ResourceArc_mc.visible ? "1" : "0"); } catch(eA:Error) { }
         sig += "|" + this.hzsHostHoldSig();
         sig += "|" + this.hzsHostBtnSig();
         if(sig != this.hzsHostSig) { this.hzsHostSig = sig; this.hzsHostBump(); }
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
            if(c != null && c.name != null && c.name.indexOf("instance") == 0 && c.alpha != 0) { c.alpha = 0; }
            i++;
         }
      }
      // Purpose: revision of the host snapshot. The DLL reads this before it copies the pack.
      // Inputs: none. Outputs: the revision. Author: Moragar. Last modified: 2026-12-20.
      public function hzsHostRev() : int
      {
         return this.hzsHostRevN;
      }
      // Purpose: revision of the motion snapshot. The DLL reads this before it copies motion.
      // Inputs: none. Outputs: the motion revision. Author: Moragar. Last modified: 2026-12-27.
      public function hzsHostMotRev() : int
      {
         return this.hzsHostMotRevN;
      }
      // Purpose: compact motion snapshot for POI screen percents and RANGE.
      // Rebuilt only when the motion revision changed. Does not serialize card content.
      // Inputs: the latest MonocleMenuFreqData. Outputs: a #hzm1 string.
      // Author: Moragar. Last modified: 2026-12-27.
      public function hzsHostMotion() : String
      {
         if(this.hzsHostMotCache != null && this.hzsHostMotCacheRev == this.hzsHostMotRevN) { return this.hzsHostMotCache; }
         var d:Object = this.hzsHostFD;
         var dist:String = d != null && d.iScanDistance != undefined ? String(d.iScanDistance) : "";
         var bits:Array = [];
         try
         {
            if(d != null && d.aScannableMarkers is Array)
            {
               for each(var o:Object in d.aScannableMarkers)
               {
                  if(o == null) { continue; }
                  bits.push(String(o.uiHandle) + "," + String(o.fScreenXPct) + "," + String(o.fScreenYPct));
               }
            }
         }
         catch(e0:Error) { }
         this.hzsHostMotCache = "#hzm1\nd\t" + dist + "\nm\t" + bits.join(";");
         this.hzsHostMotCacheRev = this.hzsHostMotRevN;
         return this.hzsHostMotCache;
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
      // Purpose: read the marker holder transform once. Marker percents stay on the HUD.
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
