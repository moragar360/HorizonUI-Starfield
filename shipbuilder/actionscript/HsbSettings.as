package
{
   import flash.display.Graphics;
   import flash.text.TextField;
   import flash.system.Capabilities;

   // Purpose: Ship Builder settings in the Horizon Settings 2.0 shell. Top bar, tabs, a left
   //    section list, the open section's rows, a live preview, setting details, and a keyboard
   //    footer. The metrics match the HUD window (header 52, tabs 38, sidebar 248, preview 196,
   //    footer 46). This movie cannot call the HUD's drawer, so the shell is drawn with HsbKit,
   //    whose outline is the same ring the HUD uses.
   // Inputs: the builder's current settings; pointer, wheel, keys, and typed characters.
   // Outputs: edits show at once. The ini is written only when OK is pressed (SET lines, then
   //    SET END). Cancel puts back the values from when the window opened and writes nothing.
   // Dependencies: HorizonShipBuilder (fields, setSetting, saveSettings, restyle, place),
   //    HsbKit, HsbDialog, HsbBulk. No per-frame work. The page list is built once.
   // Author: Moragar. Last modified: 2026-12-07.
   public class HsbSettings extends HsbBox
   {
      private static const PANEL_ROWS:Array = [["Power","Power"],["Module","Selected module"],["Credits","Credits"],["Stats","Stats"],["Hints","Hints"]];
      private static const OPACITY_MIN:Number = 0.4;
      private static const MARGIN_MAX:int = 120;
      private static const MARGIN_STEP:int = 2;
      private static const SCALE_MIN:Number = 0.8;
      private static const SCALE_MAX:Number = 1.3;
      private static const STEP:Number = 0.05;
      // One step of PARTS WINDOW HEIGHT, in layout units: about two rows of the list.
      private static const HEIGHT_STEP:int = 80;
      // HUD Settings metrics (horizon_block.as): list row 48 (HZ51_ROW), sidebar row 44.
      private static const ROW_H:Number = 48;
      private static const SIDE_ROW:Number = 44;
      private static const SWATCH_ROW:Number = 72;
      private static const SLIDER_ROW:Number = 76;
      // A section's caption and rule above its box: the HUD's HZ51_SEC (hz51_insert.as).
      private static const SECTION_H:Number = 36;
      // The (i) beside a row's name: a 12 px disc, as the HUD's HZ51_INFO_R of 6.
      // HsbKit's "info" icon draws its ring at 0.42 of its square, so a 14 px
      // square gives that disc; the square is set 1 px up and left of the disc.
      private static const INFO_DISC:Number = 12;
      private static const INFO_ICON:Number = 14;
      internal static const TABS:Array = ["PANELS","APPEARANCE","PARTS","SYSTEM","DEBUG"];
      // The Horizon HUD's accent names, in the order of HorizonShipBuilder.ACCENTS; CUSTOM is 13.
      internal static const ACCENT_NAMES:Array = ["CYAN","TEAL","AMBER","VIOLET","LIME","WHITE","ROSE","ORANGE","SKY","GOLD","MINT","STEEL","DEEP BLUE"];
      private static const BINDABLE:String = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789/\\.,-=[]'`";
      // Ten interface languages for Compact mode settings strings. American English is the source.
      internal static const COMPACT_WORDS:Object = {
         "en":{"compact":"COMPACT","bulkAssign":"BULK ASSIGN","optGlobal":"Global","optNormal":"Normal","optCompact":"Compact","powerCompact":"POWER LAYOUT","moduleCompact":"SELECTED MODULE LAYOUT","creditsCompact":"CREDITS LAYOUT","statsCompact":"BOTTOM BAR LAYOUT","browserCompact":"PARTS WINDOW LAYOUT","cardDesc":"Global follows the Compact toggle at the top. Normal or Compact overrides it.","cardMore":"Global follows the COMPACT toggle at the top of Settings. Normal always uses the full card. Compact always uses the compact card."},
         "de":{"compact":"KOMPAKT","bulkAssign":"SAMMELZUWEISUNG","optGlobal":"Global","optNormal":"Normal","optCompact":"Kompakt","powerCompact":"ENERGIE-LAYOUT","moduleCompact":"MODUL-LAYOUT","creditsCompact":"CREDITS-LAYOUT","statsCompact":"UNTERE LEISTE","browserCompact":"TEILEFENSTER-LAYOUT","cardDesc":"Global folgt dem Kompakt-Schalter oben. Normal oder Kompakt ersetzt ihn.","cardMore":"Global folgt dem KOMPAKT-Schalter oben in den Einstellungen. Normal nutzt immer die volle Karte. Kompakt nutzt immer die kompakte Karte."},
         "fr":{"compact":"COMPACT","bulkAssign":"AFFECTATION LOT","optGlobal":"Global","optNormal":"Normal","optCompact":"Compact","powerCompact":"AFFICHAGE \u00c9NERGIE","moduleCompact":"AFFICHAGE MODULE","creditsCompact":"AFFICHAGE CR\u00c9DITS","statsCompact":"AFFICHAGE BARRE BAS","browserCompact":"AFFICHAGE PI\u00c8CES","cardDesc":"Global suit le bouton Compact en haut. Normal ou Compact le remplace.","cardMore":"Global suit le bouton COMPACT en haut des param\u00e8tres. Normal affiche toujours la carte compl\u00e8te. Compact affiche toujours la carte compacte."},
         "it":{"compact":"COMPATTO","bulkAssign":"ASSEGNA IN BLOCCO","optGlobal":"Globale","optNormal":"Normale","optCompact":"Compatto","powerCompact":"LAYOUT ENERGIA","moduleCompact":"LAYOUT MODULO","creditsCompact":"LAYOUT CREDITI","statsCompact":"LAYOUT BARRA INFERIORE","browserCompact":"LAYOUT FINESTRA PARTI","cardDesc":"Globale segue l'interruttore Compatto in alto. Normale o Compatto lo sostituisce.","cardMore":"Globale segue l'interruttore COMPATTO in cima alle impostazioni. Normale usa sempre la scheda completa. Compatto usa sempre la scheda compatta."},
         "es":{"compact":"COMPACTO","bulkAssign":"ASIGNACI\u00d3N MASIVA","optGlobal":"Global","optNormal":"Normal","optCompact":"Compacto","powerCompact":"DISE\u00d1O DE ENERG\u00cdA","moduleCompact":"DISE\u00d1O DE M\u00d3DULO","creditsCompact":"DISE\u00d1O DE CR\u00c9DITOS","statsCompact":"DISE\u00d1O BARRA INFERIOR","browserCompact":"DISE\u00d1O DE PIEZAS","cardDesc":"Global sigue el interruptor Compacto arriba. Normal o Compacto lo anula.","cardMore":"Global sigue el interruptor COMPACTO arriba en Ajustes. Normal siempre usa la tarjeta completa. Compacto siempre usa la tarjeta compacta."},
         "es-mx":{"compact":"COMPACTO","bulkAssign":"ASIGNACI\u00d3N MASIVA","optGlobal":"Global","optNormal":"Normal","optCompact":"Compacto","powerCompact":"DISE\u00d1O DE ENERG\u00cdA","moduleCompact":"DISE\u00d1O DE M\u00d3DULO","creditsCompact":"DISE\u00d1O DE CR\u00c9DITOS","statsCompact":"DISE\u00d1O BARRA INFERIOR","browserCompact":"DISE\u00d1O DE PIEZAS","cardDesc":"Global sigue el interruptor Compacto arriba. Normal o Compacto lo anula.","cardMore":"Global sigue el interruptor COMPACTO en la parte superior de Ajustes. Normal siempre usa la tarjeta completa. Compacto siempre usa la tarjeta compacta."},
         "ja":{"compact":"\u30b3\u30f3\u30d1\u30af\u30c8","bulkAssign":"\u4e00\u62ec\u5272\u308a\u5f53\u3066","optGlobal":"\u30b0\u30ed\u30fc\u30d0\u30eb","optNormal":"\u901a\u5e38","optCompact":"\u30b3\u30f3\u30d1\u30af\u30c8","powerCompact":"\u30d1\u30ef\u30fc\u8868\u793a","moduleCompact":"\u9078\u629e\u30e2\u30b8\u30e5\u30fc\u30eb\u8868\u793a","creditsCompact":"\u30af\u30ec\u30b8\u30c3\u30c8\u8868\u793a","statsCompact":"\u4e0b\u90e8\u30d0\u30fc\u8868\u793a","browserCompact":"\u30d1\u30fc\u30c4\u4e00\u89a7\u8868\u793a","cardDesc":"\u30b0\u30ed\u30fc\u30d0\u30eb\u306f\u4e0a\u90e8\u306e\u30b3\u30f3\u30d1\u30af\u30c8\u8a2d\u5b9a\u306b\u5f93\u3044\u307e\u3059\u3002\u901a\u5e38\u307e\u305f\u306f\u30b3\u30f3\u30d1\u30af\u30c8\u3067\u500b\u5225\u8a2d\u5b9a\u3067\u304d\u307e\u3059\u3002","cardMore":"\u30b0\u30ed\u30fc\u30d0\u30eb\u306f\u8a2d\u5b9a\u4e0a\u90e8\u306e\u30b3\u30f3\u30d1\u30af\u30c8\u5207\u66ff\u306b\u5f93\u3044\u307e\u3059\u3002\u901a\u5e38\u306f\u5e38\u306b\u901a\u5e38\u30ab\u30fc\u30c9\u3001\u30b3\u30f3\u30d1\u30af\u30c8\u306f\u5e38\u306b\u30b3\u30f3\u30d1\u30af\u30c8\u30ab\u30fc\u30c9\u3092\u4f7f\u3044\u307e\u3059\u3002"},
         "pl":{"compact":"KOMPAKT","bulkAssign":"PRZYPISZ ZBIORCZO","optGlobal":"Globalnie","optNormal":"Normalny","optCompact":"Kompaktowy","powerCompact":"UK\u0141AD ZASILANIA","moduleCompact":"UK\u0141AD MODU\u0141U","creditsCompact":"UK\u0141AD KREDYT\u00d3W","statsCompact":"UK\u0141AD DOLNEGO PASKA","browserCompact":"UK\u0141AD OKNA CZ\u0118\u015aCI","cardDesc":"Globalnie pod\u0105\u017ca za prze\u0142\u0105cznikiem Kompakt u g\u00f3ry. Normalny lub Kompaktowy go nadpisuje.","cardMore":"Globalnie pod\u0105\u017ca za prze\u0142\u0105cznikiem KOMPAKT u g\u00f3ry ustawie\u0144. Normalny zawsze u\u017cywa pe\u0142nej karty. Kompaktowy zawsze u\u017cywa karty kompaktowej."},
         "pt-br":{"compact":"COMPACTO","bulkAssign":"ATRIBUIR EM LOTE","optGlobal":"Global","optNormal":"Normal","optCompact":"Compacto","powerCompact":"LAYOUT DE ENERGIA","moduleCompact":"LAYOUT DO M\u00d3DULO","creditsCompact":"LAYOUT DE CR\u00c9DITOS","statsCompact":"LAYOUT BARRA INFERIOR","browserCompact":"LAYOUT DE PE\u00c7AS","cardDesc":"Global segue o bot\u00e3o Compacto no topo. Normal ou Compacto substitui para este cart\u00e3o.","cardMore":"Global segue o bot\u00e3o COMPACTO no topo das configura\u00e7\u00f5es. Normal sempre usa o cart\u00e3o completo. Compacto sempre usa o cart\u00e3o compacto."},
         "zh-cn":{"compact":"\u7d27\u51d1","bulkAssign":"\u6279\u91cf\u5206\u914d","optGlobal":"\u5168\u5c40","optNormal":"\u6807\u51c6","optCompact":"\u7d27\u51d1","powerCompact":"\u80fd\u91cf\u5361\u5e03\u5c40","moduleCompact":"\u6240\u9009\u6a21\u5757\u5e03\u5c40","creditsCompact":"\u4fe1\u7528\u70b9\u5e03\u5c40","statsCompact":"\u5e95\u90e8\u72b6\u6001\u680f\u5e03\u5c40","browserCompact":"\u90e8\u4ef6\u7a97\u53e3\u5e03\u5c40","cardDesc":"\u5168\u5c40\u8ddf\u968f\u9876\u90e8\u7684\u7d27\u51d1\u5f00\u5173\u3002\u6807\u51c6\u6216\u7d27\u51d1\u53ef\u4e3a\u6b64\u5361\u7247\u5355\u72ec\u8986\u76d6\u3002","cardMore":"\u5168\u5c40\u8ddf\u968f\u8bbe\u7f6e\u9876\u90e8\u7684\u7d27\u51d1\u5f00\u5173\u3002\u6807\u51c6\u59cb\u7ec8\u4f7f\u7528\u5b8c\u6574\u5361\u7247\uff0c\u7d27\u51d1\u59cb\u7ec8\u4f7f\u7528\u7d27\u51d1\u5361\u7247\u3002"}
      };

      internal static function mapLang(param1:String):String
      {
         var code:String = param1 == null ? "" : String(param1).toLowerCase();
         if(code == "jp") { return "ja"; }
         if(code == "pt" || code == "ptbr" || code == "pt_br") { return "pt-br"; }
         if(code == "zh" || code == "zhhans" || code == "zh_cn" || code == "zh-hans") { return "zh-cn"; }
         if(code == "esmx" || code == "latam" || code == "es_mx") { return "es-mx"; }
         return COMPACT_WORDS[code] != null ? code : "en";
      }

      internal static function phrase(param1:String, param2:String):String
      {
         var table:Object = COMPACT_WORDS[mapLang(param1)];
         if(table == null) { table = COMPACT_WORDS["en"]; }
         var text:String = table[param2] != null ? String(table[param2]) : "";
         if(text.length == 0 && COMPACT_WORDS["en"][param2] != null) { text = String(COMPACT_WORDS["en"][param2]); }
         return text;
      }

      private var lang:String = "";

      private function playerLang():String
      {
         if(this.lang.length > 0) { return this.lang; }
         var raw:String = "";
         try { raw = String(Capabilities.language); }
         catch(e:Error) { raw = ""; }
         this.lang = mapLang(raw);
         return this.lang;
      }

      private function tr(param1:String):String
      {
         return phrase(this.playerLang(),param1);
      }

      // Ten interface languages for the font rows. American English is the source.
      internal static const FONT_WORDS:Object = {
         "en":{"match":"MATCH HORIZON UI FONT","font":"FONT","matchDesc":"Uses Horizon UI's current font when that menu is installed.","fontDesc":"Ship Builder's own font. Used when Match is off, or when Horizon UI is not installed.","matchMore":"On uses the font Horizon UI is using, when that font is installed. Off uses the Font row below. A font that is missing falls back to the game font.","fontMore":"Game font, Exo 2, Saira, Horizon Stellar, or Titillium Web. A family this language cannot draw is left out. The face is chosen when the builder opens and when this setting changes.","game":"GAME FONT","exo":"EXO 2","saira":"SAIRA","stellar":"HORIZON STELLAR","titillium":"TITILLIUM WEB","aerospace":"HORIZON AEROSPACE","roboto":"ROBOTO","semi":"GAME FONT (SEMIBOLD)"},
         "de":{"match":"HORIZON-UI-SCHRIFT ÜBERNEHMEN","font":"SCHRIFT","matchDesc":"Nutzt die aktuelle Schrift von Horizon UI, wenn dieses Menü installiert ist.","fontDesc":"Eigene Schrift des Ship Builders. Gilt, wenn die Übernahme aus ist oder Horizon UI fehlt.","matchMore":"Ein nutzt die Schrift von Horizon UI, wenn sie installiert ist. Aus nutzt die Schriftzeile darunter. Eine fehlende Schrift fällt auf die Spielschrift zurück.","fontMore":"Spielschrift, Exo 2, Saira, Horizon Stellar oder Titillium Web. Eine Familie, die diese Sprache nicht zeichnen kann, fehlt. Die Schrift wird beim Öffnen und bei dieser Einstellung gewählt.","game":"SPIELSCHRIFT","exo":"EXO 2","saira":"SAIRA","stellar":"HORIZON STELLAR","titillium":"TITILLIUM WEB","aerospace":"HORIZON AEROSPACE","roboto":"ROBOTO","semi":"SPIELSCHRIFT (HALBFETT)"},
         "fr":{"match":"REPRENDRE LA POLICE HORIZON UI","font":"POLICE","matchDesc":"Utilise la police actuelle de Horizon UI quand ce menu est installé.","fontDesc":"Police du Ship Builder. Utilisée quand la reprise est coupée, ou sans Horizon UI.","matchMore":"Activé utilise la police de Horizon UI, si elle est installée. Désactivé utilise la ligne Police. Une police absente revient à la police du jeu.","fontMore":"Police du jeu, Exo 2, Saira, Horizon Stellar ou Titillium Web. Une famille que cette langue ne peut pas dessiner est masquée. La police est choisie à l'ouverture et quand ce réglage change.","game":"POLICE DU JEU","exo":"EXO 2","saira":"SAIRA","stellar":"HORIZON STELLAR","titillium":"TITILLIUM WEB","aerospace":"HORIZON AEROSPACE","roboto":"ROBOTO","semi":"POLICE DU JEU (DEMI-GRAS)"},
         "it":{"match":"USA IL CARATTERE DI HORIZON UI","font":"CARATTERE","matchDesc":"Usa il carattere attuale di Horizon UI quando quel menu è installato.","fontDesc":"Carattere del Ship Builder. Vale se la corrispondenza è spenta o Horizon UI non c'è.","matchMore":"Acceso usa il carattere di Horizon UI, se è installato. Spento usa la riga Carattere. Un carattere mancante torna al carattere del gioco.","fontMore":"Carattere del gioco, Exo 2, Saira, Horizon Stellar o Titillium Web. Una famiglia che questa lingua non può disegnare non compare. Il carattere si sceglie all'apertura e quando cambi questa voce.","game":"CARATTERE DEL GIOCO","exo":"EXO 2","saira":"SAIRA","stellar":"HORIZON STELLAR","titillium":"TITILLIUM WEB","aerospace":"HORIZON AEROSPACE","roboto":"ROBOTO","semi":"CARATTERE DEL GIOCO (SEMIBOLD)"},
         "es":{"match":"USAR LA FUENTE DE HORIZON UI","font":"FUENTE","matchDesc":"Usa la fuente actual de Horizon UI cuando ese menú está instalado.","fontDesc":"Fuente propia del Ship Builder. Se usa si la coincidencia está apagada o no hay Horizon UI.","matchMore":"Activado usa la fuente de Horizon UI, si está instalada. Apagado usa la fila Fuente. Una fuente que falta vuelve a la fuente del juego.","fontMore":"Fuente del juego, Exo 2, Saira, Horizon Stellar o Titillium Web. Una familia que este idioma no puede dibujar no aparece. La fuente se elige al abrir y al cambiar este ajuste.","game":"FUENTE DEL JUEGO","exo":"EXO 2","saira":"SAIRA","stellar":"HORIZON STELLAR","titillium":"TITILLIUM WEB","aerospace":"HORIZON AEROSPACE","roboto":"ROBOTO","semi":"FUENTE DEL JUEGO (SEMINEGRITA)"},
         "es-mx":{"match":"USAR LA FUENTE DE HORIZON UI","font":"FUENTE","matchDesc":"Usa la fuente actual de Horizon UI cuando ese menú está instalado.","fontDesc":"Fuente propia del Ship Builder. Se usa si la coincidencia está apagada o no hay Horizon UI.","matchMore":"Activado usa la fuente de Horizon UI, si está instalada. Apagado usa la fila Fuente. Una fuente que falta vuelve a la fuente del juego.","fontMore":"Fuente del juego, Exo 2, Saira, Horizon Stellar o Titillium Web. Una familia que este idioma no puede dibujar no aparece. La fuente se elige al abrir y al cambiar este ajuste.","game":"FUENTE DEL JUEGO","exo":"EXO 2","saira":"SAIRA","stellar":"HORIZON STELLAR","titillium":"TITILLIUM WEB","aerospace":"HORIZON AEROSPACE","roboto":"ROBOTO","semi":"FUENTE DEL JUEGO (SEMINEGRITA)"},
         "ja":{"match":"HORIZON UIのフォントに合わせる","font":"フォント","matchDesc":"Horizon UIが入っているとき、そのフォントを使います。","fontDesc":"シップビルダー独自のフォントです。合わせるがオフ、またはHorizon UIがないときに使います。","matchMore":"オンにすると、入っているHorizon UIのフォントを使います。オフにすると下のフォントを使います。フォントが無いときはゲームのフォントに戻します。","fontMore":"ゲームのフォント、Exo 2、Saira、Horizon Stellar、Titillium Web。この言語で描けない書体は出しません。フォントは起動時と、この設定を変えたときに選びます。","game":"ゲームのフォント","exo":"EXO 2","saira":"SAIRA","stellar":"HORIZON STELLAR","titillium":"TITILLIUM WEB","aerospace":"HORIZON AEROSPACE","roboto":"ROBOTO","semi":"ゲームのフォント（セミボールド）"},
         "pl":{"match":"DOPASUJ CZCIONKE HORIZON UI","font":"CZCIONKA","matchDesc":"Uzywa biezacej czcionki Horizon UI, gdy to menu jest zainstalowane.","fontDesc":"Wlasna czcionka Ship Buildera. Dziala, gdy dopasowanie jest wylaczone albo nie ma Horizon UI.","matchMore":"Wlaczone bierze czcionke Horizon UI, jesli jest zainstalowana. Wylaczone bierze wiersz Czcionka. Brak czcionki wraca do czcionki gry.","fontMore":"Czcionka gry, Exo 2, Saira, Horizon Stellar albo Titillium Web. Rodzina, ktorej ten jezyk nie narysuje, jest ukryta. Czcionka jest wybierana przy otwarciu i przy zmianie tego ustawienia.","game":"CZCIONKA GRY","exo":"EXO 2","saira":"SAIRA","stellar":"HORIZON STELLAR","titillium":"TITILLIUM WEB","aerospace":"HORIZON AEROSPACE","roboto":"ROBOTO","semi":"CZCIONKA GRY (POLGRUBA)"},
         "pt-br":{"match":"USAR A FONTE DO HORIZON UI","font":"FONTE","matchDesc":"Usa a fonte atual do Horizon UI quando esse menu esta instalado.","fontDesc":"Fonte propria do Ship Builder. Vale quando a combinacao esta desligada ou o Horizon UI nao esta instalado.","matchMore":"Ligado usa a fonte do Horizon UI, se ela estiver instalada. Desligado usa a linha Fonte. Uma fonte ausente volta para a fonte do jogo.","fontMore":"Fonte do jogo, Exo 2, Saira, Horizon Stellar ou Titillium Web. Uma familia que este idioma nao desenha fica de fora. A fonte e escolhida ao abrir e quando esta opcao muda.","game":"FONTE DO JOGO","exo":"EXO 2","saira":"SAIRA","stellar":"HORIZON STELLAR","titillium":"TITILLIUM WEB","aerospace":"HORIZON AEROSPACE","roboto":"ROBOTO","semi":"FONTE DO JOGO (SEMIBOLD)"},
         "zh-cn":{"match":"匹配 HORIZON UI 字体","font":"字体","matchDesc":"安装了 Horizon UI 时，使用它当前的字体。","fontDesc":"飞船建造器自己的字体。关闭匹配或未安装 Horizon UI 时使用。","matchMore":"开启时使用已安装的 Horizon UI 字体。关闭时使用下面的字体。字体缺失时改用游戏字体。","fontMore":"游戏字体、Exo 2、Saira、Horizon Stellar 或 Titillium Web。当前语言无法显示的字体不会列出。字体会在打开界面和更改此设置时选定。","game":"游戏字体","exo":"EXO 2","saira":"SAIRA","stellar":"HORIZON STELLAR","titillium":"TITILLIUM WEB","aerospace":"HORIZON AEROSPACE","roboto":"ROBOTO","semi":"游戏字体（半粗）"}
      };

      private function fontLabel(param1:String):String
      {
         if(param1 == "Game") { return this.trFont("game"); }
         if(param1 == "Saira") { return this.trFont("saira"); }
         if(param1 == "HorizonStellar") { return this.trFont("stellar"); }
         if(param1 == "Titillium") { return this.trFont("titillium"); }
         if(param1 == "HorizonAerospace") { return this.trFont("aerospace"); }
         if(param1 == "Roboto") { return this.trFont("roboto"); }
         if(param1 == "Semi") { return this.trFont("semi"); }
         return this.trFont("exo");
      }

      private function trFont(param1:String):String
      {
         var table:Object = FONT_WORDS[this.playerLang()];
         if(table == null) { table = FONT_WORDS["en"]; }
         var text:String = table[param1] != null ? String(table[param1]) : "";
         if(text.length == 0 && FONT_WORDS["en"][param1] != null) { text = String(FONT_WORDS["en"][param1]); }
         return text;
      }

      // Sidebar labels, subtitles and the two Panels headings, in the ten game languages.
      // The page id stays the English key. American English is the source.
      private static const PAGE_WORDS:Object = {
         "en":{"cards":"FONT AND TYPOGRAPHY","cardsSub":"Card opacity \u00B7 Match Horizon UI font \u00B7 Font","cardsbars":"CARDS AND BARS","cardsbarsSub":"Power \u00B7 Module \u00B7 Credits \u00B7 Stats \u00B7 Hints","partswindow":"PARTS WINDOW","partswindowSub":"Layout \u00B7 Width \u00B7 Height \u00B7 Categories \u00B7 Search \u00B7 Pills","cardsbarsHead":"CARDS AND BARS","partswindowHead":"PARTS WINDOW"},
         "de":{"cards":"SCHRIFT UND TYPOGRAFIE","cardsSub":"Kartendeckkraft \u00B7 Horizon-UI-Schrift \u00B7 Schrift","cardsbars":"KARTEN UND LEISTEN","cardsbarsSub":"Energie \u00B7 Modul \u00B7 Credits \u00B7 Werte \u00B7 Hinweise","partswindow":"TEILEFENSTER","partswindowSub":"Layout \u00B7 Breite \u00B7 H\u00F6he \u00B7 Kategorien \u00B7 Suche \u00B7 Pillen","cardsbarsHead":"KARTEN UND LEISTEN","partswindowHead":"TEILEFENSTER"},
         "fr":{"cards":"POLICE ET TYPOGRAPHIE","cardsSub":"Opacit\u00E9 des cartes \u00B7 Police Horizon UI \u00B7 Police","cardsbars":"CARTES ET BARRES","cardsbarsSub":"\u00C9nergie \u00B7 Module \u00B7 Cr\u00E9dits \u00B7 Stats \u00B7 Indices","partswindow":"FEN\u00CATRE DES PI\u00C8CES","partswindowSub":"Disposition \u00B7 Largeur \u00B7 Hauteur \u00B7 Cat\u00E9gories \u00B7 Recherche \u00B7 Pastilles","cardsbarsHead":"CARTES ET BARRES","partswindowHead":"FEN\u00CATRE DES PI\u00C8CES"},
         "it":{"cards":"CARATTERE E TIPOGRAFIA","cardsSub":"Opacit\u00E0 schede \u00B7 Carattere Horizon UI \u00B7 Carattere","cardsbars":"SCHEDE E BARRE","cardsbarsSub":"Energia \u00B7 Modulo \u00B7 Crediti \u00B7 Statistiche \u00B7 Suggerimenti","partswindow":"FINESTRA PARTI","partswindowSub":"Layout \u00B7 Larghezza \u00B7 Altezza \u00B7 Categorie \u00B7 Cerca \u00B7 Pillole","cardsbarsHead":"SCHEDE E BARRE","partswindowHead":"FINESTRA PARTI"},
         "es":{"cards":"FUENTE Y TIPOGRAF\u00CDA","cardsSub":"Opacidad de tarjetas \u00B7 Fuente de Horizon UI \u00B7 Fuente","cardsbars":"TARJETAS Y BARRAS","cardsbarsSub":"Energ\u00EDa \u00B7 M\u00F3dulo \u00B7 Cr\u00E9ditos \u00B7 Estad\u00EDsticas \u00B7 Pistas","partswindow":"VENTANA DE PIEZAS","partswindowSub":"Dise\u00F1o \u00B7 Ancho \u00B7 Alto \u00B7 Categor\u00EDas \u00B7 Buscar \u00B7 P\u00EDldoras","cardsbarsHead":"TARJETAS Y BARRAS","partswindowHead":"VENTANA DE PIEZAS"},
         "es-mx":{"cards":"FUENTE Y TIPOGRAF\u00CDA","cardsSub":"Opacidad de tarjetas \u00B7 Fuente de Horizon UI \u00B7 Fuente","cardsbars":"TARJETAS Y BARRAS","cardsbarsSub":"Energ\u00EDa \u00B7 M\u00F3dulo \u00B7 Cr\u00E9ditos \u00B7 Estad\u00EDsticas \u00B7 Pistas","partswindow":"VENTANA DE PIEZAS","partswindowSub":"Dise\u00F1o \u00B7 Ancho \u00B7 Alto \u00B7 Categor\u00EDas \u00B7 Buscar \u00B7 P\u00EDldoras","cardsbarsHead":"TARJETAS Y BARRAS","partswindowHead":"VENTANA DE PIEZAS"},
         "ja":{"cards":"\u30D5\u30A9\u30F3\u30C8\u3068\u6587\u5B57","cardsSub":"\u30AB\u30FC\u30C9\u306E\u4E0D\u900F\u660E\u5EA6 \u00B7 Horizon UI\u306E\u30D5\u30A9\u30F3\u30C8 \u00B7 \u30D5\u30A9\u30F3\u30C8","cardsbars":"\u30AB\u30FC\u30C9\u3068\u30D0\u30FC","cardsbarsSub":"\u30D1\u30EF\u30FC \u00B7 \u30E2\u30B8\u30E5\u30FC\u30EB \u00B7 \u30AF\u30EC\u30B8\u30C3\u30C8 \u00B7 \u30B9\u30C6\u30FC\u30BF\u30B9 \u00B7 \u30D2\u30F3\u30C8","partswindow":"\u30D1\u30FC\u30C4\u30A6\u30A3\u30F3\u30C9\u30A6","partswindowSub":"\u30EC\u30A4\u30A2\u30A6\u30C8 \u00B7 \u5E45 \u00B7 \u9AD8\u3055 \u00B7 \u30AB\u30C6\u30B4\u30EA \u00B7 \u691C\u7D22 \u00B7 \u30D4\u30EB","cardsbarsHead":"\u30AB\u30FC\u30C9\u3068\u30D0\u30FC","partswindowHead":"\u30D1\u30FC\u30C4\u30A6\u30A3\u30F3\u30C9\u30A6"},
         "pl":{"cards":"CZCIONKA I TYPOGRAFIA","cardsSub":"Krycie kart \u00B7 Czcionka Horizon UI \u00B7 Czcionka","cardsbars":"KARTY I PASKI","cardsbarsSub":"Moc \u00B7 Modu\u0142 \u00B7 Kredyty \u00B7 Statystyki \u00B7 Wskaz\u00f3wki","partswindow":"OKNO CZ\u0118\u015aCI","partswindowSub":"Uk\u0142ad \u00B7 Szeroko\u015b\u0107 \u00B7 Wysoko\u015b\u0107 \u00B7 Kategorie \u00B7 Szukaj \u00B7 Pigu\u0142ki","cardsbarsHead":"KARTY I PASKI","partswindowHead":"OKNO CZ\u0118\u015aCI"},
         "pt-br":{"cards":"FONTE E TIPOGRAFIA","cardsSub":"Opacidade dos cart\u00f5es \u00B7 Fonte do Horizon UI \u00B7 Fonte","cardsbars":"CART\u00d5ES E BARRAS","cardsbarsSub":"Energia \u00B7 M\u00f3dulo \u00B7 Cr\u00e9ditos \u00B7 Status \u00B7 Dicas","partswindow":"JANELA DE PE\u00c7AS","partswindowSub":"Layout \u00B7 Largura \u00B7 Altura \u00B7 Categorias \u00B7 Busca \u00B7 P\u00edlulas","cardsbarsHead":"CART\u00d5ES E BARRAS","partswindowHead":"JANELA DE PE\u00c7AS"},
         "zh-cn":{"cards":"\u5B57\u4F53\u4E0E\u6392\u7248","cardsSub":"\u5361\u7247\u4E0D\u900F\u660E\u5EA6 \u00B7 \u5339\u914D Horizon UI \u5B57\u4F53 \u00B7 \u5B57\u4F53","cardsbars":"\u5361\u7247\u4E0E\u680F","cardsbarsSub":"\u52A8\u529B \u00B7 \u6A21\u5757 \u00B7 \u70B9\u6570 \u00B7 \u72B6\u6001 \u00B7 \u63D0\u793A","partswindow":"\u90E8\u4EF6\u7A97\u53E3","partswindowSub":"\u5E03\u5C40 \u00B7 \u5BBD\u5EA6 \u00B7 \u9AD8\u5EA6 \u00B7 \u7C7B\u522B \u00B7 \u641C\u7D22 \u00B7 \u4E38\u6807","cardsbarsHead":"\u5361\u7247\u4E0E\u680F","partswindowHead":"\u90E8\u4EF6\u7A97\u53E3"}
      };

      private function pageWord(param1:Object, param2:String):String
      {
         var table:Object = PAGE_WORDS[this.playerLang()];
         if(table == null) { table = PAGE_WORDS["en"]; }
         var key:String = String(param1.id) + (param2 == "s" ? "Sub" : "");
         if(table[key] != null) { return String(table[key]); }
         if(PAGE_WORDS["en"][key] != null) { return String(PAGE_WORDS["en"][key]); }
         return param2 == "s" ? String(param1.s) : String(param1.l);
      }

      private function sectionWord(param1:String):String
      {
         var table:Object = PAGE_WORDS[this.playerLang()];
         if(table == null) { table = PAGE_WORDS["en"]; }
         if(param1 == "CARDS AND BARS" && table["cardsbarsHead"] != null) { return String(table["cardsbarsHead"]); }
         if(param1 == "PARTS WINDOW" && table["partswindowHead"] != null) { return String(table["partswindowHead"]); }
         return param1;
      }


      private static var PAGES:Array;
      private static var ROWS:Array;

      private var hsb:HorizonShipBuilder;
      private var before:Object;
      private var saveNote:String = "";
      private var editing:String = "";
      private var editText:String = "";
      private var hoverRow:String = "";
      private var scroll:Number = 0;
      private var fullH:Number = 0;
      private var trackX:Number = 0;
      // Where each value box was drawn on the last paint, so its menu opens under it.
      private var dropBox:Object = {};
      private var trackW:Number = 0;
      private var dragging:Boolean = false;
      private var tab:int = 0;
      private var page:int = 0;
      private var selKind:String = "row";
      private var selAt:int = 0;
      private var findOn:Boolean = false;
      private var findText:String = "";
      private var findHi:int = 0;
      private var findHits:Array;
      private var resetPending:Boolean = false;
      private var winW:Number = 1260;
      private var winH:Number = 726;

      public function HsbSettings(param1:HsbKit, param2:HorizonShipBuilder)
      {
         super(param1,"HsbSettings");
         this.hsb = param2;
         this.findHits = [];
         HsbSettings.catalog();
         this.before = this.snapshot();
         this.paint();
      }

      // Built once for the session. Search and the sidebar read this; paint does not rebuild it.
      private static function catalog():void
      {
         if(PAGES != null) { return; }
         PAGES = [
            {tab:0,g:"BUILDER",id:"cardsbars",l:"CARDS AND BARS",s:"Power \u00B7 Module \u00B7 Credits \u00B7 Stats \u00B7 Hints",pv:"power"},
            {tab:0,g:"BUILDER",id:"partswindow",l:"PARTS WINDOW",s:"Layout \u00B7 Width \u00B7 Height \u00B7 Categories \u00B7 Search \u00B7 Pills",pv:"power"},
            {tab:0,g:"LAYOUT",id:"place",l:"PLACE",s:"Screen margin \u00B7 UI scale \u00B7 Remember my layout",pv:"place"},
            {tab:1,g:"LOOK",id:"accent",l:"ACCENT",s:"Accent \u00B7 Follow Horizon HUD accent \u00B7 Custom hex",pv:"accent"},
            {tab:1,g:"LOOK",id:"cards",l:"FONT AND TYPOGRAPHY",s:"Card opacity \u00B7 Match Horizon UI font \u00B7 Font",pv:"accent"},
            {tab:2,g:"BROWSER",id:"list",l:"LIST",s:"Density \u00B7 Group by \u00B7 Part menu",pv:"list"},
            {tab:2,g:"BROWSER",id:"columns",l:"COLUMNS",s:"Per-tab sets are edited in the builder.",pv:"list"},
            {tab:3,g:"GENERAL",id:"keys",l:"KEYS",s:"Hide all \u00B7 Find \u00B7 Assign",pv:"keys"},
            {tab:3,g:"GENERAL",id:"notices",l:"NOTICES",s:"Warn if another ship builder mod is found",pv:"keys"},
            {tab:3,g:"GENERAL",id:"about",l:"ABOUT",s:"Horizon Ship Builder \u00B7 0.2.0.0 \u00B7 Makers: part cards, then part names \u00B7 Sizes: part names \u00B7 Core: not found",pv:"about"},
            {tab:4,g:"DEBUG",id:"debug",l:"DEBUG",s:"Probe overlay",pv:"keys"}
         ];
         ROWS = [
            // A row with h starts a section of its page: a caption, a rule and its own box
            // (paintBody), as a row with h does in the HUD's Settings (hz51_draw.as).
            {p:"cardsbars",h:"CARDS AND BARS",k:"Power",n:"POWER",d:"The power pips card starts open.",more:"The power pips card starts open when you enter the ship builder.",kind:"panel"},
            {p:"cardsbars",k:"PowerCompact",n:"POWER LAYOUT",trKey:"powerCompact",d:"Global follows the Compact toggle at the top. Normal or Compact overrides it.",more:"Global follows the COMPACT toggle at the top of Settings. Normal always uses the full card. Compact always uses the compact card.",kind:"drop"},
            {p:"cardsbars",k:"Module",n:"SELECTED MODULE",d:"The card for the part under the cursor starts open.",more:"The card for the part under the cursor starts open.",kind:"panel"},
            {p:"cardsbars",k:"ModuleCompact",n:"SELECTED MODULE LAYOUT",trKey:"moduleCompact",d:"Global follows the Compact toggle at the top. Normal or Compact overrides it.",more:"Global follows the COMPACT toggle at the top of Settings. Normal always uses the full card. Compact always uses the compact card.",kind:"drop"},
            {p:"cardsbars",k:"Credits",n:"CREDITS",d:"The credits card starts open.",more:"The credits card starts open.",kind:"panel"},
            {p:"cardsbars",k:"CreditsCompact",n:"CREDITS LAYOUT",trKey:"creditsCompact",d:"Global follows the Compact toggle at the top. Normal or Compact overrides it.",more:"Global follows the COMPACT toggle at the top of Settings. Normal always uses the full card. Compact always uses the compact card.",kind:"drop"},
            {p:"cardsbars",k:"Stats",n:"STATS",d:"The stats bar starts open.",more:"The stats bar starts open.",kind:"panel"},
            {p:"cardsbars",k:"StatsCompact",n:"BOTTOM BAR LAYOUT",trKey:"statsCompact",d:"Global follows the Compact toggle at the top. Normal or Compact overrides it.",more:"Global follows the COMPACT toggle at the top of Settings. Normal always uses the full card. Compact always uses the compact card.",kind:"drop"},
            {p:"cardsbars",k:"Hints",n:"HINTS",d:"The hints card starts open.",more:"The hints card starts open.",kind:"panel"},
            {p:"partswindow",h:"PARTS WINDOW",k:"BrowserCompact",n:"PARTS WINDOW LAYOUT",trKey:"browserCompact",d:"Global follows the Compact toggle at the top. Normal or Compact overrides it.",more:"Global follows the COMPACT toggle at the top of Settings. Normal always uses the full card. Compact always uses the compact card.",kind:"drop"},
            {p:"partswindow",k:"browserw",n:"PARTS WINDOW WIDTH",d:"How wide the parts window is. Default is the built-in width.",more:"How wide the parts window is. Each step adds about one column. Default is the built-in width. It stays on the screen.",kind:"step"},
            {p:"partswindow",k:"browserh",n:"PARTS WINDOW HEIGHT",d:"How tall the parts window is. Fill ends it just above the prompt bar.",more:"How tall the parts window is. Default is the built-in height. Each step shows about two more rows. Fill takes all the room down to the prompt bar, and more when the Stats bar is folded. It never covers the prompt bar.",kind:"step"},
            {p:"partswindow",k:"BrowserCategories",n:"CATEGORIES",d:"The Categories part of the parts window is open.",more:"The Categories part of the parts window's header is open. Off folds it to a chip in the header. The same as its own fold arrow.",kind:"sub"},
            {p:"partswindow",k:"BrowserSearch",n:"SEARCH",d:"The Search part of the parts window is open.",more:"The Search part of the parts window's header is open. Off folds it to a chip in the header. Find opens it again.",kind:"sub"},
            {p:"partswindow",k:"BrowserPills",n:"PILLS",d:"The Pills part of the parts window is open.",more:"The Pills part of the parts window's header is open. Off folds it to a chip in the header. Your pills stay as they are.",kind:"sub"},
            {p:"place",k:"margin",n:"SCREEN MARGIN",d:"Space between the panels and the screen edge.",more:"Space between the panels and the screen edge.",kind:"step"},
            {p:"place",k:"scale",n:"UI SCALE",d:"Size of every builder panel. Default 1.0.",more:"Size of every builder panel. Default 1.0.",kind:"step"},
            {p:"place",k:"remember",n:"REMEMBER MY LAYOUT",d:"Keeps panel positions for the next visit.",more:"Keeps panel positions for the next visit.",kind:"toggle"},
            {p:"accent",k:"accent",n:"ACCENT",d:"Buttons, the open tab, and highlights.",more:"Buttons, the open tab, and highlights. GOLD is the default. CUSTOM shows a hex box.",kind:"drop"},
            {p:"accent",k:"follow",n:"FOLLOW HORIZON HUD ACCENT",d:"Uses the main mod's accent when that menu is loaded.",more:"Uses the main mod's accent when that menu is loaded.",kind:"toggle"},
            {p:"accent",k:"hex",n:"CUSTOM HEX",d:"Six digits. Enter applies it.",more:"Six digits. Enter applies it. Shown when Accent is CUSTOM.",kind:"hex"},
            {p:"cards",k:"opacity",n:"CARD OPACITY",d:"How solid the builder cards are. Default 1.",more:"How solid the builder cards are. Default 1.",kind:"slider"},
            {p:"cards",k:"matchfont",n:"MATCH HORIZON UI FONT",fontKey:"match",d:"Uses Horizon UI's current font when that menu is installed.",more:"On uses the font Horizon UI is using, when that font is installed. Off uses the Font row below. A font that is missing falls back to the game font.",kind:"toggle"},
            {p:"cards",k:"font",n:"FONT",fontKey:"font",d:"Ship Builder's own font. Used when Match is off, or when Horizon UI is not installed.",more:"Game font, Exo 2, Saira, Horizon Stellar, or Titillium Web. A family this language cannot draw is left out. The face is chosen when the builder opens and when this setting changes.",kind:"drop"},
            {p:"list",k:"density",n:"DENSITY",d:"Compact or Detailed rows in the parts list.",more:"Compact or Detailed rows in the parts list.",kind:"drop"},
            {p:"list",k:"bymaker",n:"GROUP BY",d:"Type, then maker. Also Maker, Type, Tag, or Off.",more:"Each choice groups by the column it names. Tag puts parts with no tag last.",kind:"drop"},
            {p:"list",k:"partmenu",n:"PART MENU",d:"A click on a part opens a menu: Place part, Assign, Reset part.",more:"A click or Accept on a part of the list opens a menu: Place part, Assign, Reset part. Off places the part at once, as the game does.",kind:"toggle"},
            {p:"columns",k:"columns",n:"PER-TAB SETS ARE EDITED IN THE BUILDER.",d:"The open category's columns are listed in the builder.",more:"Column sets are edited in the builder, one category at a time.",kind:"text"},
            {p:"keys",k:"keyhide",n:"HIDE ALL",d:"Folds every panel to its tab.",more:"Folds every panel to its tab.",kind:"key"},
            {p:"keys",k:"keyfind",n:"FIND",d:"Opens Find in the parts browser.",more:"Opens Find in the parts browser.",kind:"key"},
            {p:"keys",k:"keyassign",n:"ASSIGN",d:"Opens Assign for the part on the Selected Module card.",more:"Opens Assign for the part on the Selected Module card.",kind:"key"},
            {p:"notices",k:"notice",n:"WARN IF ANOTHER SHIP BUILDER MOD IS FOUND",d:"A notice when another builder mod is also loaded.",more:"A notice when another builder mod is also loaded.",kind:"toggle"},
            {p:"about",k:"about",n:"HORIZON SHIP BUILDER",d:"Version 0.2.0.0",more:"Horizon Ship Builder.",kind:"about"},
            {p:"about",k:"sources",n:"MAKERS: PART CARDS, THEN PART NAMES",d:"Sizes: part names. Core: not found",more:"Makers come from part cards, then part names. Sizes come from part names.",kind:"about"},
            {p:"debug",k:"probeui",n:"PROBE OVERLAY",d:"The probe's panel at the top left. Off by default.",more:"Shows the probe's panel at the top left while probe logging (Probe=1) is on. Off by default; OK saves it.",kind:"toggle"},
            {p:"about",k:"reset",n:"RESET ALL SETTINGS",d:"Accent, layout, panels, keys and column sets go back to the defaults.",more:"Your pills are kept. OK writes the defaults.",kind:"reset"}
         ];
      }

      private function snapshot():Object
      {
         var h:HorizonShipBuilder = this.hsb;
         var open:Object = {};
         var start:Object = {};
         var i:int = 0;
         while(i < PANEL_ROWS.length)
         {
            var id:String = String(PANEL_ROWS[i][0]);
            open[id] = h.collapsed[id] != true;
            start[id] = h.startOpen[id] != false;
            i++;
         }
         // The parts window's header sub-panels: Reset opens them, Cancel puts them back.
         i = 0;
         while(i < HorizonShipBuilder.SUBPANELS.length)
         {
            open[String(HorizonShipBuilder.SUBPANELS[i])] = h.collapsed[String(HorizonShipBuilder.SUBPANELS[i])] != true;
            i++;
         }
         return {"accent":h.accent,"hex":h.accentHex,"follow":h.follow,"opacity":h.opacity,"compact":h.compact == true,"cardCompact":this.copyFields(h.cardCompact),"margin":h.margin,"browserw":h.browserWidth,"browserh":h.browserHeight,"scale":h.uiScale,"density":h.density,"bymaker":h.groupMode,"remember":h.rememberLayout,"partmenu":h.partMenu,"notice":h.showConflict,"probeui":h.probeOverlay,"matchfont":h.matchHorizon,"font":h.shipFont,"keyhide":h.keyHide,"keyfind":h.keyFind,"keyassign":h.keyAssign,"open":open,"start":start,"cols":this.copyFields(h.columnSets),"lay":this.copyFields(h.lay),"barDx":h.barDx,"barDy":h.barDy};
      }

      private function copyFields(param1:Object):Object
      {
         var out:Object = {};
         if(param1 == null) { return out; }
         var key:String;
         for(key in param1) { out[key] = param1[key]; }
         return out;
      }

      private function restoreFields(param1:Object, param2:Object):void
      {
         if(param1 == null) { return; }
         var drop:Array = [];
         var key:String;
         for(key in param1) { drop.push(key); }
         var i:int = 0;
         while(i < drop.length) { delete param1[String(drop[i])]; i++; }
         if(param2 == null) { return; }
         for(key in param2) { param1[key] = param2[key]; }
      }

      internal function setSaveNote(param1:String):void
      {
         this.saveNote = param1 != null ? param1 : "";
         if(this.parent != null) { this.paint(); }
      }

      // Purpose: one Settings length. Inputs: a HUD Settings length.
      // Outputs: the same number. The HUD window (horizon_block.as HZ51_*) does
      //    not grow in the large movie, so this window does not either (it grew
      //    by 1.15 through HsbKit.u). Text keeps its 13 px floor (HsbKit.flat).
      // Author: Moragar. Last modified: 2026-12-07.
      private function px(param1:Number):Number
      {
         return param1;
      }

      // Purpose: the window size, as the HUD's hz51Fit sizes its Settings window.
      // Inputs: the view. Outputs: winW 1000..1260 and winH 560..726, 80 px
      //    inside the view (40 per side), and never wider than the view allows.
      // Author: Moragar. Last modified: 2026-12-07.
      private function fitWindow():void
      {
         var view:Object = this.hsb.viewRect();
         var sx:Number = this.scaleX != 0 ? Math.abs(this.scaleX) : 1;
         var sy:Number = this.scaleY != 0 ? Math.abs(this.scaleY) : 1;
         var maxW:Number = Number(view.width) / sx - 32;
         var maxH:Number = Number(view.height) / sy - 32;
         if(!(maxW > 400)) { maxW = 1260; }
         if(!(maxH > 300)) { maxH = 726; }
         this.winW = Math.round(Math.min(maxW,Math.max(1000,Math.min(1260,maxW - 48))));
         this.winH = Math.round(Math.min(maxH,Math.max(560,Math.min(726,maxH - 48))));
      }

      // Settings text is drawn at the HUD Settings scale: 13 px body and labels in both
      // movies (HsbKit.flat). Titles keep their own size.
      internal function paint():void
      {
         this.kit.flat = true;
         try { this.paintAll(); }
         finally { this.kit.flat = false; }
      }

      private function paintAll():void
      {
         this.wipe();
         HsbSettings.catalog();
         this.fitWindow();
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var w:Number = this.winW;
         var h:Number = this.winH;
         k.fill(g,0,0,w,h,10,HsbKit.FILL,0.96);
         k.outline(g,0,0,w,h,10,k.accent,0.45,1);
         this.paintHead(w);
         this.paintTabs(16,this.px(52) + 10,w);
         k.hline(g,0,this.px(52) + this.px(38) - 1,w,HsbKit.TEXT,0.1);
         this.paintSide();
         this.paintBody();
         this.paintPreview();
         this.paintFoot(w,h);
         if(this.findOn) { this.paintFind(); }
         if(this.saveNote.length > 0) { k.label(this,16,h - this.px(46) - 18,this.saveNote,13,HsbKit.RED,false,0,w - 32); }
         this.boxW = w;
         this.boxH = h;
         this.syncFocus();
         this.drawFocus();
      }

      private function paintHead(param1:Number):void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var y:Number = 14;
         k.hline(g,0,this.px(52) - 1,param1,HsbKit.TEXT,0.1);
         var title:TextField = k.text(16,HsbKit.TEXT,true,2.4);
         k.put(title,"HORIZON UI");
         k.fit(title);
         this.add(title,16,y);
         var sub:TextField = k.text(11,HsbKit.LABEL,true,2);
         k.put(sub,"SETTINGS");
         k.fit(sub);
         this.add(sub,title.x + title.width + 10,y + (title.height - sub.height) / 2);
         var ver:TextField = k.text(11,HsbKit.LABEL,false,0.4);
         k.put(ver,"v" + HorizonShipBuilder.VERSION);
         k.fit(ver);
         var pillX:Number = sub.x + sub.width + 12;
         var pillW:Number = ver.width + 28;
         var pillY:Number = 12;
         k.fill(g,pillX,pillY,pillW,24,12,HsbKit.TEXT,0.06);
         k.outline(g,pillX,pillY,pillW,24,12,HsbKit.TEXT,0.16,1);
         k.fill(g,pillX + 8,pillY + 9,6,6,3,k.accent,1);
         this.add(ver,pillX + 18,pillY + (24 - ver.height) / 2);
         var arr:TextField = k.text(11,HsbKit.INK_ON_ACCENT,true,1.2);
         k.put(arr,"ARRANGE PANELS");
         k.fit(arr);
         var aw:Number = arr.width + 28;
         var ax:Number = param1 - 16 - aw;
         k.fill(g,ax,11,aw,30,6,k.accent,1);
         this.add(arr,ax + 14,18);
         this.hit(ax,11,aw,30,"arrange");
         // The COMPACT switch is not a leftover of the HUD's header, where it sets
         // compact HUD cards: here it is the parts list's row density (ON is the
         // 37 px compact rows, OFF the 50 px detailed ones), the same value as
         // PARTS > LIST > DENSITY and the two density buttons on the list's table
         // bar, saved as Layout/Density. It changes nothing on screen while the
         // parts window shows the category grid or Flight Check, whose rows have
         // one height, and the Settings window covers most of the list.
         var cmpLab:TextField = k.text(11,HsbKit.LABEL,true,0.8);
         k.put(cmpLab,this.tr("compact"));
         k.fit(cmpLab);
         var cw:Number = Math.max(156,Math.ceil(12 + cmpLab.width + 14 + 82 + 8));
         var cx:Number = ax - 8 - cw;
         k.fill(g,cx,11,cw,30,15,HsbKit.TEXT,0.04);
         k.outline(g,cx,11,cw,30,15,HsbKit.TEXT,0.16,1);
         this.add(cmpLab,cx + 12,11 + (30 - cmpLab.height) / 2);
         this.switchAt(cx + cw - 8,26,this.hsb.compact == true,true);
         this.hit(cx,11,cw,30,"compact");
         var bulkLab:TextField = k.text(11,k.accent,true,0.8);
         k.put(bulkLab,this.tr("bulkAssign"));
         k.fit(bulkLab);
         var fx:Number = pillX + pillW + 14;
         var maxBulkW:Number = Math.max(108,cx - 8 - fx - 90);
         var bw:Number = Math.ceil(12 + 12 + 6 + bulkLab.width + 12);
         if(bw > maxBulkW)
         {
            k.fit(bulkLab,Math.max(60,maxBulkW - 42));
            bw = Math.ceil(12 + 12 + 6 + bulkLab.width + 12);
         }
         var bx:Number = cx - 8 - bw;
         k.fill(g,bx,11,bw,30,15,k.accent,0.08);
         k.outline(g,bx,11,bw,30,15,k.accent,0.55,1);
         k.fill(g,bx + 12,20,5,5,1,k.accent,1);
         k.fill(g,bx + 19,20,5,5,1,k.accent,1);
         k.fill(g,bx + 12,27,5,5,1,k.accent,1);
         k.fill(g,bx + 19,27,5,5,1,k.accent,1);
         this.add(bulkLab,bx + 30,11 + (30 - bulkLab.height) / 2);
         this.hit(bx,11,bw,30,"assignparts");
         var fw:Number = Math.min(220,Math.max(80,bx - 10 - fx));
         if(fx + fw > bx - 8) { fw = Math.max(64,bx - 8 - fx); }
         k.fill(g,fx,11,fw,30,6,HsbKit.FIELD,1);
         k.outline(g,fx,11,fw,30,6,this.findOn ? k.accent : HsbKit.TEXT,this.findOn ? 0.7 : 0.28,1);
         var shown:String = this.findOn && this.findText.length > 0 ? this.findText : "Search settings...";
         k.label(this,fx + 12,18,shown,12,this.findText.length > 0 ? HsbKit.TEXT : HsbKit.LABEL,false,0.2,fw - 20);
         this.hit(fx,11,fw,30,"findbox");
      }

      // The tab row. LB / RB and a click switch tabs. The open tab is gold with a bar under it.
      private function paintTabs(param1:Number, param2:Number, param3:Number):void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var tx:Number = param1;
         var i:int = 0;
         while(i < TABS.length)
         {
            var sel:Boolean = i == this.tab;
            var t:TextField = k.text(12,sel ? k.accent : HsbKit.MUTED,true,1.6);
            k.put(t,String(TABS[i]));
            k.fit(t);
            this.add(t,tx,param2);
            var tw:Number = Math.round(t.textWidth);
            if(sel) { k.fill(g,tx,t.y + t.height + 2,tw,2.5,1,k.accent,1); }
            this.hit(tx - 6,param2 - 4,tw + 16,this.px(30),"settab",i);
            tx += tw + 28;
            i++;
         }
      }

      private function paintSide():void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var top:Number = this.px(52) + this.px(38);
         var bot:Number = this.winH - this.px(46);
         k.vline(g,this.px(248),top,bot - top,HsbKit.TEXT,0.08);
         var y:Number = top + 10;
         var last:String = "";
         var sideN:int = 0;
         var i:int = 0;
         while(i < PAGES.length)
         {
            var p:Object = PAGES[i];
            if(int(p.tab) != this.tab) { i++; continue; }
            if(String(p.g) != last)
            {
               last = String(p.g);
               // A group name is a caption, not a row: muted, so only the open page reads as selected.
               var lab:TextField = k.text(10,HsbKit.MUTED,true,1.4);
               k.put(lab,last);
               k.fit(lab);
               this.add(lab,16,y);
               k.hline(g,16 + lab.width + 10,y + 8,this.px(248) - 36 - lab.width,HsbKit.TEXT,0.1);
               y += 22;
            }
            // One selected style: the open page's name is gold, and while the keyboard is on
            // the sidebar its row also has the soft accent fill. No bar, no outline, and no
            // focus ring (drawFocus), so the row never shows two highlights at once.
            // Rows are the HUD's 44 px with a one-line subtitle.
            var on:Boolean = i == this.page;
            var ih:Number = this.px(SIDE_ROW);
            if(on && this.selKind == "side")
            {
               k.fill(g,4,y,this.px(248) - 8,ih - 4,6,k.accent,0.12);
            }
            k.label(this,16,y + 3,this.pageWord(p,"l"),11,on ? k.accent : HsbKit.LABEL,true,0.8,this.px(248) - 32);
            var sub:TextField = k.text(10,HsbKit.MUTED,false,0.1);
            k.put(sub,this.pageWord(p,"s"));
            k.fit(sub,this.px(248) - 32);
            this.add(sub,16,y + 20);
            this.hit(0,y - 2,this.px(248),ih,"side",sideN);
            y += ih;
            sideN++;
            i++;
         }
      }

      private function paintBody():void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var x0:Number = this.px(248) + 20;
         var right:Number = this.winW - this.px(196) - 14;
         var w:Number = right - x0;
         var top:Number = this.px(52) + this.px(38);
         var p:Object = PAGES[this.page];
         var crumb:String = String(TABS[this.tab]) + "  >  " + String(p.g) + "  >  " + this.pageWord(p,"l");
         k.label(this,x0,top + 8,crumb,10,HsbKit.MUTED,false,1.2,w);
         var title:TextField = k.text(16,HsbKit.TEXT,true,1.8);
         k.put(title,this.pageWord(p,"l"));
         k.fit(title);
         this.add(title,x0,top + 26);
         var listY:Number = this.bodyTop();
         var bottom:Number = this.winH - this.px(46) - 8;
         var well:Number = bottom - listY;
         var content:Number = this.contentH();
         var maxScroll:Number = Math.max(0,content - well);
         if(this.scroll > maxScroll) { this.scroll = maxScroll; }
         if(this.scroll < 0) { this.scroll = 0; }
         this.fullH = content;
         var y:Number = listY - this.scroll;
         var n:int = this.rowCount();
         var ri:int = 0;
         while(ri < n)
         {
            var row:Object = this.rowAt(ri);
            var rh:Number = this.rowH(row);
            var section:String = this.sectionAt(ri);
            if(section.length > 0)
            {
               this.paintSection(section,x0,y,w,listY,bottom,this.sectionRowsH(ri));
               y += this.px(SECTION_H);
            }
            var focus:Boolean = this.selKind == "row" && this.selAt == ri;
            if(y >= listY && y + rh <= bottom)
            {
               // One style for the focused row: the HUD's 10% accent fill (no bar, no ring).
               if(focus) { k.fill(g,x0 + 1,y,w - 2,rh,0,k.accent,0.1); }
               var textW:Number = String(row.kind) == "slider" ? w - 32 : w - 280;
               this.paintRowText(row,x0 + 16,y,textW,focus,rh);
               this.hit(x0,y,w,rh,"row",ri);
               this.paintControl(row,x0,y,right - 16,rh);
               // A hairline between two rows of one box; a section's last row has none.
               if(ri < n - 1 && this.sectionAt(ri + 1).length == 0) { k.hline(g,x0,y + rh - 1,w,HsbKit.TEXT,0.08); }
            }
            y += rh;
            ri++;
         }
         if(String(p.id) == "columns") { y = this.paintColumnLine(x0,y,w,listY,bottom); }
         if(maxScroll > 0 && well > 20)
         {
            var thumb:Number = Math.max(18,well * well / content);
            var ty:Number = listY + (well - thumb) * (this.scroll / maxScroll);
            k.fill(g,right + 6,listY,4,well,2,HsbKit.TEXT,0.14);
            k.fill(g,right + 6,ty,4,thumb,2,k.accent,0.9);
         }
      }

      // Purpose: the name of the section that starts at a row of the open page.
      // Inputs: the row's index on the page. Outputs: the row's h; for the first
      //    row of a page with no h, the page's name (one section per page, as
      //    before); "" for a row inside a section.
      // Author: Moragar. Last modified: 2026-12-13.
      private function sectionAt(param1:int):String
      {
         var row:Object = this.rowAt(param1);
         if(row != null && row.h != null) { return this.sectionWord(String(row.h)); }
         return param1 == 0 ? this.pageWord(PAGES[this.page],"l") : "";
      }

      // Purpose: the height of the rows of the section that starts at a row.
      // Inputs: the index of the section's first row. Outputs: the sum of the
      //    row heights up to the next section, which is the height of its box.
      // Author: Moragar. Last modified: 2026-12-13.
      private function sectionRowsH(param1:int):Number
      {
         var n:int = this.rowCount();
         var h:Number = 0;
         var i:int = param1;
         while(i < n && (i == param1 || this.sectionAt(i).length == 0))
         {
            h += this.rowH(this.rowAt(i));
            i++;
         }
         return h;
      }

      // Purpose: one section of a Settings page, drawn as the HUD's Settings draws
      //    one (hz51DrawList): a small accent caption with a hairline rule to its
      //    right, then one rounded box behind the section's rows.
      // Inputs: the caption, the list's left, the section's top (scrolled), the
      //    list's width, the list's top and bottom, and the height of the rows.
      // Outputs: the caption and rule when they are wholly inside the list, and
      //    the box cut to the list, so a scrolled section never draws over the
      //    page title or the foot. The rows are drawn over the box by paintBody.
      // Dependencies: HsbKit. Runs when the window is painted.
      // Author: Moragar. Last modified: 2026-12-13.
      private function paintSection(param1:String, param2:Number, param3:Number, param4:Number, param5:Number, param6:Number, param7:Number):void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         if(param3 >= param5 && param3 + this.px(SECTION_H) <= param6)
         {
            var head:TextField = k.text(10,k.accent,true,1.4);
            k.put(head,param1);
            k.fit(head);
            this.add(head,param2,param3 + 8);
            k.hline(g,param2 + head.width + 12,param3 + 16,Math.max(16,param4 - head.width - 12),k.accent,0.28);
         }
         var boxY:Number = param3 + this.px(SECTION_H);
         var boxTop:Number = Math.max(boxY,param5);
         var boxBot:Number = Math.min(boxY + param7,param6);
         if(boxBot - boxTop > 2)
         {
            k.fill(g,param2,boxTop,param4,boxBot - boxTop,6,0x060A0E,0.55);
            k.outline(g,param2,boxTop,param4,boxBot - boxTop,6,k.accent,0.18,1);
         }
      }

      private function paintColumnLine(param1:Number, param2:Number, param3:Number, param4:Number, param5:Number):Number
      {
         var b:HsbBrowser = this.hsb.browser;
         if(b == null || b.tabLabel().length == 0) { return param2; }
         var names:Array = [];
         var cols:Array = b.columns();
         var c:int = 0;
         while(c < cols.length) { names.push(b.columnLabel(String(cols[c]))); c++; }
         if(param2 > param4 && param2 < param5)
         {
            this.kit.label(this,param1,param2 + 8,b.tabLabel() + ": " + names.join(", "),13,HsbKit.TEXT,false,0,param3);
         }
         return param2 + this.px(24);
      }

      // Purpose: a row's name and description, as one block centered on the row's
      //    middle, which is where paintControl centers the control (param3 + param6 / 2).
      // Inputs: the row, x, row top, text width, focus, row height. Outputs: the fields.
      // Author: Moragar. Last modified: 2026-12-06.
      private function paintRowText(param1:Object, param2:Number, param3:Number, param4:Number, param5:Boolean, param6:Number = 0):void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var rh:Number = param6 > 0 ? param6 : this.rowH(param1);
         var ink:uint = String(param1.kind) == "locked" ? HsbKit.MUTED : HsbKit.TEXT;
         var lab:TextField = k.label(this,param2,param3,this.rowName(param1),12,ink,true,0.8,param4);
         var desc:TextField = k.text(11,HsbKit.MUTED,false,0.1);
         k.put(desc,this.rowDesc(param1));
         desc.wordWrap = true;
         desc.width = param4;
         var line:Number = desc.textHeight;
         desc.height = line + 4;
         var gap:Number = 2;
         // TextField text starts 2 px below its y; the block is the two text heights.
         var block:Number = lab.textHeight + gap + line;
         var top:Number = String(param1.kind) == "slider" ? param3 + 8 : Math.round(param3 + (rh - block) / 2) - 2;
         lab.y = top;
         var ix:Number = lab.x + Math.min(lab.textWidth,param4 - 20) + 8;
         var iy:Number = top + 2 + Math.round((lab.textHeight - INFO_DISC) / 2);
         this.infoMark(ix,iy);
         this.add(desc,param2,top + lab.textHeight + gap);
      }

      // Purpose: the (i) beside a setting's name.
      // Inputs: the left and top of its 12 px disc. Outputs: the ring with the i
      //    drawn as shapes on the ring's center line (HsbKit's "info" icon).
      // The i was a 13 px text field in the 12 px ring: text is never smaller than
      //    13 px in this movie (HsbKit.size), so the letter was taller than its ring
      //    and stood where the font's metrics put it, low and off center, in both
      //    movies. Shapes have no font metrics, so the i is centered by construction.
      // Dependencies: HsbKit.icon. Author: Moragar. Last modified: 2026-12-13.
      private function infoMark(param1:Number, param2:Number):void
      {
         var inset:Number = (INFO_ICON - INFO_DISC) / 2;
         this.kit.icon(this.gfx,"info",param1 - inset,param2 - inset,INFO_ICON,this.kit.accent,1);
      }

      private function rowName(param1:Object):String
      {
         if(param1.trKey != null) { return this.tr(String(param1.trKey)); }
         if(param1.fontKey != null) { return this.trFont(String(param1.fontKey)); }
         if(String(param1.k) == "about") { return "HORIZON SHIP BUILDER  \u00B7  " + HorizonShipBuilder.VERSION; }
         if(String(param1.k) == "sources")
         {
            return "MAKERS: PART CARDS, THEN PART NAMES  \u00B7  SIZES: PART NAMES  \u00B7  CORE: " + (this.hsb.coreFound ? "FOUND" : "NOT FOUND");
         }
         return String(param1.n);
      }

      private function rowDesc(param1:Object):String
      {
         if(param1.trKey != null) { return this.tr("cardDesc"); }
         if(param1.fontKey != null) { return this.trFont(String(param1.fontKey) + "Desc"); }
         if(String(param1.k) == "sources") { return "Makers: part cards, then part names. Sizes: part names."; }
         if(String(param1.k) == "about") { return "Version " + HorizonShipBuilder.VERSION; }
         return String(param1.d);
      }

      private function paintControl(param1:Object, param2:Number, param3:Number, param4:Number, param5:Number):void
      {
         var kind:String = String(param1.kind);
         var cy:Number = param3 + param5 / 2;
         var key:String = String(param1.k);
         var word:String = "";
         var bw:Number = 0;
         if(kind == "panel" || kind == "sub") { this.switchAt(param4,cy,this.hsb.collapsed[key] != true,true); }
         else if(kind == "toggle") { this.switchAt(param4,cy,this.toggleOn(key),key != "follow" || this.hsb.coreFound); }
         else if(kind == "locked")
         {
            this.noteAt(param4 - 96,cy,"No game signal");
            this.switchAt(param4,cy,false,false);
         }
         else if(kind == "swatch") { this.paintSwatches(param4,param3); }
         else if(kind == "hex") { this.paintHex(param4,cy); }
         else if(kind == "slider") { this.paintSlider(param2 + 16,param4,param3 + param5 - 16); }
         else if(kind == "step" || kind == "drop")
         {
            this.paintDrop(param4,cy,this.valueText(key),key);
            if(key == "accent") { this.kit.fill(this.gfx,param4 - 148 - 28,cy - 11,22,22,4,this.hsb.accentColor(),1); }
         }
         else if(kind == "key") { this.paintKey(param4,cy,key); }
         else if(kind == "reset")
         {
            word = "RESET";
            bw = this.kit.buttonWidth(word,52);
            this.kit.button(this,param4 - bw,cy - 11,word,"outline","reset");
         }
         if(kind == "toggle" && key == "follow" && !this.hsb.coreFound) { this.noteAt(param4 - 150,cy,"HUD not found"); }
      }

      private function noteAt(param1:Number, param2:Number, param3:String):void
      {
         var t:TextField = this.kit.text(13,HsbKit.ORANGE,false,0.4,"right");
         this.kit.put(t,param3);
         t.width = 140;
         this.add(t,param1 - 140,param2 - 8);
      }

      private function switchAt(param1:Number, param2:Number, param3:Boolean, param4:Boolean):void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var word:String = param3 ? "ON" : "OFF";
         var lab:TextField = k.text(13,param3 && param4 ? k.accent : HsbKit.MUTED,false,1.2,"right");
         k.put(lab,word);
         lab.width = 36;
         this.add(lab,param1 - 42 - 40,param2 - 8);
         var col:uint = param3 && param4 ? k.accent : 0x46545E;
         k.fill(g,param1 - 42,param2 - 11,42,22,11,col,1);
         var kx:Number = param3 ? param1 - 42 + 42 - 19 : param1 - 42 + 3;
         k.fill(g,kx,param2 - 8,16,16,8,param3 ? HsbKit.INK_ON_ACCENT : 0xE6ECF0,1);
      }

      private function paintSwatches(param1:Number, param2:Number):void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var i:int = 0;
         while(i < HorizonShipBuilder.ACCENTS.length)
         {
            var colN:int = i < 7 ? i : i - 7;
            var rowN:int = i < 7 ? 0 : 1;
            var sx:Number = param1 - 7 * 18 + colN * 18;
            var sy:Number = param2 + 8 + rowN * 22;
            k.fill(g,sx,sy,14,14,3,uint(HorizonShipBuilder.ACCENTS[i]),1);
            if(!this.hsb.follow && this.hsb.accent == i) { k.outline(g,sx - 2,sy - 2,18,18,4,HsbKit.TEXT,1,1); }
            this.hit(sx - 2,sy - 2,18,18,"swatch",i);
            i++;
         }
      }

      private function paintHex(param1:Number, param2:Number):void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var x:Number = param1 - 118;
         var on:Boolean = this.editing == "hex";
         k.fill(g,x,param2 - 14,118,28,4,HsbKit.FIELD,1);
         k.outline(g,x,param2 - 14,118,28,4,on ? k.accent : HsbKit.EDGE_HI,1,1);
         var shown:String = on ? "#" + this.editText + "|" : "#" + HsbKit.hex6(this.hsb.accentColor());
         k.label(this,x + 8,param2 - 8,shown,13,k.accent,false,0.4,100);
         k.fill(g,x - 28,param2 - 11,22,22,4,this.hsb.accentColor(),1);
         this.hit(x,param2 - 14,118,28,"hex");
      }

      private function paintSlider(param1:Number, param2:Number, param3:Number):void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         this.trackX = param1 + 6;
         this.trackW = Math.max(40,param2 - 56 - this.trackX);
         var frac:Number = (this.hsb.opacity - OPACITY_MIN) / (1 - OPACITY_MIN);
         k.fill(g,this.trackX,param3 - 2,this.trackW,4,2,HsbKit.TEXT,0.14);
         k.fill(g,this.trackX,param3 - 2,Math.max(4,this.trackW * frac),4,2,k.accent,1);
         k.fill(g,this.trackX + this.trackW * frac - 6,param3 - 6,12,12,6,k.accent,1);
         var vt:TextField = k.text(13,k.accent,true,0.3,"right");
         k.put(vt,this.hsb.opacity.toFixed(2).replace(/0$/,""));
         vt.width = 48;
         this.add(vt,param2 - 48,param3 - 8);
         this.hit(this.trackX - 8,param3 - 12,this.trackW + 16,24,"opacity");
      }

      private function paintDrop(param1:Number, param2:Number, param3:String, param4:String):void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var t:TextField = k.text(13,HsbKit.TEXT,true,0.3);
         k.put(t,param3);
         // One control column: every value box is the HUD Settings control width (148),
         // right-aligned on the same edge as the switches, hex and key fields.
         k.fit(t,148 - 36);
         var w:Number = 148;
         var x:Number = param1 - w;
         k.fill(g,x,param2 - 14,w,28,6,0x060A0E,0.92);
         k.outline(g,x,param2 - 14,w,28,6,HsbKit.TEXT,0.22,1);
         this.add(t,x + 10,param2 - 8);
         // A real dropdown: the whole box opens the option menu under it. L/R on the
         // row still steps through the same options.
         k.icon(g,"chevD",x + w - 22,param2 - 7,14,HsbKit.LABEL,1);
         this.dropBox[param4] = {"x":x,"y":param2 + 16};
         this.hit(x,param2 - 14,w,28,"drop",param4);
      }

      private function paintKey(param1:Number, param2:Number, param3:String):void
      {
         var on:Boolean = this.editing == param3;
         var shown:String = on ? "Press a key" : this.keyText(param3);
         var t:TextField = this.kit.text(13,on ? this.kit.accent : HsbKit.TEXT,true,0.4,"right");
         this.kit.put(t,shown);
         t.width = 120;
         this.add(t,param1 - 120,param2 - 8);
         this.hit(param1 - 120,param2 - 14,120,28,"key",param3);
         if(!on)
         {
            var raw:String = this.keyOf(param3);
            if(this.hsb.keyClash(raw).length > 0) { this.noteAt(param1 - 130,param2,"Game also uses this key"); }
         }
      }

      private function paintPreview():void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var x:Number = this.winW - this.px(196);
         var top:Number = this.px(52) + this.px(38);
         var bot:Number = this.winH - this.px(46);
         k.vline(g,x,top,bot - top,HsbKit.TEXT,0.08);
         k.label(this,x + 12,top + 12,"LIVE PREVIEW",13,k.accent,true,1.4,this.px(196) - 24);
         var row:Object = this.selKind == "row" ? this.rowAt(this.selAt) : null;
         var cap:String = row != null ? this.rowName(row) : String(PAGES[this.page].l);
         this.paintMini(x + 12,top + 32,this.px(196) - 24,120,String(PAGES[this.page].pv));
         k.label(this,x + 12,top + 156,cap,13,HsbKit.MUTED,false,0,this.px(196) - 24);
         var dy:Number = top + 180;
         var dh:Number = bot - dy - 8;
         k.fill(g,x + 8,dy,this.px(196) - 16,dh,6,HsbKit.FILL,0.7);
         k.outline(g,x + 8,dy,this.px(196) - 16,dh,6,HsbKit.TEXT,0.14,1);
         var hd:TextField = k.text(13,k.accent,true,1.4);
         k.put(hd,"SETTING DETAILS");
         k.fit(hd);
         this.add(hd,x + 14,dy + 8);
         k.hline(g,x + 14 + hd.width + 8,dy + 16,Math.max(8,this.px(196) - 36 - hd.width),k.accent,0.28);
         var name:String = row != null ? this.rowName(row) : String(PAGES[this.page].l);
         k.label(this,x + 14,dy + 28,name,13,HsbKit.TEXT,true,0.6,this.px(196) - 36);
         var more:String = row != null ? (row.trKey != null ? this.tr("cardMore") : (row.fontKey != null ? this.trFont(String(row.fontKey) + "More") : String(row.more))) : String(PAGES[this.page].s);
         if(this.selKind == "ok") { more = "OK writes the changes into your settings."; }
         if(this.selKind == "cancel") { more = "Cancel puts back the settings from when this window opened."; }
         var body:TextField = k.text(13,HsbKit.LABEL,false,0);
         k.put(body,more);
         body.wordWrap = true;
         body.multiline = true;
         body.width = this.px(196) - 36;
         body.height = Math.max(40,dh - 70);
         this.add(body,x + 14,dy + 48);
      }

      private function paintMini(param1:Number, param2:Number, param3:Number, param4:Number, param5:String):void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         k.fill(g,param1,param2,param3,param4,6,HsbKit.FIELD,1);
         k.outline(g,param1,param2,param3,param4,6,HsbKit.TEXT,0.14,1);
         if(param5 == "accent")
         {
            k.fill(g,param1 + 10,param2 + 28,param3 - 20,48,6,0x060A0E,1);
            k.fill(g,param1 + 10,param2 + 28,param3 - 20,3,0,k.accent,1);
            k.label(this,param1 + 18,param2 + 36,"HAB 2X1",13,HsbKit.TEXT,true,0.6,param3 - 36);
            k.label(this,param1 + 18,param2 + 54,"Stroud",13,HsbKit.MUTED,false,0,param3 - 36);
            return;
         }
         if(param5 == "list")
         {
            k.label(this,param1 + 10,param2 + 8,"TYPE + MAKER",13,k.accent,true,0.8,param3 - 20);
            k.label(this,param1 + 10,param2 + 32,"HAB",13,HsbKit.MUTED,false,0.6,param3 - 20);
            k.label(this,param1 + 10,param2 + 50,"Stroud 2x1",13,HsbKit.TEXT,false,0,param3 - 20);
            k.label(this,param1 + 10,param2 + 72,"WEAPON",13,HsbKit.MUTED,false,0.6,param3 - 20);
            k.label(this,param1 + 10,param2 + 90,"Ballistic",13,HsbKit.TEXT,false,0,param3 - 20);
            return;
         }
         k.label(this,param1 + 12,param2 + 16,"POWER",13,HsbKit.TEXT,true,0.8,param3 - 24);
         var i:int = 0;
         while(i < 6) { k.fill(g,param1 + 14 + i * 16,param2 + 48,10,10,2,k.accent,1); i++; }
      }

      // Purpose: the foot of the window: which keys work it, then CANCEL and OK.
      // Inputs: the window's width and height. Outputs: the legend of the device in
      //    use: the keyboard's keys, or with a controller the D-pad and the buttons
      //    the game has Accept and Cancel on (footKeys).
      // Dependencies: footKeys, HsbKit. Runs when the window is painted.
      // Author: Moragar. Last modified: 2026-12-12.
      private function paintFoot(param1:Number, param2:Number):void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var fy:Number = param2 - this.px(46);
         k.hline(g,0,fy,param1,HsbKit.TEXT,0.1);
         var pad:Boolean = this.hsb.padOn;
         k.label(this,16,fy + 16,pad ? "CONTROLLER" : "KEYBOARD",9,HsbKit.MUTED,true,1,90);
         var x:Number = 108;
         var pairs:Array = pad ? this.footKeys() : [["UP/DN","SELECT"],["L/R","CHANGE"],["ENTER","OK"],["ESC","CANCEL"],["/","SEARCH"]];
         var i:int = 0;
         while(i < pairs.length && x < param1 - 220)
         {
            var cap:String = String(pairs[i][0]);
            var t:TextField = k.text(10,HsbKit.MUTED,true,0.4);
            k.put(t,cap);
            k.fit(t);
            var cw:Number = Math.max(28,t.width + 14);
            k.fill(g,x,fy + 12,cw,22,4,HsbKit.MUTED,0.16);
            k.outline(g,x,fy + 12,cw,22,4,HsbKit.MUTED,0.9,1);
            this.add(t,x + (cw - t.width) / 2,fy + 12 + (22 - t.height) / 2);
            x += cw + 4;
            var lab:TextField = k.text(10,HsbKit.LABEL,false,0.4);
            k.put(lab,String(pairs[i][1]));
            k.fit(lab);
            this.add(lab,x,fy + 12 + (22 - lab.height) / 2);
            x += lab.width + 10;
            i++;
         }
         var okW:Number = k.buttonWidth("OK",44);
         var canW:Number = k.buttonWidth("CANCEL",44);
         k.button(this,param1 - 16 - okW,fy + 9,"OK","accent","ok",null,28,okW);
         k.button(this,param1 - 16 - okW - 8 - canW,fy + 9,"CANCEL","outline","cancel",null,28,canW);
      }

      // Purpose: the foot's legend with a controller. Inputs: none. Outputs: pairs of
      //    a button and what it does here. The buttons are the ones the game has
      //    Accept and Cancel on, as words the label face can show; search has no
      //    controller button and is left out.
      // Dependencies: HorizonShipBuilder.keyName and closeCap, HsbKit.capWords.
      // Author: Moragar. Last modified: 2026-12-12.
      private function footKeys():Array
      {
         var ok:String = this.hsb.keyName("Accept");
         return [["D-PAD","SELECT / CHANGE"],[HsbKit.capWords(ok.length > 0 ? ok : "A"),"OK"],[HsbKit.capWords(this.hsb.closeCap()),"CANCEL"]];
      }

      private function paintFind():void
      {
         this.fillHits();
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var n:int = Math.min(6,this.findHits.length);
         var h:Number = n == 0 ? 40 : 8 + n * 28;
         var w:Number = 320;
         var x:Number = Math.max(16,(this.winW - w) / 2);
         var y:Number = 46;
         k.fill(g,x,y,w,h,6,HsbKit.FILL,1);
         k.outline(g,x,y,w,h,6,k.accent,0.4,1);
         if(n == 0)
         {
            k.label(this,x + 12,y + 12,this.findText.length == 0 ? "Type to search settings" : "No settings match",13,HsbKit.MUTED,false,0,w - 24);
            return;
         }
         var i:int = 0;
         while(i < n)
         {
            var row:Object = this.findHits[i];
            if(i == this.findHi) { k.fill(g,x + 4,y + 4 + i * 28,w - 8,26,0,k.accent,0.18); }
            k.label(this,x + 12,y + 8 + i * 28,String(row.n),13,i == this.findHi ? k.accent : HsbKit.TEXT,false,0,w - 24);
            this.hit(x + 4,y + 4 + i * 28,w - 8,26,"fhit",i);
            i++;
         }
      }

      private function bodyTop():Number
      {
         return this.px(52) + this.px(38) + this.px(64);
      }

      private function contentH():Number
      {
         var n:int = this.rowCount();
         var h:Number = this.rowTop(n);
         if(String(PAGES[this.page].id) == "columns" && this.hsb.browser != null && this.hsb.browser.tabLabel().length > 0) { h += this.px(24); }
         return h;
      }

      // Purpose: where a row of the open page starts, from the top of the list.
      // Inputs: the row's index; the row count gives the height of all rows.
      // Outputs: the heights of the rows before it and of every section caption
      //    down to its own. paintBody lays the page out the same way, so this is
      //    right before the page is first painted (a search jump, a new page).
      // Author: Moragar. Last modified: 2026-12-13.
      private function rowTop(param1:int):Number
      {
         var n:int = this.rowCount();
         var y:Number = 0;
         var i:int = 0;
         while(i < n && i <= param1)
         {
            if(this.sectionAt(i).length > 0) { y += this.px(SECTION_H); }
            if(i < param1) { y += this.rowH(this.rowAt(i)); }
            i++;
         }
         return y;
      }

      private function rowH(param1:Object):Number
      {
         if(param1 != null && String(param1.kind) == "swatch") { return this.px(SWATCH_ROW); }
         if(param1 != null && String(param1.kind) == "slider") { return this.px(SLIDER_ROW); }
         return this.px(ROW_H);
      }

      private function pageId():String
      {
         if(this.page < 0 || this.page >= PAGES.length) { return "panels"; }
         return String(PAGES[this.page].id);
      }

      private function rowCount():int
      {
         var id:String = this.pageId();
         var n:int = 0;
         var i:int = 0;
         while(i < ROWS.length)
         {
            if(String(ROWS[i].p) == id && !this.rowHidden(ROWS[i])) { n++; }
            i++;
         }
         return n;
      }

      // Purpose: a row that the current values leave out. The hex box is only for a
      //    CUSTOM accent. Inputs: the row. Outputs: true to skip it.
      // Author: Moragar. Last modified: 2026-12-07.
      private function rowHidden(param1:Object):Boolean
      {
         return String(param1.k) == "hex" && (this.hsb.accent != 13 || (this.hsb.follow && this.hsb.coreFound));
      }

      // The CUSTOM swatch: the typed hex when there is one, else the color shown now.
      private function customColor():uint
      {
         var h:HorizonShipBuilder = this.hsb;
         if(h.accent == 13 && !h.follow) { return h.accentColor(); }
         var n:Number = parseInt(h.accentHex,16);
         return h.accentHex.length == 6 && !isNaN(n) ? uint(n) : h.accentColor();
      }

      private function rowAt(param1:int):Object
      {
         var id:String = this.pageId();
         var n:int = 0;
         var i:int = 0;
         while(i < ROWS.length)
         {
            if(String(ROWS[i].p) == id && !this.rowHidden(ROWS[i]))
            {
               if(n == param1) { return ROWS[i]; }
               n++;
            }
            i++;
         }
         return null;
      }

      private function firstPage(param1:int):int
      {
         var i:int = 0;
         while(i < PAGES.length)
         {
            if(int(PAGES[i].tab) == param1) { return i; }
            i++;
         }
         return 0;
      }

      private function sidePage(param1:int):int
      {
         var n:int = 0;
         var i:int = 0;
         while(i < PAGES.length)
         {
            if(int(PAGES[i].tab) == this.tab)
            {
               if(n == param1) { return i; }
               n++;
            }
            i++;
         }
         return this.firstPage(this.tab);
      }

      private function sideCount():int
      {
         var n:int = 0;
         var i:int = 0;
         while(i < PAGES.length)
         {
            if(int(PAGES[i].tab) == this.tab) { n++; }
            i++;
         }
         return n;
      }

      // Purpose: the up/down list. Sidebar entries, then rows, then Cancel, then OK.
      // Inputs: the open tab and page. Outputs: a short list of {k, i}. Not called per frame.
      private function slots():Array
      {
         var out:Array = [];
         var n:int = 0;
         var i:int = 0;
         while(i < this.sideCount()) { out.push({k:"side",i:n}); n++; i++; }
         n = this.rowCount();
         i = 0;
         while(i < n) { out.push({k:"row",i:i}); i++; }
         out.push({k:"cancel",i:0});
         out.push({k:"ok",i:0});
         return out;
      }

      private function slotIndex(param1:Array):int
      {
         var i:int = 0;
         while(i < param1.length)
         {
            if(String(param1[i].k) == this.selKind && int(param1[i].i) == this.selAt) { return i; }
            i++;
         }
         return 0;
      }

      private function moveSel(param1:int):void
      {
         var list:Array = this.slots();
         if(list.length == 0) { return; }
         var at:int = this.slotIndex(list);
         at = (at + param1 + list.length) % list.length;
         this.selKind = String(list[at].k);
         this.selAt = int(list[at].i);
         if(this.selKind == "side")
         {
            this.page = this.sidePage(this.selAt);
            this.scroll = 0;
         }
         this.keepFocusVisible();
      }

      // Purpose: scroll the list so the focused row is in view.
      // Inputs: the focused row. Outputs: scroll. A row that starts a section is
      //    shown with its caption, so moving up to it never leaves a box with no name.
      // Dependencies: rowTop (the page's layout, known without a paint).
      // Author: Moragar. Last modified: 2026-12-13.
      private function keepFocusVisible():void
      {
         var top:Number = this.bodyTop();
         if(this.selKind != "row") { return; }
         if(this.selAt < 0 || this.selAt >= this.rowCount()) { return; }
         var at:Number = this.rowTop(this.selAt);
         var lead:Number = this.sectionAt(this.selAt).length > 0 ? this.px(SECTION_H) : 0;
         var y:Number = top + at - this.scroll;
         var bottom:Number = this.winH - this.px(46) - 8;
         var rh:Number = this.rowH(this.rowAt(this.selAt));
         if(y - lead < top) { this.scroll = Math.max(0,at - lead); }
         else if(y + rh > bottom) { this.scroll += y + rh - bottom; }
      }

      private function syncFocus():void
      {
         var want:String = this.selKind == "row" ? "row" : (this.selKind == "side" ? "side" : this.selKind);
         var data:* = this.selKind == "ok" || this.selKind == "cancel" ? null : this.selAt;
         var i:int = 0;
         while(i < this.hits.length)
         {
            var hit:Object = this.hits[i];
            if(String(hit.id) == want && (data == null || int(hit.data) == int(data)))
            {
               this.focusAt = i;
               return;
            }
            i++;
         }
         this.focusAt = -1;
      }

      private function showTab(param1:int):void
      {
         var n:int = TABS.length;
         var next:int = ((param1 % n) + n) % n;
         if(next == this.tab) { return; }
         this.tab = next;
         this.scroll = 0;
         this.page = this.firstPage(next);
         this.selKind = "row";
         this.selAt = 0;
         this.hoverRow = "";
         this.focusAt = -1;
         this.paint();
      }

      private function toggleOn(param1:String):Boolean
      {
         var h:HorizonShipBuilder = this.hsb;
         if(param1 == "follow") { return h.follow && h.coreFound; }
         if(param1 == "remember") { return h.rememberLayout; }
         if(param1 == "partmenu") { return h.partMenu; }
         if(param1 == "notice") { return h.showConflict; }
         if(param1 == "probeui") { return h.probeOverlay; }
         if(param1 == "matchfont") { return h.matchHorizon; }
         return false;
      }

      private function valueText(param1:String):String
      {
         var h:HorizonShipBuilder = this.hsb;
         if(param1 == "margin") { return String(h.margin); }
         if(param1 == "browserw") { return h.browserWidth > 0 ? String(h.browserWidth) : "Default"; }
         if(param1 == "browserh") { return h.browserHeight >= HsbBrowser.MAX_H ? "Fill" : (h.browserHeight > 0 ? String(h.browserHeight) : "Default"); }
         if(param1 == "scale") { return h.uiScale.toFixed(2).replace(/0$/,""); }
         if(param1 == "density") { return h.density == "detailed" ? "Detailed" : "Compact"; }
         if(param1 == "font") { return this.fontLabel(h.shipFont); }
         var cid:String = HorizonShipBuilder.compactCardKey(param1);
         if(cid.length > 0)
         {
            var cv:int = h.cardCompact != null && h.cardCompact[cid] != null ? int(h.cardCompact[cid]) : -1;
            return cv == 1 ? this.tr("optCompact") : (cv == 0 ? this.tr("optNormal") : this.tr("optGlobal"));
         }
         if(param1 == "bymaker") { return h.groupCaption(); }
         if(param1 == "accent")
         {
            if(h.follow && h.coreFound) { return "HUD ACCENT"; }
            return h.accent >= 0 && h.accent < ACCENT_NAMES.length ? String(ACCENT_NAMES[h.accent]) : "CUSTOM";
         }
         return "";
      }

      // The key a KEYS row holds now: Hide all, Assign, or Find.
      private function keyOf(param1:String):String
      {
         if(param1 == "keyhide") { return this.hsb.keyHide; }
         if(param1 == "keyassign") { return this.hsb.keyAssign; }
         return this.hsb.keyFind;
      }

      private function keyText(param1:String):String
      {
         var raw:String = this.keyOf(param1);
         if(raw == null || raw.length == 0 || raw == "0") { return "Off"; }
         return raw;
      }

      private function setAccent(param1:int, param2:String):void
      {
         var h:HorizonShipBuilder = this.hsb;
         h.follow = false;
         h.accent = param1;
         if(param1 == 13) { h.accentHex = param2; }
         h.restyle();
      }

      private function setOpacity(param1:Number):void
      {
         var v:Number = Math.round(HorizonShipBuilder.clampNum(param1,OPACITY_MIN,1,1) / STEP) * STEP;
         this.hsb.opacity = Number(v.toFixed(2));
         this.hsb.restyle();
      }

      private function setPanel(param1:String, param2:Boolean):void
      {
         var h:HorizonShipBuilder = this.hsb;
         if(param2) { delete h.collapsed[param1]; }
         else { h.collapsed[param1] = true; }
         h.startOpen[param1] = param2;
         h.mark(param1);
      }

      // Purpose: open or fold one part of the parts window's header (Categories,
      //    Search, Pills) from its row in PANELS > PARTS WINDOW.
      // Inputs: the sub-panel id (HorizonShipBuilder.SUBPANELS) and true for open.
      // Outputs: collapsed, and one repaint request for the parts window.
      // Like setPanel, nothing is written here: OK (commit) queues Panels/<id>
      //    when it differs from the open snapshot and Cancel (revert) puts it
      //    back. HorizonShipBuilder.setFolds is for a press in the window's own
      //    header, which saves at once, so it is not used from Settings.
      // Dependencies: HsbBrowser.invalidate. Runs on a press or a key only.
      // Author: Moragar. Last modified: 2026-12-13.
      private function setSub(param1:String, param2:Boolean):void
      {
         var h:HorizonShipBuilder = this.hsb;
         if(HorizonShipBuilder.SUBPANELS.indexOf(param1) < 0) { return; }
         if(param2) { delete h.collapsed[param1]; }
         else { h.collapsed[param1] = true; }
         if(h.browser != null) { h.browser.invalidate(); }
         if(h.debugging) { h.note("SETTINGS fold " + param1 + "=" + (param2 ? "0" : "1")); }
      }

      private function cycleGroup(param1:int):void
      {
         var h:HorizonShipBuilder = this.hsb;
         // The same order as the switch on the parts list (one list of modes, in the hub).
         h.groupMode = HorizonShipBuilder.groupAfter(h.groupMode,param1);
         if(h.browser != null) { h.browser.afterPills(); }
      }

      // Purpose: step a value row to the next or previous option (L/R).
      // Inputs: the row key and +1 or -1. Outputs: the same options the menu
      //    lists, so each step is a visible change. Density and Group by wrap;
      //    the number rows stop at their ends. A saved value between options
      //    steps to the nearest option on that side.
      // Dependencies: dropOptions, dropIndex, setDrop.
      // Author: Moragar. Last modified: 2026-12-07.
      private function step(param1:String, param2:int):void
      {
         var opts:Array = this.dropOptions(param1);
         if(opts.length == 0) { return; }
         var at:int = this.dropIndex(param1,opts);
         var wrap:Boolean = param1 == "density" || param1 == "bymaker" || param1 == "accent";
         var next:int;
         if(at >= 0) { next = at + param2; }
         else
         {
            var cur:Number = Number(this.dropValue(param1));
            next = param2 > 0 ? opts.length : -1;
            var i:int = 0;
            while(i < opts.length)
            {
               var v:Number = Number(opts[i].value);
               if(param2 > 0 && v > cur) { next = i; break; }
               if(param2 < 0 && v < cur) { next = i; }
               i++;
            }
         }
         if(wrap) { next = (next % opts.length + opts.length) % opts.length; }
         else if(next < 0 || next >= opts.length) { return; }
         this.setDrop(param1,opts[next].value);
      }

      // Purpose: the options of one value row. Inputs: the row key.
      // Outputs: {label, value} rows, in order. Each width is about one more list
      //    column and each height about two more rows; margins and scales are steps
      //    you can see.
      // Dependencies: HsbBrowser.builtWidth for the built-in browser width, and
      //    HsbBrowser.heightRoom for the heights this view has room for.
      // Author: Moragar. Last modified: 2026-12-13.
      private function dropOptions(param1:String):Array
      {
         var out:Array = [];
         var i:int;
         if(param1 == "browserw")
         {
            var built:int = HsbBrowser.builtWidth(this.kit.lrg);
            out.push({"label":"Default (" + built + ")","value":0});
            var add:int = 1;
            while(built + add * 80 <= HsbBrowser.MAX_W)
            {
               out.push({"label":(built + add * 80) + "  \u00B7  +" + add + (add == 1 ? " column" : " columns"),"value":built + add * 80});
               add++;
            }
         }
         else if(param1 == "browserh")
         {
            // Default, then the steps this view has room for, then Fill. A step past
            // the room would draw the same window as Fill, so it is not offered; a
            // saved one still shows (includeCurrent).
            out.push({"label":"Default (" + HsbBrowser.BUILT_H + ")","value":0});
            var room:Number = this.hsb.browser != null ? this.hsb.browser.heightRoom() : 0;
            var tall:int = HsbBrowser.BUILT_H + HEIGHT_STEP;
            while(tall < room && tall < HsbBrowser.MAX_H)
            {
               out.push({"label":String(tall),"value":tall});
               tall += HEIGHT_STEP;
            }
            out.push({"label":"Fill  \u00B7  down to the prompt bar","value":HsbBrowser.MAX_H});
         }
         else if(param1 == "margin")
         {
            var margins:Array = [0,8,16,24,34,48,64,80,100,120];
            i = 0;
            while(i < margins.length)
            {
               out.push({"label":int(margins[i]) == 34 ? "34 (default)" : String(margins[i]),"value":int(margins[i])});
               i++;
            }
         }
         else if(param1 == "scale")
         {
            var n:int = Math.round((SCALE_MAX - SCALE_MIN) / STEP);
            i = 0;
            while(i <= n)
            {
               var sv:Number = Math.round((SCALE_MIN + i * STEP) * 100) / 100;
               out.push({"label":sv.toFixed(2) + (sv == 1 ? " (default)" : ""),"value":sv});
               i++;
            }
         }
         else if(param1 == "density")
         {
            out.push({"label":"Compact","value":"compact"});
            out.push({"label":"Detailed","value":"detailed"});
         }
         else if(HorizonShipBuilder.compactCardKey(param1).length > 0)
         {
            out.push({"label":this.tr("optGlobal"),"value":-1});
            out.push({"label":this.tr("optNormal"),"value":0});
            out.push({"label":this.tr("optCompact"),"value":1});
         }
         else if(param1 == "bymaker")
         {
            out.push({"label":"Off","value":"off"});
            out.push({"label":"Maker","value":"maker"});
            out.push({"label":"Type","value":"type"});
            out.push({"label":"Type, then maker","value":"both"});
            out.push({"label":"Tag","value":"tag"});
         }
         else if(param1 == "font")
         {
            out.push({"label":this.trFont("game"),"value":"Game"});
            var fams:Array = ["Exo2","Saira","HorizonStellar","Titillium","HorizonAerospace","Roboto","Semi"];
            var keys:Array = ["exo","saira","stellar","titillium","aerospace","roboto","semi"];
            i = 0;
            while(i < fams.length)
            {
               if(this.kit.fontCovered(String(fams[i]))) { out.push({"label":this.trFont(String(keys[i])),"value":String(fams[i])}); }
               i++;
            }
         }
         else if(param1 == "accent")
         {
            // Each accent by name with its swatch, as Horizon HUD Settings lists them; CUSTOM last.
            i = 0;
            while(i < ACCENT_NAMES.length)
            {
               out.push({"label":String(ACCENT_NAMES[i]),"value":i,"swatch":uint(HorizonShipBuilder.ACCENTS[i])});
               i++;
            }
            out.push({"label":"CUSTOM","value":13,"swatch":this.customColor()});
            return out;
         }
         this.includeCurrent(param1,out);
         return out;
      }

      // Purpose: put a stored value that sits between the usual steps into the
      //    menu, in order, so it shows as the current choice. The file is not
      //    rewritten until a listed option is picked.
      // Dependencies: dropValue, dropIndex. Author: Moragar. Last modified: 2026-12-07.
      private function includeCurrent(param1:String, param2:Array):void
      {
         if(param1 == "density" || param1 == "bymaker" || param1 == "accent" || param1 == "font" || HorizonShipBuilder.compactCardKey(param1).length > 0) { return; }
         if(this.dropIndex(param1,param2) >= 0) { return; }
         var n:Number = Number(this.dropValue(param1));
         if(isNaN(n)) { return; }
         var row:Object = param1 == "scale" ? {"label":n.toFixed(2),"value":n} : {"label":String(int(n)),"value":int(n)};
         var i:int = 0;
         while(i < param2.length)
         {
            var v:Number = Number(param2[i].value);
            if((param1 == "browserw" || param1 == "browserh") && v == 0) { i++; continue; }
            if(v > n) { param2.splice(i,0,row); return; }
            i++;
         }
         param2.push(row);
      }

      private function dropValue(param1:String):*
      {
         var h:HorizonShipBuilder = this.hsb;
         if(param1 == "browserw") { return h.browserWidth; }
         if(param1 == "browserh") { return h.browserHeight; }
         if(param1 == "margin") { return h.margin; }
         if(param1 == "scale") { return h.uiScale; }
         if(param1 == "density") { return h.density == "detailed" ? "detailed" : "compact"; }
         var cid:String = HorizonShipBuilder.compactCardKey(param1);
         if(cid.length > 0) { return h.cardCompact != null && h.cardCompact[cid] != null ? int(h.cardCompact[cid]) : -1; }
         if(param1 == "bymaker") { return h.groupMode; }
         if(param1 == "font") { return h.shipFont; }
         if(param1 == "accent") { return h.follow && h.coreFound ? -1 : h.accent; }
         return null;
      }

      // Purpose: which option the row holds now, or -1 when it is between two.
      private function dropIndex(param1:String, param2:Array):int
      {
         var cur:* = this.dropValue(param1);
         var i:int = 0;
         while(i < param2.length)
         {
            var v:* = param2[i].value;
            if(v is String ? String(v) == String(cur) : Math.abs(Number(v) - Number(cur)) < 0.001) { return i; }
            i++;
         }
         return -1;
      }

      // Purpose: apply one option. Inputs: the row key and the option value.
      // Outputs: the live setting; OK saves it and Cancel puts it back, as before.
      // Dependencies: restyle, place, browser.invalidate, afterPills.
      // Author: Moragar. Last modified: 2026-12-07.
      private function setDrop(param1:String, param2:*):void
      {
         var h:HorizonShipBuilder = this.hsb;
         if(param1 == "margin") { h.margin = HorizonShipBuilder.clampInt(int(param2),0,MARGIN_MAX); }
         else if(param1 == "browserw")
         {
            // 0 is the built-in width; the window never goes narrower than that.
            var built:int = HsbBrowser.builtWidth(this.kit.lrg);
            h.browserWidth = int(param2) <= built ? 0 : HorizonShipBuilder.clampInt(int(param2),built,HsbBrowser.MAX_W);
            if(h.browser != null) { h.browser.invalidate(); }
         }
         else if(param1 == "browserh")
         {
            // 0 is the built-in height; the setting never makes the window shorter.
            h.browserHeight = int(param2) <= HsbBrowser.BUILT_H ? 0 : HorizonShipBuilder.clampInt(int(param2),HsbBrowser.BUILT_H,HsbBrowser.MAX_H);
            if(h.browser != null) { h.browser.invalidate(); }
         }
         else if(param1 == "scale")
         {
            h.uiScale = HorizonShipBuilder.clampNum(Number(param2),SCALE_MIN,SCALE_MAX,1);
            this.scaleX = h.uiScale;
            this.scaleY = h.uiScale;
         }
         else if(param1 == "density")
         {
            h.density = String(param2) == "detailed" ? "detailed" : "compact";
            h.mark("Browser");
         }
         else if(HorizonShipBuilder.compactCardKey(param1).length > 0)
         {
            var cid:String = HorizonShipBuilder.compactCardKey(param1);
            var cv:int = int(param2);
            if(cv < -1 || cv > 1) { cv = -1; }
            if(h.cardCompact == null) { h.cardCompact = {}; }
            h.cardCompact[cid] = cv;
            if(h.syncCompactCache != null) { h.syncCompactCache(); }
         }
         else if(param1 == "bymaker")
         {
            h.groupMode = String(param2);
            if(h.browser != null) { h.browser.afterPills(); }
         }
         else if(param1 == "font")
         {
            h.shipFont = String(param2);
            h.applyFont();
         }
         else if(param1 == "accent")
         {
            // CUSTOM keeps the hex already typed, else starts from the color shown now.
            var pick:int = int(param2);
            this.setAccent(pick,pick == 13 ? (h.accentHex.length > 0 ? h.accentHex : HsbKit.hex6(h.accentColor())) : "");
         }
         h.restyle();
         h.place();
      }

      // Purpose: open a value row's option menu under its box.
      // Inputs: the row key. Outputs: the menu asked for; it opens on the next settle
      //    frame (HsbDialog.menuLater). A pick applies it and repaints. Esc or a
      //    click outside closes it with no change.
      // Dependencies: HsbDialog.menuLater, dropOptions, setDrop.
      // Author: Moragar. Last modified: 2026-12-10.
      private function openDrop(param1:String):void
      {
         var opts:Array = this.dropOptions(param1);
         if(opts.length == 0) { return; }
         var cur:int = this.dropIndex(param1,opts);
         var items:Array = [];
         var i:int = 0;
         while(i < opts.length)
         {
            items.push({"label":String(opts[i].label),"id":"pick","data":i,"on":i == cur,"swatch":opts[i].swatch});
            i++;
         }
         var self:HsbSettings = this;
         var row:Object = this.rowFor(param1);
         HsbDialog.menuLater(this.kit,this.hsb,row != null ? String(row.n) : "",items,function(param2:String, param3:*):void
         {
            var at:int = int(param3);
            if(at >= 0 && at < opts.length) { self.setDrop(param1,opts[at].value); }
            self.paint();
         },function(param9:HsbDialog):void
         {
            // Built on the next settle frame: the menu hangs where the row is drawn then.
            var box:Object = self.dropBox[param1];
            if(box == null) { return; }
            param9.anchorX = self.x + Number(box.x) * self.scaleX;
            param9.anchorY = self.y + Number(box.y) * self.scaleY;
         });
      }

      private function rowFor(param1:String):Object
      {
         var i:int = 0;
         while(i < ROWS.length)
         {
            if(String(ROWS[i].k) == param1) { return ROWS[i]; }
            i++;
         }
         return null;
      }

      // Purpose: focus the row a clicked value box belongs to.
      private function selectRowFor(param1:String):void
      {
         var n:int = this.rowCount();
         var i:int = 0;
         while(i < n)
         {
            var row:Object = this.rowAt(i);
            if(row != null && String(row.k) == param1) { this.selKind = "row"; this.selAt = i; return; }
            i++;
         }
      }

      private function flip(param1:String):void
      {
         var h:HorizonShipBuilder = this.hsb;
         if(param1 == "follow")
         {
            if(!h.coreFound) { return; }
            h.follow = !h.follow;
            h.restyle();
         }
         else if(param1 == "remember") { h.rememberLayout = !h.rememberLayout; }
         else if(param1 == "partmenu") { h.partMenu = !h.partMenu; }
         else if(param1 == "notice")
         {
            h.showConflict = !h.showConflict;
            if(h.browser != null) { h.browser.invalidate(); }
         }
         else if(param1 == "probeui") { h.setProbeOverlay(!h.probeOverlay); }
         else if(param1 == "matchfont")
         {
            h.matchHorizon = !h.matchHorizon;
            h.applyFont();
            h.restyle();
         }
         else if(param1 == "compact")
         {
            h.compact = !h.compact;
            if(h.syncCompactCache != null) { h.syncCompactCache(); }
            h.restyle();
            h.place();
         }
      }

      private function setKey(param1:String, param2:String):void
      {
         if(param1 == "keyhide") { this.hsb.keyHide = param2; }
         else if(param1 == "keyassign") { this.hsb.keyAssign = param2; }
         else { this.hsb.keyFind = param2; }
         this.hsb.noteKeys();
         this.hsb.markAll();
      }

      private function shiftAccent(param1:int):void
      {
         var i:int = this.hsb.accent;
         if(i < 0 || i > 12) { i = param1 > 0 ? -1 : 13; }
         i += param1;
         if(i < 0) { i = 12; }
         if(i > 12) { i = 0; }
         this.setAccent(i,"");
      }

      private function changeRow(param1:int):void
      {
         if(this.selKind == "side")
         {
            var n:int = this.sideCount();
            if(n == 0) { return; }
            var at:int = (this.selAt + param1 + n) % n;
            this.selAt = at;
            this.page = this.sidePage(at);
            this.scroll = 0;
            return;
         }
         if(this.selKind != "row") { return; }
         var row:Object = this.rowAt(this.selAt);
         if(row == null) { return; }
         var kind:String = String(row.kind);
         var key:String = String(row.k);
         if(kind == "panel") { this.setPanel(key,this.hsb.collapsed[key] == true); }
         else if(kind == "sub") { this.setSub(key,this.hsb.collapsed[key] == true); }
         else if(kind == "toggle") { this.flip(key); }
         else if(kind == "swatch") { this.shiftAccent(param1); }
         else if(kind == "step" || kind == "drop") { this.step(key,param1); }
         else if(kind == "slider") { this.setOpacity(this.hsb.opacity + param1 * STEP); }
      }

      private function activate():void
      {
         var row:Object = this.rowAt(this.selAt);
         if(row == null || this.selKind != "row") { return; }
         var kind:String = String(row.kind);
         var key:String = String(row.k);
         if(kind == "panel") { this.setPanel(key,this.hsb.collapsed[key] == true); }
         else if(kind == "sub") { this.setSub(key,this.hsb.collapsed[key] == true); }
         else if(kind == "toggle") { this.flip(key); }
         else if(kind == "step" || kind == "drop") { this.openDrop(key); }
         else if(kind == "hex")
         {
            this.editing = "hex";
            this.editText = "";
            this.hsb.beginText(this);
         }
         else if(kind == "key")
         {
            this.editing = key;
            this.editText = "";
            this.hsb.beginText(this);
         }
         else if(kind == "reset") { this.askReset(); }
      }

      // Purpose: write only the settings that differ from when the window opened.
      // An empty AccentHex is written when it changed, so Reset removes that key from the ini.
      // Inputs: the open snapshot. Outputs: SET lines and SET END. Cancel does not call this.
      private function commit():void
      {
         var b:Object = this.before;
         var h:HorizonShipBuilder = this.hsb;
         if(String(b.hex) != h.accentHex) { h.setSetting("Style","AccentHex",h.accentHex); }
         if(b.follow != h.follow || int(b.accent) != h.accent) { h.setSetting("Style","AccentColor",h.follow ? "-1" : String(h.accent)); }
         if(Number(b.opacity) != h.opacity) { h.setSetting("Style","CardOpacity",h.opacity.toFixed(2)); }
         if(int(b.margin) != h.margin) { h.setSetting("Layout","ScreenMargin",String(h.margin)); }
         if(int(b.browserw) != h.browserWidth) { h.setSetting("Layout","BrowserWidth",h.browserWidth > 0 ? String(h.browserWidth) : "0"); }
         if(int(b.browserh) != h.browserHeight) { h.setSetting("Layout","BrowserHeight",h.browserHeight > 0 ? String(h.browserHeight) : "0"); }
         if((b.compact == true) != (h.compact == true)) { h.setSetting("Style","Compact",h.compact ? "1" : "0"); }
         var ci:int = 0;
         while(ci < HorizonShipBuilder.COMPACT_CARDS.length)
         {
            var cid:String = String(HorizonShipBuilder.COMPACT_CARDS[ci]);
            var wasC:int = b.cardCompact != null && b.cardCompact[cid] != null ? int(b.cardCompact[cid]) : -1;
            var nowC:int = h.cardCompact != null && h.cardCompact[cid] != null ? int(h.cardCompact[cid]) : -1;
            if(wasC != nowC) { h.setSetting("Panels",cid + "Compact",String(nowC)); }
            ci++;
         }
         if(Number(b.scale) != h.uiScale) { h.setSetting("Layout","UiScale",h.uiScale.toFixed(2)); }
         if(String(b.density) != h.density) { h.setSetting("Layout","Density",h.density); }
         if(String(b.bymaker) != h.groupMode) { h.setSetting("Layout","GroupByMaker",h.groupMode); }
         if((b.remember == true) != h.rememberLayout) { h.setSetting("Layout","RememberLayout",h.rememberLayout ? "1" : "0"); }
         if((b.partmenu == true) != h.partMenu) { h.setSetting("Layout","PartMenu",h.partMenu ? "1" : "0"); }
         if((b.notice == true) != h.showConflict) { h.setSetting("Notices","ShowConflictNotice",h.showConflict ? "1" : "0"); }
         if((b.probeui == true) != h.probeOverlay) { h.setSetting("Debug","ProbeOverlay",h.probeOverlay ? "1" : "0"); }
         if((b.matchfont == true) != h.matchHorizon) { h.setSetting("Style","MatchHorizonFont",h.matchHorizon ? "1" : "0"); }
         if(String(b.font) != h.shipFont) { h.setSetting("Style","Font",h.shipFont); }
         if(String(b.keyhide) != h.keyHide) { h.setSetting("Keys","HideAll",h.keyHide); }
         if(String(b.keyfind) != h.keyFind) { h.setSetting("Keys","Find",h.keyFind); }
         if(String(b.keyassign) != h.keyAssign) { h.setSetting("Keys","Assign",h.keyAssign); }
         var i:int = 0;
         while(i < PANEL_ROWS.length)
         {
            var id:String = String(PANEL_ROWS[i][0]);
            var wasOpen:Boolean = b.open[id] == true;
            var isOpen:Boolean = h.collapsed[id] != true;
            if(wasOpen != isOpen) { h.setSetting("Panels",id,isOpen ? "1" : "0"); }
            i++;
         }
         i = 0;
         while(i < HorizonShipBuilder.SUBPANELS.length)
         {
            var sub:String = String(HorizonShipBuilder.SUBPANELS[i]);
            if((b.open[sub] == true) != (h.collapsed[sub] != true)) { h.setSetting("Panels",sub,h.collapsed[sub] != true ? "1" : "0"); }
            i++;
         }
         this.commitColumns(b);
         if(this.resetPending) { h.clearLayoutSaved(); }
         h.saveSettings();
         this.before = this.snapshot();
         this.resetPending = false;
         h.note("SETTINGS save");
      }

      private function commitColumns(param1:Object):void
      {
         var h:HorizonShipBuilder = this.hsb;
         var seen:Object = {};
         var key:String;
         for(key in param1.cols)
         {
            seen[key] = true;
            var now:String = h.columnSets[key] == null ? "" : String(h.columnSets[key]);
            if(now != String(param1.cols[key])) { h.setSetting("Columns",key,now); }
         }
         for(key in h.columnSets)
         {
            if(seen[key] == true) { continue; }
            h.setSetting("Columns",key,String(h.columnSets[key]));
         }
      }

      // Purpose: put back the open snapshot. No SET line is queued.
      private function revert():void
      {
         var b:Object = this.before;
         var h:HorizonShipBuilder = this.hsb;
         h.accent = int(b.accent);
         h.accentHex = String(b.hex);
         h.follow = b.follow == true;
         h.opacity = Number(b.opacity);
         h.compact = b.compact == true;
         this.restoreFields(h.cardCompact,b.cardCompact);
         if(h.syncCompactCache != null) { h.syncCompactCache(); }
         h.margin = int(b.margin);
         h.browserWidth = int(b.browserw);
         h.browserHeight = int(b.browserh);
         h.uiScale = Number(b.scale);
         h.density = String(b.density);
         h.groupMode = String(b.bymaker);
         h.rememberLayout = b.remember == true;
         h.partMenu = b.partmenu == true;
         h.showConflict = b.notice == true;
         h.setProbeOverlay(b.probeui == true);
         h.matchHorizon = b.matchfont == true;
         h.shipFont = String(b.font);
         h.applyFont();
         h.keyHide = String(b.keyhide);
         h.keyFind = String(b.keyfind);
         h.keyAssign = String(b.keyassign);
         h.noteKeys();
         var i:int = 0;
         while(i < PANEL_ROWS.length)
         {
            var id:String = String(PANEL_ROWS[i][0]);
            this.setPanel(id,b.open[id] == true);
            h.startOpen[id] = b.start[id] != false;
            i++;
         }
         i = 0;
         while(i < HorizonShipBuilder.SUBPANELS.length)
         {
            var sub:String = String(HorizonShipBuilder.SUBPANELS[i]);
            if(b.open[sub] == true) { delete h.collapsed[sub]; }
            else { h.collapsed[sub] = true; }
            i++;
         }
         this.restoreFields(h.columnSets,b.cols);
         this.restoreFields(h.lay,b.lay);
         h.barDx = Number(b.barDx);
         h.barDy = Number(b.barDy);
         this.resetPending = false;
         this.scaleX = h.uiScale;
         this.scaleY = h.uiScale;
         h.restyle();
         if(h.browser != null) { h.browser.afterPills(); }
         h.place();
         h.note("SETTINGS undo");
      }

      // Purpose: put one default into memory. OK is what writes the ini.
      // Inputs: section, key, default text from the reset list. Outputs: the matching field.
      private function applyDefault(param1:String, param2:String, param3:String):void
      {
         var h:HorizonShipBuilder = this.hsb;
         if(param2 == "AccentColor") { h.accent = int(param3); h.follow = false; }
         else if(param2 == "AccentHex") { h.accentHex = param3; }
         else if(param2 == "CardOpacity") { h.opacity = Number(param3); }
         else if(param2 == "Compact") { h.compact = param3 == "1"; }
         else if(HorizonShipBuilder.compactCardKey(param2).length > 0)
         {
            if(h.cardCompact == null) { h.cardCompact = {}; }
            h.cardCompact[HorizonShipBuilder.compactCardKey(param2)] = int(param3);
         }
         else if(param2 == "ScreenMargin") { h.margin = int(param3); }
         else if(param2 == "BrowserWidth") { h.browserWidth = int(param3); }
         else if(param2 == "BrowserHeight") { h.browserHeight = int(param3); }
         else if(param2 == "UiScale")
         {
            h.uiScale = Number(param3);
            this.scaleX = h.uiScale;
            this.scaleY = h.uiScale;
         }
         else if(param2 == "Density") { h.density = param3; }
         else if(param2 == "GroupByMaker") { h.groupMode = param3; }
         else if(param2 == "RememberLayout") { h.rememberLayout = param3 != "0"; }
         else if(param2 == "PartMenu") { h.partMenu = param3 != "0"; }
         else if(param2 == "ShowConflictNotice") { h.showConflict = param3 != "0"; }
         else if(param2 == "ProbeOverlay") { h.setProbeOverlay(param3 == "1"); }
         else if(param2 == "MatchHorizonFont") { h.matchHorizon = param3 != "0"; }
         else if(param2 == "Font") { h.shipFont = param3; h.applyFont(); }
         else if(param2 == "HideAll") { h.keyHide = param3; }
         else if(param2 == "Find") { h.keyFind = param3; }
         else if(param2 == "Assign") { h.keyAssign = param3; }
         if(param1 == "Keys") { h.noteKeys(); }
      }

      private function askReset():void
      {
         var self:HsbSettings = this;
         HsbDialog.confirm(this.kit,this.hsb,"Reset all settings?","",["Accent, layout, panels, keys and column sets go back to the defaults.","Your pills are kept."],"Reset",function(param1:Boolean):void
         {
            if(param1) { self.resetAll(); self.paint(); }
         });
      }

      // Defaults match HorizonShipBuilder.default.ini. The file is written on OK, not here.
      // The pairs are the whitelist defaults; applyDefault only changes memory.
      private function resetAll():void
      {
         var pairs:Array = [["Style","AccentColor","9"],["Style","AccentHex",""],["Style","CardOpacity","1.00"],["Style","Compact","0"],["Style","MatchHorizonFont","1"],["Style","Font","Exo2"],["Panels","PowerCompact","-1"],["Panels","ModuleCompact","-1"],["Panels","CreditsCompact","-1"],["Panels","StatsCompact","-1"],["Panels","BrowserCompact","-1"],["Layout","ScreenMargin","34"],["Layout","BrowserWidth","0"],["Layout","BrowserHeight","0"],["Layout","UiScale","1.00"],["Layout","Density","compact"],["Layout","GroupByMaker","both"],["Layout","RememberLayout","1"],["Layout","PartMenu","1"],["Notices","ShowConflictNotice","1"],["Debug","ProbeOverlay","0"],["Keys","HideAll","H"],["Keys","Find","/"],["Keys","Assign","N"]];
         var h:HorizonShipBuilder = this.hsb;
         var p:int = 0;
         while(p < pairs.length)
         {
            this.applyDefault(String(pairs[p][0]),String(pairs[p][1]),String(pairs[p][2]));
            p++;
         }
         var i:int = 0;
         while(i < PANEL_ROWS.length)
         {
            var id:String = String(PANEL_ROWS[i][0]);
            if(h.collapsed[id] == true) { delete h.collapsed[id]; }
            h.startOpen[id] = true;
            i++;
         }
         // The parts window is not a starts-open row. Reset still opens it for this visit.
         if(h.collapsed["Browser"] == true) { delete h.collapsed["Browser"]; }
         i = 0;
         while(i < HorizonShipBuilder.SUBPANELS.length)
         {
            delete h.collapsed[String(HorizonShipBuilder.SUBPANELS[i])];
            i++;
         }
         this.restoreFields(h.columnSets,{});
         this.restoreFields(h.lay,{});
         h.barDx = 0;
         h.barDy = 0;
         this.resetPending = true;
         this.scaleX = 1;
         this.scaleY = 1;
         if(h.syncCompactCache != null) { h.syncCompactCache(); }
         h.restyle();
         if(h.browser != null) { h.browser.afterPills(); }
         h.place();
         h.note("SETTINGS reset");
      }

      // Purpose: rows whose name or description contains the query. Empty finds nothing.
      // Inputs: the typed text. Outputs: findHits, reused. No file is opened.
      private function fillHits():void
      {
         this.findHits.length = 0;
         var q:String = this.findText.toLowerCase();
         if(q.length == 0) { return; }
         var i:int = 0;
         while(i < ROWS.length)
         {
            var name:String = String(ROWS[i].n).toLowerCase();
            var desc:String = String(ROWS[i].d).toLowerCase();
            if(name.indexOf(q) >= 0 || desc.indexOf(q) >= 0) { this.findHits.push(ROWS[i]); }
            i++;
         }
      }

      private function goRow(param1:Object):void
      {
         var i:int = 0;
         while(i < PAGES.length)
         {
            if(String(PAGES[i].id) == String(param1.p))
            {
               this.tab = int(PAGES[i].tab);
               this.page = i;
            }
            i++;
         }
         var n:int = 0;
         i = 0;
         while(i < ROWS.length)
         {
            if(String(ROWS[i].p) == String(param1.p))
            {
               if(ROWS[i] == param1) { this.selKind = "row"; this.selAt = n; break; }
               n++;
            }
            i++;
         }
         this.scroll = 0;
         // A page can be taller than the list (PANELS has two sections), so the row is scrolled to.
         this.keepFocusVisible();
      }

      private function startFind():void
      {
         if(this.editing.length > 0 && this.editing != "find") { return; }
         this.findOn = true;
         this.findText = "";
         this.findHi = 0;
         this.editing = "find";
         this.hsb.beginText(this);
      }

      private function stopFind():void
      {
         this.findOn = false;
         this.findText = "";
         if(this.editing == "find") { this.stopEditing(); }
      }

      private function jumpFind():void
      {
         this.fillHits();
         if(this.findHits.length == 0) { return; }
         if(this.findHi < 0 || this.findHi >= this.findHits.length) { this.findHi = 0; }
         this.goRow(this.findHits[this.findHi]);
         this.stopFind();
      }

      private function stopEditing():void
      {
         this.editing = "";
         this.editText = "";
         this.hsb.endText(this);
      }

      override internal function onWheel(param1:Number, param2:Number, param3:Number):void
      {
         var well:Number = this.winH - this.px(46) - 8 - this.bodyTop();
         var max:Number = Math.max(0,this.contentH() - well);
         var next:Number = HorizonShipBuilder.clampNum(this.scroll - param1 * this.px(42),0,max,0);
         if(next == this.scroll) { return; }
         this.scroll = next;
         this.paint();
      }

      override internal function onPress(param1:Object, param2:Number, param3:Number):Boolean
      {
         if(param1 == null || String(param1.id) != "opacity") { return false; }
         this.dragging = true;
         this.onMove(param2,param3);
         return true;
      }

      override internal function onMove(param1:Number, param2:Number):void
      {
         if(!this.dragging || this.trackW <= 0) { return; }
         var frac:Number = HorizonShipBuilder.clampNum((this.localX(param1) - this.trackX) / this.trackW,0,1,1);
         this.setOpacity(OPACITY_MIN + frac * (1 - OPACITY_MIN));
         this.paint();
      }

      override internal function onRelease(param1:Number, param2:Number):void
      {
         this.dragging = false;
      }

      override internal function onChar(param1:int):void
      {
         if(this.editing.length == 0 || param1 < 32 || param1 > 126) { return; }
         if(this.editing == "find")
         {
            // Slash is part of the query. It opens search only while this field is closed.
            if(this.findText.length >= 24) { return; }
            this.findText += String.fromCharCode(param1);
            this.findHi = 0;
            this.paint();
            return;
         }
         var c:String = String.fromCharCode(param1).toUpperCase();
         if(this.editing == "hex")
         {
            if(this.editText.length >= 6 || "0123456789ABCDEF".indexOf(c) < 0) { return; }
            this.editText += c;
            this.paint();
            return;
         }
         if(BINDABLE.indexOf(c) < 0) { return; }
         var key:String = this.editing;
         this.stopEditing();
         this.setKey(key,c);
         this.paint();
      }

      override internal function onKey(param1:String):Boolean
      {
         if(this.editing.length > 0)
         {
            if(this.editing == "find")
            {
               if(param1 == "cancel") { this.stopFind(); this.paint(); return true; }
               if(param1 == "up" || param1 == "down")
               {
                  this.fillHits();
                  var n:int = this.findHits.length;
                  if(n > 0) { this.findHi = (this.findHi + (param1 == "down" ? 1 : -1) + n) % n; }
                  this.paint();
                  return true;
               }
               if(param1 == "ok") { this.jumpFind(); this.paint(); return true; }
               return true;
            }
            if(param1 == "cancel")
            {
               this.stopEditing();
               this.paint();
               return true;
            }
            if(this.editing == "hex")
            {
               if(param1 == "bksp") { this.editText = this.editText.substring(0,Math.max(0,this.editText.length - 1)); }
               else if(param1 == "ok")
               {
                  var text:String = this.editText;
                  this.stopEditing();
                  if(HsbKit.parseHex(text) >= 0) { this.setAccent(13,text); }
               }
               this.paint();
               return true;
            }
            if(param1 == "del" || param1 == "bksp")
            {
               var key:String = this.editing;
               this.stopEditing();
               this.setKey(key,"0");
               this.paint();
            }
            return true;
         }
         if(param1 == "find" || param1 == "y") { this.startFind(); this.paint(); return true; }
         if(param1 == "cancel") { return false; }
         if(param1 == "ok" || param1 == "x")
         {
            // Enter, A and X run the focused button. The parent does not act on a false return.
            if(this.selKind == "cancel") { this.hsb.closePop(this,false); return true; }
            if(this.selKind == "ok") { this.hsb.closePop(this,true); return true; }
            this.activate();
            this.paint();
            return true;
         }
         if(param1 == "tab" || param1 == "tabprev")
         {
            this.showTab(this.tab + (param1 == "tab" ? 1 : -1));
            return true;
         }
         if(param1 == "up" || param1 == "down")
         {
            this.moveSel(param1 == "down" ? 1 : -1);
            this.paint();
            return true;
         }
         if(param1 == "left" || param1 == "right")
         {
            this.changeRow(param1 == "right" ? 1 : -1);
            this.paint();
            return true;
         }
         return false;
      }

      override internal function onAct(param1:String, param2:*):void
      {
         var h:HorizonShipBuilder = this.hsb;
         switch(param1)
         {
            case "ok":
               h.closePop(this,true);
               return;
            case "cancel":
               h.closePop(this,false);
               return;
            case "settab": this.showTab(int(param2)); break;
            case "side":
               this.selKind = "side";
               this.selAt = int(param2);
               this.page = this.sidePage(this.selAt);
               this.scroll = 0;
               break;
            case "row":
               this.selKind = "row";
               this.selAt = int(param2);
               this.activate();
               break;
            case "swatch": this.setAccent(int(param2),""); break;
            case "drop":
               this.selectRowFor(String(param2));
               this.openDrop(String(param2));
               break;
            case "compact": this.flip("compact"); break;
            case "findbox": this.startFind(); break;
            case "fhit":
               this.findHi = int(param2);
               this.jumpFind();
               break;
            case "hex":
               this.editing = "hex";
               this.editText = "";
               h.beginText(this);
               break;
            case "key":
               this.editing = String(param2);
               this.editText = "";
               h.beginText(this);
               break;
            case "opacity": break;
            case "arrange":
               h.closePop(this,true);
               h.openArrange();
               return;
            case "assignparts":
               HsbBulk.open(this.kit,h);
               return;
            case "reset":
               this.askReset();
               return;
         }
         this.paint();
      }

      // Purpose: the keyboard ring for buttons and fields only. Sidebar and list
      //    rows show focus with their own fill, so a ring there was a second
      //    highlight. Dependencies: HsbBox.drawFocus.
      // Author: Moragar. Last modified: 2026-12-07.
      override internal function drawFocus():void
      {
         if(this.selKind == "side" || this.selKind == "row")
         {
            this.clearRing();
            return;
         }
         super.drawFocus();
      }

      override internal function onClose(param1:Boolean):void
      {
         if(this.editing.length > 0) { this.stopEditing(); }
         if(param1) { this.commit(); }
         else { this.revert(); }
         this.hsb.note("SETTINGS closed");
      }
   }
}
