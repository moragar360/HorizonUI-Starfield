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
   // Author: Moragar. Last modified: 2026-12-06.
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
         this.applyRow(param3);
         this.lightDismiss = false;
         this.modal = true;
      }

      // Purpose: open the panel for one selected part.
      // Inputs: kit, builder, the selected row. Outputs: the open panel.
      internal static function open(param1:HsbKit, param2:HorizonShipBuilder, param3:Object):HsbAssign
      {
         var box:HsbAssign = new HsbAssign(param1,param2,param3);
         box.syncCategory();
         box.paint();
         param2.openPop(box);
         return box;
      }

      // Purpose: every maker the menus offer. Inputs: the builder. Outputs: the
      //    shipped makers, then the player's own (makers_user.json, read through
      //    the plugin). Dependencies: HsbBrowser.customMakerNames.
      // Author: Moragar. Last modified: 2026-12-07.
      internal static function allMakers(param1:HorizonShipBuilder):Array
      {
         var own:Array = param1 != null && param1.browser != null ? param1.browser.customMakerNames() : [];
         return MAKERS.concat(own);
      }

      private function makerList():Array
      {
         return HsbAssign.allMakers(this.hsb);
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

      // Game tabs and custom categories. The old type and room names remain
      // when the menu has not been learned yet.
      private function categories():Array
      {
         var out:Array = ["(none)"];
         var browser:HsbBrowser = this.hsb.browser;
         var names:Array = browser != null ? browser.categoryChoices() : HsbAssign.catList();
         var i:int = 0;
         while(i < names.length)
         {
            var name:String = String(names[i]);
            if(name.length > 0 && out.indexOf(name) < 0) { out.push(name); }
            i++;
         }
         out.push("Custom");
         return out;
      }

      // Purpose: menu rows for every game tab and every custom category.
      // Inputs: the choice list, the custom names, and the selected index.
      // Outputs: rows for HsbDialog. A group label sits in front of the custom
      //    names. The dialog pages the rows; this does not stop at 24.
      // Dependencies: none. Author: Moragar. Last modified: 2026-12-06.
      internal static function menuRows(param1:Array, param2:Array, param3:int):Array
      {
         var items:Array = [];
         var marked:Boolean = false;
         var i:int = 0;
         while(i < param1.length)
         {
            var name:String = String(param1[i]);
            var custom:Boolean = name == "Custom" || (param2 != null && param2.indexOf(name) >= 0);
            if(custom && !marked)
            {
               items.push({"label":"CUSTOM CATEGORIES","id":"label","dim":true});
               marked = true;
            }
            items.push({"label":name,"id":"cat","data":i,"on":i == param3});
            i++;
         }
         return items;
      }

      private function makerText():String
      {
         var list:Array = this.makerList();
         if(this.makerAt >= 0 && this.makerAt < list.length) { return String(list[this.makerAt]); }
         return this.customMaker.length > 0 ? this.customMaker : "(none)";
      }

      private function catText():String
      {
         var list:Array = this.categories();
         if(this.catAt < 0 || this.catAt >= list.length) { return "(none)"; }
         if(String(list[this.catAt]) == "Custom") { return this.customCat.length > 0 ? this.customCat : "Custom"; }
         return String(list[this.catAt]);
      }

      private function fields():Array
      {
         var out:Array = ["maker","type"];
         if(this.typeAt >= 0 && this.typeAt < TYPES.length && String(TYPES[this.typeAt]) == "Hab") { out.push("subtype"); }
         out.push("category");
         var cats:Array = this.categories();
         if(this.catAt >= 0 && this.catAt < cats.length && String(cats[this.catAt]) == "Custom") { out.push("custom"); }
         out.push("clear");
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
         y = this.rowOf(g,w,pad,y,"type","$HSB Type","Type",this.typeAt >= 0 && this.typeAt < TYPES.length ? String(TYPES[this.typeAt]) : "(none)");
         if(this.typeAt >= 0 && String(TYPES[this.typeAt]) == "Hab") { y = this.rowOf(g,w,pad,y,"subtype","$HSB Hab subtype","Hab subtype",this.subAt >= 0 && this.subAt < ROOMS.length ? String(ROOMS[this.subAt]) : "(none)"); }
         y = this.rowOf(g,w,pad,y,"category","$HSB Move to category","Move to category",this.catText());
         if(this.customCategory())
         {
            var custom:String = this.customCat;
            y = this.rowOf(g,w,pad,y,"custom","$HSB Custom","Custom",custom.length > 0 ? custom : "...");
         }
         var note:TextField = k.text(13,HsbKit.MUTED);
         note.multiline = true;
         note.wordWrap = true;
         note.width = w - pad * 2;
         k.putCaps(note,"$HSB Category note","This groups the part in Horizon's list. It stays on the game's tab.");
         note.height = note.textHeight + 6;
         this.add(note,pad,y);
         y += note.height + 8;
         var clearT:TextField = k.text(13,HsbKit.LABEL,true);
         k.putCaps(clearT,"$HSB Reset","RESET");
         k.fit(clearT);
         this.add(clearT,w - pad - clearT.width,y);
         this.hit(w - pad - clearT.width - 4,y - 2,clearT.width + 8,clearT.height + 6,"clear");
         y += clearT.height + 6;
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
         if(param1 == "category") { this.openCategoryMenu(); return; }
         if(param1 == "maker" || param1 == "type" || param1 == "subtype") { this.openFieldMenu(param1); return; }
         if(param1 == "clear") { this.clearPart(); return; }
         if(param1 == "custom") { this.beginCustom(); }
         this.paint();
      }

      // Purpose: a menu for maker, type, or hab subtype.
      // Inputs: which field. Outputs: the choice, saved on the user file.
      //    Maker can be a typed custom name. Reset restores the shipped values.
      // Dependencies: HsbDialog.menu. Author: Moragar. Last modified: 2026-12-06.
      private function openFieldMenu(param1:String):void
      {
         var list:Array = param1 == "maker" ? this.makerList() : (param1 == "type" ? ["(none)"].concat(TYPES) : ["(none)"].concat(ROOMS));
         var current:int = param1 == "maker" ? this.makerAt : (param1 == "type" ? this.typeAt + 1 : this.subAt + 1);
         var items:Array = param1 == "maker" ? HsbAssign.makerRows(list,current) : [];
         var i:int = 0;
         // No count cap: the menu scrolls.
         while(param1 != "maker" && i < list.length)
         {
            items.push({"label":String(list[i]),"id":param1,"data":i,"on":i == current});
            i++;
         }
         var self:HsbAssign = this;
         var menu:HsbDialog = HsbDialog.menu(this.kit,this.hsb,param1 == "maker" ? "MAKER" : (param1 == "type" ? "TYPE" : "HAB SUBTYPE"),items,function(param2:String, param3:*):void
         {
            if(param2 == "newmaker") { self.askMaker("new",""); return; }
            if(param2 == "renamemaker") { self.askMaker("rename",String(param3)); return; }
            if(param2 == "deletemaker") { self.askDeleteMaker(String(param3)); return; }
            var at:int = int(param3);
            if(param1 == "maker")
            {
               self.makerAt = at;
            }
            else if(param1 == "type")
            {
               self.typeAt = at - 1;
               if(self.typeAt < 0 || String(TYPES[self.typeAt]) != "Hab") { self.subAt = -1; }
            }
            else { self.subAt = at - 1; }
            self.write(false);
         });
         menu.anchorX = this.x;
         menu.anchorY = this.y + 80;
         this.hsb.openPop(menu);
      }

      // Purpose: the maker menu rows. Inputs: every maker (shipped first) and the
      //    current index. Outputs: shipped rows, a YOUR MAKERS label and the
      //    player's rows, then New maker, and Rename and Delete for the player's
      //    maker that is picked now. Dependencies: MAKERS.
      // Author: Moragar. Last modified: 2026-12-07.
      internal static function makerRows(param1:Array, param2:int):Array
      {
         var items:Array = [];
         var i:int = 0;
         while(i < param1.length)
         {
            if(i == MAKERS.length) { items.push({"label":"YOUR MAKERS","id":"label","dim":true}); }
            items.push({"label":String(param1[i]),"id":"maker","data":i,"on":i == param2});
            i++;
         }
         items.push({"label":"New maker\u2026","id":"newmaker","data":"","accent":true});
         if(param2 >= MAKERS.length && param2 < param1.length)
         {
            var own:String = String(param1[param2]);
            items.push({"label":"Rename " + own + "\u2026","id":"renamemaker","data":own,"accent":true});
            items.push({"label":"Delete " + own,"id":"deletemaker","data":own,"accent":true});
         }
         return items;
      }

      // Purpose: the centered New maker / Rename maker dialog. Enter keeps the
      //    name, Esc cancels. Inputs: "new" or "rename" and the old name.
      // Outputs: the name stored through the browser and picked for this part.
      // Dependencies: HsbDialog.askName, HsbBrowser.addMaker, renameMaker.
      // Author: Moragar. Last modified: 2026-12-07.
      private function askMaker(param1:String, param2:String):void
      {
         var self:HsbAssign = this;
         var browser:HsbBrowser = this.hsb.browser;
         if(browser == null) { return; }
         HsbDialog.askName(this.kit,this.hsb,param1 == "rename" ? "Rename maker" : "New maker",function(param3:String):void
         {
            var stored:String = param1 == "rename" ? browser.renameMaker(param2,param3) : browser.addMaker(param3);
            if(stored.length == 0) { self.hsb.note("MAKERS name not stored"); self.paint(); return; }
            if(param1 == "rename" && String(self.row.maker) == param2) { self.row.maker = stored; }
            self.makerAt = HsbAssign.indexOf(self.makerList(),stored);
            self.focusId = "maker";
            if(param1 == "rename") { self.paint(); return; }
            self.write(false);
         },param1 == "rename" ? param2 : "");
      }

      // Purpose: ask, then take one of the player's makers off the list.
      // Inputs: the name. Outputs: the list without it. Parts keep the maker text
      //    they were saved with. Dependencies: HsbDialog.confirm, deleteMaker.
      // Author: Moragar. Last modified: 2026-12-07.
      private function askDeleteMaker(param1:String):void
      {
         var self:HsbAssign = this;
         var browser:HsbBrowser = this.hsb.browser;
         if(browser == null) { return; }
         HsbDialog.confirm(this.kit,this.hsb,"Delete maker?",param1,["It leaves the maker list.","Parts keep this maker until you assign another."],"Delete",function(param2:Boolean):void
         {
            if(!param2) { return; }
            // The shown maker stays this part's maker, as text when it left the list.
            var shown:String = self.makerText();
            browser.deleteMaker(param1);
            self.makerAt = HsbAssign.indexOf(self.makerList(),shown);
            self.customMaker = self.makerAt < 0 && shown != "(none)" ? shown : "";
            self.paint();
         });
      }

      // Purpose: put maker, type, hab subtype and category back to the shipped part.
      // Inputs: the selected part. Outputs: one reset line. The user override for
      //    all four fields is removed. The list then shows the shipped values,
      //    or the open tab when the shipped list did not name the part.
      // Dependencies: saveAssign. The file write waits for the job tick.
      // Author: Moragar. Last modified: 2026-12-06.
      private function clearPart():void
      {
         var name:String = String(this.row.name).split("\t").join(" ").split("\n").join(" ");
         if(name.length > 96) { name = name.substring(0,96); }
         var line:String = String(this.row.id) + "\t\t\t\t\t" + name + "\tR";
         if(this.hsb.browser != null && this.hsb.browser.saveAssign([line]))
         {
            this.applyRow(this.row);
            this.paint();
         }
         else { this.hsb.note("ASSIGN reset failed"); }
      }

      // Purpose: a category menu of game tabs and custom categories.
      // Inputs: the learned names. Outputs: the chosen category, saved to the
      //    user file. The shipped maker list is not written.
      // Dependencies: HsbDialog.menu, HsbBrowser.categoryChoices.
      // Author: Moragar. Last modified: 2026-12-06.
      private function openCategoryMenu():void
      {
         var list:Array = this.categories();
         var browser:HsbBrowser = this.hsb.browser;
         var customs:Array = browser != null ? browser.customCategoryNames() : [];
         var items:Array = HsbAssign.menuRows(list,customs,this.catAt);
         var self:HsbAssign = this;
         var menu:HsbDialog = HsbDialog.menu(this.kit,this.hsb,"MOVE TO CATEGORY",items,function(param1:String, param2:*):void
         {
            var at:int = int(param2);
            self.catAt = at <= 0 ? -1 : at;
            if(at >= 0 && String(list[at]) == "Custom") { self.focusId = "custom"; self.typing = "category"; self.beginCustom(); self.paint(); return; }
            self.write(false);
         });
         menu.anchorX = this.x;
         menu.anchorY = this.y + 80;
         this.hsb.openPop(menu);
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
         if(this.typing == "category" && this.customCat.length < 64) { this.customCat += ch; }
         this.paint();
      }

      private function customCategory():Boolean
      {
         var list:Array = this.categories();
         return this.catAt >= 0 && this.catAt < list.length && String(list[this.catAt]) == "Custom";
      }

      private function beginCustom():void
      {
         if(!this.customCategory()) { return; }
         this.typing = "category";
         this.hsb.beginText(this);
      }

      private function cycle(param1:int):void
      {
         var n:int = 0;
         if(this.focusId == "maker")
         {
            n = this.makerList().length;
            var makerPick:int = this.makerAt < 0 ? (param1 > 0 ? 0 : n - 1) : (this.makerAt + param1 + n) % n;
            this.makerAt = makerPick;
         }
         else if(this.focusId == "type")
         {
            // Index 0 is (none). The menu and the keys share that choice.
            n = TYPES.length + 1;
            var typePick:int = (this.typeAt + 1 + param1 + n) % n;
            this.typeAt = typePick - 1;
            if(this.typeAt < 0 || String(TYPES[this.typeAt]) != "Hab") { this.subAt = -1; }
         }
         else if(this.focusId == "subtype")
         {
            n = ROOMS.length + 1;
            var subPick:int = (this.subAt + 1 + param1 + n) % n;
            this.subAt = subPick - 1;
         }
         else if(this.focusId == "category")
         {
            var list:Array = this.categories();
            n = list.length;
            var at:int = this.catAt < 0 ? 0 : this.catAt;
            at = (at + param1 + n) % n;
            this.catAt = String(list[at]) == "(none)" ? -1 : at;
            if(at >= 0 && String(list[at]) == "Custom") { this.focusId = "custom"; this.beginCustom(); }
         }
         this.paint();
      }

      // Purpose: send this one part. Every field is written, so a cleared category
      //    stays cleared. Changing the type off Hab clears the subtype.
      // The row's category may be a game tab, which is not in the old type list.
      // Purpose: show the row's current maker, type, subtype and category.
      // Inputs: the part row after a save or a reset. Outputs: the field indexes.
      // Dependencies: syncCategory. Author: Moragar. Last modified: 2026-12-06.
      private function applyRow(param1:Object):void
      {
         this.row = param1;
         var maker:String = param1.maker != null ? String(param1.maker) : "";
         // A maker that is on neither list (an older typed name, or one taken off
         // the list) is kept as text, and Save keeps it until another is picked.
         this.makerAt = HsbAssign.indexOf(this.makerList(),maker);
         this.customMaker = this.makerAt < 0 ? maker : "";
         this.typeAt = HsbAssign.indexOf(TYPES,param1.partType != null ? String(param1.partType) : "");
         this.subAt = HsbAssign.indexOf(ROOMS,param1.subtype != null ? String(param1.subtype) : "");
         this.syncCategory();
      }

      private function syncCategory():void
      {
         var cat:String = this.row.category != null ? String(this.row.category) : "";
         if(cat.length == 0) { this.catAt = -1; this.customCat = ""; return; }
         var list:Array = this.categories();
         var at:int = HsbAssign.indexOf(list,cat);
         if(at < 0)
         {
            this.customCat = cat;
            at = HsbAssign.indexOf(list,"Custom");
         }
         this.catAt = at;
      }

      private function chosenCategory():String
      {
         var list:Array = this.categories();
         if(this.catAt < 0 || this.catAt >= list.length) { return ""; }
         if(String(list[this.catAt]) == "(none)") { return ""; }
         if(String(list[this.catAt]) == "Custom") { return this.customCat; }
         return String(list[this.catAt]);
      }

      // Purpose: write this part's maker, type, subtype and category.
      // Inputs: closeAfter, true from Save. Outputs: the user override.
      //    An empty category stays cleared. Dependencies: saveAssign.
      // Author: Moragar. Last modified: 2026-12-06.
      private function write(param1:Boolean):void
      {
         var makers:Array = this.makerList();
         var maker:String = this.makerAt >= 0 && this.makerAt < makers.length ? String(makers[this.makerAt]) : this.customMaker;
         if(maker.length == 0 || maker == "Unsorted") { this.hsb.note("ASSIGN needs a maker"); return; }
         var type:String = this.typeAt >= 0 && this.typeAt < TYPES.length ? String(TYPES[this.typeAt]) : "";
         var sub:String = type == "Hab" && this.subAt >= 0 && this.subAt < ROOMS.length ? String(ROOMS[this.subAt]) : "";
         var cat:String = this.chosenCategory();
         var name:String = String(this.row.name).split("\t").join(" ").split("\n").join(" ");
         if(name.length > 96) { name = name.substring(0,96); }
         var line:String = String(this.row.id) + "\t" + maker + "\t" + type + "\t" + sub + "\t" + cat + "\t" + name + "\tMTSC";
         if(this.hsb.browser != null && this.hsb.browser.saveAssign([line]))
         {
            if(param1) { this.hsb.closePop(this,true); }
            else { this.paint(); }
         }
         else { this.hsb.note("ASSIGN failed"); }
      }

      private function save():void
      {
         this.write(true);
      }
   }
}
