package
{
   import Shared.GlobalFunc;
   import flash.display.Bitmap;
   import flash.display.BitmapData;
   import flash.display.DisplayObject;
   import flash.display.Graphics;
   import flash.display.Sprite;
   import flash.geom.Matrix;
   import flash.system.Capabilities;
   import flash.text.TextField;
   import flash.text.TextFormat;
   import flash.text.TextLineMetrics;
   import flash.utils.Dictionary;

   // Purpose: the builder's whole look in one place: colors measured from the approved gold
   //    mockups, text on one embedded face (Exo 2 SemiBold, else the editor's own), panel and control shapes, vector icons, and the
   //    vanilla number format.
   // Inputs: the accent and card opacity from the user settings; the proven face names.
   // Outputs: TextFields and drawing into Graphics. It holds no game state.
   // Dependencies: Shared.GlobalFunc (FormatNumberToString), already inside the vanilla movie.
   // Author: Moragar. Last modified: 2026-12-09.
   public class HsbKit
   {
      internal static const FILL:uint = 0x0B1016;
      internal static const EDGE:uint = 0x22292E;
      internal static const EDGE_HI:uint = 0x3A444B;
      internal static const ROW:uint = 0x181E24;
      internal static const ROW_OPEN:uint = 0x1F2429;
      internal static const HEAD:uint = 0x192027;
      internal static const FIELD:uint = 0x0E1419;
      // Every selected row in the gold mockups uses this dark teal, whatever the accent.
      internal static const SELECT:uint = 0x142D33;
      internal static const TEXT:uint = 0xF2F4F5;
      internal static const LABEL:uint = 0xB4BBC0;
      internal static const MUTED:uint = 0x8A9298;
      internal static const DIM:uint = 0x5C646A;
      internal static const GREEN:uint = 0x6FE3A6;
      internal static const GREEN_BG:uint = 0x16302A;
      internal static const RED:uint = 0xFF6A6A;
      internal static const RED_BG:uint = 0x34191D;
      // Attention states: the gold accent is too close to amber, so warnings are orange (D6).
      internal static const ORANGE:uint = 0xF28A4F;
      internal static const ORANGE_BG:uint = 0x2E1D12;
      internal static const INK_ON_ACCENT:uint = 0x15130A;
      // A drawn glyph is ink. A blank picture (every sample under this alpha) is not.
      internal static const INK_ALPHA:uint = 16;
      internal static const INK_COUNT:int = 8;
      // Room around a button label (11 each side).
      private static const BUTTON_PAD:Number = 22;
      // The one face every Horizon label asks for: Exo 2 SemiBold, by the same mapped name the
      // main HUD uses for its text. A mapped $ name is what renders here (FontStrip cells c1-c5).
      internal static const FACE:String = "$Horizon_Font";
      // Used when FACE does not read back in this movie (no Exo 2 library or map): the
      // vanilla editor's own face, proven by the clone cells.
      internal static const FACE_FALLBACK:String = "$NB_Grotesk_Semibold";
      // A field whose face did not resolve reads back the player's default serif at exactly this
      // many px per letter
      // (every unresolved probe row in game: 54/9 through 84/14). Both real faces measure about
      // 6.5-6.8 on "Ab12 exo" at 13 px, so a 0.05 band around 6 cannot catch them. A face that
      // averages 5.95-6.05 px would be misread as unresolved; neither face here does.
      private static const TOFU_PER:Number = 6;

      internal var accent:uint = 0xE8C547;
      internal var opacity:Number = 0.94;
      internal var lrg:Boolean = false;
      // True while Settings paints: its text uses the HUD Settings scale (13 px body and
      // labels, the same in the large movie), not the 20% large-movie growth.
      internal var flat:Boolean = false;
      internal var face:String = "";
      internal var boldFace:String = "";
      // fontStyle of the chosen faces. "boldItalic" sets both flags. A regular face sets neither.
      internal var faceStyle:String = "";
      internal var boldStyle:String = "";
      internal var embed:Boolean = false;
      // True after the first BitmapData.draw error 2077 in this open. No later draw is tried.
      internal var drawBlocked:Boolean = false;
      // Set by useFace: true while the labels use FACE_FALLBACK. faceNote is its FONT face line,
      // logged only with FontStrip=1. It names faces by index (0 FACE, 1 FACE_FALLBACK); read=
      // and fbRead= are font readbacks, like the FONT clone and FONT field lines.
      internal var faceFallback:Boolean = false;
      internal var faceNote:String = "";
      // Set by the hub before useFace. Match uses Horizon's face when that menu
      // sent one. Otherwise shipFont is the player's own pick. Read once per
      // open and again when the setting changes. Never read on a frame.
      internal var matchHorizon:Boolean = true;
      internal var horizonFound:Boolean = false;
      internal var horizonFace:String = "";
      internal var shipFont:String = "Exo2";
      private var wantFace:String = "";
      private var fields:Array = [];
      // Each label's intended color (text()'s color, or put()'s override), keyed by field with
      // weak keys. freshFormat reads it first, so a label never depends on the getter for color.
      private var inks:Dictionary = new Dictionary(true);
      // One real label's setup, read back after each step (FontStrip=1 only: armTrace is called
      // from the strip). Off, it costs one null test per call.
      private var traceArmed:Boolean = false;
      private var traceTf:TextField = null;
      private var traceSteps:Array = null;

      public function HsbKit()
      {
         super();
      }

      // Text sizes grow 20% in the large-font movie, with a 13 px floor (15 in the large
      // movie, outside Settings). Settings (flat) uses the 13 px floor in both movies and
      // does not grow.
      internal function size(param1:Number):int
      {
         var grow:Boolean = this.lrg && !this.flat;
         var n:Number = grow ? Math.round(param1 * 1.2) : param1;
         // Nothing draws under 13 px (15 in the large movie, outside Settings).
         var floor:Number = this.lrg ? 15 : 13;
         if(this.flat) { floor = 13; }
         return int(n < floor ? floor : n);
      }

      // Layout lengths that follow text height in the large movie.
      internal function u(param1:Number):Number
      {
         // Settings (flat) uses the HUD Settings lengths in both movies.
         return this.lrg && !this.flat ? Math.round(param1 * 1.15) : param1;
      }

      internal function accentDim(param1:Number):uint
      {
         return mix(this.accent,FILL,param1);
      }

      // "bold" and "boldItalic" contain bold. "italic" and "boldItalic" contain italic.
      internal static function styleHas(param1:String, param2:String):Boolean
      {
         if(param1 == null || param2 == null || param2.length == 0) { return false; }
         return param1.toLowerCase().indexOf(param2) >= 0;
      }

      internal static function mix(param1:uint, param2:uint, param3:Number):uint
      {
         var r:Number = ((param1 >> 16) & 255) * param3 + ((param2 >> 16) & 255) * (1 - param3);
         var g:Number = ((param1 >> 8) & 255) * param3 + ((param2 >> 8) & 255) * (1 - param3);
         var b:Number = (param1 & 255) * param3 + (param2 & 255) * (1 - param3);
         return (uint(r) << 16) | (uint(g) << 8) | uint(b);
      }

      // A non-interactive field. All Horizon controls are hit-tested from the plugin's pointer
      // feed, so no field ever needs Scaleform mouse input.
      internal function text(param1:Number, param2:uint, param3:Boolean = false, param4:Number = 0, param5:String = "left"):TextField
      {
         var tf:TextField = new TextField();
         if(this.traceArmed) { this.traceArmed = false; this.traceTf = tf; }
         this.step(tf,"new");
         tf.mouseEnabled = false;
         tf.selectable = false;
         tf.embedFonts = this.face.length > 0 || this.boldFace.length > 0 || this.embed;
         this.step(tf,"embed");
         this.inks[tf] = param2;
         var fmt:TextFormat = this.format(param1,param2,param3,param4,param5);
         tf.defaultTextFormat = fmt;
         this.step(tf,"default");
         tf.width = 200;
         tf.height = this.size(param1) + 8;
         tf.text = "";
         this.step(tf,"text0");
         this.fields.push({"tf":tf,"bold":param3,"kind":param3 ? "head" : "body"});
         return tf;
      }

      // Category tabs read upward. Scaleform turns a TextField only when its face is embedded
      // in this movie. The stock editor does not export the mapped faces, so those labels are
      // drawn flat and the picture is turned. A picture with no ink, or a draw that throws,
      // leaves the field upright so the words are still readable.
      internal function turnUp(param1:TextField):DisplayObject
      {
         if(this.embed)
         {
            param1.rotation = -90;
            return param1;
         }
         if(this.drawBlocked)
         {
            param1.rotation = 0;
            return param1;
         }
         var w:int = int(Math.ceil(param1.width));
         var h:int = int(Math.ceil(param1.height));
         if(w < 1) { w = 1; }
         if(h < 1) { h = 1; }
         var pixels:BitmapData = null;
         try
         {
            pixels = new BitmapData(w,h,true,0);
            pixels.draw(param1);
            if(!this.inked(pixels,INK_COUNT,INK_ALPHA))
            {
               pixels.dispose();
               param1.rotation = 0;
               return param1;
            }
         }
         catch(err:*)
         {
            this.drawFault(err);
            this.dropPixels(pixels);
            param1.rotation = 0;
            return param1;
         }
         var pic:Bitmap = new Bitmap(pixels,"auto",false);
         pic.rotation = -90;
         return pic;
      }

      // True when at least param2 samples have alpha above param3. A fully transparent
      // picture fails. Scanning stops at the count.
      internal function inked(param1:BitmapData, param2:int, param3:uint):Boolean
      {
         if(param1 == null || param2 < 1) { return false; }
         var ink:int = 0;
         var y:int = 0;
         var h:int = param1.height;
         var w:int = param1.width;
         while(y < h)
         {
            var x:int = 0;
            while(x < w)
            {
               var pix:uint = param1.getPixel32(x,y);
               if((pix >>> 24) > param3)
               {
                  ink++;
                  if(ink >= param2) { return true; }
               }
               x++;
            }
            y++;
         }
         return false;
      }

      // The module-name field is already on screen. Sample a scaled picture of it.
      // 1: at least INK_COUNT pixels have alpha above INK_ALPHA.
      // 0: the sample ran and the field has no such ink, or it has no text.
      // -1: the field has no positive size, so there is nothing to sample.
      // -2: the sample threw. An empty field and a thrown sample are not ink.
      // -4: BitmapData.draw threw error 2077 now or earlier in this open (logged as skip).
      // Nothing returns from inside the try or the catch, and dispose runs in its own
      // catch, so a throw from draw or from dispose stays here.
      internal function nativeDraws(param1:TextField):int
      {
         if(this.drawBlocked) { return -4; }
         if(param1 == null || param1.text == null || param1.text.length == 0) { return 0; }
         var srcW:Number = param1.width;
         var srcH:Number = param1.height;
         if(!(srcW > 0) || !(srcH > 0)) { return -1; }
         var dw:int = srcW > 80 ? 80 : int(Math.ceil(srcW));
         var dh:int = srcH > 32 ? 32 : int(Math.ceil(srcH));
         if(dw < 1) { dw = 1; }
         if(dh < 1) { dh = 1; }
         var pixels:BitmapData = null;
         var result:int = -2;
         try
         {
            pixels = new BitmapData(dw,dh,true,0);
            var fit:Matrix = new Matrix();
            fit.scale(dw / srcW,dh / srcH);
            pixels.draw(param1,fit);
            result = this.inked(pixels,INK_COUNT,INK_ALPHA) ? 1 : 0;
         }
         catch(err:*)
         {
            result = this.drawFault(err);
         }
         this.dropPixels(pixels);
         return result;
      }

      // Error 2077 blocks every later draw in this open and reads as -4 (skip).
      // Any other throw reads as -2. drawErr keeps the id of the last throw for the FONT
      // line (FONT draw fault id=), so the next log names what the sample hit.
      internal var drawErr:int = 0;

      internal function drawFault(param1:*):int
      {
         var id:int = 0;
         try { if(param1 is Error) { id = Error(param1).errorID; } }
         catch(err:*) { id = 0; }
         this.drawErr = id;
         if(id == 2077)
         {
            this.drawBlocked = true;
            return -4;
         }
         return -2;
      }

      internal function dropPixels(param1:BitmapData):void
      {
         if(param1 == null) { return; }
         try { param1.dispose(); }
         catch(err:*) { }
      }

      internal function format(param1:Number, param2:uint, param3:Boolean, param4:Number, param5:String):TextFormat
      {
         var head:Boolean = param3 && this.boldFace.length > 0;
         var pick:String = head ? this.boldFace : this.face;
         return this.labelFormat(pick,this.size(param1),param2,param4,param5);
      }

      // Every label format is built here, the clone-cell way (c3 and the exo cell, which draw):
      // new TextFormat(face,size,color), then spacing and alignment. Bold and italic are never
      // assigned, not even false or null: the strip rows that set them read back the default
      // serif, and the cells that leave them alone draw.
      internal function labelFormat(param1:String, param2:Number, param3:uint, param4:Number, param5:String):TextFormat
      {
         var fmt:TextFormat = new TextFormat(param1 != null && param1.length > 0 ? param1 : null,param2,param3);
         // Color as a property, as the white strip cells set it (c1, c2, c4) and as 1fc690c did:
         // the label path passed it only through the constructor, and the labels drew black.
         fmt.color = param3;
         fmt.letterSpacing = param4;
         fmt.align = param5;
         return fmt;
      }

      // A fresh label format with a field's size, color, spacing and alignment. The field's
      // defaultTextFormat is read only for those four values and never re-applied, because the
      // getter's copy carries every property set, bold and italic included.
      internal function freshFormat(param1:TextField, param2:int):TextFormat
      {
         var size:Number = 0;
         var color:uint = TEXT;
         var spacing:Number = 0;
         var align:String = "left";
         try
         {
            var old:TextFormat = param1.defaultTextFormat;
            if(old != null)
            {
               if(old.size != null) { size = Number(old.size); }
               if(old.color != null && this.inks[param1] == undefined) { color = uint(old.color); }
               if(old.letterSpacing != null) { spacing = Number(old.letterSpacing); }
               if(old.align != null && String(old.align).length > 0) { align = String(old.align); }
            }
         }
         catch(err:Error) { size = 0; }
         if(isNaN(size) || size <= 0) { size = this.size(13); }
         if(isNaN(spacing)) { spacing = 0; }
         if(this.inks[param1] != undefined) { color = uint(this.inks[param1]); }
         if(param2 >= 0) { color = uint(param2); this.inks[param1] = color; }
         return this.labelFormat(this.face,size,color,spacing,align);
      }

      // A $ key is translated when the field takes it, as on the game's own fields. Same order
      // as the clone cells: default format, text, set format.
      // When the text, face, size and color are already what this call would set, the
      // format is left alone. A wheel or a hover repaints many unchanged labels, and
      // setTextFormat on each of them is the cost that made the list feel slow.
      internal function put(param1:TextField, param2:*, param3:int = -1):void
      {
         var want:String = param2 == null ? "" : String(param2);
         var fmt:TextFormat = this.freshFormat(param1,param3);
         var same:Boolean = false;
         try
         {
            var have:TextFormat = param1.defaultTextFormat;
            same = param1.text == want && have != null && String(have.font) == String(fmt.font) && Number(have.size) == Number(fmt.size) && uint(have.color) == uint(fmt.color);
         }
         catch(err:Error) { same = false; }
         if(same) { return; }
         param1.defaultTextFormat = fmt;
         param1.text = want;
         this.step(param1,"put");
         param1.setTextFormat(fmt);
         this.step(param1,"set");
      }

      // The trace hooks (FontStrip=1 only). armTrace marks the next label text() makes.
      internal function armTrace():void
      {
         this.traceArmed = true;
         this.traceTf = null;
         this.traceSteps = [];
      }

      private function step(param1:TextField, param2:String):void
      {
         if(this.traceTf == null || param1 != this.traceTf || this.traceSteps == null || this.traceSteps.length >= 16) { return; }
         this.traceSteps.push(param2 + ":" + HsbKit.fontOf(param1));
      }

      // The font a field reports: getTextFormat() once it has text, else defaultTextFormat.
      internal static function fontOf(param1:TextField):String
      {
         var s:String = "-";
         try
         {
            var f:TextFormat = param1.text != null && param1.text.length > 0 ? param1.getTextFormat() : param1.defaultTextFormat;
            if(f != null && f.font != null && String(f.font).length > 0) { s = String(f.font); }
         }
         catch(err:Error) { s = "x" + err.errorID; }
         return s.length > 32 ? s.substring(0,32) : s;
      }

      // The color a field's format reports, as six hex digits ("-" when unset).
      internal static function colorOf(param1:TextField):String
      {
         try
         {
            var f:TextFormat = param1.text != null && param1.text.length > 0 ? param1.getTextFormat() : param1.defaultTextFormat;
            if(f != null && f.color != null) { return HsbKit.hex6(uint(f.color)); }
         }
         catch(err:Error) { return "x" + err.errorID; }
         return "-";
      }

      // "" until armTrace; then the traced label's steps and its state now, capped at 440.
      internal function traceLine():String
      {
         if(this.traceSteps == null) { return ""; }
         if(this.traceTf == null) { return "FONT label steps=none"; }
         var t:TextField = this.traceTf;
         var n:int = t.text != null ? t.text.length : 0;
         var per:String = n > 0 ? (t.textWidth / n).toFixed(2) : "-";
         var tail:String = " now=" + HsbKit.fontOf(t) + " w=" + int(t.textWidth) + " n=" + n + " per=" + per + " embed=" + (t.embedFonts ? 1 : 0) + " stage=" + (t.stage != null ? 1 : 0) + " color=" + HsbKit.colorOf(t) + " ink=" + HsbKit.hex6(t.textColor) + " want=" + (this.inks[t] != undefined ? HsbKit.hex6(uint(this.inks[t])) : "-");
         var head:String = "FONT label steps=" + this.traceSteps.join("|");
         // The steps give way first, so the state and the colors always fit the 440 cap.
         if(head.length + tail.length > 440) { head = head.substring(0,Math.max(17,440 - tail.length)); }
         var line:String = head + tail;
         return line.length > 440 ? line.substring(0,440) : line;
      }

      // The translated game label in capitals. A key the translator kept falls back to the
      // English word, so a missing string table never shows a raw $ key.
      internal function putCaps(param1:TextField, param2:String, param3:String, param4:int = -1):void
      {
         this.put(param1,param2,param4);
         if(param1.text.length == 0 || param1.text.charAt(0) == "$") { this.put(param1,param3,param4); }
         this.put(param1,param1.text.toUpperCase(),param4);
      }

      // Width fits the text so the next item can sit after it. A text wider than the room ends
      // in an ellipsis (the longest start that fits) instead of being cut through a letter.
      // Purpose: the y an icon of size param2 takes so its middle meets the middle of the
      //    capitals and digits in param1 (a field's own middle sits lower, over the descender
      //    room), so arrows line up with the words beside them.
      // Inputs: a placed TextField, the icon size. Outputs: the icon's top y.
      internal function iconY(param1:TextField, param2:Number):Number
      {
         var size:Number = Number(param1.defaultTextFormat.size);
         if(!(size > 0)) { size = 14; }
         var asc:Number = size * 0.95;
         try
         {
            var m:TextLineMetrics = param1.getLineMetrics(0);
            if(m != null && m.ascent > 0) { asc = m.ascent; }
         }
         catch(e:Error) { }
         return Math.round(param1.y + 2 + asc - size * 0.36 - param2 / 2);
      }

      // Purpose: ready a pooled field for new text. Inputs: the field.
      // Outputs: the embed flag text() sets, for the face chosen now. put()
      //    then sets the format. Dependencies: face, boldFace, embed.
      // Author: Moragar. Last modified: 2026-12-07.
      internal function reuse(param1:TextField):void
      {
         param1.embedFonts = this.face.length > 0 || this.boldFace.length > 0 || this.embed;
      }

      internal function fit(param1:TextField, param2:Number = 0):Number
      {
         param1.width = Math.max(4,param1.textWidth + 6);
         param1.height = param1.textHeight + 6;
         if(param2 > 0 && param1.width > param2)
         {
            var full:String = param1.text;
            var lo:int = 0;
            var hi:int = full.length - 1;
            while(lo < hi)
            {
               var mid:int = (lo + hi + 1) >> 1;
               param1.text = full.substring(0,mid) + "\u2026";
               if(param1.textWidth + 6 <= param2) { lo = mid; }
               else { hi = mid - 1; }
            }
            param1.text = full.substring(0,lo) + "\u2026";
            param1.width = param2;
            this.step(param1,"fit");
         }
         return param1.width;
      }

      // The first on-stage field of each kind is logged after the first build.
      internal function retag(param1:TextField, param2:String):void
      {
         var i:int = this.fields.length - 1;
         while(i >= 0)
         {
            var row:Object = this.fields[i];
            if(row.tf == param1)
            {
               row.kind = param2;
               return;
            }
            i--;
         }
      }

      internal function fieldReport():Array
      {
         var out:Array = [];
         var seen:Object = {};
         var i:int = 0;
         while(i < this.fields.length)
         {
            var row:Object = this.fields[i];
            var tf:TextField = row.tf as TextField;
            var kind:String = row.kind != null ? String(row.kind) : "body";
            if(tf != null && tf.parent != null && seen[kind] != true)
            {
               seen[kind] = true;
               var shown:String = "-";
               var boldBit:int = 0;
               var italicBit:int = 0;
               try
               {
                  var fmt:TextFormat = tf.getTextFormat();
                  if(fmt != null)
                  {
                     if(fmt.font != null && String(fmt.font).length > 0) { shown = String(fmt.font); }
                     boldBit = fmt.bold ? 1 : 0;
                     italicBit = fmt.italic ? 1 : 0;
                  }
               }
               catch(err:Error) { shown = "-"; }
               out.push("FONT field kind=" + kind + " font=" + shown + " embed=" + (tf.embedFonts ? 1 : 0) + " bold=" + boldBit + " italic=" + italicBit + " w=" + int(tf.textWidth) + " n=" + tf.text.length);
            }
            i++;
         }
         return out;
      }

      // Purpose: the player's language, mapped the same way Settings maps it.
      // Inputs: none. Outputs: en, de, fr, it, es, es-mx, ja, pl, pt-br, or zh-cn.
      internal function fontLang():String
      {
         var raw:String = "";
         try { raw = String(Capabilities.language).toLowerCase(); }
         catch(err:Error) { raw = ""; }
         if(raw == "jp") { return "ja"; }
         if(raw == "pt" || raw == "ptbr" || raw == "pt_br") { return "pt-br"; }
         if(raw == "zh" || raw == "zhhans" || raw == "zh_cn" || raw == "zh-hans") { return "zh-cn"; }
         if(raw == "esmx" || raw == "latam" || raw == "es_mx") { return "es-mx"; }
         if(raw == "de" || raw == "fr" || raw == "it" || raw == "es" || raw == "ja" || raw == "pl" || raw == "en") { return raw; }
         return "en";
      }

      // Purpose: true when this Horizon family covers the language.
      // Japanese and Chinese labels stay on the game font. Polish offers every
      // Horizon family, Horizon Stellar included, matching font_cover.json.
      // Game and Game semibold are the game's own faces and cover every language.
      // This is a compare, not a glyph scan.
      internal function fontCovered(param1:String):Boolean
      {
         if(param1 == "Game" || param1 == "Semi") { return true; }
         var lang:String = this.fontLang();
         if(lang == "ja" || lang == "zh-cn") { return false; }
         return param1 == "Exo2" || param1 == "Saira" || param1 == "HorizonStellar" || param1 == "Titillium" || param1 == "HorizonAerospace" || param1 == "Roboto";
      }

      // Purpose: the family to draw when the saved pick cannot cover this language.
      // Order: Exo 2, then Saira, then Titillium Web, then the game font.
      internal function fontLive(param1:String):String
      {
         if(param1 == "Game") { return "Game"; }
         if(this.fontCovered(param1)) { return param1; }
         if(this.fontCovered("Exo2")) { return "Exo2"; }
         if(this.fontCovered("Saira")) { return "Saira"; }
         if(this.fontCovered("Titillium")) { return "Titillium"; }
         return "Game";
      }

      // Purpose: the mapped name for one Ship Builder font token.
      internal function faceOfFont(param1:String):String
      {
         var live:String = this.fontLive(param1);
         if(live == "Saira") { return "$Horizon_Font_Saira"; }
         if(live == "HorizonStellar") { return "$Horizon_Font_Stellar"; }
         if(live == "Titillium") { return "$Horizon_Font_Titillium"; }
         if(live == "HorizonAerospace") { return "$Horizon_Font_Aerospace"; }
         if(live == "Roboto") { return "$Horizon_Font_Alt"; }
         if(live == "Semi") { return "$NB_Grotesk_Semibold"; }
         if(live == "Exo2") { return FACE; }
         if(live == "Game") { return "$MAIN_Font_Bold"; }
         return "$MAIN_Font_Bold";
      }

      // Purpose: the face this open should ask for, before the runtime check.
      // Match uses Horizon's face only when Horizon is installed and that name is one
      // the movie knows. Japanese and Chinese still use the game font.
      internal function wantedFace():String
      {
         var lang:String = this.fontLang();
         if(lang == "ja" || lang == "zh-cn") { return "$MAIN_Font_Bold"; }
         if(this.matchHorizon && this.horizonFound && this.knownFace(this.horizonFace))
         {
            if(this.horizonFace == "$MAIN_Font" || this.horizonFace == "$MAIN_Font_Bold" || this.horizonFace == "$NB_Grotesk_Semibold") { return this.horizonFace; }
            return this.horizonFace;
         }
         return this.faceOfFont(this.shipFont);
      }

      private function knownFace(param1:String):Boolean
      {
         return param1 == "$Horizon_Font" || param1 == "$Horizon_Font_Saira" || param1 == "$Horizon_Font_Stellar" || param1 == "$Horizon_Font_Titillium" || param1 == "$Horizon_Font_Aerospace" || param1 == "$Horizon_Font_Alt" || param1 == "$MAIN_Font" || param1 == "$MAIN_Font_Bold" || param1 == "$NB_Grotesk_Semibold";
      }

      // Chooses the label face once per open, and again when the font setting changes.
      // The wanted face is used only when faceCheck says it really draws. Otherwise
      // the fallback order is Exo 2, Saira, Titillium Web, then the game font.
      // A face that failed the check is never assigned, so a missing font map
      // cannot turn every label into a tofu box.
      internal function useFace():String
      {
         var embedded:String = this.face;
         this.wantFace = this.wantedFace();
         var want:Array = this.faceCheck(this.wantFace);
         var spare:Array = this.faceCheck(FACE_FALLBACK);
         var bold:Array = this.faceCheck("$MAIN_Font_Bold");
         var main:Array = this.faceCheck("$MAIN_Font");
         var exo:Array = this.faceCheck(FACE);
         var saira:Array = this.faceCheck("$Horizon_Font_Saira");
         var tit:Array = this.faceCheck("$Horizon_Font_Titillium");
         var listed:Array = embedded.length > 0 ? this.faceCheck(embedded) : ["-", "0", 0];
         var ok:Boolean = want[2] == 1;
         var latin:Boolean = this.fontLang() != "ja" && this.fontLang() != "zh-cn";
         if(ok) { this.face = this.wantFace; }
         else if(latin && this.wantFace != FACE && exo[2] == 1 && this.fontCovered("Exo2")) { this.face = FACE; }
         else if(latin && saira[2] == 1 && this.fontCovered("Saira")) { this.face = "$Horizon_Font_Saira"; }
         else if(latin && tit[2] == 1 && this.fontCovered("Titillium")) { this.face = "$Horizon_Font_Titillium"; }
         else if(bold[2] == 1) { this.face = "$MAIN_Font_Bold"; }
         else if(main[2] == 1) { this.face = "$MAIN_Font"; }
         else if(spare[2] == 1) { this.face = FACE_FALLBACK; }
         else if(listed[2] == 1) { this.face = embedded; }
         else { this.face = "$MAIN_Font_Bold"; }
         this.boldFace = "";
         this.faceStyle = "";
         this.boldStyle = "";
         this.embed = true;
         this.faceFallback = this.face != this.wantFace;
         this.faceNote = "FONT face want=0 read=" + want[0] + " per=" + want[1] + " ok=" + want[2] + " fbRead=" + spare[0] + " fbPer=" + spare[1] + " fbOk=" + spare[2] + " use=" + (ok ? 0 : 1) + " fallback=" + (this.faceFallback ? 1 : 0);
         return this.face;
      }

      // Tries the wanted face again while the labels use the fallback.
      // One way only: fallback to the wanted face, never back. True when it switched.
      // The hub calls it at the two font retries only.
      internal function retryFace():Boolean
      {
         if(!this.faceFallback) { return false; }
         var wantName:String = this.wantFace.length > 0 ? this.wantFace : this.wantedFace();
         var want:Array = this.faceCheck(wantName);
         if(want[2] != 1) { return false; }
         this.face = wantName;
         this.faceFallback = false;
         this.faceNote = "FONT face want=0 read=" + want[0] + " per=" + want[1] + " ok=1 use=0 fallback=0 late=1";
         return true;
      }

      // [readback name, px per letter, 1 when the face resolved]. The field is never shown.
      // Same order as the clone cells: embedFonts, format, default format, text, set format.
      internal function faceCheck(param1:String):Array
      {
         var shown:String = "-";
         var per:Number = 0;
         try
         {
            var tf:TextField = new TextField();
            tf.embedFonts = true;
            var fmt:TextFormat = new TextFormat(param1,13,TEXT);
            tf.defaultTextFormat = fmt;
            tf.text = "Ab12 exo";
            tf.setTextFormat(fmt);
            var got:TextFormat = tf.getTextFormat();
            if(got != null && got.font != null && String(got.font).length > 0) { shown = String(got.font); }
            per = tf.text.length > 0 ? tf.textWidth / tf.text.length : 0;
         }
         catch(err:Error) { shown = "x" + err.errorID; per = 0; }
         if(shown.length > 32) { shown = shown.substring(0,32); }
         // A missing mapped face can silently draw another face. Compare with a name
         // that never exists: the same width means this name did not resolve.
         var miss:Number = 0;
         try
         {
            var blank:TextField = new TextField();
            blank.embedFonts = true;
            var missFmt:TextFormat = new TextFormat("$Horizon_NoSuchFace_x",13,TEXT);
            blank.defaultTextFormat = missFmt;
            blank.text = "Ab12 exo";
            blank.setTextFormat(missFmt);
            miss = blank.text.length > 0 ? blank.textWidth / blank.text.length : 0;
         }
         catch(err2:Error) { miss = 0; }
         var ok:Boolean = shown != "-" && shown != "Times New Roman" && shown.charAt(0) != "x" && per > 0 && Math.abs(per - TOFU_PER) >= 0.05 && (miss <= 0 || Math.abs(per - miss) >= 0.05);
         return [shown,per.toFixed(2),ok ? 1 : 0];
      }

      internal function refreshFaces():void
      {
         var kept:Array = [];
         var i:int = 0;
         while(i < this.fields.length)
         {
            var row:Object = this.fields[i];
            var tf:TextField = row.tf as TextField;
            if(tf != null && tf.parent != null)
            {
               var fmt:TextFormat = this.freshFormat(tf,-1);
               tf.embedFonts = this.face.length > 0 || this.boldFace.length > 0 || this.embed;
               tf.defaultTextFormat = fmt;
               tf.setTextFormat(fmt);
               this.step(tf,"refresh");
               kept.push(row);
            }
            i++;
         }
         this.fields = kept;
      }

      // Called when a box repaints or closes. Fields used only to measure text were never added
      // to a box; they are dropped here too, so the list cannot grow across repaints.
      internal function forget(param1:Sprite):void
      {
         var kept:Array = [];
         var i:int = 0;
         while(i < this.fields.length)
         {
            var tf:TextField = this.fields[i].tf as TextField;
            if(tf != null && tf.parent != null && !param1.contains(tf)) { kept.push(this.fields[i]); }
            i++;
         }
         this.fields = kept;
      }

      // Card look: the body a touch translucent at full Card opacity, a 10% white edge (the
      // HUD's), and the stacked bottom shadow.
      private static const BODY_ALPHA:Number = 0.92;
      private static const CARD_EDGE_ALPHA:Number = 0.1;
      private static const SHADOW_STEPS:int = 5;
      private static const SHADOW_ALPHA:Number = 0.07;

      // Glass card: graphite fill at the card opacity and a 1 px edge, radius 14 as drawn.
      internal function card(param1:Graphics, param2:Number, param3:Number, param4:Number, param5:Number, param6:Number = 14):void
      {
         // A soft drop shadow first, weighted to the bottom: five stacked black fills, each a
         // little lower and wider, as the Horizon HUD's F11 window draws its own (no filter and
         // no glow). Then the translucent body, then the edge as a closed 1 px ring on top (it
         // was a larger rect showing around the body, which let the edge thin out at corners).
         param1.lineStyle();
         var i:int = 0;
         while(i < SHADOW_STEPS)
         {
            var sr:Number = param6 + i;
            param1.beginFill(0x000000,SHADOW_ALPHA);
            param1.drawRoundRect(param2 - i * 0.8,param3 + 2 + i * 1.6,param4 + i * 1.6,param5 + i * 0.6,sr * 2,sr * 2);
            param1.endFill();
            i++;
         }
         param1.beginFill(FILL,this.opacity * BODY_ALPHA);
         param1.drawRoundRect(param2,param3,param4,param5,param6 * 2,param6 * 2);
         param1.endFill();
         this.outline(param1,param2,param3,param4,param5,param6,0xFFFFFF,CARD_EDGE_ALPHA,1);
      }

      internal function fill(param1:Graphics, param2:Number, param3:Number, param4:Number, param5:Number, param6:Number, param7:uint, param8:Number = 1):void
      {
         if(!(param4 > 0) || !(param5 > 0) || isNaN(param2) || isNaN(param3)) { return; }
         param1.lineStyle();
         param1.beginFill(param7,param8);
         if(param6 > 0) { param1.drawRoundRect(param2,param3,param4,param5,param6 * 2,param6 * 2); }
         else { param1.drawRect(param2,param3,param4,param5); }
         param1.endFill();
      }

      // Purpose: a closed rounded outline of param9 thickness, drawn as eight separate filled
      //    pieces (4 pixel-snapped bars + 4 quarter rings), no strokes and no even-odd fill. A
      //    stroked drawRoundRect sat on half pixels, asked for corners larger than the box (radius
      //    h/2 on a box h - 1 tall) and lost its right edge in Scaleform (its path starts and ends
      //    there), which left gaps on the builder's buttons. This is the ring the Horizon HUD
      //    settled on (hz34Ring / hz36RingG); a two-path ring in one fill leaks a wedge there.
      // Inputs: graphics, x, y, w, h, corner radius, color, alpha, thickness.
      internal function outline(param1:Graphics, param2:Number, param3:Number, param4:Number, param5:Number, param6:Number, param7:uint, param8:Number = 1, param9:Number = 1):void
      {
         var t:Number = param9 > 0 ? param9 : 1;
         var x:Number = Math.round(param2);
         var y:Number = Math.round(param3);
         var w:Number = Math.round(param2 + param4) - x;
         var h:Number = Math.round(param3 + param5) - y;
         // Written so a NaN size or position draws nothing (NaN fails every comparison).
         if(!(param8 > 0) || !(w > t * 2) || !(h > t * 2) || isNaN(x) || isNaN(y)) { return; }
         var r:Number = Math.max(t,Math.min(param6,w / 2,h / 2));
         var a:Number = Math.min(1,param8);
         param1.lineStyle();
         if(w - 2 * r > 0)
         {
            param1.beginFill(param7,a); param1.drawRect(x + r,y,w - 2 * r,t); param1.endFill();
            param1.beginFill(param7,a); param1.drawRect(x + r,y + h - t,w - 2 * r,t); param1.endFill();
         }
         if(h - 2 * r > 0)
         {
            param1.beginFill(param7,a); param1.drawRect(x,y + r,t,h - 2 * r); param1.endFill();
            param1.beginFill(param7,a); param1.drawRect(x + w - t,y + r,t,h - 2 * r); param1.endFill();
         }
         this.quarterRing(param1,x + r,y + r,r,t,180,param7,a);
         this.quarterRing(param1,x + w - r,y + r,r,t,270,param7,a);
         this.quarterRing(param1,x + w - r,y + h - r,r,t,0,param7,a);
         this.quarterRing(param1,x + r,y + h - r,r,t,90,param7,a);
      }

      // One corner of outline(): the outer arc out, the inner arc back, one closed fill.
      private function quarterRing(param1:Graphics, param2:Number, param3:Number, param4:Number, param5:Number, param6:Number, param7:uint, param8:Number):void
      {
         var n:int = 8;
         var ri:Number = Math.max(0,param4 - param5);
         var i:int = 0;
         var ang:Number = 0;
         param1.beginFill(param7,param8);
         while(i <= n)
         {
            ang = (param6 + 90 * i / n) * Math.PI / 180;
            if(i == 0) { param1.moveTo(param2 + Math.cos(ang) * param4,param3 + Math.sin(ang) * param4); }
            else { param1.lineTo(param2 + Math.cos(ang) * param4,param3 + Math.sin(ang) * param4); }
            i++;
         }
         i = n;
         while(i >= 0)
         {
            ang = (param6 + 90 * i / n) * Math.PI / 180;
            param1.lineTo(param2 + Math.cos(ang) * ri,param3 + Math.sin(ang) * ri);
            i--;
         }
         param1.lineTo(param2 + Math.cos(param6 * Math.PI / 180) * param4,param3 + Math.sin(param6 * Math.PI / 180) * param4);
         param1.endFill();
      }

      // Dashed rounded outline, used by pills that are off and by "+ New pill". Corners are
      // drawn whole; dashes run along the straight edges.
      internal function dashed(param1:Graphics, param2:Number, param3:Number, param4:Number, param5:Number, param6:Number, param7:uint, param8:Number = 1):void
      {
         var r:Number = Math.min(param6,param5 / 2,param4 / 2);
         param1.lineStyle(1,param7,param8,true);
         this.dashLine(param1,param2 + r,param3 + 0.5,param2 + param4 - r,param3 + 0.5);
         this.dashLine(param1,param2 + r,param3 + param5 - 0.5,param2 + param4 - r,param3 + param5 - 0.5);
         this.dashLine(param1,param2 + 0.5,param3 + r,param2 + 0.5,param3 + param5 - r);
         this.dashLine(param1,param2 + param4 - 0.5,param3 + r,param2 + param4 - 0.5,param3 + param5 - r);
         this.arc(param1,param2 + r,param3 + r,r - 0.5,180,270);
         this.arc(param1,param2 + param4 - r,param3 + r,r - 0.5,270,360);
         this.arc(param1,param2 + param4 - r,param3 + param5 - r,r - 0.5,0,90);
         this.arc(param1,param2 + r,param3 + param5 - r,r - 0.5,90,180);
         param1.lineStyle();
      }

      private function dashLine(param1:Graphics, param2:Number, param3:Number, param4:Number, param5:Number):void
      {
         var len:Number = Math.sqrt((param4 - param2) * (param4 - param2) + (param5 - param3) * (param5 - param3));
         if(len <= 0) { return; }
         var dx:Number = (param4 - param2) / len;
         var dy:Number = (param5 - param3) / len;
         var at:Number = 0;
         while(at < len)
         {
            // Mockup 1 dashes: 5 px on, 3 px off.
            var end:Number = Math.min(len,at + 5);
            param1.moveTo(param2 + dx * at,param3 + dy * at);
            param1.lineTo(param2 + dx * end,param3 + dy * end);
            at += 8;
         }
      }

      private function arc(param1:Graphics, param2:Number, param3:Number, param4:Number, param5:Number, param6:Number):void
      {
         if(param4 <= 0) { return; }
         var steps:int = 6;
         var i:int = 0;
         while(i <= steps)
         {
            var a:Number = (param5 + (param6 - param5) * i / steps) * Math.PI / 180;
            var px:Number = param2 + Math.cos(a) * param4;
            var py:Number = param3 + Math.sin(a) * param4;
            if(i == 0) { param1.moveTo(px,py); }
            else { param1.lineTo(px,py); }
            i++;
         }
      }

      internal function hline(param1:Graphics, param2:Number, param3:Number, param4:Number, param5:uint = 0x1D2328, param6:Number = 1):void
      {
         param1.lineStyle();
         param1.beginFill(param5,param6);
         param1.drawRect(param2,param3,param4,1);
         param1.endFill();
      }

      internal function vline(param1:Graphics, param2:Number, param3:Number, param4:Number, param5:uint = 0x1D2328, param6:Number = 1):void
      {
         param1.lineStyle();
         param1.beginFill(param5,param6);
         param1.drawRect(param2,param3,1,param4);
         param1.endFill();
      }

      // Purpose: the frame of a sub-panel: outline() at 1 px with up to two openings in
      //    its top line, where a caption or a control sits on the line.
      // Inputs: graphics, x, y, w, h, corner radius, color, then the left and right x
      //    of the first opening and of the second (equal ends: no opening). The
      //    openings lie between the two top corners.
      // Outputs: the drawing only. The same pixel-snapped filled pieces as outline()
      //    (bars and quarter rings, no strokes), for the reasons given there.
      // Dependencies: quarterRing. Runs when a panel is painted. Not per frame.
      // Author: Moragar. Last modified: 2026-12-13.
      internal function frame(param1:Graphics, param2:Number, param3:Number, param4:Number, param5:Number, param6:Number, param7:uint, param8:Number = 0, param9:Number = 0, param10:Number = 0, param11:Number = 0):void
      {
         var x:Number = Math.round(param2);
         var y:Number = Math.round(param3);
         var w:Number = Math.round(param2 + param4) - x;
         var h:Number = Math.round(param3 + param5) - y;
         if(!(w > 2) || !(h > 2) || isNaN(x) || isNaN(y)) { return; }
         var r:Number = Math.max(1,Math.min(param6,w / 2,h / 2));
         var from:Number = x + r;
         var to:Number = x + w - r;
         // The top line in up to three runs: before, between and after the openings.
         var cuts:Array = [from,to];
         if(param9 > param8) { cuts = [from,Math.round(param8),Math.round(param9),to]; }
         if(param11 > param10) { cuts.splice(cuts.length - 1,0,Math.round(param10),Math.round(param11)); }
         param1.lineStyle();
         var i:int = 0;
         while(i + 1 < cuts.length)
         {
            var a:Number = Math.max(from,Number(cuts[i]));
            var b:Number = Math.min(to,Number(cuts[i + 1]));
            if(b > a) { param1.beginFill(param7,1); param1.drawRect(a,y,b - a,1); param1.endFill(); }
            i += 2;
         }
         if(to > from) { param1.beginFill(param7,1); param1.drawRect(from,y + h - 1,to - from,1); param1.endFill(); }
         if(h - 2 * r > 0)
         {
            param1.beginFill(param7,1); param1.drawRect(x,y + r,1,h - 2 * r); param1.endFill();
            param1.beginFill(param7,1); param1.drawRect(x + w - 1,y + r,1,h - 2 * r); param1.endFill();
         }
         this.quarterRing(param1,x + r,y + r,r,1,180,param7,1);
         this.quarterRing(param1,x + w - r,y + r,r,1,270,param7,1);
         this.quarterRing(param1,x + w - r,y + h - r,r,1,0,param7,1);
         this.quarterRing(param1,x + r,y + h - r,r,1,90,param7,1);
      }

      // 38 x 18 switch, as Horizon's F11 window draws it.
      internal function toggle(param1:Graphics, param2:Number, param3:Number, param4:Boolean, param5:Boolean = true):void
      {
         var w:Number = this.u(38);
         var h:Number = this.u(18);
         var on:uint = param5 ? this.accent : mix(this.accent,FILL,0.45);
         this.fill(param1,param2,param3,w,h,h / 2,param4 ? on : 0x2A3238,1);
         var knob:Number = h - 6;
         var kx:Number = param4 ? param2 + w - knob - 3 : param2 + 3;
         this.fill(param1,kx,param3 + 3,knob,knob,knob / 2,param4 ? INK_ON_ACCENT : 0x8D959B,1);
      }

      // Shapes on a Horizon box go to its ink layer (above its card); any other sprite draws
      // into its own graphics.
      internal static function inkOf(param1:Sprite):Graphics
      {
         var b:HsbBox = param1 as HsbBox;
         return b != null ? b.gfx : param1.graphics;
      }

      // Key names the label face has no glyph for, and the drawing that stands in: the
      // four arrows (the keyboard's arrow keys and the D-pad) and the four PlayStation
      // face buttons. The Exo 2 subset keeps Latin, punctuation and a few symbols, so
      // these characters drew as an empty box in the key caps.
      private static const CAP_SHAPES:Object = {"\u2190":"keyLeft","\u2192":"keyRight","\u2191":"keyUp","\u2193":"keyDown","\u2715":"keyCross","\u25CB":"keyCircle","\u25A1":"keySquare","\u25B3":"keyTriangle"};
      // The same keys as words, for a key name inside a sentence.
      private static const CAP_WORDS:Object = {"\u2190":"LEFT","\u2192":"RIGHT","\u2191":"UP","\u2193":"DOWN","\u2715":"CROSS","\u25CB":"CIRCLE","\u25A1":"SQUARE","\u25B3":"TRIANGLE"};

      // Purpose: the drawings for a key label made only of arrow or PlayStation symbols.
      // Inputs: the label ("\u2190", or "\u2190 \u2192" for a pair). Outputs: the icon
      //    names in order, or null when any other character is in the label (it is
      //    then drawn as text). Dependencies: CAP_SHAPES. No drawing here.
      // Author: Moragar. Last modified: 2026-12-09.
      internal static function capShapes(param1:String):Array
      {
         if(param1 == null || param1.length == 0) { return null; }
         var out:Array = [];
         var i:int = 0;
         while(i < param1.length)
         {
            var ch:String = param1.charAt(i);
            if(ch != " ")
            {
               if(CAP_SHAPES[ch] == null) { return null; }
               out.push(String(CAP_SHAPES[ch]));
            }
            i++;
         }
         return out.length > 0 ? out : null;
      }

      // Purpose: whether the label face can show a key name, so a name it cannot
      //    show is never put in a text field.
      // Inputs: the name. Outputs: true when every character is one the Exo 2 subset
      //    keeps (tools/subset_exo2.py: Latin, Latin-1, Latin Extended-A, general
      //    punctuation, the euro, trademark and minus signs) or one keycap draws.
      // Dependencies: CAP_SHAPES. Called when a key name is read, not per frame.
      // Author: Moragar. Last modified: 2026-12-09.
      internal static function capDrawable(param1:String):Boolean
      {
         if(param1 == null || param1.length == 0) { return false; }
         var i:int = 0;
         while(i < param1.length)
         {
            var c:Number = param1.charCodeAt(i);
            var kept:Boolean = (c >= 0x20 && c <= 0x7E) || (c >= 0xA0 && c <= 0x17F) || (c >= 0x2000 && c <= 0x206F) || c == 0x20AC || c == 0x2122 || c == 0x2212;
            if(!kept && CAP_SHAPES[param1.charAt(i)] == null) { return false; }
            i++;
         }
         return true;
      }

      // Purpose: a key name for a sentence, where no shape can be drawn.
      // Inputs: the key label. Outputs: the label with each arrow or PlayStation
      //    symbol as a word ("LEFT"); other text is kept. Dependencies: CAP_WORDS.
      // Author: Moragar. Last modified: 2026-12-09.
      internal static function capWords(param1:String):String
      {
         if(param1 == null) { return ""; }
         var out:String = "";
         var i:int = 0;
         while(i < param1.length)
         {
            var ch:String = param1.charAt(i);
            out += CAP_WORDS[ch] != null ? String(CAP_WORDS[ch]) : ch;
            i++;
         }
         return out;
      }

      // Purpose: one key cap: a rounded outline with the bound key inside.
      // Inputs: the sprite, x, y, the key label, the color, and the cap height (0: 22).
      // Outputs: the cap width. An arrow key, a D-pad direction or a PlayStation face
      //    button is drawn as a shape, so it shows whatever glyphs the face has; any
      //    other label is text. Dependencies: capShapes, icon, outline.
      //    Runs when a panel is painted. Not per frame.
      // Author: Moragar. Last modified: 2026-12-09.
      internal function keycap(param1:Sprite, param2:Number, param3:Number, param4:String, param5:uint, param6:Number = 0):Number
      {
         var h:Number = param6 > 0 ? param6 : this.u(22);
         var shapes:Array = capShapes(param4);
         if(shapes != null)
         {
            var side:Number = Math.round(h * 0.64);
            var gap:Number = 2;
            var inner:Number = shapes.length * side + (shapes.length - 1) * gap;
            var sw:Number = Math.max(h,inner + this.u(8));
            var g:Graphics = inkOf(param1);
            this.outline(g,param2,param3,sw,h,5,param5,0.85,1);
            var sx:Number = param2 + (sw - inner) / 2;
            var n:int = 0;
            while(n < shapes.length)
            {
               this.icon(g,String(shapes[n]),sx,param3 + (h - side) / 2,side,param5,1);
               sx += side + gap;
               n++;
            }
            return sw;
         }
         var tf:TextField = this.text(12,param5,true,0.5);
         // A symbol beside other text cannot be drawn in place: it is spelled out.
         this.put(tf,capWords(param4));
         this.fit(tf);
         var w:Number = Math.max(h,tf.textWidth + this.u(12));
         this.outline(inkOf(param1),param2,param3,w,h,5,param5,0.85,1);
         tf.x = param2 + (w - tf.width) / 2;
         tf.y = param3 + (h - tf.height) / 2;
         param1.addChild(tf);
         return w;
      }

      // Purpose: the width keycap() gives a label, so a cap can be right-aligned before
      //    it is drawn (the hangar page's next-ship key).
      // Inputs: the key label and the cap height (0: 22). Outputs: the width.
      // Dependencies: capShapes, capWords; the same rule as keycap, which a test pins.
      //    The field used to measure is dropped at the box's next wipe (forget).
      // Author: Moragar. Last modified: 2026-12-09.
      internal function keycapWidth(param1:String, param2:Number = 0):Number
      {
         var h:Number = param2 > 0 ? param2 : this.u(22);
         var shapes:Array = capShapes(param1);
         if(shapes != null)
         {
            var side:Number = Math.round(h * 0.64);
            return Math.max(h,shapes.length * side + (shapes.length - 1) * 2 + this.u(8));
         }
         var tf:TextField = this.text(12,TEXT,true,0.5);
         this.put(tf,capWords(param1));
         this.fit(tf);
         return Math.max(h,tf.textWidth + this.u(12));
      }

      // Purpose: the close cap in a popup's corner. With the keyboard it is "ESC",
      //    drawn where it always was. With a controller the label is the game's
      //    Cancel button, which is narrower: it is moved right so its right edge is
      //    where ESC's would be, and the press area the popup records still covers it.
      // Inputs: the sprite, the x the ESC cap starts at, y, the label
      //    (HorizonShipBuilder.closeCap) and the cap height. Outputs: the cap width.
      // Dependencies: keycap, keycapWidth. Runs when a popup is painted.
      // Author: Moragar. Last modified: 2026-12-12.
      internal function closeCap(param1:Sprite, param2:Number, param3:Number, param4:String, param5:Number):Number
      {
         var x:Number = param4 == "ESC" ? param2 : param2 + this.keycapWidth("ESC",param5) - this.keycapWidth(param4,param5);
         return this.keycap(param1,x,param3,param4,LABEL,param5);
      }

      // Diff chip: green when higher, red when lower, as the game's HigherValue/LowerValue frames.
      internal function diffChip(param1:Sprite, param2:Number, param3:Number, param4:String, param5:Boolean, param6:Number = 0):Number
      {
         var tf:TextField = this.text(12,param5 ? GREEN : RED,true);
         this.put(tf,param4);
         this.fit(tf);
         var h:Number = param6 > 0 ? param6 : this.u(20);
         var w:Number = Math.max(h + 4,tf.textWidth + this.u(12));
         this.fill(inkOf(param1),param2,param3,w,h,5,param5 ? GREEN_BG : RED_BG,1);
         tf.x = param2 + (w - tf.width) / 2;
         tf.y = param3 + (h - tf.height) / 2;
         param1.addChild(tf);
         return w;
      }

      // Count chip such as the "5" beside a maker name.
      internal function countChip(param1:Sprite, param2:Number, param3:Number, param4:String, param5:Boolean):Number
      {
         var tf:TextField = this.text(12,param5 ? this.accent : LABEL,true);
         this.put(tf,param4);
         this.fit(tf);
         var h:Number = this.u(20);
         var w:Number = Math.max(h,tf.textWidth + this.u(12));
         this.fill(inkOf(param1),param2,param3,w,h,5,param5 ? mix(this.accent,FILL,0.22) : 0x262D33,1);
         tf.x = param2 + (w - tf.width) / 2;
         tf.y = param3 + (h - tf.height) / 2;
         param1.addChild(tf);
         return w;
      }

      // One fitted text added to a box: the common case for every label in the popups.
      internal function label(param1:Sprite, param2:Number, param3:Number, param4:String, param5:Number, param6:uint, param7:Boolean = false, param8:Number = 0, param9:Number = 0):TextField
      {
         var tf:TextField = this.text(param5,param6,param7,param8);
         this.put(tf,param4);
         this.fit(tf,param9);
         tf.x = param2;
         tf.y = param3;
         param1.addChild(tf);
         return tf;
      }

      // Rounded text button shared by every Horizon panel and popup; records its hit rectangle.
      // Styles: accent (filled), outline, accentOutline, red, orange, dim (drawn, never hit).
      // Returns the width so the caller can place the next button.
      internal function button(param1:HsbBox, param2:Number, param3:Number, param4:String, param5:String, param6:String, param7:* = null, param8:Number = 0, param9:Number = 0):Number
      {
         var g:Graphics = param1.gfx;
         var h:Number = param8 > 0 ? param8 : this.u(28);
         var ink:uint = TEXT;
         if(param5 == "accent") { ink = INK_ON_ACCENT; }
         else if(param5 == "accentOutline") { ink = this.accent; }
         else if(param5 == "red") { ink = RED; }
         else if(param5 == "orange") { ink = ORANGE; }
         else if(param5 == "dim") { ink = DIM; }
         var t:TextField = this.text(13,ink,true,1);
         this.retag(t,"button");
         this.put(t,param4);
         this.fit(t);
         var w:Number = Math.max(param9,t.width + BUTTON_PAD);
         if(param5 == "accent") { this.fill(g,param2,param3,w,h,h / 2,this.accent,1); }
         else
         {
            var edge:uint = EDGE_HI;
            var back:uint = 0x1A2128;
            if(param5 == "accentOutline") { edge = this.accent; }
            else if(param5 == "red") { edge = RED; back = RED_BG; }
            else if(param5 == "orange") { edge = ORANGE; back = ORANGE_BG; }
            else if(param5 == "dim") { edge = EDGE; }
            this.fill(g,param2,param3,w,h,h / 2,back,1);
            this.outline(g,param2,param3,w,h,h / 2,edge,1);
         }
         t.x = param2 + (w - t.width) / 2;
         t.y = param3 + (h - t.height) / 2;
         param1.addChild(t);
         if(param5 != "dim") { param1.hit(param2,param3,w,h,param6,param7); }
         return w;
      }

      // Width button() gives a label (param2 is the same minimum), so a row can be right-aligned
      // before it is drawn.
      internal function buttonWidth(param1:String, param2:Number = 0):Number
      {
         var t:TextField = this.text(13,TEXT,true,1);
         this.put(t,param1);
         this.fit(t);
         return Math.max(param2,t.width + BUTTON_PAD);
      }

      // Segmented control; the chosen segment is filled with the accent. Each segment records a
      // hit with its index as data. A disabled control draws dim and records no hits. param9 and
      // param10 are the padding around each label and its letter spacing; a crowded row
      // (mockup 6, APPLY TO) uses 16 and 0.6 before it shortens labels.
      internal function segments(param1:HsbBox, param2:Number, param3:Number, param4:Array, param5:int, param6:String, param7:Number = 0, param8:Boolean = true, param9:Number = 20, param10:Number = 1.2):Number
      {
         var g:Graphics = param1.gfx;
         var h:Number = param7 > 0 ? param7 : this.u(26);
         var fields:Array = [];
         var total:Number = 0;
         var i:int = 0;
         while(i < param4.length)
         {
            var on:Boolean = i == param5 && param8;
            var t:TextField = this.text(12,on ? INK_ON_ACCENT : (param8 ? LABEL : DIM),true,param10);
            this.put(t,String(param4[i]));
            this.fit(t);
            fields.push(t);
            total += t.width + param9;
            i++;
         }
         this.fill(g,param2,param3,total,h,6,FIELD,1);
         this.outline(g,param2,param3,total,h,6,param8 ? EDGE_HI : EDGE,1);
         var x:Number = param2;
         i = 0;
         while(i < fields.length)
         {
            var tf:TextField = fields[i] as TextField;
            var sw:Number = tf.width + param9;
            if(i == param5 && param8) { this.fill(g,x + 2,param3 + 2,sw - 4,h - 4,5,this.accent,1); }
            tf.x = x + param9 / 2;
            tf.y = param3 + (h - tf.height) / 2;
            param1.addChild(tf);
            if(param8) { param1.hit(x,param3,sw,h,param6,i); }
            x += sw;
            i++;
         }
         return total;
      }

      // Width segments() gives these labels with the same padding (param2) and letter spacing
      // (param3), so a crowded row can be fitted before it is drawn.
      internal function segmentsWidth(param1:Array, param2:Number = 20, param3:Number = 1.2):Number
      {
         var total:Number = 0;
         var t:TextField = this.text(12,LABEL,true,param3);
         var i:int = 0;
         while(i < param1.length)
         {
            this.put(t,String(param1[i]));
            this.fit(t);
            total += t.width + param2;
            i++;
         }
         return total;
      }

      // FormatNumberToString is what the game uses for every number on these panels. param2 is
      // the most decimal places shown: the game's lists and totals use none, the part card 2.
      internal static function num(param1:*, param2:uint = 0):String
      {
         if(param1 == null || param1 === undefined) { return ""; }
         var n:Number = Number(param1);
         if(isNaN(n)) { return ""; }
         return GlobalFunc.FormatNumberToString(n,param2);
      }

      // Whole number with thousands commas for compact cards (Credits, Selected Module VALUE).
      internal static function numSep(param1:*):String
      {
         var raw:String = num(param1,0);
         if(raw.length <= 3 || raw.indexOf(",") >= 0) { return raw; }
         var neg:Boolean = raw.charAt(0) == "-";
         var digits:String = neg ? raw.substring(1) : raw;
         if(!/^\d+$/.test(digits)) { return raw; }
         var out:String = "";
         var i:int = digits.length;
         var n:int = 0;
         while(i > 0)
         {
            i--;
            if(n > 0 && n % 3 == 0) { out = "," + out; }
            out = digits.charAt(i) + out;
            n++;
         }
         return neg ? "-" + out : out;
      }

      // Two ends that print the same (12.2 and 12.7 at no places) show as one number.
      internal static function range(param1:Number, param2:Number, param3:uint = 0):String
      {
         if(isNaN(param1) || isNaN(param2)) { return "\u2014"; }
         var lo:String = num(param1,param3);
         var hi:String = num(param2,param3);
         return lo == hi ? lo : lo + "\u2013" + hi;
      }

      internal static function hex6(param1:uint):String
      {
         var s:String = (param1 & 0xFFFFFF).toString(16).toUpperCase();
         while(s.length < 6) { s = "0" + s; }
         return s;
      }

      internal static function parseHex(param1:String):int
      {
         var t:String = param1 == null ? "" : param1;
         if(t.charAt(0) == "#") { t = t.substring(1); }
         if(t.length != 6) { return -1; }
         var n:uint = 0;
         var i:int = 0;
         while(i < 6)
         {
            var c:Number = parseInt(t.charAt(i),16);
            if(isNaN(c)) { return -1; }
            n = (n << 4) + uint(c);
            i++;
         }
         return int(n);
      }

      // Standard HSB to RGB. The game's own conversion is not exposed, so a hex shown from the
      // picker's three values is an estimate (flagged in the Colors panel).
      internal static function hsb(param1:Number, param2:Number, param3:Number):uint
      {
         var h:Number = (param1 - Math.floor(param1)) * 6;
         var s:Number = Math.max(0,Math.min(1,param2));
         var v:Number = Math.max(0,Math.min(1,param3));
         var i:int = int(Math.floor(h));
         var f:Number = h - i;
         var p:Number = v * (1 - s);
         var q:Number = v * (1 - s * f);
         var t:Number = v * (1 - s * (1 - f));
         var r:Number = v;
         var g:Number = t;
         var b:Number = p;
         if(i == 1) { r = q; g = v; b = p; }
         else if(i == 2) { r = p; g = v; b = t; }
         else if(i == 3) { r = p; g = q; b = v; }
         else if(i == 4) { r = t; g = p; b = v; }
         else if(i >= 5) { r = v; g = p; b = q; }
         return (uint(Math.round(r * 255)) << 16) | (uint(Math.round(g * 255)) << 8) | uint(Math.round(b * 255));
      }

      internal static function toHsb(param1:uint):Array
      {
         var r:Number = ((param1 >> 16) & 255) / 255;
         var g:Number = ((param1 >> 8) & 255) / 255;
         var b:Number = (param1 & 255) / 255;
         var hi:Number = Math.max(r,g,b);
         var lo:Number = Math.min(r,g,b);
         var d:Number = hi - lo;
         var h:Number = 0;
         if(d > 0)
         {
            if(hi == r) { h = ((g - b) / d) % 6; }
            else if(hi == g) { h = (b - r) / d + 2; }
            else { h = (r - g) / d + 4; }
            h /= 6;
            if(h < 0) { h += 1; }
         }
         return [h,hi > 0 ? d / hi : 0,hi];
      }

      // Vector icons drawn in a square of side param5 at (param3, param4). No game art is used.
      internal function icon(param1:Graphics, param2:String, param3:Number, param4:Number, param5:Number, param6:uint, param7:Number = 1):void
      {
         var s:Number = param5;
         var cx:Number = param3 + s / 2;
         var cy:Number = param4 + s / 2;
         var t:Number = Math.max(1.2,s / 10);
         param1.lineStyle(t,param6,param7,true,"normal","round","round");
         switch(param2)
         {
            case "gear":
               param1.lineStyle();
               param1.beginFill(param6,param7);
               var k:int = 0;
               while(k < 8)
               {
                  var ang:Number = k * Math.PI / 4;
                  var tx:Number = cx + Math.cos(ang) * s * 0.36;
                  var ty:Number = cy + Math.sin(ang) * s * 0.36;
                  param1.drawCircle(tx,ty,s * 0.1);
                  k++;
               }
               param1.drawCircle(cx,cy,s * 0.32);
               param1.endFill();
               param1.beginFill(FILL,1);
               param1.drawCircle(cx,cy,s * 0.13);
               param1.endFill();
               break;
            case "eye":
            case "eyeOff":
               param1.moveTo(param3 + s * 0.06,cy);
               param1.curveTo(cx,param4 + s * 0.08,param3 + s * 0.94,cy);
               param1.curveTo(cx,param4 + s * 0.92,param3 + s * 0.06,cy);
               param1.drawCircle(cx,cy,s * 0.14);
               if(param2 == "eyeOff")
               {
                  param1.moveTo(param3 + s * 0.15,param4 + s * 0.88);
                  param1.lineTo(param3 + s * 0.85,param4 + s * 0.12);
               }
               break;
            case "search":
               param1.drawCircle(param3 + s * 0.42,param4 + s * 0.42,s * 0.28);
               param1.moveTo(param3 + s * 0.63,param4 + s * 0.63);
               param1.lineTo(param3 + s * 0.9,param4 + s * 0.9);
               break;
            case "chevR":
               param1.moveTo(param3 + s * 0.38,param4 + s * 0.22);
               param1.lineTo(param3 + s * 0.64,cy);
               param1.lineTo(param3 + s * 0.38,param4 + s * 0.78);
               break;
            case "chevL":
               param1.moveTo(param3 + s * 0.62,param4 + s * 0.22);
               param1.lineTo(param3 + s * 0.36,cy);
               param1.lineTo(param3 + s * 0.62,param4 + s * 0.78);
               break;
            case "chevD":
               param1.moveTo(param3 + s * 0.22,param4 + s * 0.38);
               param1.lineTo(cx,param4 + s * 0.64);
               param1.lineTo(param3 + s * 0.78,param4 + s * 0.38);
               break;
            case "chevU":
               param1.moveTo(param3 + s * 0.22,param4 + s * 0.62);
               param1.lineTo(cx,param4 + s * 0.36);
               param1.lineTo(param3 + s * 0.78,param4 + s * 0.62);
               break;
            case "chevUU":
               param1.moveTo(param3 + s * 0.25,param4 + s * 0.5);
               param1.lineTo(cx,param4 + s * 0.28);
               param1.lineTo(param3 + s * 0.75,param4 + s * 0.5);
               param1.moveTo(param3 + s * 0.25,param4 + s * 0.74);
               param1.lineTo(cx,param4 + s * 0.52);
               param1.lineTo(param3 + s * 0.75,param4 + s * 0.74);
               break;
            case "chevDD":
               param1.moveTo(param3 + s * 0.25,param4 + s * 0.26);
               param1.lineTo(cx,param4 + s * 0.48);
               param1.lineTo(param3 + s * 0.75,param4 + s * 0.26);
               param1.moveTo(param3 + s * 0.25,param4 + s * 0.5);
               param1.lineTo(cx,param4 + s * 0.72);
               param1.lineTo(param3 + s * 0.75,param4 + s * 0.5);
               break;
            case "pin":
            case "pinOff":
               // A thumbtack: the head and body as one shape, then the needle. "pin"
               // is filled (a pinned pill), "pinOff" is the same shape in outline.
               if(param2 == "pin")
               {
                  param1.lineStyle();
                  param1.beginFill(param6,param7);
               }
               param1.moveTo(param3 + s * 0.3,param4 + s * 0.1);
               param1.lineTo(param3 + s * 0.7,param4 + s * 0.1);
               param1.lineTo(param3 + s * 0.63,param4 + s * 0.2);
               param1.lineTo(param3 + s * 0.63,param4 + s * 0.42);
               param1.lineTo(param3 + s * 0.78,param4 + s * 0.58);
               param1.lineTo(param3 + s * 0.22,param4 + s * 0.58);
               param1.lineTo(param3 + s * 0.37,param4 + s * 0.42);
               param1.lineTo(param3 + s * 0.37,param4 + s * 0.2);
               param1.lineTo(param3 + s * 0.3,param4 + s * 0.1);
               if(param2 == "pin")
               {
                  param1.endFill();
                  param1.lineStyle(t,param6,param7,true,"normal","round","round");
               }
               param1.moveTo(cx,param4 + s * 0.58);
               param1.lineTo(cx,param4 + s * 0.92);
               break;
            case "dockU":
               param1.moveTo(param3 + s * 0.22,param4 + s * 0.24);
               param1.lineTo(param3 + s * 0.78,param4 + s * 0.24);
               param1.moveTo(param3 + s * 0.26,param4 + s * 0.72);
               param1.lineTo(cx,param4 + s * 0.44);
               param1.lineTo(param3 + s * 0.74,param4 + s * 0.72);
               break;
            case "dockL":
               param1.moveTo(param3 + s * 0.24,param4 + s * 0.2);
               param1.lineTo(param3 + s * 0.24,param4 + s * 0.8);
               param1.moveTo(param3 + s * 0.7,param4 + s * 0.26);
               param1.lineTo(param3 + s * 0.44,cy);
               param1.lineTo(param3 + s * 0.7,param4 + s * 0.74);
               break;
            case "dockR":
               param1.moveTo(param3 + s * 0.76,param4 + s * 0.2);
               param1.lineTo(param3 + s * 0.76,param4 + s * 0.8);
               param1.moveTo(param3 + s * 0.3,param4 + s * 0.26);
               param1.lineTo(param3 + s * 0.56,cy);
               param1.lineTo(param3 + s * 0.3,param4 + s * 0.74);
               break;
            case "x":
               param1.moveTo(param3 + s * 0.28,param4 + s * 0.28);
               param1.lineTo(param3 + s * 0.72,param4 + s * 0.72);
               param1.moveTo(param3 + s * 0.72,param4 + s * 0.28);
               param1.lineTo(param3 + s * 0.28,param4 + s * 0.72);
               break;
            case "xCircle":
               param1.drawCircle(cx,cy,s * 0.42);
               param1.moveTo(param3 + s * 0.36,param4 + s * 0.36);
               param1.lineTo(param3 + s * 0.64,param4 + s * 0.64);
               param1.moveTo(param3 + s * 0.64,param4 + s * 0.36);
               param1.lineTo(param3 + s * 0.36,param4 + s * 0.64);
               break;
            case "plus":
               param1.moveTo(cx,param4 + s * 0.24);
               param1.lineTo(cx,param4 + s * 0.76);
               param1.moveTo(param3 + s * 0.24,cy);
               param1.lineTo(param3 + s * 0.76,cy);
               break;
            case "check":
               param1.moveTo(param3 + s * 0.2,param4 + s * 0.52);
               param1.lineTo(param3 + s * 0.42,param4 + s * 0.74);
               param1.lineTo(param3 + s * 0.82,param4 + s * 0.3);
               break;
            case "checkCircle":
               param1.drawCircle(cx,cy,s * 0.42);
               param1.moveTo(param3 + s * 0.3,param4 + s * 0.52);
               param1.lineTo(param3 + s * 0.45,param4 + s * 0.66);
               param1.lineTo(param3 + s * 0.72,param4 + s * 0.38);
               break;
            case "diamond":
               param1.lineStyle();
               param1.beginFill(param6,param7);
               param1.moveTo(cx,param4 + s * 0.2);
               param1.lineTo(param3 + s * 0.8,cy);
               param1.lineTo(cx,param4 + s * 0.8);
               param1.lineTo(param3 + s * 0.2,cy);
               param1.lineTo(cx,param4 + s * 0.2);
               param1.endFill();
               break;
            case "dot":
               param1.lineStyle();
               param1.beginFill(param6,param7);
               param1.drawCircle(cx,cy,s * 0.22);
               param1.endFill();
               break;
            case "columns":
               param1.moveTo(param3 + s * 0.25,param4 + s * 0.2);
               param1.lineTo(param3 + s * 0.25,param4 + s * 0.8);
               param1.moveTo(cx,param4 + s * 0.2);
               param1.lineTo(cx,param4 + s * 0.8);
               param1.moveTo(param3 + s * 0.75,param4 + s * 0.2);
               param1.lineTo(param3 + s * 0.75,param4 + s * 0.8);
               break;
            case "rows":
               param1.moveTo(param3 + s * 0.2,param4 + s * 0.3);
               param1.lineTo(param3 + s * 0.8,param4 + s * 0.3);
               param1.moveTo(param3 + s * 0.2,cy);
               param1.lineTo(param3 + s * 0.8,cy);
               param1.moveTo(param3 + s * 0.2,param4 + s * 0.7);
               param1.lineTo(param3 + s * 0.8,param4 + s * 0.7);
               break;
            case "compact":
               param1.moveTo(param3 + s * 0.2,param4 + s * 0.38);
               param1.lineTo(param3 + s * 0.8,param4 + s * 0.38);
               param1.moveTo(param3 + s * 0.2,param4 + s * 0.62);
               param1.lineTo(param3 + s * 0.8,param4 + s * 0.62);
               break;
            case "lock":
               param1.drawRoundRect(param3 + s * 0.24,param4 + s * 0.46,s * 0.52,s * 0.38,4,4);
               param1.moveTo(param3 + s * 0.34,param4 + s * 0.46);
               param1.lineTo(param3 + s * 0.34,param4 + s * 0.34);
               param1.curveTo(cx,param4 + s * 0.08,param3 + s * 0.66,param4 + s * 0.34);
               param1.lineTo(param3 + s * 0.66,param4 + s * 0.46);
               break;
            case "sortDown":
               param1.lineStyle();
               param1.beginFill(param6,param7);
               param1.moveTo(param3 + s * 0.22,param4 + s * 0.36);
               param1.lineTo(param3 + s * 0.78,param4 + s * 0.36);
               param1.lineTo(cx,param4 + s * 0.72);
               param1.lineTo(param3 + s * 0.22,param4 + s * 0.36);
               param1.endFill();
               break;
            case "sortUp":
               param1.lineStyle();
               param1.beginFill(param6,param7);
               param1.moveTo(param3 + s * 0.22,param4 + s * 0.64);
               param1.lineTo(param3 + s * 0.78,param4 + s * 0.64);
               param1.lineTo(cx,param4 + s * 0.28);
               param1.lineTo(param3 + s * 0.22,param4 + s * 0.64);
               param1.endFill();
               break;
            case "handle":
               param1.lineStyle();
               param1.beginFill(param6,param7);
               var hr:int = 0;
               while(hr < 3)
               {
                  // Mockup 8 grip: two columns of three 3 px dots.
                  param1.drawCircle(param3 + s * 0.36,param4 + s * (0.25 + hr * 0.25),s * 0.095);
                  param1.drawCircle(param3 + s * 0.64,param4 + s * (0.25 + hr * 0.25),s * 0.095);
                  hr++;
               }
               param1.endFill();
               break;
            case "import":
               param1.moveTo(cx,param4 + s * 0.16);
               param1.lineTo(cx,param4 + s * 0.62);
               param1.moveTo(param3 + s * 0.32,param4 + s * 0.44);
               param1.lineTo(cx,param4 + s * 0.64);
               param1.lineTo(param3 + s * 0.68,param4 + s * 0.44);
               param1.moveTo(param3 + s * 0.2,param4 + s * 0.84);
               param1.lineTo(param3 + s * 0.8,param4 + s * 0.84);
               break;
            case "export":
               param1.moveTo(cx,param4 + s * 0.66);
               param1.lineTo(cx,param4 + s * 0.18);
               param1.moveTo(param3 + s * 0.32,param4 + s * 0.38);
               param1.lineTo(cx,param4 + s * 0.16);
               param1.lineTo(param3 + s * 0.68,param4 + s * 0.38);
               param1.moveTo(param3 + s * 0.2,param4 + s * 0.84);
               param1.lineTo(param3 + s * 0.8,param4 + s * 0.84);
               break;
            case "save":
               param1.drawRoundRect(param3 + s * 0.2,param4 + s * 0.2,s * 0.6,s * 0.6,3,3);
               param1.moveTo(param3 + s * 0.34,param4 + s * 0.2);
               param1.lineTo(param3 + s * 0.34,param4 + s * 0.4);
               param1.lineTo(param3 + s * 0.62,param4 + s * 0.4);
               param1.lineTo(param3 + s * 0.62,param4 + s * 0.2);
               break;
            case "dropper":
               param1.moveTo(param3 + s * 0.22,param4 + s * 0.8);
               param1.lineTo(param3 + s * 0.6,param4 + s * 0.42);
               param1.moveTo(param3 + s * 0.52,param4 + s * 0.32);
               param1.lineTo(param3 + s * 0.7,param4 + s * 0.5);
               param1.moveTo(param3 + s * 0.6,param4 + s * 0.4);
               param1.lineTo(param3 + s * 0.76,param4 + s * 0.24);
               break;
            case "warn":
               param1.moveTo(cx,param4 + s * 0.14);
               param1.lineTo(param3 + s * 0.9,param4 + s * 0.84);
               param1.lineTo(param3 + s * 0.1,param4 + s * 0.84);
               param1.lineTo(cx,param4 + s * 0.14);
               param1.moveTo(cx,param4 + s * 0.4);
               param1.lineTo(cx,param4 + s * 0.6);
               param1.moveTo(cx,param4 + s * 0.7);
               param1.lineTo(cx,param4 + s * 0.72);
               break;
            case "alert":
               param1.drawCircle(cx,cy,s * 0.42);
               param1.moveTo(cx,param4 + s * 0.28);
               param1.lineTo(cx,param4 + s * 0.54);
               param1.moveTo(cx,param4 + s * 0.68);
               param1.lineTo(cx,param4 + s * 0.7);
               break;
            case "info":
               param1.drawCircle(cx,cy,s * 0.42);
               param1.moveTo(cx,param4 + s * 0.46);
               param1.lineTo(cx,param4 + s * 0.7);
               param1.moveTo(cx,param4 + s * 0.3);
               param1.lineTo(cx,param4 + s * 0.32);
               break;
            case "question":
               param1.drawCircle(cx,cy,s * 0.42);
               param1.moveTo(param3 + s * 0.38,param4 + s * 0.38);
               param1.curveTo(cx,param4 + s * 0.18,param3 + s * 0.62,param4 + s * 0.38);
               param1.curveTo(param3 + s * 0.64,param4 + s * 0.5,cx,param4 + s * 0.56);
               param1.moveTo(cx,param4 + s * 0.7);
               param1.lineTo(cx,param4 + s * 0.72);
               break;
            case "globe":
               param1.drawCircle(cx,cy,s * 0.4);
               param1.moveTo(param3 + s * 0.1,cy);
               param1.lineTo(param3 + s * 0.9,cy);
               param1.drawEllipse(param3 + s * 0.32,param4 + s * 0.1,s * 0.36,s * 0.8);
               break;
            case "pack":
               param1.drawRoundRect(param3 + s * 0.14,param4 + s * 0.3,s * 0.52,s * 0.52,4,4);
               param1.moveTo(param3 + s * 0.34,param4 + s * 0.3);
               param1.lineTo(param3 + s * 0.34,param4 + s * 0.14);
               param1.lineTo(param3 + s * 0.86,param4 + s * 0.14);
               param1.lineTo(param3 + s * 0.86,param4 + s * 0.66);
               param1.lineTo(param3 + s * 0.66,param4 + s * 0.66);
               break;
            case "home":
               // A house outline: the Home Ship mark on the hangar page.
               param1.moveTo(param3 + s * 0.12,param4 + s * 0.5);
               param1.lineTo(cx,param4 + s * 0.15);
               param1.lineTo(param3 + s * 0.88,param4 + s * 0.5);
               param1.moveTo(param3 + s * 0.25,param4 + s * 0.43);
               param1.lineTo(param3 + s * 0.25,param4 + s * 0.85);
               param1.lineTo(param3 + s * 0.75,param4 + s * 0.85);
               param1.lineTo(param3 + s * 0.75,param4 + s * 0.43);
               break;
            case "arrange":
               param1.drawRect(param3 + s * 0.18,param4 + s * 0.18,s * 0.26,s * 0.26);
               param1.drawRect(param3 + s * 0.56,param4 + s * 0.18,s * 0.26,s * 0.26);
               param1.drawRect(param3 + s * 0.18,param4 + s * 0.56,s * 0.26,s * 0.26);
               param1.drawRect(param3 + s * 0.56,param4 + s * 0.56,s * 0.26,s * 0.26);
               break;
            case "grid4":
               // Four rounded squares: the ALL CATEGORIES button.
               param1.drawRoundRect(param3 + s * 0.12,param4 + s * 0.12,s * 0.3,s * 0.3,3,3);
               param1.drawRoundRect(param3 + s * 0.58,param4 + s * 0.12,s * 0.3,s * 0.3,3,3);
               param1.drawRoundRect(param3 + s * 0.12,param4 + s * 0.58,s * 0.3,s * 0.3,3,3);
               param1.drawRoundRect(param3 + s * 0.58,param4 + s * 0.58,s * 0.3,s * 0.3,3,3);
               break;
            // Key cap shapes (keycap): the arrow keys and D-pad directions, and the
            // PlayStation face buttons. Lines, like the other icons, so they need no glyph.
            case "keyLeft":
               param1.moveTo(param3 + s * 0.84,cy);
               param1.lineTo(param3 + s * 0.16,cy);
               param1.moveTo(param3 + s * 0.44,param4 + s * 0.22);
               param1.lineTo(param3 + s * 0.16,cy);
               param1.lineTo(param3 + s * 0.44,param4 + s * 0.78);
               break;
            case "keyRight":
               param1.moveTo(param3 + s * 0.16,cy);
               param1.lineTo(param3 + s * 0.84,cy);
               param1.moveTo(param3 + s * 0.56,param4 + s * 0.22);
               param1.lineTo(param3 + s * 0.84,cy);
               param1.lineTo(param3 + s * 0.56,param4 + s * 0.78);
               break;
            case "keyUp":
               param1.moveTo(cx,param4 + s * 0.84);
               param1.lineTo(cx,param4 + s * 0.16);
               param1.moveTo(param3 + s * 0.22,param4 + s * 0.44);
               param1.lineTo(cx,param4 + s * 0.16);
               param1.lineTo(param3 + s * 0.78,param4 + s * 0.44);
               break;
            case "keyDown":
               param1.moveTo(cx,param4 + s * 0.16);
               param1.lineTo(cx,param4 + s * 0.84);
               param1.moveTo(param3 + s * 0.22,param4 + s * 0.56);
               param1.lineTo(cx,param4 + s * 0.84);
               param1.lineTo(param3 + s * 0.78,param4 + s * 0.56);
               break;
            case "keyCross":
               param1.moveTo(param3 + s * 0.22,param4 + s * 0.22);
               param1.lineTo(param3 + s * 0.78,param4 + s * 0.78);
               param1.moveTo(param3 + s * 0.78,param4 + s * 0.22);
               param1.lineTo(param3 + s * 0.22,param4 + s * 0.78);
               break;
            case "keyCircle":
               param1.drawCircle(cx,cy,s * 0.32);
               break;
            case "keySquare":
               param1.drawRect(param3 + s * 0.22,param4 + s * 0.22,s * 0.56,s * 0.56);
               break;
            case "keyTriangle":
               param1.moveTo(cx,param4 + s * 0.18);
               param1.lineTo(param3 + s * 0.82,param4 + s * 0.78);
               param1.lineTo(param3 + s * 0.18,param4 + s * 0.78);
               param1.lineTo(cx,param4 + s * 0.18);
               break;
            default:
               this.categoryIcon(param1,param2,param3,param4,s,param6,param7);
         }
         param1.lineStyle();
      }

      // Our own drawings for the 14 vanilla categories, plus a generic box for any category a
      // mod such as a shared category plugin adds.
      private function categoryIcon(param1:Graphics, param2:String, param3:Number, param4:Number, param5:Number, param6:uint, param7:Number):void
      {
         var s:Number = param5;
         var cx:Number = param3 + s / 2;
         var cy:Number = param4 + s / 2;
         switch(param2)
         {
            case "cat:weapons":
               param1.drawCircle(cx,cy,s * 0.3);
               param1.moveTo(cx,param4 + s * 0.08);
               param1.lineTo(cx,param4 + s * 0.32);
               param1.moveTo(cx,param4 + s * 0.68);
               param1.lineTo(cx,param4 + s * 0.92);
               param1.moveTo(param3 + s * 0.08,cy);
               param1.lineTo(param3 + s * 0.32,cy);
               param1.moveTo(param3 + s * 0.68,cy);
               param1.lineTo(param3 + s * 0.92,cy);
               break;
            case "cat:engines":
               param1.moveTo(param3 + s * 0.2,param4 + s * 0.3);
               param1.lineTo(param3 + s * 0.6,param4 + s * 0.3);
               param1.lineTo(param3 + s * 0.84,param4 + s * 0.16);
               param1.lineTo(param3 + s * 0.84,param4 + s * 0.84);
               param1.lineTo(param3 + s * 0.6,param4 + s * 0.7);
               param1.lineTo(param3 + s * 0.2,param4 + s * 0.7);
               param1.lineTo(param3 + s * 0.2,param4 + s * 0.3);
               break;
            case "cat:reactors":
               param1.drawCircle(cx,cy,s * 0.38);
               param1.drawCircle(cx,cy,s * 0.14);
               break;
            case "cat:gravdrives":
               param1.moveTo(param3 + s * 0.16,param4 + s * 0.3);
               param1.lineTo(param3 + s * 0.4,cy);
               param1.lineTo(param3 + s * 0.16,param4 + s * 0.7);
               param1.moveTo(param3 + s * 0.5,param4 + s * 0.3);
               param1.lineTo(param3 + s * 0.74,cy);
               param1.lineTo(param3 + s * 0.5,param4 + s * 0.7);
               break;
            case "cat:shields":
               param1.moveTo(cx,param4 + s * 0.12);
               param1.lineTo(param3 + s * 0.84,param4 + s * 0.26);
               param1.curveTo(param3 + s * 0.84,param4 + s * 0.76,cx,param4 + s * 0.9);
               param1.curveTo(param3 + s * 0.16,param4 + s * 0.76,param3 + s * 0.16,param4 + s * 0.26);
               param1.lineTo(cx,param4 + s * 0.12);
               break;
            case "cat:fueltanks":
               param1.drawRoundRect(param3 + s * 0.28,param4 + s * 0.12,s * 0.44,s * 0.76,s * 0.3,s * 0.3);
               param1.moveTo(param3 + s * 0.28,cy);
               param1.lineTo(param3 + s * 0.72,cy);
               break;
            case "cat:cargo":
               param1.drawRect(param3 + s * 0.16,param4 + s * 0.28,s * 0.68,s * 0.54);
               param1.moveTo(param3 + s * 0.16,param4 + s * 0.46);
               param1.lineTo(param3 + s * 0.84,param4 + s * 0.46);
               break;
            case "cat:cockpits":
               param1.moveTo(param3 + s * 0.12,param4 + s * 0.7);
               param1.curveTo(cx,param4 + s * 0.04,param3 + s * 0.88,param4 + s * 0.7);
               param1.lineTo(param3 + s * 0.12,param4 + s * 0.7);
               break;
            case "cat:habs":
               param1.moveTo(param3 + s * 0.14,param4 + s * 0.48);
               param1.lineTo(cx,param4 + s * 0.16);
               param1.lineTo(param3 + s * 0.86,param4 + s * 0.48);
               param1.moveTo(param3 + s * 0.24,param4 + s * 0.42);
               param1.lineTo(param3 + s * 0.24,param4 + s * 0.84);
               param1.lineTo(param3 + s * 0.76,param4 + s * 0.84);
               param1.lineTo(param3 + s * 0.76,param4 + s * 0.42);
               break;
            case "cat:bays":
               param1.moveTo(param3 + s * 0.2,param4 + s * 0.16);
               param1.lineTo(param3 + s * 0.2,param4 + s * 0.84);
               param1.lineTo(param3 + s * 0.8,param4 + s * 0.84);
               param1.lineTo(param3 + s * 0.8,param4 + s * 0.16);
               param1.moveTo(param3 + s * 0.36,param4 + s * 0.56);
               param1.lineTo(param3 + s * 0.64,param4 + s * 0.56);
               break;
            case "cat:dockers":
               param1.drawCircle(cx,cy,s * 0.36);
               param1.moveTo(cx,param4 + s * 0.14);
               param1.lineTo(cx,param4 + s * 0.86);
               break;
            case "cat:gear":
               param1.moveTo(param3 + s * 0.2,param4 + s * 0.2);
               param1.lineTo(param3 + s * 0.5,param4 + s * 0.6);
               param1.lineTo(param3 + s * 0.8,param4 + s * 0.2);
               param1.moveTo(param3 + s * 0.5,param4 + s * 0.6);
               param1.lineTo(param3 + s * 0.5,param4 + s * 0.84);
               param1.moveTo(param3 + s * 0.3,param4 + s * 0.84);
               param1.lineTo(param3 + s * 0.7,param4 + s * 0.84);
               break;
            case "cat:structural":
               param1.drawRect(param3 + s * 0.16,param4 + s * 0.16,s * 0.68,s * 0.68);
               param1.moveTo(param3 + s * 0.16,param4 + s * 0.16);
               param1.lineTo(param3 + s * 0.84,param4 + s * 0.84);
               param1.moveTo(param3 + s * 0.84,param4 + s * 0.16);
               param1.lineTo(param3 + s * 0.16,param4 + s * 0.84);
               break;
            case "cat:equipment":
               param1.drawCircle(cx,cy,s * 0.34);
               param1.drawCircle(cx,cy,s * 0.12);
               break;
            default:
               param1.drawRoundRect(param3 + s * 0.2,param4 + s * 0.2,s * 0.6,s * 0.6,4,4);
         }
      }
   }
}
