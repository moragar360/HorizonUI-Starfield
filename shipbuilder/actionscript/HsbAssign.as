package
{
   import flash.display.Graphics;
   import flash.text.TextField;

   // Purpose: the one-part Assign panel. The player sets a maker, a type, a tag
   //    (picked from the tags already in use, or typed) and a Horizon category for
   //    the selected part.
   // Inputs: the selected row (form id, name, maker, type, tag, category).
   // Outputs: one assign line for the browser to save. The category moves the part
   //    in Horizon's list and Find. The game still places it from its own tab.
   //    The tag is stored in the subtype field, which a pill can match. The Tag row
   //    is a dropdown like Maker and Type: the tags in use, then Custom..., which
   //    shows the text field under the row. Only that field, while it is shown and
   //    typed in, takes characters; the dropdown takes keys only while it is open.
   //    A save the plugin did not store keeps the panel open and says why in the
   //    panel. Cancel always closes it. Esc closes it too, except while a field is
   //    being typed in: the first Esc puts that field back and ends the typing, and
   //    the next Esc closes the panel.
   // Dependencies: HsbBox, HsbKit, HorizonShipBuilder, HsbBrowser.saveAssign and
   //    assignFailText.
   // The maker, type and room names are the English game names and are not translated.
   // Author: Moragar. Last modified: 2026-12-10.
   public class HsbAssign extends HsbBox
   {
      internal static const MAKERS:Array = ["Amun Dunn","Ballistic Solutions","Crimson Fleet","Deep Core","Deimos","Dogstar","HopeTech","Horizon Defense","Light Scythe","Nautilus","Nova Galactic","Panoptes","Protectorate Systems","Reladyne","Sextant","Shinigami","Slayton Aerospace","Starborn","Stroud-Eklund","Taiyo Astroneering","Trident","Vanguard","Xiang"];
      internal static const TYPES:Array = ["Hab","Cockpit","Reactor","Engine","Grav Drive","Fuel Tank","Shield","Weapon","Structural","Landing Gear","Docker","Bay","Cargo","Equipment"];
      internal static const ROOMS:Array = ["Living Quarters","Workshop","Armory","Battle Stations","Infirmary","Science Lab","Control Station","Companionway","Captain's Quarters","All-in-One","Cargo Hall","Computer Core","Mess Hall","Engineering","Storage","Brig","Cross Brace","Cross Passage","Spine","Colony Nose Cone","Frontier","Ballroom"];

      private var hsb:HorizonShipBuilder;
      private var row:Object;
      private var makerAt:int = 0;
      private var typeAt:int = 0;
      // The part's own type when it is not one of TYPES: the label of a tab a mod
      // added ("Connectors"), or a type typed into the user file. "" otherwise.
      private var ownType:String = "";
      // The part's tag (stored as its subtype) and the typing caret.
      private var tagText:String = "";
      private var caret:int = 0;
      // True after Custom... was picked in the Tag dropdown: the text field under the
      // Tag row is shown. False shows the dropdown row alone.
      private var tagCustom:Boolean = false;
      // The dropdown's first and last rows. The last one opens the text field.
      private static const TAG_NONE:String = "(none)";
      private static const TAG_CUSTOM:String = "Custom\u2026";
      private var catAt:int = -1;
      private var customMaker:String = "";
      private var customCat:String = "";
      private var typing:String = "";
      private var focusId:String = "maker";
      // The category choices, read once when the panel opens. The category is kept as
      // an index into this list; the browser's list changes with the game's category
      // ring, and a list read again at Save could name another category at that index.
      private var catChoices:Array = null;
      // Why the last save was not stored, as a sentence; "" after a save that worked.
      private var failText:String = "";

      public function HsbAssign(param1:HsbKit, param2:HorizonShipBuilder, param3:Object)
      {
         super(param1,"HsbAssign");
         this.hsb = param2;
         this.applyRow(param3);
         this.lightDismiss = false;
         this.modal = true;
      }

      // Purpose: open the panel for one selected part.
      // Inputs: kit, builder, the selected row. Outputs: the panel asked for; it is
      //    built and opened on the next settle frame, not inside the press or the menu
      //    pick that asked (HorizonShipBuilder.later).
      // Dependencies: HorizonShipBuilder.later and openPop.
      // Author: Moragar. Last modified: 2026-12-10.
      internal static function open(param1:HsbKit, param2:HorizonShipBuilder, param3:Object):void
      {
         param2.later(function():void
         {
            var box:HsbAssign = new HsbAssign(param1,param2,param3);
            box.syncCategory();
            box.paint();
            param2.openPop(box);
         });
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

      // Purpose: the types the panel offers. Inputs: none. Outputs: TYPES, and the
      //    part's own type after them when it is not one of those, so a part on a tab
      //    a mod added keeps its type when another field is saved.
      // Dependencies: TYPES, ownType. Author: Moragar. Last modified: 2026-12-08.
      private function typeList():Array
      {
         return this.ownType.length > 0 ? TYPES.concat([this.ownType]) : TYPES;
      }

      private function typeText():String
      {
         var list:Array = this.typeList();
         return this.typeAt >= 0 && this.typeAt < list.length ? String(list[this.typeAt]) : "";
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
         if(this.catChoices != null) { return this.catChoices; }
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
         this.catChoices = out;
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
         var out:Array = ["maker","type","tag"];
         if(this.tagCustom) { out.push("tagtext"); }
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
         // A part the card named and no single list row stands for (several parts
         // of one name, or a part saved under its name): what a save here does.
         if(this.row.assignNote != null)
         {
            var about:TextField = k.text(13,HsbKit.MUTED);
            about.multiline = true;
            about.wordWrap = true;
            about.width = w - pad * 2;
            k.put(about,String(this.row.assignNote));
            about.height = about.textHeight + 6;
            this.add(about,pad,y - 4);
            y += Math.ceil(about.height);
         }
         y = this.rowOf(g,w,pad,y,"maker","$HSB Maker","Maker",this.makerText());
         y = this.rowOf(g,w,pad,y,"type","$HSB Type","Type",this.typeText().length > 0 ? this.typeText() : "(none)");
         y = this.rowOf(g,w,pad,y,"tag","$HSB Tag","Tag",this.tagShown());
         if(this.tagCustom)
         {
            y = this.inputRow(g,w,pad,y,"tagtext","$HSB Custom tag","Custom tag",this.tagText,"Type a tag",this.typing == "tag");
         }
         y = this.rowOf(g,w,pad,y,"category","$HSB Move to category","Move to category",this.catText());
         if(this.customCategory())
         {
            y = this.inputRow(g,w,pad,y,"custom","$HSB Custom","Custom",this.customCat,"Type a category name",this.typing == "category");
         }
         var note:TextField = k.text(13,HsbKit.MUTED);
         note.multiline = true;
         note.wordWrap = true;
         note.width = w - pad * 2;
         k.putCaps(note,"$HSB Category note","The part moves to this category in Horizon's list and Find. The game places it from its own tab.");
         note.height = note.textHeight + 6;
         this.add(note,pad,y);
         y += note.height + 8;
         if(this.failText.length > 0)
         {
            // The save did not go through: the reason, in the attention color.
            var fail:TextField = k.text(13,HsbKit.ORANGE,true);
            fail.multiline = true;
            fail.wordWrap = true;
            fail.width = w - pad * 2;
            k.put(fail,this.failText);
            fail.height = fail.textHeight + 6;
            this.add(fail,pad,y);
            y += fail.height + 8;
         }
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

      // Purpose: one text field row: a dark box, the text or a dim placeholder, and a
      //    caret bar at the typing position while it is being typed in.
      // Inputs: graphics, width, padding, y, field id, label key and text, the value,
      //    the placeholder, and true while typing. Outputs: the next row's y.
      // Dependencies: HsbKit. Nothing blinks, so nothing runs per frame.
      // Author: Moragar. Last modified: 2026-12-07.
      private function inputRow(param1:Graphics, param2:Number, param3:Number, param4:Number, param5:String, param6:String, param7:String, param8:String, param9:String, param10:Boolean):Number
      {
         var k:HsbKit = this.kit;
         var on:Boolean = this.focusId == param5;
         var lab:TextField = k.text(13,HsbKit.LABEL);
         k.putCaps(lab,param6,param7);
         k.fit(lab,140);
         this.add(lab,param3,param4);
         var bx:Number = param3 + 146;
         var bw:Number = param2 - param3 * 2 - 146;
         k.fill(param1,bx,param4 - 3,bw,24,5,0x12181E,1);
         k.outline(param1,bx,param4 - 3,bw,24,5,on ? k.accent : HsbKit.EDGE_HI,1);
         var val:TextField = k.text(13,param8.length > 0 ? HsbKit.TEXT : HsbKit.DIM);
         k.put(val,param8.length > 0 ? param8 : param9);
         k.fit(val,bw - 12);
         this.add(val,bx + 6,param4 - 1);
         if(param10)
         {
            var at:int = Math.max(0,Math.min(this.caret,param8.length));
            var cx:Number = bx + 6 + 2;
            if(at > 0)
            {
               var part:TextField = k.text(13,HsbKit.TEXT);
               k.put(part,param8.substring(0,at));
               cx = bx + 6 + 2 + part.textWidth;
            }
            k.fill(param1,Math.min(cx,bx + bw - 4),param4,2,17,0,k.accent,1);
         }
         this.hit(param3 - 6,param4 - 2,param2 - param3 * 2 + 12,26,param5);
         return param4 + 30;
      }

      override internal function onAct(param1:String, param2:*):void
      {
         if(param1 == "save") { this.save(); return; }
         if(param1 == "cancel") { this.hsb.closePop(this,false); return; }
         this.focusId = param1;
         if(param1 == "category") { this.endTyping(); this.openCategoryMenu(); return; }
         if(param1 == "maker" || param1 == "type") { this.endTyping(); this.openFieldMenu(param1); return; }
         if(param1 == "clear") { this.clearPart(); return; }
         if(param1 == "tag") { this.endTyping(); this.openTagMenu(false); return; }
         if(param1 == "custom") { this.beginCustom(); }
         if(param1 == "tagtext") { this.beginTag(); }
         this.paint();
      }

      // Purpose: the tags the dropdown offers.
      // Inputs: the tags in use (HsbBrowser.tagNames: distinct, sorted) and the tag
      //    this part has now. Outputs: each tag once, compared without case, sorted
      //    without case; the part's own tag is among them even when the list has not
      //    seen it. Dependencies: HsbBrowser.tagNames. Runs when the dropdown opens or
      //    a left or right key steps the row, never per frame.
      // Author: Moragar. Last modified: 2026-12-10.
      private function tagList():Array
      {
         var browser:HsbBrowser = this.hsb.browser;
         var names:Array = browser != null ? browser.tagNames() : [];
         var own:String = this.row != null && this.row.subtype != null ? HsbPillModel.trim(String(this.row.subtype)) : "";
         var out:Array = [];
         var seen:Object = {};
         var i:int = own.length > 0 ? -1 : 0;
         while(i < names.length)
         {
            var tag:String = i < 0 ? own : HsbPillModel.trim(String(names[i]));
            var key:String = tag.toLowerCase();
            if(tag.length > 0 && tag != TAG_NONE && tag != TAG_CUSTOM && seen[key] != true)
            {
               seen[key] = true;
               out.push(tag);
            }
            i++;
         }
         out.sort(function(a:String, b:String):int
         {
            var x:String = a.toLowerCase();
            var y:String = b.toLowerCase();
            return x < y ? -1 : (x > y ? 1 : 0);
         });
         return out;
      }

      // Purpose: what the Tag row shows. Inputs: tagCustom, tagText. Outputs: the
      //    tag, "(none)" for no tag, or the Custom... label while the text field
      //    under the row holds the tag. Dependencies: none.
      // Author: Moragar. Last modified: 2026-12-10.
      private function tagShown():String
      {
         if(this.tagCustom) { return TAG_CUSTOM; }
         return this.tagText.length > 0 ? this.tagText : TAG_NONE;
      }

      // Purpose: where the tag stands in the dropdown's rows. Inputs: the tags
      //    (tagList). Outputs: 0 for no tag, 1 to n for a listed tag, n + 1 for
      //    Custom... (the field is shown, or the text is not a listed tag).
      // Dependencies: none. Author: Moragar. Last modified: 2026-12-10.
      private function tagIndex(param1:Array):int
      {
         if(this.tagCustom) { return param1.length + 1; }
         if(this.tagText.length == 0) { return 0; }
         var want:String = this.tagText.toLowerCase();
         var i:int = 0;
         while(i < param1.length)
         {
            if(String(param1[i]).toLowerCase() == want) { return i + 1; }
            i++;
         }
         return param1.length + 1;
      }

      // Purpose: take one row of the dropdown, from the menu or from a left or
      //    right key. Inputs: the tags (tagList) and the row's index (tagIndex).
      // Outputs: no tag, a listed tag, or the text field shown with the typing in
      //    it; true when the choice is a tag to save now (not Custom...).
      // Dependencies: beginTag, endTyping. Author: Moragar. Last modified: 2026-12-10.
      private function pickTag(param1:Array, param2:int):Boolean
      {
         if(param2 > param1.length)
         {
            this.tagCustom = true;
            this.beginTag();
            return false;
         }
         this.endTyping();
         this.tagCustom = false;
         this.tagText = param2 <= 0 ? "" : String(param1[param2 - 1]);
         this.focusId = "tag";
         return true;
      }

      // Purpose: the Tag dropdown: no tag, every tag already in use, and Custom...,
      //    which shows the text field for a new one.
      // Inputs: true when a key opened it, so the menu opens with a row focused and
      //    Accept acts at once. The focused row is the part's own tag (or Custom...
      //    when its tag is a typed one), so Accept right away changes nothing. A
      //    part with no tag starts on the first tag in use, the row a tag is picked
      //    from, and on (none) only when no tag is in use yet.
      //    Outputs: a picked tag is saved as the Maker and Type
      //    menus save; Custom... saves nothing and starts the typing. The menu is
      //    built and opened on the next settle frame, and it is the menu, not this
      //    panel, that takes the keys while it is open.
      // Dependencies: HsbDialog.menuLater and focusRow, tagList, pickTag, write.
      //    The log has counts only, never a tag.
      // Author: Moragar. Last modified: 2026-12-11.
      private function openTagMenu(param1:Boolean):void
      {
         var list:Array = this.tagList();
         var current:int = this.tagIndex(list);
         var items:Array = [{"label":TAG_NONE,"id":"tag","data":0,"on":current == 0}];
         var i:int = 0;
         // No count cap: the menu scrolls.
         while(i < list.length)
         {
            items.push({"label":String(list[i]),"id":"tag","data":i + 1,"on":current == i + 1});
            i++;
         }
         items.push({"label":TAG_CUSTOM,"id":"tag","data":list.length + 1,"on":current > list.length,"accent":true});
         var self:HsbAssign = this;
         var start:int = current > 0 ? current : (list.length > 0 ? 1 : 0);
         if(this.hsb.debugging) { this.hsb.note("ASSIGN tag menu tags=" + list.length + " at=" + current + " key=" + (param1 ? 1 : 0)); }
         HsbDialog.menuLater(this.kit,this.hsb,"TAG",items,function(param2:String, param3:*):void
         {
            if(self.pickTag(list,int(param3))) { self.write(false); }
            else { self.paint(); }
         },function(param9:HsbDialog):void
         {
            param9.anchorX = self.x;
            param9.anchorY = self.y + 80;
            if(param1) { param9.focusRow(start); }
         });
      }

      // Purpose: a menu for maker or type.
      // Inputs: which field. Outputs: the choice, saved on the user file.
      //    Maker can be a typed custom name. Reset restores the shipped values.
      //    The menu is built and opened on the next settle frame.
      // Dependencies: HsbDialog.menuLater. Author: Moragar. Last modified: 2026-12-10.
      private function openFieldMenu(param1:String):void
      {
         var list:Array = param1 == "maker" ? this.makerList() : ["(none)"].concat(this.typeList());
         var current:int = param1 == "maker" ? this.makerAt : this.typeAt + 1;
         var items:Array = param1 == "maker" ? HsbAssign.makerRows(list,current) : [];
         var i:int = 0;
         // No count cap: the menu scrolls.
         while(param1 != "maker" && i < list.length)
         {
            items.push({"label":String(list[i]),"id":param1,"data":i,"on":i == current});
            i++;
         }
         var self:HsbAssign = this;
         HsbDialog.menuLater(this.kit,this.hsb,param1 == "maker" ? "MAKER" : "TYPE",items,function(param2:String, param3:*):void
         {
            if(param2 == "newmaker") { self.askMaker("new",""); return; }
            if(param2 == "renamemaker") { self.askMaker("rename",String(param3)); return; }
            if(param2 == "deletemaker") { self.askDeleteMaker(String(param3)); return; }
            var at:int = int(param3);
            if(param1 == "maker")
            {
               self.makerAt = at;
            }
            else { self.typeAt = at - 1; }
            self.write(false);
         },function(param9:HsbDialog):void
         {
            param9.anchorX = self.x;
            param9.anchorY = self.y + 80;
         });
      }

      // Purpose: the maker menu rows. Inputs: every maker (shipped first) and the
      //    current index. Outputs: a row to type a new maker first (any name, saved
      //    with the player's makers), the shipped rows, a YOUR MAKERS label and the
      //    player's rows, then Rename and Delete for the player's maker that is picked
      //    now. Dependencies: MAKERS.
      // Author: Moragar. Last modified: 2026-12-07.
      internal static function makerRows(param1:Array, param2:int):Array
      {
         var items:Array = [{"label":"Type a new maker\u2026","id":"newmaker","data":"","accent":true}];
         var i:int = 0;
         while(i < param1.length)
         {
            if(i == MAKERS.length) { items.push({"label":"YOUR MAKERS","id":"label","dim":true}); }
            items.push({"label":String(param1[i]),"id":"maker","data":i,"on":i == param2});
            i++;
         }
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
         },param1 == "rename" ? param2 : "",HorizonShipBuilder.MAKER_NAME_CAP,true);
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
      // Inputs: the selected part. Outputs: one reset line (one per part for a row
      //    that stands for several parts of one name). The user override for
      //    all four fields is removed. The list then shows the shipped values,
      //    or the open tab when the shipped list did not name the part.
      // Dependencies: HsbBrowser.assignLines, saveAssign and assignRefresh. The file
      //    write waits for the job tick. Author: Moragar. Last modified: 2026-12-11.
      private function clearPart():void
      {
         // The text field is hidden by the reset (applyRow), so it stops typing first.
         this.endTyping();
         if(this.hsb.browser != null && this.hsb.browser.saveAssign(this.hsb.browser.assignLines(this.row,"","","","","R")))
         {
            this.failText = "";
            this.applyRow(this.hsb.browser.assignRefresh(this.row));
            this.paint();
         }
         else { this.saveFailed("reset"); }
      }

      // Purpose: a save the plugin did not store. The panel stays open with what was
      //    typed, shows the reason and is repainted, so a press on Save never looks
      //    like it did nothing. Cancel still closes it, and so does Esc: one press,
      //    or two when a field is being typed in (the first puts the field back, see
      //    onKey).
      // Inputs: "save" or "reset", for the log line. Outputs: failText, one note.
      // Dependencies: HsbBrowser.assignFailText. No part name is logged.
      // Author: Moragar. Last modified: 2026-12-09.
      private function saveFailed(param1:String):void
      {
         var browser:HsbBrowser = this.hsb.browser;
         this.failText = browser != null ? browser.assignFailText() : "Not saved: the parts list is not open.";
         this.hsb.note("ASSIGN " + param1 + " failed why=" + (browser != null ? browser.assignFail : "nobrowser"));
         this.paint();
      }

      // Purpose: a category menu of game tabs and custom categories.
      // Inputs: the learned names. Outputs: the chosen category, saved to the
      //    user file. The shipped maker list is not written.
      //    The menu is built and opened on the next settle frame.
      // Dependencies: HsbDialog.menuLater, HsbBrowser.categoryChoices.
      // Author: Moragar. Last modified: 2026-12-10.
      private function openCategoryMenu():void
      {
         var list:Array = this.categories();
         var browser:HsbBrowser = this.hsb.browser;
         var customs:Array = browser != null ? browser.customCategoryNames() : [];
         var items:Array = HsbAssign.menuRows(list,customs,this.catAt);
         var self:HsbAssign = this;
         HsbDialog.menuLater(this.kit,this.hsb,"MOVE TO CATEGORY",items,function(param1:String, param2:*):void
         {
            var at:int = int(param2);
            self.catAt = at <= 0 ? -1 : at;
            if(at >= 0 && String(list[at]) == "Custom") { self.focusId = "custom"; self.typing = "category"; self.beginCustom(); self.paint(); return; }
            self.write(false);
         },function(param9:HsbDialog):void
         {
            param9.anchorX = self.x;
            param9.anchorY = self.y + 80;
         });
      }

      // Purpose: the panel's keys, from the keyboard and the controller.
      // Inputs: a key token ("ok", "cancel", "up", "down", "left", "right", "bksp",
      //    "del"). Outputs: true when the panel used the key; false lets the hub act
      //    (a cancel it did not use closes the panel).
      //    Accept acts on the focused control as a pointer press on it does: Reset
      //    puts the shipped values back, Cancel closes, and anything else saves.
      // Dependencies: fields, clearPart, save, cycle. Runs on a key press only.
      // Author: Moragar. Last modified: 2026-12-09.
      override internal function onKey(param1:String):Boolean
      {
         if(param1 == "cancel")
         {
            if(this.typing.length > 0)
            {
               if(this.typing == "category") { this.customCat = ""; }
               else if(this.typing == "tag")
               {
                  // The tag is the saved one again and the dropdown row stands alone.
                  this.tagText = this.row.subtype != null ? String(this.row.subtype) : "";
                  this.tagCustom = false;
                  this.focusId = "tag";
               }
               else { this.customMaker = ""; }
               this.typing = "";
               this.hsb.endText(this);
               this.paint();
               return true;
            }
            return false;
         }
         // While a field is typed in, Backspace and Delete remove a character and the
         // left and right arrows move the caret, as in any text box.
         if(this.typing.length > 0 && (param1 == "bksp" || param1 == "del" || param1 == "left" || param1 == "right"))
         {
            var text:String = this.typedText();
            var at:int = Math.max(0,Math.min(this.caret,text.length));
            if(param1 == "bksp" && at > 0) { text = text.substring(0,at - 1) + text.substring(at); at--; }
            else if(param1 == "del" && at < text.length) { text = text.substring(0,at) + text.substring(at + 1); }
            else if(param1 == "left") { at = Math.max(0,at - 1); }
            else if(param1 == "right") { at = Math.min(text.length,at + 1); }
            this.setTyped(text);
            this.caret = at;
            this.paint();
            return true;
         }
         if(param1 == "ok")
         {
            if(this.focusId == "cancel") { this.hsb.closePop(this,false); }
            else if(this.focusId == "clear") { this.clearPart(); }
            // The Tag row is a dropdown: Accept opens it, as a press on the row does.
            else if(this.focusId == "tag") { this.endTyping(); this.openTagMenu(true); }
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
            else if(this.focusId == "tagtext") { this.beginTag(); }
            else { this.endTyping(); }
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
         if(this.typing.length == 0 || param1 < 32 || param1 == 127 || (param1 > 126 && param1 < 160)) { return; }
         var ch:String = String.fromCharCode(param1);
         if(ch == "\t") { return; }
         var text:String = this.typedText();
         if(text.length >= HorizonShipBuilder.MAKER_NAME_CAP) { return; }
         var at:int = Math.max(0,Math.min(this.caret,text.length));
         this.setTyped(text.substring(0,at) + ch + text.substring(at));
         this.caret = at + 1;
         this.paint();
      }

      // The text of the field being typed in, and its setter.
      private function typedText():String
      {
         return this.typing == "tag" ? this.tagText : (this.typing == "category" ? this.customCat : "");
      }

      private function setTyped(param1:String):void
      {
         if(this.typing == "tag") { this.tagText = param1; }
         else if(this.typing == "category") { this.customCat = param1; }
      }

      // Purpose: start typing the tag in the text field under the Tag row, caret at
      //    its end. Nothing when the field is not shown (Custom... was not picked), so
      //    the panel takes characters only while that field is open.
      // Dependencies: hsb.beginText. Author: Moragar. Last modified: 2026-12-10.
      private function beginTag():void
      {
         if(!this.tagCustom) { return; }
         this.focusId = "tagtext";
         this.typing = "tag";
         this.caret = this.tagText.length;
         this.hsb.beginText(this);
      }

      private function endTyping():void
      {
         if(this.typing.length == 0) { return; }
         this.typing = "";
         this.hsb.endText(this);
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
         this.caret = this.customCat.length;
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
         else if(this.focusId == "tag")
         {
            // The dropdown's rows in the menu's order: (none), the tags, Custom...
            var tags:Array = this.tagList();
            n = tags.length + 2;
            this.pickTag(tags,(this.tagIndex(tags) + param1 + n) % n);
         }
         else if(this.focusId == "type")
         {
            // Index 0 is (none). The menu and the keys share that choice.
            n = this.typeList().length + 1;
            var typePick:int = (this.typeAt + 1 + param1 + n) % n;
            this.typeAt = typePick - 1;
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
      //    or tag stays cleared.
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
         var type:String = param1.partType != null ? String(param1.partType) : "";
         this.ownType = type.length > 0 && HsbAssign.indexOf(TYPES,type) < 0 ? type : "";
         this.typeAt = HsbAssign.indexOf(this.typeList(),type);
         // A shipped hab room is the tag a part starts with; any text can replace it.
         this.tagText = param1.subtype != null ? String(param1.subtype) : "";
         this.tagCustom = false;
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
      //    An empty category stays cleared. A part with no maker (the Unsorted
      //    group) is saved too: its type, tag and category are written and the
      //    maker is left as it is, so such a part can be moved to a category.
      //    The line is built by the browser (assignLines), which cleans every field
      //    and keys the line by the part's form id, or by its name when it has none;
      //    a row that stands for several parts of one name gets one line per part.
      // Dependencies: HsbBrowser.assignLines and saveAssign.
      // Author: Moragar. Last modified: 2026-12-11.
      private function write(param1:Boolean):void
      {
         var makers:Array = this.makerList();
         var maker:String = this.makerAt >= 0 && this.makerAt < makers.length ? String(makers[this.makerAt]) : this.customMaker;
         // "Unsorted" is the group for parts with no maker, not a maker to store.
         if(maker == "Unsorted") { maker = ""; }
         var type:String = this.typeText();
         var sub:String = HsbPillModel.trim(this.tagText.split("\t").join(" ").split("\n").join(" ").split("\r").join(" "));
         if(sub.length > HorizonShipBuilder.MAKER_NAME_CAP) { sub = sub.substring(0,HorizonShipBuilder.MAKER_NAME_CAP); }
         var cat:String = this.chosenCategory();
         if(this.hsb.browser != null && this.hsb.browser.saveAssign(this.hsb.browser.assignLines(this.row,maker,type,sub,cat,maker.length > 0 ? "MTSC" : "TSC")))
         {
            this.failText = "";
            if(param1) { this.hsb.closePop(this,true); }
            else { this.paint(); }
         }
         else { this.saveFailed("save"); }
      }

      private function save():void
      {
         this.write(true);
      }
   }
}
