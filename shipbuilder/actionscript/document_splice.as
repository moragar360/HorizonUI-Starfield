package
{
   // Notes for the desktop builder. Do not place this class on the stage.
   // Splice the steps below into BOTH vanilla movies:
   // spaceshipeditormenu.swf and spaceshipeditormenu_lrg.swf.
   // Keep the vanilla document class. Do not replace either movie with a new one.
   // Compile every .as file in this folder except this one (HorizonShipBuilder, Hsb*, and
   // HorizonShipBuilderProbe) against the classes already in that vanilla movie, including
   // Shared.AS3.Data.BSUIDataManager and Shared.AS3.Events.CustomEvent.
   public class HorizonShipBuilderSpliceNotes
   {
      // 1. Put both scripts in the same script list as the document class.
      //    Inside the SpaceshipEditorMenu package, add:
      //    import HorizonShipBuilder;
      //    import HorizonShipBuilderProbe;
      //
      // 2. Add these members on SpaceshipEditorMenu:
      //    public var hsb:HorizonShipBuilder;
      //    public var BGSCodeObj:Object;
      //
      //    The stock document does not declare a code object, and this menu never
      //    receives one. Menus that call native functions declare the object and
      //    create it in the constructor, after super(), while the movie is created.
      //    The decompile prints the RepairButtonHintData assignment above super().
      //    Keep that vanilla line after super(), then create the code object. A
      //    this. line before super() does not construct:
      //    public function SpaceshipEditorMenu()
      //    {
      //       super();
      //       this.RepairButtonHintData = new ButtonBaseData("$REPAIR",[new UserEventData("Repair",this.SendRepairEvent)]);
      //       this.BGSCodeObj = new Object();
      //       // the rest of the vanilla constructor stays here
      //    }
      //    A plain Object accepts a new function. The document class still does not,
      //    so hsbDll is not added to the document. The constructor runs before the
      //    movie-created notice, so the object is present the first time the plugin looks.
      //
      // 3. If the class already overrides onAddedToStage, add these lines at the
      //    end of that function, after super.onAddedToStage() and the vanilla
      //    data subscriptions:
      //    this.hsb = new HorizonShipBuilder(this);
      //    this.addChild(this.hsb);
      //
      //    If this decompile has no onAddedToStage, add the override:
      //    override public function onAddedToStage():void
      //    {
      //       super.onAddedToStage();
      //       this.hsb = new HorizonShipBuilder(this);
      //       this.addChild(this.hsb);
      //    }
      //
      //    Do not construct HorizonShipBuilderProbe here. The gold layer creates
      //    it only when the user ini sets Probe=1. The default path has no
      //    overlay and no F keys.
      //
      // 4. Add these methods. menuObj.Invoke looks them up on the document.
      //    public function hsbProbePing():String
      //    {
      //       return this.hsb != null ? this.hsb.ping() : "";
      //    }
      //
      //    public function hsbTakeLines():String
      //    {
      //       return this.hsb != null ? this.hsb.takeLines() : "";
      //    }
      //
      //    public function hsbProbeHotkey(param1:Number):void
      //    {
      //    }
      //
      //    public function hsbProbeStage():String
      //    {
      //       return this.hsb != null ? this.hsb.stageBox() : "";
      //    }
      //
      //    public function hsbSetDebug(param1:Number):void
      //    {
      //       if(this.hsb != null) { this.hsb.setDebug(param1); }
      //    }
      //
      //    public function hsbApply(param1:String):void
      //    {
      //       if(this.hsb != null) { this.hsb.apply(param1); }
      //    }
      //
      //    public function hsbFeed(param1:String):void
      //    {
      //       if(this.hsb != null) { this.hsb.feed(param1); }
      //    }
      //
      //    public function hsbSaved(param1:Number):void
      //    {
      //       if(this.hsb != null) { this.hsb.saved(param1); }
      //    }
      //
      //    public function hsbTakeFiles():String
      //    {
      //       return this.hsb != null ? this.hsb.takeFiles() : "";
      //    }
      //
      //    public function hsbFiles(param1:String):void
      //    {
      //       if(this.hsb != null) { this.hsb.files(param1); }
      //    }
      //
      //    public function hsbIndex(param1:String):void
      //    {
      //       if(this.hsb != null) { this.hsb.index(param1); }
      //    }
      //
      //    public function hsbMakers():void
      //    {
      //       if(this.hsb != null) { this.hsb.makers(); }
      //    }
      //
      //    The document class is not dynamic, so the plugin cannot add hsbDll onto it.
      //    The plugin puts the native function on the BGSCodeObj this constructor
      //    created. This method forwards to that function. If it is not there yet,
      //    Horizon steps aside and the vanilla clips stay clickable.
      //    public function hsbDll(param1:String, param2:String):void
      //    {
      //       var code:Object = null;
      //       try { code = this["BGSCodeObj"]; } catch(err:Error) { code = null; }
      //       var native:Object = code != null ? code["hsbDll"] : null;
      //       if(native is Function)
      //       {
      //          if(this.hsb != null) { this.hsb.callbackUp(); }
      //          (native as Function).call(code, param1, param2);
      //          return;
      //       }
      //       if(this.hsb != null) { this.hsb.callbackDown(); }
      //    }
      //
      //    This forwarder is void. The parts list calls the native function on
      //    BGSCodeObj itself when it needs the maker lines that function returns.
      //
      //    public function hsbWake():void
      //    {
      //       if(this.hsb != null) { this.hsb.wake(); }
      //    }
      //
      //    The movie calls hsbDll("ready", "lines", "files" or "drive", text) on the
      //    document. The plugin does not poll the movie. An older movie that never
      //    calls hsbDll keeps the game's own input.
      //
      // 4b. Private font test only (clone cell c5). Add this method on SpaceshipEditorMenu.
      //    It makes one TextField inside the document class, the way the HUD's own text
      //    code does. Without it, c5 logs skip reason=nomethod and nothing else changes.
      //    If the class does not already import them, add import flash.text.TextField;
      //    and import flash.text.TextFormat; next to its other imports.
      //    public function hsbNewText(param1:String, param2:Number, param3:uint, param4:String):TextField
      //    {
      //       var t:TextField = new TextField();
      //       t.embedFonts = true;
      //       t.selectable = false;
      //       t.mouseEnabled = false;
      //       var f:TextFormat = new TextFormat(param1,param2,param3);
      //       t.defaultTextFormat = f;
      //       t.text = param4;
      //       t.setTextFormat(f);
      //       t.textColor = param3;
      //       return t;
      //    }
      //
      // 5. ProcessUserEvent returns Boolean. While a Horizon popup, dialog, text
      //    field, the category grid or Arrange is open, return true before the
      //    vanilla body so Esc does not open the exit confirm. Do not return early
      //    on the default path. Let the vanilla body keep running then.
      //    public function ProcessUserEvent(param1:String, param2:Boolean):Boolean
      //    {
      //       if(this.hsb != null && this.hsb.wantsEvent(param1, param2))
      //       {
      //          return true;
      //       }
      //       // vanilla body stays here
      //    }
      //
      // 6. OnLeftStickInput returns Boolean. While Horizon captures input, return true
      //    before the vanilla body so the stick does not scroll the hidden palette or
      //    Flight Check list behind a Horizon popup. Keep the vanilla body otherwise.
      //    Pass the game's fourth and sixth arguments on (whether this call is a step,
      //    and the step's direction). A step down on the last row of the parts list
      //    then walks on into the Moved-here rows, and Horizon returns true for that
      //    step as well. A movie spliced with the earlier line, wantsStick() with no
      //    arguments, still works; the stick then takes no part in the Moved-here rows.
      //    Spacing inside the call does not matter: a decompiler may print
      //    wantsStick(param4,param6). A check that a movie carries this line should
      //    compare with all whitespace removed, as tests/probe_logic_test.cpp does.
      //    public function OnLeftStickInput(param1:Number, param2:Number, param3:Number, param4:Boolean, param5:Boolean, param6:uint):Boolean
      //    {
      //       if(this.hsb != null && this.hsb.wantsStick(param4, param6))
      //       {
      //          return true;
      //       }
      //       // vanilla body stays here
      //    }
      //
      // 7. Do not import fonts into either movie. HorizonShipBuilder takes a fontName
      //    from enumerateFonts(false). Body prefers a face this movie embeds
      //    (NB Grotesk R Semibold, then NB Architekt, then NB Architekt Light), then
      //    Roboto Regular, then Exo 2 Regular. Bold prefers a listed face whose
      //    fontStyle contains "bold": NB Grotesk R Bold, then Roboto Bold, then
      //    Exo 2 Bold. The first of those with hasGlyphs wins. Heading, button and
      //    active-tab fields set bold and italic from that face's fontStyle.
      //    A face that failed hasGlyphs is not kept. A BitmapData.draw error 2077
      //    is logged as draw=skip and does not choose a face. The font list is
      //    logged on the first try only. A private-test strip along the top draws
      //    Ab12 once per face with embedFonts true and false, plus the three bold
      //    faces with bold and italic set. The strip is drawn only when FontStrip=1.
      //    The repo default is 0. The private test package sets the installed
      //    default to 1. After importScript, run shipbuilder/font_marker_gate.py
      //    on the re-exported script.
   }
}
