package
{
   import Shared.AS3.Data.BSUIDataManager;
   import Shared.AS3.Events.CustomEvent;
   import Shared.GlobalFunc;
   import flash.display.DisplayObject;
   import flash.display.DisplayObjectContainer;
   import flash.display.MovieClip;
   import flash.display.InteractiveObject;
   import flash.display.Graphics;
   import flash.display.Sprite;
   import flash.display.Stage;
   import flash.events.Event;
   import flash.events.EventDispatcher;
   import flash.events.MouseEvent;
   import flash.geom.Point;
   import flash.text.Font;
   import flash.text.TextField;
   import flash.text.TextFieldType;
   import flash.text.TextFormat;
   import flash.utils.getDefinitionByName;
   import flash.utils.getTimer;
   import flash.utils.getQualifiedClassName;

   // Purpose: Horizon Ship Builder 0.2. Draws the whole builder interface from the approved gold
   //    mockups and drives the game's own builder underneath it. The vanilla panels stay alive at
   //    alpha 0 so their data, focus, controller routing and engine events keep working.
   // Inputs: the vanilla menu object (host); game data feeds through BSUIDataManager; pointer,
   //    wheel, key and character tokens fed by HorizonShipBuilder.dll (feed); settings from the
   //    DLL (apply); file replies (files); controller events through wantsEvent.
   // Outputs: game events (BSUIDataManager.dispatchEvent); log, state, hot-rectangle and
   //    setting lines for the DLL (takeLines); file requests (takeFiles). The movie calls
   //    hsbDll when a panel is drawn, a file is requested, or the log must be written.
   //    It does not call the plugin on an idle frame.
   // Dependencies: the vanilla SpaceshipEditorMenu document class (spliced, see
   //    document_splice.as), HsbKit, HsbBox, HsbBrowser, HsbSettings, HsbPillModel, HsbPillEditor,
   //    HsbPillImport, HsbDialog, HsbColors, HsbFlight, HsbArrange, HsbJson, HsbHangar,
   //    HsbUpgrade, HsbRename, HorizonShipBuilderProbe (debug only).
   // Why the pointer comes from the DLL: in-game logs (p5) showed presses over the ship view go
   //    to the editor before Scaleform, so Scaleform CLICK never fired on Horizon controls. The
   //    DLL feeds every pointer event and swallows the ones over the rectangles we publish.
   // Author: Moragar. Last modified: 2026-12-12.
   public class HorizonShipBuilder extends Sprite
   {
      internal static const VERSION:String = "0.2.0.0";
      internal static const ACCENTS:Array = [0x3FD0E0,0x4FD1B8,0xF2B45F,0xB59CF2,0xA8E86F,0xE8F2F5,0xF2839F,0xF28A4F,0x6FB0F2,0xE8C547,0x9FF2D0,0x3E6478,0x1E4A8C];
      internal static const PANELS:Array = ["Power","Module","Credits","Browser","Stats","Hints","Cluster"];
      // The parts window's header sub-panels that fold on their own: Categories, Search
      // and Pills. Their state is kept with the panels' (collapsed, [Panels] in the
      // player file), under these ids; the plugin's CanonPanelId lists the same names.
      internal static const FOLD_CATEGORIES:String = "BrowserCategories";
      internal static const FOLD_SEARCH:String = "BrowserSearch";
      internal static const FOLD_PILLS:String = "BrowserPills";
      internal static const SUBPANELS:Array = [FOLD_CATEGORIES,FOLD_SEARCH,FOLD_PILLS];
      // Mapped names. They are not embedded in this movie. A non-empty enumerateFonts
      // list is never allowed to fall through to one of them.
      private static const FACES:Array = ["$NB_Grotesk_Semibold","$MAIN_Font_Bold","$MAIN_Font"];
      private static const NO_FACE:String = "$Horizon_NoSuchFace_x";
      // Body prefers faces this movie embeds (SpaceshipEditorMenu DOMFontItem font=),
      // then faces other loaded movies listed. Bold prefers a listed face whose
      // fontStyle contains "bold" (bold or boldItalic), in this order.
      private static const BODY_FACES:Array = ["NB Grotesk R Semibold","NB Architekt","NB Architekt Light","Roboto Regular","Exo 2 Regular"];
      private static const BOLD_FACES:Array = ["NB Grotesk R Bold","Roboto Bold","Exo 2 Bold"];
      // Private-test strip. Names are fontName values from the in-game list, this
      // movie's DOMFontItem font=, or fonts_en linkageClassName. Short tags are
      // what the label draws; the log line carries the full name.
      private static const PROBE_FACES:Array = ["Roboto Regular","NB Architekt","Exo 2 Regular","Arial","$NB_Grotesk_Semibold","$MAIN_Font","$MAIN_Font_Bold","$NB_Grotesk_Bold","NB Grotesk R Semibold","NB Architekt Light","NB Grotesk R Bold","ArialMT",""];
      private static const PROBE_TAGS:Array = ["RobotoR","Architekt","Exo2R","Arial","$Semi","$Main","$MainB","$Bold","NBSemi","ArchLt","NBBold","ArialMT","empty"];
      // Letters and digits a label can use. A face that only baked the timeline's own
      // words fails this, which a W-versus-i width check does not.
      private static const GLYPH_PROBE:String = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789";
      // Vanilla clips each Horizon panel stands in for.
      private static const COVERS:Object = {
         "Power":["PowerAllocation_mc","ReactorStats_mc","EquipmentStat_mc"],
         "Module":["ModuleInfoCard_mc"],
         "Credits":["CostSummary_mc"],
         "Browser":["ModulePalette_mc"],
         "Stats":["ShipStatsFooter_mc","StatFooterBar_mc"],
         "Hints":["ButtonBar_mc"],
         "Colors":["ColorPicker_mc"],
         "Flight":["FlightCheck_mc"],
         "Hangar":["HangarInfoPanel_mc"],
         "Upgrade":["SystemUpgrade_mc"],
         "Rename":["ShipRename_mc"],
         "Exit":["ExitConfirmation_mc"]
      };
      private static const LOG_CAP:int = 200;
      // Private font strip height: two probe rows, then one row of clone cells.
      private static const FONT_STRIP_H:Number = 58;
      // Off for good: no build draws the sample strip (see fontProbe).
      private static const FONT_STRIP_BUILT:Boolean = false;
      // Private clone cells (FontStrip=1 only): each asks for the vanilla face a different way.
      private static const CLONE_KINDS:Array = ["c1","c2","c3","c3n","c3g","c4","c5","exo","lbl"];

      // The field-report row of the strip's lbl cell (FontStrip=1); not a panel field.
      private static const STRIP_FIELD_ROW:String = "FONT field kind=lbl ";
      // Paints to wait for a parented custom field before the one-shot FONT field report stops.
      private static const FIELD_TRIES:int = 20;
      // A cancel or accept can arrive both as a DLL key token and as the game's own event.
      private static const DOUBLE_FRAMES:int = 6;
      // Event-driven refresh. After a game feed, a plugin call or input, adapt() and the panel
      // ticks run for SETTLE_FRAMES frames, then the ENTER_FRAME listener is removed. A deadline
      // (hover dwell, typing pause, color tab wait, font retry) keeps it until that time, never
      // longer than SETTLE_CAP_MS after it was armed. With the menu idle no listener is attached.
      private static const SETTLE_FRAMES:int = 3;
      internal static const SETTLE_CAP_MS:int = 4000;
      // Characters, not bytes. The plugin clips UTF-8 to this many code points.
      internal static const MAKER_NAME_CAP:int = 64;
      // The two font retries, by time since the builder opened (were frames 30 and 120 at 60 fps).
      private static const FACE_RETRY_A_MS:int = 500;
      private static const FACE_RETRY_B_MS:int = 2000;
      // Frames after a Horizon text field lets go of the keyboard in which the game's own
      // Accept, Enter, Cancel or Escape still belongs to that field: Enter or Esc arrives both
      // as a DLL key token (which ends typing) and as the game's event, in either order, and the
      // event must not reach the vanilla menu (it closes the parts palette).
      internal static const TEXT_GRACE:int = 20;
      // How long after a text field ends a palette the game closes is still logged (frames).
      internal static const PALETTE_WATCH:int = 60;
      // The sheet behind popups and text fields: clear to the eye, still a hit for the engine.
      internal static const SCRIM_ALPHA:Number = 0.01;
      private static const FILE_QUEUE_MAX:int = 64;
      // A shared file's name and up to eight numbered ones ("name 2" to "name 9"); see writeShare.
      internal static const SHARE_TRIES:int = 9;
      // The stats and hints bars' heights before HsbKit.u, and the gap place() leaves between
      // them (mockup 1: 96, 43 and 11 px). HsbBrowser.fitHeight reads them to end the browser
      // 10 px above the hints, as the mockup does (883 and 893).
      internal static const STATS_HEIGHT:Number = 96;
      internal static const STATS_HEIGHT_COMPACT:Number = 54;
      internal static const STAT_TITLE_SIZE_COMPACT:int = 13;
      internal static const STAT_VALUE_SIZE_COMPACT:int = 16;
      internal static const COMPACT_CARDS:Array = ["Power","Module","Credits","Stats","Browser"];
      // The stats bar's titles and values (v7: larger, both centered in each column). The
      // value steps down to fit a narrow column, never below STAT_VALUE_MIN.
      internal static const STAT_TITLE_SIZE:int = 14;
      internal static const STAT_VALUE_SIZE:int = 24;
      internal static const STAT_VALUE_MIN:int = 16;
      internal static const HINTS_HEIGHT:Number = 43;
      internal static const BAR_GAP:Number = 11;
      private var host:Object;
      internal var kit:HsbKit;
      private var lines:Array;
      private var dllReady:Boolean = false;
      private var callbackLive:Boolean = false;
      private var callbackHeld:Boolean = false;
      private var exchanging:Boolean = false;
      private var exchangeAgain:Boolean = false;
      private var fileOut:Array;
      private var fileWait:Object;
      private var fileSeq:int;
      private var probe:HorizonShipBuilderProbe;
      // Debug ProbeOverlay: the probe's panel is shown only when this is on.
      internal var probeOverlay:Boolean = false;
      // Settle state: whether the ENTER_FRAME listener is attached, frames left, the deadline in
      // getTimer() milliseconds, when it was attached, and the stage it was attached to.
      private var settleOn:Boolean = false;
      private var settleLeft:int = 0;
      private var holdUntil:int = 0;
      private var settleStart:int = 0;
      private var settleStage:Stage = null;
      private var pumps:int = 0;
      // Popups asked for and not yet built (later): each is built and opened on the next
      // settle frame, never inside the plugin call that asked for it.
      private var dueLater:Array = [];
      // True from the frame's popup requests until that frame's paints are done (trail).
      private var trailFrame:Boolean = false;
      // How many times one frame takes the list again for a popup whose opening asked
      // for another (a menu pick that opens a panel).
      private static const LATER_ROUNDS:int = 4;
      // Selected Module card: the extra space, in pixels, between the module's title
      // lines (its name and the maker line under it) and the ASSIGN button.
      private static const CARD_ASSIGN_GAP:Number = 10;
      private var openAt:int = 0;
      private var faceRetryA:Boolean = false;
      private var faceRetryB:Boolean = false;
      private var adaptNoted:Boolean = false;
      private var faceTries:int;
      private var facePick:String;
      private var debugOn:Boolean;

      // probe=1 diagnostics, for the other parts of the builder.
      internal function get debugging():Boolean { return this.debugOn; }

      internal var accent:int = 9;
      internal var accentHex:String = "";
      internal var follow:Boolean = false;
      internal var coreFound:Boolean = false;
      internal var coreAccent:int = -1;
      internal var coreHex:String = "";
      internal var opacity:Number = 1;
      // Style/Compact (global default off) and per-card overrides (-1 = Global, 0 = Normal, 1 = Compact).
      internal var compact:Boolean = false;
      internal var cardCompact:Object = {"Power":-1,"Module":-1,"Credits":-1,"Stats":-1,"Browser":-1};
      private var compactResolved:Object = {"Power":false,"Module":false,"Credits":false,"Stats":false,"Browser":false};
      internal var margin:int = 34;
      // 0 uses the built-in parts-browser width. A saved width is in card pixels.
      internal var browserWidth:int = 0;
      // The parts window's height from Settings (Layout/BrowserHeight): 0 is the
      // built-in height, else HsbBrowser.BUILT_H to MAX_H. HsbBrowser.fitHeight keeps
      // it above the prompt bar.
      internal var browserHeight:int = 0;
      // Whether the Stats bar was folded when the parts window's height was last
      // settled (paintDirty). The window's room depends on that fold.
      private var statsFoldSeen:Boolean = false;
      internal var uiScale:Number = 1;
      internal var density:String = "compact";
      // off, maker, type, or both. Saved as Layout/GroupByMaker. 0 and 1 still mean off and maker.
      internal var groupMode:String = "both";
      // Why pill changes cannot be saved this session ("" when they can); see onProfile.
      internal var pillsLock:String = "loading";
      // The menu open clears a profile reply that arrived before the folder was known.
      // apply() asks once more while the lock is still "loading".
      private var profileRetried:Boolean = false;
      // The plugin answered the latest pill save with a failure (no backup copy, or the file
      // could not be written). Saving stays open: every save writes every pill, so the next
      // change tries again and a save that succeeds clears this.
      private var pillsSaveFailed:Boolean = false;
      // Counts pill saves. Only the latest one's reply sets or clears pillsSaveFailed: with its
      // queue full the plugin refuses a request at once, ahead of older ones still queued.
      private var pillsSaveSeq:int = 0;
      // A save was refused while the profile was loading or the damaged profile was being set
      // aside; it runs once saving opens on the pills on screen.
      private var pillsWaiting:Boolean = false;
      // A profile loaded over pill changes made while it was loading, so they were not kept.
      private var pillsDropped:Boolean = false;
      // The damaged profile was set aside this visit, so the starter pills are shown.
      private var pillsSetAside:Boolean = false;
      // The profile was empty or blank (only spaces, tabs and line ends), so the starter pills
      // are shown.
      private var pillsEmpty:Boolean = false;
      // This visit started without a loaded profile (none, an empty one, or one set aside), so
      // the plugin keeps ShipBuilderPills.bak as it was: it may hold an older list than the last
      // save.
      internal var pillsBakKept:Boolean = false;
      internal var rememberLayout:Boolean = true;
      // Layout/PartMenu: a press or Accept on a part of the parts list opens the part
      // menu (Place part, Assign, Reset part) instead of placing the part at once.
      // On unless the player turned it off in Settings (LIST).
      internal var partMenu:Boolean = true;
      internal var startOpen:Object;
      internal var autoFlight:Boolean = true;
      internal var columnSets:Object;
      private var catPinSlots:Array = null;
      // ALL CATEGORIES pins: up to 4 category names in pin order, from [Categories] Pin1..Pin4.
      internal var catPins:Array = [];
      internal var keyHide:String = "H";
      internal var keyFind:String = "/";
      // Keys/Assign: the keyboard key that opens Assign for the part the Selected
      // Module card shows (the ASSIGN prompt on the bottom bar). "0" is off.
      internal var keyAssign:String = "N";
      // Keys/AssignPad: the controller's road to the same prompt. "auto" takes the
      // first user event of PAD_ASSIGN_EVENTS that has a button the game's control
      // map gives to nothing else in the builder, "0" is off, any other value is a
      // user event name the player chose. padAssignEvent is the event in use now ("" for none) and
      // padAssignButton the control map's name of its button ("" when the map names
      // none that is the event's alone).
      internal var padAssign:String = "auto";
      internal var padAssignEvent:String = "";
      internal var padAssignButton:String = "";
      // The game's generic controller events tried for "auto". Select is the View
      // button: in the builder the game's control map lists it under its own name
      // with a button no builder action uses, and a probe log showed its press
      // reaching this menu under that name. The stick clicks and the triggers are
      // left out: the left trigger is the game's Options here, and no log has shown
      // a press of the others reaching the menu under its own name. A player can
      // still name one with Keys/AssignPad.
      private static const PAD_ASSIGN_EVENTS:Array = ["Select"];
      // The game's control map lists every input context of the game, not only the
      // ones it runs while the ship builder is up: a probe log had the View button
      // on Select in VirtualController and on a gameplay action in MainGameplay.
      // What is bound outside the builder cannot act here, so only these contexts
      // are asked whether a button or a key is taken (builderRow): the builder's
      // own, by the start of their names, and the two the game runs under every
      // menu. Compared without case, as the game's own prompt code does.
      private static const BUILDER_CONTEXT_STEMS:Array = ["ShipBuilder","SpaceshipEditor"];
      private static const BUILDER_CONTEXTS:Array = ["BasicMenuNav","VirtualController"];
      // Why padButton last found no button: "unlisted", or "shared:<event>".
      private var padWhy:String = "";
      // The last ASSIGN pad line written, so the same answer is logged once.
      private var padAssignNoted:String = "";
      // The last KEYS line written (noteKeys), so the log gets one only on a change.
      private var keysNoted:String = "";
      // True while the Selected Module card shows a part Assign can open for
      // (paintCard). The prompt bar shows ASSIGN then, and its key and button act.
      internal var assignOn:Boolean = false;
      // What the prompt bar last drew for it (paintHints), so the bar is painted
      // again only when the answer changed (paintDirty).
      private var assignDrawn:Boolean = false;
      internal var keyArrange:String = "L";
      internal var showConflict:Boolean = true;
      // Style/MatchHorizonFont, default on. Style/Font is the face used when that is off
      // or Horizon UI is not installed. horizonFace is the mapped name the plugin read
      // once from Horizon UI's ini. The face is chosen on open and on a setting change.
      internal var matchHorizon:Boolean = true;
      internal var shipFont:String = "Exo2";
      internal var horizonFound:Boolean = false;
      internal var horizonFace:String = "";
      // Layout/HangarRestyle: 1 draws the hangar page, anything else leaves it to the game.
      // Off until the plugin's settings say otherwise.
      internal var hangarRestyle:Boolean = false;
      // Why the hangar page is the game's own right now ("" while Horizon draws it, "-"
      // while the page is closed). Logged when it changes.
      private var hangarWhy:String = "-";
      // A hangar card failed to draw: the page stays with the game until the menu closes.
      private var hangarFault:Boolean = false;
      // The sets of field names the hangar feeds have had, for the Probe=1 log: each set is
      // logged once, and at most HANGAR_SHAPE_LINES of them in one session.
      private var hangarShapes:Object;
      private var hangarShapeCount:int = 0;
      // Why the Upgrade Ship screen's system strip is the game's own right now ("" while
      // Horizon draws it, "-" while the game does not show it). Logged when it changes.
      private var upgradeWhy:String = "-";
      // The strip failed to draw: it stays with the game until the menu closes.
      private var upgradeFault:Boolean = false;
      // Why the Rename Ship screen is the game's own right now ("" while Horizon draws it,
      // "-" while the game does not show it). Logged when it changes.
      private var renameWhy:String = "-";
      // The rename card failed to draw: the screen stays with the game until the menu closes.
      private var renameFault:Boolean = false;
      // Why the exit question is the game's own right now ("" while Horizon draws it,
      // "-" while the game does not show it). Logged when it changes.
      private var exitWhy:String = "-";
      // The exit card failed to draw: the question stays with the game until the menu closes.
      private var exitFault:Boolean = false;
      internal var conflict:Boolean = false;
      internal var starFiles:Boolean = false;
      internal var lay:Object;
      internal var barDx:Number = 0;
      internal var barDy:Number = 0;
      private var applied:Boolean;
      private var saveNote:String = "";

      internal var collapsed:Object;
      internal var hideAll:Boolean = false;
      private var bannerGone:Boolean = false;
      private var stoodDown:Boolean = false;

      internal var dPower:Object;
      internal var dStats:Object;
      internal var dCost:Object;
      internal var dModule:Object;
      internal var dVariant:Object;
      internal var dHelp:Array;
      internal var dControls:Array;
      // The device the game says is in use (its uiController): 0 is keyboard and
      // mouse, anything above is a controller (setPad).
      internal var padUi:uint = 0;
      // The game's value for "no device told yet".
      private static const PAD_UNSET:uint = 4294967295;
      // The device the game's menu object last showed (syncPad); PAD_UNSET until seen.
      internal var docUi:uint = PAD_UNSET;
      // How many "event=button" pairs one PADMAP log line carries, and the most lines
      // written for one switch to the controller (notePadMap).
      private static const PADMAP_PER_LINE:int = 10;
      private static const PADMAP_LINES:int = 16;
      internal var dFlight:Object;
      internal var dColorInit:Object;
      internal var dColorSel:Object;
      internal var dStatic:Object;
      internal var dHangar:Object;
      // The hangar page's feeds (the first Ship Services screen); see HsbHangar.
      internal var dShipName:Object;
      internal var dShipCount:Object;
      internal var dShipStats:Object;
      internal var dHangarPower:Object;
      internal var dHangarInfo:Object;
      // The Upgrade Ship screen's list of systems (SystemUpgradeData); see HsbUpgrade.
      internal var dUpgrade:Object;

      private var power:HsbBox;
      private var card:HsbBox;
      private var cluster:HsbBox;
      private var credits:HsbBox;
      private var stats:HsbBox;
      private var hints:HsbBox;
      private var notice:HsbBox;
      internal var browser:HsbBrowser;
      // Index payload that arrived before the browser existed. Applied once when
      // the browser is created. Null means nothing is waiting.
      private var pendingIndex:String = null;
      // Maker-cache notice that arrived before the browser existed. Delivered
      // once when the browser is created. False means nothing is waiting.
      private var pendingMakers:Boolean = false;
      internal var colors:HsbColors;
      internal var flight:HsbFlight;
      internal var hangar:HsbHangar;
      internal var upgrade:HsbUpgrade;
      internal var rename:HsbRename;
      internal var exit:HsbExit;
      // The latest ExitConfirmationData. The card reads the message type from it.
      // The words stay on the game's clip. Never logged.
      internal var dExit:Object;
      internal var pills:HsbPillModel;
      private var layer:Sprite;
      private var popLayer:Sprite;
      private var pops:Array;
      private var arrange:HsbArrange;

      private var vis:Object;
      private var wantVis:Object;
      private var covered:Object;
      private var dirty:Object;
      private var hot:String = "";
      private var stateNoted:Boolean = false;
      private var linesDropped:int = 0;
      private var fontStripOn:Boolean = false;
      private var fontStrip:Sprite;
      private var fontStripH:Number = 0;
      private var cloneCells:Array;
      private var cloneNote:String = "";
      private var fieldsNoted:Boolean = false;
      private var fieldTries:int = 0;
      private var heldEvents:Object;
      private var lastCancel:int = -100;
      private var lastOk:int = -100;
      private var lastTextEnd:int = -100;
      private var lastKey:String = "-";
      private var lastKeyAt:int = -100;
      private var lastPressAt:int = -100;
      private var scrim:Sprite;
      private var scrimKey:String = "";
      // What the cover sheet was last drawn for: recomputed only when it opens or closes, the
      // stage size changes or the UI scale changes, never every frame.
      private var scrimOn:Boolean = false;
      private var scrimW:int = -1;
      private var scrimH:int = -1;
      private var scrimScale:Number = -1;
      private var dragBox:HsbBox;
      private var textOwner:HsbBox;
      private var pointerX:Number = -1;
      private var pointerY:Number = -1;
      private var hoverBox:HsbBox;
      private var leaks:int = 0;

      public function HorizonShipBuilder(param1:Object)
      {
         super();
         this.host = param1;
         this.lines = [];
         this.fileOut = [];
         this.fileWait = {};
         this.fileSeq = 0;
         this.faceTries = 0;
         this.facePick = "0";
         this.linesDropped = 0;
         this.fontStripOn = false;
         this.fontStripH = 0;
         this.cloneCells = [];
         this.cloneNote = "";
         this.fieldsNoted = false;
         this.fieldTries = 0;
         this.debugOn = false;
         // Browser is not a starts-open panel. The parts window opens with the
         // palette, and a fold of it lasts only for this visit.
         this.startOpen = {"Power":true,"Module":true,"Credits":true,"Stats":true,"Hints":true};
         this.columnSets = {};
         this.lay = {};
         this.collapsed = {};
         this.vis = {};
         this.wantVis = {"Power":false,"Module":false,"Credits":false,"Browser":false,"Stats":false,"Hints":false,"Cluster":false,"Colors":false,"Flight":false,"Hangar":false,"Upgrade":false,"Rename":false,"Exit":false};
         this.hangarShapes = {};
         this.covered = {};
         this.dirty = {};
         this.pops = [];
         this.heldEvents = {};
         this.dHelp = [];
         this.dControls = [];
         // Boxes are mouse targets so Scaleform sees Horizon as the topmost entity under the
         // pointer; nothing listens to Scaleform mouse events (the DLL feeds the pointer).
         this.mouseEnabled = false;
         this.mouseChildren = true;
         addEventListener(Event.ADDED_TO_STAGE,this.onStage);
      }

      // Purpose: handshake. The DLL drives this movie only when the reply starts with "0.2".
      // Inputs: none. Outputs: the movie version. Dependencies: none.
      public function ping():String
      {
         return VERSION;
      }

      // Purpose: report the stage size for the DLL's window map log line.
      // Inputs: none. Outputs: "stage=WxH view=x,y,w,h". Dependencies: stage, visibleRect.
      public function stageBox():String
      {
         if(stage == null) { return "stage=0x0"; }
         return "stage=" + stage.stageWidth + "x" + stage.stageHeight + " view=" + this.viewText();
      }

      // Purpose: hand queued lines to the plugin. The first line is always STATE;
      //    HOT follows when the swallowed rectangles changed. A throw while publishing that
      //    state is logged once; the lines already queued still go out.
      // Inputs: none. Outputs: newline-joined lines. Dependencies: exchange, which calls this
      //    only after a panel draws, a file request, or a log sync.
      public function takeLines():String
      {
         try { this.pushState(); }
         catch(err:Error)
         {
            if(!this.stateNoted)
            {
               this.stateNoted = true;
               this.note("INIT err=state " + err.errorID);
            }
         }
         var text:String = this.lines.join("\n");
         this.lines = [];
         this.linesDropped = 0;
         return text;
      }

      // Purpose: hand queued file requests (pill and scheme files) to the DLL.
      // Inputs: none. Outputs: tab-separated request lines; contents escaped (\\ \n \t).
      // Dependencies: the DLL's file job, which only touches the builder's own folders.
      public function takeFiles():String
      {
         var text:String = this.fileOut.join("\n");
         this.fileOut = [];
         return text;
      }

      // Purpose: hand the plugin what changed, then let it hand settings, input and
      //    file replies back. Idle frames do not call this.
      // Inputs: none. Outputs: hsbDll calls. A nested call, from a reply that queues
      //    another file, runs once the outer call returns, and at most three times.
      private function exchange():void
      {
         if(this.exchanging)
         {
            this.exchangeAgain = true;
            return;
         }
         this.exchanging = true;
         var spins:int = 0;
         while(spins < 3)
         {
            this.exchangeAgain = false;
            try { this.exchangeOnce(); }
            catch(err:Error) { this.note("DLL exchange " + err.errorID); }
            if(!this.exchangeAgain) { break; }
            spins++;
         }
         this.exchanging = false;
      }

      private function exchangeOnce():void
      {
         if(this.host == null) { return; }
         var lines:String = this.takeLines();
         // Hold the file requests until the native function accepts them. onStage asks
         // for the pill profile before that function is installed; dropping the request
         // there left saving locked on "loading" for the whole visit.
         var heldFiles:Array = this.fileOut.slice();
         var files:String = this.takeFiles();
         if(lines.length > 0) { this.host.hsbDll("lines", lines); }
         if(files.length > 0)
         {
            this.host.hsbDll("files", files);
            if(!this.callbackLive)
            {
               var back:int = heldFiles.length - 1;
               while(back >= 0)
               {
                  this.fileOut.unshift(heldFiles[back]);
                  back--;
               }
            }
         }
         if(!this.dllReady)
         {
            this.host.hsbDll("ready", this.ping());
            // A missing native function must not count as ready, or the next try never sends it.
            if(this.callbackLive) { this.dllReady = true; }
         }
         else { this.host.hsbDll("drive", this.ping()); }
      }

      // Purpose: receive file replies. Each line is "id<TAB>ok<TAB>payload".
      // Inputs: reply text from the DLL. Outputs: calls the waiting callback.
      // Dependencies: requests queued by fileOp.
      public function files(param1:String):void
      {
         this.settle();
         if(param1 == null || param1.length == 0) { return; }
         var rows:Array = param1.split("\n");
         var i:int = 0;
         while(i < rows.length)
         {
            var parts:Array = String(rows[i]).split("\t");
            if(parts.length >= 2)
            {
               var id:String = String(parts[0]);
               var cb:Function = this.fileWait[id] as Function;
               delete this.fileWait[id];
               if(cb != null)
               {
                  try { cb(String(parts[1]) == "1",parts.length > 2 ? unescapeText(String(parts.slice(2).join("\t"))) : ""); }
                  catch(err:Error) { this.note("FILE reply failed " + err.errorID); }
               }
            }
            i++;
         }
      }

      // Purpose: turn on the debug probe (Probe=1 in the user ini).
      // Inputs: 1 to enable. Outputs: none. The probe's panel stays hidden unless
      //    Debug ProbeOverlay is on (Settings, DEBUG). Dependencies: HorizonShipBuilderProbe.
      public function setDebug(param1:Number):void
      {
         this.settle();
         if(int(param1) != 1) { return; }
         this.debugOn = true;
         this.noteKeys();
         if(this.probe == null)
         {
            this.probe = new HorizonShipBuilderProbe(this.host,true);
            this.host.addChild(this.probe);
         }
         else
         {
            this.probe.enableDebug();
         }
         this.probe.showPanel(this.probeOverlay);
      }

      // Purpose: show or hide the probe's panel. Inputs: true to show. Outputs: the
      //    flag Settings saves as Debug ProbeOverlay; off by default. Logging is not changed.
      // Dependencies: HorizonShipBuilderProbe.showPanel. Author: Moragar. Last modified: 2026-12-07.
      internal function setProbeOverlay(param1:Boolean):void
      {
         this.probeOverlay = param1;
         if(this.probe != null) { this.probe.showPanel(param1); }
      }

      // Purpose: receive settings resolved by the DLL from the user ini. The HUD's two ini files
      //    supply only whether the HUD is installed and its accent (core=, coreaccent=, corehex=).
      // Inputs: key=value lines (see BuildApply in probe.cpp). Unknown keys are kept as layout.
      // Outputs: redraws with the new settings. A line that fails is noted and skipped, so it
      //    never stops the lines after it. If the profile reply was cleared before it arrived,
      //    one PROFILE READ is sent while pills are still loading. Dependencies: onProfile.
      public function apply(param1:String):void
      {
         this.settle();
         this.catPinSlots = null;
         this.catPins = [];
         if(param1 == null) { return; }
         var rows:Array = param1.split("\n");
         var i:int = 0;
         while(i < rows.length)
         {
            var line:String = String(rows[i]);
            var eq:int = line.indexOf("=");
            if(eq > 0)
            {
               try { this.applyKey(line.substring(0,eq),line.substring(eq + 1)); }
               catch(err:Error) { this.note("SETTINGS fault " + err.errorID); }
            }
            i++;
         }
         if(this.accent < 0 || this.accent > 13) { this.accent = 9; }
         if(!this.applied)
         {
            this.applied = true;
            var k:int = 0;
            while(k < PANELS.length)
            {
               var id:String = String(PANELS[k]);
               // The parts window has no starts-open setting. An old Panels/Browser
               // line does not fold it.
               if(id != "Browser" && this.startOpen[id] === false) { this.collapsed[id] = true; }
               k++;
            }
            // The header sub-panels of the parts window start as they were left.
            k = 0;
            while(k < SUBPANELS.length)
            {
               if(this.startOpen[String(SUBPANELS[k])] === false) { this.collapsed[String(SUBPANELS[k])] = true; }
               k++;
            }
            this.note("SETTINGS applied scale=" + this.uiScale + " density=" + this.density + " maker=" + this.groupMode);
         }
         this.applyFont();
         this.restyle();
         if(this.pillsLock == "loading" && !this.profileRetried)
         {
            this.profileRetried = true;
            this.fileOp("PROFILE",["READ"],"",this.onProfile);
         }
      }

      // Purpose: receive the DLL's input tokens for this frame.
      // Inputs: lines "M D|U|M x y eaten", "W steps x y eaten", "K token", "C code".
      // Outputs: drives Horizon controls. The plugin calls this from its window procedure,
      //    between the movie's frames, so a control that opens a popup, a panel or a dialog
      //    only asks for it here (later); it is built on the next settle frame.
      // Dependencies: HOT rectangles published by pushState; later.
      // Author: Moragar. Last modified: 2026-12-10.
      public function feed(param1:String):void
      {
         this.settle();
         if(param1 == null || param1.length == 0) { return; }
         var rows:Array = param1.split("\n");
         var i:int = 0;
         while(i < rows.length)
         {
            // catch(err:*): a throw that is not an Error must not end the frame's feed either.
            try { this.onToken(String(rows[i])); }
            catch(err:*) { this.note("FEED fault " + faultId(err) + " at " + String(rows[i]).substr(0,2)); }
            i++;
         }
      }

      // Purpose: the DLL's reply after it merged SET or ARRANGE lines into the user ini.
      // Inputs: 1 saved, 0 failed. Outputs: a note in the open popup. Dependencies: WriteIniNow.
      public function saved(param1:Number):void
      {
         this.settle();
         this.saveNote = int(param1) == 1 ? "" : "Could not save. Changes last until you close the game.";
         if(int(param1) != 1) { this.note("SAVE failed"); }
         var top:HsbBox = this.topPop();
         if(top is HsbSettings) { (top as HsbSettings).setSaveNote(this.saveNote); }
      }

      // Purpose: take the module index the plugin read when the builder opened.
      // Inputs: the tab-separated payload. Outputs: categories and makers on the browser.
      // Dependencies: HsbBrowser.applyIndex. "F" means the recipe read failed this visit;
      //    the browser then walks the categories once, unless a saved ring was read.
      public function index(param1:String):void
      {
         this.settle();
         // The job tick can finish the index before the movie has built the browser.
         // Hold that payload and apply it when the browser exists, so the class
         // letters are not dropped for the visit.
         if(this.browser != null) { this.browser.applyIndex(param1); }
         else { this.pendingIndex = param1; }
      }

      // Purpose: the plugin's one-shot notice that makers can be asked again.
      // Inputs: none. Outputs: the browser asks again only while makersLate is set.
      // Dependencies: HsbBrowser.makersReady. Held until the browser exists, the
      //    same way a pending index is held.
      public function makers():void
      {
         this.settle();
         if(this.browser != null) { this.browser.makersReady(); }
         else { this.pendingMakers = true; }
      }

      // Purpose: the front of the vanilla ProcessUserEvent chain. While a Horizon popup, dialog,
      //    text field or Arrange is open, every controller or key event is ours, so Esc inside a
      //    dialog never exits the builder. A release whose press we took stays ours after close.
      //    With nothing open, one press is looked at: a Down or Up while the parts list is
      //    up, which the browser may take to walk from the game's rows into the Moved-here
      //    rows under them (HsbBrowser.keyStep), or which already stepped there by another
      //    road (browserStep). Every other press is the game's.
      // Inputs: the event name and whether it is the press. Outputs: true when consumed.
      // Dependencies: the splice calls this before the vanilla chain.
      // Author: Moragar. Last modified: 2026-12-10.
      public function wantsEvent(param1:String, param2:Boolean):Boolean
      {
         this.settle();
         var capture:Boolean = this.capturing();
         if(this.debugOn) { this.note("INPUT ev=" + param1 + " down=" + (param2 ? 1 : 0) + " cap=" + (capture ? 1 : 0) + " text=" + (this.textOwner != null ? 1 : 0) + " sinceText=" + (this.frame() - this.lastTextEnd)); }
         if(param2 && !capture && (param1 == "Down" || param1 == "Up") && this.browserStep(param1 == "Down" ? 1 : -1,false))
         {
            // The press is Horizon's, and so is its release.
            this.heldEvents[param1] = this.frame();
            return true;
         }
         // The controller's Assign button, while the bar shows ASSIGN. The press is
         // Horizon's, and so is its release; at any other time it is the game's.
         if(param2 && !capture && this.assignOn && param1.length > 0 && param1 == this.padAssignEvent && this.hotkeysAllowed())
         {
            this.heldEvents[param1] = this.frame();
            this.note("ASSIGN by=pad");
            this.openAssign();
            return true;
         }
         // Just after a text field ended, its Enter or Esc is still the field's (TEXT_GRACE).
         var open:Boolean = capture || this.textGrace(param1);
         if(param2)
         {
            this.heldEvents[param1] = open ? this.frame() : -1;
            // A popup that is asked for and not built yet takes the press and does nothing.
            if(capture && !this.popDue) { this.padEvent(param1); }
            return open;
         }
         var pressed:int = this.heldEvents[param1] != null ? int(this.heldEvents[param1]) : -1;
         delete this.heldEvents[param1];
         var held:Boolean = pressed >= 0;
         if(!capture) { return held || open; }
         if(!held || this.popDue) { return true; }
         // The same key press may also have arrived as a DLL key token (cancelTop/acceptTop
         // stamp the frame), so a release acts only when nothing acted since its press.
         // A press in the text grace belongs to the field that just ended (inside a popup the
         // capture stays on), so it must not also cancel or accept the popup and drop a draft.
         var late:Boolean = pressed - this.lastTextEnd <= TEXT_GRACE;
         if(param1 == "Escape" || param1 == "Cancel") { if(this.lastCancel < pressed && !late) { this.cancelTop("pad"); } return true; }
         if(param1 == "Accept" || param1 == "Enter") { if(this.lastOk < pressed && !late) { this.acceptTop("pad"); } return true; }
         return true;
      }

      // Purpose: offer a Down or Up step to the parts list while nothing of Horizon's
      //    holds the input. Inputs: 1 for Down, -1 for Up; whether the caller stands in
      //    front of the game's list for this step (HsbBrowser.keyStep). Outputs: true
      //    when the step is Horizon's and the caller keeps it from the game: the
      //    browser took the keys (they now stand on a Moved-here row), or the same
      //    press already stepped by another road a moment ago (HsbBrowser.stepEcho),
      //    as when an Up that gave the keys back also arrives as a stick step.
      // Dependencies: HsbBrowser.stepEcho (one comparison when no step was taken),
      //    HsbBrowser.movedListed (a tab without a Moved-here row ends here),
      //    capturing, hotkeysAllowed (not in the hangar view, the rename screen, a
      //    vanilla text field or while Horizon stands down), HsbBrowser.keyStep. Called
      //    from wantsEvent, wantsStick and the browser's arrow-key listener.
      // Author: Moragar. Last modified: 2026-12-10.
      internal function browserStep(param1:int, param2:Boolean):Boolean
      {
         if(this.browser == null) { return false; }
         if(this.browser.stepEcho(param1)) { return true; }
         // A held window is not the game's list. Every step is Horizon's, so the
         // controller walks the rows on screen. A tab with no Moved-here row and
         // no hold still ends here, before any other question.
         if(this.browser.sessionHeld)
         {
            if(this.capturing() || !this.shown("Browser") || this.folded("Browser") || !this.hotkeysAllowed()) { return false; }
            return this.browser.keyStep(param1,param2);
         }
         if(!this.browser.movedListed || this.capturing() || !this.shown("Browser") || this.folded("Browser") || !this.hotkeysAllowed()) { return false; }
         return this.browser.keyStep(param1,param2);
      }

      // The game's values for a stick step up and down (Shared.BSInputDefines DV_UP, DV_DOWN).
      private static const STICK_UP:uint = 1;
      private static const STICK_DOWN:uint = 3;

      // Purpose: the front of the vanilla OnLeftStickInput chain. While Horizon captures input
      //    the stick must not scroll the hidden palette or Flight Check list behind a popup.
      //    A stick step down on the last game row of the parts list moves the keys to the
      //    Moved-here rows under it, and while they stand there the stick walks those rows.
      //    A step whose press already stepped by another road is kept from the game too,
      //    so the game's list does not move for an Up that just gave the keys back.
      // Inputs: the splice passes the game's own two values: whether this call is a step
      //    (its fourth argument) and the step's direction (its sixth). A splice that
      //    passes nothing still works as before; the stick then takes no part in the
      //    Moved-here rows and the D-pad or the arrow keys are used.
      // Outputs: true when the splice should return before the vanilla body.
      // Dependencies: the splice calls this before the vanilla chain; capturing,
      //    browserStep, HsbBrowser.stickStep. The game calls it for every stick input, so
      //    all but a step up or down returns after one comparison.
      // Author: Moragar. Last modified: 2026-12-10.
      public function wantsStick(param1:Boolean = false, param2:uint = 0):Boolean
      {
         var held:Boolean = this.capturing();
         if(!param1 || (param2 != STICK_DOWN && param2 != STICK_UP)) { return held; }
         if(held)
         {
            if(this.browserKeys() && this.topPop() == null && !this.popDue && !(this.arrange != null && this.arrange.visible) && this.textOwner == null) { this.browser.stickStep(param2 == STICK_DOWN ? 1 : -1); }
            return true;
         }
         // The weapon list still takes the step. Marking repaints the highlight on that step,
         // not on a frame, and the step is not consumed here.
         if(this.flight != null && this.flight.weaponsOn) { this.mark("Flight"); }
         return this.browserStep(param2 == STICK_DOWN ? 1 : -1,true);
      }

      private function onStage(param1:Event):void
      {
         removeEventListener(Event.ADDED_TO_STAGE,this.onStage);
         // The font retries count from here, even when a feed arms a settle during build().
         this.openAt = getTimer();
         this.note("INIT stage begin");
         var url:String = "";
         try { url = String(root.loaderInfo.url); } catch(err:Error) { url = ""; }
         this.note("INIT kit begin");
         try
         {
            this.kit = new HsbKit();
            this.kit.lrg = url.indexOf("_lrg") >= 0;
            this.note("INIT kit end");
         }
         catch(err:Error)
         {
            this.note("INIT err=kit " + this.errText(err));
            this.note("BUILDER " + VERSION + " gold lrg=0 built=0");
            this.exchange();
            return;
         }
         // The font proof is not allowed to stop the builder. A verify failure is thrown
         // at this call, before proveFace's own catch can run, so the catch lives here.
         this.note("INIT face begin");
         try { this.proveFace(); }
         catch(err:Error)
         {
            this.note("FONT err=" + this.errText(err));
            if(this.faceTries < 1) { this.faceTries = 1; }
            var saved:String = "0";
            try { saved = this.proveFaceWidth(); }
            catch(err2:Error)
            {
               this.note("FONT err=width " + this.errText(err2));
               saved = "0";
               this.kit.face = "";
               this.kit.boldFace = "";
               this.kit.faceStyle = "";
               this.kit.boldStyle = "";
               this.kit.embed = false;
            }
            var savedBold:int = this.kit.boldFace.length > 0 ? 1 : 0;
            var savedFallback:int = saved != "0" ? 1 : 0;
            var savedBody:String = this.kit.face.length > 0 ? this.kit.face : "-";
            var savedHead:String = this.kit.boldFace.length > 0 ? this.kit.boldFace : "-";
            var savedDraw:String = err.errorID == 2077 ? "skip" : "na";
            this.note("FONT try=" + this.faceTries + " pick=" + saved + " bold=" + savedBold + " fallback=" + savedFallback + " list=- body=" + savedBody + " why=none head=" + savedHead + " headWhy=none draw=" + savedDraw);
         }
         // proveFace stays as the list and glyph diagnostic. The labels use one mapped face.
         try { this.kit.useFace(); }
         catch(err:Error)
         {
            this.kit.face = "$MAIN_Font_Bold";
            this.kit.embed = true;
            this.kit.faceFallback = true;
            this.kit.faceNote = "FONT face err=" + this.errText(err) + " fallback=1";
         }
         this.note("INIT face end");
         this.note("INIT build begin");
         var built:int = 0;
         try
         {
            this.pills = new HsbPillModel();
            this.build();
            this.listen();
            this.fileOp("PROFILE",["READ"],"",this.onProfile);
            // Menu open: one short settle. While a font retry may still be due, the
            // settle is held until the second retry time, then the listener is removed.
            if(this.kit.face.length == 0 || this.kit.faceFallback) { this.holdFor(FACE_RETRY_B_MS + 50); }
            this.settle();
            this.note("INIT build end");
            built = 1;
         }
         catch(err:Error) { this.note("INIT err=build " + this.errText(err)); }
         this.note("BUILDER " + VERSION + " gold lrg=" + (this.kit.lrg ? 1 : 0) + " built=" + built);
         try
         {
            if(this.fontStripOn) { this.fontProbe(); }
         }
         catch(err:Error) { this.note("FONT err=probe " + this.errText(err)); }
         this.note("INIT stage end");
         this.exchange();
      }

      // Purpose: build and open a popup, a panel or a dialog outside the call that asked
      //    for it. A press, a key or a file reply reaches the movie inside a call from the
      //    plugin (feed, files) or from the game's input chain (wantsEvent). Building a
      //    dialog there creates text fields and links a new clip into the display list in
      //    the middle of that call, and a crash to desktop was reported in the display
      //    list under such a call. The request is kept and runs on the next settle
      //    frame, which the movie runs itself.
      // Inputs: a function that builds and opens the popup. It runs once, with no
      //    arguments. Outputs: the request queued and a settle armed. Until it has run,
      //    the hub holds the input as if the popup were open (popDue), so a second
      //    press cannot act on what the popup will cover. Off the stage there is no
      //    frame to run it on and nothing to show it in, so the request is not kept
      //    (a kept one would hold the input with nothing to end it).
      // Dependencies: settle, onFrame (runLater). No timer: the settle's own listener.
      // Author: Moragar. Last modified: 2026-12-10.
      internal function later(param1:Function):void
      {
         if(param1 == null || this.stage == null) { return; }
         this.dueLater.push(param1);
         this.settle();
      }

      // True while a popup was asked for and is not built yet (later).
      internal function get popDue():Boolean
      {
         return this.dueLater.length > 0;
      }

      // Purpose: run the popup requests (later), on a settle frame.
      // Inputs: none. Outputs: each request run once, in the order asked. One that
      //    throws is logged by error number and does not stop the others. A request
      //    made while these run (a pick that opens a panel) runs in the same frame, up
      //    to LATER_ROUNDS times; anything left waits for the next frame. Then the
      //    plugin is told what changed (exchange), as after a paint.
      //    With the probe on, each request is bracketed by two marks that reach the
      //    log file at once (trail), and a third follows the frame's paints (onFrame).
      // Dependencies: onFrame calls this only when something is due; trail.
      // Author: Moragar. Last modified: 2026-12-11.
      private function runLater():void
      {
         var rounds:int = 0;
         while(this.dueLater.length > 0 && rounds < LATER_ROUNDS)
         {
            var due:Array = this.dueLater;
            this.dueLater = [];
            var i:int = 0;
            while(i < due.length)
            {
               this.trail("later run");
               try { (due[i] as Function)(); }
               catch(err:*) { this.note("LATER fault " + faultId(err)); }
               this.trail("later ran");
               i++;
            }
            rounds++;
         }
         if(this.dueLater.length > 0) { this.settle(); }
         this.trailFrame = true;
         this.exchange();
      }

      // Purpose: with the probe on (Probe=1), put a mark in the log file before a
      //    step of a popup's build goes on. A crash to desktop on the frame that
      //    builds a popup happens inside the game's own frame, where the plugin
      //    cannot catch it, and the plugin writes its log only once per game frame:
      //    the lines of that frame never reach the file. With these marks the last
      //    line of the file names the step that did not finish.
      // Inputs: a short tag (the plugin keeps 24 characters). Outputs: with the
      //    probe on and the plugin's callback attached, the queued lines and the
      //    line "SYNC <tag>" handed over in one call; the plugin logs it as
      //    "FACT sync | <tag>" and writes the file before it returns. With the
      //    probe off this is one comparison and nothing is written.
      // Dependencies: the plugin's lines call (NoteMovieLine, SyncLine). No state
      //    line is sent and nothing is drawn here.
      // Known limit: this is a file write on the game's UI thread. It runs only with
      //    Probe=1, only on a frame that builds a popup, a few times on that frame.
      // Author: Moragar. Last modified: 2026-12-11.
      internal function trail(param1:String):void
      {
         if(!this.debugOn || !this.callbackLive || this.host == null) { return; }
         try
         {
            var queued:String = this.lines.join("\n");
            this.lines = [];
            this.linesDropped = 0;
            this.host.hsbDll("lines",(queued.length > 0 ? queued + "\n" : "") + "SYNC " + param1);
         }
         catch(err:Error) { }
      }

      // Purpose: arm a short settle after an event. Inputs: none. Outputs: the
      //    ENTER_FRAME listener attached once, with SETTLE_FRAMES frames to run.
      //    Callers: menu open (onStage), every game feed (sub), every plugin call
      //    (apply, feed, files, index, saved, setDebug, callbackUp/Down, wake),
      //    the vanilla input splice (wantsEvent), mark, markAll and the browser's
      //    invalidate. Dependencies: onFrame, unsettle. Not per frame by itself.
      // Author: Moragar. Last modified: 2026-12-06.
      internal function settle():void
      {
         if(this.settleLeft < SETTLE_FRAMES) { this.settleLeft = SETTLE_FRAMES; }
         if(this.settleOn) { return; }
         var st:Stage = this.stage;
         if(st == null) { return; }
         this.settleOn = true;
         this.settleStart = getTimer();
         this.settleStage = st;
         st.addEventListener(Event.ENTER_FRAME,this.onFrame);
      }

      // Purpose: keep the settle until a deadline. Inputs: milliseconds from now.
      //    Outputs: holdUntil moved later, capped at SETTLE_CAP_MS; a settle armed.
      //    When the listener is already on, the cap window restarts from now, so a
      //    deadline set late in a long run is still honored (each hold is at most
      //    SETTLE_CAP_MS long).
      // Dependencies: settle.
      // Author: Moragar. Last modified: 2026-12-06.
      internal function holdFor(param1:int):void
      {
         var ms:int = param1 < SETTLE_CAP_MS ? param1 : SETTLE_CAP_MS;
         var until:int = getTimer() + ms;
         if(until > this.holdUntil) { this.holdUntil = until; }
         if(this.settleOn) { this.settleStart = getTimer(); }
         this.settle();
      }

      // Purpose: remove the ENTER_FRAME listener. Inputs: none. Outputs: no frame work
      //    until the next event. Arrange is refreshed once, at the end of the settle.
      // Dependencies: arrange.tick.
      // Author: Moragar. Last modified: 2026-12-06.
      private function unsettle():void
      {
         this.settleLeft = 0;
         if(!this.settleOn) { return; }
         this.settleOn = false;
         if(this.settleStage != null) { this.settleStage.removeEventListener(Event.ENTER_FRAME,this.onFrame); }
         this.settleStage = null;
         try { if(this.arrange != null && this.arrange.visible) { this.arrange.tick(); } }
         catch(err:Error) { this.note("ARRANGE fault " + err.errorID); }
      }

      // Purpose: one frame of a settle. Inputs: none. Outputs: the popups asked
      //    for since the last frame built and opened (runLater), the font retries
      //    when due, adapt() (vanilla panel mirror, covers, dirty paints, panel
      //    ticks), then the listener removed once the frames ran out and no
      //    deadline is pending, or SETTLE_CAP_MS after it was armed. While a
      //    category click is still showing Loading, the listener stays until
      //    the landing or that same cap, so the line cannot stick.
      // Dependencies: runLater, retryFaces, adapt, unsettle, checkLoadingCap.
      // Author: Moragar. Last modified: 2026-12-10.
      private function onFrame(param1:Event):void
      {
         var now:int = getTimer();
         this.pumps++;
         if(this.dueLater.length > 0) { this.runLater(); }
         this.retryFaces(now);
         if(this.pumps >= 2)
         {
            try { this.adapt(); }
            catch(err:Error) { if(!this.adaptNoted) { this.adaptNoted = true; this.note("ADAPT fault " + err.errorID); } }
         }
         // The frame that built a popup has painted: the last mark of its trail.
         if(this.trailFrame)
         {
            this.trailFrame = false;
            this.trail("later frame");
         }
         if(this.settleLeft > 0) { this.settleLeft--; }
         if(this.browser != null && this.browser.checkLoadingCap(now)) { return; }
         if((this.settleLeft <= 0 && now >= this.holdUntil) || now - this.settleStart > SETTLE_CAP_MS) { this.unsettle(); }
      }

      // Purpose: the two font retries, once each, by time since open.
      // Inputs: getTimer() now. Outputs: proveFace or retryFace, then a restyle.
      // Dependencies: proveFace, HsbKit.retryFace.
      // Author: Moragar. Last modified: 2026-12-06.
      private function retryFaces(param1:int):void
      {
         var age:int = param1 - this.openAt;
         var due:Boolean = false;
         if(!this.faceRetryA && age >= FACE_RETRY_A_MS) { this.faceRetryA = true; due = true; }
         else if(this.faceRetryA && !this.faceRetryB && age >= FACE_RETRY_B_MS) { this.faceRetryB = true; due = true; }
         if(!due) { return; }
         if(this.kit.face.length == 0 && this.faceTries < 3)
         {
            try
            {
               this.proveFace();
               if(this.kit.face.length > 0) { this.kit.refreshFaces(); this.restyle(); }
            }
            catch(err:Error) { this.note("FONT err=" + this.errText(err)); }
         }
         if(this.kit.faceFallback)
         {
            try
            {
               if(this.kit.retryFace())
               {
                  this.kit.refreshFaces();
                  this.restyle();
                  var stripOn:Boolean = this.fontStripOn;
                  if(stripOn) { this.note(this.kit.faceNote); }
               }
            }
            catch(err2:Error)
            {
               var stripOn2:Boolean = this.fontStripOn;
               if(stripOn2) { this.note("FONT face err=" + this.errText(err2)); }
            }
         }
      }

      // The face is a fontName from enumerateFonts(false). Body takes the first
      // preferred name whose hasGlyphs covers the probe, then the first enumerated
      // face that does. Bold takes the first preferred face whose fontStyle contains
      // "bold" and whose glyphs pass, then any listed bold-style face that does.
      // A face that failed hasGlyphs is not kept. A non-empty list never accepts a
      // mapped $ name. BitmapData.draw throws 2077 in this player; that sample is
      // logged and does not choose a face. Each phase is logged. A throw, including
      // a verify failure entering the callee, is caught here. The builder still starts.
      private function proveFace():void
      {
         this.faceTries++;
         this.kit.face = "";
         this.kit.boldFace = "";
         this.kit.faceStyle = "";
         this.kit.boldStyle = "";
         this.kit.embed = false;
         var fault:String = "";
         var fonts:Array = [];
         var listed:int = 0;
         var noneEmbed:Array = [0,0,0];
         var draw:int = -3;
         var pick:String = "0";
         var fallback:int = 0;
         var bodyWhy:String = "none";
         var headWhy:String = "none";
         this.note("FONT phase=list begin");
         try
         {
            fonts = this.embeddedFonts();
            if(this.faceTries == 1) { listed = this.noteFontList(fonts); }
            else { listed = this.countFonts(fonts); }
            this.note("FONT phase=list end");
         }
         catch(err:Error) { fault = "list " + this.errText(err); }
         this.note("FONT phase=glyphs begin");
         try
         {
            this.probeListedGlyphs(fonts);
            this.note("FONT phase=glyphs end");
         }
         catch(err:Error) { this.note("FONT err=glyphs " + this.errText(err)); }
         this.note("FONT phase=width begin");
         try
         {
            noneEmbed = this.measureFace(NO_FACE,true);
            this.note("FONT phase=width end");
         }
         catch(err:Error) { this.note("FONT err=width " + this.errText(err)); noneEmbed = [0,0,0]; }
         this.note("FONT phase=pick begin");
         try
         {
            if(listed > 0)
            {
               var body:Object = this.chooseListed(BODY_FACES,fonts,noneEmbed);
               var head:Object = this.chooseBold(fonts,noneEmbed);
               if(String(body.name).length > 0)
               {
                  this.kit.face = String(body.name);
                  this.kit.embed = true;
                  pick = "list";
                  bodyWhy = String(body.why);
               }
               if(String(head.name).length > 0)
               {
                  this.kit.boldFace = String(head.name);
                  headWhy = String(head.why);
               }
               this.kit.faceStyle = this.kit.face.length > 0 ? this.styleOfListed(this.kit.face,fonts) : "";
               this.kit.boldStyle = this.kit.boldFace.length > 0 ? this.styleOfListed(this.kit.boldFace,fonts) : "";
            }
            this.note("FONT phase=pick end");
         }
         catch(err:Error) { fault = "pick " + this.errText(err); }
         if(fault.length > 0 && listed == 0)
         {
            this.note("FONT err=" + fault);
            try { pick = this.proveFaceWidth(fonts); }
            catch(err:Error)
            {
               this.note("FONT err=width " + this.errText(err));
               pick = "0";
               this.kit.face = "";
               this.kit.boldFace = "";
               this.kit.faceStyle = "";
               this.kit.boldStyle = "";
               this.kit.embed = false;
            }
            if(pick != "0") { fallback = 1; }
         }
         else if(fault.length > 0)
         {
            this.note("FONT err=" + fault);
         }
         // The sample is diagnostic. Error 2077 leaves the listed face in place.
         this.note("FONT phase=draw begin");
         try
         {
            var label:TextField = this.pathField(["ModuleInfoCard_mc","ModuleLabel_mc","text_tf"]);
            if(label != null) { draw = this.kit.nativeDraws(label); }
            if(draw == -2) { this.note("FONT draw fault id=" + this.kit.drawErr); }
            this.note("FONT phase=draw end");
         }
         catch(err:Error)
         {
            draw = err.errorID == 2077 ? -4 : -2;
            if(err.errorID == 2077 && this.kit != null) { this.kit.drawBlocked = true; }
            this.note("FONT err=draw " + this.errText(err));
            this.note("FONT phase=draw end");
         }
         this.facePick = pick;
         var boldOk:int = this.kit.boldFace.length > 0 ? 1 : 0;
         var bodyName:String = this.kit.face;
         if(bodyName.length == 0) { bodyName = "-"; }
         var headName:String = this.kit.boldFace;
         if(headName.length == 0) { headName = "-"; }
         var list:String = listed > 0 ? String(listed) : "-";
         this.note("FONT try=" + this.faceTries + " pick=" + pick + " bold=" + boldOk + " fallback=" + fallback + " list=" + list + " body=" + bodyName + " why=" + bodyWhy + " head=" + headName + " headWhy=" + headWhy + " draw=" + this.drawMark(draw));
      }

      // Used only when enumerateFonts returned nothing. A mapped $ name is never applied.
      // When the passed list is non-empty, a name that is not on it is skipped.
      private function proveFaceWidth(param1:Array = null):String
      {
         this.kit.face = "";
         this.kit.boldFace = "";
         this.kit.faceStyle = "";
         this.kit.boldStyle = "";
         this.kit.embed = false;
         var none:Array = this.measureFace(NO_FACE,true);
         var noneDev:Array = this.measureFace(NO_FACE,false);
         var names:Array = [];
         var embeds:Array = [];
         var tags:Array = [];
         var i:int = 0;
         while(i < FACES.length)
         {
            names.push(String(FACES[i]));
            embeds.push(true);
            tags.push("e" + (i + 1));
            i++;
         }
         var label:TextField = this.pathField(["ModuleInfoCard_mc","ModuleLabel_mc","text_tf"]);
         var labelFace:String = this.fieldFace(label);
         if(labelFace.length > 0)
         {
            names.push(labelFace);
            embeds.push(label.embedFonts);
            tags.push("n4");
         }
         i = 0;
         while(i < FACES.length)
         {
            names.push(String(FACES[i]));
            embeds.push(false);
            tags.push("d" + (i + 1));
            i++;
         }
         var pick:String = "0";
         var k:int = 0;
         while(k < names.length)
         {
            var candidate:String = String(names[k]);
            if(candidate.charAt(0) == "$") { k++; continue; }
            if(param1 != null && param1.length > 0 && !this.listedName(candidate,param1)) { k++; continue; }
            var embed:Boolean = embeds[k] == true;
            var measured:Array = this.measureFace(candidate,embed);
            if(this.faceProven(measured,embed ? none : noneDev) && pick == "0")
            {
               pick = String(tags[k]);
               this.kit.face = candidate;
               this.kit.embed = embed;
            }
            k++;
         }
         var boldPick:String = String(FACES[1]);
         if(this.kit.face.length > 0 && boldPick.charAt(0) != "$" && boldPick != this.kit.face)
         {
            var bold:Array = this.measureFace(boldPick,this.kit.embed);
            if(this.faceProven(bold,this.kit.embed ? none : noneDev)) { this.kit.boldFace = boldPick; }
         }
         this.facePick = pick;
         return pick;
      }

      private function errText(param1:Error):String
      {
         var msg:String = param1 == null ? "unknown" : String(param1.errorID);
         if(param1 != null && param1.message != null)
         {
            msg += " " + String(param1.message).split("\n").join(" ").split("\r").join(" ");
         }
         if(msg.length > 120) { msg = msg.substring(0,120); }
         return msg;
      }

      private function embeddedFonts():Array
      {
         var list:Array = null;
         try { list = Font.enumerateFonts(false); }
         catch(err:Error) { list = null; }
         if(list == null) { return []; }
         return list;
      }

      // One line per embedded face, each under the probe cap. fontType and fontStyle
      // are read in their own functions so a missing property cannot drop the name.
      private function noteFontList(param1:Array):int
      {
         var n:int = 0;
         var i:int = 0;
         var seen:Object = {};
         if(param1 == null) { this.note("FONT list[0]=-"); return 0; }
         while(i < param1.length)
         {
            var font:Font = param1[i] as Font;
            if(font != null)
            {
               var name:String = "-";
               var kind:String = "na";
               var style:String = "na";
               try { name = this.fontNameOf(font); } catch(err:Error) { name = "err"; }
               try { kind = this.fontKind(font); } catch(err:Error) { kind = "err"; }
               try { style = this.fontStyleOf(font); } catch(err:Error) { style = "err"; }
               var copy:int = seen[name] != null ? int(seen[name]) + 1 : 1;
               seen[name] = copy;
               var line:String = "FONT list[" + n + "]=" + name + " type=" + kind + " style=" + style + " copy=" + copy;
               if(line.length > 400) { line = line.substring(0,400); }
               this.note(line);
               n++;
            }
            i++;
         }
         if(n == 0) { this.note("FONT list[0]=-"); }
         return n;
      }

      private function fontNameOf(param1:Font):String
      {
         if(param1 == null || param1.fontName == null) { return "-"; }
         var name:String = String(param1.fontName).split(",").join(" ").split("\n").join(" ").split("\r").join(" ");
         if(name.length == 0) { return "-"; }
         return name;
      }

      private function fontKind(param1:Font):String
      {
         if(param1 == null || param1.fontType == null || String(param1.fontType).length == 0) { return "-"; }
         return String(param1.fontType);
      }

      private function fontStyleOf(param1:Font):String
      {
         if(param1 == null || param1.fontStyle == null || String(param1.fontStyle).length == 0) { return "-"; }
         return String(param1.fontStyle);
      }

      private function listedName(param1:String, param2:Array):Boolean
      {
         if(param1 == null || param1.length == 0 || param2 == null) { return false; }
         var i:int = 0;
         while(i < param2.length)
         {
            var font:Font = param2[i] as Font;
            if(font != null && font.fontName == param1) { return true; }
            i++;
         }
         return false;
      }

      // Touch hasGlyphs on each preferred name that the list actually contains.
      // A throw here is logged by the caller and does not discard the list.
      private function probeListedGlyphs(param1:Array):void
      {
         var prefs:Array = BODY_FACES.concat(BOLD_FACES);
         var i:int = 0;
         while(i < prefs.length)
         {
            var name:String = String(prefs[i]);
            if(this.listedName(name,param1)) { this.glyphsOf(name,param1); }
            i++;
         }
      }

      // First preference that is listed and passes hasGlyphs, else the first
      // enumerated face that does. A face that failed hasGlyphs is not kept.
      // Width is used only when no listed face has the probe glyphs.
      private function chooseListed(param1:Array, param2:Array, param3:Array):Object
      {
         var i:int = 0;
         while(i < param1.length)
         {
            var name:String = String(param1[i]);
            if(this.listedName(name,param2) && this.glyphsOf(name,param2) == 1) { return {name:name,why:"glyphs"}; }
            i++;
         }
         i = 0;
         while(i < param2.length)
         {
            var font:Font = param2[i] as Font;
            if(this.keepFace(font,param2))
            {
               var listed:String = this.fontNameOf(font);
               if(this.glyphsOf(listed,param2) == 1) { return {name:listed,why:"glyphs"}; }
            }
            i++;
         }
         i = 0;
         while(i < param1.length)
         {
            var wide:String = String(param1[i]);
            if(this.listedName(wide,param2) && this.faceProven(this.measureFace(wide,true),param3)) { return {name:wide,why:"width"}; }
            i++;
         }
         return {name:"",why:"none"};
      }

      // Bold is a listed face whose fontStyle contains "bold" (bold or boldItalic)
      // and whose glyphs pass. A style of regular, including Roboto Medium, is skipped.
      private function chooseBold(param1:Array, param2:Array):Object
      {
         var i:int = 0;
         while(i < BOLD_FACES.length)
         {
            var name:String = String(BOLD_FACES[i]);
            if(this.listedName(name,param1) && this.glyphsOf(name,param1) == 1 && this.styleIsBold(this.styleOfListed(name,param1)))
            {
               return {name:name,why:"glyphs"};
            }
            i++;
         }
         i = 0;
         while(i < param1.length)
         {
            var font:Font = param1[i] as Font;
            if(this.keepFace(font,param1))
            {
               var listed:String = this.fontNameOf(font);
               var style:String = "-";
               try { style = this.fontStyleOf(font); } catch(err:Error) { style = "-"; }
               if(this.styleIsBold(style) && this.glyphsOf(listed,param1) == 1) { return {name:listed,why:"glyphs"}; }
            }
            i++;
         }
         return this.chooseListed(BOLD_FACES,param1,param2);
      }

      private function styleOfListed(param1:String, param2:Array):String
      {
         var font:Font = this.fontFor(param1,param2);
         if(font == null) { return "-"; }
         try { return this.fontStyleOf(font); }
         catch(err:Error) { return "-"; }
         return "-";
      }

      // The embedded copy of a repeated name. A device copy is used only when no
      // embedded copy of that name is in the list.
      private function fontFor(param1:String, param2:Array):Font
      {
         if(param1 == null || param1.length == 0 || param2 == null) { return null; }
         var first:Font = null;
         var i:int = 0;
         while(i < param2.length)
         {
            var font:Font = param2[i] as Font;
            if(font != null && font.fontName == param1)
            {
               if(first == null) { first = font; }
               var kind:String = "-";
               try { kind = this.fontKind(font); } catch(err:Error) { kind = "-"; }
               if(kind.toLowerCase() == "embedded") { return font; }
            }
            i++;
         }
         return first;
      }

      // Button glyphs and symbol faces. They are logged, and a fallback pick skips them.
      private function faceBanned(param1:String):Boolean
      {
         if(param1 == null || param1.length == 0 || param1 == "-") { return true; }
         if(param1.indexOf("Genesis Controller") == 0) { return true; }
         if(param1 == "Consolas" || param1 == "Handwritten_Institute") { return true; }
         if(param1.indexOf("Univers LT Std 93") == 0) { return true; }
         return false;
      }

      // True for the copy a pick may use: not a button or symbol face, and the
      // embedded copy when the same name is listed more than once.
      private function keepFace(param1:Font, param2:Array):Boolean
      {
         if(param1 == null) { return false; }
         var name:String = this.fontNameOf(param1);
         if(this.faceBanned(name)) { return false; }
         return this.fontFor(name,param2) == param1;
      }

      private function countFonts(param1:Array):int
      {
         if(param1 == null) { return 0; }
         var n:int = 0;
         var i:int = 0;
         while(i < param1.length)
         {
            if(param1[i] is Font) { n++; }
            i++;
         }
         return n;
      }

      private function styleIsBold(param1:String):Boolean
      {
         if(param1 == null) { return false; }
         return param1.toLowerCase().indexOf("bold") >= 0;
      }

      // After the first build: one on-stage field of each kind, then the vanilla
      // module name field the editor itself is already drawing.
      private function noteFields():void
      {
         var rows:Array = this.kit.fieldReport();
         var i:int = 0;
         while(i < rows.length)
         {
            this.note(String(rows[i]));
            i++;
         }
         var label:TextField = this.pathField(["ModuleInfoCard_mc","ModuleLabel_mc","text_tf"]);
         var shown:String = "-";
         var embedBit:int = 0;
         var wide:int = 0;
         var count:int = 0;
         if(label != null)
         {
            embedBit = label.embedFonts ? 1 : 0;
            wide = int(label.textWidth);
            count = label.text.length;
            try
            {
               var fmt:TextFormat = label.getTextFormat();
               if(fmt != null && fmt.font != null && String(fmt.font).length > 0) { shown = String(fmt.font); }
            }
            catch(err:Error) { shown = "-"; }
         }
         this.note("FONT vanilla font=" + shown + " embed=" + embedBit + " w=" + wide + " n=" + count);
      }

      // Private-test strip along the top of the visible area. Each cell is a new
      // TextField: embedFonts, then defaultTextFormat, then the text. Row 1 is
      // embedFonts true. Row 2 is embedFonts false. The last three columns repeat
      // the bold faces with bold and italic set, which is how a boldItalic face matches.
      // FontStrip=0 leaves this unbuilt. The private test package sets FontStrip=1.
      private function fontProbe():void
      {
         if(!this.fontStripOn || this.fontStrip != null) { return; }
         // The menu-open field lines (FONT field, FONT vanilla) log here, so only with FontStrip=1.
         try { this.noteFields(); }
         catch(err0:Error) { this.note("FONT err=fields " + this.errText(err0)); }
         // The black strip of sample cells is never built now, even with FontStrip=1 (which the
         // private test package writes): the face question it answered is settled. FontStrip=1
         // still logs the field lines above; the cell and step lines need the strip and stay off.
         if(!FONT_STRIP_BUILT) { return; }
         var asks:Array = PROBE_FACES.concat(["NB Grotesk R Bold","Roboto Bold","Exo 2 Bold"]);
         var tags:Array = PROBE_TAGS.concat(["NBBold+","RobotoB+","Exo2B+"]);
         var cols:int = asks.length;
         if(cols < 1) { return; }
         var r:Object = this.viewRect();
         var span:Number = Number(r.width);
         if(!(span > 0)) { span = 1920; }
         var col:Number = span / cols;
         var strip:Sprite = new Sprite();
         strip.mouseEnabled = false;
         strip.mouseChildren = false;
         strip.graphics.beginFill(0x0B1016,0.92);
         strip.graphics.drawRect(0,0,span,FONT_STRIP_H);
         strip.graphics.endFill();
         strip.x = Number(r.x);
         strip.y = Number(r.y);
         var n:int = 0;
         while(n < cols)
         {
            var wantBold:Boolean = n >= PROBE_FACES.length;
            var embedOn:Boolean = true;
            var pass:int = 0;
            while(pass < 2)
            {
               var tf:TextField = new TextField();
               tf.mouseEnabled = false;
               tf.selectable = false;
               tf.embedFonts = embedOn;
               var fmt:TextFormat = new TextFormat();
               fmt.font = String(asks[n]);
               fmt.size = 13;
               fmt.bold = wantBold;
               fmt.italic = wantBold;
               fmt.color = 0xF2F4F5;
               tf.defaultTextFormat = fmt;
               tf.text = "Ab12 " + String(tags[n]);
               tf.width = col - 2;
               tf.height = 16;
               tf.x = n * col + 1;
               tf.y = embedOn ? 2 : 20;
               strip.addChild(tf);
               var asked:String = String(asks[n]);
               if(asked.length == 0) { asked = "-"; }
               var shown:String = "-";
               try
               {
                  var got:TextFormat = tf.getTextFormat();
                  if(got != null && got.font != null && String(got.font).length > 0) { shown = String(got.font); }
               }
               catch(err:Error) { shown = "-"; }
               var bit:int = embedOn ? 1 : 0;
               var boldBit:int = wantBold ? 1 : 0;
               this.note("FONT probe ask=" + asked + " embed=" + bit + " bold=" + boldBit + " italic=" + boldBit + " font=" + shown + " w=" + int(tf.textWidth) + " n=" + tf.text.length);
               embedOn = false;
               pass++;
            }
            n++;
         }
         this.fontStrip = strip;
         this.fontStripH = FONT_STRIP_H;
         this.addChild(strip);
         try { this.cloneProbe(strip,span); }
         catch(err:Error) { this.note("FONT clone err=" + this.errText(err)); }
         // The next panel label the kit makes is traced; its line logs after the next paint.
         if(this.kit != null) { this.kit.armTrace(); }
         if(this.power != null) { this.place(); }
      }

      // Private clone cells, row 3 of the strip (FontStrip=1 only). Each cell asks for the
      // vanilla face a different way: c1 reads the font back after every setup step, c2
      // copies the vanilla field's format, c3 is the HUD's own field recipe, c4 is a new
      // instance of the vanilla label's authored class, and c5 is a field the document
      // class makes, and exo asks for the label face (Exo 2 SemiBold). Each cell has its own
      // catch; a failed cell logs and the next one runs.
      private function cloneProbe(param1:Sprite, param2:Number):void
      {
         if(!this.fontStripOn || param1 == null) { return; }
         if(this.kit != null && this.kit.faceNote.length > 0) { this.note(this.kit.faceNote); }
         var label:TextField = this.pathField(["ModuleInfoCard_mc","ModuleLabel_mc","text_tf"]);
         var cw:Number = param2 / CLONE_KINDS.length;
         var i:int = 0;
         while(i < CLONE_KINDS.length)
         {
            var kind:String = String(CLONE_KINDS[i]);
            var tf:TextField = null;
            this.cloneNote = "";
            try
            {
               if(kind == "c1") { tf = this.cloneC1(param1); }
               else if(kind == "c2") { tf = this.cloneC2(label); }
               else if(kind == "c3") { tf = this.cloneC3(); }
               else if(kind == "c3n") { tf = this.cloneC3n(); }
               else if(kind == "c3g") { tf = this.cloneC3g(); }
               else if(kind == "c4") { tf = this.cloneC4(label); }
               else if(kind == "c5") { tf = this.cloneC5(); }
               else if(kind == "exo") { tf = this.cloneExo(); }
               else { tf = this.cloneLabel(); }
            }
            catch(err:Error)
            {
               tf = null;
               this.note("FONT clone kind=" + kind + " err=" + this.errText(err));
            }
            if(tf != null)
            {
               try
               {
                  tf.mouseEnabled = false;
                  tf.selectable = false;
                  tf.width = cw - 4;
                  tf.height = 18;
                  tf.x = i * cw + 2;
                  tf.y = 38;
                  if(tf.parent != param1) { param1.addChild(tf); }
                  this.cloneCells.push({"kind":kind,"tf":tf,"note":this.cloneNote});
                  this.noteClone(kind,tf,this.cloneNote);
               }
               catch(err2:Error) { this.note("FONT clone kind=" + kind + " err=" + this.errText(err2)); }
            }
            i++;
         }
      }

      // c1: the probe recipe, with the font read back after each step.
      private function cloneC1(param1:Sprite):TextField
      {
         var steps:Array = [];
         var tf:TextField = new TextField();
         steps.push("new:" + this.readFont(tf));
         var fmt:TextFormat = new TextFormat();
         fmt.font = String(FACES[0]);
         fmt.size = 13;
         fmt.color = 0xF2F4F5;
         steps.push("format:" + this.fontTag(fmt));
         try { tf.embedFonts = true; steps.push("embed:" + this.readFont(tf)); }
         catch(err:Error) { steps.push("embed:x" + err.errorID); }
         try { tf.defaultTextFormat = fmt; steps.push("default:" + this.readFont(tf)); }
         catch(err2:Error) { steps.push("default:x" + err2.errorID); }
         try { tf.setTextFormat(fmt); steps.push("set:" + this.readFont(tf)); }
         catch(err3:Error) { steps.push("set:x" + err3.errorID); }
         try { tf.text = "Ab12 c1"; steps.push("text:" + this.readFont(tf)); }
         catch(err4:Error) { steps.push("text:x" + err4.errorID); }
         try { param1.addChild(tf); steps.push("add:" + this.readFont(tf)); }
         catch(err5:Error) { steps.push("add:x" + err5.errorID); }
         this.cloneNote = "steps=" + steps.join("|");
         return tf;
      }

      // c2: a new field that takes the vanilla module-name field's own format and embed flag.
      private function cloneC2(param1:TextField):TextField
      {
         if(param1 == null) { this.note("FONT clone kind=c2 skip reason=nolabel"); return null; }
         var src:String = "get";
         var vfmt:TextFormat = null;
         try { vfmt = param1.getTextFormat(); } catch(err:Error) { vfmt = null; }
         if(vfmt == null || vfmt.font == null)
         {
            src = "default";
            try { vfmt = param1.defaultTextFormat; } catch(err2:Error) { vfmt = null; }
         }
         if(vfmt == null) { this.note("FONT clone kind=c2 skip reason=noformat"); return null; }
         vfmt.size = 13;
         vfmt.color = 0xF2F4F5;
         var tf:TextField = new TextField();
         tf.embedFonts = param1.embedFonts;
         try { tf.antiAliasType = param1.antiAliasType; } catch(err3:Error) { }
         tf.defaultTextFormat = vfmt;
         tf.text = "Ab12 c2";
         tf.setTextFormat(vfmt);
         this.cloneNote = "src=" + src + " ask=" + this.fontTag(vfmt);
         return tf;
      }

      // c3: the HUD's own recipe, which draws text in HUDMenu (horizon_block hz42VehTf):
      // embed, the TextFormat constructor, default format, text, set format, text color.
      private function cloneC3():TextField
      {
         var tf:TextField = new TextField();
         tf.embedFonts = true;
         tf.selectable = false;
         tf.mouseEnabled = false;
         tf.autoSize = "left";
         var f:TextFormat = new TextFormat(String(FACES[0]),13,0xF2F4F5);
         f.letterSpacing = 0;
         f.align = "left";
         tf.defaultTextFormat = f;
         tf.text = "Ab12 c3";
         tf.setTextFormat(f);
         tf.textColor = 0xF2F4F5;
         return tf;
      }

      // c3n (FontStrip=1 A/B cell): c3 with bold and italic set to null, the 1fc690c label
      // recipe's flags. Draws -> null flags are harmless; tofu -> null acts like false.
      private function cloneC3n():TextField
      {
         var tf:TextField = new TextField();
         tf.embedFonts = true;
         tf.selectable = false;
         tf.mouseEnabled = false;
         tf.autoSize = "left";
         var f:TextFormat = new TextFormat(String(FACES[0]),13,0xF2F4F5);
         f.letterSpacing = 0;
         f.align = "left";
         f.bold = null;
         f.italic = null;
         tf.defaultTextFormat = f;
         tf.text = "Ab12 c3n";
         tf.setTextFormat(f);
         tf.textColor = 0xF2F4F5;
         return tf;
      }

      // c3g (FontStrip=1 A/B cell): c3, then the field's own defaultTextFormat copy re-applied,
      // the 1fc690c put() step. Draws -> the getter copy is harmless; tofu -> it breaks the face.
      private function cloneC3g():TextField
      {
         var tf:TextField = new TextField();
         tf.embedFonts = true;
         tf.selectable = false;
         tf.mouseEnabled = false;
         tf.autoSize = "left";
         var f:TextFormat = new TextFormat(String(FACES[0]),13,0xF2F4F5);
         f.letterSpacing = 0;
         f.align = "left";
         tf.defaultTextFormat = f;
         tf.text = "Ab12 c3g";
         tf.setTextFormat(f);
         var copy:TextFormat = tf.defaultTextFormat;
         tf.setTextFormat(copy);
         tf.textColor = 0xF2F4F5;
         return tf;
      }

      // exo: the label face (HsbKit.FACE, Exo 2 SemiBold) in the HUD recipe, so the strip
      // shows whether Exo 2 resolves here whatever the labels fell back to.
      private function cloneExo():TextField
      {
         var tf:TextField = new TextField();
         tf.embedFonts = true;
         tf.selectable = false;
         tf.mouseEnabled = false;
         var f:TextFormat = new TextFormat(HsbKit.FACE,13,0xF2F4F5);
         tf.defaultTextFormat = f;
         tf.text = "Ab12 exo";
         tf.setTextFormat(f);
         tf.textColor = 0xF2F4F5;
         return tf;
      }

      // lbl: a real label, made and filled by the same kit calls every panel uses (text, put),
      // so the strip shows the label path itself next to the cells.
      private function cloneLabel():TextField
      {
         var tf:TextField = this.kit.text(13,HsbKit.TEXT);
         this.kit.retag(tf,"lbl");
         this.kit.put(tf,"Ab12 lbl");
         return tf;
      }

      // c4: a new instance of the authored class around the vanilla label. Its TextField is
      // bound to the movie's font by the authored symbol, not by name. Only size and color
      // are set; the font is left alone. Up to two parents are tried. The instance's own
      // ModuleLabel_mc.text_tf (or text_tf) is taken first; the child walk is the fallback.
      // The line names the field taken. The rest of the instance is stopped and dropped.
      private function cloneC4(param1:TextField):TextField
      {
         if(param1 == null) { this.note("FONT clone kind=c4 skip reason=nolabel"); return null; }
         var reasons:Array = [];
         var node:DisplayObjectContainer = param1.parent;
         var hop:int = 0;
         while(node != null && hop < 2)
         {
            var cname:String = "-";
            try { cname = getQualifiedClassName(node); } catch(err:Error) { cname = "-"; }
            if(cname == "-" || cname.indexOf("flash.") == 0)
            {
               reasons.push("generic:" + cname);
            }
            else
            {
               var cls:Class = null;
               try { cls = getDefinitionByName(cname) as Class; } catch(err2:Error) { cls = null; }
               if(cls == null) { reasons.push("nodef:" + cname); }
               else
               {
                  var made:Object = null;
                  var inst:DisplayObjectContainer = null;
                  try { made = new cls(); }
                  catch(err3:Error) { made = null; reasons.push("ctor:" + cname + ":" + err3.errorID); }
                  if(made != null)
                  {
                     inst = made as DisplayObjectContainer;
                     if(inst == null) { reasons.push("notcontainer:" + cname); }
                  }
                  var pick:String = "path";
                  var found:TextField = this.labelIn(inst,"ModuleLabel_mc");
                  if(found == null) { pick = "self"; found = this.labelIn(inst,""); }
                  if(found == null) { pick = "walk"; found = this.firstText(inst,3); }
                  if(found == null) { if(inst != null) { reasons.push("notext:" + cname); } }
                  else
                  {
                     var where:String = this.nameTag(found.parent) + "." + this.nameTag(found);
                     if(found.parent != null) { found.parent.removeChild(found); }
                     this.stopClip(inst);
                     inst = null;
                     made = null;
                     var fmt:TextFormat = new TextFormat();
                     fmt.size = 13;
                     fmt.color = 0xF2F4F5;
                     found.text = "Ab12 c4";
                     found.setTextFormat(fmt);
                     var shown:String = cname.length > 80 ? cname.substring(0,80) : cname;
                     this.cloneNote = "class=" + shown + " hop=" + hop + " pick=" + pick + " field=" + where;
                     return found;
                  }
                  this.stopClip(inst);
                  inst = null;
                  made = null;
               }
            }
            try { node = node.parent; } catch(err4:Error) { node = null; }
            hop++;
         }
         var why:String = reasons.length > 0 ? reasons.join(",") : "noparent";
         if(why.length > 300) { why = why.substring(0,300); }
         this.note("FONT clone kind=c4 skip reason=" + why);
         return null;
      }

      // c4 helper: param1[param2].text_tf, or param1.text_tf when param2 is "". Null when
      // either step is missing or the lookup throws (sealed class).
      private function labelIn(param1:DisplayObjectContainer, param2:String):TextField
      {
         if(param1 == null) { return null; }
         var hit:TextField = null;
         try
         {
            var holder:Object = param2.length > 0 ? param1[param2] : param1;
            if(holder != null) { hit = holder["text_tf"] as TextField; }
         }
         catch(err:Error) { hit = null; }
         return hit;
      }

      // c4 helper: an instance name for the log, capped at 40, "-" when unnamed.
      private function nameTag(param1:DisplayObject):String
      {
         if(param1 == null) { return "-"; }
         var s:String = "-";
         try { if(param1.name != null && param1.name.length > 0) { s = param1.name; } }
         catch(err:Error) { s = "-"; }
         return s.length > 40 ? s.substring(0,40) : s;
      }

      // c4 helper: a discarded instance stops its timeline. Not every instance is a MovieClip.
      private function stopClip(param1:DisplayObjectContainer):void
      {
         if(param1 == null) { return; }
         try { if(param1 is MovieClip) { MovieClip(param1).stop(); } }
         catch(err:Error) { }
      }

      // c5: the document class makes the field (splice step 4b, hsbNewText). A movie
      // spliced without that method logs skip.
      private function cloneC5():TextField
      {
         var maker:Function = null;
         try { maker = this.host["hsbNewText"] as Function; } catch(err:Error) { maker = null; }
         if(maker == null) { this.note("FONT clone kind=c5 skip reason=nomethod"); return null; }
         var made:TextField = maker(String(FACES[0]),13,0xF2F4F5,"Ab12 c5") as TextField;
         if(made == null) { this.note("FONT clone kind=c5 skip reason=notext"); return null; }
         return made;
      }

      // First TextField in a container: its direct children first, then each child's
      // subtree in index order (depth first), at most param2 levels down.
      private function firstText(param1:DisplayObjectContainer, param2:int):TextField
      {
         if(param1 == null || param2 < 0) { return null; }
         var i:int = 0;
         var count:int = 0;
         try { count = param1.numChildren; } catch(err:Error) { count = 0; }
         while(i < count)
         {
            var ch:DisplayObject = null;
            try { ch = param1.getChildAt(i); } catch(err2:Error) { ch = null; }
            if(ch is TextField) { return ch as TextField; }
            i++;
         }
         i = 0;
         while(i < count)
         {
            var sub:DisplayObjectContainer = null;
            try { sub = param1.getChildAt(i) as DisplayObjectContainer; } catch(err3:Error) { sub = null; }
            var hit:TextField = this.firstText(sub,param2 - 1);
            if(hit != null) { return hit; }
            i++;
         }
         return null;
      }

      // One clone line. Tofu reads font=Times New Roman with per=6.00; a real face reads
      // the asked name and a per near the vanilla field's 7.65.
      private function noteClone(param1:String, param2:TextField, param3:String):void
      {
         if(param2 == null) { return; }
         var w:Number = 0;
         var n:int = 0;
         var onBit:int = 0;
         var embedBit:int = 0;
         try
         {
            w = param2.textWidth;
            n = param2.text != null ? param2.text.length : 0;
            onBit = param2.stage != null ? 1 : 0;
            embedBit = param2.embedFonts ? 1 : 0;
         }
         catch(err:Error) { w = 0; n = 0; }
         var per:String = n > 0 ? (w / n).toFixed(2) : "-";
         var line:String = "FONT clone kind=" + param1 + " stage=" + onBit + " font=" + this.readFont(param2) + " w=" + int(w) + " n=" + n + " per=" + per + " embed=" + embedBit;
         if(param3 != null && param3.length > 0) { line += " " + param3; }
         if(line.length > 440) { line = line.substring(0,440); }
         this.note(line);
      }

      // The font a field reports: getTextFormat() once it has text, else defaultTextFormat.
      private function readFont(param1:TextField):String
      {
         if(param1 == null) { return "null"; }
         var f:TextFormat = null;
         try
         {
            if(param1.text != null && param1.text.length > 0) { f = param1.getTextFormat(); }
            else { f = param1.defaultTextFormat; }
         }
         catch(err:Error) { return "x" + err.errorID; }
         return this.fontTag(f);
      }

      private function fontTag(param1:TextFormat):String
      {
         if(param1 == null || param1.font == null || String(param1.font).length == 0) { return "-"; }
         var s:String = String(param1.font);
         return s.length > 32 ? s.substring(0,32) : s;
      }

      // One shot, FontStrip=1 only, after a paint: the first on-stage custom field of each
      // kind, then the clone cells again. After FIELD_TRIES paints
      // without a parented field, it logs that once and stops looking.
      private function noteFieldsLate():void
      {
         this.fieldTries++;
         var rows:Array = [];
         try { rows = this.kit.fieldReport(); }
         catch(err:Error)
         {
            this.fieldsNoted = true;
            this.note("FONT field err=" + this.errText(err));
            return;
         }
         // The strip's own lbl cell is a kit field too; it never counts as a panel field, so
         // the one-shot report waits until the real panels (head/body) are on stage.
         var panels:int = 0;
         var r:int = 0;
         while(r < rows.length)
         {
            if(String(rows[r]).indexOf(STRIP_FIELD_ROW) != 0) { panels++; }
            r++;
         }
         if(panels == 0 && this.fieldTries < FIELD_TRIES) { return; }
         this.fieldsNoted = true;
         if(panels == 0) { this.note("FONT field none paints=" + this.fieldTries); }
         var i:int = 0;
         while(i < rows.length)
         {
            this.note(String(rows[i]) + " paints=" + this.fieldTries);
            i++;
         }
         if(!this.fontStripOn || this.cloneCells == null) { return; }
         var traced:String = this.kit.traceLine();
         if(traced.length > 0) { this.note(traced); }
         i = 0;
         while(i < this.cloneCells.length)
         {
            var cell:Object = this.cloneCells[i];
            try { this.noteClone(String(cell.kind),cell.tf as TextField,"late=1"); }
            catch(err2:Error) { this.note("FONT clone kind=" + String(cell.kind) + " err=" + this.errText(err2)); }
            i++;
         }
      }

      private function clearFontProbe():void
      {
         if(this.fontStrip != null && this.fontStrip.parent != null) { this.fontStrip.parent.removeChild(this.fontStrip); }
         this.fontStrip = null;
         this.fontStripH = 0;
         this.cloneCells = [];
         if(this.power != null) { this.place(); }
      }

      // 1: this embedded face has every glyph in GLYPH_PROBE.
      // 0: an embedded face has the name and lacks at least one of those glyphs.
      // -1: enumerateFonts(false) has no face of that name.
      private function glyphsOf(param1:String, param2:Array):int
      {
         var font:Font = this.fontFor(param1,param2);
         if(font == null) { return -1; }
         var ok:Boolean = false;
         try { ok = font.hasGlyphs(GLYPH_PROBE); }
         catch(err:Error) { ok = false; }
         return ok ? 1 : 0;
      }

      private function glyphMark(param1:int):String
      {
         if(param1 > 0) { return "1"; }
         if(param1 == 0) { return "0"; }
         return "-";
      }

      // 1 ink, 0 a finished sample with no ink, empty a field with no size,
      // err a sample that threw, skip BitmapData.draw error 2077, na the field is missing.
      // skip and err do not choose a face.
      private function drawMark(param1:int):String
      {
         if(param1 > 0) { return "1"; }
         if(param1 == 0) { return "0"; }
         if(param1 == -1) { return "empty"; }
         if(param1 == -2) { return "err"; }
         if(param1 == -4) { return "skip"; }
         return "na";
      }

      private function widthMark(param1:Boolean):String
      {
         return param1 ? "1" : "0";
      }

      private function measureFace(param1:String, param2:Boolean):Array
      {
         var out:Array = [0,0,0];
         try
         {
            var meter:TextField = new TextField();
            meter.embedFonts = param2;
            var fmt:TextFormat = new TextFormat(param1,20,0xFFFFFF);
            meter.defaultTextFormat = fmt;
            meter.text = "WWWWWWWW";
            meter.setTextFormat(fmt);
            out[0] = meter.textWidth;
            out[2] = meter.textHeight;
            meter.text = "iiiiiiii";
            meter.setTextFormat(fmt);
            out[1] = meter.textWidth;
         }
         catch(err:Error)
         {
            out = [0,0,0];
         }
         return out;
      }

      private function faceProven(param1:Array, param2:Array):Boolean
      {
         var wide:Number = Number(param1[0]);
         var narrow:Number = Number(param1[1]);
         var tall:Number = Number(param1[2]);
         if(!(wide > 8) || !(narrow > 0) || !(tall > 4)) { return false; }
         if(wide < narrow * 1.6) { return false; }
         var missWide:Number = Number(param2[0]);
         var missNarrow:Number = Number(param2[1]);
         if(missWide > 0 && Math.abs(wide - missWide) < 0.5 && Math.abs(narrow - missNarrow) < 0.5) { return false; }
         return true;
      }

      private function pathField(param1:Array):TextField
      {
         var node:Object = this.host;
         var i:int = 0;
         while(node != null && i < param1.length)
         {
            var name:String = String(param1[i]);
            var next:Object = null;
            try { next = node[name]; } catch(err:Error) { next = null; }
            if(next == null && node is DisplayObjectContainer) { next = (node as DisplayObjectContainer).getChildByName(name); }
            node = next;
            i++;
         }
         return node as TextField;
      }

      private function fieldFace(param1:TextField):String
      {
         if(param1 == null) { return ""; }
         var fmt:TextFormat = null;
         try { fmt = param1.getTextFormat(); } catch(err:Error) { fmt = null; }
         if(fmt == null || fmt.font == null || String(fmt.font).length == 0) { fmt = param1.defaultTextFormat; }
         if(fmt == null || fmt.font == null) { return ""; }
         return String(fmt.font);
      }

      // The ways the parts list groups, in the order the list's switch and Settings
      // step through them. Each names the one field of a part its group headers come
      // from: maker, type, both (the type, with the makers inside each), tag. The
      // plugin accepts the same words (hsb_settings.h).
      internal static const GROUP_MODES:Array = ["off","maker","type","both","tag"];

      // off, maker, type, both, or tag. 0 and 1 are the older off and maker values.
      internal static function groupWord(param1:String):String
      {
         if(param1 == "1" || param1 == "maker") { return "maker"; }
         if(param1 == "type") { return "type"; }
         if(param1 == "both") { return "both"; }
         if(param1 == "tag") { return "tag"; }
         return "off";
      }

      internal function groupsBy():Boolean
      {
         return this.groupMode == "maker" || this.groupMode == "type" || this.groupMode == "both" || this.groupMode == "tag";
      }

      internal function groupLabel():String
      {
         if(this.groupMode == "maker") { return "BY MAKER"; }
         if(this.groupMode == "type") { return "BY TYPE"; }
         if(this.groupMode == "both") { return "TYPE + MAKER"; }
         if(this.groupMode == "tag") { return "BY TAG"; }
         return "GROUP";
      }

      internal function groupCaption():String
      {
         if(this.groupMode == "maker") { return "Maker"; }
         if(this.groupMode == "type") { return "Type"; }
         if(this.groupMode == "both") { return "Type, then maker"; }
         if(this.groupMode == "tag") { return "Tag"; }
         return "Off";
      }

      // Purpose: the group mode param2 steps after param1 in GROUP_MODES, wrapping at
      //    both ends. Inputs: a mode word and a step (1 next, -1 previous, 0 none).
      // Outputs: the mode word. The list's switch and Settings share it, so the two
      //    always step through the same modes in the same order.
      // Dependencies: GROUP_MODES. Author: Moragar. Last modified: 2026-12-13.
      internal static function groupAfter(param1:String, param2:int):String
      {
         var count:int = GROUP_MODES.length;
         var at:int = 0;
         var i:int = 0;
         while(i < count)
         {
            if(String(GROUP_MODES[i]) == param1) { at = i; }
            i++;
         }
         var n:int = at + param2;
         while(n < 0) { n += count; }
         while(n >= count) { n -= count; }
         return String(GROUP_MODES[n]);
      }

      // Purpose: cycle how the parts list groups, and save that choice.
      // Inputs: param1, 1 for the next mode and -1 for the previous. 0 leaves it.
      // Outputs: groupMode, and Layout/GroupByMaker in the player settings.
      // Dependencies: setSetting. The caller rebuilds the list. This is not per frame.
      internal function nextGroup(param1:int):void
      {
         this.groupMode = groupAfter(this.groupMode,param1);
         this.setSetting("Layout","GroupByMaker",this.groupMode);
      }

      // Purpose: map a [Panels] compact override key (e.g. "PowerCompact") to its card id.
      internal static function compactCardKey(param1:String):String
      {
         if(param1 == null || param1.length <= 7 || param1.substr(param1.length - 7) != "Compact") { return ""; }
         var id:String = param1.substring(0,param1.length - 7);
         return COMPACT_CARDS.indexOf(id) >= 0 ? id : "";
      }

      // Purpose: recompute the cached per-card compact flags once when settings change.
      // Never called per frame; paint functions read compactResolved directly.
      internal function syncCompactCache():void
      {
         var i:int = 0;
         while(i < COMPACT_CARDS.length)
         {
            var id:String = String(COMPACT_CARDS[i]);
            var v:int = this.cardCompact != null && this.cardCompact[id] != null ? int(this.cardCompact[id]) : -1;
            this.compactResolved[id] = v == 1 || (v < 0 && this.compact);
            i++;
         }
      }

      internal function isCompact(param1:String):Boolean
      {
         return this.compactResolved != null && this.compactResolved[param1] == true;
      }

      private function applyKey(param1:String, param2:String):void
      {
         var v:String = param2;
         switch(param1)
         {
            case "accent":
               // AccentColor=-1 in the ini means follow the HUD's accent; the swatch shown as
               // chosen then stays the default.
               if(int(v) == -1) { this.follow = true; }
               else { this.follow = false; this.accent = int(v); }
               break;
            case "hex": this.accentHex = v == "-" ? "" : v; break;
            case "core": this.coreFound = v == "1"; break;
            case "coreaccent": this.coreAccent = int(v); break;
            case "corehex": this.coreHex = v == "-" ? "" : v; break;
            case "probe": if(v == "1") { this.setDebug(1); } break;
            case "probeui": this.setProbeOverlay(v == "1"); break;
            case "fontstrip":
               this.fontStripOn = v == "1";
               if(this.fontStripOn) { this.fontProbe(); }
               else { this.clearFontProbe(); }
               break;
            case "margin": this.margin = clampInt(int(v),0,200); break;
            case "browserw": this.browserWidth = int(v) == 0 ? 0 : clampInt(int(v),HsbBrowser.BUILT_W,HsbBrowser.MAX_W); break;
            case "browserh": this.browserHeight = int(v) == 0 ? 0 : clampInt(int(v),HsbBrowser.BUILT_H,HsbBrowser.MAX_H); break;
            case "conflict": if(v == "1") { this.conflict = true; } break;
            case "starfiles": this.starFiles = v == "1"; break;
            case "keys": if(v == "0") { this.keyArrange = "0"; } break;
            case "opacity": this.opacity = clampNum(Number(v),0.4,1,1); break;
            case "compact": this.compact = v == "1"; this.syncCompactCache(); break;
            case "matchfont": this.matchHorizon = v != "0"; break;
            case "font": this.shipFont = v; break;
            case "horizon": this.horizonFound = v == "1"; break;
            case "horizonface": this.horizonFace = v == "-" ? "" : v; break;
            case "scale": this.uiScale = clampNum(Number(v),0.8,1.3,1); break;
            case "density": this.density = v == "detailed" ? "detailed" : "compact"; break;
            case "bymaker": this.groupMode = groupWord(v); break;
            case "remember": this.rememberLayout = v != "0"; break;
            case "partmenu": this.partMenu = v != "0"; break;
            case "autoflight": this.autoFlight = v != "0"; break;
            case "notice": this.showConflict = v != "0"; break;
            case "hangar": this.hangarRestyle = v == "1"; break;
            case "keyhide": this.keyHide = v; this.noteKeys(); break;
            case "keyfind": this.keyFind = v; this.noteKeys(); break;
            case "keyassign": this.keyAssign = v; this.noteKeys(); break;
            case "padassign":
               // A user event name is a plain word; anything else is the default.
               this.padAssign = /^[A-Za-z0-9_]{1,24}$/.test(v) ? v : "auto";
               this.resolveAssignPad();
               break;
            case "keyarrange": this.keyArrange = v; break;
            case "ArrangeBarX": this.barDx = Number(v); break;
            case "ArrangeBarY": this.barDy = Number(v); break;
            default:
               if(param1.indexOf("panel.") == 0)
               {
                  var pkey:String = param1.substring(6);
                  var cid:String = compactCardKey(pkey);
                  if(cid.length > 0)
                  {
                     var cv:int = v == "1" ? 1 : (v == "0" ? 0 : -1);
                     this.cardCompact[cid] = cv;
                     this.syncCompactCache();
                  }
                  else if(pkey != "Browser") { this.startOpen[pkey] = v != "0"; }
               }
               else if(param1.indexOf("col.") == 0) { if(HsbJson.safeKey(param1.substring(4))) { this.columnSets[param1.substring(4)] = v; } }
               else if(param1.indexOf("catpin.Pin") == 0 && param1.length == 11)
               {
                  // Slots arrive as Pin1..Pin4 in file order; a repeated slot keeps its first value.
                  var slot:int = int(param1.charAt(10));
                  if(slot >= 1 && slot <= 4)
                  {
                     if(this.catPinSlots == null) { this.catPinSlots = ["","","",""]; }
                     if(String(this.catPinSlots[slot - 1]).length == 0) { this.catPinSlots[slot - 1] = HsbBrowser.decodePin(v); }
                     var pins:Array = [];
                     var q:int = 0;
                     while(q < 4)
                     {
                        var pn:String = String(this.catPinSlots[q]);
                        if(pn.length > 0 && !HsbBrowser.pinListed(pins,pn)) { pins.push(pn); }
                        q++;
                     }
                     this.catPins = pins;
                  }
               }
               else { this.lay[param1] = v; }
         }
      }

      // Purpose: the accent in use. Follow uses the HUD's own index and hex (read by the DLL from
      //    the HUD ini) when the HUD is installed; otherwise the builder's own choice.
      // Inputs: none. Outputs: an RGB color. Dependencies: ACCENTS (the HUD's palette order).
      internal function accentColor():uint
      {
         var i:int = this.accent;
         var hex:String = this.accentHex;
         if(this.follow && this.coreFound && this.coreAccent >= 0)
         {
            i = this.coreAccent;
            hex = this.coreHex;
         }
         if(i == 13 && hex.length == 6)
         {
            var n:int = HsbKit.parseHex(hex);
            if(n >= 0) { return uint(n); }
         }
         if(i < 0 || i > 12) { i = 9; }
         return uint(ACCENTS[i]);
      }

      // Purpose: choose the label face from the current font settings.
      // Inputs: matchHorizon, shipFont, horizonFound, horizonFace.
      // Outputs: kit.face. Called on open and when Settings changes the font.
      //    Not called from a frame. A face that does not draw falls back inside useFace.
      // Author: Moragar. Last modified: 2026-12-28.
      internal function applyFont():void
      {
         if(this.kit == null) { return; }
         this.kit.matchHorizon = this.matchHorizon;
         this.kit.shipFont = this.shipFont;
         this.kit.horizonFound = this.horizonFound;
         this.kit.horizonFace = this.horizonFace;
         try { this.kit.useFace(); }
         catch(err:Error) { this.kit.face = "$MAIN_Font_Bold"; this.kit.faceFallback = true; }
         this.kit.refreshFaces();
      }

      // Re-applies colors, opacity and scale everywhere after a settings change.
      internal function restyle():void
      {
         if(this.kit == null) { return; }
         this.kit.accent = this.accentColor();
         this.kit.opacity = 0.94 * this.opacity;
         this.markAll();
      }

      internal function markAll():void
      {
         this.dirty = {"Power":true,"Module":true,"Credits":true,"Browser":true,"Stats":true,"Hints":true,"Cluster":true,"Colors":true,"Flight":true,"Notice":true,"Hangar":true,"Upgrade":true,"Rename":true,"Exit":true};
         if(this.hangar != null) { this.hangar.touchAll(); }
         if(this.browser != null) { this.browser.invalidate(); }
         this.settle();
      }

      internal function mark(param1:String):void
      {
         this.dirty[param1] = true;
         this.settle();
      }

      // Purpose: queue one setting for the DLL to merge into HorizonShipBuilder.user.ini.
      // Inputs: section, key, value (validated again by the DLL against its whitelist).
      // Outputs: a SET line; the write happens at saveSettings. Dependencies: WriteIniNow.
      internal function setSetting(param1:String, param2:String, param3:String):void
      {
         this.note("SET " + param1 + "." + param2 + "=" + param3);
      }

      internal function saveSettings():void
      {
         this.note("SET END");
      }

      private function build():void
      {
         this.layer = new Sprite();
         this.layer.name = "HsbPanels";
         this.layer.mouseEnabled = false;
         this.layer.mouseChildren = true;
         addChild(this.layer);
         this.power = this.box("HsbPower");
         this.card = this.box("HsbModule");
         this.flight = new HsbFlight(this.kit,this);
         this.layer.addChild(this.flight);
         this.credits = this.box("HsbCredits");
         this.cluster = this.box("HsbCluster");
         this.browser = new HsbBrowser(this.kit,this);
         this.layer.addChild(this.browser);
         if(this.pendingIndex != null)
         {
            this.browser.applyIndex(this.pendingIndex);
            this.pendingIndex = null;
         }
         if(this.pendingMakers)
         {
            this.pendingMakers = false;
            this.browser.makersReady();
         }
         this.colors = new HsbColors(this.kit,this);
         this.layer.addChild(this.colors);
         this.hints = this.box("HsbHints");
         this.stats = this.box("HsbStats");
         this.hangar = new HsbHangar(this.kit,this);
         this.hangar.attach(this.layer);
         this.upgrade = new HsbUpgrade(this.kit,this);
         this.layer.addChild(this.upgrade);
         this.notice = this.box("HsbNotice");
         // Last on the panel layer: the game's questions over every panel. The exit
         // question is the later of the two, so it draws over the rename card.
         this.rename = new HsbRename(this.kit,this);
         this.layer.addChild(this.rename);
         this.exit = new HsbExit(this.kit,this);
         this.layer.addChild(this.exit);
         this.popLayer = new Sprite();
         this.popLayer.name = "HsbPopups";
         this.popLayer.mouseEnabled = false;
         this.popLayer.mouseChildren = true;
         addChild(this.popLayer);
         this.scrim = new Sprite();
         this.scrim.name = "HsbScrim";
         this.scrim.mouseEnabled = true;
         this.scrim.mouseChildren = false;
         // The sheet is the topmost object while the part menu is open. A shape that
         // is not a button does not stop the editor's hover, so the sheet answers
         // that test. No listener, and the hand cursor stays off.
         this.scrim.buttonMode = true;
         this.scrim.useHandCursor = false;
         this.scrim.visible = false;
         this.popLayer.addChild(this.scrim);
         this.restyle();
      }

      private function box(param1:String):HsbBox
      {
         var b:HsbBox = new HsbBox(this.kit,param1);
         this.layer.addChild(b);
         return b;
      }

      private function listen():void
      {
         this.sub("PowerAllocation",function(param1:Object):void { dPower = param1; mark("Power"); });
         this.sub("ShipStats",function(param1:Object):void { dStats = param1; mark("Power"); mark("Stats"); mark("Module"); });
         this.sub("CostSummaryData",function(param1:Object):void { dCost = param1; mark("Credits"); mark("Module"); browser.invalidate(); hangarFeed("credits","",null); });
         this.sub("ModuleInfo",function(param1:Object):void { onModuleInfo(param1); });
         this.sub("ModuleVariant",function(param1:Object):void { dVariant = param1; mark("Module"); browser.invalidate(); });
         this.sub("ShipBuilderHelpList",function(param1:Object):void { dHelp = param1.aHelpList as Array; if(dHelp == null) { dHelp = []; } mark("Hints"); hangarFeed("prompts","",null); });
         this.sub("ControlMapData",function(param1:Object):void { onControlMap(param1); });
         this.sub("FlightCheckData",function(param1:Object):void { dFlight = param1; mark("Flight"); });
         this.sub("ColorInitializationData",function(param1:Object):void { dColorInit = param1; colors.onInit(param1); mark("Colors"); });
         this.sub("ColorSelectionData",function(param1:Object):void { dColorSel = param1; colors.onSelection(param1); mark("Colors"); });
         this.sub("ColorSwatchesRecentUI",function(param1:Object):void { colors.onRecent(param1.aSwatches as Array); mark("Colors"); });
         this.sub("ColorSwatchesHue",function(param1:Object):void { colors.onGradient(0,param1.aSwatches as Array); mark("Colors"); });
         this.sub("ColorSwatchesSaturation",function(param1:Object):void { colors.onGradient(1,param1.aSwatches as Array); mark("Colors"); });
         this.sub("ColorSwatchesBrightness",function(param1:Object):void { colors.onGradient(2,param1.aSwatches as Array); mark("Colors"); });
         this.sub("StaticData",function(param1:Object):void { dStatic = param1; });
         this.sub("HangarData",function(param1:Object):void { dHangar = param1; });
         this.listenHangar();
         this.listenUpgrade();
         this.listenRename();
         // The game fills its own exit clip from this feed first (it subscribed first),
         // then hides its prompt bar. The message type is kept for the card; the words
         // stay on the clip. The feed also arms a settle, so the card follows.
         var exitSelf:HorizonShipBuilder = this;
         this.sub("ExitConfirmationData",function(param1:Object):void { exitSelf.dExit = param1; exitSelf.mark("Exit"); });
         this.sub("PartEntries",function(param1:Object):void { browser.onParts(param1); });
         this.sub("UpgradeEntries",function(param1:Object):void { browser.onParts(param1); });
      }

      // Every feed is wrapped: one failing panel must not stop the others or the vanilla menu.
      private function sub(param1:String, param2:Function):void
      {
         var self:HorizonShipBuilder = this;
         try
         {
            BSUIDataManager.Subscribe(param1,function(param3:Object):void
            {
               var data:Object = null;
               try { data = param3.data; } catch(err:Error) { data = null; }
               if(data == null) { return; }
               self.settle();
               try { param2(data); }
               catch(err2:Error) { self.note("FEED " + param1 + " fault " + err2.errorID); }
            });
         }
         catch(err3:Error)
         {
            this.note("LISTEN miss " + param1);
         }
      }

      // Purpose: send one event to the game, exactly as the vanilla controls do.
      // Inputs: event name and its parameter object. Outputs: none.
      // Dependencies: BSUIDataManager.dispatchEvent and Shared.AS3.Events.CustomEvent.
      internal function send(param1:String, param2:Object):void
      {
         try
         {
            BSUIDataManager.dispatchEvent(new CustomEvent(param1,param2));
            if(this.debugOn) { this.note("SEND " + param1); }
         }
         catch(err:Error)
         {
            this.note("SEND fault " + param1 + " " + err.errorID);
         }
      }

      // Purpose: press a control of a hidden vanilla panel, so the vanilla handler runs as if the
      //    player clicked it and sends the game's event itself (the Flight Check tab bar selects
      //    the tab, then reports it). Inputs: the vanilla clip. Outputs: true when delivered.
      internal function clickNative(param1:EventDispatcher):Boolean
      {
         if(param1 == null) { return false; }
         try
         {
            param1.dispatchEvent(new MouseEvent(MouseEvent.CLICK));
            if(this.debugOn) { this.note("NATIVE click"); }
            return true;
         }
         catch(err:Error)
         {
            this.note("NATIVE click fault " + err.errorID);
         }
         return false;
      }

      // Purpose: roll the pointer onto a control of a hidden vanilla panel, so the vanilla
      //    handler runs as if the player moved the mouse there (the hangar page's system
      //    meters select a system on roll over). Inputs: the vanilla clip.
      // Outputs: true when delivered. Dependencies: the clip's own ROLL_OVER listener.
      // Author: Moragar. Last modified: 2026-12-09.
      internal function overNative(param1:EventDispatcher):Boolean
      {
         if(param1 == null) { return false; }
         try
         {
            param1.dispatchEvent(new MouseEvent(MouseEvent.ROLL_OVER));
            if(this.debugOn) { this.note("NATIVE over"); }
            return true;
         }
         catch(err:Error)
         {
            this.note("NATIVE over fault " + err.errorID);
         }
         return false;
      }

      // Purpose: press one of a covered vanilla panel's own prompt buttons, so the vanilla
      //    handler runs as if the player pressed the button's key and the game answers as
      //    it does for that key. Inputs: the vanilla clip and the button's user event.
      // Outputs: true when delivered. The clip gets the press and then the release
      //    through its own ProcessUserEvent, the road the game's document uses for it;
      //    its buttons act on the release. With Probe=1 one line with the event's name.
      // Dependencies: none. Called on a pointer press only.
      // Author: Moragar. Last modified: 2026-12-12.
      internal function pressNative(param1:Object, param2:String):Boolean
      {
         if(param1 == null || param2 == null || param2.length == 0) { return false; }
         try
         {
            param1.ProcessUserEvent(param2,true);
            param1.ProcessUserEvent(param2,false);
            if(this.debugOn) { this.note("NATIVE event " + param2); }
            return true;
         }
         catch(err:Error)
         {
            this.note("NATIVE event fault " + param2 + " " + err.errorID);
         }
         return false;
      }

      internal function sendHint(param1:String):void
      {
         if(param1 == null || param1.length == 0) { return; }
         this.send("ShipEditor_OnHintButtonActivated",{"buttonAction":param1});
      }

      // Purpose: find the event of a hint the game shows right now (for buttons that must do
      //    exactly what a game hint does, such as accepting colors).
      // Inputs: candidate event names in order of preference. Outputs: the first displayed
      //    hint's event that matches, or "" when the game shows none of them.
      // Dependencies: ShipBuilderHelpList (dHelp).
      // Purpose: find the game's Add-part hint event in ShipBuilderHelpList.
      //    Entering the builder does not send it. Inputs: dHelp. Outputs: the event
      //    name or "".
      internal function addHintEvent():String
      {
         var ev:String = this.hintEvent(["Add","AddModule","AddPart"]);
         if(ev.length > 0) { return ev; }
         var k:int = 0;
         while(this.dHelp != null && k < this.dHelp.length)
         {
            var hint:Object = this.dHelp[k];
            if(hint != null && hint.bDisplayed != false && hint.sEvent != null && hint.sText != null)
            {
               var txt:String = String(hint.sText).toLowerCase();
               if(txt == "$add" || txt == "add") { return String(hint.sEvent); }
            }
            k++;
         }
         return "";
      }

      internal function hintEvent(param1:Array):String
      {
         var i:int = 0;
         while(i < param1.length)
         {
            var k:int = 0;
            while(this.dHelp != null && k < this.dHelp.length)
            {
               var hint:Object = this.dHelp[k];
               if(hint != null && hint.bDisplayed != false && String(hint.sEvent) == String(param1[i])) { return String(hint.sEvent); }
               k++;
            }
            i++;
         }
         return "";
      }

      internal function hostClip():Object
      {
         return this.host;
      }

      // Purpose: a synchronous plugin call, the same path the maker list uses.
      // Inputs: the call name and the body. Outputs: the plugin's reply, or "".
      internal function callDll(param1:String, param2:String):String
      {
         var back:String = "";
         try
         {
            var code:Object = this.host != null ? this.host["BGSCodeObj"] : null;
            var fn:Function = code != null ? code["hsbDll"] as Function : null;
            if(fn != null)
            {
               var got:* = fn.call(code,param1,param2);
               if(got != null) { back = String(got); }
            }
         }
         catch(err:Error)
         {
         }
         return back;
      }

      // Purpose: open the Assign panel for the part the Selected Module card shows.
      // Inputs: none. Outputs: the panel, or nothing (and one note) when the card
      //    shows no part name; the button is then drawn dim (paintCard).
      // Dependencies: HsbBrowser.assignTarget, HsbAssign.open.
      // Author: Moragar. Last modified: 2026-12-11.
      internal function openAssign():void
      {
         if(this.browser == null) { return; }
         var row:Object = this.browser.assignTarget(true);
         if(row == null) { this.note("ASSIGN none"); return; }
         HsbAssign.open(this.kit,this,row);
         // What the panel was opened over, for a save that later fails: whether the
         // row is known by a form id, by a name key (the game gave no usable id, or
         // no list names the module) or by neither, where the pick came from, and
         // how many parts of one name it stands for. No part name is logged.
         var kind:String = HsbBrowser.isFormId(String(row.id)) ? "form" : (String(row.id).indexOf(HsbBrowser.NAME_KEY) == 0 ? "name" : "other");
         this.note("ASSIGN open id=" + kind + " pick=" + this.browser.pickSource() + " same=" + (row.twins is Array ? (row.twins as Array).length : 1));
      }

      // Purpose: the game's ModuleInfo feed: the module its card describes, or a
      //    hide.
      // Inputs: the feed's data. Outputs: dModule; the browser learns the part's
      //    numbers; the card and the hangar page's system card are marked. A hide
      //    is the game's own (the pointer left the module) and the card follows it.
      // Dependencies: HsbBrowser.learn, mark, hangarModule. Runs once per feed, not
      //    per frame. Author: Moragar. Last modified: 2026-12-12.
      internal function onModuleInfo(param1:Object):void
      {
         this.dModule = param1;
         this.browser.learn(param1);
         this.mark("Module");
         this.hangarModule(param1);
      }

      // Purpose: the game's ControlMapData feed: which button each user event is on,
      //    and which device is in use. The game sends it again when the player goes
      //    from the keyboard and mouse to a controller or back.
      // Inputs: the feed's data (vMappedEvents, uiController). Outputs: dControls and
      //    padUi; every panel is marked, so each key cap is drawn again with the
      //    labels of the device in use.
      // Dependencies: setPad, markAll. Runs once per feed, not per frame.
      // Author: Moragar. Last modified: 2026-12-12.
      internal function onControlMap(param1:Object):void
      {
         this.dControls = param1.vMappedEvents as Array;
         if(this.dControls == null) { this.dControls = []; }
         this.setPad(uint(param1.uiController),"feed");
         this.resolveAssignPad();
         this.noteKeys();
         this.markAll();
      }

      // True while the game says a controller is in use. Horizon's own keyboard keys
      // (Hide all, Find) are then drawn without a key cap, and a popup's close cap is
      // the game's Cancel button (closeCap).
      internal function get padOn():Boolean
      {
         return this.padUi > 0;
      }

      // Purpose: take the device the game reports. Inputs: its uiController value and
      //    where it was read ("feed": the ControlMapData feed, "doc": the game's own
      //    menu object, syncPad). Outputs: padUi. A change between the keyboard and a
      //    controller writes one log line (PAD ui= src= rows=), and with the probe on
      //    the controller's bindings (notePadMap). No button or key name is logged
      //    without the probe.
      // Dependencies: note, notePadMap. Runs on a feed or a settle frame that found a
      //    change.
      // Author: Moragar. Last modified: 2026-12-12.
      private function setPad(param1:uint, param2:String):void
      {
         var ui:uint = param1 == PAD_UNSET ? 0 : param1;
         var changed:Boolean = (ui > 0) != (this.padUi > 0);
         this.padUi = ui;
         if(!changed) { return; }
         this.note("PAD ui=" + ui + " src=" + param2 + " rows=" + (this.dControls != null ? this.dControls.length : 0));
         if(this.debugOn && ui > 0) { this.notePadMap(); }
      }

      // Purpose: follow the game's device between ControlMapData feeds. The game's
      //    menu object keeps the device in use too (uiController). When that value
      //    changes to the other kind of device than the feed last told Horizon, the
      //    bar would show the other device's keys until the next feed.
      // Inputs: none; reads host.uiController. Outputs: when the menu object's value
      //    changed since it was last seen and names the other kind of device, the
      //    control map is read again from the game's data (the same ControlMapData
      //    the feed carries), padUi follows, and every panel is marked. The latest
      //    change wins: a value that did not change never overrides a later feed, so
      //    the two cannot flip each other back and forth. The first value seen counts
      //    only when it names a controller (a menu object the game never updates
      //    stays on its first value and must not turn a controller's prompts off).
      //    Nothing when the menu object has no such value or the game has not set it.
      // Dependencies: setPad, markAll, BSUIDataManager.GetDataFromClient. Called from
      //    adapt, so on settle frames only: one read and one comparison there.
      // Author: Moragar. Last modified: 2026-12-12.
      private function syncPad():void
      {
         var ui:uint = PAD_UNSET;
         try
         {
            var told:* = this.host != null ? this.host["uiController"] : null;
            if(told != null) { ui = uint(told); }
         }
         catch(err:Error) { ui = PAD_UNSET; }
         if(ui == PAD_UNSET || ui == this.docUi) { return; }
         var first:Boolean = this.docUi == PAD_UNSET;
         this.docUi = ui;
         if((ui > 0) == (this.padUi > 0) || (first && ui == 0)) { return; }
         try
         {
            var live:Object = BSUIDataManager.GetDataFromClient("ControlMapData").data;
            if(live != null && live.vMappedEvents is Array) { this.dControls = live.vMappedEvents as Array; }
         }
         catch(err2:Error) { }
         this.setPad(ui,"doc");
         this.resolveAssignPad();
         this.noteKeys();
         this.markAll();
      }

      // Purpose: with the probe on, write which button the game has each user event
      //    on while a controller is in use, so the bindings of this menu can be read
      //    from one log. Inputs: none; reads dControls. Outputs: PADMAP lines of
      //    "context:event=button" pairs, PADMAP_PER_LINE to a line and at most
      //    PADMAP_LINES lines. Event, context and button names only.
      // Dependencies: note. Called by setPad on a switch to the controller, with the
      //    probe on. Author: Moragar. Last modified: 2026-12-12.
      private function notePadMap():void
      {
         var rows:Array = this.dControls != null ? this.dControls : [];
         var pairs:Array = [];
         var lines:int = 0;
         var i:int = 0;
         while(i < rows.length && lines < PADMAP_LINES)
         {
            var row:Object = rows[i];
            if(row != null)
            {
               var names:Array = row.aButtonName as Array;
               var button:String = names != null && names.length > 1 ? names.join("+") : String(row.strButtonName);
               var context:String = row.sContextName != null ? String(row.sContextName) : "";
               pairs.push((context.length > 0 ? context + ":" : "") + String(row.strUserEventName) + "=" + button);
            }
            i++;
            if(pairs.length == PADMAP_PER_LINE || (i == rows.length && pairs.length > 0))
            {
               this.note("PADMAP " + pairs.join(" "));
               pairs = [];
               lines++;
            }
         }
      }

      // Purpose: choose the controller event that opens Assign from the prompt bar.
      // Inputs: none; reads padAssign (Keys/AssignPad), padUi and the control map.
      // Outputs: padAssignEvent and padAssignButton. No event with the keyboard,
      //    when the setting is "0", or when "auto" finds no event with a button of
      //    its own. An event the player named is taken as given, with or without
      //    such a button: the player chose it. One log line when the answer
      //    changes, and one when a controller comes into use and has no button
      //    for it, with the reason (ASSIGN pad=<event|none> button=<name|none>
      //    set=<setting> [why=<unlisted|shared:event>]); the prompt bar is marked.
      //    Event and button names only.
      // Dependencies: padButton, note, mark. Runs when the control map, the device
      //    or the setting changes. Not per frame.
      // Author: Moragar. Last modified: 2026-12-12.
      private function resolveAssignPad():void
      {
         var ev:String = "";
         var button:String = "";
         var why:String = "";
         if(this.padUi > 0 && this.padAssign != "0" && this.padAssign.length > 0)
         {
            var auto:Boolean = this.padAssign == "auto";
            var names:Array = auto ? PAD_ASSIGN_EVENTS : [this.padAssign];
            var i:int = 0;
            while(i < names.length && ev.length == 0)
            {
               button = this.padButton(String(names[i]));
               if(button.length > 0 || !auto) { ev = String(names[i]); }
               else { why = this.padWhy; }
               i++;
            }
         }
         var changed:Boolean = ev != this.padAssignEvent || button != this.padAssignButton;
         this.padAssignEvent = ev;
         this.padAssignButton = button;
         var line:String = "ASSIGN pad=" + (ev.length > 0 ? ev : "none") + " button=" + (button.length > 0 ? button : "none") + " set=" + this.padAssign + (why.length > 0 ? " why=" + why : "");
         if(!changed && (!(this.padUi > 0) || line == this.padAssignNoted)) { return; }
         this.padAssignNoted = line;
         this.note(line);
         this.mark("Hints");
      }

      // Purpose: whether a row of the game's control map belongs to the ship builder.
      // Inputs: one row of ControlMapData.vMappedEvents. Outputs: true for a row of
      //    one of the builder's contexts (BUILDER_CONTEXT_STEMS, BUILDER_CONTEXTS) and
      //    for a row that names no context (it cannot be told apart, so it counts);
      //    false for every other context: its bindings do not act while the builder
      //    is up.
      // Dependencies: none. Called by padButton, padSharer and keyClash, which run
      //    when the control map, the device or a key setting changes, or a key state
      //    is published. Not per frame.
      // Author: Moragar. Last modified: 2026-12-12.
      private static function builderRow(param1:Object):Boolean
      {
         var context:String = param1.sContextName != null ? String(param1.sContextName).toLowerCase() : "";
         if(context.length == 0) { return true; }
         var i:int = 0;
         while(i < BUILDER_CONTEXTS.length)
         {
            if(context == String(BUILDER_CONTEXTS[i]).toLowerCase()) { return true; }
            i++;
         }
         i = 0;
         while(i < BUILDER_CONTEXT_STEMS.length)
         {
            if(context.indexOf(String(BUILDER_CONTEXT_STEMS[i]).toLowerCase()) == 0) { return true; }
            i++;
         }
         return false;
      }

      // Purpose: the button a controller event is on, when the button is that
      //    event's alone in this menu.
      // Inputs: a user event name. Outputs: the first button the game's control map
      //    lists for the event in a context of the builder (builderRow; an event
      //    may be listed in more than one) and gives to no other event there; ""
      //    when the map does not list the event with a button in such a context
      //    (padWhy "unlisted": the game would have no button to show for it) or
      //    every button of it is another builder event's too (padWhy
      //    "shared:<that event>").
      // Dependencies: ControlMapData (dControls), builderRow, padSharer. Called by
      //    resolveAssignPad. Author: Moragar. Last modified: 2026-12-12.
      private function padButton(param1:String):String
      {
         var rows:Array = this.dControls != null ? this.dControls : [];
         this.padWhy = "unlisted";
         var i:int = 0;
         while(i < rows.length)
         {
            var row:Object = rows[i];
            if(row != null && String(row.strUserEventName) == param1 && row.strButtonName != null && String(row.strButtonName).length > 0 && builderRow(row))
            {
               var other:String = this.padSharer(String(row.strButtonName),param1);
               if(other.length == 0)
               {
                  this.padWhy = "";
                  return String(row.strButtonName);
               }
               this.padWhy = "shared:" + other;
            }
            i++;
         }
         return "";
      }

      // The first other event the control map has on a button in a context of the
      // builder (builderRow), alone or as one of a pair; "" when the button is on no
      // event there but the one named. A binding outside the builder is not asked:
      // the View button is a gameplay action's too, and that action is not live here.
      private function padSharer(param1:String, param2:String):String
      {
         var rows:Array = this.dControls != null ? this.dControls : [];
         var i:int = 0;
         while(i < rows.length)
         {
            var row:Object = rows[i];
            if(row != null && String(row.strUserEventName) != param2 && builderRow(row))
            {
               var names:Array = row.aButtonName as Array;
               if(String(row.strButtonName) == param1 || (names != null && names.indexOf(param1) >= 0)) { return String(row.strUserEventName); }
            }
            i++;
         }
         return "";
      }

      // Purpose: the key cap of the ASSIGN prompt on the bottom bar. Inputs: none.
      // Outputs: with a controller, the label of padAssignButton, the button that
      //    is the event's alone; for an event the player named that has no such
      //    button, the button the control map names for it, or "" when it names
      //    none. "" with no event in use. With the keyboard, the Assign key, or ""
      //    when it is off or the game uses that key in this menu.
      // Dependencies: buttonLabel, keyName, keyClash. Runs when the prompt bar is
      //    painted. Author: Moragar. Last modified: 2026-12-12.
      internal function assignCap():String
      {
         if(this.padUi > 0)
         {
            if(this.padAssignEvent.length == 0) { return ""; }
            return this.padAssignButton.length > 0 ? buttonLabel(this.padAssignButton,true) : this.keyName(this.padAssignEvent);
         }
         if(this.keyAssign == null || this.keyAssign.length != 1 || this.keyAssign == "0") { return ""; }
         return this.keyClash(this.keyAssign).length > 0 ? "" : this.keyAssign;
      }

      // Purpose: tell the parts list whether an Accept that reaches the game's list
      //    belongs to a Horizon popup. Inputs: none. Outputs: true while Horizon holds
      //    the input (a popup is open or on its way) and for DOUBLE_FRAMES after a
      //    popup acted on Accept: the same press may reach the game's list after the
      //    popup closed, and must not act there a second time.
      // Dependencies: capturing, frame, lastOk. Called on an Enter release on the
      //    game's list (HsbBrowser.acceptKey). Not per frame.
      // Author: Moragar. Last modified: 2026-12-12.
      internal function acceptBusy():Boolean
      {
         return this.capturing() || this.frame() - this.lastOk < DOUBLE_FRAMES;
      }

      // Purpose: the key cap a Horizon popup shows on its close button. Inputs: none.
      // Outputs: "ESC" with the keyboard, as before; with a controller the button the
      //    game has Cancel on, or "B" when the control map does not name one.
      // Dependencies: padUi, keyName. Runs when a popup is painted.
      // Author: Moragar. Last modified: 2026-12-12.
      internal function closeCap():String
      {
         if(!(this.padUi > 0)) { return "ESC"; }
         var cap:String = this.keyName("Cancel");
         return cap.length > 0 ? cap : "B";
      }

      // Purpose: the first row of the game's control map that has a keyboard key.
      // Inputs: a one-character key label; true for a row of the builder's contexts
      //    (builderRow), false for a row of any other context. Outputs: the row, or
      //    null when no such row has the key, the key is off ("0") or a controller is
      //    in use (the map then names controller buttons).
      // Dependencies: ControlMapData (dControls), pcLabel, builderRow. Called by
      //    keyClash and noteKeys. Author: Moragar. Last modified: 2026-12-12.
      private function keyRow(param1:String, param2:Boolean):Object
      {
         if(param1 == null || param1.length != 1 || param1 == "0" || this.dControls == null || this.padUi > 0) { return null; }
         var want:String = param1.toUpperCase();
         var i:int = 0;
         while(i < this.dControls.length)
         {
            var row:Object = this.dControls[i];
            if(row != null && pcLabel(String(row.strButtonName)).toUpperCase() == want && builderRow(row) == param2) { return row; }
            i++;
         }
         return null;
      }

      // Purpose: tell whether a Horizon key is also mapped by the game in this menu.
      // Inputs: a one-character key label. Outputs: the game's event name, or "" when
      //    free. Only the contexts the game runs in the ship builder count: the control
      //    map lists gameplay and flight keys too, and a key bound there does nothing
      //    while the builder is open. (Asking every context gave the Hide all key, H,
      //    to a gameplay action, so the plugin was never told to watch for it.)
      // Dependencies: keyRow; keyboard names only.
      // Author: Moragar. Last modified: 2026-12-12.
      internal function keyClash(param1:String):String
      {
         var row:Object = this.keyRow(param1,true);
         return row != null ? String(row.strUserEventName) : "";
      }

      // Purpose: with the probe on, one log line that says which of Horizon's three
      //    keys are live, so a key that does nothing can be explained from the log
      //    alone. Nothing is read or written without the probe, as for the
      //    controller's bindings (notePadMap).
      // Inputs: none; reads the three key settings and the control map. Outputs: when
      //    the answer changed, KEYS hide=<on|off|game:event> find=<...> assign=<...>
      //    [outside=<hide|find|assign>:<context>:<event>,...]: on for a key Horizon
      //    watches for, off for a key turned off, game:<event> for a key left to the
      //    game because a builder context has it. outside= lists a key another context
      //    of the game has too, which does not take it from Horizon. The game's event
      //    and context names only: the log never holds a key name, so the keys
      //    themselves are not written.
      // Dependencies: keyRow, note. Called when the control map, the device or a key
      //    setting changes, and when the probe is turned on. Not per frame.
      // Author: Moragar. Last modified: 2026-12-12.
      internal function noteKeys():void
      {
         if(!this.debugOn) { return; }
         var names:Array = ["hide","find","assign"];
         var keys:Array = [this.keyHide,this.keyFind,this.keyAssign];
         var line:String = "KEYS";
         var outside:Array = [];
         var i:int = 0;
         while(i < keys.length)
         {
            var key:String = String(keys[i]);
            var live:Boolean = key.length == 1 && key != "0";
            var row:Object = live ? this.keyRow(key,true) : null;
            line += " " + names[i] + "=" + (!live ? "off" : (row != null ? "game:" + String(row.strUserEventName) : "on"));
            var other:Object = live ? this.keyRow(key,false) : null;
            if(other != null) { outside.push(names[i] + ":" + String(other.sContextName) + ":" + String(other.strUserEventName)); }
            i++;
         }
         if(outside.length > 0) { line += " outside=" + outside.join(","); }
         if(line == this.keysNoted) { return; }
         this.keysNoted = line;
         this.note(line);
      }

      // The character code the DLL watches for a Horizon key; 0 when off or taken by the game.
      private function keyCode(param1:String):int
      {
         if(param1 == null || param1.length != 1 || param1 == "0") { return 0; }
         if(this.keyClash(param1).length > 0) { return 0; }
         return param1.toUpperCase().charCodeAt(0);
      }

      // Purpose: the key the game has bound to an event, as a key cap label.
      // Inputs: the user event name. Outputs: "" when the control map has no such
      //    event; else a label HsbKit.keycap can always show: plain text, or the
      //    arrow and PlayStation symbols it draws as shapes. Two buttons bound to one
      //    event give both labels with a space between.
      // Dependencies: ControlMapData (dControls), padUi, buttonLabel. Runs when a
      //    panel that shows a key is painted. Not per frame.
      // Author: Moragar. Last modified: 2026-12-09.
      internal function keyName(param1:String):String
      {
         if(param1 == null || this.dControls == null) { return ""; }
         var pad:Boolean = this.padUi > 0;
         var i:int = 0;
         while(i < this.dControls.length)
         {
            var row:Object = this.dControls[i];
            if(row != null && String(row.strUserEventName) == param1)
            {
               var names:Array = row.aButtonName as Array;
               if(names == null || names.length <= 1) { return buttonLabel(String(row.strButtonName),pad); }
               // The game names a pair in one word ("DPad_LR"); when it has no such
               // name, each button is labeled on its own.
               var joined:String = String(names.join(""));
               if(known(joined,pad)) { return buttonLabel(joined,pad); }
               var parts:Array = [];
               var n:int = 0;
               while(n < names.length)
               {
                  var one:String = buttonLabel(String(names[n]),pad);
                  if(one.length > 0) { parts.push(one); }
                  n++;
               }
               return parts.join(" ");
            }
            i++;
         }
         return "";
      }

      // The game maps controller names to glyph-font letters (Xbox X is "C"); without that font
      // the plain button name is the readable choice. The arrows and the PlayStation symbols
      // are characters the label face lacks: HsbKit.keycap draws them as shapes.
      private static const PAD_LABELS:Object = {"Xenon_A":"A","Xenon_B":"B","Xenon_X":"X","Xenon_Y":"Y","Xenon_L1":"LB","Xenon_R1":"RB","Xenon_L2":"LT","Xenon_R2":"RT","Xenon_LS":"LS","Xenon_RS":"RS","Xenon_L3":"L3","Xenon_R3":"R3","Xenon_Start":"MENU","Xenon_Select":"VIEW","PSN_A":"\u2715","PSN_B":"\u25CB","PSN_X":"\u25A1","PSN_Y":"\u25B3","PSN_L1":"L1","PSN_R1":"R1","PSN_L2":"L2","PSN_R2":"R2","DPad_Left":"\u2190","DPad_Right":"\u2192","DPad_Up":"\u2191","DPad_Down":"\u2193","DPad_LR":"\u2190 \u2192","DPad_UD":"\u2191 \u2193","Left":"\u2190","Right":"\u2192","Up":"\u2191","Down":"\u2193"};

      // True when a button name has a label of its own: a controller name in PAD_LABELS,
      // or a keyboard name the game's table maps.
      private static function known(param1:String, param2:Boolean):Boolean
      {
         if(param2) { return PAD_LABELS[param1] != null; }
         var mapped:* = null;
         try { mapped = GlobalFunc.NameToTextMap["PC" + param1]; } catch(err:Error) { mapped = null; }
         return mapped != null;
      }

      // Purpose: one button name as a key cap label. Inputs: the control map's button
      //    name and whether the controller is in use. Outputs: the label.
      // Dependencies: padLabel, pcLabel.
      private static function buttonLabel(param1:String, param2:Boolean):String
      {
         return param2 ? padLabel(param1) : pcLabel(param1);
      }

      private static function padLabel(param1:String):String
      {
         if(PAD_LABELS[param1] != null) { return String(PAD_LABELS[param1]); }
         return shownOrNone(param1.replace("Xenon_","").replace("PSN_",""));
      }

      // Purpose: the last check on a button name used as a label. Inputs: the name.
      // Outputs: the name when the key cap can show every character of it, else ""
      //    (the hint is then drawn without a cap, as for an event with no key).
      // Dependencies: HsbKit.capDrawable.
      // Author: Moragar. Last modified: 2026-12-09.
      private static function shownOrNone(param1:String):String
      {
         return HsbKit.capDrawable(param1) ? param1 : "";
      }

      // The arrow keys by the names the control map may use for them. They are labeled
      // here, before the game's table is asked, and drawn as shapes by HsbKit.keycap.
      private static const PC_ARROWS:Object = {"Left":"\u2190","Right":"\u2192","Up":"\u2191","Down":"\u2193","LeftArrow":"\u2190","RightArrow":"\u2192","UpArrow":"\u2191","DownArrow":"\u2193"};

      // Purpose: a keyboard or mouse button name as a key cap label.
      // Inputs: the control map's button name ("Left", "Tab", "q").
      // Outputs: a label the key cap can always show:
      //    1. an arrow key is an arrow symbol (keycap draws it);
      //    2. the game's own label for the key (GlobalFunc.NameToTextMap) when it is a
      //       word the label face has ("Tab"), arrows, or punctuation for a key named
      //       by a word ("," for Comma);
      //    3. else the key's own letter in capitals, or the button name as text,
      //       when the label face has those characters. A one-character name is
      //       checked like any other: a capital the face lacks gives the character
      //       as named, and a name the face cannot show gives "" (no cap).
      //    The game's table also holds one-letter codes of its key glyph font and
      //    symbols outside the label face. In Horizon's face a code would show as that
      //    letter and a missing symbol as an empty box, which is what the variant
      //    hints showed for the arrow keys; neither is ever returned.
      // Dependencies: GlobalFunc.NameToTextMap, HsbKit.capDrawable and capShapes.
      // Author: Moragar. Last modified: 2026-12-09.
      private static function pcLabel(param1:String):String
      {
         if(PC_ARROWS[param1] != null) { return String(PC_ARROWS[param1]); }
         var mapped:* = null;
         try { mapped = GlobalFunc.NameToTextMap["PC" + param1]; } catch(err:Error) { mapped = null; }
         var text:String = mapped != null ? String(mapped) : "";
         if(text.length > 0 && HsbKit.capDrawable(text))
         {
            if(text.length > 1 || param1.length == 1 || HsbKit.capShapes(text) != null) { return text; }
            var c:String = text.toLowerCase();
            var code:Boolean = (c >= "a" && c <= "z") || (c >= "0" && c <= "9");
            if(!code) { return text; }
         }
         if(param1.length == 1)
         {
            var capital:String = param1.toUpperCase();
            if(HsbKit.capDrawable(capital)) { return capital; }
         }
         return shownOrNone(param1);
      }

      private function clip(param1:String):DisplayObject
      {
         var out:DisplayObject = null;
         try { out = this.host[param1] as DisplayObject; } catch(err:Error) { out = null; }
         return out;
      }

      // Shown means the vanilla code asked for this clip: visible itself and in every parent.
      private function nativeOn(param1:String):Boolean
      {
         var c:DisplayObject = this.clip(param1);
         if(c == null) { return false; }
         var node:DisplayObject = c;
         var depth:int = 0;
         while(node != null && depth < 8)
         {
            if(!node.visible) { return false; }
            if(node == this.host) { return true; }
            node = node.parent;
            depth++;
         }
         return true;
      }

      // Purpose: on each settle frame, mirror which vanilla panels the game shows, keep the
      //    matching vanilla clips alive but unseen (alpha 0, children off the mouse), and redraw
      //    what changed. The visibility object is created once. In the vanilla menu every
      //    .visible write on these clips runs inside a BSUIDataManager feed handler (HangarData,
      //    PartEntries, UpgradeEntries, FlightCheckData, ColorInitializationData, StaticData,
      //    ModuleInfo, ExitConfirmationData) or its constructor and onAddedToStage. The movie
      //    subscribes to the same feeds, and each one arms a settle, so the mirror runs after the
      //    vanilla handler without a per-frame poll.
      // Why alpha and not visible=false: vanilla gates its own work on .visible (the palette's
      //    preview event and controller routing), so hiding with visible would stop the game.
      // The native callback is not on the document yet. Keep the vanilla clips clickable and
      // the Horizon layer off the mouse. The next successful hsbDll brings the layer back.
      // The game's own list is what the player sees until then, so the keys on a Moved-here
      // row go back to it and it takes input again (adapt paints nothing while this holds).
      public function callbackDown():void
      {
         this.settle();
         this.callbackLive = false;
         if(this.callbackHeld) { return; }
         this.callbackHeld = true;
         if(this.browser != null) { this.browser.endKeys("callback"); }
         var key:String;
         for(key in COVERS)
         {
            var names:Array = COVERS[key] as Array;
            var i:int = 0;
            while(i < names.length) { this.cover(String(names[i]),false); i++; }
         }
         this.layer.visible = false;
         this.layer.mouseChildren = false;
         this.note("CALLBACK down");
      }

      public function callbackUp():void
      {
         this.settle();
         if(!this.callbackHeld && this.callbackLive) { return; }
         this.callbackLive = true;
         this.callbackHeld = false;
         this.layer.visible = true;
         this.layer.mouseChildren = true;
         this.note("CALLBACK up");
      }

      // The plugin calls this once the native function is in place, so a late install
      // still delivers the ready ping. It is not called on an idle frame.
      public function wake():void
      {
         this.settle();
         this.exchange();
      }

      // Purpose: subscribe to the hangar page's feeds (the first Ship Services screen): the
      //    ones the game's own ship header, system meters and overview card read.
      // Inputs: none. Outputs: the latest data of each kept for HsbHangar, and only the
      //    cards that show it marked for a repaint (hangarFeed).
      // Dependencies: sub (a feed the game does not have is logged once as LISTEN miss and
      //    the page then stays the game's own, see hangarReady). The provider and field
      //    names are listed in docs/mockups/ship_services_plan.md.
      // Author: Moragar. Last modified: 2026-12-09.
      private function listenHangar():void
      {
         var self:HorizonShipBuilder = this;
         this.sub("ShipNameData",function(param1:Object):void { self.dShipName = param1; self.hangarFeed("name","ShipNameData",param1); });
         this.sub("ShipCountData",function(param1:Object):void { self.dShipCount = param1; self.hangarFeed("name","ShipCountData",param1); });
         this.sub("ShipStatsData",function(param1:Object):void { self.dShipStats = param1; self.hangar.touch("info"); self.hangarFeed("systems","ShipStatsData",param1); });
         this.sub("ShipHangarPowerAllocationData",function(param1:Object):void { self.dHangarPower = param1; self.hangarFeed("systems","ShipHangarPowerAllocationData",param1); });
         // The game answers a system selection with this one (it hides its ship overview)
         // and with ModuleInfo (it fills its module card, see hangarModule): the info card
         // changes and the Ship Systems card re-reads which of the game's meters is selected.
         this.sub("ShipHangarModuleInfoData",function(param1:Object):void { self.dHangarInfo = param1; self.hangar.touch("systems"); self.hangarFeed("info","ShipHangarModuleInfoData",param1); });
      }

      // Purpose: subscribe to the feed of the Upgrade Ship screen's system strip, the one
      //    the game's own strip reads. Inputs: none. Outputs: the latest list kept for
      //    HsbUpgrade and the strip marked for a repaint. The game fills its own strip from
      //    this feed first (it subscribed first), so the repaint reads the game's entries
      //    as they are after the feed.
      // Dependencies: sub (a feed the game does not have is logged once as LISTEN miss and
      //    the strip then stays the game's own, see upgradeReady), mark.
      // Author: Moragar. Last modified: 2026-12-11.
      private function listenUpgrade():void
      {
         var self:HorizonShipBuilder = this;
         this.sub("SystemUpgradeData",function(param1:Object):void { self.dUpgrade = param1; self.mark("Upgrade"); });
      }

      // Purpose: subscribe to the three feeds of the Rename Ship screen, the ones the
      //    game's own screen reads: it opens or closes, typing starts or ends, the name
      //    changed. Inputs: none. Outputs: the rename card marked for a repaint; nothing
      //    of a feed is kept, because the card reads the game's own name field, which the
      //    game has filled from the feed first (it subscribed first).
      // Dependencies: sub (each feed arms a settle; a feed the game does not have is
      //    logged once as LISTEN miss), mark, HsbRename.FEEDS.
      // Author: Moragar. Last modified: 2026-12-12.
      private function listenRename():void
      {
         var self:HorizonShipBuilder = this;
         var i:int = 0;
         while(i < HsbRename.FEEDS.length)
         {
            this.sub(String(HsbRename.FEEDS[i]),function(param1:Object):void { self.mark("Rename"); });
            i++;
         }
      }

      // Purpose: one feed of the hangar page arrived.
      // Inputs: the hangar card it changes (name, credits, systems, info, prompts); the
      //    feed's name and data for the Probe=1 log ("" and null for a feed the builder
      //    already logs).
      // Outputs: that card marked for a repaint, and a paint armed only while Horizon draws
      //    the page (entering the page repaints every card anyway). With Probe=1, one line
      //    with the feed's field names, once per set of names (a feed that goes back and
      //    forth between two sets logs two lines in all, and a session at most
      //    HANGAR_SHAPE_LINES): names only, never a value, so no ship name is logged.
      // Dependencies: HsbHangar.touch, mark, HsbHangar.shapeOf.
      // Author: Moragar. Last modified: 2026-12-09.
      private function hangarFeed(param1:String, param2:String, param3:Object):void
      {
         if(this.hangar != null) { this.hangar.touch(param1); }
         if(this.vis.Hangar == true) { this.mark("Hangar"); }
         if(this.debugOn && param2.length > 0)
         {
            var shape:String = HsbHangar.shapeOf(param3);
            var seen:String = param2 + " " + shape;
            if(this.hangarShapes[seen] != true && this.hangarShapeCount < HANGAR_SHAPE_LINES)
            {
               this.hangarShapes[seen] = true;
               this.hangarShapeCount++;
               this.note("HANGAR data " + param2 + " keys=" + shape);
            }
         }
      }

      // Purpose: the ModuleInfo feed arrived. The game fills its module card from it on the
      //    hangar page too (a system is selected there), so the hangar's info card follows it.
      // Inputs: the feed's data (already kept as dModule by the caller).
      // Outputs: the info card marked for a repaint (hangarFeed). With Probe=1 the feed's
      //    field names are logged only while the game shows the hangar panel, so the
      //    builder, where this feed arrives on every part, adds no log lines. Without
      //    Probe=1 the panel is not looked at: the feed costs one mark here.
      // Dependencies: hangarFeed, nativeOn. Author: Moragar. Last modified: 2026-12-09.
      private function hangarModule(param1:Object):void
      {
         this.hangarFeed("info",this.debugOn && this.nativeOn("HangarInfoPanel_mc") ? "ModuleInfo" : "",param1);
      }

      // The most "HANGAR data" lines one session logs (Probe=1): the game's feeds have a
      // handful of field sets between them, so this is only a guard for the log's size.
      private static const HANGAR_SHAPE_LINES:int = 24;
      // How many of the document's clip names the Probe=1 lines list, and the longest such line.
      private static const HANGAR_DOC_NAMES:int = 80;
      private static const NAME_LINE:int = 400;
      // The game's Repair hold button. The game hides it by its own flag and by fading it,
      // so it counts as shown only when it is not faded out (hangarYield).
      private static const REPAIR_CLIP:String = "RepairMeter_mc";
      // Other pages and controls of the movie that can be up over the hangar page. While one
      // shows, the hangar page stays the game's own, so the two never mix (the rename screen
      // only while it is the game's own, see hangarYield). The last two are
      // the game's Repair hold button and its wait spinner: Horizon's cards take every press
      // on them and are drawn over the game's clips, so under a card the button could not be
      // held and the spinner could not be seen.
      private static const HANGAR_YIELDS:Array = ["SystemUpgrade_mc","ShipRename_mc","ExitConfirmation_mc","FlightCheck_mc","ColorPicker_mc","ModulePalette_mc","PowerAllocation_mc","RepairMeter_mc","Spinner_mc"];

      // Purpose: log a comma-separated list of names in lines of at most NAME_LINE characters,
      //    cut between names, so a long list is never cut by the log's line length.
      // Inputs: the line's prefix and the list. Outputs: one or more log lines, each with
      //    the prefix. Dependencies: note. Probe=1 only (the caller checks).
      private function noteNames(param1:String, param2:String):void
      {
         var names:Array = param2.split(",");
         var line:String = "";
         var i:int = 0;
         while(i < names.length)
         {
            var name:String = String(names[i]);
            if(line.length > 0 && line.length + 1 + name.length > NAME_LINE)
            {
               this.note(param1 + line);
               line = "";
            }
            line += (line.length > 0 ? "," : "") + name;
            i++;
         }
         this.note(param1 + line);
      }

      // Purpose: whether one of the game's other pages or controls (HANGAR_YIELDS) is up, so
      //    the hangar page must stay the game's own.
      // Inputs: the clip's name. Outputs: true when the game shows it: visible itself and
      //    in every parent, and for the Repair hold button also not faded out. The rename
      //    screen and the exit question do not count while Horizon draws them (wantVis,
      //    which adapt decides first on the same pass): the page and the card are then
      //    both Horizon's.
      // Dependencies: nativeOn, clip. Called from hangarReady only, on settle frames.
      // Author: Moragar. Last modified: 2026-12-14.
      private function hangarYield(param1:String):Boolean
      {
         if(!this.nativeOn(param1)) { return false; }
         // The rename screen and the exit question Horizon draws sit over the page as
         // Horizon's own cards. The game's own of either still yields the page.
         if(this.wantVis.Rename == true && param1 == HsbRename.CLIP) { return false; }
         if(this.wantVis.Exit == true && param1 == HsbExit.CLIP) { return false; }
         if(param1 != REPAIR_CLIP) { return true; }
         var c:DisplayObject = this.clip(param1);
         return c != null && c.alpha > 0;
      }

      // Purpose: whether Horizon draws the hangar page on this pass.
      // Inputs: none (the HangarRestyle setting, the game's clips, the latest hangar feeds).
      // Outputs: true when the setting is on, no other page or control of the game is up
      //    (hangarYield; the Repair hold button and the wait spinner among them), no
      //    card failed to draw this visit, the game is not showing vehicles there
      //    (why=vehicle) and HsbHangar.gate finds every clip and field the cards read. When
      //    the answer or its reason changes, one log line: "HANGAR styled" or "HANGAR
      //    vanilla why=<what is missing>"; with Probe=1 also the game's clip names there
      //    (the hangar panel's, its power panel's and the document's) and, while the
      //    setting is off, what the gate would answer ("why=off gate=ok").
      // Dependencies: called from adapt() only while the game shows HangarInfoPanel_mc, so
      //    it runs on settle frames after an event, never on an idle frame.
      // Author: Moragar. Last modified: 2026-12-10.
      private function hangarReady():Boolean
      {
         var panel:Object = this.clip("HangarInfoPanel_mc");
         var why:String = "";
         if(!this.hangarRestyle) { why = "off"; }
         else if(this.hangarFault) { why = "fault"; }
         else
         {
            var i:int = 0;
            while(i < HANGAR_YIELDS.length && why.length == 0)
            {
               if(this.hangarYield(String(HANGAR_YIELDS[i]))) { why = "page:" + HANGAR_YIELDS[i]; }
               i++;
            }
            if(why.length == 0) { why = HsbHangar.gate(panel,this.dShipName,this.dShipCount,this.dShipStats,this.dHangarPower,this.dHangar); }
         }
         // Probe=1 with the page off: also say what the gate would answer ("off gate=ok" or
         // "off gate=<what is missing>"), so one session on the game's own page shows whether
         // this game version has everything the cards read, with nothing of Horizon drawn.
         if(why == "off" && this.debugOn)
         {
            var would:String = HsbHangar.gate(panel,this.dShipName,this.dShipCount,this.dShipStats,this.dHangarPower,this.dHangar);
            why = "off gate=" + (would.length == 0 ? "ok" : would);
         }
         if(why != this.hangarWhy)
         {
            this.hangarWhy = why;
            this.note(why.length == 0 ? "HANGAR styled" : "HANGAR vanilla why=" + why);
            // Probe=1: the clip names of this game version's page (names only), so a clip
            // the page does not know, such as one a game update added, shows in the log.
            if(this.debugOn)
            {
               this.noteNames("HANGAR clips panel=",HsbHangar.childNames(panel));
               this.noteNames("HANGAR clips power=",HsbHangar.childNames(HsbHangar.child(panel,"PowerPanel_mc")));
               this.noteNames("HANGAR clips doc=",HsbHangar.childNames(this.host,HANGAR_DOC_NAMES));
            }
         }
         return why.length == 0;
      }

      private function adapt():void
      {
         if(this.conflict)
         {
            this.standDown();
            return;
         }
         if(this.callbackHeld) { return; }
         this.syncPad();
         var hangar:Boolean = this.nativeOn("HangarInfoPanel_mc");
         var builder:Boolean = this.nativeOn("PowerAllocation_mc");
         var colorOn:Boolean = this.nativeOn("ColorPicker_mc");
         var flightOn:Boolean = this.nativeOn("FlightCheck_mc");
         var want:Object = this.wantVis;
         want.Power = builder && !hangar;
         // The card is the game's module card, or Horizon's own for a listed part the
         // game is not describing (a saved row under the pointer or the keys).
         if(this.browser.previewMoved()) { this.dirty.Module = true; }
         want.Module = (this.nativeOn("ModuleInfoCard_mc") || this.browser.previewRow() != null) && !hangar && !flightOn;
         want.Credits = this.nativeOn("CostSummary_mc") && !hangar;
         want.Browser = (this.nativeOn("ModulePalette_mc") || flightOn) && !hangar && !colorOn;
         want.Stats = this.nativeOn("ShipStatsFooter_mc") && !hangar;
         want.Hints = this.nativeOn("ButtonBar_mc") && !hangar;
         want.Cluster = (builder || colorOn) && !hangar;
         want.Colors = colorOn && !hangar;
         want.Flight = flightOn && !hangar;
         // The Rename Ship screen, in the builder and on the hangar page: drawn only while
         // the game shows its own and everything the card reads is there; otherwise it
         // is the game's screen. Decided before the hangar page, which stays Horizon's
         // under a rename card Horizon draws and goes back to the game under the game's.
         var renameUp:Boolean = this.rename != null && this.nativeOn(HsbRename.CLIP);
         if(!renameUp) { this.renameWhy = "-"; }
         want.Rename = renameUp && this.renameReady();
         // A letter typed, the caret or the mark moved: the card follows the game's field.
         if(want.Rename == true && this.rename.moved()) { this.dirty.Rename = true; }
         // The exit question, in the builder and on the hangar page: drawn only while
         // the game shows its own and everything the card reads is there. Decided
         // before the hangar page, which stays Horizon's under a card Horizon draws.
         var exitOn:Boolean = this.exit != null && this.nativeOn(HsbExit.CLIP);
         if(!exitOn) { this.exitWhy = "-"; }
         want.Exit = exitOn && this.exitReady();
         // Entering Ship Builder never opens the parts list by itself: the game centers the
         // ship under the 3D cursor on entry, so an Add sent here would open the list on the
         // snap point under the cursor and narrow the category ring. The list opens when the
         // player presses Add, as in vanilla. The parts window then opens unfolded.
         // The hangar page: Horizon draws it only when everything its cards read is there;
         // otherwise it is the game's own page, as before.
         var styled:Boolean = hangar && this.hangarReady();
         if(!hangar) { this.hangarWhy = "-"; }
         want.Hangar = styled;
         // The credits and the prompt bar are the game's clips shared with the builder: each
         // is replaced only while the game shows it and its feed has what the card draws.
         var creditsOn:Boolean = styled && this.dCost != null && this.dCost.uPlayerCredits != null && this.nativeOn("CostSummary_mc");
         var promptsOn:Boolean = styled && this.dHelp != null && this.dHelp.length > 0 && this.nativeOn("ButtonBar_mc");
         if(creditsOn != this.hangar.creditsOn || promptsOn != this.hangar.promptsOn)
         {
            this.hangar.creditsOn = creditsOn;
            this.hangar.promptsOn = promptsOn;
            this.hangar.touch("credits");
            this.hangar.touch("prompts");
            this.dirty.Hangar = true;
         }
         // The game's module card, which it shows on this page for a selected system, is
         // replaced the same way: only while the game shows it and its feed has the name.
         var cardOn:Boolean = styled && this.nativeOn("ModuleInfoCard_mc") && HsbHangar.has(this.dModule,"sModuleName");
         if(cardOn != this.hangar.cardOn)
         {
            this.hangar.cardOn = cardOn;
            this.hangar.touch("info");
            this.dirty.Hangar = true;
         }
         // A system picked with a key the game handled itself: the card follows the game.
         if(styled && this.hangar.selectionMoved()) { this.dirty.Hangar = true; }
         // The Upgrade Ship screen's system strip: drawn only while the game shows its own
         // and everything the cells read is there; otherwise it is the game's strip.
         var stripUp:Boolean = this.upgrade != null && !hangar && this.nativeOn(HsbUpgrade.CLIP);
         if(!stripUp) { this.upgradeWhy = "-"; }
         want.Upgrade = stripUp && this.upgradeReady();
         if(want.Upgrade == true && this.upgrade.selectionMoved()) { this.dirty.Upgrade = true; }
         var changed:Boolean = false;
         if(this.vis.Browser == true && want.Browser != true) { this.notePaletteLost(); }
         var key:String;
         for(key in want)
         {
            if(this.vis[key] != want[key])
            {
               this.vis[key] = want[key];
               this.dirty[key] = true;
               changed = true;
            }
         }
         this.browser.setReadOnly(flightOn);
         this.coverAll(hangar);
         if(changed) { this.place(); }
         this.paintDirty();
         this.browser.tick();
         this.colors.tick();
      }

      private function coverAll(param1:Boolean):void
      {
         // Weapons stay the game's panel only when it sent no group list. With aWeaponGroups
         // the card draws the rows and this clip stays covered, the same as the messages.
         var bare:Boolean = this.dFlight != null && Boolean(this.dFlight.bShowWeapons) && (this.flight == null || !this.flight.coversVanilla(this.dFlight));
         var key:String;
         for(key in COVERS)
         {
            var on:Boolean = !param1;
            if(key == "Flight" && bare) { on = false; }
            // The hangar page: its own panel is covered only while Horizon draws the page,
            // and the three clips it shares with the builder only while their card is up.
            if(key == "Hangar") { on = param1 && this.vis.Hangar == true; }
            else if(param1 && key == "Credits") { on = this.vis.Hangar == true && this.hangar.creditsOn; }
            else if(param1 && key == "Hints") { on = this.vis.Hangar == true && this.hangar.promptsOn; }
            else if(param1 && key == "Module") { on = this.vis.Hangar == true && this.hangar.cardOn; }
            // The game's system strip is covered only while Horizon draws its own.
            if(key == "Upgrade") { on = !param1 && this.vis.Upgrade == true; }
            // The game's rename screen is covered only while Horizon draws its own, on any page.
            if(key == "Rename") { on = this.vis.Rename == true; }
            // The game's exit question, the same way. Hiding it with visible would stop
            // the game routing keys to it, so the cover is alpha only (cover).
            if(key == "Exit") { on = this.vis.Exit == true; }
            var names:Array = COVERS[key] as Array;
            var i:int = 0;
            while(i < names.length)
            {
               this.cover(String(names[i]),on);
               i++;
            }
         }
      }

      private function cover(param1:String, param2:Boolean):void
      {
         var c:DisplayObject = this.clip(param1);
         if(c == null) { return; }
         var row:Object = this.covered[param1];
         if(param2)
         {
            if(row == null)
            {
               row = {"alpha":c.alpha,"kids":c is DisplayObjectContainer ? (c as DisplayObjectContainer).mouseChildren : false,"hit":c.mouseEnabled};
               this.covered[param1] = row;
            }
            // Every covered clip, the parts palette included, is unseen at alpha 0.
            // Leaving the palette drawn let it show through the parts window and
            // show in full when that window was collapsed. The palette's children
            // stay on the mouse: with them off the clip has no hit area, and the
            // ship view treats the parts-list rectangle as the ship. Presses over
            // the browser stay swallowed, so the unseen list does not take the click.
            if(c.alpha != 0) { c.alpha = 0; }
            if(c is DisplayObjectContainer)
            {
               (c as DisplayObjectContainer).mouseChildren = param1 == "ModulePalette_mc";
            }
            if(!c.mouseEnabled) { c.mouseEnabled = true; }
         }
         else if(row != null)
         {
            c.alpha = Number(row.alpha);
            if(c is DisplayObjectContainer) { (c as DisplayObjectContainer).mouseChildren = row.kids == true; }
            c.mouseEnabled = row.hit == true;
            delete this.covered[param1];
         }
      }

      // Another ship builder's DLL is loaded: Horizon steps aside, restores every vanilla clip and
      // shows the notice from mockup 10 once. The keys on a Moved-here row go back to the game
      // and its list takes input again: adapt returns before the paint that does this for a
      // hidden browser, so a conflict that arrives while the keys are held would otherwise
      // leave the game's list paused and its keys eaten.
      private function standDown():void
      {
         if(this.stoodDown) { return; }
         this.stoodDown = true;
         if(this.browser != null) { this.browser.endKeys("stand down"); }
         // The rename card and the exit card go with the panels.
         if(this.rename != null) { this.rename.show(false); }
         if(this.exit != null) { this.exit.show(false); }
         var key:String;
         for(key in COVERS)
         {
            var names:Array = COVERS[key] as Array;
            var i:int = 0;
            while(i < names.length) { this.cover(String(names[i]),false); i++; }
         }
         this.layer.visible = false;
         this.layer.addChild(this.notice);
         this.notice.visible = true;
         this.layer.visible = true;
         var k:int = 0;
         while(k < this.layer.numChildren)
         {
            var child:DisplayObject = this.layer.getChildAt(k);
            child.visible = child == this.notice;
            k++;
         }
         this.paintStepAside();
         this.note("CONFLICT stood down");
      }

      private function paintDirty():void
      {
         var key:String;
         var painted:int = 0;
         var seen:int = 0;
         // Folding the Stats bar drops the prompt bar to the bottom edge, which
         // changes the room the parts window and the Colors card end above
         // (HsbBrowser.heightRoom). Every way to fold it marks Stats, so the two are
         // marked with it here, once a change of the fold, and never on a stats feed.
         if(this.dirty.Stats == true && this.folded("Stats") != this.statsFoldSeen)
         {
            this.statsFoldSeen = this.folded("Stats");
            this.dirty.Browser = true;
            this.dirty.Colors = true;
         }
         for(key in this.dirty)
         {
            seen++;
            if(this.dirty[key] != true) { continue; }
            try { this.paint(key); painted++; }
            catch(err:Error) { this.note("PAINT " + key + " fault " + err.errorID); }
         }
         // The card decides whether ASSIGN is on the prompt bar. When its answer
         // changed and the bar was painted before it, or not at all, the bar follows.
         if(this.assignOn != this.assignDrawn)
         {
            try { this.paint("Hints"); painted++; }
            catch(err2:Error) { this.note("PAINT Hints fault " + err2.errorID); }
         }
         // A new map only when something was marked; an idle pass allocates nothing.
         if(seen > 0) { this.dirty = {}; }
         if(painted > 0 && !this.fieldsNoted && this.fontStripOn) { this.noteFieldsLate(); }
         if(painted > 0) { this.exchange(); }
      }

      // Purpose: whether a panel is on screen. Inputs: the panel's key.
      // Outputs: true while the game shows what the panel stands for (vis) and Hide
      //    all is off. Hide all takes every panel off the screen, a panel folded to
      //    its tab included: it used to fold the open ones to their tabs and leave
      //    every tab up, which is not what its name says. Only the header's gear
      //    and SHOW ALL button stay (paintCluster does not ask here), so there is
      //    always a button to bring the panels back, beside the Hide all key.
      // Dependencies: vis (adapt), hideAll (toggleHide). Asked when a panel is
      //    painted and when a key is routed, not per frame.
      // Author: Moragar. Last modified: 2026-12-12.
      private function shown(param1:String):Boolean
      {
         return this.vis[param1] == true && !this.hideAll;
      }

      // A panel draws as its tab when the player collapsed it. Hide all does not change
      // that: Show all brings each panel back as it was, open or folded.
      private function folded(param1:String):Boolean
      {
         return this.collapsed[param1] == true;
      }

      private function paint(param1:String):void
      {
         switch(param1)
         {
            case "Power": this.paintPower(); break;
            case "Module": this.paintCard(); break;
            case "Credits": this.paintCredits(); break;
            case "Stats": this.paintStats(); break;
            case "Hints": this.paintHints(); break;
            case "Cluster": this.paintCluster(); break;
            case "Browser":
               this.browser.visible = this.shown("Browser");
               this.browser.collapsed = this.folded("Browser");
               // A folded or hidden browser cannot keep Find: it would hold every press and key
               // with no field on screen. Nor can it keep the keys on a Moved-here row, which
               // pauses the game's own list.
               if(!this.browser.visible || this.browser.collapsed)
               {
                  this.browser.endFind("hidden");
                  this.browser.endKeys("hidden");
               }
               this.browser.invalidate();
               break;
            case "Colors":
               this.colors.visible = this.shown("Colors");
               if(this.colors.visible) { this.colors.paint(); }
               break;
            case "Flight":
               this.flight.visible = this.shown("Flight");
               if(this.flight.visible) { this.flight.paint(this.dFlight); }
               break;
            case "Hangar": this.paintHangar(); break;
            case "Upgrade": this.paintUpgrade(); break;
            case "Rename": this.paintRename(); break;
            case "Exit": this.paintExit(); break;
            case "Notice": this.paintNotice(); break;
         }
         this.place();
      }

      // Purpose: whether Horizon draws the Upgrade Ship screen's system strip on this pass.
      // Inputs: none (the HangarRestyle setting, the game's strip, the latest
      //    SystemUpgradeData).
      // Outputs: true when the setting is on, the strip did not fail to draw this visit and
      //    HsbUpgrade.gate finds every clip and field the cells read. When the answer or
      //    its reason changes, one log line: "UPGRADE styled" or "UPGRADE vanilla
      //    why=<what is missing>"; with Probe=1 also the clip names of the game's strip
      //    (names only), so an entry clip this game version names differently shows.
      // Dependencies: called from adapt() only while the game shows SystemUpgrade_mc in the
      //    builder, so it runs on settle frames after an event, never on an idle frame.
      // Author: Moragar. Last modified: 2026-12-11.
      private function upgradeReady():Boolean
      {
         var strip:Object = this.clip(HsbUpgrade.CLIP);
         var why:String = "";
         if(!this.hangarRestyle) { why = "off"; }
         else if(this.upgradeFault) { why = "fault"; }
         else { why = HsbUpgrade.gate(strip,this.dUpgrade); }
         if(why != this.upgradeWhy)
         {
            this.upgradeWhy = why;
            this.note(why.length == 0 ? "UPGRADE styled" : "UPGRADE vanilla why=" + why);
            if(this.debugOn) { this.noteNames("UPGRADE clips strip=",HsbHangar.childNames(strip)); }
         }
         return why.length == 0;
      }

      // Purpose: show, hide or repaint the Upgrade Ship screen's system strip.
      // Inputs: none (vis.Upgrade, set by adapt; Hide all hides it with the other panels).
      // Outputs: the strip drawn or emptied. A strip that fails to draw is logged once and
      //    goes back to the game until the menu closes (upgradeReady), so a half-drawn
      //    strip never sits over the game's hidden one. With Probe=1, one line per paint
      //    with counts only: cells drawn, hits, and whether the game's prompt bar is
      //    covered (its alpha), since the strip's step keys stand beside Horizon's own
      //    prompt bar.
      // Dependencies: HsbUpgrade.show and paintStrip; adapt runs again on the armed settle.
      // Author: Moragar. Last modified: 2026-12-11.
      private function paintUpgrade():void
      {
         if(this.upgrade == null) { return; }
         var on:Boolean = this.shown("Upgrade") && !this.upgradeFault;
         this.upgrade.show(on);
         if(!on) { return; }
         try
         {
            this.upgrade.paintStrip();
            if(this.debugOn)
            {
               var bar:DisplayObject = this.clip("ButtonBar_mc");
               this.note("UPGRADE drawn hits=" + this.upgrade.hits.length + " w=" + int(this.upgrade.boxW) + " prompts=" + (this.shown("Hints") ? 1 : 0) + " bar=" + (bar != null ? String(bar.alpha) : "-"));
            }
         }
         catch(err:Error)
         {
            this.upgradeFault = true;
            this.upgrade.show(false);
            this.note("UPGRADE fault " + err.errorID);
            this.settle();
         }
      }

      // True while Horizon's rename card is on the screen in place of the game's screen.
      // Not while the plugin's callback is down: the game's own screen is then uncovered
      // and takes the presses itself (callbackDown).
      private function renameUp():Boolean
      {
         return this.rename != null && this.rename.showing && !this.callbackHeld;
      }

      // Purpose: whether Horizon draws the Rename Ship screen on this pass.
      // Inputs: none (the HangarRestyle setting, which also turns the hangar page and the
      //    upgrade strip off, and the game's rename clip).
      // Outputs: true when the setting is on, the card did not fail to draw this visit and
      //    HsbRename.gate finds the name field and the call the card uses. When the answer
      //    or its reason changes, one log line: "RENAME styled" or "RENAME vanilla
      //    why=<what is missing>"; with Probe=1 also the clip names of the game's screen
      //    (names only). The ship's name is never logged.
      // Dependencies: called from adapt() only while the game shows ShipRename_mc, so it
      //    runs on settle frames after an event, never on an idle frame.
      // Author: Moragar. Last modified: 2026-12-12.
      private function renameReady():Boolean
      {
         var modal:Object = this.clip(HsbRename.CLIP);
         var why:String = "";
         if(!this.hangarRestyle) { why = "off"; }
         else if(this.renameFault) { why = "fault"; }
         else { why = HsbRename.gate(modal); }
         if(why != this.renameWhy)
         {
            this.renameWhy = why;
            this.note(why.length == 0 ? "RENAME styled" : "RENAME vanilla why=" + why);
            if(this.debugOn) { this.noteNames("RENAME clips screen=",HsbHangar.childNames(modal)); }
         }
         return why.length == 0;
      }

      // Purpose: show, hide or repaint the Rename Ship card.
      // Inputs: none (vis.Rename, set by adapt). Hide all does not hide it: it is a
      //    question the game is asking, and its keys would act on a screen nobody sees.
      // Outputs: the card drawn or emptied. A card that fails to draw is logged once and
      //    the screen goes back to the game until the menu closes (renameReady), so a
      //    half-drawn card never sits over the game's hidden one. With Probe=1, one line
      //    per paint with counts only: whether the player is typing, how many letters the
      //    name has and how many controls take a press. Never the name.
      //    When the card comes up, the panel under the pointer is told the pointer left.
      // Dependencies: HsbRename.show and paintCard; viewRect and uiScale (the sheet
      //    behind the card covers the screen); adapt runs again on the armed settle.
      // Author: Moragar. Last modified: 2026-12-12.
      private function paintRename():void
      {
         if(this.rename == null) { return; }
         var on:Boolean = this.vis.Rename == true && !this.renameFault;
         // The box under the pointer stops its hover when the card comes up: a dwell must
         // not pick a part behind the game's question (as under a popup, openPop).
         if(on && !this.rename.showing && this.hoverBox != null)
         {
            this.hoverBox.onHover(-1,-1);
            this.hoverBox = null;
         }
         this.rename.show(on);
         if(!on) { return; }
         try
         {
            var view:Object = this.viewRect();
            var sc:Number = this.uiScale > 0 ? this.uiScale : 1;
            this.rename.paintCard(Number(view.width) / sc,Number(view.height) / sc);
            if(this.debugOn) { this.note("RENAME drawn edit=" + (this.rename.editing ? 1 : 0) + " len=" + this.rename.nameLength + " hits=" + this.rename.hits.length); }
         }
         catch(err:Error)
         {
            this.renameFault = true;
            this.rename.show(false);
            this.note("RENAME fault " + err.errorID);
            this.settle();
         }
      }

      // True while Horizon's exit card is on the screen in place of the game's question.
      // Not while the plugin's callback is down: the game's own question is then uncovered.
      private function exitUp():Boolean
      {
         return this.exit != null && this.exit.showing && !this.callbackHeld;
      }

      // Purpose: whether Horizon draws the exit question on this pass.
      // Inputs: none (the game's clip and the latest ExitConfirmationData). There is no
      //    setting: the card is on whenever the game asks and the gate passes.
      // Outputs: true when the card did not fail to draw this visit and HsbExit.gate
      //    finds the fields, the call and a message type. When the answer or its reason
      //    changes, one log line: "EXIT styled" or "EXIT vanilla why=<what is missing>".
      //    The message is never logged.
      // Dependencies: called from adapt() only while the game shows ExitConfirmation_mc,
      //    so it runs on settle frames after an event, never on an idle frame.
      // Author: Moragar. Last modified: 2026-12-14.
      private function exitReady():Boolean
      {
         var modal:Object = this.clip(HsbExit.CLIP);
         var why:String = "";
         if(this.exitFault) { why = "fault"; }
         else { why = HsbExit.gate(modal,this.dExit); }
         if(why != this.exitWhy)
         {
            this.exitWhy = why;
            this.note(why.length == 0 ? "EXIT styled" : "EXIT vanilla why=" + why);
         }
         return why.length == 0;
      }

      // Purpose: show, hide or repaint the exit card.
      // Inputs: none (vis.Exit, set by adapt). Hide all does not hide it: it is a
      //    question the game is asking, and its keys would act on a screen nobody sees.
      // Outputs: the card drawn or emptied. A card that fails to draw is logged once and
      //    the question goes back to the game until the menu closes (exitReady).
      //    With Probe=1, one line per paint with counts only: the message type and how
      //    many choices take a press. Never the message.
      // Dependencies: HsbExit.show and paintCard; viewRect and uiScale.
      // Author: Moragar. Last modified: 2026-12-14.
      private function paintExit():void
      {
         if(this.exit == null) { return; }
         var on:Boolean = this.vis.Exit == true && !this.exitFault;
         if(on && !this.exit.showing && this.hoverBox != null)
         {
            this.hoverBox.onHover(-1,-1);
            this.hoverBox = null;
         }
         this.exit.show(on);
         if(!on) { return; }
         try
         {
            var view:Object = this.viewRect();
            var sc:Number = this.uiScale > 0 ? this.uiScale : 1;
            this.exit.paintCard(Number(view.width) / sc,Number(view.height) / sc);
            if(this.debugOn) { this.note("EXIT drawn kind=" + this.exit.kind + " save=" + (this.exit.kind < 2 ? 1 : 0) + " hits=" + this.exit.hits.length); }
         }
         catch(err:Error)
         {
            this.exitFault = true;
            this.exit.show(false);
            this.note("EXIT fault " + err.errorID);
            this.settle();
         }
      }

      // Purpose: show, hide or repaint the hangar page's cards.
      // Inputs: none (vis.Hangar, set by adapt). Hide all does not apply here: its key is
      //    off on this page, so a page hidden in the builder would have no way back.
      // Outputs: the cards drawn or emptied. A card that fails to draw is logged once and
      //    the page goes back to the game until the menu closes (hangarReady), so a
      //    half-drawn card never sits over hidden vanilla clips.
      // Dependencies: HsbHangar.show and paintPage; adapt runs again on the armed settle.
      // Author: Moragar. Last modified: 2026-12-09.
      private function paintHangar():void
      {
         var on:Boolean = this.vis.Hangar == true && !this.hangarFault;
         this.hangar.show(on);
         if(!on) { return; }
         try { this.hangar.paintPage(); }
         catch(err:Error)
         {
            this.hangarFault = true;
            this.hangar.show(false);
            this.note("HANGAR fault " + err.errorID);
            this.settle();
         }
      }

      // The visible part of the stage in stage units, from Scaleform (letterbox aware). The DLL
      // maps window pixels into this rectangle.
      private function stageView():Object
      {
         try
         {
            var ext:Object = getDefinitionByName("scaleform.gfx.Extensions");
            var rect:Object = ext["visibleRect"];
            if(rect != null && rect.width > 100 && rect.height > 100)
            {
               return {"x":Number(rect.x),"y":Number(rect.y),"width":Number(rect.width),"height":Number(rect.height)};
            }
         }
         catch(err:Error)
         {
         }
         var w:Number = stage != null ? stage.stageWidth : 1920;
         var h:Number = stage != null ? stage.stageHeight : 1080;
         return {"x":0,"y":0,"width":w,"height":h};
      }

      // The same rectangle in this sprite's units, which every panel position uses. Equal to
      // stageView unless the vanilla menu moves or scales its root.
      internal function viewRect():Object
      {
         var r:Object = this.stageView();
         if(stage == null) { return r; }
         try
         {
            var a:Point = this.globalToLocal(new Point(Number(r.x),Number(r.y)));
            var b:Point = this.globalToLocal(new Point(Number(r.x) + Number(r.width),Number(r.y) + Number(r.height)));
            if(b.x - a.x > 100 && b.y - a.y > 100) { return {"x":a.x,"y":a.y,"width":b.x - a.x,"height":b.y - a.y}; }
         }
         catch(err:Error)
         {
         }
         return r;
      }

      private function viewText():String
      {
         var r:Object = this.stageView();
         return int(r.x) + "," + int(r.y) + "," + int(r.width) + "," + int(r.height);
      }

      // The gold mockups at 1920x1080: power 33,38; card 33,290; cluster 807,37; credits
      // 1012,38; browser 1388,37 (501x846); hints right edge 1888 at y 893; stats 424,947.
      // The browser has since grown to HsbBrowser.builtWidth (550) from the same right
      // edge, so it starts at 1339 and the credits card and the cluster sit 49 further left.
      // Edges follow the screen margin; Arrange anchors (L/R/C, T/B/C plus offset) win.
      internal function place():void
      {
         if(this.kit == null) { return; }
         var r:Object = this.viewRect();
         var dm:Number = this.margin - 34;
         var sc:Number = this.uiScale;
         var left:Number = r.x + 33 + dm;
         var band:Number = 37 + dm;
         if(band < 0) { band = 0; }
         var extra:Number = this.fontStripH > band ? this.fontStripH - band + 4 : 0;
         var top:Number = r.y + band + extra;
         if(this.fontStrip != null)
         {
            this.fontStrip.x = r.x;
            this.fontStrip.y = r.y;
         }
         var right:Number = r.x + r.width - 31 - dm;
         var bottom:Number = r.y + r.height - 37 - dm;
         var boxes:Array = [this.power,this.card,this.flight,this.credits,this.cluster,this.browser,this.colors,this.hints,this.stats];
         var i:int = 0;
         while(i < boxes.length)
         {
            (boxes[i] as HsbBox).scaleX = sc;
            (boxes[i] as HsbBox).scaleY = sc;
            i++;
         }
         this.power.x = left;
         this.power.y = top + 1;
         this.card.x = left;
         var below:Number = this.power.visible ? this.power.y + this.power.boxH * sc + 12 : top + 1;
         this.card.y = below;
         this.flight.x = left;
         this.flight.y = below;
         this.browser.x = right - this.browser.boxW * sc;
         this.browser.y = top;
         if(this.browser.collapsed) { this.browser.x = r.x + r.width - 12 - this.browser.boxW * sc; }
         this.colors.x = right - this.colors.boxW * sc;
         this.colors.y = top;
         // The credits card sits left of the parts window's built-in width in Normal mode.
         // In Compact mode, Credits tucks beside Power and the top cluster centers cleanly.
         var slot:Number = HsbBrowser.builtWidth(this.kit.lrg,this.isCompact("Browser")) * sc;
         if(this.isCompact("Credits") && !this.folded("Credits"))
         {
            var crX:Number = this.power.visible ? this.power.x + this.power.boxW * sc + 12 : left;
            this.credits.x = crX;
            this.credits.y = top + 1;
            var clW:Number = this.cluster.boxW * sc;
            var clX:Number = r.x + (r.width - clW) / 2;
            var minClX:Number = this.credits.x + this.credits.boxW * sc + 12;
            var maxClX:Number = right - slot - 12 - clW;
            if(clX < minClX) { clX = minClX; }
            if(maxClX >= minClX && clX > maxClX) { clX = maxClX; }
            this.cluster.x = clX;
            this.cluster.y = top;
         }
         else
         {
            this.credits.x = right - slot - 13 - this.credits.boxW * sc;
            this.credits.y = top + 1;
            if(this.folded("Credits")) { this.credits.x = right - slot - 13 - (this.kit.lrg ? 400 : 363) * sc; }
            this.cluster.x = this.credits.x - 5 - this.cluster.boxW * sc;
            if(this.folded("Credits")) { this.cluster.x = this.credits.x - 5 - this.cluster.boxW * sc; }
            this.cluster.y = top;
         }
         this.stats.x = right + 1 - this.stats.boxW * sc;
         this.stats.y = bottom - this.stats.boxH * sc;
         if(this.folded("Stats")) { this.stats.x = r.x + (r.width - this.stats.boxW * sc) / 2; this.stats.y = r.y + r.height - 28 - this.stats.boxH * sc; }
         this.hints.x = right + 1 - this.hints.boxW * sc;
         this.hints.y = (this.folded("Stats") || !this.stats.visible ? bottom - this.hints.boxH * sc : this.stats.y - BAR_GAP - this.hints.boxH * sc);
         if(this.folded("Hints")) { this.hints.y = r.y + r.height - 28 - this.hints.boxH * sc; }
         this.anchorAll(r);
         if(this.hangar != null) { this.hangar.layout(r,dm,sc,extra); }
         this.placeUpgrade(r,left,bottom,sc);
         this.placeRename(r,sc);
         this.placeExit(r,sc);
         if(this.notice.visible)
         {
            this.notice.x = r.x + (r.width - this.notice.boxW) / 2;
            this.notice.y = r.y + 14;
         }
         this.placePops(r);
      }

      private function anchorAll(param1:Object):void
      {
         var ids:Array = ["Power","Module","Credits","Browser","Stats","Hints","Cluster"];
         var i:int = 0;
         while(i < ids.length)
         {
            var id:String = String(ids[i]);
            var list:Array = this.boxesFor(id);
            var lead:HsbBox = list[0] as HsbBox;
            var rawX:String = this.lay[id + "X"] != null ? String(this.lay[id + "X"]) : "-1";
            var rawY:String = this.lay[id + "Y"] != null ? String(this.lay[id + "Y"]) : "-1";
            if(rawX != "-1" || rawY != "-1")
            {
               var w:Number = lead.boxW * lead.scaleX;
               var h:Number = lead.boxH * lead.scaleY;
               var x:Number = this.resolve(rawX,lead.x,w,param1.x,param1.width,"L","R");
               var y:Number = this.resolve(rawY,lead.y,h,param1.y,param1.height,"T","B");
               x = clampNum(x,param1.x,param1.x + Math.max(0,param1.width - w),lead.x);
               y = clampNum(y,param1.y,param1.y + Math.max(0,param1.height - h),lead.y);
               var k:int = 0;
               while(k < list.length)
               {
                  (list[k] as HsbBox).x = x;
                  (list[k] as HsbBox).y = y;
                  k++;
               }
            }
            i++;
         }
      }

      // Colors share the browser's slot; Flight Check shares the card's.
      internal function boxesFor(param1:String):Array
      {
         switch(param1)
         {
            case "Power": return [this.power];
            case "Module": return [this.card,this.flight];
            case "Credits": return [this.credits];
            case "Browser": return [this.browser,this.colors];
            case "Stats": return [this.stats];
            case "Hints": return [this.hints];
            case "Cluster": return [this.cluster];
         }
         return [];
      }

      private function resolve(param1:String, param2:Number, param3:Number, param4:Number, param5:Number, param6:String, param7:String):Number
      {
         if(param1 == "-1" || param1.length < 2) { return param2; }
         var edge:String = param1.charAt(0);
         var off:Number = Number(param1.substring(1));
         if(isNaN(off)) { return param2; }
         if(edge == param6) { return param4 + this.margin + off; }
         if(edge == param7) { return param4 + param5 - this.margin - param3 - off; }
         if(edge == "C") { return param4 + (param5 - param3) / 2 + off; }
         return param2;
      }

      private function collapseButton(param1:HsbBox, param2:Number, param3:Number, param4:String, param5:String):void
      {
         var s:Number = this.kit.u(22);
         this.kit.fill(param1.gfx,param2,param3,s,s,5,0x1A2128,1);
         this.kit.outline(param1.gfx,param2,param3,s,s,5,HsbKit.EDGE_HI,1);
         this.kit.icon(param1.gfx,param4,param2 + 3,param3 + 3,s - 6,HsbKit.LABEL,1);
         param1.hit(param2 - 4,param3 - 4,s + 8,s + 8,param5);
      }

      private function paintPower():void
      {
         var b:HsbBox = this.power;
         b.wipe();
         b.visible = this.shown("Power");
         if(!b.visible) { return; }
         var k:HsbKit = this.kit;
         var p:Object = this.dPower != null ? this.dPower : {};
         var s:Object = this.dStats != null ? this.dStats : {};
         var names:Array = ["iWeapon1","iWeapon2","iWeapon3","iEngine","iShield","iGravDrive"];
         var assigned:int = 0;
         var i:int = 0;
         while(i < names.length) { assigned += Math.max(0,int(p[names[i]])); i++; }
         var total:int = int(s.iReactorPower);
         if(total <= 0) { total = int(p.iReactor); }
         var w:Number = k.lrg ? 390 : 350;
         if(this.folded("Power"))
         {
            var pillW:Number = k.u(196);
            var pillH:Number = k.u(34);
            k.card(b.graphics,0,0,pillW,pillH,10);
            var pt:TextField = k.text(13,k.accent,true,2);
            k.putCaps(pt,"$POWER","POWER");
            k.fit(pt);
            b.add(pt,12,(pillH - pt.height) / 2);
            var pa:TextField = k.text(13,HsbKit.TEXT,true);
            k.put(pa,assigned + " / " + total);
            k.fit(pa);
            b.add(pa,pt.x + pt.width + 8,(pillH - pa.height) / 2);
            this.collapseButton(b,pillW - k.u(28),(pillH - k.u(22)) / 2,"chevD","power.open");
            b.hit(0,0,pillW,pillH,"power.open");
            b.boxW = pillW;
            b.boxH = pillH;
            return;
         }
         if(this.isCompact("Power"))
         {
            this.paintPowerCompact(b,p,s,names,assigned,total);
            return;
         }
         var h:Number = k.u(240);
         k.card(b.graphics,0,0,w,h);
         var title:TextField = k.text(14,k.accent,true,2);
         k.putCaps(title,"$POWER","POWER");
         k.fit(title);
         b.add(title,20,14);
         this.collapseButton(b,w - 20 - k.u(22),12,"dockU","power.close");
         var aside:TextField = k.text(14,HsbKit.MUTED,false,0,"right");
         k.put(aside,assigned + " of " + total + " assigned");
         aside.width = 200;
         b.add(aside,w - 20 - k.u(22) - 8 - 200,14);
         var english:Array = ["W1","W2","W3","ENG","SHD","GRV"];
         var mx:Number = 27;
         var step:Number = (w - 54 - 34) / 5;
         var meterH:Number = k.u(92);
         var my:Number = 45;
         i = 0;
         while(i < names.length)
         {
            var value:int = int(p[names[i]]);
            var diff:int = int(p[names[i] + "Diff"]);
            var x:Number = mx + i * step;
            if(value > 0) { this.meter(b.gfx,x,my,34,meterH,12,value,diff); }
            else
            {
               k.outline(b.gfx,x,my,34,meterH,5,HsbKit.EDGE_HI,1);
               k.hline(b.gfx,x + 12,my + meterH / 2,10,HsbKit.DIM,1);
            }
            var lab:TextField = k.text(13,value > 0 ? HsbKit.TEXT : HsbKit.MUTED,value > 0,1.5,"center");
            k.put(lab,english[i]);
            lab.width = 60;
            b.add(lab,x + 17 - 30,my + meterH + 6);
            i++;
         }
         var pipY:Number = my + meterH + 6 + k.u(28);
         var pips:int = Math.min(38,Math.max(0,total));
         var pipGap:Number = 2.4;
         var pipW:Number = pips > 0 ? Math.min(7,(w - 40 - (pips - 1) * pipGap) / pips) : 7;
         i = 0;
         while(i < pips)
         {
            k.fill(b.gfx,20 + i * (pipW + pipGap),pipY,pipW,7,1.5,i < assigned ? k.accent : k.accentDim(0.22),1);
            i++;
         }
         var rowY:Number = pipY + 18;
         var cls:String = this.reactorClass(int(s.iReactorClass));
         var chipW:Number = 0;
         if(cls.length > 0) { chipW = k.keycap(b,20,rowY,cls,k.accent,k.u(24)) + 10; }
         // Mockup 1 spaces these captions 1.5; the large movie's wider face needs the room for
         // EQUIP POWER, so both captions there sit tighter.
         var capSpacing:Number = k.lrg ? 0.6 : 1.5;
         var rl:TextField = k.text(13,HsbKit.LABEL,false,capSpacing);
         k.putCaps(rl,"$REACTOR","REACTOR");
         k.fit(rl);
         b.add(rl,20 + chipW,rowY + 2);
         var rv:TextField = k.text(16,HsbKit.TEXT,true);
         k.put(rv,HsbKit.num(s.iReactorPower));
         k.fit(rv);
         b.add(rv,rl.x + rl.width + 14,rowY);
         var equip:Number = Number(s.iWeaponPower) + Number(s.iEnginePower) + Number(s.iShieldPower);
         var ev:TextField = k.text(16,HsbKit.TEXT,true);
         k.put(ev,isNaN(equip) ? "" : HsbKit.num(equip));
         k.fit(ev);
         b.add(ev,w - 20 - ev.width + 2,rowY);
         // The label sits against its value and never reaches the reactor number: a long
         // translation ends in an ellipsis instead.
         var el:TextField = k.text(13,HsbKit.LABEL,false,capSpacing);
         k.putCaps(el,"$EQUIP POWER","EQUIP POWER");
         k.fit(el,Math.max(k.u(40),ev.x - 8 - (rv.x + rv.width + 16)));
         b.add(el,ev.x - 8 - el.width + 2,rowY + 2);
         b.boxW = w;
         b.boxH = h;
      }

      // Purpose: Compact Power card (~36% shorter): shorter 12-pip meters and one slim footer
      //    merging the reactor pips strip with class / REACTOR / EQUIP.
      private function paintPowerCompact(param1:HsbBox, param2:Object, param3:Object, param4:Array, param5:int, param6:int):void
      {
         var k:HsbKit = this.kit;
         var w:Number = k.lrg ? 368 : 330;
         var h:Number = k.u(155);
         k.card(param1.graphics,0,0,w,h);
         var title:TextField = k.text(14,k.accent,true,1.6);
         k.putCaps(title,"$POWER","POWER");
         k.fit(title);
         param1.add(title,14,10);
         var btnX:Number = w - 12 - k.u(22);
         this.collapseButton(param1,btnX,8,"dockU","power.close");
         var aside:TextField = k.text(13,HsbKit.MUTED,false,0);
         k.put(aside,param5 + " of " + param6 + " assigned");
         k.fit(aside,Math.max(40,btnX - (title.x + title.width + 10) - 8));
         param1.add(aside,title.x + title.width + 10,11);
         var english:Array = ["W1","W2","W3","ENG","SHD","GRV"];
         var mx:Number = 20;
         var colW:Number = 32;
         var step:Number = (w - 40 - colW) / 5;
         var meterH:Number = k.u(64);
         var my:Number = 34;
         var i:int = 0;
         while(i < param4.length)
         {
            var value:int = int(param2[param4[i]]);
            var diff:int = int(param2[param4[i] + "Diff"]);
            var x:Number = mx + i * step;
            if(value > 0) { this.meterCompact(param1.gfx,x,my,colW,meterH,12,value,diff); }
            else
            {
               k.outline(param1.gfx,x,my,colW,meterH,4,HsbKit.EDGE_HI,0.7);
               k.hline(param1.gfx,x + 11,my + meterH / 2,10,HsbKit.DIM,1);
            }
            var lab:TextField = k.text(13,value > 0 ? HsbKit.TEXT : HsbKit.MUTED,value > 0,0.8,"center");
            k.put(lab,english[i]);
            lab.width = 48;
            param1.add(lab,x + colW / 2 - 24,my + meterH + 3);
            i++;
         }
         // Slim merged footer: divider, mini reactor pips strip on left, C / REACTOR / EQUIP on right.
         var footH:Number = k.u(30);
         var divY:Number = h - footH;
         k.hline(param1.gfx,12,divY,w - 24,k.accent,0.16);
         var midY:Number = divY + footH / 2;
         var equip:Number = Number(param3.iWeaponPower) + Number(param3.iEnginePower) + Number(param3.iShieldPower);
         var ev:TextField = k.text(13,HsbKit.TEXT,true);
         k.put(ev,isNaN(equip) ? "" : HsbKit.num(equip));
         k.fit(ev);
         param1.add(ev,w - 14 - ev.width,midY - ev.height / 2);
         var el:TextField = k.text(13,HsbKit.LABEL,false,0.6);
         k.put(el,"EQUIP");
         k.fit(el);
         param1.add(el,ev.x - 5 - el.width,midY - el.height / 2);
         var dot:TextField = k.text(13,HsbKit.MUTED,false,0);
         k.put(dot,"·");
         k.fit(dot);
         param1.add(dot,el.x - 6 - dot.width,midY - dot.height / 2);
         var rv:TextField = k.text(13,HsbKit.TEXT,true);
         k.put(rv,HsbKit.num(param3.iReactorPower));
         k.fit(rv);
         param1.add(rv,dot.x - 6 - rv.width,midY - rv.height / 2);
         var rl:TextField = k.text(13,HsbKit.LABEL,false,0.6);
         k.putCaps(rl,"$REACTOR","REACTOR");
         k.fit(rl);
         param1.add(rl,rv.x - 5 - rl.width,midY - rl.height / 2);
         var cls:String = this.reactorClass(int(param3.iReactorClass));
         var leftLimit:Number = rl.x - 8;
         if(cls.length > 0)
         {
            var capSz:Number = k.u(18);
            var chipX:Number = rl.x - capSz - 6;
            k.keycap(param1,chipX,midY - capSz / 2,cls,k.accent,capSz);
            leftLimit = chipX - 8;
         }
         var stripW:Number = Math.max(0,leftLimit - 14);
         var pips:int = Math.min(30,Math.max(0,param6));
         if(pips > 0 && stripW >= 16)
         {
            var pipGap:Number = 1.4;
            var pipW:Number = Math.max(1.5,Math.min(3,(stripW - (pips - 1) * pipGap) / pips));
            var drawn:int = Math.min(pips,int((stripW + pipGap) / (pipW + pipGap)));
            i = 0;
            while(i < drawn)
            {
               k.fill(param1.gfx,14 + i * (pipW + pipGap),midY - 4.5,pipW,9,1,i < param5 ? k.accent : k.accentDim(0.22),1);
               i++;
            }
         }
         param1.boxW = w;
         param1.boxH = h;
      }

      private function meterCompact(param1:Graphics, param2:Number, param3:Number, param4:Number, param5:Number, param6:int, param7:int, param8:int):void
      {
         var lit:int = param8 > 0 ? param7 - param8 : param7;
         var extra:int = Math.abs(param8);
         if(lit + extra > param6)
         {
            if(lit > param6) { lit = param6; }
            extra = param6 - lit;
         }
         var gap:Number = 1.6;
         var barH:Number = (param5 - (param6 - 1) * gap) / param6;
         var n:int = 0;
         while(n < param6)
         {
            var color:uint = this.kit.accentDim(0.22);
            if(n < lit) { color = this.kit.accent; }
            else if(n < lit + extra) { color = param8 < 0 ? HsbKit.RED : HsbKit.GREEN; }
            var by:Number = param3 + param5 - (n + 1) * barH - n * gap;
            this.kit.fill(param1,param2 + 2,by,param4 - 4,barH,1,color,1);
            n++;
         }
      }

      // The vanilla meter: value-diff bars lit, |diff| bars as the add or remove state, the rest
      // empty, on a fixed 12-bar scale (the game does not expose a capacity).
      private function meter(param1:Graphics, param2:Number, param3:Number, param4:Number, param5:Number, param6:int, param7:int, param8:int):void
      {
         var lit:int = param8 > 0 ? param7 - param8 : param7;
         var extra:int = Math.abs(param8);
         if(lit + extra > param6)
         {
            if(lit > param6) { lit = param6; }
            extra = param6 - lit;
         }
         var gap:Number = 2.6;
         var barH:Number = (param5 - (param6 - 1) * gap) / param6;
         var n:int = 0;
         while(n < param6)
         {
            var color:uint = this.kit.accentDim(0.22);
            if(n < lit) { color = this.kit.accent; }
            else if(n < lit + extra) { color = param8 < 0 ? HsbKit.RED : HsbKit.GREEN; }
            var by:Number = param3 + param5 - (n + 1) * barH - n * gap;
            this.kit.fill(param1,param2 + 3,by,param4 - 6,barH,1.5,color,1);
            n++;
         }
      }

      private function reactorClass(param1:int):String
      {
         var letters:Array = ["A","B","C","M"];
         if(param1 < 0 || param1 >= letters.length) { return ""; }
         return String(letters[param1]);
      }

      // Purpose: what the Selected Module card shows.
      // Inputs: none. Outputs: Horizon's own description of a listed part the game
      //    is not describing (HsbBrowser.previewCard: a saved row under the pointer
      //    or the keys); else the game's ModuleInfo (dModule).
      // Dependencies: HsbBrowser.previewCard. Called when the card is painted and
      //    when ASSIGN asks for its part, not per frame.
      // Author: Moragar. Last modified: 2026-12-12.
      internal function cardData():Object
      {
         var preview:Object = this.browser != null ? this.browser.previewCard() : null;
         return preview != null ? preview : this.dModule;
      }

      // Purpose: the Selected Module card. Inputs: cardData: the game's ModuleInfo,
      //    or Horizon's description of a saved row in the same shape (it carries
      //    hsbRow). Numbers and translation follow the game's own module card rules
      //    (statText, diffText, rank substitution). Outputs: the card's texts, the
      //    ASSIGN button under the title lines (CARD_ASSIGN_GAP below them), the
      //    stats, description, skills, value and mass. For a saved row the line
      //    under the name is its maker, type and tag, a note names the tab the game
      //    lists it on, and nothing that compares it with the ship is drawn (change
      //    chips, the mass change, the change cost): those numbers were the game's
      //    for another moment. A saved row not seen in this visit has no value and
      //    mass to show, and that block is left out.
      // Dependencies: HsbKit, cardData, browser.assignTarget. Painted when marked,
      //    never per frame. Author: Moragar. Last modified: 2026-12-11.
      private function paintCard():void
      {
         var b:HsbBox = this.card;
         b.wipe();
         var data:Object = this.cardData();
         b.visible = this.shown("Module") && data != null;
         // One answer for the card's button, the prompt bar and the Assign key: the
         // card (or its tab) is up and shows a part.
         this.assignOn = b.visible && this.browser != null && this.browser.assignTarget() != null;
         if(!b.visible) { return; }
         var own:Boolean = data.hsbRow != null;
         var k:HsbKit = this.kit;
         var w:Number = k.lrg ? 390 : 350;
         var pad:Number = 20;
         var g:Graphics = b.gfx;
         if(this.folded("Module"))
         {
            var nm:TextField = k.text(14,HsbKit.TEXT,true);
            k.put(nm,data.sModuleName);
            k.fit(nm,k.u(300));
            var pw:Number = nm.width + k.u(60);
            var ph:Number = k.u(32);
            k.card(g,0,0,pw,ph,9);
            k.fill(g,12,(ph - k.u(16)) / 2,3,k.u(16),0,k.accent,1);
            b.add(nm,22,(ph - nm.height) / 2);
            this.collapseButton(b,pw - k.u(28),(ph - k.u(22)) / 2,"chevR","module.open");
            b.hit(0,0,pw,ph,"module.open");
            b.boxW = pw;
            b.boxH = ph;
            return;
         }
         if(this.isCompact("Module"))
         {
            this.paintCardCompact(b,data,own);
            return;
         }
         var inner:Number = w - pad * 2;
         var head:TextField = k.text(14,k.accent,true,2);
         k.putCaps(head,"$SELECTED MODULE","SELECTED MODULE");
         k.fit(head);
         b.add(head,pad,16);
         this.collapseButton(b,w - pad - k.u(22),13,"dockL","module.close");
         var y:Number = 16 + head.height + 6;
         var name:TextField = k.text(18,HsbKit.TEXT,true);
         name.multiline = true;
         name.wordWrap = true;
         name.width = inner - 12;
         k.put(name,data.sModuleName);
         name.height = name.textHeight + 6;
         k.fill(g,pad,y + 4,3,k.u(20),0,k.accent,1);
         b.add(name,pad + 11,y);
         y += name.height + 2;
         var bits:Array = [];
         if(own)
         {
            if(String(data.hsbLine).length > 0) { bits.push(String(data.hsbLine)); }
         }
         else
         {
            var maker:String = HsbBrowser.makerOf(String(data.sModuleName));
            if(maker.length > 0) { bits.push(maker); }
            var size:String = HsbBrowser.sizeOf(String(data.sModuleName));
            if(size.length > 0) { bits.push(size); }
            var vline:String = this.browser.variantLine();
            if(vline.length > 0) { bits.push(vline); }
         }
         if(bits.length > 0)
         {
            var subT:TextField = k.text(13,HsbKit.MUTED);
            k.put(subT,bits.join(" \u00B7 "));
            k.fit(subT,inner);
            b.add(subT,pad + 11,y);
            y += subT.height + 4;
         }
         // ASSIGN acts on the part this card shows (HsbBrowser.assignTarget), a module
         // selected on the ship included. Only a card with no part name has nothing to
         // assign: the button is then dim, with one line. The button stands clear of the
         // title lines by CARD_ASSIGN_GAP; everything under it moves down by the same.
         y += CARD_ASSIGN_GAP;
         var assignable:Boolean = this.assignOn;
         var assignW:Number = k.button(b,pad,y,"ASSIGN",assignable ? "accentOutline" : "dim","assign");
         if(!assignable)
         {
            var whyT:TextField = k.text(13,HsbKit.MUTED);
            k.put(whyT,"Pick this part in the list to assign it.");
            k.fit(whyT,inner - assignW - 10);
            b.add(whyT,pad + assignW + 10,y + (k.u(28) - whyT.height) / 2);
         }
         y += k.u(28) + 6;
         y += 8;
         k.hline(g,pad,y,inner);
         y += 8;
         var rows:Array = data.aStats as Array;
         var count:int = rows == null ? 0 : Math.min(rows.length,10);
         var pitch:Number = k.u(30);
         var i:int = 0;
         while(i < count)
         {
            var stat:Object = rows[i];
            var lab:TextField = k.text(13,0xC9D0D4,false,1);
            k.put(lab,stat.text);
            if(lab.text.length > 0 && lab.text.charAt(0) != "$") { k.put(lab,lab.text.toUpperCase()); }
            lab.width = inner - 120;
            b.add(lab,pad,y + (pitch - lab.height) / 2);
            var val:TextField = k.text(15,HsbKit.TEXT,true,0,"right");
            k.put(val,statText(stat));
            val.width = 80;
            b.add(val,w - pad - 52 - 80,y + (pitch - val.height) / 2);
            var chip:String = own ? "" : diffText(stat);
            if(chip.length == 0) { k.hline(g,w - pad - 16,y + pitch / 2,10,HsbKit.DIM,1); }
            else
            {
               var tag:TextField = k.text(12,Number(stat.fDiff) > 0 ? HsbKit.GREEN : HsbKit.RED,true);
               k.put(tag,chip);
               if(tag.textWidth + 14 > 44) { k.put(tag,shortChip(chip)); }
               if(tag.textWidth + 14 > 44) { k.put(tag,chip.charAt(0)); }
               k.fit(tag);
               var cw:Number = Math.min(44,Math.max(k.u(26),tag.textWidth + 14));
               var ch:Number = k.u(20);
               k.fill(g,w - pad - cw,y + (pitch - ch) / 2,cw,ch,5,Number(stat.fDiff) > 0 ? HsbKit.GREEN_BG : HsbKit.RED_BG,1);
               b.add(tag,w - pad - cw + (cw - tag.width) / 2,y + (pitch - tag.height) / 2);
            }
            y += pitch;
            i++;
         }
         if(count > 0)
         {
            y += 10;
            k.hline(g,pad,y,inner);
         }
         y += 16;
         if(own)
         {
            var where:TextField = k.text(13,HsbKit.MUTED);
            where.multiline = true;
            where.wordWrap = true;
            where.width = inner;
            k.put(where,String(data.hsbNote));
            where.height = where.textHeight + 6;
            b.add(where,pad,y);
            y += where.height + 8;
         }
         var desc:TextField = k.text(14,0xD6DBDF);
         desc.multiline = true;
         desc.wordWrap = true;
         desc.width = inner;
         k.put(desc,data.sDescription);
         desc.height = desc.textHeight + 6;
         b.add(desc,pad,y);
         y += (own ? desc.height : Math.max(desc.height,k.u(48))) + 12;
         var skills:Array = data.aRequiredAttributes as Array;
         var need:int = skills == null ? 0 : Math.min(skills.length,2);
         if(need > 0)
         {
            k.hline(g,pad,y,inner);
            y += 10;
            var s:int = 0;
            while(s < need)
            {
               var row:Object = skills[s];
               var has:Boolean = Boolean(row.bHasSkill);
               var sk:TextField = k.text(14,has ? 0xF4F0E4 : HsbKit.RED);
               k.put(sk,row.sName);
               sk.width = inner - 112;
               b.add(sk,pad,y);
               var rk:TextField = k.text(14,has ? HsbKit.LABEL : HsbKit.RED,false,0,"right");
               k.put(rk,"$(Rank #)");
               k.put(rk,GlobalFunc.DoSubstitutions(rk.text,[row.uRank]));
               rk.width = 110;
               b.add(rk,w - pad - 110,y);
               y += pitch;
               s++;
            }
         }
         // A saved row not seen in this visit: no value and no mass are known.
         if(own && data.iModuleCost == null && data.iModuleMass == null)
         {
            var bare:Number = y + 2;
            k.card(b.graphics,0,0,w,bare);
            b.boxW = w;
            b.boxH = bare;
            return;
         }
         k.hline(g,pad,y,inner);
         y += 16;
         var half:Number = w / 2 + 14;
         var vl:TextField = k.text(13,HsbKit.MUTED,false,1.5);
         k.putCaps(vl,"$VALUE","VALUE");
         k.fit(vl);
         b.add(vl,pad,y);
         var ml:TextField = k.text(13,HsbKit.MUTED,false,1.5);
         k.putCaps(ml,"$MASS","MASS");
         k.fit(ml);
         b.add(ml,half,y);
         y += vl.height + 2;
         var vv:TextField = k.text(22,HsbKit.TEXT,true);
         k.put(vv,HsbKit.num(data.iModuleCost));
         k.fit(vv);
         b.add(vv,pad,y);
         var mv:TextField = k.text(22,HsbKit.TEXT,true);
         k.put(mv,HsbKit.num(data.iModuleMass));
         k.fit(mv);
         b.add(mv,half,y);
         var st:Object = this.dStats;
         if(!own && st != null && Boolean(st.bShowingPreview) && Number(st.iMassDiff) != 0)
         {
            var md:Number = Number(st.iMassDiff);
            k.diffChip(b,half + mv.width + 6,y + (mv.height - k.u(20)) / 2,(md > 0 ? "+" : "-") + HsbKit.num(Math.abs(md)),md < 0);
         }
         y += vv.height + 10;
         var cost:Object = this.dCost;
         if(!own && cost != null && Number(cost.uTotalCredits) != 0)
         {
            var cl:TextField = k.text(13,HsbKit.MUTED);
            k.put(cl,"Total change cost: " + (Boolean(cost.bBuying) ? "+" : "-") + HsbKit.num(cost.uTotalCredits));
            k.fit(cl,inner);
            b.add(cl,pad,y + 4);
            y += cl.height + 6;
         }
         var h:Number = y + 14;
         k.card(b.graphics,0,0,w,h);
         b.boxW = w;
         b.boxH = h;
      }

      // Purpose: Compact Selected Module card (~49% shorter): inline ASSIGN pill,
      //    dense 2-column stat grid (VALUE and MASS folded in), no flavor description,
      //    slim change-cost footer.
      private function paintCardCompact(param1:HsbBox, param2:Object, param3:Boolean):void
      {
         var k:HsbKit = this.kit;
         var g:Graphics = param1.gfx;
         var w:Number = k.lrg ? 368 : 330;
         var pad:Number = 14;
         var inner:Number = w - pad * 2;
         var head:TextField = k.text(13,k.accent,true,1.6);
         k.putCaps(head,"$SELECTED MODULE","SELECTED MODULE");
         k.fit(head);
         param1.add(head,pad,10);
         this.collapseButton(param1,w - pad - k.u(22),8,"dockL","module.close");
         var y:Number = 10 + head.height + 6;
         // Module name + inline ASSIGN pill on the right.
         var assignW:Number = k.buttonWidth("ASSIGN",58);
         var assignH:Number = k.u(24);
         var nameW:Number = Math.max(80,inner - 10 - assignW - 8);
         var name:TextField = k.text(15,HsbKit.TEXT,true);
         k.put(name,param2.sModuleName);
         k.fit(name,nameW);
         var rowH:Number = Math.max(name.height,assignH);
         k.fill(g,pad,y + (rowH - k.u(18)) / 2,3,k.u(18),1,k.accent,1);
         param1.add(name,pad + 10,y + (rowH - name.height) / 2);
         k.button(param1,w - pad - assignW,y + (rowH - assignH) / 2,"ASSIGN",this.assignOn ? "accentOutline" : "dim","assign",null,assignH,assignW);
         y += rowH + 8;
         k.hline(g,pad,y,inner,k.accent,0.16);
         y += 6;
         // Build 2-column grid items: stats + folded VALUE & MASS (when known).
         var items:Array = [];
         var rows:Array = param2.aStats as Array;
         var count:int = rows == null ? 0 : Math.min(rows.length,10);
         var i:int = 0;
         while(i < count)
         {
            var stObj:Object = rows[i];
            var rawLab:String = String(stObj.text != null ? stObj.text : "");
            if(rawLab.length > 0 && rawLab.charAt(0) != "$") { rawLab = rawLab.toUpperCase(); }
            items.push({"lab":rawLab,"val":statText(stObj),"chip":param3 ? "" : diffText(stObj),"good":Number(stObj.fDiff) > 0});
            i++;
         }
         var hasCostMass:Boolean = !(param3 && param2.iModuleCost == null && param2.iModuleMass == null);
         if(hasCostMass)
         {
            items.push({"lab":"$VALUE","fallback":"VALUE","val":HsbKit.numSep(param2.iModuleCost),"chip":"","good":true});
            var st:Object = this.dStats;
            var mChip:String = "";
            var mGood:Boolean = true;
            if(!param3 && st != null && Boolean(st.bShowingPreview) && Number(st.iMassDiff) != 0)
            {
               var md:Number = Number(st.iMassDiff);
               mChip = (md > 0 ? "+" : "-") + HsbKit.num(Math.abs(md));
               mGood = md < 0;
            }
            items.push({"lab":"$MASS","fallback":"MASS","val":HsbKit.num(param2.iModuleMass),"chip":mChip,"good":mGood});
         }
         // Lay out in 2 balanced columns (left half, then right half, matching the mockup).
         var colGap:Number = 14;
         var colW:Number = Math.floor((inner - colGap) / 2);
         var pitch:Number = k.u(26);
         var halfN:int = Math.ceil(items.length / 2);
         var r:int = 0;
         while(r < halfN)
         {
            var c:int = 0;
            while(c < 2)
            {
               var idx:int = c == 0 ? r : halfN + r;
               if(idx < items.length)
               {
                  var it:Object = items[idx];
                  var cx:Number = pad + c * (colW + colGap);
                  var chipStr:String = String(it.chip);
                  var chipRoom:Number = 0;
                  if(chipStr.length > 0)
                  {
                     var ct:TextField = k.text(13,it.good == true ? HsbKit.GREEN : HsbKit.RED,true);
                     k.put(ct,chipStr);
                     k.fit(ct,42);
                     param1.add(ct,cx + colW - ct.width,y + (pitch - ct.height) / 2);
                     chipRoom = ct.width + 4;
                  }
                  var vt:TextField = k.text(14,HsbKit.TEXT,true);
                  k.put(vt,String(it.val));
                  k.fit(vt,Math.max(30,colW * 0.55 - chipRoom));
                  var vx:Number = cx + colW - chipRoom - vt.width;
                  param1.add(vt,vx,y + (pitch - vt.height) / 2);
                  var lt:TextField = k.text(13,0xB4C0C6,false,0.6);
                  if(it.fallback != null) { k.putCaps(lt,String(it.lab),String(it.fallback)); }
                  else { k.put(lt,String(it.lab)); }
                  k.fit(lt,Math.max(28,vx - cx - 6));
                  param1.add(lt,cx,y + (pitch - lt.height) / 2);
                  if(r < halfN - 1) { k.hline(g,cx,y + pitch - 1,colW,HsbKit.TEXT,0.08); }
               }
               c++;
            }
            y += pitch;
            r++;
         }
         // Required skills (if any) stay visible as compact rows.
         var skills:Array = param2.aRequiredAttributes as Array;
         var need:int = skills == null ? 0 : Math.min(skills.length,2);
         if(need > 0)
         {
            y += 4;
            k.hline(g,pad,y,inner,k.accent,0.14);
            y += 4;
            var s:int = 0;
            while(s < need)
            {
               var srow:Object = skills[s];
               var has:Boolean = Boolean(srow.bHasSkill);
               var sk:TextField = k.text(13,has ? 0xF4F0E4 : HsbKit.RED);
               k.put(sk,srow.sName);
               k.fit(sk,inner - 90);
               param1.add(sk,pad,y);
               var rk:TextField = k.text(13,has ? HsbKit.LABEL : HsbKit.RED,false,0,"right");
               k.put(rk,"$(Rank #)");
               k.put(rk,GlobalFunc.DoSubstitutions(rk.text,[srow.uRank]));
               rk.width = 86;
               param1.add(rk,w - pad - 86,y);
               y += k.u(22);
               s++;
            }
         }
         // Slim change-cost footer.
         var cost:Object = this.dCost;
         if(!param3 && cost != null && Number(cost.uTotalCredits) != 0)
         {
            y += 6;
            k.hline(g,pad,y,inner,k.accent,0.16);
            y += 6;
            var cl:TextField = k.text(13,HsbKit.MUTED);
            k.put(cl,"Total change cost: " + (Boolean(cost.bBuying) ? "+" : "-") + HsbKit.numSep(cost.uTotalCredits));
            k.fit(cl,inner);
            param1.add(cl,pad,y);
            y += cl.height + 6;
         }
         else { y += 8; }
         k.card(param1.graphics,0,0,w,y);
         param1.boxW = w;
         param1.boxH = y;
      }

      internal static function statText(param1:Object):String
      {
         if(String(param1.text) == "$CLASS") { return String.fromCharCode(param1.fValue); }
         if(param1.bPercentage) { return GlobalFunc.FormatNumberToString(Number(param1.fValue) * 100) + "%"; }
         return GlobalFunc.FormatNumberToString(Number(param1.fValue),2);
      }

      // The game marks a change by frame only, so the chip is new text. A diff too small to
      // show at the value's places gets no chip.
      internal static function diffText(param1:Object):String
      {
         var diff:Number = Number(param1.fDiff);
         if(!(diff > 0) && !(diff < 0)) { return ""; }
         var sign:String = diff > 0 ? "+" : "-";
         if(String(param1.text) == "$CLASS") { return sign; }
         var size:String = param1.bPercentage ? chipNumber(Math.abs(diff) * 100,0) : chipNumber(Math.abs(diff),2);
         if(size == "0") { return ""; }
         return sign + size + (param1.bPercentage ? "%" : "");
      }

      // A chip too wide for its room drops its places, as a cut would. A whole part of 0 would
      // read as no change, so that chip keeps its sign alone.
      internal static function shortChip(param1:String):String
      {
         var dot:int = param1.indexOf(".");
         if(dot < 0 || param1.indexOf("e") >= 0) { return param1.charAt(0); }
         var whole:String = param1.substring(0,dot);
         return whole.length == 2 && whole.charAt(1) == "0" ? param1.charAt(0) : whole;
      }

      // FormatNumberToString cuts the text of toString, which turns float noise such as
      // 1.2e-7 into "1.2". toFixed never writes an exponent below 1e21.
      internal static function chipNumber(param1:Number, param2:int):String
      {
         var text:String = param1.toFixed(6);
         var dot:int = text.indexOf(".");
         if(dot < 0 || text.indexOf("e") >= 0) { return text; }
         text = param2 > 0 ? text.substring(0,dot + 1 + param2) : text.substring(0,dot);
         if(text.indexOf(".") >= 0)
         {
            while(text.charAt(text.length - 1) == "0") { text = text.substring(0,text.length - 1); }
            if(text.charAt(text.length - 1) == ".") { text = text.substring(0,text.length - 1); }
         }
         return text;
      }

      private function paintCluster():void
      {
         var b:HsbBox = this.cluster;
         b.wipe();
         b.visible = this.vis["Cluster"] == true;
         if(!b.visible) { return; }
         var k:HsbKit = this.kit;
         var h:Number = k.u(38);
         var g:Graphics = b.gfx;
         k.card(g,0,0,h,h,7);
         k.icon(g,"gear",(h - k.u(18)) / 2,(h - k.u(18)) / 2,k.u(18),k.accent,1);
         b.hit(0,0,h,h,"gear");
         var bx:Number = h + 8;
         var label:TextField = k.text(13,HsbKit.TEXT,true,1.5);
         k.put(label,this.hideAll ? "SHOW ALL" : "HIDE ALL");
         k.fit(label);
         // Hide all has a keyboard key and no controller button: with a controller in
         // use the button is drawn without a key cap. So is a key the game has in the
         // builder: that key is the game's, and a cap would name a key that does nothing.
         var capLabel:String = !this.padOn && this.keyHide.length > 0 && this.keyHide != "0" && this.keyClash(this.keyHide).length == 0 ? this.keyHide : "";
         var bw:Number = 12 + k.u(18) + 8 + label.width + (capLabel.length > 0 ? 10 + k.u(24) : 0) + 12;
         k.card(g,bx,0,bw,h,7);
         if(this.hideAll) { k.outline(g,bx,0,bw,h,7,k.accent,1); }
         k.icon(g,this.hideAll ? "eye" : "eyeOff",bx + 12,(h - k.u(18)) / 2,k.u(18),k.accent,1);
         b.add(label,bx + 12 + k.u(18) + 8,(h - label.height) / 2);
         if(capLabel.length > 0) { k.keycap(b,bx + bw - 12 - k.u(24),(h - k.u(22)) / 2,capLabel,k.accent); }
         b.hit(bx,0,bw,h,"hide");
         b.boxW = bx + bw;
         b.boxH = h;
      }

      private function paintCredits():void
      {
         var b:HsbBox = this.credits;
         b.wipe();
         var d:Object = this.dCost;
         b.visible = this.shown("Credits") && d != null;
         if(!b.visible) { return; }
         var k:HsbKit = this.kit;
         var g:Graphics = b.gfx;
         var total:String = HsbKit.num(d.uTotalCredits);
         var refund:Boolean = Number(d.uTotalCredits) != 0 && !Boolean(d.bBuying);
         if(this.folded("Credits"))
         {
            var tl:TextField = k.text(13,k.accent,true,2);
            k.putCaps(tl,"$TOTAL","TOTAL");
            k.fit(tl);
            var tv:TextField = k.text(15,refund ? HsbKit.GREEN : k.accent,true);
            k.put(tv,total);
            k.fit(tv);
            var ph:Number = k.u(38);
            var pw:Number = 14 + tl.width + 20 + tv.width + 12 + k.u(22) + 10;
            k.card(g,0,0,pw,ph,8);
            b.add(tl,14,(ph - tl.height) / 2);
            b.add(tv,pw - 10 - k.u(22) - 12 - tv.width,(ph - tv.height) / 2);
            this.collapseButton(b,pw - 10 - k.u(22),(ph - k.u(22)) / 2,"chevD","credits.open");
            b.hit(0,0,pw,ph,"credits.open");
            b.boxW = pw;
            b.boxH = ph;
            return;
         }
         if(this.isCompact("Credits"))
         {
            var cw:Number = k.lrg ? 250 : 225;
            var cp:Number = k.u(26);
            var cvendor:Boolean = d.uVendorCredits != null;
            var crows:Array = [["VENDOR",HsbKit.numSep(d.uVendorCredits)],["YOU",HsbKit.numSep(d.uPlayerCredits)]];
            var cy:Number = 8;
            var cValRight:Number = cw - 12 - k.u(22) - 8;
            this.collapseButton(b,cw - 12 - k.u(22),cy + (cp - k.u(22)) / 2,"dockU","credits.close");
            var ci:int = 0;
            while(ci < crows.length)
            {
               if(ci == 0 && !cvendor) { ci++; continue; }
               var clab:TextField = k.text(13,0xB4C0C6,false,1);
               k.put(clab,String(crows[ci][0]));
               k.fit(clab);
               b.add(clab,14,cy + (cp - clab.height) / 2);
               var cval:TextField = k.text(14,HsbKit.TEXT,true,0,"right");
               k.put(cval,String(crows[ci][1]));
               cval.width = Math.max(60,cValRight - (14 + clab.width + 6));
               b.add(cval,cValRight - cval.width,cy + (cp - cval.height) / 2);
               cy += cp;
               ci++;
            }
            k.hline(g,14,cy,cw - 28,k.accent,0.18);
            cy += 2;
            var ct1:TextField = k.text(13,k.accent,true,1);
            k.putCaps(ct1,"$TOTAL","TOTAL");
            k.fit(ct1);
            b.add(ct1,14,cy + (cp - ct1.height) / 2);
            var ct2:TextField = k.text(14,refund ? HsbKit.GREEN : k.accent,true,0,"right");
            k.put(ct2,HsbKit.numSep(d.uTotalCredits));
            ct2.width = Math.max(60,cw - 14 - (14 + ct1.width + 6));
            b.add(ct2,cw - 14 - ct2.width,cy + (cp - ct2.height) / 2);
            cy += cp + 6;
            k.card(b.graphics,0,0,cw,cy);
            b.boxW = cw;
            b.boxH = cy;
            return;
         }
                  var w:Number = k.lrg ? 400 : 363;
         var pitch:Number = k.u(30);
         var vendor:Boolean = d.uVendorCredits != null;
         var rows:Array = [["$VENDOR CREDITS","VENDOR CREDITS",HsbKit.num(d.uVendorCredits)],["$YOUR CREDITS","YOUR CREDITS",HsbKit.num(d.uPlayerCredits)]];
         var y:Number = 12;
         // Mockup 5: the collapse button sits at the top right; the values keep its column clear.
         var valueRight:Number = w - 20 - k.u(22) - 10;
         this.collapseButton(b,w - 20 - k.u(22),y + (pitch - k.u(22)) / 2,"dockU","credits.close");
         var i:int = 0;
         while(i < rows.length)
         {
            if(i == 0 && !vendor) { i++; continue; }
            var l:TextField = k.text(13,0xC5CCD1,false,1.5);
            k.putCaps(l,String(rows[i][0]),String(rows[i][1]));
            k.fit(l);
            b.add(l,20,y + (pitch - l.height) / 2);
            var v:TextField = k.text(15,HsbKit.TEXT,false,0,"right");
            k.put(v,rows[i][2]);
            v.width = 140;
            b.add(v,valueRight - 140,y + (pitch - v.height) / 2);
            y += pitch;
            i++;
         }
         var t1:TextField = k.text(13,k.accent,true,1.5);
         k.putCaps(t1,"$TOTAL","TOTAL");
         k.fit(t1);
         b.add(t1,20,y + (pitch - t1.height) / 2);
         var t2:TextField = k.text(15,refund ? HsbKit.GREEN : k.accent,true,0,"right");
         k.put(t2,total);
         t2.width = 140;
         b.add(t2,valueRight - 140,y + (pitch - t2.height) / 2);
         y += pitch + 8;
         k.card(b.graphics,0,0,w,y);
         b.boxW = w;
         b.boxH = y;
      }

      // Stats strip, as ShipStatsFooter: while previewing, the value is the current one and the
      // chip the change; mass is inverted (more mass is red).
      private function paintStats():void
      {
         var b:HsbBox = this.stats;
         b.wipe();
         var d:Object = this.dStats;
         b.visible = this.shown("Stats") && d != null;
         if(!b.visible) { return; }
         var k:HsbKit = this.kit;
         var g:Graphics = b.gfx;
         var preview:Boolean = Boolean(d.bShowingPreview);
         var defs:Array = [["$HULL","HULL","iHealth",false,""],["$SHIELD","SHIELD","iShield",false,""],["$CARGO","CARGO","iCargo",false,""],["$MAX CREW","MAX CREW","iCrew",false,""],["$JUMP RANGE","JUMP RANGE","iJumpRange",false," LY"],["$MOBILITY","MOBILITY","iMobility",false,""],["$TOP SPEED","TOP SPEED","iSpeed",false,""],["$MASS","MASS","iMass",true,""]];
         if(this.folded("Stats"))
         {
            var picks:Array = [];
            var j:int = 0;
            while(j < defs.length && picks.length < 3)
            {
               if(preview && Number(d[defs[j][2] + "Diff"]) != 0) { picks.push(defs[j]); }
               j++;
            }
            if(picks.length == 0) { picks = [defs[7],defs[0]]; }
            var x0:Number = 16;
            var ph:Number = k.u(34);
            var parts:Array = [];
            j = 0;
            while(j < picks.length)
            {
               var cl:TextField = k.text(13,HsbKit.MUTED,false,1.5);
               k.putCaps(cl,String(picks[j][0]),String(picks[j][1]));
               k.fit(cl);
               parts.push({"t":cl,"x":x0});
               x0 += cl.width + 6;
               var cv:TextField = k.text(15,HsbKit.TEXT,true);
               var cdiff:Number = Number(d[picks[j][2] + "Diff"]);
               var cval:Number = Number(d[picks[j][2]]);
               k.put(cv,HsbKit.num(preview && cdiff != 0 ? cval - cdiff : cval) + String(picks[j][4]));
               k.fit(cv);
               parts.push({"t":cv,"x":x0});
               x0 += cv.width + 6;
               if(preview && cdiff != 0)
               {
                  var good:Boolean = picks[j][3] == true ? cdiff < 0 : cdiff > 0;
                  parts.push({"chip":(cdiff > 0 ? "+" : "-") + HsbKit.num(Math.abs(cdiff)),"good":good,"x":x0});
                  x0 += k.u(30) + 6;
               }
               if(j < picks.length - 1) { parts.push({"rule":true,"x":x0 + 6}); x0 += 18; }
               j++;
            }
            var pw:Number = x0 + 10 + k.u(22) + 10;
            k.card(g,0,0,pw,ph,9);
            j = 0;
            while(j < parts.length)
            {
               var row:Object = parts[j];
               if(row.t != null) { b.add(row.t as TextField,row.x,(ph - (row.t as TextField).height) / 2); }
               else if(row.chip != null) { k.diffChip(b,row.x,(ph - k.u(20)) / 2,String(row.chip),row.good == true); }
               else if(row.rule == true) { k.vline(g,row.x,8,ph - 16,0x2A3238,1); }
               j++;
            }
            this.collapseButton(b,pw - 10 - k.u(22),(ph - k.u(22)) / 2,"chevU","stats.open");
            b.hit(0,0,pw,ph,"stats.open");
            b.boxW = pw;
            b.boxH = ph;
            return;
         }
         var r:Object = this.viewRect();
         var w:Number = Math.min(1464,r.width - (this.margin + 391 + 31));
         var cmp:Boolean = this.isCompact("Stats");
         var h:Number = k.u(cmp ? STATS_HEIGHT_COMPACT : STATS_HEIGHT);
         k.card(g,0,0,w,h);
         var cols:int = defs.length + 1;
         var cw:Number = (w - 40) / cols;
         var wl:TextField = this.statTitle(cmp ? "$WEAPONS" : "$WEAPON GROUPS",cmp ? "WEAPONS" : "WEAPON GROUPS",cw,cmp);
         var groups:Array = d.aWeaponGroupNames as Array;
         var dmg:Array = d.aWeaponGroupsDmg as Array;
         var wtext:Array = [];
         var gi:int = 0;
         while(groups != null && gi < groups.length && gi < 3)
         {
            var gname:String = String(groups[gi]);
            var gd:* = dmg != null && gi < dmg.length ? dmg[gi] : null;
            wtext.push(gd != null && Number(gd) > 0 ? HsbKit.num(gd) : gname);
            gi++;
         }
         var wv:TextField = k.text(15,HsbKit.LABEL,true);
         k.put(wv,wtext.length > 0 ? wtext.join(" \u00B7 ") : "\u2014");
         k.fit(wv,cw - 8);
         // Title and value sit as one block in the middle of the bar, each centered in its column.
         var vh:Number = this.statValueHeight(cmp);
         var vgap:Number = cmp ? 1 : 2;
         var top:Number = Math.round((h - (wl.height + vgap + vh)) / 2);
         var valY:Number = top + wl.height + vgap;
         b.add(wl,20 + (cw - wl.width) / 2,top);
         b.add(wv,20 + (cw - wv.width) / 2,valY + (vh - wv.height) / 2);
         var i:int = 0;
         while(i < defs.length)
         {
            var x:Number = 20 + (i + 1) * cw;
            k.vline(g,x,cmp ? 8 : 14,h - (cmp ? 16 : 28),0x222A30,1);
            var lab:TextField = this.statTitle(String(defs[i][0]),String(defs[i][1]),cw,cmp);
            b.add(lab,x + (cw - lab.width) / 2,top);
            var diff:Number = Number(d[defs[i][2] + "Diff"]);
            var value:Number = Number(d[defs[i][2]]);
            var chipW:Number = preview && diff != 0 ? k.u(30) + 6 : 0;
            var val:TextField = this.statValue(HsbKit.num(preview && diff != 0 ? value - diff : value) + String(defs[i][4]),cw - 8 - chipW,cmp);
            var vx:Number = x + (cw - val.width - chipW) / 2;
            b.add(val,vx,valY + (vh - val.height) / 2);
            if(chipW > 0)
            {
               var good2:Boolean = defs[i][3] == true ? diff < 0 : diff > 0;
               k.diffChip(b,vx + val.width + 4,valY + (vh - k.u(20)) / 2,(diff > 0 ? "+" : "-") + HsbKit.num(Math.abs(diff)),good2);
            }
            i++;
         }
         this.collapseButton(b,w - 12 - k.u(22),cmp ? (h - k.u(22)) / 2 : 10,"chevD","stats.close");
         b.boxW = w;
         b.boxH = h;
      }

      // A stats title, caps, centered by its measured width; cut with an ellipsis if the
      // column is narrower than the word.
      private function statTitle(param1:String, param2:String, param3:Number, param4:Boolean = false):TextField
      {
         var t:TextField = this.kit.text(param4 ? STAT_TITLE_SIZE_COMPACT : STAT_TITLE_SIZE,HsbKit.MUTED,false,param4 ? 0.8 : 1.5);
         this.kit.putCaps(t,param1,param2);
         this.kit.fit(t,param3 - 6);
         return t;
      }

      // A stats value at STAT_VALUE_SIZE (or STAT_VALUE_SIZE_COMPACT), stepped down by 2 until it fits param2.
      private function statValue(param1:String, param2:Number, param3:Boolean = false):TextField
      {
         var size:int = param3 ? STAT_VALUE_SIZE_COMPACT : STAT_VALUE_SIZE;
         var minSize:int = param3 ? 13 : STAT_VALUE_MIN;
         var t:TextField = this.kit.text(size,HsbKit.TEXT,true);
         this.kit.put(t,param1);
         this.kit.fit(t);
         while(size > minSize && t.width > param2)
         {
            size -= 2;
            t = this.kit.text(size,HsbKit.TEXT,true);
            this.kit.put(t,param1);
            this.kit.fit(t);
         }
         return t;
      }

      // The height a full-size value takes, so every column's values share one middle line.
      private function statValueHeight(param1:Boolean = false):Number
      {
         var t:TextField = this.kit.text(param1 ? STAT_VALUE_SIZE_COMPACT : STAT_VALUE_SIZE,HsbKit.TEXT,true);
         this.kit.put(t,"0");
         this.kit.fit(t);
         return t.height;
      }

      // Purpose: the bottom prompt bar: the game's own hint list with its live key
      //    names, then Horizon's ASSIGN while the Selected Module card shows a part
      //    (assignOn).
      // Inputs: dHelp, the control map, assignOn. Outputs: the bar. A press on a
      //    game hint sends the event the game's own button sends
      //    (ShipEditor_OnHintButtonActivated with the hint's event); a press on
      //    ASSIGN opens Assign, as the card's button does (act "assign"). ASSIGN
      //    is drawn last, so no game prompt moves when it comes and goes, with the
      //    key or controller button that opens it (assignCap) when there is one.
      // Dependencies: keyName, assignCap, HsbKit. Painted when marked, never per
      //    frame. Author: Moragar. Last modified: 2026-12-12.
      private function paintHints():void
      {
         var b:HsbBox = this.hints;
         this.assignDrawn = this.assignOn;
         b.wipe();
         b.visible = this.shown("Hints");
         if(!b.visible) { return; }
         var k:HsbKit = this.kit;
         var g:Graphics = b.gfx;
         var h:Number = k.u(HINTS_HEIGHT);
         if(this.folded("Hints"))
         {
            var kl:TextField = k.text(13,HsbKit.TEXT,true,1.5);
            k.put(kl,"KEYS");
            k.fit(kl);
            var pw:Number = 12 + k.u(22) + 10 + kl.width + 10 + k.u(22) + 10;
            var ph:Number = k.u(34);
            k.card(g,0,0,pw,ph,9);
            k.keycap(b,12,(ph - k.u(22)) / 2,"?",HsbKit.LABEL);
            b.add(kl,12 + k.u(22) + 10,(ph - kl.height) / 2);
            this.collapseButton(b,pw - 10 - k.u(22),(ph - k.u(22)) / 2,"chevU","hints.open");
            b.hit(0,0,pw,ph,"hints.open");
            b.boxW = pw;
            b.boxH = ph;
            return;
         }
         var x:Number = 14;
         var list:Array = this.dHelp != null ? this.dHelp : [];
         var items:Array = [];
         var i:int = 0;
         while(i < list.length)
         {
            var hint:Object = list[i];
            if(hint != null && hint.bDisplayed != false)
            {
               var cap:String = this.keyName(String(hint.sEvent));
               var lab:TextField = k.text(13,HsbKit.TEXT,false,1.5);
               k.put(lab,hint.sText);
               if(lab.text.length > 0 && lab.text.charAt(0) != "$") { k.put(lab,lab.text.toUpperCase()); }
               if(hint.sHoldText != null && String(hint.sHoldText).length > 0)
               {
                  var hold:TextField = k.text(13,HsbKit.TEXT);
                  k.put(hold,hint.sHoldText);
                  k.put(lab,lab.text + " / " + hold.text.toUpperCase());
               }
               k.fit(lab);
               items.push({"cap":cap,"lab":lab,"event":String(hint.sEvent),"idx":i});
            }
            i++;
         }
         if(this.assignOn)
         {
            var assignLab:TextField = k.text(13,HsbKit.TEXT,false,1.5);
            k.put(assignLab,"ASSIGN");
            k.fit(assignLab);
            items.push({"cap":this.assignCap(),"lab":assignLab,"event":"","assign":true});
         }
         i = 0;
         while(i < items.length)
         {
            var it:Object = items[i];
            var start:Number = x;
            if(String(it.cap).length > 0)
            {
               x += k.keycap(b,x,(h - k.u(22)) / 2,String(it.cap),HsbKit.LABEL) + 9;
            }
            b.add(it.lab as TextField,x,(h - (it.lab as TextField).height) / 2);
            x += (it.lab as TextField).width + 18;
            if(it.assign == true) { b.hit(start - 4,0,x - start - 10,h,"assign"); }
            else { b.hit(start - 4,0,x - start - 10,h,"hint",it.event); }
            i++;
         }
         var w:Number = Math.max(k.u(200),x + k.u(22) + 6);
         k.card(b.graphics,0,0,w,h,10);
         this.collapseButton(b,w - 10 - k.u(22),(h - k.u(22)) / 2,"chevD","hints.close");
         b.boxW = w;
         b.boxH = h;
      }

      private function paintNotice():void
      {
         var b:HsbBox = this.notice;
         if(this.stoodDown) { return; }
         b.wipe();
         b.visible = false;
      }

      // Mockup 10: the builder is off because another ship builder's DLL is loaded.
      private function paintStepAside():void
      {
         var b:HsbBox = this.notice;
         b.wipe();
         var k:HsbKit = this.kit;
         var t:TextField = k.text(14,HsbKit.TEXT,true);
         k.put(t,"Horizon Ship Builder is turned off because StarUI Ship Builder is installed. Nothing was changed.");
         k.fit(t,900);
         var w:Number = t.width + 64;
         var h:Number = k.u(46);
         k.card(b.graphics,0,0,w,h,10);
         k.outline(b.graphics,0,0,w,h,10,HsbKit.ORANGE,1);
         k.icon(b.graphics,"info",16,(h - 18) / 2,18,HsbKit.ORANGE,1);
         b.add(t,44,(h - t.height) / 2);
         b.boxW = w;
         b.boxH = h;
         var r:Object = this.viewRect();
         b.x = r.x + (r.width - w) / 2;
         b.y = r.y + 14;
      }

      // Mockup 11: StarUI files are present but Horizon is running.
      internal function bannerWanted():Boolean
      {
         return this.starFiles && this.showConflict && !this.bannerGone && !this.conflict;
      }

      internal function dismissBanner(param1:Boolean):void
      {
         this.bannerGone = true;
         if(param1)
         {
            this.showConflict = false;
            this.setSetting("Notices","ShowConflictNotice","0");
            this.saveSettings();
         }
         this.browser.invalidate();
      }

      // ---- input ---------------------------------------------------------------------------

      // True while Horizon holds every press and key: a popup is open or was asked for
      // and is built on the next settle frame (later), a text field is typing, Arrange
      // is up, the browser holds the keys, or Colors is asking before a delete.
      internal function capturing():Boolean
      {
         return this.pops.length > 0 || this.dueLater.length > 0 || this.textOwner != null || (this.arrange != null && this.arrange.visible) || this.browserKeys() || this.colorsAsking();
      }

      // True while the Colors delete question is up. The scrim stays down: the question
      // is drawn in the Colors card, and this only holds Enter, Tab and the controller.
      private function colorsAsking():Boolean
      {
         return this.colors != null && this.colors.asking == true;
      }

      // True while the browser holds the keys and the controller with no popup open:
      // the category grid is open, or the keys stand on a Moved-here row.
      private function browserKeys():Boolean
      {
         return this.browser != null && this.browser.keysHeld && this.shown("Browser") && !this.folded("Browser");
      }

      // Purpose: while a popup or text field holds every press, a clear sheet over the whole
      //    stage answers the engine's under-the-pointer test, so the 3D scene behind it gets no
      //    hover highlight and no part pick. Popups draw above it; input still comes from the
      //    DLL feed. Inputs: none. Outputs: none. Dependencies: pushState, which runs when the
      //    plugin takes the movie's lines, including at the end of the drive that opened the popup.
      private function updateScrim():void
      {
         if(this.scrim == null) { return; }
         var on:Boolean = this.pops.length > 0 || this.textOwner != null;
         var w:int = stage != null ? stage.stageWidth : 0;
         var h:int = stage != null ? stage.stageHeight : 0;
         var live:Boolean = on && w > 0 && h > 0;
         // The per-frame test reads plain numbers only; the mapped corners are computed when the
         // sheet opens, the stage size changes or the UI scale changes (Settings while a popup is open).
         if(live == this.scrimOn && (!live || (w == this.scrimW && h == this.scrimH && this.uiScale == this.scrimScale))) { return; }
         this.scrimOn = live;
         this.scrimW = w;
         this.scrimH = h;
         this.scrimScale = this.uiScale;
         var key:String = "";
         var a:Point = null;
         var b:Point = null;
         if(live)
         {
            a = this.popLayer.globalToLocal(new Point(0,0));
            b = this.popLayer.globalToLocal(new Point(w,h));
            key = w + "x" + h + "@" + Math.round(a.x) + "," + Math.round(a.y) + "," + Math.round(b.x) + "," + Math.round(b.y);
         }
         if(key == this.scrimKey) { return; }
         this.scrimKey = key;
         var g:Graphics = this.scrim.graphics;
         g.clear();
         if(key.length > 0)
         {
            g.beginFill(0x000000,SCRIM_ALPHA);
            g.drawRect(a.x,a.y,b.x - a.x,b.y - a.y);
            g.endFill();
         }
         this.scrim.visible = key.length > 0;
         if(this.debugOn) { this.note("SCRIM " + (key.length > 0 ? 1 : 0)); }
      }

      // True while something other than Find holds the pointer: the browser must not pick or
      //    preview parts from a hover then.
      internal function holdsPointer():Boolean
      {
         return this.pops.length > 0 || (this.textOwner != null && this.textOwner != this.browser) || (this.arrange != null && this.arrange.visible);
      }

      // Purpose: evidence for a palette the game closed while, or just after, a field was in
      //    use. Logged always in that window (rare), and on every close with Probe=1.
      private function notePaletteLost():void
      {
         var since:int = this.frame() - this.lastTextEnd;
         var typing:Boolean = this.textOwner != null;
         // Probe=1 only (diagnostics stay off by default); recent=1 marks a close while a field
         // was typing or within PALETTE_WATCH frames of one ending.
         if(!this.debugOn) { return; }
         this.note("FIND palette closed by game text=" + (typing ? this.textOwner.name : "-") + " sinceText=" + since + " recent=" + (typing || since <= PALETTE_WATCH ? 1 : 0) + " key=" + this.lastKey + " sinceKey=" + (this.frame() - this.lastKeyAt) + " sincePress=" + (this.frame() - this.lastPressAt) + " pops=" + this.pops.length);
         this.syncLog("palette");
      }

      // Purpose: whether a wheel step over Horizon's boxes is Horizon's, for the STATE line.
      // Inputs: none. Outputs: 1 in the builder, whose lists scroll; 0 while the hangar
      //    page is drawn: its cards take presses only and scroll nothing, so the plugin
      //    leaves the wheel over them to the game, as it is outside them.
      // Dependencies: HsbHangar.showing; the plugin's hsb::WheelInside reads the field.
      // Author: Moragar. Last modified: 2026-12-10.
      private function wheelOurs():int
      {
         return this.hangar != null && this.hangar.showing ? 0 : 1;
      }

      private function pushState():void
      {
         var w:int = stage != null ? stage.stageWidth : 0;
         var h:int = stage != null ? stage.stageHeight : 0;
         var arranging:Boolean = this.arrange != null && this.arrange.visible;
         var hotkeys:Boolean = this.hotkeysAllowed();
         this.updateScrim();
         var line:String = "STATE capture=" + (this.capturing() ? 1 : 0) + " text=" + (this.textOwner != null ? 1 : 0) + " arrange=" + (arranging ? 1 : 0) + " stage=" + w + "x" + h + " view=" + this.viewText() + " keys=" + (hotkeys && this.keyArrange != "0" ? 1 : 0) + " hide=" + (hotkeys ? this.keyCode(this.keyHide) : 0) + " find=" + (hotkeys ? this.keyCode(this.keyFind) : 0) + " assign=" + (hotkeys && this.assignOn ? this.keyCode(this.keyAssign) : 0) + " wheel=" + this.wheelOurs();
         this.lines.unshift(line);
         var nextHot:String = this.hotText();
         if(nextHot != this.hot)
         {
            this.hot = nextHot;
            this.lines.splice(1,0,"HOT " + nextHot);
         }
      }

      // The rectangles the DLL swallows presses and wheel in: every visible Horizon box, or the
      // whole screen while a popup, dialog, text field, the category grid or Arrange is open,
      // while the keys stand on a Moved-here row of the parts list, or while the rename card
      // is up.
      private function hotText():String
      {
         if(this.conflict || this.kit == null) { return "none"; }
         if(this.capturing()) { return "all"; }
         // The rename card is a question the game asks over everything: no press reaches
         // the ship or a panel behind it, and none reaches the game's field, which keeps
         // the keyboard. Keys are not held (capturing is false): typing stays the game's.
         if(this.renameUp()) { return "all"; }
         // The exit question, the same: presses are held, keys are not.
         if(this.exitUp()) { return "all"; }
         var out:Array = [];
         var boxes:Array = [this.power,this.card,this.flight,this.cluster,this.credits,this.browser,this.colors,this.hints,this.stats];
         // The hangar page's cards take presses too, so a click on one never reaches the ship.
         if(this.hangar != null) { boxes.push(this.hangar,this.hangar.nameBox,this.hangar.creditsBox,this.hangar.infoBox,this.hangar.promptBox); }
         if(this.upgrade != null) { boxes.push(this.upgrade); }
         var i:int = 0;
         while(i < boxes.length)
         {
            var b:HsbBox = boxes[i] as HsbBox;
            if(b == null) { i++; continue; }
            if(b.visible && b.parent != null && b.boxW > 0 && b.boxH > 0)
            {
               var tl:Point = this.localToGlobal(new Point(b.x,b.y));
               var br:Point = this.localToGlobal(new Point(b.x + b.boxW * b.scaleX,b.y + b.boxH * b.scaleY));
               out.push(int(Math.floor(tl.x)) + "," + int(Math.floor(tl.y)) + "," + int(Math.ceil(br.x - tl.x)) + "," + int(Math.ceil(br.y - tl.y)));
            }
            i++;
         }
         return out.length > 0 ? out.join(";") : "none";
      }

      private function onToken(param1:String):void
      {
         if(param1.length < 3) { return; }
         var bits:Array = param1.split(" ");
         var kind:String = String(bits[0]);
         if(kind == "M" && bits.length >= 4)
         {
            var mp:Point = this.globalToLocal(new Point(Number(bits[2]),Number(bits[3])));
            this.onPointer(String(bits[1]),mp.x,mp.y,bits.length < 5 || String(bits[4]) == "1");
            return;
         }
         if(kind == "W" && bits.length >= 4)
         {
            var wp:Point = this.globalToLocal(new Point(Number(bits[2]),Number(bits[3])));
            this.onWheel(Number(bits[1]),wp.x,wp.y,bits.length < 5 || String(bits[4]) == "1");
            return;
         }
         if(kind == "K") { this.onKey(param1.substring(2)); return; }
         if(kind == "C" && bits.length >= 2) { this.onChar(int(bits[1])); return; }
         if(kind == "LEAK") { this.leaks++; }
      }

      // Which box gets a point: popups first (topmost), then the rename card alone while it
      // is up, then Arrange, then panels.
      private function boxAt(param1:Number, param2:Number):HsbBox
      {
         var i:int = this.pops.length - 1;
         if(i >= 0) { return this.pops[i] as HsbBox; }
         // Under the rename card no panel takes a press: the card or nothing.
         if(this.renameUp()) { return this.rename.contains2(param1,param2) ? this.rename : null; }
         // Under the exit question no panel takes a press: the card or nothing.
         if(this.exitUp()) { return this.exit.contains2(param1,param2) ? this.exit : null; }
         var boxes:Array = [this.cluster,this.browser,this.colors,this.credits,this.power,this.card,this.flight,this.hints,this.stats];
         if(this.hangar != null) { boxes.push(this.hangar,this.hangar.nameBox,this.hangar.creditsBox,this.hangar.infoBox,this.hangar.promptBox); }
         if(this.upgrade != null) { boxes.push(this.upgrade); }
         var k:int = 0;
         while(k < boxes.length)
         {
            var b:HsbBox = boxes[k] as HsbBox;
            if(b.contains2(param1,param2)) { return b; }
            k++;
         }
         return null;
      }

      private function onPointer(param1:String, param2:Number, param3:Number, param4:Boolean):void
      {
         this.pointerX = param2;
         this.pointerY = param3;
         if(this.arrange != null && this.arrange.visible)
         {
            this.arrange.pointer(param1,param2,param3);
            return;
         }
         if(param1 == "M")
         {
            if(this.dragBox != null) { this.dragBox.onMove(param2,param3); return; }
            var over:HsbBox = this.boxAt(param2,param3);
            if(over != this.hoverBox)
            {
               if(this.hoverBox != null) { this.hoverBox.onHover(-1,-1); }
               this.hoverBox = over;
            }
            if(over != null) { over.onHover(param2,param3); }
            return;
         }
         if(param1 == "U")
         {
            if(this.dragBox != null)
            {
               var was:HsbBox = this.dragBox;
               this.dragBox = null;
               was.onRelease(param2,param3);
            }
            return;
         }
         if(param1 != "D" || !param4) { return; }
         this.lastPressAt = this.frame();
         // A popup was asked for and is built on the next frame: this press is its to
         // take, and it is not there yet, so the press does nothing.
         if(this.popDue) { return; }
         var top:HsbBox = this.topPop();
         if(top != null && !top.contains2(param2,param3))
         {
            if(top.lightDismiss) { this.closePop(top,false); }
            // A panel that holds every press ignores one outside it. The log keeps
            // where it landed and where the panel is: a pointer the game moved or
            // held would show here as presses that never reach the panel.
            else { this.note("POP press outside " + top.name + " at " + int(param2) + "," + int(param3) + " box=" + int(top.x) + "," + int(top.y) + "," + int(top.boxW * top.scaleX) + "," + int(top.boxH * top.scaleY)); }
            return;
         }
         if(top == null && this.browserKeys() && !this.browser.contains2(param2,param3))
         {
            this.browser.releaseKeys("press outside");
            return;
         }
         // A press outside the browser ends Find like a click away from a text field; a Horizon
         // control under the press still acts on it.
         if(top == null && this.textOwner == this.browser && !this.browser.contains2(param2,param3)) { this.browser.endFind("press outside"); }
         var target:HsbBox = this.boxAt(param2,param3);
         if(target == null) { return; }
         var hit:Object = target.hitAt(param2,param3);
         // The log names the box and the control hit by Horizon's own rectangles. Scaleform's
         // own hit test is not asked: it would walk the display list inside the plugin's
         // call.
         if(this.debugOn) { this.note("PRESS " + int(param2) + "," + int(param3) + " box=" + target.name + " hit=" + (hit != null ? String(hit.id) : "-")); }
         if(target.onPress(hit,param2,param3)) { this.dragBox = target; return; }
         if(hit != null) { this.act(target,String(hit.id),hit.data); }
      }

      private function onWheel(param1:Number, param2:Number, param3:Number, param4:Boolean):void
      {
         if(!param4 || this.popDue) { return; }
         var target:HsbBox = this.boxAt(param2,param3);
         if(target != null) { target.onWheel(param1,param2,param3); }
      }

      private function onKey(param1:String):void
      {
         this.lastKey = param1;
         this.lastKeyAt = this.frame();
         // A popup that is asked for and not built yet takes the key and does nothing.
         if(this.popDue) { return; }
         if(this.capturing())
         {
            if(param1 == "cancel") { this.cancelTop("key"); return; }
            if(param1 == "ok")
            {
               this.acceptTop("key");
               this.syncLog("enter");
               return;
            }
            // Tab is the game's Cancel on a keyboard. While Colors asks, it cancels the delete.
            if((param1 == "tab" || param1 == "tabprev") && this.colorsAsking()) { this.cancelTop("key"); return; }
         }
         if(this.arrange != null && this.arrange.visible)
         {
            this.arrange.key(param1);
            return;
         }
         if(this.textOwner != null)
         {
            if(this.textOwner.onKey(param1)) { return; }
         }
         var top:HsbBox = this.topPop();
         if(top != null)
         {
            top.onKey(param1);
            return;
         }
         if(this.browserKeys())
         {
            this.browser.onKey(param1);
            return;
         }
         if(!this.hotkeysAllowed()) { return; }
         if(param1 == "open") { this.openArrange(); return; }
         if(param1 == "hide") { this.toggleHide(); return; }
         if(param1 == "find" && this.shown("Browser") && !this.folded("Browser")) { this.browser.startFind(); return; }
         if(param1 == "assign" && this.assignOn)
         {
            this.note("ASSIGN by=key");
            this.openAssign();
         }
      }

      // Purpose: whether Horizon's own hotkeys (Hide all, Find, Ctrl+L for Arrange) may act.
      // Outputs: false while the player types in a vanilla text field (the ship-rename screen
      //    turns the name into an INPUT field with stage focus), while that screen is up, in the
      //    hangar view and while Horizon stands down for StarUI. STATE then sends keys=0 hide=0
      //    find=0, so the DLL lets those keys and their characters reach the game.
      private function hotkeysAllowed():Boolean
      {
         if(this.conflict || this.kit == null) { return false; }
         if(this.nativeOn("ShipRename_mc") || this.nativeOn("HangarInfoPanel_mc")) { return false; }
         if(this.nativeOn("ExitConfirmation_mc")) { return false; }
         var focus:InteractiveObject = stage != null ? stage.focus : null;
         var field:TextField = focus as TextField;
         if(field != null && field.type == TextFieldType.INPUT && !this.contains(field)) { return false; }
         return true;
      }

      private function onChar(param1:int):void
      {
         if(this.textOwner != null) { this.textOwner.onChar(param1); }
      }

      // Controller events while a Horizon popup is open, or while the browser holds the keys.
      private function padEvent(param1:String):void
      {
         if(this.arrange != null && this.arrange.visible)
         {
            var nudge:Object = {"Up":"up","Down":"down","Left":"left","Right":"right","LShoulder":"tabprev","RShoulder":"tab"};
            if(nudge[param1] != null) { this.arrange.key(String(nudge[param1])); }
            return;
         }
         var top:HsbBox = this.topPop();
         var map:Object = {"Up":"up","Down":"down","Left":"left","Right":"right","LShoulder":"tabprev","RShoulder":"tab","XButton":"x","YButton":"y"};
         if(top == null)
         {
            if(this.browserKeys() && map[param1] != null) { this.browser.onKey(String(map[param1])); }
            return;
         }
         if(map[param1] != null) { top.onKey(String(map[param1])); }
         else if(param1 != "Accept" && param1 != "Cancel" && param1 != "Escape" && param1 != "Enter" && this.debugOn) { this.note("PAD unhandled " + param1); }
      }

      internal function cancelTop(param1:String):void
      {
         if(this.popDue || this.frame() - this.lastCancel < DOUBLE_FRAMES) { return; }
         this.lastCancel = this.frame();
         if(this.textOwner != null && this.textOwner.onKey("cancel")) { return; }
         if(this.arrange != null && this.arrange.visible) { this.arrange.cancel(); return; }
         var top:HsbBox = this.topPop();
         if(top != null)
         {
            if(!top.onKey("cancel")) { this.closePop(top,false); }
            return;
         }
         if(this.colorsAsking()) { this.colors.onKey("cancel"); return; }
         if(this.browserKeys()) { this.browser.releaseKeys("cancel"); }
      }

      internal function acceptTop(param1:String):void
      {
         if(this.popDue || this.frame() - this.lastOk < DOUBLE_FRAMES) { return; }
         this.lastOk = this.frame();
         if(this.textOwner != null && this.textOwner.onKey("ok")) { return; }
         if(this.arrange != null && this.arrange.visible) { this.arrange.ok(); return; }
         var top:HsbBox = this.topPop();
         if(top != null) { top.onKey("ok"); return; }
         if(this.colorsAsking()) { this.colors.onKey("ok"); return; }
         if(this.browserKeys()) { this.browser.onKey("ok"); }
      }

      // Central actions for the simple panels; popups and the browser handle their own ids.
      internal function act(param1:HsbBox, param2:String, param3:*):void
      {
         // The hangar page's plain cards (ship name, prompts, overview) act through HsbHangar.
         if(this.hangar != null && this.hangar.owns(param1))
         {
            this.hangar.onAct(param2,param3);
            return;
         }
         if(param1 != this.power && param1 != this.card && param1 != this.cluster && param1 != this.credits && param1 != this.hints && param1 != this.stats)
         {
            param1.onAct(param2,param3);
            return;
         }
         switch(param2)
         {
            case "gear": this.openSettings(); break;
            case "assign": this.openAssign(); break;
            case "hide": this.toggleHide(); break;
            case "hint": this.sendHint(String(param3)); break;
            default:
               var dot:int = param2.indexOf(".");
               if(dot > 0)
               {
                  var id:String = param2.substring(0,dot);
                  var ids:Object = {"power":"Power","module":"Module","credits":"Credits","stats":"Stats","hints":"Hints"};
                  if(ids[id] != null) { this.setCollapsed(String(ids[id]),param2.substring(dot + 1) == "close"); }
               }
         }
      }

      internal function setCollapsed(param1:String, param2:Boolean):void
      {
         if(param2) { this.collapsed[param1] = true; }
         else { delete this.collapsed[param1]; }
         this.mark(param1);
         if(param1 == "Credits") { this.mark("Cluster"); }
         if(param1 == "Power") { this.mark("Module"); }
         // The parts window folds for this visit only. Panels/Browser is not a
         // setting any more, so the fold is not written.
         if(this.rememberLayout && param1 != "Browser")
         {
            this.setSetting("Panels",param1,param2 ? "0" : "1");
            this.saveSettings();
         }
      }

      // Purpose: fold or open sub-panels of the parts window's header (Categories,
      //    Search, Pills), one or several at once, and keep the choice.
      // Inputs: the sub-panel ids (SUBPANELS) and true to fold. Outputs: collapsed
      //    for each id that changes; with Remember my layout on, one Panels line per
      //    changed id and one write of the player file for the whole call, as
      //    setCollapsed does for a panel. Nothing is queued when no id changes. With
      //    the probe on, one log line: FOLD <id>=<0|1> per change.
      // Dependencies: setSetting, saveSettings, HsbBrowser.invalidate. Runs on a
      //    press only: no timer and nothing per frame.
      // Author: Moragar. Last modified: 2026-12-13.
      internal function setFolds(param1:Array, param2:Boolean):void
      {
         var changed:int = 0;
         var i:int = 0;
         while(i < param1.length)
         {
            var id:String = String(param1[i]);
            i++;
            if(SUBPANELS.indexOf(id) < 0 || (this.collapsed[id] == true) == param2) { continue; }
            if(param2) { this.collapsed[id] = true; }
            else { delete this.collapsed[id]; }
            changed++;
            if(this.rememberLayout) { this.setSetting("Panels",id,param2 ? "0" : "1"); }
            if(this.debugging) { this.note("FOLD " + id + "=" + (param2 ? "1" : "0")); }
         }
         if(changed == 0) { return; }
         if(this.rememberLayout) { this.saveSettings(); }
         if(this.browser != null) { this.browser.invalidate(); }
      }

      // Purpose: Hide all and Show all, for the header button and the Hide all key.
      // Inputs: none. Outputs: hideAll flipped and every panel marked, so the next
      //    settle frame takes every panel and tab off the screen, or puts each back
      //    as it was (shown). One log line, HIDEALL <0|1> panels=<n>: how many
      //    panels the game has up now, which is how many this hides or brings back.
      // Dependencies: shown, markAll, note. Runs on the press or the key only.
      // Author: Moragar. Last modified: 2026-12-12.
      internal function toggleHide():void
      {
         this.hideAll = !this.hideAll;
         this.markAll();
         var up:int = 0;
         var key:String;
         for(key in this.vis)
         {
            if(this.vis[key] == true && key != "Cluster") { up++; }
         }
         this.note("HIDEALL " + (this.hideAll ? 1 : 0) + " panels=" + up);
      }

      internal function beginText(param1:HsbBox):void
      {
         this.textOwner = param1;
      }

      internal function endText(param1:HsbBox):void
      {
         if(this.textOwner == param1)
         {
            this.textOwner = null;
            this.lastTextEnd = this.frame();
         }
      }

      // True for the game's Accept, Enter, Cancel or Escape within TEXT_GRACE frames after a
      // Horizon text field ended: that key ended the field and must not also act in the menu.
      internal function textGrace(param1:String):Boolean
      {
         if(param1 != "Accept" && param1 != "Enter" && param1 != "Cancel" && param1 != "Escape") { return false; }
         return this.frame() - this.lastTextEnd <= TEXT_GRACE;
      }

      internal function textActive(param1:HsbBox):Boolean
      {
         return this.textOwner == param1;
      }

      // ---- popups --------------------------------------------------------------------------

      internal function topPop():HsbBox
      {
         return this.pops.length > 0 ? this.pops[this.pops.length - 1] as HsbBox : null;
      }

      internal function openPop(param1:HsbBox):void
      {
         // Find keeps its text but stops typing, so ESC closes the popup instead of clearing
         // the search, and a popup with its own field gets the keyboard cleanly.
         if(this.browser != null) { this.browser.endFind("popup"); }
         // The box under the pointer stops its hover: a dwell must not pick a part under a popup.
         if(this.hoverBox != null) { this.hoverBox.onHover(-1,-1); this.hoverBox = null; }
         var at:int = this.pops.indexOf(param1);
         if(at >= 0) { this.pops.splice(at,1); }
         this.pops.push(param1);
         param1.scaleX = this.uiScale;
         param1.scaleY = this.uiScale;
         this.popLayer.addChild(param1);
         param1.visible = true;
         this.place();
      }

      internal function closePop(param1:HsbBox, param2:Boolean):void
      {
         var at:int = this.pops.indexOf(param1);
         if(at < 0) { return; }
         this.pops.splice(at,1);
         if(this.textOwner == param1) { this.textOwner = null; }
         param1.onClose(param2);
         if(param1.parent != null) { param1.parent.removeChild(param1); }
         this.kit.forget(param1);
         this.place();
      }

      // Purpose: place the Upgrade Ship screen's system strip: in the middle of the screen,
      //    on the row above the stats bar (the row of the prompt bar), where the game has
      //    its own strip. Inputs: the visible screen rectangle, the left and bottom edges
      //    place() uses, and the UI scale. Outputs: the strip's position and scale. Beside
      //    an open prompt bar the strip moves left until the two are clear of each other,
      //    never past the left edge. Dependencies: called from place() after the prompt
      //    and stats bars are placed; BAR_GAP.
      // Author: Moragar. Last modified: 2026-12-11.
      private function placeUpgrade(param1:Object, param2:Number, param3:Number, param4:Number):void
      {
         var strip:HsbUpgrade = this.upgrade;
         if(strip == null || !strip.visible) { return; }
         strip.scaleX = param4;
         strip.scaleY = param4;
         var w:Number = strip.boxW * param4;
         var floor:Number = this.stats.visible && !this.folded("Stats") ? this.stats.y - BAR_GAP : param3;
         var x:Number = param1.x + (param1.width - w) / 2;
         if(this.hints.visible && !this.folded("Hints") && this.hints.boxW > 0 && x + w > this.hints.x - BAR_GAP) { x = this.hints.x - BAR_GAP - w; }
         strip.x = Math.max(param2,x);
         strip.y = floor - strip.boxH * param4;
      }

      // Purpose: place the Rename Ship card: in the middle of the screen, where the game
      //    asks its own question. Inputs: the visible screen rectangle and the UI scale.
      // Outputs: the card's position and scale. The sheet the card draws behind itself
      //    is the screen around the card's middle, so it covers the screen from here.
      // Dependencies: called from place(); HsbRename.paintCard set the card's size.
      // Author: Moragar. Last modified: 2026-12-12.
      private function placeRename(param1:Object, param2:Number):void
      {
         var box:HsbRename = this.rename;
         if(box == null || !box.visible) { return; }
         box.scaleX = param2;
         box.scaleY = param2;
         box.x = param1.x + (param1.width - box.boxW * param2) / 2;
         box.y = param1.y + (param1.height - box.boxH * param2) / 2;
      }

      // Purpose: place the exit card: in the middle of the screen, where the game asks
      //    its own question. Inputs: the visible screen rectangle and the UI scale.
      // Outputs: the card's position and scale. The sheet the card draws behind itself
      //    is the screen around the card's middle, so it covers the screen from here.
      // Dependencies: called from place(); HsbExit.paintCard set the card's size.
      // Author: Moragar. Last modified: 2026-12-14.
      private function placeExit(param1:Object, param2:Number):void
      {
         var box:HsbExit = this.exit;
         if(box == null || !box.visible) { return; }
         box.scaleX = param2;
         box.scaleY = param2;
         box.x = param1.x + (param1.width - box.boxW * param2) / 2;
         box.y = param1.y + (param1.height - box.boxH * param2) / 2;
      }

      private function placePops(param1:Object):void
      {
         var i:int = 0;
         while(i < this.pops.length)
         {
            var p:HsbBox = this.pops[i] as HsbBox;
            var pw:Number = p.boxW * p.scaleX;
            var ph:Number = p.boxH * p.scaleY;
            if(p.anchorX < 0)
            {
               p.x = param1.x + (param1.width - pw) / 2;
               p.y = param1.y + Math.max(14,(param1.height - ph) / 2);
            }
            else
            {
               p.x = clampNum(p.anchorX,param1.x + 8,param1.x + param1.width - pw - 8,p.anchorX);
               p.y = clampNum(p.anchorY,param1.y + 8,param1.y + param1.height - ph - 8,p.anchorY);
            }
            i++;
         }
      }

      // Purpose: open the Settings window. Inputs: none. Outputs: the window asked
      //    for; it is built and opened on the next settle frame (later), because the
      //    gear press arrives inside the plugin's feed.
      // Dependencies: later, openSettingsNow. Author: Moragar. Last modified: 2026-12-10.
      internal function openSettings():void
      {
         if(this.colors.previewing) { return; }
         var self:HorizonShipBuilder = this;
         this.later(function():void { self.openSettingsNow(); });
      }

      // Builds and opens the Settings window. Called on a settle frame only (openSettings).
      private function openSettingsNow():void
      {
         if(this.colors.previewing) { return; }
         var s:HsbSettings = new HsbSettings(this.kit,this);
         // A negative anchor centers the window on both axes.
         s.anchorX = -1;
         s.anchorY = -1;
         this.openPop(s);
         s.paint();
         this.place();
         this.note("SETTINGS open");
      }

      // Purpose: open Arrange. Inputs: none. Outputs: Arrange asked for; its overlay is
      //    built (the first time) and shown on the next settle frame (later), because
      //    its key and its Settings button arrive inside the plugin's feed.
      // Dependencies: later, openArrangeNow. Author: Moragar. Last modified: 2026-12-10.
      internal function openArrange():void
      {
         if(this.conflict) { return; }
         var self:HorizonShipBuilder = this;
         this.later(function():void { self.openArrangeNow(); });
      }

      // Builds and shows Arrange. Called on a settle frame only (openArrange).
      private function openArrangeNow():void
      {
         if(this.conflict) { return; }
         while(this.pops.length > 0) { this.closePop(this.topPop(),false); }
         if(this.arrange == null)
         {
            this.arrange = new HsbArrange(this.kit,this);
            addChild(this.arrange);
         }
         this.arrange.open();
         this.note("ARRANGE open");
      }

      internal function arrangeBoxes():Array
      {
         var out:Array = [];
         var labels:Object = {"Power":"POWER","Module":"SELECTED MODULE","Credits":"CREDITS","Browser":"PARTS BROWSER","Stats":"STATS","Hints":"HINTS","Cluster":"TOP CLUSTER"};
         var i:int = 0;
         while(i < PANELS.length)
         {
            var id:String = String(PANELS[i]);
            var list:Array = this.boxesFor(id);
            var lead:HsbBox = null;
            var k:int = 0;
            while(k < list.length)
            {
               if((list[k] as HsbBox).visible) { lead = list[k] as HsbBox; break; }
               k++;
            }
            if(lead != null && lead.boxW > 0)
            {
               out.push({"id":id,"label":labels[id],"box":lead,"x":lead.x,"y":lead.y,"w":lead.boxW * lead.scaleX,"h":lead.boxH * lead.scaleY});
            }
            i++;
         }
         return out;
      }

      internal function moveBox(param1:String, param2:Number, param3:Number):void
      {
         var list:Array = this.boxesFor(param1);
         var i:int = 0;
         while(i < list.length)
         {
            (list[i] as HsbBox).x = param2;
            (list[i] as HsbBox).y = param3;
            i++;
         }
      }

      internal function storeAnchor(param1:String, param2:Number, param3:Number, param4:Number, param5:Number):void
      {
         var r:Object = this.viewRect();
         var midX:Number = param2 + param4 / 2;
         var midY:Number = param3 + param5 / 2;
         var cx:Number = r.x + r.width / 2;
         var cy:Number = r.y + r.height / 2;
         var ax:String = "C";
         var dx:Number = Math.round(param2 - (cx - param4 / 2));
         if(Math.abs(midX - cx) >= r.width / 6)
         {
            if(midX < cx) { ax = "L"; dx = Math.round(param2 - (r.x + this.margin)); }
            else { ax = "R"; dx = Math.round(r.x + r.width - this.margin - param4 - param2); }
         }
         var ay:String = "C";
         var dy:Number = Math.round(param3 - (cy - param5 / 2));
         if(Math.abs(midY - cy) >= r.height / 6)
         {
            if(midY < cy) { ay = "T"; dy = Math.round(param3 - (r.y + this.margin)); }
            else { ay = "B"; dy = Math.round(r.y + r.height - this.margin - param5 - param3); }
         }
         this.lay[param1 + "X"] = ax + String(int(dx));
         this.lay[param1 + "Y"] = ay + String(int(dy));
      }

      internal function arrangeDone(param1:Boolean, param2:Object, param3:Number, param4:Number):void
      {
         if(param1)
         {
            var i:int = 0;
            while(i < PANELS.length)
            {
               var id:String = String(PANELS[i]);
               var x:String = this.lay[id + "X"] != null ? String(this.lay[id + "X"]) : "-1";
               var y:String = this.lay[id + "Y"] != null ? String(this.lay[id + "Y"]) : "-1";
               this.note("ARRANGE " + id + "X=" + x);
               this.note("ARRANGE " + id + "Y=" + y);
               i++;
            }
            this.barDx = param3;
            this.barDy = param4;
            this.note("ARRANGE ArrangeBarX=" + int(param3));
            this.note("ARRANGE ArrangeBarY=" + int(param4));
            this.note("ARRANGE END");
         }
         else
         {
            this.lay = param2;
         }
         this.place();
         this.note(param1 ? "ARRANGE saved" : "ARRANGE cancel");
      }

      internal function resetLayout():void
      {
         this.lay = {};
         this.place();
      }

      // Purpose: forget the saved Arrange layout in the user ini (Reset all settings).
      // Inputs: none. Outputs: ARRANGE lines with -1 (default spot) and a zero bar offset.
      // Dependencies: the DLL's ARRANGE merge (HorizonShipBuilder.user.ini [Layout]).
      internal function clearLayoutSaved():void
      {
         var i:int = 0;
         while(i < PANELS.length)
         {
            this.note("ARRANGE " + String(PANELS[i]) + "X=-1");
            this.note("ARRANGE " + String(PANELS[i]) + "Y=-1");
            i++;
         }
         this.barDx = 0;
         this.barDy = 0;
         this.note("ARRANGE ArrangeBarX=0");
         this.note("ARRANGE ArrangeBarY=0");
         this.note("ARRANGE END");
      }

      // ---- files ---------------------------------------------------------------------------

      // Purpose: queue a request for the DLL's file job. The DLL accepts only the builder's own
      //    folders (pills, packs, schemes, the pill profile) and sanitized file names.
      // Inputs: kind (PILLS, SCHEMES, PROFILE), verb plus arguments, body text, reply callback
      //    function(ok:Boolean, payload:String).
      // Outputs: none now; the callback runs when files() receives the reply.
      internal function fileOp(param1:String, param2:Array, param3:String, param4:Function):void
      {
         this.fileSeq++;
         var id:String = "f" + this.fileSeq;
         if(param4 != null) { this.fileWait[id] = param4; }
         var parts:Array = [id,param1].concat(param2);
         var clean:Array = [];
         var i:int = 0;
         while(i < parts.length)
         {
            clean.push(String(parts[i]).split("\t").join(" ").split("\n").join(" "));
            i++;
         }
         this.fileOut.push(clean.join("\t") + "\t" + escapeText(param3));
         // The plugin drains this on the next exchange, so a full queue means it is not answering.
         // The oldest request fails at once rather than waiting for a reply that cannot come.
         if(this.fileOut.length > FILE_QUEUE_MAX)
         {
            var dropped:String = String(this.fileOut.shift());
            var dropId:String = dropped.substring(0,dropped.indexOf("\t"));
            var dropCb:Function = this.fileWait[dropId] as Function;
            delete this.fileWait[dropId];
            this.note("FILE queue full dropped=1");
            if(dropCb != null)
            {
               try { dropCb(false,""); }
               catch(err:Error) { this.note("FILE reply failed " + err.errorID); }
            }
         }
         this.exchange();
      }

      // Purpose: write a shared pill or scheme file to its user folder without replacing one.
      // Inputs: kind (PILLS or SCHEMES), extension, the first try (1 for the plain name), and
      //    for try n stemFor(n) and textFor(n); done(ok, file, n): on ok the file written and
      //    its try, on a failure n is -1 when every name was taken, else 0.
      // Rule: the DLL refuses a name that a file or folder already holds ("exists"), and the
      //    next try asks for "name 2", "name 3"... up to SHARE_TRIES, so a player's file is
      //    never written over.
      internal function writeShare(param1:String, param2:String, param3:int, param4:Function, param5:Function, param6:Function):void
      {
         var self:HorizonShipBuilder = this;
         var n:int = param3;
         var attempt:Function = function():void
         {
            var file:String = String(param4(n)) + param2;
            self.fileOp(param1,["WRITE","user",file],String(param5(n)),function(param7:Boolean, param8:String):void
            {
               if(!param7 && param8 == "exists" && n < SHARE_TRIES)
               {
                  n++;
                  attempt();
                  return;
               }
               param6(param7,param7 && param8.length > 0 ? param8 : file,param7 ? n : (param8 == "exists" ? -1 : 0));
            });
         };
         attempt();
      }

      // "name" for try 1, then "name 2", "name 3"..., cut to fit param3 characters.
      internal static function numberedName(param1:String, param2:int, param3:int):String
      {
         if(param2 <= 1) { return param1.substring(0,param3); }
         var tail:String = " " + param2;
         return HsbPillModel.trim(param1.substring(0,param3 - tail.length)) + tail;
      }

      // The errorID of a caught throw, or -1 when the throw is not an Error.
      internal static function faultId(param1:*):int
      {
         try { if(param1 is Error) { return Error(param1).errorID; } }
         catch(err:*) { }
         return -1;
      }

      internal static function escapeText(param1:String):String
      {
         if(param1 == null) { return ""; }
         return param1.split("\\").join("\\\\").split("\r").join("").split("\n").join("\\n").split("\t").join("\\t");
      }

      internal static function unescapeText(param1:String):String
      {
         var out:String = "";
         var i:int = 0;
         while(i < param1.length)
         {
            var c:String = param1.charAt(i);
            if(c == "\\" && i + 1 < param1.length)
            {
               var n:String = param1.charAt(i + 1);
               out += n == "n" ? "\n" : (n == "t" ? "\t" : n);
               i += 2;
               continue;
            }
            out += c;
            i++;
         }
         return out;
      }

      // Purpose: take the pill profile the DLL read at open. Inputs: the reply (ok, text); on a
      //    failed read the text is "missing", "damaged", "unreadable" or "waiting". "waiting"
      //    means the Documents folder was not known yet: saving stays on "loading" and nothing
      //    is treated as a bad file. Outputs: the loaded
      //    pills, or the defaults with saving locked when a profile exists that the movie cannot
      //    use. Saving stays locked ("loading") until this reply, so an early edit never
      //    replaces the file.
      // Rules: only "missing" (or an empty or blank file) may start fresh and be saved over; the
      //    DLL then keeps ShipBuilderPills.bak as it was for the visit, and an empty or blank
      //    file says so on screen. A damaged profile (one that does not parse, or "damaged": a
      //    NUL byte) is set aside by the DLL (PROFILE BAD), and saving stays locked ("setaside")
      //    until the DLL confirms it is out of the way (onSetAside). One that could not be read,
      //    is too long to parse, comes from a newer version or that the model failed to take in
      //    is left as it is and never saved over. A save refused while loading runs when saving
      //    opens on the pills on screen; a profile that loads replaces them, and a line says so.
      private function onProfile(param1:Boolean, param2:String):void
      {
         if(!param1)
         {
            if(param2 == "damaged") { this.setAsideProfile(); }
            else if(param2 == "waiting")
            {
               this.note("PILLS profile waiting");
            }
            else
            {
               this.pillsBakKept = param2 == "missing";
               this.lockPills(param2 == "missing" ? "" : "unreadable");
               this.note("PILLS profile " + (param2 == "missing" ? "none" : "unreadable, saving off"));
               if(param2 == "missing") { this.runWaitingSave(); }
            }
            return;
         }
         if(isBlank(param2))
         {
            this.pillsEmpty = true;
            this.pillsBakKept = true;
            this.lockPills("");
            this.note("PILLS profile empty");
            this.runWaitingSave();
            return;
         }
         var count:int = this.pills.load(param2);
         if(count >= 0)
         {
            this.pillsLock = "";
            this.pillsDropped = this.pillsWaiting;
            this.pillsWaiting = false;
            this.note("PILLS profile loaded n=" + count + (this.pillsDropped ? ", earlier changes dropped" : ""));
         }
         else if(count == HsbPillModel.LOAD_BAD) { this.setAsideProfile(); }
         else if(count == HsbPillModel.LOAD_FAILED)
         {
            this.lockPills("loadfailed");
            this.note("PILLS profile load failed, saving off");
         }
         else
         {
            this.lockPills(count == HsbPillModel.LOAD_NEWER ? "newer" : "toolong");
            this.note("PILLS profile " + (count == HsbPillModel.LOAD_NEWER ? "newer" : "too long") + ", saving off");
         }
         this.browser.invalidate();
      }

      // Asks the DLL to set the damaged profile aside; saving waits for its answer.
      private function setAsideProfile():void
      {
         this.lockPills("setaside");
         this.note("PILLS profile bad, setting it aside");
         this.fileOp("PROFILE",["BAD"],"",this.onSetAside);
      }

      // Purpose: take the DLL's answer to PROFILE BAD. Inputs: ok, and on a failure the reason:
      //    "exists" when a ShipBuilderPills.bad.json is already there, otherwise "failed".
      // Outputs: on ok, saving opens with the starter pills, the DLL keeps ShipBuilderPills.bak
      //    as it was for the visit, and a save refused meanwhile runs. On a failure, saving
      //    stays locked for this visit and the damaged file stays where it is; the next visit
      //    tries again.
      private function onSetAside(param1:Boolean, param2:String):void
      {
         if(!param1)
         {
            this.lockPills(param2 == "exists" ? "badexists" : "badfailed");
            this.note("PILLS profile set aside failed " + (param2 == "exists" ? "exists" : "error") + ", saving off");
            return;
         }
         this.pillsSetAside = true;
         this.pillsBakKept = true;
         this.lockPills("");
         this.note("PILLS profile set aside");
         this.runWaitingSave();
      }

      // Runs a save refused while saving was locked, once saving opens on the pills on screen.
      private function runWaitingSave():void
      {
         if(!this.pillsWaiting) { return; }
         this.pillsWaiting = false;
         this.savePills();
      }

      private function lockPills(param1:String):void
      {
         this.pillsLock = param1;
         if(this.browser != null) { this.browser.invalidate(); }
      }

      // True for text with nothing but JSON whitespace (spaces, tabs, line ends), as the DLL's
      // ProfileBlank: such a profile holds no pills.
      internal static function isBlank(param1:String):Boolean
      {
         return param1 == null || /^[ \t\r\n]*$/.test(param1);
      }

      // The lines the browser shows while pill changes cannot be saved, or after the profile
      // was set aside or empty; empty when there is nothing to say. Lines are joined by "\n".
      internal function pillsWarning():String
      {
         switch(this.pillsLock)
         {
            case "loading": return this.pillsWaiting ? "Pill changes wait: the pills file is still loading" : "";
            case "setaside": return "Pill changes wait: the damaged pills file is being set aside";
            case "badexists": return "Pill changes are not saved: the pills file is damaged\nMove ShipBuilderPills.bad.json away, then reopen the builder\nIt is in Data\\Interface\\HorizonUI\\shipbuilder\\";
            case "badfailed": return "Pill changes are not saved: the pills file is damaged\nIt could not be renamed to ShipBuilderPills.bad.json\nClose programs using the pills file, then reopen the builder";
            case "unreadable": return "Pill changes are not saved: the pills file could not be read";
            case "loadfailed": return "Pill changes are not saved: the pills file could not be loaded";
            case "newer": return "Pill changes are not saved: the pills file is from a newer version";
            case "toolong": return "Pill changes are not saved: the pills file is too long to read";
            case "full": return "Pill changes are not saved: too many pills and rules for one file";
            case "unsavable": return "Pill changes are not saved: a pill holds data the file cannot keep";
         }
         if(this.pillsSaveFailed) { return "Pill changes are not saved: the pills file could not be written"; }
         if(this.pillsDropped) { return "Pill changes made while the pills file loaded were not kept"; }
         if(this.pillsSetAside) { return "The damaged pills file is kept as ShipBuilderPills.bad.json\nAn older copy may be in ShipBuilderPills.bak"; }
         if(this.pillsEmpty) { return "The pills file was empty, so the starter pills are shown\nAn older copy may be in ShipBuilderPills.bak"; }
         return "";
      }

      // Purpose: write the pill profile. Inputs: the pill model. Outputs: true when one PROFILE
      //    WRITE was queued, false when saving is locked or the text cannot be kept; a failed
      //    reply to the latest save shows pillsWarning's
      //    "could not be written" line until a later save succeeds. Rule: the movie never
      //    writes what its own reader would refuse (longer than HsbJson.MAX_CHARS, or text
      //    HsbJson.parse rejects), so a saved profile always loads again. "full" and
      //    "unsavable" clear on the next save that passes, so removing the pills that caused
      //    them unlocks saving. A save refused while the profile loads, or while the damaged
      //    profile is being set aside, waits for that (runWaitingSave).
      internal function savePills():Boolean
      {
         var retry:Boolean = this.pillsLock == "full" || this.pillsLock == "unsavable";
         if(this.pillsLock.length > 0 && !retry)
         {
            if((this.pillsLock == "loading" || this.pillsLock == "setaside") && !this.pillsWaiting)
            {
               this.pillsWaiting = true;
               if(this.browser != null) { this.browser.invalidate(); }
            }
            this.note("PILLS save refused " + this.pillsLock);
            return false;
         }
         var text:String = null;
         try { text = this.pills.save(); }
         catch(err:*) { text = null; this.note("PILLS save fault " + faultId(err)); }
         if(text == null)
         {
            this.lockPills("unsavable");
            this.note("PILLS save refused unreadable");
            return false;
         }
         if(text.length > HsbJson.MAX_CHARS)
         {
            this.lockPills("full");
            this.note("PILLS save refused toolong");
            return false;
         }
         if(HsbJson.parse(text) == null)
         {
            this.lockPills("unsavable");
            this.note("PILLS save refused unreadable");
            return false;
         }
         if(retry) { this.lockPills(""); }
         var seq:int = ++this.pillsSaveSeq;
         this.fileOp("PROFILE",["WRITE"],text,function(param1:Boolean, param2:String):void
         {
            note("PILLS save " + (param1 ? "ok" : "failed") + (seq != pillsSaveSeq ? ", a later save decides" : ""));
            if(seq != pillsSaveSeq) { return; }
            var was:String = pillsWarning();
            pillsSaveFailed = !param1;
            if(param1) { pillsDropped = false; }
            if(browser != null && pillsWarning() != was) { browser.invalidate(); }
         });
         return true;
      }

      // ---- helpers -------------------------------------------------------------------------

      internal static function clampInt(param1:int, param2:int, param3:int):int
      {
         return param1 < param2 ? param2 : (param1 > param3 ? param3 : param1);
      }

      internal static function clampNum(param1:Number, param2:Number, param3:Number, param4:Number):Number
      {
         if(isNaN(param1)) { return param4; }
         if(param3 < param2) { return param2; }
         return param1 < param2 ? param2 : (param1 > param3 ? param3 : param1);
      }

      // Time in 1/60 s steps from getTimer(), so the frame-count constants keep their
      // meaning without a per-frame counter.
      internal function frame():int
      {
         return int(getTimer() * 0.06);
      }

      internal function partCredits():Number
      {
         return this.dCost != null ? Number(this.dCost.uPlayerCredits) : NaN;
      }

      // Purpose: ask the plugin to write the probe log to disk at once (it does when it reads
      //    this frame's lines) instead of on its next tick. Used only at Enter and pill-name
      //    commits, so a crash right after leaves those lines on disk.
      internal function syncLog(param1:String):void
      {
         this.note("SYNC " + param1);
         this.exchange();
      }

      internal function note(param1:String):void
      {
         var clean:String = param1.split("\n").join(" ").split("\r").join(" ");
         if(this.lines.length > 0 && String(this.lines[0]).indexOf("FONT drop n=") == 0) { this.lines.shift(); }
         this.lines.push(clean);
         while(this.lines.length > LOG_CAP)
         {
            this.lines.shift();
            this.linesDropped++;
         }
         if(this.linesDropped > 0)
         {
            this.lines.unshift("FONT drop n=" + this.linesDropped);
            if(this.lines.length > LOG_CAP)
            {
               this.lines.splice(1,1);
               this.linesDropped++;
               this.lines[0] = "FONT drop n=" + this.linesDropped;
            }
         }
      }
   }
}
