package
{
   import flash.display.Graphics;
   import flash.display.Sprite;
   import flash.text.TextField;

   // Purpose: tick many parts on the current tab and set a maker, a type, a hab
   //    subtype or a Horizon category for all of them at once.
   // Inputs: the browser's current rows. Filters: Unsorted only, and a search box.
   // Outputs: one assign call. The plugin writes makers_user.json once, later, off
   //    the UI thread. A category only regroups Horizon's list.
   // Dependencies: HsbAssign for the maker, type and room lists. HsbBrowser.partRows
   //    and saveAssign. Rows are pooled. This panel has no per-frame work.
   // Author: Moragar. Last modified: 2026-12-04.
   public class HsbBulk extends HsbBox
   {
      private static const POOL:int = 12;
      private static const ROW:Number = 28;

      private var hsb:HorizonShipBuilder;
      private var rows:Array;
      private var checks:Object;
      private var search:String = "";
      private var searchOn:Boolean = false;
      private var unsortedOnly:Boolean = false;
      private var makerAt:int = -1;
      private var typeAt:int = -1;
      private var subAt:int = -1;
      private var catAt:int = -1;
      private var customMaker:String = "";
      private var customCat:String = "";
      private var typing:String = "";
      private var rowAt:int = 0;
      private var scroll:int = 0;
      private var barAt:int = 0;
      private var pool:Array;
      private var titleF:TextField;
      private var searchF:TextField;
      private var noteF:TextField;
      private var barF:Array;
      private var ready:Boolean = false;

      public function HsbBulk(param1:HsbKit, param2:HorizonShipBuilder)
      {
         super(param1,"HsbBulk");
         this.hsb = param2;
         this.rows = param2.browser != null ? param2.browser.partRows() : [];
         this.checks = {};
         this.lightDismiss = false;
         this.modal = true;
      }

      // Purpose: open the list from Ship Builder settings.
      // Inputs: kit and the builder. Outputs: the list asked for; it is built and
      //    opened on the next settle frame (HorizonShipBuilder.later).
      // Author: Moragar. Last modified: 2026-12-10.
      internal static function open(param1:HsbKit, param2:HorizonShipBuilder):void
      {
         param2.later(function():void
         {
            var box:HsbBulk = new HsbBulk(param1,param2);
            box.paint();
            param2.openPop(box);
         });
      }

      private function shown():Array
      {
         var out:Array = [];
         var want:String = this.search.toLowerCase();
         var i:int = 0;
         while(i < this.rows.length)
         {
            var r:Object = this.rows[i];
            var cat:String = r.category != null ? String(r.category) : "";
            var unsorted:Boolean = String(r.maker) == "Unsorted" && cat.length == 0;
            if(this.unsortedOnly && !unsorted) { i++; continue; }
            var blob:String = (String(r.name) + " " + String(r.maker) + " " + String(r.partType) + " " + cat).toLowerCase();
            if(want.length == 0 || blob.indexOf(want) >= 0) { out.push(r); }
            i++;
         }
         return out;
      }

      private function ensureChrome():void
      {
         if(this.ready) { return; }
         var k:HsbKit = this.kit;
         this.titleF = k.text(16,HsbKit.TEXT,true);
         this.searchF = k.text(13,HsbKit.TEXT);
         this.noteF = k.text(12,HsbKit.MUTED);
         this.noteF.multiline = true;
         this.noteF.wordWrap = true;
         this.barF = [];
         var n:int = 0;
         while(n < 8)
         {
            this.barF.push(k.text(13,HsbKit.TEXT));
            n++;
         }
         this.addChild(this.titleF);
         this.addChild(this.searchF);
         this.addChild(this.noteF);
         n = 0;
         while(n < this.barF.length) { this.addChild(this.barF[n] as TextField); n++; }
         this.pool = [];
         var i:int = 0;
         while(i < POOL)
         {
            var clip:Sprite = new Sprite();
            clip.mouseEnabled = false;
            var mark:TextField = k.text(13,HsbKit.TEXT);
            var name:TextField = k.text(13,HsbKit.TEXT);
            var maker:TextField = k.text(12,HsbKit.MUTED);
            var type:TextField = k.text(12,HsbKit.MUTED);
            clip.addChild(mark);
            clip.addChild(name);
            clip.addChild(maker);
            clip.addChild(type);
            this.addChild(clip);
            this.pool.push({"clip":clip,"mark":mark,"name":name,"maker":maker,"type":type});
            i++;
         }
         this.ready = true;
      }

      private function place(param1:TextField, param2:Number, param3:Number, param4:Number):void
      {
         param1.x = param2;
         param1.y = param3;
         if(param4 > 0) { param1.width = param4; }
      }

      override internal function paint():void
      {
         this.ensureChrome();
         this.gfx.clear();
         this.graphics.clear();
         this.hits = [];
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var w:Number = 760;
         var h:Number = 560;
         var pad:Number = 16;
         k.card(this.graphics,0,0,w,h,10);
         k.putCaps(this.titleF,"$HSB Assign parts","ASSIGN PARTS ON THIS TAB");
         this.place(this.titleF,pad,14,w - 32);
         var list:Array = this.shown();
         if(this.rowAt >= list.length) { this.rowAt = list.length > 0 ? list.length - 1 : 0; }
         if(this.rowAt < this.scroll) { this.scroll = this.rowAt; }
         if(this.rowAt >= this.scroll + POOL) { this.scroll = this.rowAt - POOL + 1; }
         if(this.scroll < 0) { this.scroll = 0; }
         var maxScroll:int = list.length > POOL ? list.length - POOL : 0;
         if(this.scroll > maxScroll) { this.scroll = maxScroll; }
         k.put(this.searchF,this.search.length > 0 ? this.search : "Search");
         this.place(this.searchF,pad,46,220);
         this.hit(pad,44,220,24,"search");
         k.putCaps(this.barF[0] as TextField,"$HSB Unsorted","UNSORTED");
         this.place(this.barF[0] as TextField,250,46,110);
         this.hit(246,44,120,24,"unsorted");
         k.putCaps(this.barF[1] as TextField,"$HSB All","ALL");
         this.place(this.barF[1] as TextField,380,46,50);
         this.hit(376,44,54,24,"all");
         k.putCaps(this.barF[2] as TextField,"$HSB None","NONE");
         this.place(this.barF[2] as TextField,440,46,60);
         this.hit(436,44,64,24,"none");
         var top:Number = 78;
         var i:int = 0;
         while(i < POOL)
         {
            var slot:Object = this.pool[i];
            var clip:Sprite = slot.clip as Sprite;
            var at:int = this.scroll + i;
            if(at >= list.length)
            {
               clip.visible = false;
            }
            else
            {
               var r:Object = list[at];
               clip.visible = true;
               clip.x = pad;
               clip.y = top + i * ROW;
               if(at == this.rowAt) { k.fill(g,pad,top + i * ROW,w - pad * 2,ROW - 2,4,0x1A2128,1); }
               var on:Boolean = this.checks[String(r.id)] == true;
               k.put(slot.mark as TextField,on ? "[x]" : "[ ]");
               this.place(slot.mark as TextField,0,2,36);
               k.put(slot.name as TextField,String(r.name));
               this.place(slot.name as TextField,40,2,340);
               k.put(slot.maker as TextField,String(r.maker));
               this.place(slot.maker as TextField,390,4,150);
               var kind:String = r.category != null && String(r.category).length > 0 ? String(r.category) : String(r.partType);
               k.put(slot.type as TextField,kind);
               this.place(slot.type as TextField,550,4,160);
               this.hit(pad,top + i * ROW,w - pad * 2,ROW - 2,"row",String(r.id));
            }
            i++;
         }
         var by:Number = top + POOL * ROW + 8;
         this.place(this.barF[3] as TextField,pad,by,360);
         k.put(this.barF[3] as TextField,"Set Maker  " + this.choice(this.makerAt,HsbAssign.allMakers(this.hsb),this.customMaker));
         this.hit(pad,by - 2,360,24,"setmaker");
         this.place(this.barF[4] as TextField,390,by,340);
         k.put(this.barF[4] as TextField,"Set Type  " + this.choice(this.typeAt,HsbAssign.TYPES,""));
         this.hit(390,by - 2,340,24,"settype");
         by += 28;
         var subLabel:String = this.typeAt >= 0 && String(HsbAssign.TYPES[this.typeAt]) == "Hab" ? "Set Hab subtype  " + this.choice(this.subAt,HsbAssign.ROOMS,"") : "";
         this.place(this.barF[5] as TextField,pad,by,360);
         k.put(this.barF[5] as TextField,subLabel);
         if(subLabel.length > 0) { this.hit(pad,by - 2,360,24,"setsub"); }
         this.place(this.barF[6] as TextField,390,by,340);
         k.put(this.barF[6] as TextField,"Move to category  " + this.catChoice());
         this.hit(390,by - 2,340,24,"setcat");
         by += 30;
         k.putCaps(this.barF[7] as TextField,"$HSB Apply","APPLY");
         this.place(this.barF[7] as TextField,pad,by,80);
         this.hit(pad,by - 2,80,24,"apply");
         k.putCaps(this.noteF,"$HSB Category note","This groups the parts in Horizon's list. They stay on the game's tab.");
         this.noteF.width = 420;
         this.place(this.noteF,160,by,420);
         this.boxW = w;
         this.boxH = h;
         this.drawFocus();
      }

      private function choice(param1:int, param2:Array, param3:String):String
      {
         if(param1 < 0) { return "(no change)"; }
         if(param1 >= param2.length) { return param3.length > 0 ? param3 : "Custom"; }
         return String(param2[param1]);
      }

      private function categoryNames():Array
      {
         var out:Array = ["(none)"];
         var browser:HsbBrowser = this.hsb.browser;
         var names:Array = browser != null ? browser.categoryChoices() : HsbAssign.TYPES.concat(HsbAssign.ROOMS);
         var i:int = 0;
         while(i < names.length)
         {
            if(out.indexOf(String(names[i])) < 0) { out.push(String(names[i])); }
            i++;
         }
         out.push("Custom");
         return out;
      }

      private function catChoice():String
      {
         if(this.catAt < 0) { return "(no change)"; }
         var list:Array = this.categoryNames();
         if(this.catAt >= list.length) { return this.customCat.length > 0 ? this.customCat : "Custom"; }
         if(String(list[this.catAt]) == "Custom") { return this.customCat.length > 0 ? this.customCat : "Custom"; }
         return String(list[this.catAt]);
      }

      // Purpose: pick a game tab or a custom category for the ticked parts.
      // Inputs: categoryChoices. Outputs: catAt. Apply writes it.
      //    The menu is built and opened on the next settle frame.
      // Dependencies: HsbDialog.menuLater. Author: Moragar. Last modified: 2026-12-10.
      private function openCategoryMenu():void
      {
         var list:Array = this.categoryNames();
         var browser:HsbBrowser = this.hsb.browser;
         var customs:Array = browser != null ? browser.customCategoryNames() : [];
         var items:Array = [{"label":"(no change)","id":"cat","data":-1,"on":this.catAt < 0}];
         var rows:Array = HsbAssign.menuRows(list,customs,this.catAt);
         var i:int = 0;
         while(i < rows.length) { items.push(rows[i]); i++; }
         var self:HsbBulk = this;
         HsbDialog.menuLater(this.kit,this.hsb,"MOVE TO CATEGORY",items,function(param1:String, param2:*):void
         {
            var at:int = int(param2);
            self.catAt = at;
            if(at >= 0 && at < list.length && String(list[at]) == "Custom") { self.typing = "category"; self.hsb.beginText(self); }
            self.paint();
         },function(param9:HsbDialog):void
         {
            param9.anchorX = self.x;
            param9.anchorY = self.y + 80;
         });
      }

      override internal function onAct(param1:String, param2:*):void
      {
         if(param1 == "row") { this.toggle(String(param2)); return; }
         if(param1 == "all") { this.setAll(true); return; }
         if(param1 == "none") { this.setAll(false); return; }
         if(param1 == "unsorted") { this.unsortedOnly = !this.unsortedOnly; this.scroll = 0; this.rowAt = 0; this.paint(); return; }
         if(param1 == "search") { this.searchOn = true; this.typing = "search"; this.hsb.beginText(this); this.paint(); return; }
         if(param1 == "apply") { this.apply(); return; }
         if(param1 == "setcat") { this.openCategoryMenu(); return; }
         if(param1 == "setmaker" || param1 == "settype" || param1 == "setsub")
         {
            this.barAt = param1 == "setmaker" ? 0 : (param1 == "settype" ? 1 : 2);
            this.cycle(1);
         }
      }

      override internal function onKey(param1:String):Boolean
      {
         if(param1 == "cancel")
         {
            if(this.search.length > 0 || this.typing.length > 0)
            {
               this.search = "";
               this.typing = "";
               this.searchOn = false;
               this.hsb.endText(this);
               this.paint();
               return true;
            }
            return false;
         }
         if(param1 == "up" || param1 == "down")
         {
            var n:int = this.shown().length;
            if(n > 0) { this.rowAt = (this.rowAt + (param1 == "down" ? 1 : n - 1)) % n; }
            this.paint();
            return true;
         }
         if(param1 == "left" || param1 == "right")
         {
            this.cycle(param1 == "right" ? 1 : -1);
            return true;
         }
         if(param1 == "ok" || param1 == "x")
         {
            if(this.barAt == 4) { this.apply(); return true; }
            var list:Array = this.shown();
            if(this.rowAt >= 0 && this.rowAt < list.length) { this.toggle(String(list[this.rowAt].id)); }
            return true;
         }
         if(param1 == "tab" || param1 == "tabprev")
         {
            var step:int = param1 == "tab" ? 1 : 4;
            this.barAt = (this.barAt + step) % 5;
            this.paint();
            return true;
         }
         return false;
      }

      override internal function onChar(param1:int):void
      {
         if(param1 < 32) { return; }
         var ch:String = String.fromCharCode(param1);
         if(this.typing == "maker")
         {
            if(this.customMaker.length < 64) { this.customMaker += ch; }
         }
         else if(this.typing == "category")
         {
            if(this.customCat.length < 64) { this.customCat += ch; }
         }
         else
         {
            this.typing = "search";
            this.searchOn = true;
            if(this.search.length < 48) { this.search += ch; }
         }
         this.paint();
      }

      override internal function onWheel(param1:Number, param2:Number, param3:Number):void
      {
         var n:int = this.shown().length;
         var maxScroll:int = n > POOL ? n - POOL : 0;
         this.scroll = HorizonShipBuilder.clampInt(this.scroll - int(param1),0,maxScroll);
         this.paint();
      }

      private function toggle(param1:String):void
      {
         if(this.checks[param1] == true) { delete this.checks[param1]; }
         else { this.checks[param1] = true; }
         this.paint();
      }

      private function setAll(param1:Boolean):void
      {
         var list:Array = this.shown();
         var i:int = 0;
         while(i < list.length)
         {
            var id:String = String(list[i].id);
            if(param1) { this.checks[id] = true; }
            else { delete this.checks[id]; }
            i++;
         }
         this.paint();
      }

      private function cycle(param1:int):void
      {
         if(this.barAt == 4) { this.apply(); return; }
         var makers:Array = HsbAssign.allMakers(this.hsb);
         if(this.barAt == 0) { this.makerAt = this.step(this.makerAt,makers.length + 1,param1); }
         else if(this.barAt == 1) { this.typeAt = this.step(this.typeAt,HsbAssign.TYPES.length,param1); }
         else if(this.barAt == 2) { this.subAt = this.step(this.subAt,HsbAssign.ROOMS.length,param1); }
         else
         {
            var names:Array = this.categoryNames();
            this.catAt = this.step(this.catAt,names.length,param1);
         }
         if(this.makerAt >= makers.length) { this.typing = "maker"; this.hsb.beginText(this); }
         else if(this.catAt >= 0)
         {
            var picked:Array = this.categoryNames();
            if(this.catAt < picked.length && String(picked[this.catAt]) == "Custom") { this.typing = "category"; this.hsb.beginText(this); }
         }
         this.paint();
      }

      // A setter starts at -1, which is "(no change)" and is not a list entry.
      private function step(param1:int, param2:int, param3:int):int
      {
         var at:int = param1 + 1;
         var n:int = param2 + 1;
         at = (at + param3 + n) % n;
         return at - 1;
      }

      // Purpose: apply the dirty setters to the ticked rows.
      // Inputs: the checks and the setters that are not "(no change)".
      // Outputs: one saveAssign call, then the list refreshes. At most 512 rows.
      //    Each line is built by the browser (HsbBrowser.assignLine).
      // Author: Moragar. Last modified: 2026-12-10.
      private function apply():void
      {
         var flags:String = "";
         var maker:String = "";
         var type:String = "";
         var sub:String = "";
         var cat:String = "";
         if(this.makerAt >= 0)
         {
            var makers:Array = HsbAssign.allMakers(this.hsb);
            maker = this.makerAt < makers.length ? String(makers[this.makerAt]) : this.customMaker;
            if(maker.length == 0) { this.hsb.note("ASSIGN needs a maker"); return; }
            flags += "M";
         }
         if(this.typeAt >= 0)
         {
            type = String(HsbAssign.TYPES[this.typeAt]);
            flags += "T";
            if(type != "Hab") { sub = ""; flags += "S"; }
         }
         if(this.subAt >= 0 && (this.typeAt < 0 || type == "Hab"))
         {
            sub = String(HsbAssign.ROOMS[this.subAt]);
            if(flags.indexOf("S") < 0) { flags += "S"; }
         }
         if(this.catAt >= 0)
         {
            var list:Array = this.categoryNames();
            var picked:String = this.catAt < list.length ? String(list[this.catAt]) : "Custom";
            cat = picked == "(none)" ? "" : (picked == "Custom" ? this.customCat : picked);
            flags += "C";
         }
         if(flags.length == 0) { this.hsb.note("ASSIGN no change"); return; }
         if(this.hsb.browser == null) { this.hsb.note("ASSIGN failed"); return; }
         var lines:Array = [];
         var shown:Array = this.shown();
         var i:int = 0;
         while(i < shown.length && lines.length < 512)
         {
            var r:Object = shown[i];
            if(this.checks[String(r.id)] == true)
            {
               var sentMaker:String = maker;
               if(flags.indexOf("M") < 0)
               {
                  var current:String = String(r.maker);
                  sentMaker = current == "Unsorted" ? "" : current;
               }
               lines.push(this.hsb.browser.assignLine(r,sentMaker,type,sub,cat,flags));
            }
            i++;
         }
         if(lines.length == 0) { this.hsb.note("ASSIGN none"); return; }
         var more:Boolean = false;
         i = 0;
         var ticked:int = 0;
         while(i < shown.length) { if(this.checks[String(shown[i].id)] == true) { ticked++; } i++; }
         if(ticked > 512) { more = true; }
         if(this.hsb.browser != null && this.hsb.browser.saveAssign(lines))
         {
            this.rows = this.hsb.browser.partRows();
            if(more) { this.hsb.note("ASSIGN 512 at a time"); }
            this.paint();
         }
         else { this.hsb.note("ASSIGN failed"); }
      }
   }
}
