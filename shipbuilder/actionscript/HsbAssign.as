package
{
   import flash.display.Graphics;
   import flash.text.TextField;

   // Purpose: the one-part Assign panel. The player sets a maker, a type, a hab
   //    subtype and a Horizon category for the selected part.
   // Inputs: the selected row (form id, name, maker, type, subtype, category).
   // Outputs: one assign line for the browser to save. The category only regroups
   //    Horizon's list. It does not move the part to another game tab.
   // Dependencies: HsbBox, HsbKit, HorizonShipBuilder, HsbBrowser.saveAssign.
   // The maker, type and room names are the English game names and are not translated.
   // Author: Moragar. Last modified: 2026-12-04.
   public class HsbAssign extends HsbBox
   {
      internal static const MAKERS:Array = ["Amun Dunn","Ballistic Solutions","Crimson Fleet","Deep Core","Deimos","Dogstar","HopeTech","Horizon Defense","Light Scythe","Nautilus","Nova Galactic","Panoptes","Protectorate Systems","Reladyne","Sextant","Shinigami","Slayton Aerospace","Starborn","Stroud-Eklund","Taiyo Astroneering","Trident","Vanguard","Xiang"];
      internal static const TYPES:Array = ["Hab","Cockpit","Reactor","Engine","Grav Drive","Fuel Tank","Shield","Weapon","Structural","Landing Gear","Docker","Bay","Cargo","Equipment"];
      internal static const ROOMS:Array = ["Living Quarters","Workshop","Armory","Battle Stations","Infirmary","Science Lab","Control Station","Companionway","Captain's Quarters","All-in-One","Cargo Hall","Computer Core","Mess Hall","Engineering","Storage","Brig","Cross Brace","Cross Passage","Spine","Colony Nose Cone","Frontier","Ballroom"];

      private var hsb:HorizonShipBuilder;
      private var row:Object;
      private var makerAt:int = 0;
      private var typeAt:int = 0;
      private var subAt:int = 0;
      private var catAt:int = -1;
      private var customMaker:String = "";
      private var customCat:String = "";
      private var typing:String = "";
      private var focusId:String = "maker";

      public function HsbAssign(param1:HsbKit, param2:HorizonShipBuilder, param3:Object)
      {
         super(param1,"HsbAssign");
         this.hsb = param2;
         this.row = param3;
         this.makerAt = HsbAssign.indexOf(MAKERS,String(param3.maker));
         if(this.makerAt < 0)
         {
            this.makerAt = MAKERS.length;
            var current:String = String(param3.maker);
            this.customMaker = current == "Unsorted" ? "" : current;
         }
         this.typeAt = HsbAssign.indexOf(TYPES,String(param3.partType));
         if(this.typeAt < 0) { this.typeAt = 0; }
         this.subAt = HsbAssign.indexOf(ROOMS,String(param3.subtype));
         if(this.subAt < 0) { this.subAt = 0; }
         var cat:String = param3.category != null ? String(param3.category) : "";
         this.catAt = cat.length == 0 ? -1 : HsbAssign.indexOf(HsbAssign.catList(),cat);
         if(cat.length > 0 && this.catAt < 0)
         {
            this.catAt = HsbAssign.catList().length;
            this.customCat = cat;
         }
         this.lightDismiss = false;
         this.modal = true;
      }

      // Purpose: open the panel for one selected part.
      // Inputs: kit, builder, the selected row. Outputs: the open panel.
      internal static function open(param1:HsbKit, param2:HorizonShipBuilder, param3:Object):HsbAssign
      {
         var box:HsbAssign = new HsbAssign(param1,param2,param3);
         box.paint();
         param2.openPop(box);
         return box;
      }

      private static function indexOf(param1:Array, param2:String):int
      {
         var i:int = 0;
         while(i < param1.length)
         {
            if(String(param1[i]) == param2) { return i; }
            i++;
         }
         return -1;
      }

      private static function catList():Array
      {
         return TYPES.concat(ROOMS);
      }

      private function makerText():String
      {
         if(this.makerAt >= MAKERS.length) { return this.customMaker.length > 0 ? this.customMaker : "Custom"; }
         return String(MAKERS[this.makerAt]);
      }

      private function catText():String
      {
         if(this.catAt < 0) { return "(none)"; }
         var list:Array = HsbAssign.catList();
         if(this.catAt >= list.length) { return this.customCat.length > 0 ? this.customCat : "Custom"; }
         return String(list[this.catAt]);
      }

      private function fields():Array
      {
         var out:Array = ["maker","type"];
         if(String(TYPES[this.typeAt]) == "Hab") { out.push("subtype"); }
         out.push("category");
         if(this.makerAt >= MAKERS.length || this.catAt >= HsbAssign.catList().length) { out.push("custom"); }
         out.push("save");
         out.push("cancel");
         return out;
      }

      override internal function paint():void
      {
         this.wipe();
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var w:Number = 440;
         var pad:Number = 18;
         var y:Number = 16;
         k.card(g,0,0,w,360,10);
         var title:TextField = k.text(16,HsbKit.TEXT,true);
         k.putCaps(title,"$HSB Assign","ASSIGN");
         this.add(title,pad,y);
         y += 28;
         var name:TextField = k.text(13,HsbKit.MUTED);
         k.put(name,String(this.row.name));
         k.fit(name,w - pad * 2);
         this.add(name,pad,y);
         y += 24;
         y = this.rowOf(g,w,pad,y,"maker","$HSB Maker","Maker",this.makerText());
         y = this.rowOf(g,w,pad,y,"type","$HSB Type","Type",String(TYPES[this.typeAt]));
         if(String(TYPES[this.typeAt]) == "Hab") { y = this.rowOf(g,w,pad,y,"subtype","$HSB Hab subtype","Hab subtype",String(ROOMS[this.subAt])); }
         y = this.rowOf(g,w,pad,y,"category","$HSB Move to category","Move to category",this.catText());
         if(this.makerAt >= MAKERS.length || this.catAt >= HsbAssign.catList().length)
         {
            var custom:String = this.typing == "category" ? this.customCat : this.customMaker;
            y = this.rowOf(g,w,pad,y,"custom","$HSB Custom","Custom",custom.length > 0 ? custom : "...");
         }
         var note:TextField = k.text(12,HsbKit.MUTED);
         note.multiline = true;
         note.wordWrap = true;
         note.width = w - pad * 2;
         k.putCaps(note,"$HSB Category note","This groups the part in Horizon's list. It stays on the game's tab.");
         note.height = note.textHeight + 6;
         this.add(note,pad,y);
         y += note.height + 8;
         var saveT:TextField = k.text(14,HsbKit.TEXT,true);
         k.putCaps(saveT,"$HSB Save","SAVE");
         k.fit(saveT);
         this.add(saveT,pad,y);
         this.hit(pad - 4,y - 2,saveT.width + 16,saveT.height + 6,"save");
         var cancelT:TextField = k.text(14,HsbKit.MUTED,true);
         k.putCaps(cancelT,"$HSB Cancel","CANCEL");
         k.fit(cancelT);
         this.add(cancelT,pad + saveT.width + 24,y);
         this.hit(pad + saveT.width + 20,y - 2,cancelT.width + 16,cancelT.height + 6,"cancel");
         y += 28;
         this.graphics.clear();
         k.card(this.graphics,0,0,w,y + 8,10);
         this.boxW = w;
         this.boxH = y + 8;
         this.drawFocus();
      }

      private function rowOf(param1:Graphics, param2:Number, param3:Number, param4:Number, param5:String, param6:String, param7:String, param8:String):Number
      {
         var k:HsbKit = this.kit;
         var on:Boolean = this.focusId == param5;
         if(on) { k.fill(param1,param3 - 6,param4 - 2,param2 - param3 * 2 + 12,26,6,0x1A2128,1); }
         var lab:TextField = k.text(13,HsbKit.LABEL);
         k.putCaps(lab,param6,param7);
         k.fit(lab,140);
         this.add(lab,param3,param4);
         var val:TextField = k.text(13,on ? k.accent : HsbKit.TEXT);
         k.put(val,param8);
         k.fit(val,param2 - param3 * 2 - 150);
         this.add(val,param3 + 150,param4);
         this.hit(param3 - 6,param4 - 2,param2 - param3 * 2 + 12,26,param5);
         return param4 + 30;
      }

      override internal function onAct(param1:String, param2:*):void
      {
         if(param1 == "save") { this.save(); return; }
         if(param1 == "cancel") { this.hsb.closePop(this,false); return; }
         this.focusId = param1;
         if(param1 == "custom") { this.beginCustom(); }
         this.paint();
      }

      override internal function onKey(param1:String):Boolean
      {
         if(param1 == "cancel")
         {
            if(this.typing.length > 0)
            {
               if(this.typing == "category") { this.customCat = ""; }
               else { this.customMaker = ""; }
               this.typing = "";
               this.hsb.endText(this);
               this.paint();
               return true;
            }
            return false;
         }
         if(param1 == "ok")
         {
            if(this.focusId == "cancel") { this.hsb.closePop(this,false); }
            else { this.save(); }
            return true;
         }
         if(param1 == "up" || param1 == "down")
         {
            var list:Array = this.fields();
            var at:int = HsbAssign.indexOf(list,this.focusId);
            if(at < 0) { at = 0; }
            at = (at + (param1 == "down" ? 1 : list.length - 1)) % list.length;
            this.focusId = String(list[at]);
            if(this.focusId == "custom") { this.beginCustom(); }
            else if(this.typing.length > 0) { this.typing = ""; this.hsb.endText(this); }
            this.paint();
            return true;
         }
         if(param1 == "left" || param1 == "right")
         {
            this.cycle(param1 == "right" ? 1 : -1);
            return true;
         }
         return false;
      }

      override internal function onChar(param1:int):void
      {
         if(this.typing.length == 0 || param1 < 32) { return; }
         var ch:String = String.fromCharCode(param1);
         if(ch == "\t") { return; }
         if(this.typing == "category")
         {
            if(this.customCat.length < 64) { this.customCat += ch; }
         }
         else if(this.customMaker.length < 64) { this.customMaker += ch; }
         this.paint();
      }

      private function beginCustom():void
      {
         this.typing = this.catAt >= HsbAssign.catList().length && this.focusId == "custom" && this.makerAt < MAKERS.length ? "category" : (this.makerAt >= MAKERS.length ? "maker" : "category");
         this.hsb.beginText(this);
      }

      private function cycle(param1:int):void
      {
         var n:int = 0;
         if(this.focusId == "maker")
         {
            n = MAKERS.length + 1;
            this.makerAt = (this.makerAt + param1 + n) % n;
            if(this.makerAt >= MAKERS.length) { this.focusId = "custom"; this.beginCustom(); }
         }
         else if(this.focusId == "type")
         {
            n = TYPES.length;
            this.typeAt = (this.typeAt + param1 + n) % n;
            if(String(TYPES[this.typeAt]) != "Hab") { this.subAt = 0; }
         }
         else if(this.focusId == "subtype")
         {
            n = ROOMS.length;
            this.subAt = (this.subAt + param1 + n) % n;
         }
         else if(this.focusId == "category")
         {
            n = HsbAssign.catList().length + 2;
            var at:int = this.catAt + 1;
            at = (at + param1 + n) % n;
            this.catAt = at - 1;
            if(this.catAt >= HsbAssign.catList().length) { this.focusId = "custom"; this.beginCustom(); }
         }
         this.paint();
      }

      // Purpose: send this one part. Every field is written, so a cleared category
      //    stays cleared. Changing the type off Hab clears the subtype.
      private function save():void
      {
         var maker:String = this.makerAt >= MAKERS.length ? this.customMaker : String(MAKERS[this.makerAt]);
         if(maker.length == 0 || maker == "Unsorted") { this.hsb.note("ASSIGN needs a maker"); return; }
         var type:String = String(TYPES[this.typeAt]);
         var sub:String = type == "Hab" ? String(ROOMS[this.subAt]) : "";
         var list:Array = HsbAssign.catList();
         var cat:String = "";
         if(this.catAt >= 0 && this.catAt < list.length) { cat = String(list[this.catAt]); }
         else if(this.catAt >= list.length) { cat = this.customCat; }
         var name:String = String(this.row.name).split("\t").join(" ").split("\n").join(" ");
         if(name.length > 96) { name = name.substring(0,96); }
         var line:String = String(this.row.id) + "\t" + maker + "\t" + type + "\t" + sub + "\t" + cat + "\t" + name + "\tMTSC";
         if(this.hsb.browser != null && this.hsb.browser.saveAssign([line])) { this.hsb.closePop(this,true); }
         else { this.hsb.note("ASSIGN failed"); }
      }
   }
}
