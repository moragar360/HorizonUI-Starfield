package
{
   import flash.display.Graphics;
   import flash.text.TextField;

   // Purpose: the ship builder's exit question (the game's ExitConfirmation_mc) in the
   //    builder's look: a dark rounded card in the middle of the screen, the game's
   //    header, the game's message, and the choices the game is offering, with their
   //    keys, over a sheet that dims the rest of the screen.
   // Inputs: the game's own clip, read and never changed. Its header and its message
   //    already hold the words the game translated. ExitConfirmationData.uType says
   //    which choices are live: 0 and 1 keep Accept (save and exit); 2, and any other
   //    value, hides it, which is the game's own rule. Through the hub: ControlMapData
   //    (the key or controller button of Accept, Exit and Cancel).
   // Outputs: drawing only, plus the game's own handlers. A press on a choice is handed
   //    to the game's clip as that choice's user event (the hub's pressNative). The
   //    game's button then does what it does for that key. Horizon sends no exit event
   //    of its own and does not decide whether the ship is saved.
   // Keys stay with the game. Its clip stays on the screen, unseen (the hub covers it
   //    with alpha, not by hiding it: the game only routes keys to this clip while it
   //    is visible), so Accept, Exit and Cancel work as before, on the keyboard, the
   //    mouse and a controller. Horizon takes no key here. The card does not move the
   //    game's focus: each choice keeps the key the game gave it, and Accept is the
   //    first choice when the game is offering it.
   // When it runs: on ExitConfirmationData (the hub), which arms a settle. Nothing runs
   //    on an idle frame or on a timer, and no file is read.
   // Fallback: gate() names what is missing; the hub then leaves the question to the game.
   // Privacy: the message is drawn, never logged.
   // Dependencies: HorizonShipBuilder (keyName, pressNative, hostClip, mark), HsbHangar
   //    (child, has), HsbKit, HsbBox.
   // Known limits: the clip, the fields and the message types were checked against the
   //    scripts of the current movie (Creation-Hub ExitConfirmation, game 1.16), not in
   //    the game. This is the ship editor's own clip, not the game's MessageBoxMenu, so
   //    no other menu's message box is drawn here.
   // Author: Moragar. Last modified: 2026-12-14.
   public class HsbExit extends HsbBox
   {
      // The game's exit question on the document.
      internal static const CLIP:String = "ExitConfirmation_mc";
      // The game's user events, in the order its button bar adds them, and the string
      // keys the game puts on those buttons. The English words are the fallback when a
      // language has not translated the key.
      internal static const ACCEPT:String = "Accept";
      internal static const EXIT:String = "Exit";
      internal static const CANCEL:String = "Cancel";
      private static const CHOICES:Array = [[ACCEPT,"$ACCEPT","ACCEPT"],[EXIT,"$CANCEL MODIFICATION","CANCEL MODIFICATION"],[CANCEL,"$BACK","BACK"]];
      private static const HEADER_KEY:String = "$ExitConfirmHeader";
      private static const HEADER_WORD:String = "EXIT";
      // The game's message types (ExitConfirmation): nominal, warning, and everything else.
      private static const NOMINAL:int = 0;
      private static const WARNING:int = 1;
      private static const ERROR:int = 2;
      // Where the game writes the words it already translated.
      private static const TITLE_PATH:Array = ["Header_mc","text_tf"];
      private static const HEAD_PATH:Array = ["Content_mc","ExitConfirmMessage_mc","Header_mc","text_tf"];
      private static const BODY_PATH:Array = ["Content_mc","ExitConfirmMessage_mc","Body_mc","text_tf"];
      // How dark the sheet over the rest of the screen is. Same as the rename card.
      private static const VEIL_ALPHA:Number = 0.35;
      private static const CARD_WIDTH:Number = 560;
      private static const PAD:Number = 22;
      private static const CAP_GAP:Number = 9;
      private static const CHOICE_GAP:Number = 22;
      private static const CHOICE_HEIGHT:Number = 26;

      private var hsb:HorizonShipBuilder;
      internal var showing:Boolean = false;
      // For the hub's Probe=1 line: the message type and how many choices were drawn.
      // Counts only. The message itself is never logged.
      internal var kind:int = ERROR;
      internal var choiceCount:int = 0;

      public function HsbExit(param1:HsbKit, param2:HorizonShipBuilder)
      {
         super(param1,"HsbExit");
         this.hsb = param2;
         this.show(false);
      }

      // A text field along a path of clip names, or null.
      private static function fieldAt(param1:Object, param2:Array):Object
      {
         var at:Object = param1;
         var i:int = 0;
         while(at != null && i < param2.length)
         {
            at = HsbHangar.child(at,String(param2[i]));
            i++;
         }
         return at;
      }

      // The words a game field already shows. A missing field, an empty field, or a
      // string key the game has not translated yet is "", so the caller can ask the
      // field to translate the key itself.
      private static function shown(param1:Object):String
      {
         var raw:Object = HsbHangar.child(param1,"text");
         if(raw == null) { return ""; }
         var text:String = String(raw);
         if(text.length == 0 || text.charAt(0) == "$") { return ""; }
         return text;
      }

      // The game's message type, kept in 0..2. Anything else is the game's error case.
      internal static function kindOf(param1:Object):int
      {
         var v:Object = HsbHangar.child(param1,"uType");
         if(v == null || isNaN(Number(v))) { return ERROR; }
         var n:int = int(Number(v));
         if(n < NOMINAL || n > ERROR) { return ERROR; }
         return n;
      }

      // Purpose: decide whether Horizon can draw the question from what the game has.
      // Inputs: the game's ExitConfirmation_mc clip, and the latest ExitConfirmationData.
      // Outputs: "" when the clip can take a user event, the three text fields are
      //    there, and the feed names a message type. Else one word for the log, the
      //    first thing missing. The hub then leaves the question to the game.
      // Dependencies: TITLE_PATH, HEAD_PATH, BODY_PATH, HsbHangar.child and has.
      // Author: Moragar. Last modified: 2026-12-14.
      internal static function gate(param1:Object, param2:Object):String
      {
         if(param1 == null) { return "clip:" + CLIP; }
         if(!HsbHangar.has(param1,"ProcessUserEvent")) { return "call:ProcessUserEvent"; }
         var paths:Array = [TITLE_PATH,HEAD_PATH,BODY_PATH];
         var p:int = 0;
         while(p < paths.length)
         {
            var path:Array = paths[p] as Array;
            var at:Object = param1;
            var i:int = 0;
            while(i < path.length)
            {
               at = HsbHangar.child(at,String(path[i]));
               if(at == null) { return "clip:" + path[i]; }
               i++;
            }
            if(!HsbHangar.has(at,"text")) { return "field:text"; }
            p++;
         }
         if(param2 == null) { return "data"; }
         if(HsbHangar.child(param2,"uType") == null || isNaN(Number(HsbHangar.child(param2,"uType")))) { return "data:uType"; }
         return "";
      }

      // Purpose: what the question is showing. Inputs: the game's clip and the latest
      //    ExitConfirmationData. Outputs: {kind, save (Accept is offered), title, head,
      //    body}. title, head and body are the game's own words when its fields have
      //    them; otherwise the feed's strings, which may still be string keys.
      // Dependencies: kindOf, shown, fieldAt.
      // Author: Moragar. Last modified: 2026-12-14.
      internal static function state(param1:Object, param2:Object):Object
      {
         var kind:int = kindOf(param2);
         var headFeed:Object = param2 != null ? HsbHangar.child(param2,"sHeaderText") : null;
         var bodyFeed:Object = param2 != null ? HsbHangar.child(param2,"sBodyText") : null;
         var title:String = shown(fieldAt(param1,TITLE_PATH));
         var head:String = shown(fieldAt(param1,HEAD_PATH));
         var body:String = shown(fieldAt(param1,BODY_PATH));
         if(head.length == 0 && headFeed != null) { head = String(headFeed); }
         if(body.length == 0 && bodyFeed != null) { body = String(bodyFeed); }
         return {"kind":kind,"save":kind == NOMINAL || kind == WARNING,"title":title,"head":head,"body":body};
      }

      // Purpose: show or hide the card. Inputs: whether Horizon draws it.
      // Outputs: the card's visibility. Turning it off empties it, so it keeps no
      //    message and takes no press.
      internal function show(param1:Boolean):void
      {
         if(!param1 && this.showing)
         {
            this.wipe();
            this.boxW = 0;
            this.boxH = 0;
            this.choiceCount = 0;
         }
         this.showing = param1;
         this.visible = param1;
      }

      // A wrapped block of the game's words. The field translates a string key.
      private function block(param1:String, param2:Number, param3:uint, param4:Boolean, param5:Number):TextField
      {
         var tf:TextField = this.kit.text(param2,param3,param4);
         tf.multiline = true;
         tf.wordWrap = true;
         tf.width = param5;
         this.kit.put(tf,param1);
         tf.height = tf.textHeight + 6;
         return tf;
      }

      // Purpose: draw the card from the game's clip and the latest feed.
      // Inputs: the width and the height of the screen in the card's own units (the
      //    hub centers the card, so the sheet behind it is that rectangle around the
      //    card's middle).
      // Outputs: the sheet, the card, the header, the message in the flight-check
      //    message colors, and the choices the game is offering, each with its key.
      //    Accept is left out when the game has disabled it. The card's size is set.
      // Dependencies: the hub calls this only while the card is shown and gate() passed.
      //    Painted on a change, never per frame.
      // Author: Moragar. Last modified: 2026-12-14.
      internal function paintCard(param1:Number, param2:Number):void
      {
         this.wipe();
         this.boxW = 0;
         this.boxH = 0;
         var s:Object = state(HsbHangar.child(this.hsb.hostClip(),CLIP),this.hsb.dExit);
         var kind:int = int(s.kind);
         this.kind = kind;
         var save:Boolean = s.save == true;
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var items:Array = [];
         var choicesW:Number = 0;
         var n:int = 0;
         var i:int = 0;
         while(i < CHOICES.length)
         {
            var event:String = String(CHOICES[i][0]);
            if(event == ACCEPT && !save) { i++; continue; }
            var cap:String = this.hsb.keyName(event);
            var lab:TextField = k.text(13,HsbKit.TEXT,false,1.5);
            k.putCaps(lab,String(CHOICES[i][1]),String(CHOICES[i][2]));
            k.fit(lab);
            var itemW:Number = (cap.length > 0 ? k.keycapWidth(cap) + CAP_GAP : 0) + lab.width;
            items.push({"event":event,"cap":cap,"lab":lab,"w":itemW});
            choicesW += itemW + (n > 0 ? CHOICE_GAP : 0);
            n++;
            i++;
         }
         this.choiceCount = n;
         var w:Number = Math.max(k.u(CARD_WIDTH),choicesW + PAD * 2);
         var inner:Number = w - PAD * 2;
         var head:TextField = k.text(14,k.accent,true,2);
         if(String(s.title).length > 0) { k.put(head,String(s.title).toUpperCase()); }
         else { k.putCaps(head,HEADER_KEY,HEADER_WORD); }
         k.fit(head,inner);
         var ink:uint = kind == ERROR ? HsbKit.RED : (kind == WARNING ? HsbKit.ORANGE : HsbKit.TEXT);
         var msgHead:TextField = this.block(String(s.head),15,ink,kind != NOMINAL,inner - (kind == NOMINAL ? 30 : 40));
         var msgBody:TextField = null;
         if(String(s.body).length > 0) { msgBody = this.block(String(s.body),13,kind == ERROR ? HsbKit.TEXT : HsbKit.LABEL,false,msgHead.width); }
         var y:Number = PAD - 4;
         this.add(head,PAD,y);
         y += head.height + 12;
         var msgH:Number = msgHead.height + (msgBody != null ? msgBody.height + 2 : 0);
         if(kind == ERROR)
         {
            var boxH:Number = msgH + 24;
            k.fill(g,PAD,y,inner,boxH,10,HsbKit.RED_BG,1);
            k.fill(g,PAD - 6,y + 10,3,boxH - 20,1.5,HsbKit.RED,1);
            k.icon(g,"xCircle",PAD + 10,y + 12,20,HsbKit.RED,1);
            this.add(msgHead,PAD + 40,y + 10);
            if(msgBody != null) { this.add(msgBody,PAD + 40,y + 10 + msgHead.height); }
            y += boxH;
         }
         else if(kind == WARNING)
         {
            k.icon(g,"warn",PAD,y,20,HsbKit.ORANGE,1);
            this.add(msgHead,PAD + 30,y);
            if(msgBody != null) { this.add(msgBody,PAD + 30,y + msgHead.height); }
            y += Math.max(k.u(28),msgH);
         }
         else
         {
            k.icon(g,"checkCircle",PAD,y + (k.u(28) - 20) / 2,20,HsbKit.GREEN,1);
            this.add(msgHead,PAD + 30,y);
            if(msgBody != null) { this.add(msgBody,PAD + 30,y + msgHead.height); }
            y += Math.max(k.u(28),msgH);
         }
         y += 16;
         var rowH:Number = k.u(CHOICE_HEIGHT);
         var capH:Number = k.u(22);
         var x:Number = (w - choicesW) / 2;
         i = 0;
         while(i < items.length)
         {
            var it:Object = items[i];
            var start:Number = x;
            if(String(it.cap).length > 0) { x += k.keycap(this,x,y + (rowH - capH) / 2,String(it.cap),HsbKit.LABEL) + CAP_GAP; }
            this.add(it.lab as TextField,x,y + (rowH - (it.lab as TextField).height) / 2);
            x += (it.lab as TextField).width;
            this.hit(start - CHOICE_GAP / 2,y - 4,x - start + CHOICE_GAP,rowH + 8,"press",String(it.event));
            x += CHOICE_GAP;
            i++;
         }
         var h:Number = y + rowH + PAD - 6;
         k.fill(this.graphics,(w - param1) / 2,(h - param2) / 2,param1,param2,0,0x000000,VEIL_ALPHA);
         k.card(this.graphics,0,0,w,h,14);
         this.boxW = w;
         this.boxH = h;
      }

      // Purpose: act on a press. Inputs: the control's id and data (the user event).
      // Outputs: "press" hands that event to the game's own clip, whose button then
      //    acts as it does for its key. The card is marked so the next settle reads
      //    whatever the game did. Dependencies: the hub's pressNative and mark.
      // Author: Moragar. Last modified: 2026-12-14.
      override internal function onAct(param1:String, param2:*):void
      {
         if(param1 != "press") { return; }
         var clip:Object = HsbHangar.child(this.hsb.hostClip(),CLIP);
         if(this.hsb.pressNative(clip,String(param2))) { this.hsb.mark("Exit"); }
      }
   }
}
