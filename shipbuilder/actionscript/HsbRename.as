package
{
   import flash.display.Graphics;
   import flash.events.Event;
   import flash.text.TextField;

   // Purpose: the Rename Ship screen (the game's ShipRename_mc: a header, the ship's name
   //    and the prompts Rename, Confirm and Cancel) in the builder's look: a dark rounded
   //    card in the middle of the screen with the game's header, the name in a field, and
   //    the three prompts with their keys, over a sheet that dims the rest of the screen.
   // Inputs: the game's own clip, read and never changed: the name field inside it
   //    (ShipName_mc.Text_mc.text_tf) says what the name is, whether the player is typing
   //    (the game makes it an input field then), where the caret is and what is selected.
   //    Through the hub: ControlMapData (the three keys, for the keyboard or a controller).
   // Outputs: drawing only, plus the game's own handlers: a press on a prompt is handed to
   //    the game's clip as that prompt's user event (the hub's pressNative), so the game's
   //    own button acts; a press on the name starts the rename as the Rename prompt does,
   //    or, while the player types, puts the game's caret at the pressed letter.
   // Keys and typing stay with the game. Its clip stays on the screen unseen (the hub covers
   //    it), so its field keeps the keyboard, the name is typed into it as before, and the
   //    keys and controller buttons of Rename, Confirm and Cancel work as before. Horizon
   //    takes no key here and holds no text of its own: the card repeats the game's field.
   // When it runs: on the three rename feeds (the hub), and while the card is up on the key
   //    and change events of the game's clip (watch), which only arm the hub's settle; the
   //    hub then asks moved() on its passes after an event and repaints when the field no
   //    longer shows what the card drew. Nothing runs on an idle frame or on a timer, and
   //    no file is read. The listeners are on the game's clip only while the card is up.
   // Fallback: gate() names what is missing; the hub then leaves the screen to the game.
   // Privacy: the ship's name is drawn and compared, never logged.
   // Dependencies: HorizonShipBuilder (keyName, pressNative, hostClip, mark, settle),
   //    HsbHangar (its readers of a game clip), HsbKit, HsbBox.
   // Known limits: the clip, field and event names were checked against the scripts of the
   //    current movie (game 1.16.244.0), not in the game. The caret is a character and does
   //    not blink. The card is off when Layout/HangarRestyle is 0, with the hangar page.
   // Author: Moragar. Last modified: 2026-12-12.
   public class HsbRename extends HsbBox
   {
      // The game's rename screen on the document, and the way to its name field.
      internal static const CLIP:String = "ShipRename_mc";
      internal static const NAME_PATH:Array = ["ShipName_mc","Text_mc","text_tf"];
      // The game's feeds its own screen reads: it opens or closes, typing starts or ends,
      // the name changed (a name typed on a controller's keyboard comes this way).
      internal static const FEEDS:Array = ["ShipRenameInitialization","ShipRenameData","ShipRenameDisplayUpdate"];
      // The user events of the game's three prompts, and their labels in the game's words.
      internal static const RENAME:String = "Rename";
      internal static const ACCEPT:String = "Accept";
      internal static const CANCEL:String = "Cancel";
      private static const PROMPTS:Array = [[RENAME,"$RENAME","RENAME"],[ACCEPT,"$CONFIRM","CONFIRM"],[CANCEL,"$CANCEL","CANCEL"]];
      private static const HEADER_KEY:String = "$ShipRenameHeader";
      private static const HEADER_WORD:String = "NAME";
      // A text field's type while the player types into it.
      private static const INPUT:String = "input";
      // The game clip's events after which its name field may show something new.
      private static const WATCHED:Array = ["keyDown","keyUp","change"];
      // The caret, as in Horizon's other fields.
      private static const CARET:String = "|";
      // A text field keeps this much room left of its first letter.
      private static const GUTTER:Number = 2;
      // How dark the sheet over the rest of the screen is.
      private static const VEIL_ALPHA:Number = 0.35;
      // How much of the accent color the marked part of the name has behind it.
      private static const MARK_MIX:Number = 0.45;
      // Lengths at 1920x1080 (grown with the text in the large-text movie).
      private static const CARD_WIDTH:Number = 440;
      private static const FIELD_HEIGHT:Number = 46;
      private static const PROMPT_HEIGHT:Number = 26;
      private static const COUNT_WIDTH:Number = 64;
      private static const PAD:Number = 22;
      private static const FIELD_PAD:Number = 14;
      private static const ICON:Number = 12;
      private static const CAP_GAP:Number = 9;
      private static const PROMPT_GAP:Number = 22;

      private var hsb:HorizonShipBuilder;
      internal var showing:Boolean = false;
      // What the card last drew (stamp): compared with the game's field after an event.
      private var drawn:String = "";
      // For the hub's Probe=1 line: whether the last paint drew a field being typed into,
      // and how many letters it drew. Counts only.
      internal var editing:Boolean = false;
      internal var nameLength:int = 0;
      // The game clip that is listened to, and the one listener it has.
      private var watched:Object;
      private var heard:Function;
      // Where the drawn name starts, the text as drawn and the caret's place in it (-1:
      // none), and where the last press on the field was: what a press needs to find a letter.
      private var textLeft:Number = 0;
      private var shownText:String = "";
      private var shownCaret:int = -1;
      private var pressX:Number = 0;

      public function HsbRename(param1:HsbKit, param2:HorizonShipBuilder)
      {
         super(param1,"HsbRename");
         this.hsb = param2;
         this.show(false);
      }

      // ---- what the game shows (no drawing; tested under Node) ------------------------------

      // The game's name field inside its rename clip, or null.
      internal static function nameField(param1:Object):Object
      {
         var at:Object = param1;
         var i:int = 0;
         while(at != null && i < NAME_PATH.length)
         {
            at = HsbHangar.child(at,String(NAME_PATH[i]));
            i++;
         }
         return at;
      }

      // A whole number a game object holds, or the fallback when it holds none.
      private static function whole(param1:Object, param2:String, param3:int):int
      {
         var v:Object = HsbHangar.child(param1,param2);
         return v == null || isNaN(Number(v)) ? param3 : int(Number(v));
      }

      // Purpose: decide whether Horizon can draw the screen from what the game has.
      // Inputs: the game's ShipRename_mc clip.
      // Outputs: "" when everything the card reads and calls is there; else one word for
      //    the log: the first thing missing ("clip:ShipRename_mc", "clip:Text_mc",
      //    "field:text", "field:type", "call:ProcessUserEvent"). The hub then leaves the
      //    screen to the game. Dependencies: NAME_PATH, HsbHangar.child and has.
      // Author: Moragar. Last modified: 2026-12-12.
      internal static function gate(param1:Object):String
      {
         if(param1 == null) { return "clip:" + CLIP; }
         var at:Object = param1;
         var i:int = 0;
         while(i < NAME_PATH.length)
         {
            at = HsbHangar.child(at,String(NAME_PATH[i]));
            if(at == null) { return "clip:" + NAME_PATH[i]; }
            i++;
         }
         if(!HsbHangar.has(at,"text")) { return "field:text"; }
         if(!HsbHangar.has(at,"type")) { return "field:type"; }
         if(!HsbHangar.has(param1,"ProcessUserEvent")) { return "call:ProcessUserEvent"; }
         return "";
      }

      // Purpose: what the game's name field shows now. Inputs: the game's ShipRename_mc clip.
      // Outputs: {text, edit (the player is typing), caret, begin and end (the marked part;
      //    equal when nothing is marked), max (the most letters the game takes, 0 when it
      //    names no limit)}. Outside typing the caret is -1 and nothing is marked. Every
      //    index is kept inside the text. Dependencies: nameField.
      // Author: Moragar. Last modified: 2026-12-12.
      internal static function state(param1:Object):Object
      {
         var field:Object = nameField(param1);
         var raw:Object = HsbHangar.child(field,"text");
         var text:String = raw == null ? "" : String(raw);
         var edit:Boolean = String(HsbHangar.child(field,"type")) == INPUT;
         var n:int = text.length;
         var caret:int = edit ? Math.max(0,Math.min(n,whole(field,"caretIndex",n))) : -1;
         var begin:int = edit ? Math.max(0,Math.min(n,whole(field,"selectionBeginIndex",caret))) : 0;
         var end:int = edit ? Math.max(begin,Math.min(n,whole(field,"selectionEndIndex",caret))) : 0;
         return {"text":text,"edit":edit,"caret":caret,"begin":begin,"end":end,"max":edit ? Math.max(0,whole(field,"maxChars",0)) : 0};
      }

      // What state() answered, as one word. Kept in memory to compare; never logged.
      internal static function stamp(param1:Object):String
      {
         return (param1.edit == true ? "1" : "0") + "," + int(param1.caret) + "," + int(param1.begin) + "," + int(param1.end) + "," + int(param1.max) + ":" + String(param1.text);
      }

      // ---- state ------------------------------------------------------------------------

      // Purpose: show or hide the card. Inputs: whether Horizon draws it.
      // Outputs: the card's visibility, and the game's clip listened to only while the
      //    card is up. Turning off empties the card, so no name is kept and it takes no press.
      internal function show(param1:Boolean):void
      {
         if(!param1 && this.showing)
         {
            this.wipe();
            this.boxW = 0;
            this.boxH = 0;
            this.drawn = "";
            this.shownText = "";
            this.shownCaret = -1;
            this.nameLength = 0;
            this.editing = false;
         }
         this.watch(param1 ? HsbHangar.child(this.hsb.hostClip(),CLIP) : null);
         this.showing = param1;
         this.visible = param1;
      }

      // Purpose: hear the game's rename clip while the card stands in for it, so a typed
      //    letter, a moved caret or a new mark is followed without looking every frame.
      // Inputs: the game's clip, or null to stop. Outputs: one listener on the clip for
      //    each of WATCHED (a key or a change in the name field passes up through the
      //    clip), taken off the clip listened to before. The listener only arms the hub's
      //    settle; the hub's next passes ask moved(). A clip that is already listened to
      //    is left alone. Dependencies: the hub's settle. Called from show only.
      // Author: Moragar. Last modified: 2026-12-12.
      private function watch(param1:Object):void
      {
         if(param1 == this.watched) { return; }
         var i:int = 0;
         if(this.watched != null)
         {
            try
            {
               while(i < WATCHED.length)
               {
                  this.watched.removeEventListener(String(WATCHED[i]),this.heard);
                  i++;
               }
            }
            catch(err:Error) { }
         }
         this.watched = null;
         if(param1 == null) { return; }
         var self:HsbRename = this;
         if(this.heard == null) { this.heard = function(param2:Event):void { self.hsb.settle(); }; }
         try
         {
            i = 0;
            while(i < WATCHED.length)
            {
               param1.addEventListener(String(WATCHED[i]),this.heard,false,0,true);
               i++;
            }
            this.watched = param1;
         }
         catch(err2:Error) { }
      }

      // Purpose: catch what the game's field changed without a feed (a typed letter, the
      //    caret, the mark, the start or the end of typing). Inputs: none (the game's
      //    field). Outputs: true when it no longer shows what the card drew.
      // Dependencies: the hub asks on its settle passes after an event while the card is
      //    drawn, never on an idle frame. One field is read, nothing is drawn.
      internal function moved():Boolean
      {
         return this.showing && stamp(state(HsbHangar.child(this.hsb.hostClip(),CLIP))) != this.drawn;
      }

      // ---- drawing ------------------------------------------------------------------------

      // The width of a piece of the name as the field draws it. One throwaway field, dropped
      // at the card's next wipe.
      private function widthOf(param1:String):Number
      {
         if(param1.length == 0) { return 0; }
         var tf:TextField = this.kit.text(18,HsbKit.TEXT,true);
         this.kit.put(tf,param1);
         return tf.textWidth;
      }

      // Purpose: draw the card from the game's field. Inputs: the width and the height of
      //    the screen in the card's own units (the hub centers the card on the screen, so
      //    the sheet behind it is that rectangle around the card's middle).
      // Outputs: the sheet, the card, the header, the field with the name (the caret or
      //    the marked part while the player types, and how many letters of the game's
      //    limit are used), and the three prompts with their keys; the card's size set;
      //    the hub places it next. Dependencies: the hub calls this only while the card
      //    is shown and gate() passed. Painted on a change, never per frame.
      // Author: Moragar. Last modified: 2026-12-12.
      internal function paintCard(param1:Number, param2:Number):void
      {
         this.wipe();
         this.boxW = 0;
         this.boxH = 0;
         var s:Object = state(HsbHangar.child(this.hsb.hostClip(),CLIP));
         this.drawn = stamp(s);
         var text:String = String(s.text);
         var edit:Boolean = s.edit == true;
         this.editing = edit;
         this.nameLength = text.length;
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         // The prompts first: a translation may make them wider than the card.
         var items:Array = [];
         var promptsW:Number = 0;
         var i:int = 0;
         while(i < PROMPTS.length)
         {
            var cap:String = this.hsb.keyName(String(PROMPTS[i][0]));
            var lab:TextField = k.text(13,HsbKit.TEXT,false,1.5);
            k.putCaps(lab,String(PROMPTS[i][1]),String(PROMPTS[i][2]));
            k.fit(lab);
            var itemW:Number = (cap.length > 0 ? k.keycapWidth(cap) + CAP_GAP : 0) + lab.width;
            items.push({"event":String(PROMPTS[i][0]),"cap":cap,"lab":lab,"w":itemW});
            promptsW += itemW + (i > 0 ? PROMPT_GAP : 0);
            i++;
         }
         var w:Number = Math.max(k.u(CARD_WIDTH),promptsW + PAD * 2);
         var head:TextField = k.text(14,k.accent,true,2);
         k.putCaps(head,HEADER_KEY,HEADER_WORD);
         k.fit(head,w - PAD * 2);
         var y:Number = PAD - 4;
         this.add(head,PAD,y);
         y += head.height + 10;
         // The field: lit while the player types.
         var fieldH:Number = k.u(FIELD_HEIGHT);
         var fieldW:Number = w - PAD * 2;
         k.fill(g,PAD,y,fieldW,fieldH,8,HsbKit.FIELD,1);
         k.outline(g,PAD,y,fieldW,fieldH,8,edit ? k.accent : HsbKit.EDGE_HI,1);
         k.icon(g,"diamond",PAD + FIELD_PAD,y + (fieldH - ICON) / 2,ICON,k.accent,1);
         var textX:Number = PAD + FIELD_PAD + ICON + 10;
         var countW:Number = int(s.max) > 0 ? k.u(COUNT_WIDTH) : 0;
         var marked:Boolean = edit && int(s.end) > int(s.begin);
         var caretOn:Boolean = edit && !marked;
         this.shownCaret = caretOn ? int(s.caret) : -1;
         this.shownText = caretOn ? text.substring(0,int(s.caret)) + CARET + text.substring(int(s.caret)) : text;
         this.textLeft = textX + GUTTER;
         if(marked)
         {
            var markLeft:Number = this.widthOf(text.substring(0,int(s.begin)));
            var markRight:Number = this.widthOf(text.substring(0,int(s.end)));
            k.fill(g,this.textLeft + markLeft - 1,y + 8,markRight - markLeft + 2,fieldH - 16,3,k.accentDim(MARK_MIX),1);
         }
         var nameText:TextField = k.text(18,HsbKit.TEXT,true);
         k.put(nameText,this.shownText);
         k.fit(nameText,fieldW - (textX - PAD) - FIELD_PAD - countW);
         this.add(nameText,textX,y + (fieldH - nameText.height) / 2);
         if(countW > 0)
         {
            var count:TextField = k.text(13,HsbKit.LABEL,false,0,"right");
            k.put(count,text.length + " / " + int(s.max));
            count.width = countW;
            this.add(count,PAD + fieldW - FIELD_PAD - countW,y + (fieldH - count.height) / 2);
         }
         this.hit(PAD,y,fieldW,fieldH,"field");
         y += fieldH + 16;
         // The prompts, in the middle: the key, then the game's word.
         var rowH:Number = k.u(PROMPT_HEIGHT);
         var capH:Number = k.u(22);
         var x:Number = (w - promptsW) / 2;
         i = 0;
         while(i < items.length)
         {
            var it:Object = items[i];
            var start:Number = x;
            if(String(it.cap).length > 0) { x += k.keycap(this,x,y + (rowH - capH) / 2,String(it.cap),HsbKit.LABEL) + CAP_GAP; }
            this.add(it.lab as TextField,x,y + (rowH - (it.lab as TextField).height) / 2);
            x += (it.lab as TextField).width;
            this.hit(start - PROMPT_GAP / 2,y - 4,x - start + PROMPT_GAP,rowH + 8,"press",String(it.event));
            x += PROMPT_GAP;
            i++;
         }
         var h:Number = y + rowH + PAD - 6;
         // The sheet over the rest of the screen, then the card on it. Both go into the
         // box's own graphics, which sit under everything else drawn here.
         k.fill(this.graphics,(w - param1) / 2,(h - param2) / 2,param1,param2,0,0x000000,VEIL_ALPHA);
         k.card(this.graphics,0,0,w,h,14);
         this.boxW = w;
         this.boxH = h;
      }

      // ---- input (pointer only; keys and typing stay with the game) -------------------------

      // Keeps where a press on the field was, for onAct. Never a drag.
      override internal function onPress(param1:Object, param2:Number, param3:Number):Boolean
      {
         this.pressX = this.localX(param2);
         return false;
      }

      // Purpose: put the game's caret at the letter that was pressed, as a click in the
      //    game's own field does. Inputs: the game's name field. Outputs: the game's
      //    caret set between the two letters nearest to the press (its own setSelection),
      //    and the card marked. Dependencies: pressX (onPress), textLeft, shownText and
      //    shownCaret (paintCard). At most one text is measured per letter, on a press.
      private function caretTo(param1:Object):void
      {
         var best:int = 0;
         var gap:Number = Math.abs(this.pressX - this.textLeft);
         var i:int = 1;
         while(i <= this.shownText.length)
         {
            var d:Number = Math.abs(this.pressX - this.textLeft - this.widthOf(this.shownText.substring(0,i)));
            if(d < gap)
            {
               gap = d;
               best = i;
            }
            i++;
         }
         // The drawn text holds the caret: a letter after it is one place further left in the name.
         if(this.shownCaret >= 0 && best > this.shownCaret) { best--; }
         try { param1.setSelection(best,best); }
         catch(err:Error) { }
         this.hsb.mark("Rename");
      }

      // Purpose: act on a press. Inputs: the control's id and data.
      // Outputs: "press" hands the prompt's user event to the game's own clip, whose
      //    button then acts as it does for its key; "field" starts the rename as the
      //    Rename prompt does, or moves the caret while the player types. The card is
      //    then marked, so it is redrawn from what the game shows after it answered.
      // Dependencies: the hub's pressNative and mark.
      // Author: Moragar. Last modified: 2026-12-12.
      override internal function onAct(param1:String, param2:*):void
      {
         var clip:Object = HsbHangar.child(this.hsb.hostClip(),CLIP);
         switch(param1)
         {
            case "press":
               if(this.hsb.pressNative(clip,String(param2))) { this.hsb.mark("Rename"); }
               break;
            case "field":
               if(state(clip).edit == true) { this.caretTo(nameField(clip)); }
               else if(this.hsb.pressNative(clip,RENAME)) { this.hsb.mark("Rename"); }
               break;
         }
      }
   }
}
