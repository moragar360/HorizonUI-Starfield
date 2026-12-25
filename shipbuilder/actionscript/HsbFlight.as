package
{
   import flash.display.Graphics;
   import flash.events.EventDispatcher;
   import flash.text.TextField;

   // Purpose: the Flight Check card from gold mockup 13, in the Selected Module card's slot:
   //    the game's tabs with their live keys, error, warning and passed counts, then each
   //    message as the game words it (errors first, then warnings, then passed checks).
   // Inputs: FlightCheckData {aFlightCheckTabs [{sName, iTabType}], bShowMessages,
   //    bShowWeapons, aMessages [{uMessageType 0 nominal / 1 warning / 2 error, sHeaderText,
   //    sBodyText}]}; pointer and wheel routed by the builder.
   // Outputs: a tab click clicks the same tab of the game's own (hidden) tab bar, which selects
   //    it and sends ShipEditor_OnFlightCheckTabChanged {tabType} itself, so the bar, its keys
   //    and the game agree on the tab. Without that bar the event is sent directly. A weapon
   //    row sends ShipEditor_OnWeaponGroupChanged {groupNum, value}, the same event the game's
   //    own WeaponAssignment list sends when that row is pressed.
   // Dependencies: HorizonShipBuilder (send, clickNative, keyName, hostClip, mark), HsbKit, the vanilla
   //    FlightCheck_mc.FlightCheckCategories_mc (BSTabbedSelection: selectedIndex, GetClipByIndex)
   //    and FlightCheck_mc.WeaponAssignment_mc (selectedEntry, so the controller highlight follows
   //    the game's list). Q and T stay on that tab bar; the stick and Accept stay on the list.
   // Backend limits: the game gives no fix actions per message, so none are drawn. The weapon
   //    groups are FlightCheckData.aWeaponGroups inside this movie. Choosing a weapon can open
   //    WeaponGroupAssignmentMenu, a separate menu and SWF; that screen is not drawn here.
   // Author: Moragar. Last modified: 2026-12-13.
   public class HsbFlight extends HsbBox
   {
      private static const NOMINAL:uint = 0;
      private static const WARNING:uint = 1;
      private static const ERROR:uint = 2;

      private var hsb:HorizonShipBuilder;
      private var scroll:int = 0;
      private var lastCount:int = -1;
      private var lastMode:int = -1;
      private var tabTypes:Array = [];
      // Which weapon groups are open. The game's list keeps its own open flags; this is the
      // mouse dropdown. A group the controller has moved into a weapon of is opened too.
      private var openGroups:Object = {};
      private var weaponRows:Array = [];
      // True while this card is drawing weapon groups, so a stick step repaints the highlight.
      internal var weaponsOn:Boolean = false;

      public function HsbFlight(param1:HsbKit, param2:HorizonShipBuilder)
      {
         super(param1,"HsbFlight");
         this.hsb = param2;
      }

      // Purpose: whether Horizon should cover the game's Flight Check clip.
      // Inputs: FlightCheckData. Outputs: true when this card draws that state. Weapons
      //    with no aWeaponGroups stay the game's own panel (the field is how this movie
      //    learns the rows). Dependencies: paint, HorizonShipBuilder.coverAll.
      // Author: Moragar. Last modified: 2026-12-13.
      internal function coversVanilla(param1:Object):Boolean
      {
         if(param1 == null) { return false; }
         if(Boolean(param1.bShowWeapons)) { return (param1.aWeaponGroups as Array) != null; }
         return Boolean(param1.bShowMessages);
      }

      internal function paint(param1:Object):void
      {
         this.wipe();
         this.weaponsOn = false;
         var groups:Array = param1 != null ? param1.aWeaponGroups as Array : null;
         var weapons:Boolean = param1 != null && Boolean(param1.bShowWeapons) && groups != null;
         if(param1 == null || (!Boolean(param1.bShowMessages) && !weapons))
         {
            this.boxW = 0;
            this.boxH = 0;
            return;
         }
         this.weaponsOn = weapons;
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var w:Number = k.lrg ? 390 : 350;
         var pad:Number = 20;
         var y:Number = 18;
         k.label(this,pad,y,"FLIGHT CHECK",16,HsbKit.TEXT,true,3);
         y += k.u(34);
         y = this.paintTabs(param1,pad,y,w);
         var mode:int = weapons ? 1 : 0;
         if(mode != this.lastMode)
         {
            this.lastMode = mode;
            this.scroll = 0;
         }
         if(weapons)
         {
            y = this.paintWeapons(groups,pad,y,w);
            y += 8;
            k.card(this.graphics,0,0,w,y);
            this.boxW = w;
            this.boxH = y;
            return;
         }
         var msgs:Array = param1.aMessages as Array;
         if(msgs == null) { msgs = []; }
         if(msgs.length != this.lastCount)
         {
            this.lastCount = msgs.length;
            this.scroll = 0;
         }
         var errors:Array = [];
         var warnings:Array = [];
         var passed:Array = [];
         var i:int = 0;
         while(i < msgs.length)
         {
            var m:Object = msgs[i];
            var t:uint = uint(m.uMessageType);
            if(t == NOMINAL) { passed.push(m); }
            else if(t == WARNING) { warnings.push(m); }
            else { errors.push(m); }
            i++;
         }
         var cx:Number = pad;
         cx += this.chip(cx,y,errors.length + (errors.length == 1 ? " ERROR" : " ERRORS"),HsbKit.RED,HsbKit.RED_BG) + 8;
         cx += this.chip(cx,y,warnings.length + (warnings.length == 1 ? " WARNING" : " WARNINGS"),HsbKit.ORANGE,HsbKit.ORANGE_BG) + 8;
         this.chip(cx,y,passed.length + " PASSED",HsbKit.GREEN,HsbKit.GREEN_BG);
         y += k.u(24) + 14;
         k.hline(g,pad,y,w - pad * 2,HsbKit.EDGE,1);
         y += 14;
         var r:Object = this.hsb.viewRect();
         var bottomLimit:Number = Number(r.height) / Math.max(0.5,this.scaleY) - (this.y - Number(r.y)) / Math.max(0.5,this.scaleY) - 30;
         var ordered:Array = errors.concat(warnings).concat(passed);
         var skipped:int = 0;
         i = this.scroll;
         var drawn:int = 0;
         while(i < ordered.length)
         {
            var info:Object = this.measure(ordered[i] as Object,w - pad * 2);
            if(y + Number(info.h) > bottomLimit && drawn > 0)
            {
               skipped = ordered.length - i;
               break;
            }
            y = this.paintMessage(info,pad,y,w - pad * 2);
            drawn++;
            i++;
         }
         if(skipped > 0 || this.scroll > 0)
         {
            k.label(this,pad,y + 2,(skipped > 0 ? skipped + " more \u00B7 " : "") + "scroll for more",12,HsbKit.MUTED);
            y += k.u(22);
         }
         if(msgs.length == 0)
         {
            k.label(this,pad,y,"No messages from the game yet.",13,HsbKit.MUTED);
            y += k.u(24);
         }
         y += 8;
         k.card(this.graphics,0,0,w,y);
         this.boxW = w;
         this.boxH = y;
      }

      // Game tab names; the outer caps are the game's own keys for the previous and next tab.
      private function paintTabs(param1:Object, param2:Number, param3:Number, param4:Number):Number
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var tabs:Array = param1.aFlightCheckTabs as Array;
         if(tabs == null || tabs.length == 0) { return param3; }
         var capH:Number = k.u(22);
         var x:Number = param2;
         var prev:String = this.hsb.keyName("PrevCategory");
         if(prev.length > 0) { x += k.keycap(this,x,param3,prev,HsbKit.LABEL,capH) + 14; }
         var picked:int = this.selectedTab(tabs.length,Boolean(param1.bShowWeapons));
         this.tabTypes = [];
         var i:int = 0;
         while(i < tabs.length)
         {
            var tab:Object = tabs[i];
            this.tabTypes.push(int(tab.iTabType));
            var on:Boolean = i == picked;
            var tf:TextField = k.text(13,on ? k.accent : HsbKit.LABEL,true,1.5);
            k.put(tf,tab.sName);
            k.put(tf,tf.text.toUpperCase());
            k.fit(tf);
            this.add(tf,x,param3 + (capH - tf.height) / 2);
            if(on) { k.fill(g,x,param3 + capH + 3,tf.width - 4,2,0,k.accent,1); }
            this.hit(x - 4,param3 - 4,tf.width + 8,capH + 10,"tab",i);
            x += tf.width + 16;
            i++;
         }
         var nextKey:String = this.hsb.keyName("NextCategory");
         if(nextKey.length > 0) { k.keycap(this,x,param3,nextKey,HsbKit.LABEL,capH); }
         return param3 + capH + 18;
      }

      private function chip(param1:Number, param2:Number, param3:String, param4:uint, param5:uint):Number
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var t:TextField = k.text(12,param4,true,1);
         k.put(t,param3);
         k.fit(t);
         var h:Number = k.u(24);
         var w:Number = t.width + 18;
         k.fill(g,param1,param2,w,h,h / 2,param5,1);
         k.outline(g,param1,param2,w,h,h / 2,HsbKit.mix(param4,HsbKit.FILL,0.7),1);
         this.add(t,param1 + 9,param2 + (h - t.height) / 2);
         return w;
      }

      // Builds one message's fields and its height; paintMessage then places them.
      private function measure(param1:Object, param2:Number):Object
      {
         var k:HsbKit = this.kit;
         var type:uint = uint(param1.uMessageType);
         if(type > ERROR) { type = ERROR; }
         var head:TextField = k.text(15,type == ERROR ? HsbKit.RED : (type == WARNING ? HsbKit.ORANGE : HsbKit.TEXT),type != NOMINAL);
         head.multiline = true;
         head.wordWrap = true;
         head.width = param2 - (type == ERROR ? 52 : 34);
         k.put(head,param1.sHeaderText);
         head.height = head.textHeight + 6;
         var body:TextField = null;
         var bodyText:String = param1.sBodyText != null ? String(param1.sBodyText) : "";
         if(bodyText.length > 0)
         {
            body = k.text(13,type == ERROR ? HsbKit.TEXT : HsbKit.LABEL);
            body.multiline = true;
            body.wordWrap = true;
            body.width = head.width;
            k.put(body,bodyText);
            body.height = body.textHeight + 6;
         }
         var h:Number;
         if(type == NOMINAL) { h = Math.max(k.u(32),head.height + (body != null ? body.height : 0) + 6); }
         else { h = 12 + head.height + (body != null ? body.height + 2 : 0) + 12 + 10; }
         return {"type":type,"head":head,"body":body,"h":h};
      }

      // Errors sit in a red box with a red edge; warnings get the orange mark; passed checks a
      // green tick. Returns where the next message starts.
      private function paintMessage(param1:Object, param2:Number, param3:Number, param4:Number):Number
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var type:uint = uint(param1.type);
         var head:TextField = param1.head as TextField;
         var body:TextField = param1.body as TextField;
         if(type == NOMINAL)
         {
            k.icon(g,"checkCircle",param2,param3 + (k.u(32) - 20) / 2,20,HsbKit.GREEN,1);
            this.add(head,param2 + 30,param3 + (k.u(32) - head.height) / 2);
            if(body != null) { this.add(body,param2 + 30,param3 + head.height); }
            return param3 + Number(param1.h);
         }
         var inner:Number = 12;
         var bh:Number = Number(param1.h) - 10;
         if(type == ERROR)
         {
            k.fill(g,param2,param3,param4,bh,10,HsbKit.RED_BG,1);
            k.fill(g,param2 - 6,param3 + 10,3,bh - 20,1.5,HsbKit.RED,1);
            k.icon(g,"xCircle",param2 + 10,param3 + inner,20,HsbKit.RED,1);
            this.add(head,param2 + 40,param3 + inner - 2);
            if(body != null) { this.add(body,param2 + 40,param3 + inner + head.height); }
         }
         else
         {
            k.icon(g,"warn",param2,param3 + inner - 2,20,HsbKit.ORANGE,1);
            this.add(head,param2 + 30,param3 + inner - 4);
            if(body != null) { this.add(body,param2 + 30,param3 + inner - 2 + head.height); }
         }
         return param3 + Number(param1.h);
      }

      // Purpose: draw the weapon groups the game sent, in the same card as the messages.
      // Inputs: aWeaponGroups [{uGroupNum, uValue, sText, aWeapons: [{uGroupNum, uValue, sText}]}].
      //    The row the game's own list has selected (nativeWeapon) is the highlighted one,
      //    so the stick and Accept, which still move that list, match what is drawn.
      // Outputs: the y under the last row; hits wgroup (open or close that group) and
      //    weapon (send the group's event). Dependencies: nativeWeapon, HsbKit.
      // Author: Moragar. Last modified: 2026-12-13.
      private function paintWeapons(param1:Array, param2:Number, param3:Number, param4:Number):Number
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var sel:Object = this.nativeWeapon();
         var bottom:Number = this.listBottom();
         var rowH:Number = k.u(36);
         var y:Number = param3;
         this.weaponRows = [];
         if(param1.length == 0)
         {
            k.label(this,param2,y,"No weapon groups from the game yet.",13,HsbKit.MUTED);
            return y + k.u(24);
         }
         var flat:Array = [];
         var i:int = 0;
         while(i < param1.length)
         {
            var group:Object = param1[i];
            var num:int = int(group.uGroupNum);
            var kids:Array = group.aWeapons as Array;
            var open:Boolean = this.openGroups[num] == true || this.childSelected(sel,num);
            flat.push({"kind":"g","group":group,"open":open,"num":num});
            if(open && kids != null)
            {
               var j:int = 0;
               while(j < kids.length)
               {
                  flat.push({"kind":"w","group":group,"weapon":kids[j],"num":num});
                  j++;
               }
            }
            i++;
         }
         var drawn:int = 0;
         var at:int = this.scroll;
         if(at > flat.length) { at = 0; this.scroll = 0; }
         i = at;
         while(i < flat.length)
         {
            if(y + rowH > bottom && drawn > 0) { break; }
            var row:Object = flat[i];
            var weaponRow:Boolean = String(row.kind) == "w";
            var data:Object = weaponRow ? row.weapon : row.group;
            var on:Boolean = this.rowOn(sel,data,!weaponRow);
            var x:Number = param2 + (weaponRow ? 28 : 0);
            var rw:Number = param4 - param2 - x;
            if(on)
            {
               k.fill(g,x,y,rw,rowH - 4,8,HsbKit.SELECT,1);
               k.fill(g,x - 6,y + 8,3,rowH - 20,1.5,k.accent,1);
            }
            else { k.fill(g,x,y,rw,rowH - 4,8,HsbKit.ROW,1); }
            var label:String = weaponRow ? "" : "W" + int(row.num);
            var textX:Number = x + 12;
            if(!weaponRow)
            {
               k.icon(g,row.open == true ? "chevD" : "chevR",x + 10,y + (rowH - 4 - 16) / 2,16,HsbKit.LABEL,1);
               textX = x + 32;
               k.label(this,textX,y + (rowH - 4 - k.u(20)) / 2,label,15,k.accent,true,1,40);
               textX += 44;
            }
            var name:String = data.sText != null ? String(data.sText) : "";
            k.label(this,textX,y + (rowH - 4 - k.u(18)) / 2,name,13,on ? HsbKit.TEXT : HsbKit.LABEL,false,0,x + rw - textX - 8);
            var id:int = this.weaponRows.length;
            this.weaponRows.push(row);
            this.hit(x,y,rw,rowH - 4,weaponRow ? "weapon" : "wgroup",id);
            y += rowH;
            drawn++;
            i++;
         }
         var left:int = flat.length - i;
         if(left > 0 || this.scroll > 0)
         {
            k.label(this,param2,y + 2,(left > 0 ? left + " more \u00B7 " : "") + "scroll for more",12,HsbKit.MUTED);
            y += k.u(22);
         }
         return y;
      }

      // The bottom of the card, in this panel's own coordinates. A hub with no view uses a tall fallback.
      private function listBottom():Number
      {
         var r:Object = null;
         try { r = this.hsb.viewRect(); }
         catch(err:Error) { r = null; }
         if(r == null || r.height == null) { return 2000; }
         return Number(r.height) / Math.max(0.5,this.scaleY) - (this.y - Number(r.y)) / Math.max(0.5,this.scaleY) - 30;
      }

      // The game's weapon list is under the card (alpha 0) and still takes the stick and Accept.
      private function nativeWeapon():Object
      {
         try
         {
            var host:Object = this.hsb.hostClip();
            if(host != null && host.FlightCheck_mc != null && host.FlightCheck_mc.WeaponAssignment_mc != null)
            {
               return host.FlightCheck_mc.WeaponAssignment_mc.selectedEntry;
            }
         }
         catch(err:Error) { }
         return null;
      }

      // A selected weapon (no aWeapons of its own) opens its group so the row is on screen.
      private function childSelected(param1:Object, param2:int):Boolean
      {
         if(param1 == null || param1.aWeapons != null) { return false; }
         return int(param1.uGroupNum) == param2;
      }

      // param3 true when this row is a group. The game's selected entry matches on group and value.
      private function rowOn(param1:Object, param2:Object, param3:Boolean):Boolean
      {
         if(param1 == null || param2 == null) { return false; }
         if(param3 != (param1.aWeapons != null)) { return false; }
         return int(param1.uGroupNum) == int(param2.uGroupNum) && int(param1.uValue) == int(param2.uValue);
      }

      override internal function onWheel(param1:Number, param2:Number, param3:Number):void
      {
         this.scroll = HorizonShipBuilder.clampInt(this.scroll - int(param1),0,Math.max(0,this.lastCount - 1));
         this.hsb.mark("Flight");
      }

      override internal function onAct(param1:String, param2:*):void
      {
         if(param1 == "wgroup")
         {
            var grow:Object = this.weaponRows[int(param2)];
            if(grow != null)
            {
               var gnum:int = int(grow.num);
               this.openGroups[gnum] = this.openGroups[gnum] == true ? false : true;
            }
            this.hsb.mark("Flight");
            return;
         }
         if(param1 == "weapon")
         {
            var wrow:Object = this.weaponRows[int(param2)];
            var picked:Object = wrow != null ? wrow.weapon : null;
            if(picked != null)
            {
               this.hsb.send("ShipEditor_OnWeaponGroupChanged",{"groupNum":int(picked.uGroupNum),"value":int(picked.uValue)});
            }
            this.hsb.mark("Flight");
            return;
         }
         if(param1 != "tab") { return; }
         var index:int = int(param2);
         var entry:EventDispatcher = null;
         try
         {
            var bar:Object = this.nativeTabs();
            entry = bar != null ? bar.GetClipByIndex(index) as EventDispatcher : null;
         }
         catch(err:Error) { entry = null; }
         if(!this.hsb.clickNative(entry) && index >= 0 && index < this.tabTypes.length)
         {
            this.hsb.send("ShipEditor_OnFlightCheckTabChanged",{"tabType":int(this.tabTypes[index])});
         }
         this.hsb.mark("Flight");
      }

      // The game's own tab bar, kept alive under Horizon; null when the clip is not there.
      private function nativeTabs():Object
      {
         try
         {
            var host:Object = this.hsb.hostClip();
            if(host != null && host.FlightCheck_mc != null) { return host.FlightCheck_mc.FlightCheckCategories_mc; }
         }
         catch(err:Error) { }
         return null;
      }

      // The tab the game's bar has selected; without the bar, the Weapons tab is the second of
      // two while the game shows weapon groups, else the first.
      private function selectedTab(param1:int, param2:Boolean):int
      {
         try
         {
            var bar:Object = this.nativeTabs();
            if(bar != null && bar.selectedIndex != null)
            {
               var n:int = int(bar.selectedIndex);
               if(n >= 0 && n < param1) { return n; }
            }
         }
         catch(err:Error) { }
         return param1 == 2 && param2 ? 1 : 0;
      }
   }
}
