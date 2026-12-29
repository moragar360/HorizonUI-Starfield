package
{
   // Purpose: pills are saved part filters (spec part D). This class holds the pill list, which
   //    pills are on this session, the rule test, and the profile file format.
   // Inputs: the profile text (ShipBuilderPills.json, read by the DLL); part rows from the
   //    browser; the player's credits.
   // Outputs: pass or fail per part; whether a pill names parts on more than one tab (names,
   //    reaches); the profile text to save; pill and pack JSON for export.
   // Dependencies: HsbJson. Limits from the spec: 20 pills, 8 rules, 4 columns, 24-character
   //    names. Unknown keys in a pill are kept when their value is plain (see clean), so a newer
   //    version that adds nested pill data must raise VERSION.
   // Rules: a file is taken in whole or not at all. load and readShared never throw, and the
   //    model changes only when load took in the whole file. Names from files that become keys
   //    (tab keys, column ids, pill ids) never name a member of Object (HsbJson.safeKey).
   // Backend limits: "fitsReactor" and "onMyShip" have no game data, so those rules are always
   //    "not available"; value and card stats are known only for parts already previewed.
   //    Class is known from the index keyword, from a preview, or as a checked empty
   //    class on a part that has none. A family with no ship class passes any Class
   //    rule. A null class on a class-bearing part is still unchecked.
   // Author: Moragar. Last modified: 2026-12-28.
   public class HsbPillModel
   {
      internal static const MAX_PILLS:int = 20;
      // How many pills one tab's pills bar holds (pinned); the rest are under More.
      internal static const MAX_PINNED:int = 3;
      internal static const MAX_RULES:int = 8;
      internal static const MAX_NAME:int = 24;
      internal static const MAX_COLUMNS:int = 4;
      internal static const PROFILE_TYPE:String = "horizon.shipbuilder";
      internal static const PILL_TYPE:String = "horizon.pill";
      internal static const PACK_TYPE:String = "horizon.pillpack";
      internal static const VERSION:int = 2;
      internal static const FIELDS:Array = ["maker","size","class","value","stat","category","tag","canAfford","fitsReactor","onMyShip"];
      internal static const NO_BACKEND:Array = ["fitsReactor","onMyShip"];
      // load() results below zero. Only LOAD_BAD is a damaged file the DLL may set aside as
      // .bad.json; a file too long to parse, from a newer version or that the model failed to
      // take in (LOAD_FAILED, an unexpected error) is left alone, unsaved.
      internal static const LOAD_BAD:int = -1;
      internal static const LOAD_TOO_BIG:int = -2;
      internal static const LOAD_NEWER:int = -3;
      internal static const LOAD_FAILED:int = -4;
      // Lowercase id -> words of the mixed-case spelling it arrived in (see columnId).
      private static var spoken:Object = {};

      internal var pills:Array;
      internal var on:Object;
      private var keep:Object;

      public function HsbPillModel()
      {
         super();
         this.pills = starters();
         this.on = {};
         this.keep = {};
      }

      // Shipped quick pills (mockup 14). They are ordinary pills the player can edit or remove.
      internal static function starters():Array
      {
         return [
            {"id":"s-afford","name":"Can afford","tabs":["*"],"match":"all","inRow":false,"rules":[{"field":"canAfford","op":"is","value":true}],"columns":null},
            {"id":"s-onship","name":"On my ship","tabs":["*"],"match":"all","inRow":false,"rules":[{"field":"onMyShip","op":"is","value":true}],"columns":null},
            {"id":"s-reactor","name":"Fits reactor","tabs":["*"],"match":"all","inRow":false,"rules":[{"field":"fitsReactor","op":"is","value":true}],"columns":null},
            {"id":"s-class","name":"Class A\u2013C","tabs":["*"],"match":"all","inRow":false,"rules":[{"field":"class","op":"anyOf","values":["A","B","C"]}],"columns":null}
         ];
      }

      internal static function fieldLabel(param1:String, param2:Object = null):String
      {
         if(param1.indexOf("stat:") == 0)
         {
            var sid:String = param1.substring(5);
            return param2 != null && param2[sid] != null ? String(param2[sid]) : spokenName(sid);
         }
         var map:Object = {"maker":"Maker","size":"Size","class":"Class","value":"Value","category":"Category","tag":"Tag","canAfford":"Can afford","fitsReactor":"Fits reactor","onMyShip":"On my ship"};
         return map[param1] != null ? String(map[param1]) : param1;
      }

      internal static function opsFor(param1:String):Array
      {
         if(param1 == "maker" || param1 == "size" || param1 == "class" || param1 == "category" || param1 == "tag") { return ["anyOf"]; }
         if(param1 == "value" || param1.indexOf("stat:") == 0) { return ["atLeast","atMost"]; }
         return ["is"];
      }

      internal static function opLabel(param1:String):String
      {
         var map:Object = {"anyOf":"is any of","atLeast":"at least","atMost":"at most","is":"is"};
         return map[param1] != null ? String(map[param1]) : param1;
      }

      internal static function hasBackend(param1:String):Boolean
      {
         return NO_BACKEND.indexOf(param1) < 0;
      }

      // Tab keys must be stable across languages where possible: the raw category string
      // (usually a $ key) with everything but letters and digits removed. A key that would name
      // a member of Object ("has_OwnProperty" in a pack) reads as "Tab", like an empty one.
      internal static function tabKey(param1:String):String
      {
         var out:String = "";
         var src:String = param1 == null ? "" : param1;
         var i:int = 0;
         while(i < src.length && out.length < 32)
         {
            var c:String = src.charAt(i);
            if((c >= "a" && c <= "z") || (c >= "A" && c <= "Z") || (c >= "0" && c <= "9")) { out += c; }
            i++;
         }
         return out.length > 0 && HsbJson.safeKey(out) ? out : "Tab";
      }

      internal function forTab(param1:String):Array
      {
         var out:Array = [];
         var i:int = 0;
         while(i < this.pills.length)
         {
            var p:Object = this.pills[i];
            if(onTab(p,param1)) { out.push(p); }
            i++;
         }
         return out;
      }

      // True when a pill (or an editor draft) applies on this tab: all tabs, or this one.
      internal static function onTab(param1:Object, param2:String):Boolean
      {
         var tabs:Array = param1 != null ? param1.tabs as Array : null;
         return tabs == null || tabs.indexOf("*") >= 0 || tabs.indexOf(param2) >= 0;
      }

      internal function byId(param1:String):Object
      {
         var i:int = 0;
         while(i < this.pills.length)
         {
            if(String(this.pills[i].id) == param1) { return this.pills[i]; }
            i++;
         }
         return null;
      }

      internal function byName(param1:String):Object
      {
         var want:String = param1.toLowerCase();
         var i:int = 0;
         while(i < this.pills.length)
         {
            if(String(this.pills[i].name).toLowerCase() == want) { return this.pills[i]; }
            i++;
         }
         return null;
      }

      internal function isOn(param1:String):Boolean
      {
         return this.on[param1] == true;
      }

      // A pill is a view, not one of several sorting options: one pill is on at a time.
      // Turning a pill on turns every other pill off; turning the pill that is on off
      // leaves no pill on (all parts). Rules inside one pill keep their AND / OR match.
      internal function toggle(param1:String):void
      {
         if(this.on[param1] == true)
         {
            delete this.on[param1];
            return;
         }
         this.onOnly(param1);
      }

      // Purpose: make one pill the only pill that is on (a new pill saved in the editor).
      internal function onOnly(param1:String):void
      {
         var key:String = "";
         for(key in this.on) { delete this.on[key]; }
         this.on[param1] = true;
      }

      internal function onFor(param1:String):Array
      {
         var out:Array = [];
         var list:Array = this.forTab(param1);
         var i:int = 0;
         while(i < list.length)
         {
            if(this.isOn(String(list[i].id))) { out.push(list[i]); }
            i++;
         }
         return out;
      }

      internal function clearTab(param1:String):void
      {
         var list:Array = this.forTab(param1);
         var i:int = 0;
         while(i < list.length) { delete this.on[String(list[i].id)]; i++; }
      }

      // Purpose: the pills pinned to the pills bar of one tab.
      // Inputs: the tab key. Outputs: the tab's pills whose "show in the row" flag
      //    (inRow) is set, in list order, MAX_PINNED at most. A profile from before
      //    the limit may flag more: the ones past the limit read as not pinned and
      //    are listed under More, and nothing in the file changes until the player
      //    pins or unpins (setPin).
      // Dependencies: forTab. Author: Moragar. Last modified: 2026-12-13.
      internal function pinned(param1:String):Array
      {
         var out:Array = [];
         var list:Array = this.forTab(param1);
         var i:int = 0;
         while(i < list.length && out.length < MAX_PINNED)
         {
            if(list[i].inRow == true) { out.push(list[i]); }
            i++;
         }
         return out;
      }

      // True when the pill is one of the tab's pinned pills (pinned).
      internal function isPinned(param1:String, param2:String):Boolean
      {
         var list:Array = this.pinned(param2);
         var i:int = 0;
         while(i < list.length)
         {
            if(String(list[i].id) == param1) { return true; }
            i++;
         }
         return false;
      }

      // Purpose: the tab a pill is judged pinned on: the open tab when the pill is
      //    for it, else the first tab the pill names. Manage Pills lists the pills of
      //    every tab, and the pill editor can open one of another tab.
      // Inputs: the pill (or an editor draft) and the open tab's key. Outputs: a tab
      //    key. Dependencies: onTab. Author: Moragar. Last modified: 2026-12-13.
      internal static function pinTab(param1:Object, param2:String):String
      {
         if(onTab(param1,param2)) { return param2; }
         var tabs:Array = param1.tabs as Array;
         return tabs.length > 0 ? String(tabs[0]) : param2;
      }

      // Purpose: whether a new pin for a pill has a place on every bar the pill
      //    would show on. The limit is per tab, and a pill for several tabs (or for
      //    all of them) takes a place on each of their bars.
      // Inputs: the pill, or an editor draft (its id and tabs are read; a new pill
      //    has no id yet), and the open tab's key. Outputs: null when the pin fits;
      //    else the key of the first tab whose bar already holds MAX_PINNED other
      //    pinned pills, the open tab first. "" is a tab that no pill names.
      // Dependencies: pinned. Runs on a press or when a pill list is built, never
      //    per frame; MAX_PILLS bounds the work.
      // Author: Moragar. Last modified: 2026-12-13.
      internal function pinBlock(param1:Object, param2:String):String
      {
         var id:String = param1 != null && param1.id != null ? String(param1.id) : "";
         var own:Array = param1 != null ? param1.tabs as Array : null;
         var every:Boolean = own == null || own.indexOf("*") >= 0;
         var tabs:Array = [];
         if(onTab(param1,param2)) { tabs.push(param2); }
         var i:int = 0;
         // A pill for all tabs is checked on each tab any pill names, and on a tab
         // none names (""), where only the pills for all tabs show.
         var from:Array = every ? this.pills : [param1];
         while(i < from.length)
         {
            var named:Array = from[i].tabs as Array;
            var n:int = 0;
            while(named != null && n < named.length)
            {
               var key:String = String(named[n]);
               if(key != "*" && tabs.indexOf(key) < 0) { tabs.push(key); }
               n++;
            }
            i++;
         }
         if(every && tabs.indexOf("") < 0) { tabs.push(""); }
         var t:int = 0;
         while(t < tabs.length)
         {
            // Only the pills the bar shows count (pinned): a flag past the limit, from
            // a profile older than the limit, takes no place.
            var list:Array = this.pinned(String(tabs[t]));
            var others:int = 0;
            i = 0;
            while(i < list.length)
            {
               if(String(list[i].id) != id) { others++; }
               i++;
            }
            if(others >= MAX_PINNED) { return String(tabs[t]); }
            t++;
         }
         return null;
      }

      // Purpose: the words shown when a pin is refused because a pills bar is full:
      //    one wording for the More list, Manage Pills and the pill editor.
      // Inputs: "" for the open tab's bar, or " on <tab name>" for another tab's.
      // Outputs: "Max 3 pinned - unpin one first", with an em dash.
      // Author: Moragar. Last modified: 2026-12-13.
      internal static function pinWarning(param1:String):String
      {
         return "Max " + MAX_PINNED + " pinned" + param1 + " \u2014 unpin one first";
      }

      // Purpose: pin a pill to the pills bar of a tab, or take it off.
      // Inputs: the pill id, the tab key, true to pin. Outputs: true when the pill's
      //    flag changed; false for an unknown pill, a pill already as asked, or a pin
      //    asked for while the tab has MAX_PINNED pinned. The flag is the pill's
      //    inRow, which the profile already saves, so the file format is unchanged;
      //    the caller saves (HorizonShipBuilder.savePills).
      //    A pill for several tabs, or for all of them, takes a place on each of
      //    their bars, so a pin is also refused while any of those is full (pinBlock).
      //    Before the change, the tab's pills flagged past the limit lose the flag:
      //    they were drawn as not pinned, and without this an unpin would put one of
      //    them on the bar in the place just freed.
      // Dependencies: pinned, pinBlock, forTab, byId.
      // Author: Moragar. Last modified: 2026-12-13.
      internal function setPin(param1:String, param2:String, param3:Boolean):Boolean
      {
         var p:Object = this.byId(param1);
         if(p == null) { return false; }
         var now:Array = this.pinned(param2);
         var has:Boolean = now.indexOf(p) >= 0;
         if(has == param3) { return false; }
         if(param3 && now.length >= MAX_PINNED) { return false; }
         if(param3 && this.pinBlock(p,param2) != null) { return false; }
         var list:Array = this.forTab(param2);
         var i:int = 0;
         while(i < list.length)
         {
            if(list[i].inRow == true && now.indexOf(list[i]) < 0) { list[i].inRow = false; }
            i++;
         }
         p.inRow = param3;
         return true;
      }

      internal function newId():String
      {
         var n:int = this.pills.length + 1;
         while(this.byId("p" + n) != null) { n++; }
         return "p" + n;
      }

      // Purpose: whether a pill names parts, wherever the game lists them, and does
      //    not only narrow the open tab.
      // Inputs: a pill or an editor draft. Outputs: true when a rule on the maker,
      //    the tag or the category has at least one value and decides the pill: with
      //    "match all" one such rule is enough (a part must pass it); with "match
      //    any" every rule with game data must be one, since a part could else pass
      //    on a limit alone. Those three are known for every part the game has
      //    listed, so the answer for a part of another tab is never a guess. A pill
      //    of limits only (class, value, size, a stat, can afford) is not such a
      //    pill: it narrows the tab it is used on.
      // Dependencies: hasBackend. Author: Moragar. Last modified: 2026-12-12.
      internal static function names(param1:Object):Boolean
      {
         var rules:Array = param1 != null ? param1.rules as Array : null;
         if(rules == null) { return false; }
         var named:int = 0;
         var other:int = 0;
         var i:int = 0;
         while(i < rules.length)
         {
            var field:String = String(rules[i].field);
            var values:Array = rules[i].values as Array;
            if((field == "maker" || field == "tag" || field == "category") && values != null && values.length > 0) { named++; }
            else if(hasBackend(field)) { other++; }
            i++;
         }
         return named > 0 && (String(param1.match) != "any" || other == 0);
      }

      // Purpose: whether a pill that is on lists parts of other tabs under the open
      //    tab's own (HsbBrowser.pillReach). Inputs: a pill or a draft. Outputs: true
      //    when it names parts (names) and applies to more than one tab: ALL TABS,
      //    or a list of several. A pill for one tab filters that tab only.
      // Dependencies: names. Author: Moragar. Last modified: 2026-12-12.
      internal static function reaches(param1:Object):Boolean
      {
         if(!names(param1)) { return false; }
         var tabs:Array = param1.tabs as Array;
         return tabs == null || tabs.indexOf("*") >= 0 || tabs.length > 1;
      }

      // Purpose: one text for what a pill asks: where it applies, how its rules are
      //    matched, and each rule. Two pills that filter alike have the same text,
      //    and an edit that changes what a pill keeps changes it, so a caller can
      //    keep an answer until the text differs. The name is not part of it.
      // Inputs: a pill or a draft. Outputs: the text. Dependencies: none.
      // Author: Moragar. Last modified: 2026-12-12.
      internal static function signature(param1:Object):String
      {
         var tabs:Array = param1.tabs as Array;
         var out:String = String(param1.match) + "\t" + (tabs != null ? tabs.join("\t") : "*");
         var rules:Array = param1.rules as Array;
         var i:int = 0;
         while(rules != null && i < rules.length)
         {
            var values:Array = rules[i].values as Array;
            out += "\n" + String(rules[i].field) + "\t" + String(rules[i].op) + "\t" + String(rules[i].value) + "\t" + (values != null ? values.join("\t") : "");
            i++;
         }
         return out;
      }

      // A pill is usable when at least one rule has game data behind it.
      internal static function usable(param1:Object):Boolean
      {
         var rules:Array = param1.rules as Array;
         if(rules == null) { return false; }
         var i:int = 0;
         while(i < rules.length)
         {
            if(hasBackend(String(rules[i].field))) { return true; }
            i++;
         }
         return false;
      }

      // Purpose: true when the row's family has no ship class. Any ship class can
      //    use that part, so a Class rule passes it. The family is already on the
      //    row from the maker index or the tab. This does not read the plugin.
      // Inputs: one part row. Outputs: true for Cockpit, Bay, Docker, Hab,
      //    Structural, Landing Gear, Fuel Tank and Cargo. The same families
      //    HsbBrowser.noClassFamily uses. A missing type is not no-class.
      // Dependencies: the row's partType. Author: Moragar. Last modified: 2026-12-28.
      private static function noClassFamily(param1:Object):Boolean
      {
         var kind:String = param1 != null && param1.partType != null ? String(param1.partType) : "";
         return kind == "Cockpit" || kind == "Bay" || kind == "Docker" || kind == "Hab" || kind == "Structural" || kind == "Landing Gear" || kind == "Fuel Tank" || kind == "Cargo";
      }

      // One rule against one part. "skip" means the field has no data on this tab at all;
      // "unknown" means this part's value is not known yet (not previewed).
      internal static function ruleState(param1:Object, param2:Object, param3:Object):String
      {
         var field:String = String(param1.field);
         if(!hasBackend(field)) { return "skip"; }
         var op:String = String(param1.op);
         var want:* = param1.value;
         var values:Array = param1.values as Array;
         var have:* = null;
         if(field == "maker") { have = param2.maker; }
         // The player's tag (Assign), stored as the subtype. A part with no tag fails.
         else if(field == "tag") { have = param2.subtype != null ? String(param2.subtype) : ""; }
         else if(field == "category")
         {
            // The stored category and the game tab are both labels. "Habs" matches
            // "Habs [Deimos]", "Habs (Misc)" and "Hab". An empty label does not
            // pass. A weapon row on the Weapons tab used to pass as "not known
            // yet", so checking Habs showed weapons and hid a hab whose label
            // was "Habs [Deimos]". A row that matches neither label fails.
            if(values == null || values.length == 0) { return "pass"; }
            var catText:String = param2.category != null ? String(param2.category) : "";
            var tabText:String = param2.tab != null ? String(param2.tab) : "";
            var c:int = 0;
            while(c < values.length)
            {
               var wantCat:String = String(values[c]);
               if(HsbBrowser.sameCategory(catText, wantCat) || HsbBrowser.sameCategory(tabText, wantCat)) { return "pass"; }
               c++;
            }
            return "fail";
         }
         else if(field == "size")
         {
            if(param3.sizes != true) { return "skip"; }
            have = param2.size != null && String(param2.size).length > 0 ? param2.size : "Unsized";
         }
         else if(field == "class")
         {
            // A family with no ship class passes any Class rule. The family is
            // already known, so this does not wait for a class letter. A
            // class-bearing part stays strict: A does not match B, C or M.
            // "" on a class-bearing part is a checked empty class and fails.
            // null stays unchecked, so an unpreviewed reactor is not hidden
            // before its class is known.
            if(noClassFamily(param2)) { return "pass"; }
            have = param2.cls;
            if(have != null && String(have).length == 0) { return "fail"; }
         }
         else if(field == "value") { have = param2.value; }
         else if(field == "canAfford")
         {
            if(param2.value == null || isNaN(Number(param3.credits))) { return "unknown"; }
            var fits:Boolean = Number(param2.value) <= Number(param3.credits);
            return fits == (want != false) ? "pass" : "fail";
         }
         else if(field.indexOf("stat:") == 0)
         {
            var id:String = field.substring(5);
            have = param2.stats != null ? param2.stats[id] : null;
            // The tab's list stat is known for every row (iStat1), previewed or not, so a rule on
            // it checks the whole tab instead of leaving it "not checked yet".
            if(have == null && param3.statId != null && id == String(param3.statId) && !isNaN(Number(param2.stat1))) { have = Number(param2.stat1); }
            if(have == null && param3.statIds != null && param3.statIds.indexOf(id) < 0) { return "skip"; }
         }
         if(have == null) { return "unknown"; }
         if(op == "anyOf")
         {
            if(values == null || values.length == 0) { return "pass"; }
            var text:String = String(have).toLowerCase();
            var i:int = 0;
            while(i < values.length)
            {
               if(String(values[i]).toLowerCase() == text) { return "pass"; }
               i++;
            }
            return "fail";
         }
         var n:Number = Number(have);
         var limit:Number = Number(want);
         if(isNaN(n) || isNaN(limit)) { return "unknown"; }
         if(op == "atLeast") { return n >= limit ? "pass" : "fail"; }
         if(op == "atMost") { return n <= limit ? "pass" : "fail"; }
         return "skip";
      }

      // 1 pass, 0 fail, 2 pass with unknown data (counted as "not checked yet"), -1 every rule
      // skipped (the pill is dimmed and filters nothing).
      internal static function test(param1:Object, param2:Object, param3:Object):int
      {
         var rules:Array = param1.rules as Array;
         if(rules == null || rules.length == 0) { return 1; }
         var any:Boolean = String(param1.match) == "any";
         var used:int = 0;
         var unknown:Boolean = false;
         var passed:int = 0;
         var i:int = 0;
         while(i < rules.length)
         {
            var s:String = ruleState(rules[i],param2,param3);
            if(s != "skip")
            {
               used++;
               if(s == "pass") { passed++; }
               else if(s == "unknown") { unknown = true; }
               else if(!any) { return 0; }
            }
            i++;
         }
         if(used == 0) { return -1; }
         if(any)
         {
            if(passed > 0) { return 1; }
            return unknown ? 2 : 0;
         }
         return unknown ? 2 : 1;
      }

      internal static function summary(param1:Object, param2:Object = null):String
      {
         var rules:Array = param1.rules as Array;
         if(rules == null) { return ""; }
         var bits:Array = [];
         var i:int = 0;
         while(i < rules.length && bits.length < 3)
         {
            var r:Object = rules[i];
            var label:String = fieldLabel(String(r.field),param2);
            // Mockup 3 wording: "Grav jump thrust at least 40", "Size 1x1, 2x1", "Can afford".
            if(r.values is Array) { bits.push(label + " " + (r.values as Array).join(", ")); }
            else if(String(r.op) == "is") { bits.push(label); }
            else { bits.push(label + " " + opLabel(String(r.op)) + " " + String(r.value)); }
            i++;
         }
         return bits.join(" \u00B7 ");
      }

      // Validates one pill object from any file. Returns a clean copy or null. Unknown keys are
      // kept only when their value is plain (text, number, true/false or null): a single-pill
      // file's pill sits two levels shallower than the profile stores it, so nested data could
      // push the saved profile past HsbJson.MAX_DEPTH and make it unreadable. The id becomes a
      // key of the on-list, so one that names a member of Object is dropped and load gives the
      // pill a new one.
      internal static function clean(param1:Object):Object
      {
         if(param1 == null || typeof param1 != "object") { return null; }
         var name:String = param1.name is String ? safeName(String(param1.name),MAX_NAME,false) : "";
         if(name.length == 0) { return null; }
         var id:String = param1.id is String ? String(param1.id).substring(0,32) : "";
         var out:Object = {"id":HsbJson.safeKey(id) ? id : "","name":name};
         var tabs:Array = [];
         if(param1.tabs is Array)
         {
            var t:int = 0;
            while(t < (param1.tabs as Array).length && t < 32)
            {
               if(param1.tabs[t] is String) { tabs.push(String(param1.tabs[t]) == "*" ? "*" : tabKey(String(param1.tabs[t]))); }
               t++;
            }
         }
         out.tabs = tabs.length > 0 ? tabs : ["*"];
         out.match = String(param1.match) == "any" ? "any" : "all";
         out.inRow = param1.inRow != false;
         var rules:Array = [];
         if(param1.rules is Array)
         {
            var r:int = 0;
            while(r < (param1.rules as Array).length && rules.length < MAX_RULES)
            {
               var rule:Object = cleanRule(param1.rules[r]);
               if(rule != null) { rules.push(rule); }
               r++;
            }
         }
         out.rules = rules;
         var cols:Array = null;
         if(param1.columns is Array)
         {
            cols = [];
            var c:int = 0;
            while(c < (param1.columns as Array).length && cols.length < MAX_COLUMNS)
            {
               var col:String = param1.columns[c] is String ? columnId(String(param1.columns[c])) : "";
               if(col.length > 0) { cols.push(col); }
               c++;
            }
         }
         out.columns = cols;
         var key:String;
         for(key in param1)
         {
            var extra:* = param1[key];
            var plain:Boolean = extra == null || extra is String || extra is Number || extra is Boolean;
            if(plain && out[key] === undefined && ["id","name","tabs","match","inRow","rules","columns"].indexOf(key) < 0) { out[key] = extra; }
         }
         return out;
      }

      private static function cleanRule(param1:Object):Object
      {
         if(param1 == null || typeof param1 != "object" || !(param1.field is String)) { return null; }
         var field:String = String(param1.field);
         if(field.indexOf("stat:") == 0) { field = "stat:" + columnId(field.substring(5)); }
         else if(FIELDS.indexOf(field) < 0) { return null; }
         var ops:Array = opsFor(field);
         var op:String = ops.indexOf(String(param1.op)) >= 0 ? String(param1.op) : String(ops[0]);
         var out:Object = {"field":field,"op":op};
         if(op == "anyOf")
         {
            var values:Array = [];
            if(param1.values is Array)
            {
               var i:int = 0;
               while(i < (param1.values as Array).length && values.length < 16)
               {
                  var v:* = param1.values[i];
                  if(v is String || v is Number) { values.push(String(v).substring(0,32)); }
                  i++;
               }
            }
            out.values = values;
         }
         else if(op == "is") { out.value = param1.value != false; }
         else
         {
            var n:Number = Number(param1.value);
            out.value = isNaN(n) ? 0 : n;
         }
         return out;
      }

      // Column and stat ids are lowercase letters and digits: the browser keys learned stats in
      // lowercase, so "Mass" in an ini or a pack must name the same column as "mass". The case
      // an id arrived in is kept as words for display until the game names that stat. An id
      // that names a member of Object ("constructor") is "", which callers skip.
      internal static function columnId(param1:String):String
      {
         var out:String = "";
         var i:int = 0;
         while(i < param1.length && out.length < 32)
         {
            var c:String = param1.charAt(i);
            if((c >= "a" && c <= "z") || (c >= "A" && c <= "Z") || (c >= "0" && c <= "9")) { out += c; }
            i++;
         }
         var id:String = out.toLowerCase();
         if(!HsbJson.safeKey(id)) { return ""; }
         if(id != out && spoken[id] == null) { spoken[id] = words(out,false); }
         return id;
      }

      // "GravJumpThrust" reads "Grav jump thrust"; with param2 set, "GravDrives" reads
      // "Grav Drives" (tab keys keep their capitals, as category names do).
      internal static function words(param1:String, param2:Boolean):String
      {
         var out:String = "";
         var i:int = 0;
         while(i < param1.length)
         {
            var c:String = param1.charAt(i);
            var prev:String = i > 0 ? param1.charAt(i - 1) : "";
            var upper:Boolean = c >= "A" && c <= "Z";
            var after:Boolean = (prev >= "a" && prev <= "z") || (prev >= "0" && prev <= "9");
            if(upper && after) { out += " "; }
            out += i == 0 || param2 ? c : c.toLowerCase();
            i++;
         }
         return out;
      }

      // The display name for an id the game has not named (yet): its words, or the id itself.
      internal static function spokenName(param1:String):String
      {
         return spoken[param1] != null ? String(spoken[param1]) : param1;
      }

      // Characters a typed pill or scheme name never keeps: they would break a scheme file's
      // Name= line or a profile line, or they read as nothing on screen.
      internal static const NAME_REFUSED:String = "\"\\|;=[]#";

      // Purpose: whether a typed character may go into a pill or scheme name.
      // Refused: control characters, DEL, the C1 block, every UTF-16 surrogate (so an emoji or
      //    other character outside the BMP is dropped, also from an older saved name), U+FFFE
      //    and U+FFFF, and NAME_REFUSED. A space is allowed while typing (safeName folds runs).
      internal static function nameChar(param1:int):Boolean
      {
         if(param1 < 32 || param1 == 127 || (param1 >= 0x80 && param1 < 0xA0)) { return false; }
         if(param1 >= 0xD800 && param1 <= 0xDFFF) { return false; }
         if(param1 >= 0xFFFE) { return false; }
         return NAME_REFUSED.indexOf(String.fromCharCode(param1)) < 0;
      }

      // Purpose: the name as it is stored: every character nameChar refuses is dropped (with
      //    param3 false, only the unprintable ones and surrogates, so names in older saves keep
      //    their punctuation),
      //    runs of spaces become one, the ends are trimmed and the length is capped at param2.
      internal static function safeName(param1:String, param2:int, param3:Boolean = true):String
      {
         if(param1 == null) { return ""; }
         var out:String = "";
         var space:Boolean = false;
         var i:int = 0;
         while(i < param1.length && out.length < param2)
         {
            var code:int = param1.charCodeAt(i);
            i++;
            if(code == 32 || code == 9 || code == 0xA0) { space = true; continue; }
            var keep:Boolean = param3 ? nameChar(code) : (code >= 32 && code != 127 && !(code >= 0x80 && code < 0xA0) && !(code >= 0xD800 && code <= 0xDFFF) && code < 0xFFFE);
            if(!keep) { continue; }
            if(space && out.length > 0 && out.length < param2 - 1) { out += " "; }
            space = false;
            out += String.fromCharCode(code);
         }
         return out.substring(0,param2);
      }

      internal static function trim(param1:String):String
      {
         return param1.replace(/^\s+|\s+$/g,"");
      }

      // Returns the number of pills loaded, or a LOAD_ result below zero. The pills and the kept
      // top-level keys change together, and only when the whole file was taken in.
      internal function load(param1:String):int
      {
         if(param1.length > HsbJson.MAX_CHARS) { return LOAD_TOO_BIG; }
         try
         {
            var data:* = HsbJson.parse(param1);
            if(data == null || typeof data != "object" || String(data.type) != PROFILE_TYPE) { return LOAD_BAD; }
            if(Number(data.version) > VERSION) { return LOAD_NEWER; }
            if(!(data.pills is Array)) { return LOAD_BAD; }
            var next:Array = [];
            var i:int = 0;
            while(i < (data.pills as Array).length && next.length < MAX_PILLS)
            {
               var p:Object = clean(data.pills[i]);
               if(p != null)
               {
                  if(String(p.id).length == 0 || this.idIn(next,String(p.id))) { p.id = "p" + (next.length + 1) + "x" + i; }
                  next.push(p);
               }
               i++;
            }
            var kept:Object = {};
            var key:String;
            for(key in data)
            {
               if(key != "type" && key != "version" && key != "pills") { kept[key] = data[key]; }
            }
            this.pills = next;
            this.keep = kept;
            return next.length;
         }
         catch(err:Error) { }
         return LOAD_FAILED;
      }

      private function idIn(param1:Array, param2:String):Boolean
      {
         var i:int = 0;
         while(i < param1.length)
         {
            if(String(param1[i].id) == param2) { return true; }
            i++;
         }
         return false;
      }

      internal function save():String
      {
         var out:Object = {"type":PROFILE_TYPE,"version":VERSION,"pills":this.pills};
         var key:String;
         for(key in this.keep) { out[key] = this.keep[key]; }
         return HsbJson.stringify(out);
      }

      internal static function pillFile(param1:Object):String
      {
         var copy:Object = {"type":PILL_TYPE,"version":VERSION};
         var key:String;
         for(key in param1)
         {
            if(key != "id") { copy[key] = param1[key]; }
         }
         return HsbJson.stringify(copy);
      }

      // Reads a shared pill or pack file. Returns {kind, name, author, description, pills,
      // columnSets} or null when the file cannot be used; it never throws.
      internal static function readShared(param1:String):Object
      {
         try { return readSharedText(param1); }
         catch(err:Error) { }
         return null;
      }

      private static function readSharedText(param1:String):Object
      {
         var data:* = HsbJson.parse(param1);
         if(data == null || typeof data != "object") { return null; }
         if(Number(data.version) > VERSION) { return null; }
         if(String(data.type) == PILL_TYPE)
         {
            var one:Object = clean(data);
            if(one == null) { return null; }
            return {"kind":"pill","name":one.name,"author":data.author is String ? String(data.author).substring(0,48) : "","description":data.description is String ? String(data.description).substring(0,200) : "","pills":[one],"columnSets":null};
         }
         if(String(data.type) != PACK_TYPE || !(data.pills is Array)) { return null; }
         var list:Array = [];
         var i:int = 0;
         while(i < (data.pills as Array).length && list.length < MAX_PILLS)
         {
            var p:Object = clean(data.pills[i]);
            if(p != null) { list.push(p); }
            i++;
         }
         if(list.length == 0) { return null; }
         var sets:Object = null;
         if(data.columnSets != null && typeof data.columnSets == "object")
         {
            sets = {};
            var tab:String;
            for(tab in data.columnSets)
            {
               if(data.columnSets[tab] is Array)
               {
                  var cols:Array = [];
                  var c:int = 0;
                  while(c < (data.columnSets[tab] as Array).length && cols.length < MAX_COLUMNS)
                  {
                     var id:String = data.columnSets[tab][c] is String ? columnId(String(data.columnSets[tab][c])) : "";
                     if(id.length > 0) { cols.push(id); }
                     c++;
                  }
                  sets[tabKey(tab)] = cols;
               }
            }
         }
         return {"kind":"pack","name":data.name is String ? String(data.name).substring(0,48) : "Pack","author":data.author is String ? String(data.author).substring(0,48) : "","description":data.description is String ? String(data.description).substring(0,200) : "","pills":list,"columnSets":sets};
      }

      // " (2)", " (3)"... until the name is free, within the 24-character limit.
      internal function freeName(param1:String):String
      {
         var n:int = 2;
         var base:String = param1;
         var name:String = param1;
         while(this.byName(name) != null && n < 100)
         {
            var tail:String = " (" + n + ")";
            name = base.substring(0,MAX_NAME - tail.length) + tail;
            n++;
         }
         return name;
      }
   }
}
