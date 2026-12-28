package
{
   import Components.Icons.DynamicPoiIcon;
   import Shared.AS3.BSScrollingConfigParams;
   import Shared.AS3.BSScrollingContainer;
   import Shared.AS3.Data.BSUIDataManager;
   import Shared.AS3.Data.FromClientDataEvent;
   import Shared.AS3.Events.CustomEvent;
   import Shared.AS3.Events.ScrollingEvent;
   import Shared.AS3.IMenu;
   import Shared.Components.ButtonControls.ButtonBar.ButtonBar;
   import Shared.Components.ButtonControls.ButtonData.ButtonBaseData;
   import Shared.Components.ButtonControls.ButtonData.UserEventData;
   import Shared.Components.ButtonControls.Buttons.IButton;
   import Shared.EnumHelper;
   import Shared.GlobalFunc;
   import Shared.InventoryItemUtils;
   import Shared.MapMarkerUtils;
   import flash.display.DisplayObject;
   import flash.display.DisplayObjectContainer;
   import flash.display.MovieClip;
   import flash.events.Event;
   import flash.events.TimerEvent;
   import flash.geom.ColorTransform;
   import flash.geom.Point;
   import flash.geom.Rectangle;
   import flash.text.TextField;
   import flash.utils.Timer;
   import scaleform.gfx.Extensions;
   import scaleform.gfx.TextFieldEx;
   import Components.PlanetInfoCard.TraitsIcon;
   import flash.display.Shape;
   import flash.display.Sprite;
   import flash.events.IOErrorEvent;
   import flash.net.URLLoader;
   import flash.net.URLRequest;
   import flash.text.TextFieldAutoSize;
   import flash.text.TextFormat;
   import flash.utils.getTimer;
   
   [Embed(source="/_assets/assets.swf", symbol="symbol379")]
   public class MonocleMenu extends IMenu
   {
      
      public var RightInfoDisplay_mc:MovieClip;
      
      public var TrackingDisplay_mc:MovieClip;
      
      public var PlanetInfo_mc:MovieClip;
      
      public var range_mc:MovieClip;
      
      public var MaxScannerRange_mc:MovieClip;
      
      public var ButtonBar_mc:ButtonBar;
      
      public var OuterCircle_mc:MovieClip;
      
      public var ScanMapMarkerHolder_mc:ScanMapMarkerHolder;
      
      public var NearbyPOIDisplay_mc:MovieClip;
      
      public var TraitIcon_mc:MovieClip;
      
      public var ResourceArc_mc:ResourceArc;
      
      public var Gradient_mc:MovieClip;
      
      private var isMenuOpening:Boolean = true;
      
      private var isMenuClosing:Boolean = false;
      
      private var bDoingSocialScan:Boolean = false;
      
      private var HarvestButtonData:ButtonBaseData;
      
      private var SocialScanButtonData:ButtonBaseData;
      
      private var BioscanButtonData:ButtonBaseData;
      
      private var OpenDoorButtonData:ButtonBaseData;
      
      private var ShowResourcesButtonData:ButtonBaseData;
      
      private var FastTravelButtonData:ButtonBaseData;
      
      private var SocialSpellButtonData:ButtonBaseData;
      
      private var PlaceBeaconButtonData:ButtonBaseData;
      
      private var PhotoModeButtonData:ButtonBaseData;
      
      private var SurfaceMapButtonData:ButtonBaseData;
      
      private var ZoomButtonData:ButtonBaseData;
      
      private var HiddenButtonData:ButtonBaseData;
      
      private var ContainerTakeData:ButtonBaseData;
      
      private var ContainerTransferData:ButtonBaseData;
      
      private const PICK_TYPE_NONE:int = EnumHelper.GetEnum(0);
      
      private const PICK_TYPE_RESOURCE:int = EnumHelper.GetEnum();
      
      private const PICK_TYPE_FLORA:int = EnumHelper.GetEnum();
      
      private const PICK_TYPE_FAUNA:int = EnumHelper.GetEnum();
      
      private const PICK_TYPE_NPC:int = EnumHelper.GetEnum();
      
      private const PICK_TYPE_OBJECT:int = EnumHelper.GetEnum();
      
      private const PICK_TYPE_MAP_MARKER:int = EnumHelper.GetEnum();
      
      private const PICK_TYPE_CONTAINER:int = EnumHelper.GetEnum();
      
      private const PICK_TYPE_LOOSE_ITEM:int = EnumHelper.GetEnum();
      
      private const PICK_TYPE_SPACESHIP:int = EnumHelper.GetEnum();
      
      private const PICK_TYPE_DOOR:int = EnumHelper.GetEnum();
      
      private const EVENT_TYPE_NONE:int = EnumHelper.GetEnum(0);
      
      private const EVENT_TYPE_TRAIT_DISCOVERED:int = EnumHelper.GetEnum();
      
      private const EVENT_TYPE_SCAN_FULLY_COMPLETE:int = EnumHelper.GetEnum();
      
      private const SOCIAL_TYPE_NONE:int = EnumHelper.GetEnum(0);
      
      private const SOCIAL_TYPE_NPC:int = EnumHelper.GetEnum();
      
      private const SOCIAL_TYPE_XENOSOCIAL:int = EnumHelper.GetEnum();
      
      private const SOCIAL_TYPE_HACK:int = EnumHelper.GetEnum();
      
      private const VIEW_CAST_TYPE_STANDARD:int = EnumHelper.GetEnum(0);
      
      private const VIEW_CAST_TYPE_HANDSCANNER:int = EnumHelper.GetEnum();
      
      private const NAME_MAX_LENGTH:* = 31;
      
      private var CurrentPickRefType:uint;
      
      private var CurrentViewCastType:uint;
      
      private var CurrentFormID:uint = 0;
      
      private var CurrentPickRefHandle:uint = 0;
      
      private var CurrentPOIName:String = "";
      
      private var PickRefIsScannable:Boolean = false;
      
      private var PickRefIsScanned:Boolean = false;
      
      private var CanFastTravel:Boolean = false;
      
      private var UseItemCard:Boolean = false;
      
      private var RolloverShowing:Boolean = false;
      
      private var CurrentUsePickFrameDelay:Boolean = false;
      
      private var FrameDelayPickRefData:FromClientDataEvent = null;
      
      private var FrameDelayCounter:uint = 0;
      
      private const PICK_FRAME_DELAY_LEN:uint = 5;
      
      private var SocialList_OrigCenterY:Number = 0;
      
      private var ResourceArcDisplayTimer:Timer;
      
      private var StoredSurveyPercent:Number = 0;
      
      private var LocationTraitRefsScanned:uint = 0;
      
      private var LocationTraitRefsRequired:uint = 0;
      
      private const START_CONTAINER_VIEW:String = "MonocleMenu_StartContainerView";
      
      private const STOP_CONTAINER_VIEW:String = "MonocleMenu_StopContainerView";
      
      private const USE_LIST_CONTROLS:String = "MonocleMenu_UseListScrollControls";
      
      private var bPickHasBounty:Boolean = false;
      
      private var bPickBountyAccepted:Boolean = false;
      
      private var bPreviousBountyAccepted:Boolean;
      
      public function MonocleMenu()
      {
         var configParams:BSScrollingConfigParams;
         var legendaryModConfigParams:BSScrollingConfigParams;
         this.HarvestButtonData = new ButtonBaseData("$HARVEST",new UserEventData("Scan",this.onHarvestPressed));
         this.SocialScanButtonData = new ButtonBaseData("$SOCIAL",new UserEventData("Scan",this.onSocialScan),false);
         this.BioscanButtonData = new ButtonBaseData("$BIOSCAN",new UserEventData("Scan",this.onBioscanPressed));
         this.OpenDoorButtonData = new ButtonBaseData("$Open",new UserEventData("Scan",this.onOpenDoorPressed));
         this.ShowResourcesButtonData = new ButtonBaseData("$SHOW_RESOURCES",new UserEventData("Scan",this.onShowResourcesPressed));
         this.FastTravelButtonData = new ButtonBaseData("$FastTravel",new UserEventData("Scan",this.onFastTravel));
         this.SocialSpellButtonData = new ButtonBaseData("$ACTIVATE",new UserEventData("Scan",this.onSocialSpellCast));
         this.PlaceBeaconButtonData = new ButtonBaseData("$OUTPOST",new UserEventData("PlaceBeacon",this.onPlaceBeacon));
         this.PhotoModeButtonData = new ButtonBaseData("$PHOTOMODE",new UserEventData("PhotoMode",this.onPhotoMode));
         this.SurfaceMapButtonData = new ButtonBaseData("$SURFACE MAP",new UserEventData("SurfaceMap",this.onSurfaceMap));
         this.ZoomButtonData = new ButtonBaseData("$ADJUST_ZOOM",[new UserEventData("ScrollListUp",this.onZoomIn),new UserEventData("ScrollListDown",this.onZoomOut),new UserEventData("ScannerZoomIn",this.onZoomIn),new UserEventData("ScannerZoomOut",this.onZoomOut)]);
         this.HiddenButtonData = new ButtonBaseData("",new UserEventData("",null),false,false);
         this.ContainerTakeData = new ButtonBaseData("$TAKE",new UserEventData("QCAButton",null));
         this.ContainerTransferData = new ButtonBaseData("$QuickContainerTransfer",new UserEventData("QCXButton",null));
         this.CurrentPickRefType = this.PICK_TYPE_NONE;
         this.CurrentViewCastType = this.VIEW_CAST_TYPE_STANDARD;
         this.ResourceArcDisplayTimer = new Timer(2000,1);
         this.bPreviousBountyAccepted = this.bPickBountyAccepted;
         super();
         addFrameScript(0,this.frame1,8,this.frame9,15,this.frame16,16,this.frame17,27,this.frame28);
         addEventListener("onOpenAnimComplete",this.onOpenAnimCompleteCallbk);
         addEventListener("onCloseAnimComplete",this.onCloseAnimCompleteCallbk);
         this.ResourceArcDisplayTimer.addEventListener(TimerEvent.TIMER_COMPLETE,this.onResourceDisplayTimerDone);
         this.ResourceArc_mc.addEventListener("ResourceArcClosed",this.onResourceCloseAnimComplete);
         Extensions.enabled = true;
         TextFieldEx.setTextAutoSize(this.RightInfoDisplay_mc.Resource_mc.element_mc.symbol_tf,TextFieldEx.TEXTAUTOSZ_SHRINK);
         this.PlanetInfo_mc.Trait1_mc.mouseEnabled = false;
         this.PlanetInfo_mc.Trait2_mc.mouseEnabled = false;
         this.PlanetInfo_mc.Trait3_mc.mouseEnabled = false;
         this.ButtonBar_mc.Initialize(ButtonBar.JUSTIFY_CENTER,15);
         this.ButtonBar_mc.SetBackgroundPadding(50,7);
         this.ButtonBar_mc.AddButtonWithData(this.AButton_mc,this.BioscanButtonData);
         this.ButtonBar_mc.AddButtonWithData(this.XButton_mc,this.PlaceBeaconButtonData);
         this.ButtonBar_mc.AddButtonWithData(this.SurfaceMapButton_mc,this.SurfaceMapButtonData);
         this.ButtonBar_mc.AddButtonWithData(this.PhotoModeButton_mc,this.PhotoModeButtonData);
         this.ButtonBar_mc.AddButtonWithData(this.ZoomButton_mc,this.ZoomButtonData);
         this.ButtonBar_mc.AddButtonWithData(this.BackButton_mc,new ButtonBaseData("$BACK",new UserEventData("Monocle",this.onCancelPressed)));
         this.ButtonBar_mc.RefreshButtons();
         configParams = new BSScrollingConfigParams();
         configParams.VerticalSpacing = 10;
         configParams.TextOption = TextFieldEx.TEXTAUTOSZ_SHRINK;
         configParams.EntryClassName = "SocialSkillListEntry";
         this.socialSpellList.Configure(configParams);
         this.socialSpellList.addEventListener(ScrollingEvent.ITEM_PRESS,this.onSocialSpellCast);
         this.SocialList_OrigCenterY = this.socialSpellList.y + this.socialSpellList.containerHeight / 2 + 15;
         this.socialSpellList.SetFilterComparitor(function(param1:Object):Boolean
         {
            return param1.bVisible === true;
         },false);
         legendaryModConfigParams = new BSScrollingConfigParams();
         legendaryModConfigParams.VerticalSpacing = 10;
         legendaryModConfigParams.TextOption = TextFieldEx.TEXTAUTOSZ_SHRINK;
         legendaryModConfigParams.EntryClassName = "LegendaryModListEntry";
         this.legendaryModList.Configure(legendaryModConfigParams);
         BSUIDataManager.Subscribe("MonocleMenuData",this.onMonocleDataUpdate);
         BSUIDataManager.Subscribe("MonocleMenuFreqData",this.onMonocleFreqDataUpdate);
         BSUIDataManager.Subscribe("MonoclePickRefData",this.onPickDataUpdate);
         BSUIDataManager.Subscribe("MonocleKnownResourcesData",this.onResourcesUpdate);
         BSUIDataManager.Subscribe("MonocleEventsData",this.onNewEvent);
         BSUIDataManager.Subscribe("FireForgetEventData",this.onFireForgetEvent);
         BSUIDataManager.Subscribe("HUDRolloverActivationData",this.onHUDActivationDataUpdate);
         try { this.hzsInit(); } catch(hzsErr:Error) { }
      }
      
      private function get AButton_mc() : IButton
      {
         return this.ButtonBar_mc.AButton_mc;
      }
      
      private function get XButton_mc() : IButton
      {
         return this.ButtonBar_mc.XButton_mc;
      }
      
      private function get PhotoModeButton_mc() : IButton
      {
         return this.ButtonBar_mc.PhotoModeButton_mc;
      }
      
      private function get SurfaceMapButton_mc() : IButton
      {
         return this.ButtonBar_mc.SurfaceMapButton_mc;
      }
      
      private function get ZoomButton_mc() : IButton
      {
         return this.ButtonBar_mc.ZoomButton_mc;
      }
      
      private function get BackButton_mc() : IButton
      {
         return this.ButtonBar_mc.BackButton_mc;
      }
      
      private function get socialSpellList() : BSScrollingContainer
      {
         return this.RightInfoDisplay_mc.Bioscan_mc.SocialList_mc;
      }
      
      private function get legendaryModList() : BSScrollingContainer
      {
         return this.RightInfoDisplay_mc.LegendaryModList_mc;
      }
      
      override protected function onSetSafeRect() : void
      {
         var _loc1_:Rectangle = Extensions.visibleRect;
         var _loc2_:Point = this.Gradient_mc.parent.globalToLocal(new Point(_loc1_.x,_loc1_.y));
         this.Gradient_mc.width = _loc1_.width;
         this.Gradient_mc.height = _loc1_.height;
         this.Gradient_mc.x = _loc2_.x;
         this.Gradient_mc.y = _loc2_.y;
      }
      
      public function ProcessUserEvent(param1:String, param2:Boolean) : Boolean
      {
         var _loc3_:Boolean = false;
         if(!this.isMenuClosing)
         {
            if(param1 != "QCAButton" && param1 != "QCXButton")
            {
               _loc3_ = this.ButtonBar_mc.ProcessUserEvent(param1,param2);
            }
            if(!_loc3_ && !param2)
            {
               switch(param1)
               {
                  case "Monocle":
                  case "Flashlight":
                  case "Cancel":
                  case "Pause":
                  case "DataMenu":
                     this.onCancelPressed();
                     _loc3_ = true;
                     break;
                  case "ScannerZoomIn":
                     if(stage.focus == this.socialSpellList)
                     {
                        this.socialSpellList.MoveSelection(-1);
                        _loc3_ = true;
                     }
                     break;
                  case "ScannerZoomOut":
                     if(stage.focus == this.socialSpellList)
                     {
                        this.socialSpellList.MoveSelection(1);
                        _loc3_ = true;
                     }
               }
            }
         }
         return _loc3_;
      }
      
      private function onHarvestPressed() : void
      {
         BSUIDataManager.dispatchEvent(new Event("MonocleMenu_Harvest"));
      }
      
      private function onBioscanPressed() : void
      {
         BSUIDataManager.dispatchEvent(new Event("MonocleMenu_Bioscan"));
      }
      
      private function onOpenDoorPressed() : void
      {
         BSUIDataManager.dispatchEvent(new Event("MonocleMenu_OpenDoor"));
      }
      
      private function onShowResourcesPressed() : void
      {
         if(!this.ResourceArc_mc.visible)
         {
            this.ShowResourceArcAnim();
         }
      }
      
      private function onSocialScan() : void
      {
         this.StartSocialScanMode();
      }
      
      private function get doingSocialScan() : Boolean
      {
         return this.bDoingSocialScan;
      }
      
      private function set doingSocialScan(param1:Boolean) : void
      {
         this.bDoingSocialScan = param1;
         this.UpdateButtonData();
      }
      
      private function StartSocialScanMode() : void
      {
         this.socialSpellList.y = this.SocialList_OrigCenterY - this.socialSpellList.itemsShown * this.socialSpellList.GetClipByIndex(0).height / 2;
         this.socialSpellList.visible = true;
         this.RightInfoDisplay_mc.gotoAndStop("Bioscan");
         this.doingSocialScan = true;
         this.socialSpellList.selectedIndex = 0;
         stage.focus = this.socialSpellList;
         (this.socialSpellList.parent as MovieClip).gotoAndPlay("SocialList");
         GlobalFunc.PlayMenuSound("UIMenuMonocleScannerNPCScanProcess");
         BSUIDataManager.dispatchCustomEvent(this.USE_LIST_CONTROLS,{"isShowing":true});
      }
      
      private function EndSocialScanMode() : void
      {
         if(this.bPickHasBounty)
         {
            this.RightInfoDisplay_mc.gotoAndStop("TrackingTarget");
         }
         this.doingSocialScan = false;
         stage.focus = null;
         this.socialSpellList.visible = false;
         (this.socialSpellList.parent as MovieClip).gotoAndPlay("Show");
         BSUIDataManager.dispatchCustomEvent(this.USE_LIST_CONTROLS,{"isShowing":false});
      }
      
      private function onSocialSpellCast() : void
      {
         if(this.socialSpellList.selectedEntry != null)
         {
            BSUIDataManager.dispatchCustomEvent("MonocleMenu_SocialSpell",{
               "selectedIndex":this.socialSpellList.selectedEntry.uSpellIndex,
               "isAvailable":this.socialSpellList.selectedEntry.bCastable
            });
         }
      }
      
      private function onCancelPressed() : void
      {
         if(this.doingSocialScan)
         {
            this.EndSocialScanMode();
         }
         else
         {
            this.doCloseMenu();
         }
      }
      
      private function doCloseMenu() : void
      {
         this.isMenuClosing = true;
         GlobalFunc.PlayMenuSound("UIMenuMonocleClose");
         if(this.CurrentPickRefType == this.PICK_TYPE_CONTAINER || this.CurrentPickRefType == this.PICK_TYPE_LOOSE_ITEM && this.UseItemCard)
         {
            BSUIDataManager.dispatchEvent(new Event(this.STOP_CONTAINER_VIEW));
         }
         gotoAndPlay("Close");
      }
      
      public function OnForceClose() : void
      {
         this.doCloseMenu();
      }
      
      private function onPlaceBeacon() : void
      {
         BSUIDataManager.dispatchEvent(new Event("MonocleMenu_Outpost"));
      }
      
      private function onSurfaceMap() : void
      {
         BSUIDataManager.dispatchEvent(new Event("MonocleMenu_SurfaceMap"));
         this.onCancelPressed();
      }
      
      private function onPhotoMode() : void
      {
         BSUIDataManager.dispatchEvent(new Event("MonocleMenu_PhotoMode"));
         this.onCancelPressed();
      }
      
      private function onZoomIn() : void
      {
         BSUIDataManager.dispatchEvent(new Event("MonocleMenu_ZoomIn"));
      }
      
      private function onZoomOut() : void
      {
         BSUIDataManager.dispatchEvent(new Event("MonocleMenu_ZoomOut"));
      }
      
      private function onOpenAnimCompleteCallbk() : void
      {
         this.isMenuOpening = false;
         if(this.CurrentPickRefType == this.PICK_TYPE_CONTAINER && this.CurrentViewCastType == this.VIEW_CAST_TYPE_STANDARD || this.CurrentPickRefType == this.PICK_TYPE_LOOSE_ITEM && this.UseItemCard)
         {
            BSUIDataManager.dispatchEvent(new Event(this.START_CONTAINER_VIEW));
         }
      }
      
      private function onCloseAnimCompleteCallbk() : void
      {
         GlobalFunc.CloseMenu("MonocleMenu");
      }
      
      private function processFrameDelayedPick() : void
      {
         ++this.FrameDelayCounter;
         if(this.FrameDelayCounter >= this.PICK_FRAME_DELAY_LEN)
         {
            this.onPickDataUpdate(this.FrameDelayPickRefData);
            this.FrameDelayPickRefData = null;
            this.FrameDelayCounter = 0;
            removeEventListener(Event.ENTER_FRAME,this.processFrameDelayedPick);
         }
      }
      
      private function onPickDataUpdate(param1:FromClientDataEvent) : void
      {
         var _loc6_:MovieClip = null;
         var _loc7_:int = 0;
         var _loc8_:Boolean = false;
         var _loc9_:Boolean = false;
         var _loc10_:Number = NaN;
         var _loc11_:Number = NaN;
         var _loc12_:Number = NaN;
         var _loc13_:* = undefined;
         var _loc14_:uint = 0;
         var _loc15_:DynamicPoiIcon = null;
         var _loc16_:uint = 0;
         if(this.CurrentUsePickFrameDelay && param1.data.uFormID != this.CurrentFormID && this.FrameDelayCounter < this.PICK_FRAME_DELAY_LEN)
         {
            if(this.FrameDelayPickRefData == null)
            {
               addEventListener(Event.ENTER_FRAME,this.processFrameDelayedPick);
            }
            this.FrameDelayPickRefData = param1;
            return;
         }
         if(this.FrameDelayPickRefData != null)
         {
            this.FrameDelayPickRefData = null;
            this.FrameDelayCounter = 0;
            removeEventListener(Event.ENTER_FRAME,this.processFrameDelayedPick);
         }
         var _loc2_:Boolean = param1.data.uFormID != this.CurrentFormID || param1.data.uPickRefType != this.CurrentPickRefType;
         var _loc3_:String = "";
         var _loc4_:String = this.BuildDescriptionString(param1.data);
         var _loc5_:uint = this.CurrentViewCastType;
         this.CurrentUsePickFrameDelay = param1.data.bShouldApplyPickFrameDelay;
         this.CurrentPickRefType = param1.data.uPickRefType;
         this.CurrentViewCastType = param1.data.uScanType;
         this.PickRefIsScannable = param1.data.bIsScannable;
         this.PickRefIsScanned = param1.data.bIsDiscovered;
         this.UseItemCard = param1.data.bUseItemCard;
         this.bPickHasBounty = param1.data.bHasBounty;
         this.bPickBountyAccepted = param1.data.bBountyAccepted;
         this.HarvestButtonData.sButtonText = param1.data.sHarvestableString;
         this.HarvestButtonData.bEnabled = param1.data.bIsHarvestable;
         this.BioscanButtonData.bEnabled = this.PickRefIsScannable && !this.PickRefIsScanned || Boolean(param1.data.bHasBounty) && !this.bPickBountyAccepted;
         this.OpenDoorButtonData.sButtonText = param1.data.sDoorText;
         if(param1.data.hasOwnProperty("aLegendaryMods") && param1.data.aLegendaryMods.length > 0)
         {
            this.legendaryModList.visible = true;
            this.legendaryModList.InitializeEntries(param1.data.aLegendaryMods);
         }
         else
         {
            this.legendaryModList.visible = false;
         }
         this.SocialScanButtonData.bEnabled = param1.data.bCanCastSocialSpells === true && (!param1.data.bHasBounty || this.bPickBountyAccepted);
         switch(param1.data.uSocialType)
         {
            case this.SOCIAL_TYPE_NPC:
               this.SocialScanButtonData.sButtonText = "$SOCIAL";
               break;
            case this.SOCIAL_TYPE_XENOSOCIAL:
               this.SocialScanButtonData.sButtonText = "$SOCIAL_XENO";
               break;
            case this.SOCIAL_TYPE_HACK:
               this.SocialScanButtonData.sButtonText = "$SOCIAL_ROBOT";
               break;
            default:
               this.SocialScanButtonData.sButtonText = "";
         }
         if(_loc2_ && param1.data.sSoundToPlay.length > 0)
         {
            GlobalFunc.PlayMenuSound(param1.data.sSoundToPlay);
         }
         _loc6_ = this.GetRightInfoInternalClip(param1.data.uPickRefType);
         if(_loc6_ != null)
         {
            switch(param1.data.uPickRefType)
            {
               case this.PICK_TYPE_RESOURCE:
                  _loc7_ = 20;
                  GlobalFunc.SetText(_loc6_.element_mc.symbol_tf,param1.data.sSymbol);
                  GlobalFunc.SetText(_loc6_.element_mc.name_tf,param1.data.sName,false,false,_loc7_);
                  GlobalFunc.SetText(_loc6_.description_mc.description_tf,_loc4_);
                  GlobalFunc.SetText(_loc6_.classification_mc.classification_tf,param1.data.sBioscanType);
                  _loc6_.Rarity_mc.gotoAndStop(param1.data.uScarcity + 1);
                  _loc6_.Tagged_mc.visible = param1.data.bIsTrackedForCrafting;
                  if(_loc2_)
                  {
                     _loc13_ = new ColorTransform();
                     _loc13_.color = param1.data.uColor;
                     _loc6_.color_mc.transform.colorTransform = _loc13_;
                  }
                  break;
               case this.PICK_TYPE_NPC:
                  if(param1.data.bHasBounty)
                  {
                     GlobalFunc.SetText(this.RightInfoDisplay_mc.TrackingDisplay_mc.TextHolder_mc.Temperment_tf,param1.data.sTemperment);
                     GlobalFunc.SetText(_loc6_.DisplayName_mc.Name_mc.Text_tf,param1.data.sName,false,true,this.NAME_MAX_LENGTH);
                     if(!param1.data.bBountyAccepted)
                     {
                        if(_loc2_ || this.bPreviousBountyAccepted != param1.data.bBountyAccepted)
                        {
                           this.bPreviousBountyAccepted = param1.data.bBountyAccepted;
                           this.RightInfoDisplay_mc.TrackingDisplay_mc.gotoAndPlay("ShowUnscanned");
                           GlobalFunc.SetText(this.RightInfoDisplay_mc.TrackingDisplay_mc.TextHolder_mc.Bounty_tf,"");
                           GlobalFunc.SetText(this.RightInfoDisplay_mc.TrackingDisplay_mc.TextHolder_mc.Crimes_tf,"");
                        }
                     }
                     else if(this.bPreviousBountyAccepted || this.bPreviousBountyAccepted != param1.data.bBountyAccepted)
                     {
                        this.bPreviousBountyAccepted = param1.data.bBountyAccepted;
                        this.RightInfoDisplay_mc.TrackingDisplay_mc.gotoAndPlay("Show");
                        GlobalFunc.SetText(this.RightInfoDisplay_mc.TrackingDisplay_mc.TextHolder_mc.Bounty_tf,param1.data.uBountyAmount);
                        GlobalFunc.SetText(this.RightInfoDisplay_mc.TrackingDisplay_mc.TextHolder_mc.Crimes_tf,param1.data.sCrimes);
                     }
                     break;
                  }
               case this.PICK_TYPE_FAUNA:
               case this.PICK_TYPE_FLORA:
               case this.PICK_TYPE_OBJECT:
               case this.PICK_TYPE_LOOSE_ITEM:
               case this.PICK_TYPE_CONTAINER:
               case this.PICK_TYPE_SPACESHIP:
               case this.PICK_TYPE_DOOR:
                  if(param1.data.uPickRefType == this.PICK_TYPE_FAUNA)
                  {
                     if(param1.data.bIsAlive === false)
                     {
                        _loc6_.DisplayName_mc.gotoAndStop("Dead");
                     }
                     else if(param1.data.bIsDiseased === true)
                     {
                        _loc6_.DisplayName_mc.gotoAndStop("Diseased");
                     }
                     else
                     {
                        _loc6_.DisplayName_mc.gotoAndStop("Alive");
                     }
                  }
                  else
                  {
                     _loc6_.DisplayName_mc.gotoAndStop(InventoryItemUtils.GetFrameLabelFromRarity(param1.data.uRarity));
                  }
                  GlobalFunc.SetText(_loc6_.DisplayName_mc.Name_mc.Text_tf,param1.data.sName,false,true,this.NAME_MAX_LENGTH);
                  _loc8_ = false;
                  _loc9_ = false;
                  if(param1.data.sBioscanType.length > 0)
                  {
                     GlobalFunc.SetText(_loc6_.TextHolder_mc.ScanObjectType_tf,param1.data.uScanTypeProgressPct + "% $$scanned\n$" + param1.data.sBioscanType);
                     _loc9_ = param1.data.uScanTypeProgressPct == 100;
                     _loc8_ = true;
                  }
                  else if(param1.data.uPickRefType == this.PICK_TYPE_OBJECT && this.LocationTraitRefsRequired > 0)
                  {
                     if(this.LocationTraitRefsScanned != this.LocationTraitRefsRequired)
                     {
                        GlobalFunc.SetText(_loc6_.TextHolder_mc.ScanObjectType_tf,this.LocationTraitRefsScanned + "/" + this.LocationTraitRefsRequired + " $$scanned");
                     }
                     else
                     {
                        GlobalFunc.SetText(_loc6_.TextHolder_mc.ScanObjectType_tf,"");
                        _loc9_ = true;
                     }
                     _loc8_ = true;
                  }
                  else if(Boolean(!this.bPickHasBounty) && Boolean(_loc6_.TextHolder_mc) && Boolean(_loc6_.TextHolder_mc.ScanObjectType_tf))
                  {
                     GlobalFunc.SetText(_loc6_.TextHolder_mc.ScanObjectType_tf,"");
                  }
                  if(Boolean(!this.bPickHasBounty) && Boolean(_loc6_.TextHolder_mc) && Boolean(_loc6_.TextHolder_mc.InfoTextHolder_mc))
                  {
                     this.CreateInfoTextClips(_loc6_.TextHolder_mc.InfoTextHolder_mc,param1.data.PickRefDetailsA);
                  }
                  _loc8_ ||= param1.data.PickRefDetailsA.length > 0;
                  this.RightInfoDisplay_mc.Bioscan_mc.Complete_mc.visible = _loc9_ && !this.doingSocialScan;
                  if(!_loc8_ && _loc6_.BG_mc.currentFrameLabel != "Hide")
                  {
                     _loc6_.BG_mc.gotoAndStop("Hide");
                  }
                  else if(_loc8_ && _loc6_.BG_mc.currentFrameLabel == "Hide")
                  {
                     if(Boolean(param1.data.bHasBounty) && !param1.data.bBountyAccepted)
                     {
                        _loc6_.BG_mc.gotoAndPlay("ShowUnscanned");
                     }
                     else
                     {
                        _loc6_.BG_mc.gotoAndPlay("Show");
                     }
                  }
                  _loc10_ = 12;
                  _loc11_ = 5;
                  _loc12_ = _loc6_.DisplayName_mc.Name_mc.x + _loc6_.DisplayName_mc.Name_mc.Text_tf.textWidth + _loc10_;
                  _loc6_.DisplayName_mc.Contraband_mc.visible = param1.data.bIsContraband;
                  _loc6_.DisplayName_mc.Stealing_mc.visible = !param1.data.bIsContraband && param1.data.bIsStealing;
                  _loc6_.DisplayName_mc.Tagged_mc.visible = param1.data.bIsTrackedForCrafting;
                  if(_loc6_.DisplayName_mc.Contraband_mc.visible)
                  {
                     _loc6_.DisplayName_mc.Contraband_mc.x = _loc12_;
                     _loc12_ += _loc6_.DisplayName_mc.Contraband_mc.width + _loc11_;
                  }
                  if(_loc6_.DisplayName_mc.Stealing_mc.visible)
                  {
                     _loc6_.DisplayName_mc.Stealing_mc.x = _loc12_;
                     _loc12_ += _loc6_.DisplayName_mc.Stealing_mc.width + _loc11_;
                  }
                  if(_loc6_.DisplayName_mc.Tagged_mc.visible)
                  {
                     _loc6_.DisplayName_mc.Tagged_mc.x = _loc12_;
                     _loc12_ += _loc6_.DisplayName_mc.Tagged_mc.width + _loc11_;
                  }
                  break;
               case this.PICK_TYPE_MAP_MARKER:
                  _loc14_ = 35;
                  GlobalFunc.SetText(_loc6_.description_mc.description_tf,_loc4_,false,false,_loc14_);
                  _loc15_ = (_loc6_.Icon_mc as ScanMapMarker).internalIcon;
                  _loc16_ = MapMarkerUtils.LMS_ONLY_TYPE_KNOWN;
                  if(Boolean(param1.data.bIsDiscovered) || !param1.data.bIsScannable)
                  {
                     _loc16_ = MapMarkerUtils.LMS_FULL_REVEAL;
                  }
                  if(_loc15_.locationType != param1.data.uMapMarkerType || _loc15_.locationState != _loc16_)
                  {
                     _loc15_.ClearLocation();
                     _loc15_.SetLocation(param1.data.uMapMarkerType,param1.data.uMapMarkerCategory,_loc16_);
                     _loc15_.SetFrame(param1.data.bIsDiscovered ? "Discovered" : "Undiscovered");
                  }
                  this.CanFastTravel = param1.data.bCanFastTravel === true;
            }
         }
         if(_loc2_)
         {
            if(this.doingSocialScan)
            {
               this.EndSocialScanMode();
            }
            this.SetRightInfoDisplayState(param1.data.uPickRefType,param1.data);
            if(!this.isMenuOpening && !this.isMenuClosing)
            {
               if(this.CurrentPickRefType == this.PICK_TYPE_CONTAINER && this.CurrentViewCastType == this.VIEW_CAST_TYPE_STANDARD || this.CurrentPickRefType == this.PICK_TYPE_LOOSE_ITEM && this.UseItemCard)
               {
                  BSUIDataManager.dispatchEvent(new Event(this.START_CONTAINER_VIEW));
               }
               else
               {
                  BSUIDataManager.dispatchEvent(new Event(this.STOP_CONTAINER_VIEW));
               }
            }
         }
         else if(this.CurrentViewCastType != _loc5_ && (this.CurrentPickRefType == this.PICK_TYPE_CONTAINER || this.CurrentPickRefType == this.PICK_TYPE_LOOSE_ITEM && this.UseItemCard))
         {
            if(!this.isMenuOpening && !this.isMenuClosing)
            {
               if(this.CurrentViewCastType == this.VIEW_CAST_TYPE_STANDARD || this.CurrentPickRefType == this.PICK_TYPE_LOOSE_ITEM && this.UseItemCard)
               {
                  BSUIDataManager.dispatchEvent(new Event(this.START_CONTAINER_VIEW));
               }
               else
               {
                  BSUIDataManager.dispatchEvent(new Event(this.STOP_CONTAINER_VIEW));
               }
            }
         }
         this.CurrentFormID = param1.data.uFormID;
         this.CurrentPickRefHandle = param1.data.uHandle;
         this.UpdateButtonData();
         this.hzsOnPickApplied(param1.data);
      }
      
      private function BuildDescriptionString(param1:Object) : String
      {
         var _loc4_:* = undefined;
         var _loc2_:String = "";
         var _loc3_:TextField = new TextField();
         for each(_loc4_ in param1.PickRefDetailsA)
         {
            if(_loc2_ != "")
            {
               _loc2_ += "\n";
            }
            _loc3_.text = _loc4_;
            _loc2_ += _loc3_.text;
         }
         return _loc2_;
      }
      
      private function CreateInfoTextClips(param1:DisplayObjectContainer, param2:Array) : void
      {
         var _loc7_:DisplayObject = null;
         var _loc8_:TextField = null;
         while(param1.numChildren < param2.length)
         {
            param1.addChild(new BioscanInfoTextEntry());
         }
         while(param1.numChildren > param2.length)
         {
            param1.removeChildAt(0);
         }
         var _loc3_:Number = 0;
         var _loc4_:Number = 5;
         var _loc5_:Number = 6;
         var _loc6_:uint = 0;
         while(_loc6_ < param2.length)
         {
            _loc7_ = param1.getChildAt(_loc6_);
            _loc8_ = _loc7_["Text_tf"];
            GlobalFunc.SetText(_loc8_,param2[_loc6_]);
            _loc8_.height = _loc8_.textHeight + _loc4_;
            _loc7_.y = _loc3_;
            _loc3_ += _loc7_.height + _loc5_;
            _loc6_++;
         }
      }
      
      private function UpdateButtonData() : void
      {
         if(this.doingSocialScan)
         {
            this.ButtonBar_mc.AButton_mc.SetButtonData(this.SocialSpellButtonData);
            this.ButtonBar_mc.XButton_mc.SetButtonData(this.HiddenButtonData);
            this.ButtonBar_mc.SurfaceMapButton_mc.SetButtonData(this.HiddenButtonData);
            this.ButtonBar_mc.PhotoModeButton_mc.SetButtonData(this.HiddenButtonData);
            this.ButtonBar_mc.ZoomButton_mc.SetButtonData(this.HiddenButtonData);
         }
         else
         {
            switch(this.CurrentPickRefType)
            {
               case this.PICK_TYPE_RESOURCE:
               case this.PICK_TYPE_FLORA:
                  if(this.HarvestButtonData.bEnabled)
                  {
                     this.ButtonBar_mc.AButton_mc.SetButtonData(this.HarvestButtonData);
                  }
                  else if(this.CurrentPickRefType == this.PICK_TYPE_RESOURCE)
                  {
                     if(this.ResourceArc_mc.visible === false && this.PickRefIsScanned)
                     {
                        this.ButtonBar_mc.AButton_mc.SetButtonData(this.ShowResourcesButtonData);
                     }
                     else
                     {
                        this.ButtonBar_mc.AButton_mc.SetButtonData(this.BioscanButtonData);
                     }
                  }
                  else
                  {
                     this.ButtonBar_mc.AButton_mc.SetButtonData(this.BioscanButtonData);
                  }
                  this.ButtonBar_mc.XButton_mc.SetButtonData(this.PlaceBeaconButtonData);
                  break;
               case this.PICK_TYPE_FAUNA:
                  if(this.SocialScanButtonData.sButtonText.length > 0 && !this.BioscanButtonData.bEnabled)
                  {
                     this.ButtonBar_mc.AButton_mc.SetButtonData(this.SocialScanButtonData);
                  }
                  else
                  {
                     this.ButtonBar_mc.AButton_mc.SetButtonData(this.BioscanButtonData);
                  }
                  this.ButtonBar_mc.XButton_mc.SetButtonData(this.PlaceBeaconButtonData);
                  break;
               case this.PICK_TYPE_OBJECT:
                  this.ButtonBar_mc.AButton_mc.SetButtonData(this.BioscanButtonData);
                  this.ButtonBar_mc.XButton_mc.SetButtonData(this.PlaceBeaconButtonData);
                  break;
               case this.PICK_TYPE_MAP_MARKER:
                  if(this.CanFastTravel)
                  {
                     this.ButtonBar_mc.AButton_mc.SetButtonData(this.FastTravelButtonData);
                  }
                  else
                  {
                     this.ButtonBar_mc.AButton_mc.SetButtonData(this.BioscanButtonData);
                  }
                  this.ButtonBar_mc.XButton_mc.SetButtonData(this.PlaceBeaconButtonData);
                  break;
               case this.PICK_TYPE_LOOSE_ITEM:
                  if(this.UseItemCard && this.RolloverShowing)
                  {
                     this.ButtonBar_mc.AButton_mc.SetButtonData(this.ContainerTakeData);
                  }
                  else
                  {
                     this.ButtonBar_mc.AButton_mc.SetButtonData(this.HarvestButtonData);
                  }
                  this.ButtonBar_mc.XButton_mc.SetButtonData(this.PlaceBeaconButtonData);
                  break;
               case this.PICK_TYPE_CONTAINER:
                  if(this.CurrentViewCastType == this.VIEW_CAST_TYPE_STANDARD && this.RolloverShowing)
                  {
                     this.ButtonBar_mc.AButton_mc.SetButtonData(this.ContainerTakeData);
                     this.ButtonBar_mc.XButton_mc.SetButtonData(this.ContainerTransferData);
                  }
                  else
                  {
                     this.ButtonBar_mc.AButton_mc.SetButtonData(this.BioscanButtonData);
                     this.ButtonBar_mc.XButton_mc.SetButtonData(this.PlaceBeaconButtonData);
                  }
                  break;
               case this.PICK_TYPE_NPC:
                  if(this.bPickHasBounty && !this.bPickBountyAccepted)
                  {
                     this.BioscanButtonData.bEnabled = true;
                     this.ButtonBar_mc.AButton_mc.SetButtonData(this.BioscanButtonData);
                  }
                  else
                  {
                     this.ButtonBar_mc.AButton_mc.SetButtonData(this.SocialScanButtonData);
                  }
                  this.ButtonBar_mc.XButton_mc.SetButtonData(this.PlaceBeaconButtonData);
                  break;
               case this.PICK_TYPE_DOOR:
                  this.ButtonBar_mc.AButton_mc.SetButtonData(this.OpenDoorButtonData);
                  break;
               default:
                  this.ButtonBar_mc.AButton_mc.SetButtonData(this.BioscanButtonData);
                  this.ButtonBar_mc.XButton_mc.SetButtonData(this.PlaceBeaconButtonData);
            }
            this.ButtonBar_mc.SurfaceMapButton_mc.SetButtonData(this.SurfaceMapButtonData);
            this.ButtonBar_mc.PhotoModeButton_mc.SetButtonData(this.PhotoModeButtonData);
            this.ButtonBar_mc.ZoomButton_mc.SetButtonData(this.ZoomButtonData);
         }
         this.ButtonBar_mc.RefreshButtons();
      }
      
      private function SetRightInfoDisplayState(param1:uint, param2:Object) : void
      {
         switch(param1)
         {
            case this.PICK_TYPE_NONE:
               this.RightInfoDisplay_mc.gotoAndStop("None");
               break;
            case this.PICK_TYPE_LOOSE_ITEM:
               if(this.UseItemCard)
               {
                  this.RightInfoDisplay_mc.gotoAndStop("None");
               }
               else
               {
                  this.RightInfoDisplay_mc.gotoAndStop("Bioscan");
                  this.RightInfoDisplay_mc.Bioscan_mc.gotoAndPlay("Show");
               }
               break;
            case this.PICK_TYPE_RESOURCE:
               this.RightInfoDisplay_mc.gotoAndStop("Resource");
               this.RightInfoDisplay_mc.Resource_mc.gotoAndPlay("Show");
               break;
            case this.PICK_TYPE_NPC:
               if(this.bPickHasBounty)
               {
                  this.RightInfoDisplay_mc.gotoAndStop("TrackingTarget");
                  if(this.RightInfoDisplay_mc.TrackingDisplay_mc)
                  {
                     if(!this.bPickBountyAccepted)
                     {
                        this.RightInfoDisplay_mc.TrackingDisplay_mc.gotoAndPlay("ShowUnscanned");
                        GlobalFunc.SetText(this.RightInfoDisplay_mc.TrackingDisplay_mc.TextHolder_mc.Bounty_tf,"");
                        GlobalFunc.SetText(this.RightInfoDisplay_mc.TrackingDisplay_mc.TextHolder_mc.Crimes_tf,"");
                     }
                     else
                     {
                        this.RightInfoDisplay_mc.TrackingDisplay_mc.gotoAndPlay("Show");
                        GlobalFunc.SetText(this.RightInfoDisplay_mc.TrackingDisplay_mc.TextHolder_mc.Bounty_tf,param2.uBountyAmount);
                        GlobalFunc.SetText(this.RightInfoDisplay_mc.TrackingDisplay_mc.TextHolder_mc.Crimes_tf,param2.sCrimes);
                     }
                  }
                  break;
               }
               if(this.RightInfoDisplay_mc.TrackingDisplay_mc)
               {
                  this.RightInfoDisplay_mc.TrackingDisplay_mc.gotoAndPlay(0);
               }
            case this.PICK_TYPE_FAUNA:
            case this.PICK_TYPE_FLORA:
            case this.PICK_TYPE_OBJECT:
            case this.PICK_TYPE_CONTAINER:
            case this.PICK_TYPE_SPACESHIP:
            case this.PICK_TYPE_DOOR:
               this.RightInfoDisplay_mc.gotoAndStop("Bioscan");
               this.RightInfoDisplay_mc.Bioscan_mc.gotoAndPlay("Show");
               break;
            case this.PICK_TYPE_MAP_MARKER:
               this.RightInfoDisplay_mc.gotoAndStop("MapMarker");
               this.RightInfoDisplay_mc.MapMarkerInfo_mc.gotoAndPlay("Show");
         }
      }
      
      private function GetRightInfoInternalClip(param1:uint) : MovieClip
      {
         var _loc2_:MovieClip = null;
         switch(param1)
         {
            case this.PICK_TYPE_RESOURCE:
               _loc2_ = this.RightInfoDisplay_mc.Resource_mc;
               break;
            case this.PICK_TYPE_LOOSE_ITEM:
               if(!this.UseItemCard)
               {
                  _loc2_ = this.RightInfoDisplay_mc.Bioscan_mc;
               }
               break;
            case this.PICK_TYPE_NPC:
               if(this.bPickHasBounty)
               {
                  _loc2_ = this.RightInfoDisplay_mc.TrackingDisplay_mc;
                  break;
               }
            case this.PICK_TYPE_FAUNA:
            case this.PICK_TYPE_FLORA:
            case this.PICK_TYPE_OBJECT:
            case this.PICK_TYPE_CONTAINER:
            case this.PICK_TYPE_SPACESHIP:
            case this.PICK_TYPE_DOOR:
               _loc2_ = this.RightInfoDisplay_mc.Bioscan_mc;
               break;
            case this.PICK_TYPE_MAP_MARKER:
               _loc2_ = this.RightInfoDisplay_mc.MapMarkerInfo_mc;
         }
         return _loc2_;
      }
      
      private function onMonocleDataUpdate(param1:FromClientDataEvent) : void
      {
         var updatedScannedTrait:*;
         var numOutposts:*;
         var newFrame:String = null;
         var getCurrFrame:Function = null;
         var MAX_TRAITS:uint = 0;
         var traitIdx:uint = 0;
         var traitClip:* = undefined;
         var currInfoClip:MovieClip = null;
         var arEvent:FromClientDataEvent = param1;
         if(arEvent.data.bShowPlanetInfo === false)
         {
            this.PlanetInfo_mc.visible = false;
         }
         else
         {
            this.PlanetInfo_mc.visible = true;
            GlobalFunc.SetText(this.PlanetInfo_mc.SurveyMeter_mc.Percent_tf,(arEvent.data.fSurveyPercentage * 100).toFixed(0) + "%");
            this.PlanetInfo_mc.SurveyMeter_mc.Meter_mc.Fill_mc.width = GlobalFunc.MapLinearlyToRange(0,this.PlanetInfo_mc.SurveyMeter_mc.Meter_mc.BG_mc.width,0,100,arEvent.data.fSurveyPercentage * 100,true);
            if(arEvent.data.fSurveyPercentage == 1)
            {
               if(this.StoredSurveyPercent != 0 && this.StoredSurveyPercent != arEvent.data.fSurveyPercentage)
               {
                  this.PlanetInfo_mc.SurveyedBanner_mc.gotoAndPlay("animStart");
               }
               else
               {
                  this.PlanetInfo_mc.SurveyedBanner_mc.gotoAndStop("shown");
               }
               this.PlanetInfo_mc.SurveyedBanner_mc.visible = true;
            }
            else
            {
               this.PlanetInfo_mc.SurveyedBanner_mc.visible = false;
            }
            this.StoredSurveyPercent = arEvent.data.fSurveyPercentage;
            newFrame = "Info_Resources";
            if(arEvent.data.uFaunaMax > 0 && arEvent.data.uFloraMax > 0)
            {
               newFrame = "Info_Fauna_Flora_Resources";
            }
            else if(arEvent.data.uFaunaMax > 0)
            {
               newFrame = "Info_Fauna_Resources";
            }
            else if(arEvent.data.uFloraMax > 0)
            {
               newFrame = "Info_Flora_Resources";
            }
            if(newFrame != this.PlanetInfo_mc.currentFrameLabel)
            {
               this.PlanetInfo_mc.gotoAndStop(newFrame);
            }
            getCurrFrame = function(param1:uint, param2:uint):String
            {
               return param1 == param2 ? "Complete" : "Standard";
            };
            newFrame = getCurrFrame(arEvent.data.uFaunaCurrent,arEvent.data.uFaunaMax);
            if(newFrame != this.PlanetInfo_mc.Fauna_mc.currentFrameLabel)
            {
               this.PlanetInfo_mc.Fauna_mc.gotoAndStop(newFrame);
            }
            newFrame = getCurrFrame(arEvent.data.uFloraCurrent,arEvent.data.uFloraMax);
            if(newFrame != this.PlanetInfo_mc.Flora_mc.currentFrameLabel)
            {
               this.PlanetInfo_mc.Flora_mc.gotoAndStop(newFrame);
            }
            newFrame = getCurrFrame(arEvent.data.uResourcesCurrent,arEvent.data.uResourcesMax);
            if(newFrame != this.PlanetInfo_mc.Resources_mc.currentFrameLabel)
            {
               this.PlanetInfo_mc.Resources_mc.gotoAndStop(newFrame);
            }
            this.PlanetInfo_mc.Fauna_mc.BiomeComplete_mc.visible = arEvent.data.bBiomeFaunaComplete === true;
            this.PlanetInfo_mc.Flora_mc.BiomeComplete_mc.visible = arEvent.data.bBiomeFloraComplete === true;
            GlobalFunc.SetText(this.PlanetInfo_mc.Fauna_mc.Value_mc.Text_tf,arEvent.data.uFaunaCurrent + "/" + arEvent.data.uFaunaMax);
            GlobalFunc.SetText(this.PlanetInfo_mc.Flora_mc.Value_mc.Text_tf,arEvent.data.uFloraCurrent + "/" + arEvent.data.uFloraMax);
            GlobalFunc.SetText(this.PlanetInfo_mc.Resources_mc.Value_mc.Text_tf,arEvent.data.uResourcesCurrent + "/" + arEvent.data.uResourcesMax);
            MAX_TRAITS = 5;
            traitIdx = 0;
            while(traitIdx < MAX_TRAITS)
            {
               traitClip = this.PlanetInfo_mc["Trait" + (traitIdx + 1) + "_mc"];
               if(traitClip != null)
               {
                  if(traitIdx < arEvent.data.aPlanetTraits.length)
                  {
                     traitClip.LoadIcon("",arEvent.data.aPlanetTraits[traitIdx]);
                     traitClip.visible = true;
                  }
                  else
                  {
                     traitClip.visible = false;
                  }
               }
               traitIdx++;
            }
         }
         GlobalFunc.SetText(this.MaxScannerRange_mc.Text_tf,"$$RANGE " + arEvent.data.uMaxScanDistance + "M");
         updatedScannedTrait = arEvent.data.uLocationTraitRefsScanned != this.LocationTraitRefsScanned;
         this.LocationTraitRefsScanned = arEvent.data.uLocationTraitRefsScanned;
         this.LocationTraitRefsRequired = arEvent.data.uLocationTraitRefsRequired;
         if(Boolean(updatedScannedTrait) && this.CurrentPickRefType == this.PICK_TYPE_OBJECT)
         {
            currInfoClip = this.GetRightInfoInternalClip(this.CurrentPickRefType);
            if(currInfoClip != null)
            {
               if(this.LocationTraitRefsScanned != this.LocationTraitRefsRequired)
               {
                  GlobalFunc.SetText(currInfoClip.TextHolder_mc.ScanObjectType_tf,this.LocationTraitRefsScanned + "/" + this.LocationTraitRefsRequired + " $$scanned");
               }
               else
               {
                  GlobalFunc.SetText(currInfoClip.TextHolder_mc.ScanObjectType_tf,"");
                  this.RightInfoDisplay_mc.Bioscan_mc.Complete_mc.visible = !this.bDoingSocialScan;
               }
            }
         }
         numOutposts = arEvent.data.uMaxOutposts - arEvent.data.uNumOutposts;
         this.PlaceBeaconButtonData.bEnabled = arEvent.data.bOutpostAllowed;
         this.PlaceBeaconButtonData.sButtonText = arEvent.data.bDecorateMode ? "$DECORATE" : "$$OUTPOST (" + numOutposts + ")";
         this.SurfaceMapButtonData.bEnabled = arEvent.data.bSurfaceMapAllowed;
         this.PhotoModeButtonData.bEnabled = arEvent.data.bPhotoModeAllowed;
         this.ZoomButtonData.bEnabled = arEvent.data.bScannerZoomAllowed;
         this.ZoomButtonData.bVisible = arEvent.data.bScannerZoomAllowed;
         this.UpdateButtonData();
         this.socialSpellList.InitializeEntries(arEvent.data.aSocialSpells);
      }
      
      private function onResourcesUpdate(param1:FromClientDataEvent) : void
      {
         this.ResourceArc_mc.SetResourceArcInfo(param1.data);
         if(param1.data.bShowArcOnUpdate === true)
         {
            this.ShowResourceArcAnim();
         }
      }
      
      private function ShowResourceArcAnim() : void
      {
         this.ResourceArc_mc.visible = true;
         this.ResourceArc_mc.Open();
         this.ResourceArcDisplayTimer.reset();
         this.ResourceArcDisplayTimer.start();
      }
      
      private function onFireForgetEvent(param1:FromClientDataEvent) : void
      {
         if(GlobalFunc.HasFireForgetEvent(param1.data,"MonocleMenu_OutpostOpening"))
         {
            this.onCancelPressed();
         }
      }
      
      private function onHUDActivationDataUpdate(param1:FromClientDataEvent) : void
      {
         if(param1.data.aButtons.length > 0 && Boolean(param1.data.aButtons[0].bPressAndRelease))
         {
            this.ContainerTakeData.sButtonText = param1.data.aButtons[0].sTextPressAndRelease;
            this.ContainerTakeData.bEnabled = param1.data.aButtons[0].bEnabled;
         }
         else
         {
            this.ContainerTakeData.sButtonText = "$TAKE";
            this.ContainerTakeData.bEnabled = false;
         }
         if(param1.data.aButtons.length > 1 && Boolean(param1.data.aButtons[1].bPressAndRelease))
         {
            this.ContainerTransferData.sButtonText = param1.data.aButtons[1].sTextPressAndRelease;
            this.ContainerTransferData.bEnabled = param1.data.aButtons[1].bEnabled;
         }
         else
         {
            this.ContainerTransferData.sButtonText = "$QuickContainerTransfer";
            this.ContainerTransferData.bEnabled = false;
         }
         this.RolloverShowing = param1.data.bShowRolloverActivation;
         this.UpdateButtonData();
      }
      
      private function onNewEvent(param1:FromClientDataEvent) : void
      {
         switch(param1.data.uType)
         {
            case this.EVENT_TYPE_SCAN_FULLY_COMPLETE:
               this.RightInfoDisplay_mc.Bioscan_mc.Complete_mc.gotoAndPlay("fadeIn");
         }
      }
      
      private function onResourceDisplayTimerDone() : void
      {
         this.ResourceArc_mc.Close();
      }
      
      private function onResourceCloseAnimComplete() : void
      {
         this.ResourceArc_mc.visible = false;
         this.UpdateButtonData();
      }
      
      private function onMonocleFreqDataUpdate(param1:FromClientDataEvent) : void
      {
         if(this.FrameDelayPickRefData == null)
         {
            if(param1.data.iScanDistance == -1)
            {
               GlobalFunc.SetText(this.range_mc.range_tf,"---");
            }
            else
            {
               GlobalFunc.SetText(this.range_mc.range_tf,param1.data.iScanDistance + "M");
            }
         }
         var _loc2_:String = param1.data.sCurrentNearbyMarker;
         if(_loc2_ != null && _loc2_ != this.CurrentPOIName)
         {
            this.CurrentPOIName = param1.data.sCurrentNearbyMarker;
            GlobalFunc.SetText(this.NearbyPOIDisplay_mc.location_mc.LocationName_tf,this.CurrentPOIName);
            if(this.CurrentPOIName.length > 0)
            {
               this.NearbyPOIDisplay_mc.gotoAndPlay("Show");
            }
            else
            {
               this.NearbyPOIDisplay_mc.gotoAndPlay("Hide");
            }
         }
         this.OuterCircle_mc.gotoAndStop("Distortion" + String(param1.data.uDistortionLevel));
      }
      
      private function onFastTravel() : void
      {
         BSUIDataManager.dispatchEvent(new CustomEvent("MonocleMenu_FastTravel",{"toRef":this.CurrentPickRefHandle}));
      }
      
      internal function frame1() : *
      {
      }
      
      internal function frame9() : *
      {
         BSUIDataManager.dispatchEvent(new CustomEvent("MonocleMenu_Initialize",{"width":this.getChildByName("OuterCircle_mc").width}));
         dispatchEvent(new Event("onOpenAnimComplete"));
         try { this.hzsOnOpened(); } catch(hzsErr9:Error) { }
      }
      
      internal function frame16() : *
      {
         stop();
      }
      
      internal function frame17() : *
      {
         BSUIDataManager.dispatchEvent(new CustomEvent("MonocleMenu_Shutdown",null));
      }
      
      internal function frame28() : *
      {
         stop();
         dispatchEvent(new Event("onCloseAnimComplete"));
      }














      // ===================== Horizon UI Scanner (monoclemenu) =====================
      // Thin vanilla host. Horizon draws scanner cards on the persistent HUD movie.
      // POI world markers stay on this movie, as in 0.43.4. HUDMenu AdvanceFrame can
      // stop while MonocleMenu is open, and a HUD Invoke is refused unless HUDMenu is
      // the movie currently advancing, so a C++ relay cannot move those markers then.
      // This movie hides the game's scanner clips and answers a small bridge pack:
      // pick fields the HUD movie does not own, button-bar state, the close flag,
      // the applied pick, the ScanMapMarkerHolder transform, and the four Monocle
      // providers HUDMenu does not receive. Compass, environment, location, and
      // frequent env stay live on the HUD. Heading never enters this pack. Marker
      // screen percents, scan distance, and one-meter marker ranges do not bump the
      // content revision. The existing frame tick reads the live MonocleMenuFreqData
      // payload and moves the existing POI marker sprites. Marker slots are keyed by
      // uiHandle so an edge skip cannot reshuffle later markers. Marker layers are named
      // so the unnamed-clip hide cannot set their alpha to 0. A still camera writes no
      // sprite fields. Distance text probes the face on this movie, matching 0.43.4, and
      // falls back to the vanilla scanner font when the HUD face is not embedded here.
      // A meter change updates the existing distance field only. Hover aim, the world
      // tag, the RANGE pill, the scan-info card, and the person strip are drawn on this
      // movie so they keep updating when HUDMenu AdvanceFrame stalls. No settings file read.
      // Author: Moragar. Last modified: 2026-12-27.
      private static const HZS_VERSION:String = "0.44.4.0";
      private static const HZS_LRG:Boolean = false;
      private static const HZS_HIDE:Array = ["RightInfoDisplay_mc","PlanetInfo_mc","range_mc","MaxScannerRange_mc","ButtonBar_mc","NearbyPOIDisplay_mc","TraitIcon_mc","ResourceArc_mc","ScanMapMarkerHolder_mc","OuterCircle_mc"];
      private static const HZS_BTNS:Array = ["AButton_mc","XButton_mc","SurfaceMapButton_mc","PhotoModeButton_mc","ZoomButton_mc","BackButton_mc"];
      private var hzsHostOn:Boolean = false;
      private var hzsHostRevN:int = 0;
      private var hzsHostCacheRev:int = -1;
      private var hzsHostCache:String = null;
      private var hzsHostPA:Object = null;
      private var hzsHostMD:Object = null;
      private var hzsHostFD:Object = null;
      private var hzsHostPD:Object = null;
      private var hzsHostRD:Object = null;
      private var hzsHostMdSig:String = "";
      private var hzsHostFdSig:String = "";
      private var hzsHostPdSig:String = "";
      private var hzsHostRdSig:String = "";
      private var hzsHostFlash:int = 0;
      private var hzsHostGame:String = null;
      private var hzsHostSig:String = "";
      private var hzsHostHoldA:Number = 1;
      private var hzsHostHoldB:Number = 0;
      private var hzsHostHoldC:Number = 0;
      private var hzsHostHoldD:Number = 1;
      private var hzsHostHoldX:Number = 0;
      private var hzsHostHoldY:Number = 0;
      private var hzsHostHoldOk:Boolean = false;
      private var hzsHostMkI:Sprite = null;
      private var hzsHostMkT:Sprite = null;
      private var hzsHostMkMap:Object = {};
      private var hzsHostRangeSig:String = "";
      private var hzsHostRangeRevN:int = 0;
      private var hzsHostRangeCache:String = null;
      private var hzsHostRangeCacheRev:int = -1;
      private var hzsHostShowInfo:Boolean = true;
      private var hzsHostShowTags:Boolean = true;
      private var hzsHostInfoX:String = "-1";
      private var hzsHostInfoY:String = "-1";
      private var hzsHostInfoK:Number = 1;
      private var hzsHostSocX:String = "-1";
      private var hzsHostSocY:String = "-1";
      private var hzsHostSocK:Number = 1;
      private var hzsHostMargin:Number = 40;
      private var hzsHostLabInfo:String = "SCAN INFO";
      private var hzsHostLabBounty:String = "BOUNTY";
      private var hzsHostLabBountyOn:String = "BOUNTY ACCEPTED";
      private var hzsHostLabSignal:String = "SIGNAL";
      private var hzsHostLabUndisc:String = "UNDISCOVERED";
      private var hzsHostLabRange:String = "RANGE";
      private var hzsHostLabPerson:String = "PERSON";
      private var hzsHostLabSkills:String = "SOCIAL SKILLS";
      private var hzsHostLabNoBounty:String = "NO BOUNTY";
      private var hzsHostLabNoSkill:String = "NO SOCIAL SKILL TO USE";
      private var hzsHostLabTemp:String = "TEMPERAMENT";
      private var hzsHostLabRarity:String = "RARITY";
      private var hzsHostLabRes:String = "RESOURCES";
      private var hzsHostLabHarvest:String = "HARVEST";
      private var hzsHostLabScanned:String = "SCANNED";
      private var hzsHostUnitCr:String = "CR";
      private var hzsHostLabContra:String = "CONTRABAND";
      private var hzsHostLabSteal:String = "STEALING";
      private var hzsHostLabTagged:String = "TAGGED";
      private var hzsHostLabDead:String = "DEAD";
      private var hzsHostLabDiseased:String = "DISEASED";
      private var hzsHostLabRare:String = "RARE";
      private var hzsHostLabEpic:String = "EPIC";
      private var hzsHostLabLegend:String = "LEGENDARY";
      private var hzsHostLabExotic:String = "EXOTIC";
      private var hzsHostTrTf:TextField = null;
      private var hzsHoverL:Sprite = null;
      private var hzsHoverTag:Sprite = null;
      private var hzsHoverRng:Sprite = null;
      private var hzsHoverInfo:Sprite = null;
      private var hzsHoverSoc:Sprite = null;
      private var hzsHoverSig:String = "";
      private var hzsHoverRngSig:String = "";
      private var hzsAim:Boolean = true;
      private var hzsRollHave:Boolean = false;
      private var hzsRollFresh:Boolean = false;
      private var hzsAimStale:Boolean = false;
      private var hzsPAId:String = "";
      private var hzsRollX:Number = 0;
      private var hzsRollY:Number = 0;
      private static const HZS_AIM_FRAC:Number = 0.08;
      private static const HZS_AIM_TAN_HH:Number = 0.916331177;
      private static const HZS_AIM_HEAD:Number = 1.7;
      private static const HZS_AIM_CHEST:Number = 1.4;
      private static const HZS_AIM_LIFT_NEAR:Number = 1;
      private var hzsHostMarksOn:Boolean = true;
      private var hzsHostAcc:uint = 0x3FD0E0;
      private var hzsHostFace:String = null;
      private var hzsHostUnitM:String = "m";
      private var hzsHostUnitKm:String = "km";
      private var hzsHostUnits:int = 0;
      private var hzsHostMkShown:int = 0;
      private var hzsHostTickN:int = 0;
      private var hzsHostMoveN:int = 0;
      private var hzsHostRebuildN:int = 0;
      private var hzsHostXMin:int = -1;
      private var hzsHostXMax:int = -1;
      private var hzsHostDistN:int = -1;
      private var hzsHostDistRevN:int = 0;
      private var hzsHostPt:Point = null;
      private var hzsHostFontOkMap:Object = {};

      // Purpose: start the thin host when the scanner movie is created.
      // Inputs: none. Outputs: hidden vanilla clips, and a bridge revision for the HUD.
      // Dependencies: the game's MonocleMenu clips and BSUIDataManager. Author: Moragar. Last modified: 2026-12-24.
      private function hzsInit() : void
      {
         this.hzsHostOn = true;
         this.hzsHostSub("MonocleMenuData",this.hzsHostOnMD);
         this.hzsHostSub("MonocleMenuFreqData",this.hzsHostOnFD);
         this.hzsHostSub("MonoclePickRefData",this.hzsHostOnPD);
         this.hzsHostSub("MonocleKnownResourcesData",this.hzsHostOnRD);
         this.hzsHostSub("MonocleEventsData",this.hzsHostOnEv);
         this.hzsHostSub("HUDRolloverData",this.hzsHostOnRoll);
         this.hzsHostSub("HUDRolloverActivationData",this.hzsHostOnActAim);
         addEventListener(Event.ENTER_FRAME,this.hzsHostTick);
         this.hzsHostBump();
      }
      private function hzsHostSub(n:String, f:Function) : void
      {
         try { BSUIDataManager.Subscribe(n,f); } catch(e:Error) { }
      }
      // Purpose: the open-complete frame. Settings already live on the HUD, so this frame does not read files.
      // Inputs: none. Outputs: one host revision bump. Author: Moragar. Last modified: 2026-12-23.
      private function hzsOnOpened() : void
      {
         this.hzsHostBump();
      }
      // Purpose: localization stamp kept so an older DLL Invoke still finds the function. Drawing reads the HUD table.
      // Inputs: the localization payload. Outputs: none. Author: Moragar. Last modified: 2026-12-20.
      public function hzsSetL10n(s:String) : void
      {
         if(s == null) { return; }
      }
      private function hzsHostBump() : void
      {
         this.hzsHostRevN++;
         this.hzsHostCache = null;
      }
      // Purpose: bump the RANGE revision when the whole-meter scan distance changed.
      // Marker screen percents stay on this movie and never enter a C++ motion relay.
      // Inputs: hzsHostFD. Outputs: one distance revision bump when the meter value changed.
      // Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostDistSample() : void
      {
         var d:Object = this.hzsHostFD;
         var n:int = d != null && d.iScanDistance != undefined ? int(d.iScanDistance) : -1;
         if(n != this.hzsHostDistN)
         {
            this.hzsHostDistN = n;
            this.hzsHostDistRevN++;
            // Walking toward or away from a person changes the body aim span.
            if(uint(this.CurrentPickRefType) == uint(this.PICK_TYPE_NPC)) { this.hzsHostAimApply(); }
         }
      }
      // Purpose: read the live MonocleMenuFreqData payload. Watch() reuses that same object,
      // and FromClientDataEvent.data returns it. 0.43.4 stored e.data and drew from it every frame.
      // Inputs: the MonocleMenuFreqData provider. Outputs: hzsHostFD points at the live payload.
      // Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostFdLive() : void
      {
         try
         {
            var prov:* = BSUIDataManager.GetDataFromClient("MonocleMenuFreqData");
            if(prov != null && prov.data != null) { this.hzsHostFD = prov.data; }
         }
         catch(eFd:Error) { }
      }
      // Purpose: one close-log snapshot. Counters stay in memory during the scan.
      // Inputs: host ticks, marker moves, marker rebuilds, first-marker X range, and marker-layer visibility.
      // Outputs: "ticks,moves,rebuilds,xMin,xMax,rootVis,rootAlpha". Author: Moragar. Last modified: 2026-12-27.
      public function hzsHostDiag() : String
      {
         // Close hides the layers. Report whether markers were shown during the scan.
         var vis:int = this.hzsHostMkShown;
         var alp:int = this.hzsHostMkI != null ? int(this.hzsHostMkI.alpha * 100) : -1;
         if(vis == 1 && alp < 0) { alp = 100; }
         return String(this.hzsHostTickN) + "," + String(this.hzsHostMoveN) + "," + String(this.hzsHostRebuildN) + "," + String(this.hzsHostXMin) + "," + String(this.hzsHostXMax) + "," + String(vis) + "," + String(alp);
      }
      // Purpose: POI MARKERS and WORLD TAGS live on the HUD. The DLL copies that flag here
      // on the scanner movie's own AdvanceFrame. Default on matches HorizonUI.default.ini.
      // Inputs: true when both settings are on. Outputs: host marker drawing enabled or hidden.
      // Author: Moragar. Last modified: 2026-12-27.
      public function hzsHostSetMarks(on:Boolean) : void
      {
         this.hzsHostMarksOn = on === true;
      }
      // Purpose: take the HUD accent, HUD scanner face, and distance units.
      // The scanner movie does not read settings. It probes the face on this movie
      // before drawing distance text. The DLL copies this once from HUD AdvanceFrame,
      // then only again when the style string changes.
      // Inputs: accent, face, units, show flags, card layout, and localized hover labels.
      // Outputs: marker style for the next icon paint. Existing marker sprites are reused.
      // Author: Moragar. Last modified: 2026-12-27.
      public function hzsHostSetStyle(s:String) : void
      {
         if(s == null || s.length == 0) { return; }
         var p:Array = String(s).split("\t");
         if(p.length < 5) { return; }
         var acc:uint = uint(p[0]);
         var face:String = String(p[1]);
         var um:String = String(p[2]);
         var uk:String = String(p[3]);
         var units:int = int(p[4]);
         var showInfo:Boolean = p.length < 6 || String(p[5]) != "0";
         var showTags:Boolean = p.length < 7 || String(p[6]) != "0";
         var infoX:String = p.length > 7 ? String(p[7]) : "-1";
         var infoY:String = p.length > 8 ? String(p[8]) : "-1";
         var infoK:Number = p.length > 9 ? Number(p[9]) : 1;
         var socX:String = p.length > 10 ? String(p[10]) : "-1";
         var socY:String = p.length > 11 ? String(p[11]) : "-1";
         var socK:Number = p.length > 12 ? Number(p[12]) : 1;
         var margin:Number = p.length > 13 ? Number(p[13]) : 40;
         var labInfo:String = p.length > 14 && String(p[14]).length > 0 ? String(p[14]) : "SCAN INFO";
         var labBounty:String = p.length > 15 && String(p[15]).length > 0 ? String(p[15]) : "BOUNTY";
         var labBountyOn:String = p.length > 16 && String(p[16]).length > 0 ? String(p[16]) : "BOUNTY ACCEPTED";
         var labSignal:String = p.length > 17 && String(p[17]).length > 0 ? String(p[17]) : "SIGNAL";
         var labUndisc:String = p.length > 18 && String(p[18]).length > 0 ? String(p[18]) : "UNDISCOVERED";
         var labRange:String = p.length > 19 && String(p[19]).length > 0 ? String(p[19]) : "RANGE";
         var labPerson:String = p.length > 20 && String(p[20]).length > 0 ? String(p[20]) : "PERSON";
         var labSkills:String = p.length > 21 && String(p[21]).length > 0 ? String(p[21]) : "SOCIAL SKILLS";
         var labNoBounty:String = p.length > 22 && String(p[22]).length > 0 ? String(p[22]) : "NO BOUNTY";
         var labNoSkill:String = p.length > 23 && String(p[23]).length > 0 ? String(p[23]) : "NO SOCIAL SKILL TO USE";
         var labTemp:String = p.length > 24 && String(p[24]).length > 0 ? String(p[24]) : "TEMPERAMENT";
         var labRarity:String = p.length > 25 && String(p[25]).length > 0 ? String(p[25]) : "RARITY";
         var labRes:String = p.length > 26 && String(p[26]).length > 0 ? String(p[26]) : "RESOURCES";
         var labHarvest:String = p.length > 27 && String(p[27]).length > 0 ? String(p[27]) : "HARVEST";
         var labScanned:String = p.length > 28 && String(p[28]).length > 0 ? String(p[28]) : "SCANNED";
         var unitCr:String = p.length > 29 && String(p[29]).length > 0 ? String(p[29]) : "CR";
         var labContra:String = p.length > 30 && String(p[30]).length > 0 ? String(p[30]) : "CONTRABAND";
         var labSteal:String = p.length > 31 && String(p[31]).length > 0 ? String(p[31]) : "STEALING";
         var labTagged:String = p.length > 32 && String(p[32]).length > 0 ? String(p[32]) : "TAGGED";
         var labDead:String = p.length > 33 && String(p[33]).length > 0 ? String(p[33]) : "DEAD";
         var labDiseased:String = p.length > 34 && String(p[34]).length > 0 ? String(p[34]) : "DISEASED";
         var labRare:String = p.length > 35 && String(p[35]).length > 0 ? String(p[35]) : "RARE";
         var labEpic:String = p.length > 36 && String(p[36]).length > 0 ? String(p[36]) : "EPIC";
         var labLegend:String = p.length > 37 && String(p[37]).length > 0 ? String(p[37]) : "LEGENDARY";
         var labExotic:String = p.length > 38 && String(p[38]).length > 0 ? String(p[38]) : "EXOTIC";
         if(isNaN(infoK) || infoK <= 0) { infoK = 1; }
         if(isNaN(socK) || socK <= 0) { socK = 1; }
         if(isNaN(margin) || margin < 0) { margin = 40; }
         if(acc == this.hzsHostAcc && face == this.hzsHostFace && um == this.hzsHostUnitM && uk == this.hzsHostUnitKm && units == this.hzsHostUnits && showInfo == this.hzsHostShowInfo && showTags == this.hzsHostShowTags && infoX == this.hzsHostInfoX && infoY == this.hzsHostInfoY && infoK == this.hzsHostInfoK && socX == this.hzsHostSocX && socY == this.hzsHostSocY && socK == this.hzsHostSocK && margin == this.hzsHostMargin && labInfo == this.hzsHostLabInfo && labBounty == this.hzsHostLabBounty && labBountyOn == this.hzsHostLabBountyOn && labSignal == this.hzsHostLabSignal && labUndisc == this.hzsHostLabUndisc && labRange == this.hzsHostLabRange && labPerson == this.hzsHostLabPerson && labSkills == this.hzsHostLabSkills && labNoBounty == this.hzsHostLabNoBounty && labNoSkill == this.hzsHostLabNoSkill && labTemp == this.hzsHostLabTemp && labRarity == this.hzsHostLabRarity && labRes == this.hzsHostLabRes && labHarvest == this.hzsHostLabHarvest && labScanned == this.hzsHostLabScanned && unitCr == this.hzsHostUnitCr && labContra == this.hzsHostLabContra && labSteal == this.hzsHostLabSteal && labTagged == this.hzsHostLabTagged && labDead == this.hzsHostLabDead && labDiseased == this.hzsHostLabDiseased && labRare == this.hzsHostLabRare && labEpic == this.hzsHostLabEpic && labLegend == this.hzsHostLabLegend && labExotic == this.hzsHostLabExotic) { return; }
         this.hzsHostAcc = acc;
         this.hzsHostFace = face.length > 0 ? face : null;
         this.hzsHostUnitM = um.length > 0 ? um : "m";
         this.hzsHostUnitKm = uk.length > 0 ? uk : "km";
         this.hzsHostUnits = units;
         this.hzsHostShowInfo = showInfo;
         this.hzsHostShowTags = showTags;
         this.hzsHostInfoX = infoX;
         this.hzsHostInfoY = infoY;
         this.hzsHostInfoK = infoK;
         this.hzsHostSocX = socX;
         this.hzsHostSocY = socY;
         this.hzsHostSocK = socK;
         this.hzsHostMargin = margin;
         this.hzsHostLabInfo = labInfo;
         this.hzsHostLabBounty = labBounty;
         this.hzsHostLabBountyOn = labBountyOn;
         this.hzsHostLabSignal = labSignal;
         this.hzsHostLabUndisc = labUndisc;
         this.hzsHostLabRange = labRange;
         this.hzsHostLabPerson = labPerson;
         this.hzsHostLabSkills = labSkills;
         this.hzsHostLabNoBounty = labNoBounty;
         this.hzsHostLabNoSkill = labNoSkill;
         this.hzsHostLabTemp = labTemp;
         this.hzsHostLabRarity = labRarity;
         this.hzsHostLabRes = labRes;
         this.hzsHostLabHarvest = labHarvest;
         this.hzsHostLabScanned = labScanned;
         this.hzsHostUnitCr = unitCr;
         this.hzsHostLabContra = labContra;
         this.hzsHostLabSteal = labSteal;
         this.hzsHostLabTagged = labTagged;
         this.hzsHostLabDead = labDead;
         this.hzsHostLabDiseased = labDiseased;
         this.hzsHostLabRare = labRare;
         this.hzsHostLabEpic = labEpic;
         this.hzsHostLabLegend = labLegend;
         this.hzsHostLabExotic = labExotic;
         // Keep the sprites. A cleared map would orphan them on the display list.
         for(var hk:String in this.hzsHostMkMap)
         {
            var slot:Object = this.hzsHostMkMap[hk];
            if(slot != null) { slot.key = null; }
         }
         this.hzsHostFontOkMap = {};
         this.hzsHoverSig = "";
         this.hzsHoverRngSig = "";
      }
      // Purpose: keep the latest Monocle payload and bump only when card content changed.
      // Heading, marker screen percents, and scan distance never bump on their own.
      // Inputs: the provider event. Outputs: stored payload, and one revision bump on a content change.
      // Author: Moragar. Last modified: 2026-12-24.
      private function hzsHostOnMD(e:FromClientDataEvent) : void
      {
         try
         {
            this.hzsHostMD = e.data;
            var sig:String = this.hzsHostMdSigOf(e.data);
            if(sig != this.hzsHostMdSig) { this.hzsHostMdSig = sig; this.hzsHostBump(); this.hzsHoverSig = ""; this.hzsHoverRngSig = ""; }
         }
         catch(x:Error) { }
      }
      private function hzsHostOnFD(e:FromClientDataEvent) : void
      {
         try
         {
            this.hzsHostFD = e.data;
            var sig:String = this.hzsHostFdSigOf(e.data);
            if(sig != this.hzsHostFdSig) { this.hzsHostFdSig = sig; this.hzsHostBump(); }
            // Camera turns change screen percents. Those stay on this movie.
            // Whole-meter scan distance bumps only the RANGE revision.
            this.hzsHostDistSample();
            this.hzsHostRangeSample();
         }
         catch(x:Error) { }
      }
      private function hzsHostOnPD(e:FromClientDataEvent) : void
      {
         try
         {
            this.hzsHostPD = e.data;
            var sig:String = this.hzsHostPdSigOf(e.data);
            if(sig != this.hzsHostPdSig) { this.hzsHostPdSig = sig; this.hzsHostBump(); }
         }
         catch(x:Error) { }
      }
      private function hzsHostOnRD(e:FromClientDataEvent) : void
      {
         try
         {
            this.hzsHostRD = e.data;
            var sig:String = this.hzsHostSer(e.data);
            if(sig != this.hzsHostRdSig) { this.hzsHostRdSig = sig; this.hzsHostBump(); }
         }
         catch(x:Error) { }
      }
      private function hzsHostOnEv(e:FromClientDataEvent) : void
      {
         try
         {
            if(e.data != null && uint(e.data.uType) == this.EVENT_TYPE_SCAN_FULLY_COMPLETE) { this.hzsHostFlash = 1; this.hzsHostBump(); }
         }
         catch(x:Error) { }
      }
      // Purpose: cheap planet-card signature. Survey counts, traits, and social spells bump; clocks do not.
      // Inputs: MonocleMenuData. Outputs: a short signature. Author: Moragar. Last modified: 2026-12-24.
      private function hzsHostMdSigOf(d:Object) : String
      {
         if(d == null) { return ""; }
         var s:String = String(d.bShowPlanetInfo) + "|" + String(d.fSurveyPercentage) + "|" + String(d.uMaxScanDistance);
         s += "|" + String(d.uFaunaCurrent) + "/" + String(d.uFaunaMax) + "|" + String(d.uFloraCurrent) + "/" + String(d.uFloraMax);
         s += "|" + String(d.uResourcesCurrent) + "/" + String(d.uResourcesMax);
         s += "|" + String(d.bBiomeFloraComplete) + "|" + String(d.bBiomeFaunaComplete);
         s += "|" + String(d.uLocationTraitRefsScanned) + "/" + String(d.uLocationTraitRefsRequired);
         try { if(d.aPlanetTraits is Array) { s += "|t" + (d.aPlanetTraits as Array).join(","); } } catch(eT:Error) { }
         try
         {
            if(d.aSocialSpells is Array)
            {
               for each(var o:Object in d.aSocialSpells)
               {
                  if(o == null) { s += "|n"; continue; }
                  s += "|" + String(o.uSpellIndex) + "," + String(o.bVisible) + "," + String(o.uPercentSuccess) + "," + String(o.uDurationSecs) + "," + String(o.sName);
               }
            }
         }
         catch(eS:Error) { }
         return s;
      }
      // Purpose: marker-list signature without screen percents or one-meter ranges.
      // A look or a walk does not bump the content revision. Signals distances travel
      // on the compact range snapshot and the HUD 6-frame poll.
      // Inputs: MonocleMenuFreqData. Outputs: a short signature. Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostFdSigOf(d:Object) : String
      {
         if(d == null || !(d.aScannableMarkers is Array)) { return ""; }
         var s:String = "";
         for each(var o:Object in d.aScannableMarkers)
         {
            if(o == null) { s += "n;"; continue; }
            s += String(o.uiHandle) + "," + (o.bIsDiscovered === true ? "1" : "0") + "," + String(o.uCategory) + "," + String(o.uType) + "," + String(o.uLocationMarkerState) + ";";
         }
         return s;
      }
      // Purpose: compact marker ranges for the HUD Signals poll. Not a content bump.
      // Inputs: hzsHostFD. Outputs: "handle:meters;..." and one range revision when a whole meter changed.
      // Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostRangeSample() : void
      {
         var d:Object = this.hzsHostFD;
         var s:String = "";
         if(d != null && d.aScannableMarkers is Array)
         {
            var occ:Object = {};
            var i:int = 0;
            while(i < d.aScannableMarkers.length)
            {
               var o:Object = d.aScannableMarkers[i] as Object;
               if(o != null) { s += this.hzsHostMkKey(o,i,occ) + ":" + String(int(o.uRangeM)) + ";"; }
               i++;
            }
         }
         if(s != this.hzsHostRangeSig)
         {
            this.hzsHostRangeSig = s;
            this.hzsHostRangeRevN++;
            this.hzsHostRangeCache = null;
         }
      }
      // Purpose: live-pick identity for the world-tag stale check. Inputs: MonoclePickRefData. Outputs: a short signature.
      // Author: Moragar. Last modified: 2026-12-24.
      private function hzsHostPdSigOf(d:Object) : String
      {
         if(d == null) { return ""; }
         return String(d.uPickRefType) + "|" + String(d.uFormID) + "|" + String(d.uHandle);
      }
      // Purpose: compact freq snapshot for Signals, RANGE, and world markers. Percents and distance are copied, not signed.
      // Inputs: the latest MonocleMenuFreqData. Outputs: a plain object the HUD parser can read. Author: Moragar. Last modified: 2026-12-24.
      private function hzsHostFdPack() : Object
      {
         var d:Object = this.hzsHostFD;
         if(d == null) { return null; }
         var out:Object = {"iScanDistance":d.iScanDistance,"aScannableMarkers":[]};
         try
         {
            if(d.aScannableMarkers is Array)
            {
               var arr:Array = [];
               for each(var o:Object in d.aScannableMarkers)
               {
                  if(o == null) { arr.push(null); continue; }
                  arr.push({
                     "uiHandle":o.uiHandle,
                     "uRangeM":o.uRangeM,
                     "bIsDiscovered":o.bIsDiscovered,
                     "uCategory":o.uCategory,
                     "uType":o.uType,
                     "uLocationMarkerState":o.uLocationMarkerState,
                     "fScreenXPct":o.fScreenXPct,
                     "fScreenYPct":o.fScreenYPct
                  });
               }
               out.aScannableMarkers = arr;
            }
         }
         catch(e0:Error) { }
         return out;
      }
      // Purpose: compact live-pick snapshot. Inputs: MonoclePickRefData. Outputs: type, form, and handle.
      // Author: Moragar. Last modified: 2026-12-24.
      private function hzsHostPdPack() : Object
      {
         var d:Object = this.hzsHostPD;
         if(d == null) { return null; }
         return {"uPickRefType":d.uPickRefType,"uFormID":d.uFormID,"uHandle":d.uHandle};
      }
      // Purpose: freeze the pick the game applied, without unused legendary-mod rows.
      // Inputs: the applied pick object. Outputs: hzsHostPA. Author: Moragar. Last modified: 2026-12-23.
      private function hzsOnPickApplied(d:Object) : void
      {
         try
         {
            if(d == null) { return; }
            var c:Object = {};
            for(var k:String in d)
            {
               if(k == "aLegendaryMods") { continue; }
               var v:* = d[k];
               c[k] = v is Array ? (v as Array).slice() : v;
            }
            if(c.uPickRefType === undefined) { c = d; }
            else if((c.sName == null || String(c.sName).length == 0) && d.sName != null && String(d.sName).length > 0) { c.sName = String(d.sName); }
            this.hzsHostPA = c;
            this.hzsHostBump();
            var pid:String = uint(c.uFormID) + "|" + uint(c.uHandle) + "|" + uint(c.uPickRefType);
            var idNew:Boolean = pid != this.hzsPAId;
            this.hzsPAId = pid;
            if(idNew) { this.hzsAimStale = false; }
            this.hzsHostAimFromPick(c);
            if(idNew && !this.hzsRollFresh) { this.hzsAimStale = true; this.hzsAim = true; }
            else if(this.hzsRollHave) { this.hzsHostAimApply(); }
            if(idNew) { this.hzsRollFresh = false; }
            this.hzsHoverSig = "";
            this.hzsHoverRngSig = "";
         }
         catch(e0:*) { }
      }
      // Purpose: hide vanilla clips, draw POI markers, and bump the bridge only when scanner-movie state changed.
      // Heading stays on the HUD. Marker screen percents stay on this movie. Whole-meter scan
      // distance is sampled here and bumps only the RANGE revision.
      // Inputs: the current frame. Outputs: one content bump when the mirror changes, and one
      // distance bump when the whole-meter scan distance changed.
      // Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostTick(e:Event) : void
      {
         this.hzsHostTickN++;
         try { this.hzsHideVanilla(); } catch(e0:Error) { }
         try { this.hzsHostFdLive(); } catch(eL:Error) { }
         try { this.hzsHostDistSample(); } catch(eM:Error) { }
         try { this.hzsHostRangeSample(); } catch(eR:Error) { }
         try { this.hzsHostDrawMarks(); } catch(eD:Error) { }
         try { this.hzsHostDrawHover(); } catch(eH:Error) { }
         var sig:String = (this.isMenuClosing ? "1" : "0") + "|" + uint(this.CurrentPickRefType) + "|" + (this.bDoingSocialScan ? "1" : "0");
         try { sig += "|" + (this.bPickHasBounty ? "1" : "0") + (this.bPickBountyAccepted ? "1" : "0"); } catch(eB:Error) { }
         try { if(this.bDoingSocialScan && this.socialSpellList != null && this.socialSpellList.selectedEntry != null) { sig += "|" + int(this.socialSpellList.selectedEntry.uSpellIndex); } } catch(eS:Error) { }
         try { sig += "|" + (this.ResourceArc_mc != null && this.ResourceArc_mc.visible ? "1" : "0"); } catch(eA:Error) { }
         sig += "|" + this.hzsHostHoldSig();
         sig += "|" + this.hzsHostBtnSig();
         if(sig != this.hzsHostSig) { this.hzsHostSig = sig; this.hzsHostBump(); }
      }
      // Purpose: draw POI world markers on the scanner movie from the live freq payload.
      // Same placement as 0.43.4: holder local point, then stage position. A still camera
      // writes no sprite fields. A marker that only moved changes sprite x/y. The slot is
      // redrawn only when discovered state or range changed.
      // Inputs: hzsHostFD and ScanMapMarkerHolder_mc. Outputs: marker sprites on this movie.
      // Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostDrawMarks() : void
      {
         if(this.stage == null) { return; }
         if(this.hzsHostMarksOn === false || this.isMenuClosing === true)
         {
            if(this.hzsHostMkI != null && this.hzsHostMkI.visible) { this.hzsHostMkI.visible = false; }
            if(this.hzsHostMkT != null && this.hzsHostMkT.visible) { this.hzsHostMkT.visible = false; }
            if(this.isMenuClosing === true) { this.hzsHostMkDrop(true); }
            return;
         }
         if(this.hzsHostMkI == null || this.hzsHostMkI.parent !== this)
         {
            this.hzsHostMkI = new Sprite();
            this.hzsHostMkI.name = "hzsHostMarksI";
            this.hzsHostMkI.mouseEnabled = false;
            this.hzsHostMkI.mouseChildren = false;
            this.hzsHostMkT = new Sprite();
            this.hzsHostMkT.name = "hzsHostMarksT";
            this.hzsHostMkT.mouseEnabled = false;
            this.hzsHostMkT.mouseChildren = false;
            addChild(this.hzsHostMkI);
            addChild(this.hzsHostMkT);
            this.hzsHostMkMap = {};
         }
         if(!this.hzsHostMkI.visible) { this.hzsHostMkI.visible = true; }
         if(!this.hzsHostMkT.visible) { this.hzsHostMkT.visible = true; }
         if(this.hzsHostMkI.alpha != 1) { this.hzsHostMkI.alpha = 1; }
         if(this.hzsHostMkT.alpha != 1) { this.hzsHostMkT.alpha = 1; }
         this.hzsHostMkShown = 1;
         var hold:DisplayObject = null;
         try { hold = this.ScanMapMarkerHolder_mc as DisplayObject; } catch(eH:Error) { hold = null; }
         if(this.hzsHostPt == null) { this.hzsHostPt = new Point(); }
         var seenH:Object = {};
         var occ:Object = {};
         var d:Object = this.hzsHostFD;
         if(d != null && d.aScannableMarkers is Array)
         {
            var mi:int = 0;
            while(mi < d.aScannableMarkers.length)
            {
               var o:Object = d.aScannableMarkers[mi] as Object;
               var slotKey:String = o != null ? this.hzsHostMkKey(o,mi,occ) : "";
               mi++;
               if(o == null) { continue; }
               var fx:Number = Number(o.fScreenXPct);
               var fy:Number = Number(o.fScreenYPct);
               if(isNaN(fx) || isNaN(fy) || fx < 0 || fx > 1 || fy < 0 || fy > 1) { continue; }
               this.hzsHostPt.x = (fx - 0.5) * this.stage.stageWidth;
               this.hzsHostPt.y = (fy - 0.5) * this.stage.stageHeight;
               var gp:Point = hold != null ? hold.localToGlobal(this.hzsHostPt) : this.hzsHostPt;
               var px:int = Math.round(hold != null ? gp.x : fx * this.stage.stageWidth);
               var py:int = Math.round(hold != null ? gp.y : fy * this.stage.stageHeight);
               if(px < 24 || px > this.stage.stageWidth - 24 || py < 24 || py > this.stage.stageHeight - 24) { continue; }
               if(this.hzsHostXMin < 0 || px < this.hzsHostXMin) { this.hzsHostXMin = px; }
               if(px > this.hzsHostXMax) { this.hzsHostXMax = px; }
               var hid:String = slotKey;
               seenH[hid] = 1;
               var slot:Object = this.hzsHostMkMap[hid];
               if(slot == null)
               {
                  slot = {si:this.hzsHostMkNew(this.hzsHostMkI),sx:this.hzsHostMkNew(this.hzsHostMkT),key:null,dist:null,x:-99999,y:-99999,on:false};
                  this.hzsHostMkMap[hid] = slot;
               }
               var seen:int = o.bIsDiscovered === true ? 1 : 0;
               var dist:String = this.hzsHostDistText(Number(o.uRangeM));
               var kind:String = this.hzsHostMkKind(o);
               var key:String = String(seen) + "|" + kind + "|" + String(this.hzsHostAcc) + "|" + this.hzsHostFaceOf();
               var si:Sprite = slot.si as Sprite;
               var sx:Sprite = slot.sx as Sprite;
               if(slot.key !== key)
               {
                  slot.key = key;
                  this.hzsHostMkPaint(si,sx,seen,kind,dist);
                  slot.dist = dist;
                  this.hzsHostRebuildN++;
               }
               else if(slot.dist !== dist)
               {
                  this.hzsHostMkText(sx,dist);
                  slot.dist = dist;
               }
               if(slot.x !== px || slot.y !== py)
               {
                  si.x = sx.x = px;
                  si.y = sx.y = py;
                  slot.x = px;
                  slot.y = py;
                  this.hzsHostMoveN++;
               }
               if(slot.on !== true)
               {
                  si.visible = sx.visible = true;
                  slot.on = true;
               }
            }
         }
         var kept:int = 0;
         for(var hk:String in this.hzsHostMkMap)
         {
            kept++;
            if(seenH[hk] == 1) { continue; }
            var gone:Object = this.hzsHostMkMap[hk];
            if(gone != null && gone.on === true)
            {
               (gone.si as Sprite).visible = false;
               (gone.sx as Sprite).visible = false;
               gone.on = false;
            }
         }
         if(kept > 64) { this.hzsHostMkDrop(false); }
      }
      // Purpose: stable marker key shared with the compact range snapshot.
      // Missing, zero, or duplicate uiHandle values get a unique key for this frame.
      // Inputs: one marker, its array index, and the occurrence map for this walk.
      // Outputs: the slot key. Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostMkKey(o:Object, i:int, occ:Object) : String
      {
         var raw:String = "";
         if(o != null && o.uiHandle != undefined && o.uiHandle != null) { raw = String(o.uiHandle); }
         if(raw.length == 0 || raw == "0" || raw == "undefined" || raw == "null" || raw == "NaN") { raw = "fb_" + String(i); }
         var n:int = occ[raw] != null ? int(occ[raw]) : 0;
         occ[raw] = n + 1;
         return n == 0 ? raw : raw + "#" + String(n);
      }
      // Purpose: drop marker sprites that are no longer on screen.
      // Inputs: all true drops every slot, used when the scanner closes. Otherwise only unseen slots, and only past the cap.
      // Outputs: a smaller hzsHostMkMap. Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostMkDrop(all:Boolean) : void
      {
         var drop:Array = [];
         for(var hk:String in this.hzsHostMkMap)
         {
            var slot:Object = this.hzsHostMkMap[hk];
            if(slot == null || all || slot.on !== true) { drop.push(hk); }
         }
         var i:int = 0;
         while(i < drop.length)
         {
            var gone:Object = this.hzsHostMkMap[drop[i]];
            if(gone != null)
            {
               try { if(gone.si != null && gone.si.parent != null) { gone.si.parent.removeChild(gone.si); } } catch(eI:Error) { }
               try { if(gone.sx != null && gone.sx.parent != null) { gone.sx.parent.removeChild(gone.sx); } } catch(eT:Error) { }
            }
            delete this.hzsHostMkMap[drop[i]];
            i++;
         }
      }
      private function hzsHostMkNew(layer:Sprite) : Sprite
      {
         var s:Sprite = new Sprite();
         s.mouseEnabled = false;
         s.mouseChildren = false;
         layer.addChild(s);
         return s;
      }
      private function hzsHostMkSlot(layer:Sprite, i:int) : Sprite
      {
         if(i < layer.numChildren) { return layer.getChildAt(i) as Sprite; }
         var s:Sprite = new Sprite();
         s.mouseEnabled = false;
         s.mouseChildren = false;
         layer.addChild(s);
         return s;
      }
      // Purpose: 0.43.4 distance text. Under 1000 m, or when ScanUnits is meters, use whole meters.
      // Inputs: range in meters. Outputs: "91 m" or the kilometer form. Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostDistText(m:Number) : String
      {
         if(isNaN(m) || m < 0) { return ""; }
         if(this.hzsHostUnits == 1 || m < 1000) { return String(int(Math.round(m))) + " " + this.hzsHostUnitM; }
         return (Math.round(m / 100) / 10).toFixed(1) + " " + this.hzsHostUnitKm;
      }
      // Purpose: 0.43.4 world-marker icon. Ships and vehicles keep their outline. Every other POI is a hex.
      // Inputs: one aScannableMarkers row. Outputs: "ship", "vehicle", or "hex".
      // Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostMkKind(o:Object) : String
      {
         try
         {
            if(uint(o.uLocationMarkerState) == MapMarkerUtils.LMS_UNKNOWN) { return "hex"; }
            if(o.uType != undefined && uint(o.uType) == MapMarkerUtils.MARKER_VEHICLE) { return "vehicle"; }
            if(uint(o.uCategory) == MapMarkerUtils.MARKER_TYPE_SHIP) { return "ship"; }
         }
         catch(eK:Error) { }
         return "hex";
      }
      // Purpose: a face counts on this movie only when embedded glyphs really render.
      // HUD can probe $Horizon_Font on HUDMenu. That result does not mean MonocleMenu has the face.
      // 0.43.4 probed on MonocleMenu itself and fell back to the vanilla scanner font.
      // Inputs: a font face name. Outputs: true when the embedded face renders and is not a silent fallback.
      // Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostFontOk(n:String) : Boolean
      {
         if(n == null || n.length == 0) { return false; }
         if(this.hzsHostFontOkMap[n] != undefined) { return this.hzsHostFontOkMap[n] == 1; }
         var ok:Boolean = false;
         try
         {
            var t:TextField = new TextField();
            t.embedFonts = true;
            var tf:TextFormat = new TextFormat(n,20,0xFFFFFF);
            t.defaultTextFormat = tf;
            t.text = "WMW";
            t.setTextFormat(tf);
            ok = t.textWidth > 8;
            if(ok)
            {
               var b:TextField = new TextField();
               b.embedFonts = true;
               var bf:TextFormat = new TextFormat("$Horizon_NoSuchFace_x",20,0xFFFFFF);
               b.defaultTextFormat = bf;
               b.text = "WMW";
               b.setTextFormat(bf);
               if(b.textWidth > 0 && Math.abs(b.textWidth - t.textWidth) < 0.01) { ok = false; }
            }
         }
         catch(eP:Error) { ok = false; }
         this.hzsHostFontOkMap[n] = ok ? 1 : 0;
         return ok;
      }
      private function hzsHostFontListed(n:String) : Boolean
      {
         try
         {
            var fonts:Array = flash.text.Font.enumerateFonts(false);
            var i:int = 0;
            while(i < fonts.length)
            {
               if(fonts[i] != null && String(fonts[i].fontName) == n) { return true; }
               i++;
            }
         }
         catch(eL:Error) { }
         return false;
      }
      // Purpose: choose a marker face that MonocleMenu can actually draw.
      // Inputs: the HUD face, then the vanilla scanner font. Outputs: the face used for distance text.
      // Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostFaceOf() : String
      {
         var want:String = this.hzsHostFace;
         if(want != null && want.length > 0 && this.hzsHostFontOk(want)) { return want; }
         var game:String = this.hzsHostGameFont();
         if(this.hzsHostFontOk(game)) { return game; }
         if(game != "$MAIN_Font" && this.hzsHostFontOk("$MAIN_Font")) { return "$MAIN_Font"; }
         return game;
      }
      // Purpose: one scanner-open font proof. Inputs: the chosen face. Outputs: "face,listed,embedFonts,want,wantOk".
      // Author: Moragar. Last modified: 2026-12-27.
      public function hzsHostFontDiag() : String
      {
         var face:String = this.hzsHostFaceOf();
         var want:String = this.hzsHostFace != null ? this.hzsHostFace : "";
         var embed:int = 1;
         try
         {
            if(this.hzsHostMkT != null && this.hzsHostMkT.numChildren > 0)
            {
               var slot:Sprite = this.hzsHostMkT.getChildAt(0) as Sprite;
               if(slot != null && slot.numChildren > 0)
               {
                  var live:TextField = slot.getChildAt(0) as TextField;
                  if(live != null) { embed = live.embedFonts ? 1 : 0; }
               }
            }
         }
         catch(eE:Error) { embed = 1; }
         return face + "," + (this.hzsHostFontListed(face) ? "1" : "0") + "," + String(embed) + "," + want + "," + (want.length > 0 && this.hzsHostFontOk(want) ? "1" : "0");
      }
      // Purpose: paint one marker slot. Called only when discovered state, icon, accent, or face changed.
      // Inputs: icon sprite, text sprite, discovered flag, icon kind, range text.
      // Outputs: 0.43.4 icon graphics and one reused text field. Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostMkPaint(si:Sprite, sx:Sprite, seen:int, kind:String, dist:String) : void
      {
         var c:uint = seen == 1 ? this.hzsHostAcc : 0x96A6AE;
         var g:* = si.graphics;
         var k:Number = 1.15;
         g.clear();
         if(kind == "ship")
         {
            var q:Number = 1.3 * k;
            g.beginFill(c,1);
            g.moveTo(0,-6 * q); g.lineTo(2 * q,-1.6 * q); g.lineTo(6 * q,1.4 * q); g.lineTo(6 * q,3 * q); g.lineTo(1.6 * q,2.2 * q); g.lineTo(1.2 * q,5 * q);
            g.lineTo(-1.2 * q,5 * q); g.lineTo(-1.6 * q,2.2 * q); g.lineTo(-6 * q,3 * q); g.lineTo(-6 * q,1.4 * q); g.lineTo(-2 * q,-1.6 * q); g.lineTo(0,-6 * q);
            g.endFill();
         }
         else if(kind == "vehicle")
         {
            g.beginFill(c,1); g.drawRoundRect(-8 * k,-2 * k,16 * k,6 * k,3 * k,3 * k); g.drawRoundRect(-3 * k,-6 * k,8 * k,5 * k,2 * k,2 * k); g.endFill();
            g.beginFill(c,1); g.drawCircle(-5 * k,5 * k,2.6 * k); g.drawCircle(5 * k,5 * k,2.6 * k); g.endFill();
         }
         else
         {
            var i:int = 0;
            g.lineStyle(1.4,c,1,true);
            while(i <= 6)
            {
               var an:Number = (60 * i + 30) * Math.PI / 180;
               var hx:Number = 7 * k * Math.cos(an);
               var hy:Number = 7 * k * Math.sin(an);
               if(i == 0) { g.moveTo(hx,hy); } else { g.lineTo(hx,hy); }
               i++;
            }
            g.lineStyle();
            g.beginFill(c,1);
            g.drawCircle(0,0,2.5);
            g.endFill();
         }
         var tf:TextField = sx.numChildren > 0 ? sx.getChildAt(0) as TextField : null;
         if(tf == null)
         {
            tf = new TextField();
            tf.mouseEnabled = false;
            tf.selectable = false;
            tf.embedFonts = true;
            tf.autoSize = TextFieldAutoSize.CENTER;
            sx.addChild(tf);
         }
         var fmt:TextFormat = new TextFormat(this.hzsHostFaceOf(),13,c);
         tf.embedFonts = true;
         tf.defaultTextFormat = fmt;
         tf.text = dist;
         tf.setTextFormat(fmt);
         tf.x = -Math.round(tf.width / 2);
         tf.y = 12;
      }
      // Purpose: a whole-meter change updates the existing distance field only.
      // Inputs: text sprite and the new distance text. Outputs: tf.text and centered x. No graphics clear.
      // Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostMkText(sx:Sprite, dist:String) : void
      {
         if(sx == null || sx.numChildren == 0) { return; }
         var tf:TextField = sx.getChildAt(0) as TextField;
         if(tf == null || tf.text == dist) { return; }
         tf.text = dist;
         tf.setTextFormat(tf.defaultTextFormat);
         tf.x = -Math.round(tf.width / 2);
      }
      private function hzsHideVanilla() : void
      {
         for each(var n:String in HZS_HIDE)
         {
            var d:DisplayObject = null;
            try { d = this[n] as DisplayObject; } catch(e:Error) { d = null; }
            if(d != null && d.alpha != 0) { d.alpha = 0; }
         }
         var i:int = 0;
         while(i < numChildren)
         {
            var c:DisplayObject = getChildAt(i);
            // Unnamed Scaleform children are named instanceN. Named Horizon marker layers stay visible.
            if(c != null && c !== this.hzsHostMkI && c !== this.hzsHostMkT && c !== this.hzsHoverL && c.name != null && c.name.indexOf("instance") == 0 && c.alpha != 0) { c.alpha = 0; }
            i++;
         }
      }
      // Purpose: revision of the host snapshot. The DLL reads this before it copies the pack.
      // Inputs: none. Outputs: the revision. Author: Moragar. Last modified: 2026-12-20.
      public function hzsHostRev() : int
      {
         return this.hzsHostRevN;
      }
      // Purpose: revision of the RANGE distance. The DLL reads this before it copies the meter value.
      // Inputs: none. Outputs: the distance revision. Author: Moragar. Last modified: 2026-12-27.
      public function hzsHostDistRev() : int
      {
         return this.hzsHostDistRevN;
      }
      // Purpose: whole-meter scan distance for the HUD RANGE pill. Marker percents stay on this movie.
      // Inputs: the latest MonocleMenuFreqData. Outputs: the distance, or -1 when unknown.
      // Author: Moragar. Last modified: 2026-12-27.
      public function hzsHostDist() : int
      {
         return this.hzsHostDistN;
      }
      // Purpose: revision of the compact marker-range snapshot. Inputs: none. Outputs: the range revision.
      // Author: Moragar. Last modified: 2026-12-27.
      public function hzsHostRangeRev() : int
      {
         return this.hzsHostRangeRevN;
      }
      // Purpose: compact marker ranges for the HUD Signals poll. Inputs: the last sampled ranges.
      // Outputs: "handle:meters;...". Author: Moragar. Last modified: 2026-12-27.
      public function hzsHostRanges() : String
      {
         if(this.hzsHostRangeCache != null && this.hzsHostRangeCacheRev == this.hzsHostRangeRevN) { return this.hzsHostRangeCache; }
         this.hzsHostRangeCache = this.hzsHostRangeSig;
         this.hzsHostRangeCacheRev = this.hzsHostRangeRevN;
         return this.hzsHostRangeCache;
      }
      // Purpose: one small snapshot for scanner-movie-only state. Rebuilt only when the revision changed.
      // Inputs: pick fields, buttons, applied pick, close flag, marker-holder transform, and compact Monocle card data.
      // Outputs: the pack string. Dependencies: hzsHostSer. Author: Moragar. Last modified: 2026-12-24.
      public function hzsHostPack() : String
      {
         if(this.hzsHostCache != null && this.hzsHostCacheRev == this.hzsHostRevN) { return this.hzsHostCache; }
         var a:Array = [];
         a.push("#hzs1");
         a.push("rev\t" + this.hzsHostRevN);
         a.push("close\t" + (this.isMenuClosing ? 1 : 0));
         a.push("pick\t" + uint(this.CurrentPickRefType));
         a.push("none\t" + int(this.PICK_TYPE_NONE));
         a.push("res\t" + int(this.PICK_TYPE_RESOURCE));
         a.push("flo\t" + int(this.PICK_TYPE_FLORA));
         a.push("fau\t" + int(this.PICK_TYPE_FAUNA));
         a.push("npc\t" + int(this.PICK_TYPE_NPC));
         a.push("mrk\t" + int(this.PICK_TYPE_MAP_MARKER));
         a.push("soc\t" + (this.bDoingSocialScan ? 1 : 0));
         a.push("bty\t" + (this.bPickHasBounty ? 1 : 0));
         a.push("bac\t" + (this.bPickBountyAccepted ? 1 : 0));
         var sel:int = -1;
         try { if(this.bDoingSocialScan && this.socialSpellList != null && this.socialSpellList.selectedEntry != null) { sel = int(this.socialSpellList.selectedEntry.uSpellIndex); } } catch(eS:Error) { sel = -1; }
         a.push("sel\t" + sel);
         var tunk:int = 0;
         try { tunk = int(TraitsIcon.TRAIT_UNKNOWN); } catch(eT:Error) { tunk = 0; }
         a.push("tunk\t" + tunk);
         var ra:int = 0;
         try { ra = this.ResourceArc_mc != null && this.ResourceArc_mc.visible ? 1 : 0; } catch(eR:Error) { ra = 0; }
         a.push("arc\t" + ra);
         a.push("flash\t" + this.hzsHostFlash);
         this.hzsHostFlash = 0;
         a.push("font\t" + this.hzsHostGameFont());
         a.push("md\t" + this.hzsHostSer(this.hzsHostMD));
         a.push("fd\t" + this.hzsHostSer(this.hzsHostFdPack()));
         a.push("pd\t" + this.hzsHostSer(this.hzsHostPdPack()));
         a.push("rd\t" + this.hzsHostSer(this.hzsHostRD));
         a.push("pa\t" + this.hzsHostSer(this.hzsHostPA));
         a.push("btn\t" + this.hzsHostSer(this.hzsHostButtons()));
         this.hzsHostHoldRead();
         a.push("hold\t" + (this.hzsHostHoldOk ? 1 : 0) + "," + this.hzsHostHoldA + "," + this.hzsHostHoldB + "," + this.hzsHostHoldC + "," + this.hzsHostHoldD + "," + this.hzsHostHoldX + "," + this.hzsHostHoldY);
         this.hzsHostCache = a.join("\n");
         this.hzsHostCacheRev = this.hzsHostRevN;
         return this.hzsHostCache;
      }
      private function hzsHostGameFont() : String
      {
         if(this.hzsHostGame != null) { return this.hzsHostGame; }
         var f:String = "$MAIN_Font";
         try { var t:TextField = this.range_mc.range_tf as TextField; if(t != null && t.getTextFormat().font) { f = String(t.getTextFormat().font); } } catch(e:Error) { }
         this.hzsHostGame = f;
         return f;
      }
      private function hzsHostButtons() : Object
      {
         var o:Object = {};
         for each(var n:String in HZS_BTNS) { o[n] = this.hzsHostBtn(n); }
         return o;
      }
      private function hzsHostBtn(n:String) : Object
      {
         var o:Object = {"vis":false,"en":false,"lab":"","key":"","font":null};
         var b:* = null;
         try { b = this.ButtonBar_mc[n]; } catch(e0:Error) { b = null; }
         if(b == null) { return o; }
         try { o.vis = Boolean(b.Visible); } catch(e1:Error) { try { o.vis = Boolean(b.visible); } catch(e2:Error) { } }
         try { o.en = Boolean(b.Enabled); } catch(e3:Error) { }
         var lt:TextField = this.hzsHostTf(b,["Label_mc","LabelInstance_mc","Label_tf"]);
         if(lt == null) { lt = this.hzsHostTf(b,["Label_mc","Label_tf"]); }
         if(lt != null && lt.text != null) { o.lab = lt.text.replace(/^\s+|\s+$/g,""); }
         var ct:TextField = this.hzsHostTf(b,["ConsoleButton_mc","ButtonInstance_mc","ConsoleButton_tf"]);
         if(ct == null) { ct = this.hzsHostTf(b,["ConsoleButton_mc","ConsoleButton_tf"]); }
         var pt:TextField = this.hzsHostTf(b,["PCButton_mc","ButtonInstance_mc","PCButton_tf"]);
         if(pt == null) { pt = this.hzsHostTf(b,["PCButton_mc","PCButton_tf"]); }
         var cs:String = ct != null && ct.text != null ? ct.text.replace(/^\s+|\s+$/g,"") : "";
         var ps:String = pt != null && pt.text != null ? pt.text.replace(/^\s+|\s+$/g,"") : "";
         if(cs.length > 0) { o.key = cs; try { o.font = ct.getTextFormat().font; } catch(e4:Error) { o.font = null; } }
         else if(ps.length > 0) { o.key = ps.toUpperCase(); }
         if(o.lab.length == 0 || o.key.length == 0) { o.vis = false; }
         return o;
      }
      private function hzsHostTf(b:*, path:Array) : TextField
      {
         var o:* = b;
         var i:int = 0;
         while(i < path.length)
         {
            if(o == null) { return null; }
            try { o = o[path[i]]; } catch(e:Error) { return null; }
            i++;
         }
         return o as TextField;
      }
      // Purpose: read the marker holder transform once. Marker percents stay on this movie.
      // Inputs: ScanMapMarkerHolder_mc. Outputs: cached matrix numbers. Author: Moragar. Last modified: 2026-12-23.
      private function hzsHostHoldRead() : void
      {
         this.hzsHostHoldOk = false;
         this.hzsHostHoldA = 1;
         this.hzsHostHoldB = 0;
         this.hzsHostHoldC = 0;
         this.hzsHostHoldD = 1;
         this.hzsHostHoldX = 0;
         this.hzsHostHoldY = 0;
         try
         {
            var hold:DisplayObject = this.ScanMapMarkerHolder_mc as DisplayObject;
            if(hold == null || hold.transform == null || hold.transform.concatenatedMatrix == null) { return; }
            var m:* = hold.transform.concatenatedMatrix;
            this.hzsHostHoldA = Number(m.a);
            this.hzsHostHoldB = Number(m.b);
            this.hzsHostHoldC = Number(m.c);
            this.hzsHostHoldD = Number(m.d);
            this.hzsHostHoldX = Number(m.tx);
            this.hzsHostHoldY = Number(m.ty);
            this.hzsHostHoldOk = true;
         }
         catch(e0:Error) { this.hzsHostHoldOk = false; }
      }
      // Purpose: cheap signature of the marker holder transform. A still holder does not bump.
      // Inputs: the holder matrix. Outputs: a short signature. Author: Moragar. Last modified: 2026-12-23.
      private function hzsHostHoldSig() : String
      {
         this.hzsHostHoldRead();
         if(!this.hzsHostHoldOk) { return ""; }
         return int(this.hzsHostHoldA * 1000) + "," + int(this.hzsHostHoldB * 1000) + "," + int(this.hzsHostHoldC * 1000) + "," + int(this.hzsHostHoldD * 1000) + "," + int(this.hzsHostHoldX) + "," + int(this.hzsHostHoldY);
      }
      private function hzsHostBtnSig() : String
      {
         var s:String = "";
         for each(var n:String in HZS_BTNS)
         {
            var b:Object = this.hzsHostBtn(n);
            s += (b.vis ? "1" : "0") + String(b.lab) + String(b.key) + ";";
         }
         return s;
      }
      // Purpose: serialize a bridge object for the HUD. Depth is capped so a cyclic game object cannot hang the frame.
      // Inputs: any value. Outputs: a tagged string. Author: Moragar. Last modified: 2026-12-20.
      private function hzsHostSer(v:*) : String
      {
         return this.hzsHostSerAt(v,0);
      }
      private function hzsHostSerAt(v:*, d:int) : String
      {
         if(v == null) { return "n"; }
         if(d > 6) { return "n"; }
         if(v is Array)
         {
            var a:Array = v as Array;
            var bits:Array = [];
            var i:int = 0;
            while(i < a.length) { bits.push(this.hzsHostSerAt(a[i],d + 1)); i++; }
            return "a[" + bits.join(",") + "]";
         }
         var t:String = typeof v;
         if(t == "boolean") { return v ? "b1" : "b0"; }
         if(t == "number") { return "d" + String(v); }
         if(t == "string") { return "s" + this.hzsHostEsc(String(v)); }
         if(t == "object")
         {
            var ks:Array = [];
            for(var k:String in v)
            {
               if(k == "aLegendaryMods") { continue; }
               ks.push(this.hzsHostEsc(k) + "=" + this.hzsHostSerAt(v[k],d + 1));
            }
            return "o{" + ks.join(";") + "}";
         }
         return "n";
      }
      private function hzsHostEsc(s:String) : String
      {
         if(s == null) { return ""; }
         return s.split("\\").join("\\\\").split("\n").join("\\n").split("\t").join("\\t").split(";").join("\\;").split("=").join("\\=").split(",").join("\\,").split("[").join("\\[").split("]").join("\\]").split("{").join("\\{").split("}").join("\\}");
      }
      // Purpose: rollover aim, world tag, RANGE pill, scan-info card, and person strip on the scanner movie.
      // HUDMenu can stall during a scan, so these hover pieces cannot wait for a HUD pack.
      // Inputs: live pick, rollover point, and the probed scanner face. Outputs: one hover layer on this movie.
      // Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostDrawHover() : void
      {
         if(this.stage == null) { return; }
         if(this.isMenuClosing === true)
         {
            if(this.hzsHoverL != null) { this.hzsHoverL.visible = false; }
            return;
         }
         if(this.hzsHoverL == null || this.hzsHoverL.parent !== this)
         {
            this.hzsHoverL = new Sprite();
            this.hzsHoverL.name = "hzsHostHover";
            this.hzsHoverL.mouseEnabled = false;
            this.hzsHoverL.mouseChildren = false;
            this.hzsHoverTag = this.hzsHostMkNew(this.hzsHoverL);
            this.hzsHoverRng = this.hzsHostMkNew(this.hzsHoverL);
            this.hzsHoverInfo = this.hzsHostMkNew(this.hzsHoverL);
            this.hzsHoverSoc = this.hzsHostMkNew(this.hzsHoverL);
            addChild(this.hzsHoverL);
            this.hzsHoverSig = "";
            this.hzsHoverRngSig = "";
         }
         if(!this.hzsHoverL.visible) { this.hzsHoverL.visible = true; }
         var sig:String = this.hzsHostHoverSig();
         if(sig != this.hzsHoverSig)
         {
            this.hzsHoverSig = sig;
            this.hzsHostPaintTag();
            this.hzsHostPaintInfo();
            this.hzsHostPaintSocial();
            this.hzsHostPaintLeader();
         }
         // A walk changes RANGE every meter. Tag, Info, and Social stay put unless their own signature changed.
         var rng:String = this.hzsHostRangeHoverSig();
         if(rng != this.hzsHoverRngSig)
         {
            this.hzsHoverRngSig = rng;
            this.hzsHostPaintRange();
         }
      }
      private function hzsHostHoverSig() : String
      {
         var pa:Object = this.hzsHostPA;
         var pd:Object = this.hzsHostPD;
         var s:String = (this.hzsAim ? "1" : "0") + "|" + (this.hzsHostShowTags ? "1" : "0") + "|" + (this.hzsHostShowInfo ? "1" : "0") + "|" + String(this.hzsHostAcc) + "|" + this.hzsHostFaceOf();
         s += "|" + uint(this.CurrentPickRefType) + "|" + (this.bDoingSocialScan ? "1" : "0") + "|" + (this.bPickHasBounty ? "1" : "0") + "|" + (this.bPickBountyAccepted ? "1" : "0");
         s += "|" + this.hzsHostInfoX + "," + this.hzsHostInfoY + "," + String(this.hzsHostInfoK) + "," + this.hzsHostSocX + "," + this.hzsHostSocY + "," + String(this.hzsHostSocK);
         s += "|" + this.hzsHostLabInfo + "|" + this.hzsHostLabBounty + "|" + this.hzsHostLabBountyOn + "|" + this.hzsHostLabSignal + "|" + this.hzsHostLabUndisc + "|" + this.hzsHostLabPerson + "|" + this.hzsHostLabSkills + "|" + this.hzsHostLabNoBounty + "|" + this.hzsHostLabNoSkill;
         s += "|" + this.hzsHostLabContra + "|" + this.hzsHostLabSteal + "|" + this.hzsHostLabTagged + "|" + this.hzsHostLabDead + "|" + this.hzsHostLabDiseased + "|" + this.hzsHostLabRare + "|" + this.hzsHostLabEpic + "|" + this.hzsHostLabLegend + "|" + this.hzsHostLabExotic;
         try { if(this.bDoingSocialScan && this.socialSpellList != null && this.socialSpellList.selectedEntry != null) { s += "|sel" + int(this.socialSpellList.selectedEntry.uSpellIndex); } } catch(eSel:Error) { }
         try { var bi:Object = this.hzsHostBtn("AButton_mc"); s += "|a" + (bi.vis ? "1" : "0") + (bi.en ? "1" : "0") + String(bi.key) + String(bi.lab); } catch(eA:Error) { }
         if(pa != null) { s += "|" + String(pa.uFormID) + "," + String(pa.uHandle) + "," + String(pa.uPickRefType) + "," + String(pa.sName) + "," + String(pa.bIsDiscovered) + "," + String(pa.uBountyAmount) + "," + String(pa.sTemperment) + "," + String(pa.sHarvestableString) + "," + String(pa.uRarity) + "," + String(pa.sBioscanType) + "," + String(pa.bIsAlive) + "," + String(pa.bIsContraband) + "," + String(pa.bIsStealing) + "," + String(pa.bIsTrackedForCrafting) + "," + String(pa.bIsDiseased); }
         if(pd != null) { s += "|" + String(pd.uFormID) + "," + String(pd.uHandle) + "," + String(pd.uPickRefType); }
         try
         {
            if(this.hzsHostMD != null && this.hzsHostMD.aSocialSpells is Array)
            {
               for each(var o:Object in this.hzsHostMD.aSocialSpells)
               {
                  if(o == null) { s += "|n"; continue; }
                  s += "|" + String(o.uSpellIndex) + "," + String(o.bVisible) + "," + String(o.uPercentSuccess) + "," + String(o.uDurationSecs) + "," + String(o.sName);
               }
            }
         }
         catch(eS:Error) { }
         return s;
      }
      // Purpose: RANGE pill signature. Distance is left out of the card signature so a walk does not rebuild the hover cards.
      // Inputs: aim, pick type, whole-meter distance, and the RANGE label. Outputs: a short signature.
      // Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostRangeHoverSig() : String
      {
         return (this.hzsAim ? "1" : "0") + "|" + uint(this.CurrentPickRefType) + "|" + String(this.hzsHostDistN) + "|" + this.hzsHostLabRange + "|" + this.hzsHostFaceOf() + "|" + String(this.hzsHostAcc);
      }
      private function hzsHostOnRoll(e:FromClientDataEvent) : void
      {
         try
         {
            if(e.data == null || e.data.fScreenX == undefined) { return; }
            var sx:Number = Number(e.data.fScreenX);
            var sy:Number = Number(e.data.fScreenY);
            if(isNaN(sx) || isNaN(sy) || (sx == 0 && sy == 0)) { return; }
            if(this.hzsRollHave && sx == this.hzsRollX && sy == this.hzsRollY) { return; }
            this.hzsRollX = sx;
            this.hzsRollY = sy;
            this.hzsRollHave = true;
            this.hzsRollFresh = true;
            this.hzsAimStale = false;
            this.hzsHostAimApply();
         }
         catch(x:Error) { }
      }
      private function hzsHostOnActAim(e:FromClientDataEvent) : void
      {
         try { this.hzsHostAimApply(); } catch(x:Error) { }
      }
      private function hzsHostAimFromPick(d:Object) : void
      {
         if(d == null) { return; }
         var px:Number = NaN;
         var py:Number = NaN;
         if(d.fScreenX != undefined) { px = Number(d.fScreenX); py = Number(d.fScreenY); }
         else if(d.fScreenXPct != undefined) { px = Number(d.fScreenXPct); py = Number(d.fScreenYPct); }
         else { return; }
         if(isNaN(px) || isNaN(py) || (px == 0 && py == 0)) { return; }
         this.hzsRollX = px;
         this.hzsRollY = py;
         this.hzsRollHave = true;
         this.hzsRollFresh = true;
         this.hzsAimStale = false;
         this.hzsHostAimApply();
      }
      private function hzsHostAimApply() : void
      {
         if(!this.hzsRollHave || this.hzsAimStale) { return; }
         var on:Boolean = this.hzsHostAimNear(this.hzsRollX,this.hzsRollY);
         if(!on) { on = this.hzsHostAimBody(this.hzsRollX,this.hzsRollY); }
         if(on == this.hzsAim) { return; }
         this.hzsAim = on;
         this.hzsHoverSig = "";
         this.hzsHoverRngSig = "";
      }
      private function hzsHostAimNear(sx:Number, sy:Number) : Boolean
      {
         if(isNaN(sx) || isNaN(sy) || (sx == 0 && sy == 0)) { return true; }
         var frac:Boolean = Math.abs(sx) <= 1.5 && Math.abs(sy) <= 1.5;
         var sw:Number = this.stage != null ? this.stage.stageWidth : 1920;
         var sh:Number = this.stage != null ? this.stage.stageHeight : 1080;
         var cx:Number = frac ? 0.5 : sw * 0.5;
         var cy:Number = frac ? 0.5 : sh * 0.5;
         var limX:Number = frac ? HZS_AIM_FRAC : sw * HZS_AIM_FRAC;
         var limY:Number = frac ? HZS_AIM_FRAC : sh * HZS_AIM_FRAC;
         return Math.abs(sx - cx) <= limX && Math.abs(sy - cy) <= limY;
      }
      private function hzsHostAimBody(sx:Number, sy:Number) : Boolean
      {
         if(uint(this.CurrentPickRefType) != uint(this.PICK_TYPE_NPC)) { return false; }
         var dist:Number = Number(this.hzsHostDistN);
         if(!(dist >= 0.5)) { return false; }
         var frac:Boolean = Math.abs(sx) <= 1.5 && Math.abs(sy) <= 1.5;
         var sw:Number = this.stage != null ? this.stage.stageWidth : 1920;
         var sh:Number = this.stage != null ? this.stage.stageHeight : 1080;
         var aspect:Number = sw / sh;
         if(!(aspect > 0.2)) { aspect = 16.0 / 9.0; }
         var tanHalfV:Number = HZS_AIM_TAN_HH / aspect;
         if(!(tanHalfV > 0)) { return false; }
         var lift:Number = 0.5 * Math.tan(Math.atan(HZS_AIM_HEAD / dist)) / tanHalfV;
         var cap:Number = 0.5 * Math.tan(Math.atan(HZS_AIM_HEAD / HZS_AIM_LIFT_NEAR)) / tanHalfV;
         if(lift > cap) { lift = cap; }
         if(!(lift > 0)) { return false; }
         if(!frac) { lift *= sh; }
         var cx:Number = frac ? 0.5 : sw * 0.5;
         var cy:Number = frac ? 0.5 : sh * 0.5;
         var limX:Number = frac ? HZS_AIM_FRAC : sw * HZS_AIM_FRAC;
         var limY:Number = frac ? HZS_AIM_FRAC : sh * HZS_AIM_FRAC;
         if(Math.abs(sx - cx) > limX) { return false; }
         if(cy > sy + lift + limY) { return false; }
         if(cy < (sy - lift) - limY) { return false; }
         return true;
      }
      private function hzsHostPickLive() : Boolean
      {
         var l:Object = this.hzsHostPD;
         var a:Object = this.hzsHostPA;
         if(l == null || a == null) { return true; }
         try
         {
            if(l.uPickRefType === undefined || l.uPickRefType === null) { return true; }
            return uint(l.uPickRefType) == uint(a.uPickRefType) && uint(l.uFormID) == uint(a.uFormID) && uint(l.uHandle) == uint(a.uHandle);
         }
         catch(e:Error) { }
         return true;
      }
      private function hzsHostTr(s:String) : String
      {
         if(s == null) { return ""; }
         var t:String = String(s);
         if(t.length == 0 || t.charCodeAt(0) != 36) { return t; }
         try
         {
            if(this.hzsHostTrTf == null) { this.hzsHostTrTf = new TextField(); }
            GlobalFunc.SetText(this.hzsHostTrTf,t);
            if(this.hzsHostTrTf.text != null && this.hzsHostTrTf.text.length > 0 && this.hzsHostTrTf.text.charCodeAt(0) != 36) { return this.hzsHostTrTf.text; }
         }
         catch(e:Error) { }
         return t;
      }
      // Purpose: localized world-tag flag text. The English key stays on the chip so color still matches the HUD.
      // Inputs: CONTRABAND, STEALING, TAGGED, DEAD, or DISEASED. Outputs: the style-synced label.
      // Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostFlagLab(fw:String) : String
      {
         if(fw == "CONTRABAND") { return this.hzsHostLabContra; }
         if(fw == "STEALING") { return this.hzsHostLabSteal; }
         if(fw == "TAGGED") { return this.hzsHostLabTagged; }
         if(fw == "DEAD") { return this.hzsHostLabDead; }
         if(fw == "DISEASED") { return this.hzsHostLabDiseased; }
         return fw;
      }
      // Purpose: Horizon HUD card chrome. Filled outer rounded rect in the ring color, then a filled inner
      // rounded rect in the card background. Scaleform can drop the right edge of a stroked drawRoundRect,
      // so the ring is a fill, not a stroke. Corner radius matches Planet / Bioscan / Signals (18) or the strip (14).
      // Inputs: sprite, size, corner radius, ring color and alpha, optional left accent stripe (-1 = none).
      // Outputs: one rounded card. Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostBox(p:Sprite, w:Number, h:Number, r:Number, col:uint, a:Number, stripe:int = -1) : void
      {
         var g:* = p.graphics;
         var ew:Number = r * 2;
         g.lineStyle();
         g.beginFill(col,a);
         g.drawRoundRect(0,0,w,h,ew,ew);
         g.endFill();
         g.beginFill(0x0B1218,0.82);
         g.drawRoundRect(1,1,w - 2,h - 2,Math.max(0,ew - 2),Math.max(0,ew - 2));
         g.endFill();
         if(stripe >= 0)
         {
            g.beginFill(uint(stripe),1);
            g.drawRoundRect(0,r * 0.9,3,h - r * 1.8,3,3);
            g.endFill();
         }
      }
      private function hzsHostNum(n:Number) : String
      {
         var s:String = String(int(Math.round(Math.abs(n))));
         var o:String = "";
         while(s.length > 3) { o = "," + s.substr(s.length - 3) + o; s = s.substr(0,s.length - 3); }
         return (n < 0 ? "-" : "") + s + o;
      }
      private function hzsHostDur(secs:int) : String
      {
         var h:int = int(secs / 3600);
         var m:int = int((secs % 3600) / 60);
         var s:int = secs % 60;
         var a:Array = [];
         if(h > 0) { a.push(String(h) + "h"); }
         if(m > 0) { a.push(String(m) + "m"); }
         if(s > 0) { a.push(String(s) + "s"); }
         return a.join(" ");
      }
      private function hzsHostRight(p:Sprite, s:String, x:Number, y:Number, size:Number, col:uint) : TextField
      {
         var tf:TextField = this.hzsHostLabel(p,s,0,y,size,col);
         tf.x = Math.round(x - tf.width);
         return tf;
      }
      // Purpose: place a hover card from the synced ScanInfo / ScanSocial anchors.
      // Default ScanInfo sits above the left Planet/Bioscan stack. A missing axis keeps that stacked default.
      // Inputs: sprite, card size, anchor strings, scale, and the default corner. Outputs: sprite x/y/scale.
      // Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostPlaceCard(p:Sprite, w:Number, h:Number, px:String, py:String, k:Number, defRight:Boolean) : void
      {
         var sw:Number = this.stage.stageWidth;
         var sh:Number = this.stage.stageHeight;
         var M:Number = this.hzsHostMargin;
         var ww:Number = w * k;
         var hh:Number = h * k;
         var x:Number = defRight ? sw - M - ww : M;
         // 999e0ba lifted ScanInfo by 220 so it clears the bottom-left Planet and Bioscan cards.
         var y:Number = defRight ? sh - M - hh : sh - M - hh - 220 * k;
         if(px != null && px != "-1" && px.length > 1)
         {
            var nx:Number = Number(px.substr(1));
            var ax:String = px.charAt(0);
            x = ax == "L" ? M + nx : (ax == "R" ? sw - M - nx - ww : sw * 0.5 - ww * 0.5 + nx);
         }
         if(py != null && py != "-1" && py.length > 1)
         {
            var ny:Number = Number(py.substr(1));
            var ay:String = py.charAt(0);
            y = ay == "T" ? M + ny : (ay == "B" ? sh - M - ny - hh : sh * 0.5 - hh * 0.5 + ny);
         }
         var x0:Number = M;
         var x1:Number = sw - M - ww;
         var y0:Number = M;
         var y1:Number = sh - M - hh;
         if(x1 >= x0) { x = Math.max(x0,Math.min(x1,x)); }
         if(y1 >= y0) { y = Math.max(y0,Math.min(y1,y)); }
         p.scaleX = p.scaleY = k;
         p.x = Math.round(x);
         p.y = Math.round(y);
      }
      private function hzsHostLabel(p:Sprite, s:String, x:Number, y:Number, size:Number, col:uint) : TextField
      {
         var tf:TextField = new TextField();
         tf.mouseEnabled = false;
         tf.selectable = false;
         tf.embedFonts = true;
         tf.autoSize = TextFieldAutoSize.LEFT;
         var fmt:TextFormat = new TextFormat(this.hzsHostFaceOf(),size,col);
         tf.defaultTextFormat = fmt;
         tf.text = s;
         tf.setTextFormat(fmt);
         tf.x = x;
         tf.y = y;
         p.addChild(tf);
         return tf;
      }
      private function hzsHostClearSpr(p:Sprite) : void
      {
         if(p == null) { return; }
         p.graphics.clear();
         while(p.numChildren > 0) { p.removeChildAt(0); }
         p.visible = false;
      }
      private function hzsHostPaintTag() : void
      {
         var p:Sprite = this.hzsHoverTag;
         this.hzsHostClearSpr(p);
         if(!this.hzsHostShowTags || this.hzsAim === false || !this.hzsHostPickLive()) { return; }
         var pa:Object = this.hzsHostPA;
         if(pa == null || uint(this.CurrentPickRefType) == uint(this.PICK_TYPE_NONE)) { return; }
         var nm:String = "";
         if(uint(this.CurrentPickRefType) == uint(this.PICK_TYPE_MAP_MARKER))
         {
            if(pa.bIsDiscovered === true && pa.PickRefDetailsA is Array)
            {
               for each(var ln:* in pa.PickRefDetailsA)
               {
                  var one:String = this.hzsHostTr(ln != null ? String(ln) : "");
                  if(one.length > 0 && one.charAt(0) != "$") { nm = one; break; }
               }
            }
            if(nm.length == 0) { nm = pa.bIsDiscovered === true ? this.hzsHostLabSignal : this.hzsHostLabUndisc; }
         }
         else { nm = pa.sName != null ? this.hzsHostTr(String(pa.sName)) : ""; }
         if(nm.length == 0) { return; }
         var k:Number = HZS_LRG ? 1.07 : 1;
         var t:uint = uint(this.CurrentPickRefType);
         var np:Boolean = t == uint(this.PICK_TYPE_NPC);
         var mk:Boolean = t == uint(this.PICK_TYPE_MAP_MARKER);
         var col:uint = this.hzsHostAcc;
         var tx:Number = 14;
         if(t == uint(this.PICK_TYPE_RESOURCE) && pa.sSymbol != null && String(pa.sSymbol).length > 0)
         {
            if(pa.uColor != undefined && uint(pa.uColor) > 0) { col = uint(pa.uColor); }
            this.hzsHostLabel(p,String(pa.sSymbol),29,18,14,col);
            tx = 58;
         }
         var sub:String = "";
         if(mk && pa.bIsDiscovered !== true) { sub = this.hzsHostLabUndisc; }
         else if(!mk && !np && pa.sBioscanType != null && String(pa.sBioscanType).length > 0)
         {
            sub = this.hzsHostTr("$" + String(pa.sBioscanType));
            if(pa.uScanTypeProgressPct != undefined && t != uint(this.PICK_TYPE_RESOURCE)) { sub += "  ·  " + int(pa.uScanTypeProgressPct) + "% " + this.hzsHostLabScanned; }
         }
         var tf:TextField = this.hzsHostLabel(p,nm,tx,sub.length > 0 ? 8 : 16,15,0xFFFFFF);
         var w:Number = Math.max(250,tf.width + tx + 16);
         if(sub.length > 0) { this.hzsHostLabel(p,sub,tx,30,13,0x96A6AE); }
         var h:Number = sub.length > 0 ? 56 : 52;
         this.hzsHostBox(p,w,h,14,col,100 / 255);
         if(t == uint(this.PICK_TYPE_RESOURCE) && pa.sSymbol != null && String(pa.sSymbol).length > 0)
         {
            p.graphics.beginFill(col,40 / 255);
            p.graphics.drawRoundRect(12,13,34,26,12,12);
            p.graphics.endFill();
         }
         var fx0:Number = 0;
         if(!mk && !np)
         {
            var flg:Array = [];
            if(pa.bIsContraband === true) { flg.push("CONTRABAND"); }
            else if(pa.bIsStealing === true) { flg.push("STEALING"); }
            if(pa.bIsTrackedForCrafting === true) { flg.push("TAGGED"); }
            if(t == uint(this.PICK_TYPE_FAUNA)) { if(pa.bIsAlive === false) { flg.push("DEAD"); } else if(pa.bIsDiseased === true) { flg.push("DISEASED"); } }
            var fi:int = 0;
            while(fi < flg.length)
            {
               var fw:String = String(flg[fi]);
               var fcol:uint = fw == "TAGGED" ? this.hzsHostAcc : (fw == "DEAD" ? 0x96A6AE : (fw == "DISEASED" ? 0xF2A93B : 0xFF5B5B));
               var ft:TextField = this.hzsHostLabel(p,this.hzsHostFlagLab(fw),fx0 + 12,-18,13,fcol);
               var fcw:Number = ft.width + 24;
               p.graphics.beginFill(fcol,46 / 255);
               p.graphics.drawRoundRect(fx0,-28,fcw,26,13,13);
               p.graphics.endFill();
               fx0 += fcw + 6;
               fi++;
            }
         }
         var cx:Number = this.stage.stageWidth * 0.5;
         var cy:Number = this.stage.stageHeight * 0.5;
         p.scaleX = p.scaleY = k;
         p.x = Math.round(Math.max(8,cx - 370 * k));
         p.y = Math.round(cy + 34 * k);
         p.visible = true;
      }
      private function hzsHostPaintRange() : void
      {
         var p:Sprite = this.hzsHoverRng;
         this.hzsHostClearSpr(p);
         if(this.hzsHostDistN <= 0 || uint(this.CurrentPickRefType) == uint(this.PICK_TYPE_NONE) || this.hzsAim === false) { return; }
         var txt:String = this.hzsHostLabRange + " " + this.hzsHostDistText(Number(this.hzsHostDistN)).toUpperCase();
         var tf:TextField = this.hzsHostLabel(p,txt,10,4,13,0xC4D2D9);
         var w:Number = tf.width + 20;
         this.hzsHostBox(p,w,24,14,0xFFFFFF,0.1);
         var k:Number = HZS_LRG ? 1.07 : 1;
         p.scaleX = p.scaleY = k;
         p.x = Math.round(this.stage.stageWidth * 0.5 - w * k / 2);
         p.y = Math.round(this.stage.stageHeight * 0.5 + 88 * k);
         p.visible = true;
      }
      private function hzsHostPaintInfo() : void
      {
         var p:Sprite = this.hzsHoverInfo;
         this.hzsHostClearSpr(p);
         if(!this.hzsHostShowInfo || this.hzsAim === false) { return; }
         var t:uint = uint(this.CurrentPickRefType);
         if(t != uint(this.PICK_TYPE_FLORA) && t != uint(this.PICK_TYPE_FAUNA)) { return; }
         var pa:Object = this.hzsHostPA;
         if(pa == null || pa.bIsDiscovered !== true) { return; }
         var y:Number = 12;
         var who:String = pa.sName != null ? this.hzsHostTr(String(pa.sName)) : "";
         if(who.length > 0) { this.hzsHostLabel(p,who,16,y,16,0xFFFFFF); y += 26; }
         this.hzsHostLabel(p,this.hzsHostLabInfo,16,y,13,this.hzsHostAcc); y += 22;
         var temp:String = pa.sTemperment != null ? this.hzsHostTr(String(pa.sTemperment)) : "";
         if(temp.length > 0 && temp.charAt(0) != "$")
         {
            this.hzsHostLabel(p,this.hzsHostLabTemp,16,y,12,0xC4D2D9); y += 16;
            this.hzsHostLabel(p,temp,16,y,15,0xFFFFFF); y += 22;
         }
         var rar:String = "";
         if(t == uint(this.PICK_TYPE_FLORA) && pa.uRarity != null)
         {
            var ri:int = int(pa.uRarity);
            if(ri == 1) { rar = this.hzsHostLabRare; }
            else if(ri == 2) { rar = this.hzsHostLabEpic; }
            else if(ri == 3) { rar = this.hzsHostLabLegend; }
            else if(ri == 4) { rar = this.hzsHostLabExotic; }
         }
         if(rar.length > 0)
         {
            this.hzsHostLabel(p,this.hzsHostLabRarity,16,y,12,0xC4D2D9); y += 16;
            this.hzsHostLabel(p,rar,16,y,15,0xFFFFFF); y += 22;
         }
         var lines:Array = [];
         var det:Array = pa.PickRefDetailsA as Array;
         if(det != null)
         {
            var i:int = 0;
            while(i < det.length && lines.length < 8)
            {
               var line:String = this.hzsHostTr(det[i] != null ? String(det[i]) : "");
               if(line.length > 0 && line.charAt(0) != "$" && line != temp && lines.indexOf(line) < 0) { lines.push(line); }
               i++;
            }
         }
         if(lines.length > 0)
         {
            this.hzsHostLabel(p,this.hzsHostLabRes,16,y,12,0xC4D2D9); y += 16;
            var li:int = 0;
            while(li < lines.length) { this.hzsHostLabel(p,String(lines[li]),16,y,14,0xFFFFFF); y += 18; li++; }
         }
         var rawHv:String = pa.sHarvestableString != null ? String(pa.sHarvestableString) : "";
         var hv:String = "";
         if(pa.bIsHarvestable === true || (rawHv.length > 0 && rawHv.charAt(0) != "$")) { hv = this.hzsHostTr(rawHv); }
         if(hv.length > 0 && hv.charAt(0) == "$") { hv = ""; }
         if(hv.length > 0 && (hv == temp || lines.indexOf(hv) >= 0)) { hv = ""; }
         if(hv.length > 0) { this.hzsHostLabel(p,this.hzsHostLabHarvest + "  " + hv,16,y,14,this.hzsHostAcc); y += 20; }
         if(temp.length == 0 && lines.length == 0 && hv.length == 0 && rar.length == 0) { return; }
         var h:Number = y + 10;
         this.hzsHostBox(p,340,h,18,0xFFFFFF,0.1,int(this.hzsHostAcc));
         this.hzsHostPlaceCard(p,340,h,this.hzsHostInfoX,this.hzsHostInfoY,this.hzsHostInfoK,false);
         p.visible = true;
      }
      private function hzsHostPaintSocial() : void
      {
         var p:Sprite = this.hzsHoverSoc;
         this.hzsHostClearSpr(p);
         if(this.hzsAim === false) { return; }
         if(!(this.bDoingSocialScan || uint(this.CurrentPickRefType) == uint(this.PICK_TYPE_NPC))) { return; }
         var w:Number = 400;
         var x0:Number = 20;
         var who:String = this.hzsHostPA != null && this.hzsHostPA.sName != null ? this.hzsHostTr(String(this.hzsHostPA.sName)) : "";
         var rows:Array = [];
         var selIdx:int = -1;
         try { if(this.bDoingSocialScan && this.socialSpellList != null && this.socialSpellList.selectedEntry != null) { selIdx = int(this.socialSpellList.selectedEntry.uSpellIndex); } } catch(eSel:Error) { selIdx = -1; }
         try
         {
            if(this.hzsHostMD != null && this.hzsHostMD.aSocialSpells is Array)
            {
               for each(var o:Object in this.hzsHostMD.aSocialSpells)
               {
                  if(o == null || o.bVisible !== true) { continue; }
                  rows.push([String(o.sName),int(o.uPercentSuccess),int(o.uDurationSecs),selIdx >= 0 && int(o.uSpellIndex) == selIdx ? 1 : 0]);
               }
            }
         }
         catch(eS:Error) { }
         var hasB:Boolean = this.bPickHasBounty === true;
         var settled:Boolean = this.hzsHostPA != null && uint(this.hzsHostPA.uPickRefType) == uint(this.CurrentPickRefType);
         if(rows.length == 0 && !hasB)
         {
            if(uint(this.CurrentPickRefType) == uint(this.PICK_TYPE_NPC) && settled && this.hzsHostPA.bIsAlive !== false)
            {
               var ny:Number = 12;
               if(who.length > 0) { this.hzsHostLabel(p,who,x0,ny,15,0xFFFFFF); ny += 24; }
               this.hzsHostLabel(p,this.hzsHostLabPerson,x0,ny,13,this.hzsHostAcc);
               this.hzsHostRight(p,this.hzsHostLabNoBounty + "  ·  " + this.hzsHostLabNoSkill,w - 18,ny,13,0xC4D2D9);
               var nh:Number = Math.max(52,ny + 28);
               this.hzsHostBox(p,w,nh,14,this.hzsHostAcc,100 / 255);
               this.hzsHostPlaceCard(p,w,nh,this.hzsHostSocX,this.hzsHostSocY,this.hzsHostSocK,true);
               p.visible = true;
            }
            return;
         }
         var y:Number = 12;
         if(who.length > 0) { this.hzsHostLabel(p,who,x0,y,15,0xFFFFFF); y += 26; }
         if(rows.length > 0)
         {
            this.hzsHostLabel(p,this.hzsHostLabSkills,x0,y,13,this.hzsHostAcc);
            this.hzsHostRight(p,String(rows.length),w - 18,y,13,0x96A6AE);
            y += 24;
            var ri:int = 0;
            while(ri < rows.length)
            {
               var r:Array = rows[ri] as Array;
               var sel:Boolean = int(r[3]) == 1;
               var pct:String = String(int(r[1])) + "%" + (int(r[2]) > 0 ? "  ·  " + this.hzsHostDur(int(r[2])) : "");
               this.hzsHostLabel(p,this.hzsHostTr(String(r[0])),x0 + 4,y,14,sel ? 0xFFFFFF : 0xC4D2D9);
               this.hzsHostRight(p,pct,w - 18,y,14,sel ? this.hzsHostAcc : 0x96A6AE);
               y += 28;
               ri++;
            }
         }
         if(hasB)
         {
            var amtN:Number = this.hzsHostPA != null ? Number(this.hzsHostPA.uBountyAmount) : NaN;
            var amt:String = isNaN(amtN) || amtN <= 0 ? "" : this.hzsHostNum(amtN) + " " + this.hzsHostUnitCr;
            if(this.bPickBountyAccepted === true)
            {
               this.hzsHostLabel(p,this.hzsHostLabBountyOn,x0,y,14,0xF2A93B);
               if(amt.length > 0) { this.hzsHostRight(p,amt,w - 18,y,15,0xF2A93B); }
            }
            else
            {
               var rx:Number = w - 18;
               var bi:Object = this.hzsHostBtn("AButton_mc");
               if(bi.vis === true && bi.en === true && String(bi.key).length > 0)
               {
                  var lt:TextField = this.hzsHostRight(p,String(bi.lab),w - 18,y,14,0xFFFFFF);
                  var kw:Number = Math.max(26,String(bi.key).length * 10 + 16);
                  var kx:Number = lt.x - 10 - kw;
                  p.graphics.beginFill(0xF2A93B,0.12);
                  p.graphics.drawRoundRect(kx,y - 4,kw,24,12,12);
                  p.graphics.endFill();
                  this.hzsHostLabel(p,String(bi.key),kx + 8,y,13,0xF2A93B);
                  rx = kx - 10;
               }
               var e:Number = this.hzsHostLabel(p,this.hzsHostLabBounty,x0,y,13,0xF2A93B).width + x0;
               if(amt.length > 0) { this.hzsHostLabel(p,amt,e + 12,y,17,0xF2A93B); }
            }
            y += 28;
         }
         var h:Number = y + 10;
         this.hzsHostBox(p,w,h,18,0xFFFFFF,0.1,hasB ? 0xF2A93B : int(this.hzsHostAcc));
         this.hzsHostPlaceCard(p,w,h,this.hzsHostSocX,this.hzsHostSocY,this.hzsHostSocK,true);
         p.visible = true;
      }
      // Purpose: leader from the MonocleMenu world tag to the reticle. HUDMenu does not draw this line.
      // Inputs: the visible hover tag. Outputs: one line on the hover layer.
      // Author: Moragar. Last modified: 2026-12-27.
      private function hzsHostPaintLeader() : void
      {
         if(this.hzsHoverL == null) { return; }
         this.hzsHoverL.graphics.clear();
         var tag:Sprite = this.hzsHoverTag;
         if(tag == null || !tag.visible) { return; }
         var k:Number = tag.scaleX;
         var x0:Number = tag.x + tag.width;
         var y0:Number = tag.y + 26 * k;
         var cx:Number = this.stage.stageWidth * 0.5;
         var cy:Number = this.stage.stageHeight * 0.5;
         this.hzsHoverL.graphics.lineStyle(1.4,this.hzsHostAcc,0.78,true);
         this.hzsHoverL.graphics.moveTo(x0 + 2,y0);
         this.hzsHoverL.graphics.lineTo(cx - 44 * k,cy + 18 * k);
         this.hzsHoverL.graphics.lineStyle();
      }
      // =================== end shared settings reader ===================
   }
}

