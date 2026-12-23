      // ===================== Horizon UI Scanner (monoclemenu) =====================
      // Thin vanilla host. Horizon draws the scanner on the persistent HUD movie.
      // This movie still hides the game's scanner clips, keeps the provider data,
      // and answers hzsHostPack / hzsHostRev for the HUD. No panels, no settings
      // file read, no font probe, and no translation field on open.
      // Author: Moragar. Last modified: 2026-12-20.
      private static const HZS_VERSION:String = "0.44.3.0";
      private static const HZS_LRG:Boolean = __HZS_LRG__;
      private static const HZS_HIDE:Array = ["RightInfoDisplay_mc","PlanetInfo_mc","range_mc","MaxScannerRange_mc","ButtonBar_mc","NearbyPOIDisplay_mc","TraitIcon_mc","ResourceArc_mc","ScanMapMarkerHolder_mc","OuterCircle_mc"];
      private static const HZS_BTNS:Array = ["AButton_mc","XButton_mc","SurfaceMapButton_mc","PhotoModeButton_mc","ZoomButton_mc","BackButton_mc"];
      private var hzsHostOn:Boolean = false;
      private var hzsHostRevN:int = 0;
      private var hzsHostCacheRev:int = -1;
      private var hzsHostCache:String = null;
      private var hzsHostMD:Object = null;
      private var hzsHostFD:Object = null;
      private var hzsHostPD:Object = null;
      private var hzsHostPA:Object = null;
      private var hzsHostRD:Object = null;
      private var hzsHostEnv:Object = null;
      private var hzsHostFx:Object = null;
      private var hzsHostLoc:Object = null;
      private var hzsHostEnvF:Object = null;
      private var hzsHostCmp:Object = null;
      private var hzsHostGot:Object = {};
      private var hzsHostFlash:int = 0;
      private var hzsHostGame:String = null;

      // Purpose: start the thin host when the scanner movie is created.
      // Inputs: none. Outputs: hidden vanilla clips on the next frames, provider data kept for the HUD.
      // Dependencies: the game's MonocleMenu clips and BSUIDataManager. Author: Moragar. Last modified: 2026-12-20.
      private function hzsInit() : void
      {
         this.hzsHostOn = true;
         this.hzsHostSub("MonocleMenuData",this.hzsHostOnMD);
         this.hzsHostSub("MonocleMenuFreqData",this.hzsHostOnFD);
         this.hzsHostSub("MonoclePickRefData",this.hzsHostOnPD);
         this.hzsHostSub("MonocleKnownResourcesData",this.hzsHostOnRD);
         this.hzsHostSub("MonocleEventsData",this.hzsHostOnEv);
         this.hzsHostSub("LocalEnvironmentData",this.hzsHostOnEnv);
         this.hzsHostSub("EnvironmentEffectsData",this.hzsHostOnFx);
         this.hzsHostSub("HUDLocationData",this.hzsHostOnLoc);
         this.hzsHostSub("LocalEnvData_Frequent",this.hzsHostOnEnvF);
         this.hzsHostSub("HudCompassData",this.hzsHostOnCmp);
         addEventListener(Event.ENTER_FRAME,this.hzsHostTick);
         this.hzsHostBump();
      }
      private function hzsHostSub(n:String, f:Function) : void
      {
         try { BSUIDataManager.Subscribe(n,f); } catch(e:Error) { }
      }
      // Purpose: the open-complete frame. Settings already live on the HUD, so this frame does not read files.
      // Inputs: none. Outputs: one host revision bump. Author: Moragar. Last modified: 2026-12-20.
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
      private function hzsHostOnMD(e:FromClientDataEvent) : void { try { this.hzsHostMD = e.data; this.hzsHostGot.md = 1; this.hzsHostBump(); } catch(x:Error) { } }
      private function hzsHostOnFD(e:FromClientDataEvent) : void { try { this.hzsHostFD = e.data; this.hzsHostGot.fd = 1; this.hzsHostBump(); } catch(x:Error) { } }
      private function hzsHostOnPD(e:FromClientDataEvent) : void { try { this.hzsHostPD = e.data; this.hzsHostGot.pd = 1; this.hzsHostBump(); } catch(x:Error) { } }
      private function hzsHostOnRD(e:FromClientDataEvent) : void { try { this.hzsHostRD = e.data; this.hzsHostGot.rd = 1; this.hzsHostBump(); } catch(x:Error) { } }
      private function hzsHostOnEnv(e:FromClientDataEvent) : void { try { this.hzsHostEnv = e.data; this.hzsHostGot.env = 1; this.hzsHostBump(); } catch(x:Error) { } }
      private function hzsHostOnFx(e:FromClientDataEvent) : void { try { this.hzsHostFx = e.data; this.hzsHostGot.fx = 1; this.hzsHostBump(); } catch(x:Error) { } }
      private function hzsHostOnLoc(e:FromClientDataEvent) : void { try { this.hzsHostLoc = e.data; this.hzsHostGot.loc = 1; this.hzsHostBump(); } catch(x:Error) { } }
      private function hzsHostOnEnvF(e:FromClientDataEvent) : void { try { this.hzsHostEnvF = e.data; this.hzsHostGot.envf = 1; this.hzsHostBump(); } catch(x:Error) { } }
      private function hzsHostOnCmp(e:FromClientDataEvent) : void { try { this.hzsHostCmp = e.data; this.hzsHostGot.cmp = 1; this.hzsHostBump(); } catch(x:Error) { } }
      private function hzsHostOnEv(e:FromClientDataEvent) : void
      {
         try
         {
            this.hzsHostGot.ev = 1;
            if(e.data != null && uint(e.data.uType) == this.EVENT_TYPE_SCAN_FULLY_COMPLETE) { this.hzsHostFlash = 1; }
            this.hzsHostBump();
         }
         catch(x:Error) { }
      }
      // Purpose: freeze the pick the game applied, same copy the old scanner movie kept.
      // Inputs: the applied pick object. Outputs: hzsHostPA. Author: Moragar. Last modified: 2026-12-20.
      private function hzsOnPickApplied(d:Object) : void
      {
         try
         {
            if(d == null) { return; }
            var c:Object = {};
            for(var k:String in d) { var v:* = d[k]; c[k] = v is Array ? (v as Array).slice() : v; }
            if(c.uPickRefType === undefined) { c = d; }
            else if((c.sName == null || String(c.sName).length == 0) && d.sName != null && String(d.sName).length > 0) { c.sName = String(d.sName); }
            this.hzsHostPA = c;
            this.hzsHostBump();
         }
         catch(e0:*) { }
      }
      private var hzsHostSig:String = "";
      private function hzsHostTick(e:Event) : void
      {
         try { this.hzsHideVanilla(); } catch(e0:Error) { }
         // Buttons and the close flag can change without a provider event. Bump only when that mirror changes.
         var sig:String = (this.isMenuClosing ? "1" : "0") + "|" + uint(this.CurrentPickRefType) + "|" + (this.bDoingSocialScan ? "1" : "0");
         try { sig += "|" + (this.bPickHasBounty ? "1" : "0") + (this.bPickBountyAccepted ? "1" : "0"); } catch(eB:Error) { }
         try { if(this.bDoingSocialScan && this.socialSpellList != null && this.socialSpellList.selectedEntry != null) { sig += "|" + int(this.socialSpellList.selectedEntry.uSpellIndex); } } catch(eS:Error) { }
         try { sig += "|" + (this.ResourceArc_mc != null && this.ResourceArc_mc.visible ? "1" : "0"); } catch(eA:Error) { }
         // Marker screen points move with the camera even when the marker list itself does not change.
         sig += "|" + this.hzsHostMarkSig();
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
      // Purpose: one snapshot string for the HUD scanner layer. Rebuilt only when the revision changed.
      // Inputs: live providers, pick, buttons, and marker holder. Outputs: the pack string.
      // Dependencies: hzsHostSer. Author: Moragar. Last modified: 2026-12-20.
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
         a.push("got\t" + this.hzsHostSer(this.hzsHostGot));
         a.push("md\t" + this.hzsHostSer(this.hzsHostMD));
         a.push("fd\t" + this.hzsHostSer(this.hzsHostFD));
         a.push("pd\t" + this.hzsHostSer(this.hzsHostPD));
         a.push("pa\t" + this.hzsHostSer(this.hzsHostPA));
         a.push("rd\t" + this.hzsHostSer(this.hzsHostRD));
         a.push("env\t" + this.hzsHostSer(this.hzsHostEnv));
         a.push("fx\t" + this.hzsHostSer(this.hzsHostFx));
         a.push("loc\t" + this.hzsHostSer(this.hzsHostLoc));
         a.push("envf\t" + this.hzsHostSer(this.hzsHostEnvF));
         a.push("cmp\t" + this.hzsHostSer(this.hzsHostCmp));
         a.push("btn\t" + this.hzsHostSer(this.hzsHostButtons()));
         a.push("mk\t" + this.hzsHostSer(this.hzsHostMarks()));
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
      // Purpose: cheap signature of marker screen points. Bumps the host revision only when a point moves.
      // Inputs: marker percents and the marker holder. Outputs: a short signature. Author: Moragar. Last modified: 2026-12-20.
      private function hzsHostMarkSig() : String
      {
         if(this.hzsHostFD == null || !(this.hzsHostFD.aScannableMarkers is Array)) { return ""; }
         var hold:DisplayObject = null;
         try { hold = this.ScanMapMarkerHolder_mc as DisplayObject; } catch(e0:Error) { hold = null; }
         var sw:Number = 1920;
         var sh:Number = 1080;
         try { if(this.stage != null) { sw = this.stage.stageWidth; sh = this.stage.stageHeight; } } catch(eSt:Error) { }
         var s:String = "";
         for each(var o:Object in this.hzsHostFD.aScannableMarkers)
         {
            if(o == null) { s += "n;"; continue; }
            var fx:Number = Number(o.fScreenXPct);
            var fy:Number = Number(o.fScreenYPct);
            var gp:Point = new Point(fx * sw,fy * sh);
            try
            {
               if(!isNaN(fx) && !isNaN(fy) && hold != null)
               {
                  gp = hold.localToGlobal(new Point((fx - 0.5) * sw,(fy - 0.5) * sh));
               }
            }
            catch(e1:Error) { }
            s += int(gp.x) + "," + int(gp.y) + ";";
         }
         return s;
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
      // Purpose: marker screen points after the game's marker holder transform, so the HUD layer can place them.
      // Inputs: MonocleMenuFreqData markers. Outputs: an array of global points. Author: Moragar. Last modified: 2026-12-20.
      private function hzsHostMarks() : Array
      {
         var out:Array = [];
         if(this.hzsHostFD == null || !(this.hzsHostFD.aScannableMarkers is Array)) { return out; }
         var hold:DisplayObject = null;
         try { hold = this.ScanMapMarkerHolder_mc as DisplayObject; } catch(e0:Error) { hold = null; }
         var sw:Number = 1920;
         var sh:Number = 1080;
         try { if(this.stage != null) { sw = this.stage.stageWidth; sh = this.stage.stageHeight; } } catch(eSt:Error) { }
         for each(var o:Object in this.hzsHostFD.aScannableMarkers)
         {
            if(o == null) { out.push(null); continue; }
            var fx:Number = Number(o.fScreenXPct);
            var fy:Number = Number(o.fScreenYPct);
            var gp:Point = new Point(fx * sw,fy * sh);
            try
            {
               if(!isNaN(fx) && !isNaN(fy))
               {
                  var lp:Point = new Point((fx - 0.5) * sw,(fy - 0.5) * sh);
                  gp = hold != null ? hold.localToGlobal(lp) : gp;
               }
            }
            catch(e1:Error) { }
            out.push({"gx":gp.x,"gy":gp.y});
         }
         return out;
      }
      // Purpose: serialize a provider object for the HUD. Depth is capped so a cyclic game object cannot hang the frame.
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
            for(var k:String in v) { ks.push(this.hzsHostEsc(k) + "=" + this.hzsHostSerAt(v[k],d + 1)); }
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
