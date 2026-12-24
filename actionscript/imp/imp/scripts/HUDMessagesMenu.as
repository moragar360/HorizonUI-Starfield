package
{
   import HUD.QuestUpdateStates.QuestMessage;
   import Shared.AS3.Data.BSUIDataManager;
   import Shared.AS3.Data.FromClientDataEvent;
   import Shared.AS3.IMenu;
   import Shared.GlobalFunc;
   import flash.display.MovieClip;
   import flash.events.Event;
   import flash.geom.Point;
   import scaleform.gfx.Extensions;
   import flash.display.DisplayObject;
   import flash.display.DisplayObjectContainer;
   import flash.display.Shape;
   import flash.display.Sprite;
   import flash.events.IOErrorEvent;
   import flash.events.TimerEvent;
   import flash.geom.Rectangle;
   import flash.net.URLLoader;
   import flash.net.URLRequest;
   import flash.text.TextField;
   import flash.text.TextFieldAutoSize;
   import flash.text.TextFormat;
   import flash.utils.Timer;
   import flash.utils.getTimer;
   import flash.filters.GlowFilter;
   
   [Embed(source="/_assets/assets.swf", symbol="symbol266")]
   public class HUDMessagesMenu extends IMenu
   {
      
      public static const REMOVE_QUEST_UPDATE:String = "RemoveQuestUpdate";
      
      public var Messages_mc:Messages;
      
      public var QuestUpdate_mc:MovieClip;
      
      public var XPGroup_mc:XPGroup;
      
      public var BottomCenterGroup_mc:MovieClip;
      
      public var SkillChallengeFlyout_mc:SkillChallengeFlyout;
      
      public var Location_mc:LocationTextWidget;
      
      public var LevelUpHolder_mc:MovieClip;
      
      private var QuestUpdateDataA:Array = new Array();
      
      private var QuestUpdatesA:Array = new Array();
      
      private var StartingQuestUpdatePosition:Point = new Point(0,0);
      
      private var ShowingQuestObjectives:Boolean = false;
      
      private const MAX_NUMBER_OF_QUESTS:int = 8;
      
      private const TALL_ASPECT_RATIO:Number = 1.6;
      
      public function HUDMessagesMenu()
      {
         super();
      }
      
      override protected function onSetSafeRect() : void
      {
         GlobalFunc.LockToSafeRect(this.Messages_mc,"R",SafeX,SafeY,true);
         GlobalFunc.LockToSafeRect(this.BottomCenterGroup_mc,"BC",SafeX,SafeY);
         GlobalFunc.LockToSafeRect(this.XPGroup_mc,"CC",SafeX,SafeY);
         GlobalFunc.LockToSafeRect(this.Location_mc,"CC",SafeX,SafeY);
         GlobalFunc.LockToSafeRect(this.LevelUpHolder_mc,"TC",SafeX,SafeY);
         var _loc1_:int = 0;
         while(_loc1_ < this.QuestUpdatesA.length)
         {
            GlobalFunc.LockToSafeRect(this.QuestUpdatesA[_loc1_],"L",SafeX,SafeY);
            _loc1_++;
         }
         Extensions.enabled = true;
         var _loc2_:Number = Extensions.visibleRect.width / Extensions.visibleRect.height;
         this.BottomCenterGroup_mc.SubtitleText_mc.tallAspectRatio = GlobalFunc.CloseToNumber(_loc2_,this.TALL_ASPECT_RATIO);
      }
      
      override public function onAddedToStage() : void
      {
         super.onAddedToStage();
         this.StartingQuestUpdatePosition.x = this.QuestUpdate_mc.x;
         this.StartingQuestUpdatePosition.y = this.QuestUpdate_mc.y;
         (this as MovieClip).removeChild(this.QuestUpdate_mc);
         this.QuestUpdate_mc = null;
         BSUIDataManager.Subscribe("HudModeData",function(param1:FromClientDataEvent):*
         {
            if(param1.data.ModeVisibilityA.length == HUDUtils.MODE_COUNT)
            {
               SetActiveQuestUpdateVisiblity(param1.data.ModeVisibilityA[HUDUtils.QUEST_UPDATES].bVisible);
               Messages_mc.visible = !param1.data.bDisableHUDMessagesForVideo && Boolean(param1.data.ModeVisibilityA[HUDUtils.MESSAGES].bVisible);
               XPGroup_mc.adjustVertically = param1.data.ModeVisibilityA[HUDUtils.XP_GROUP_ADJUST_VERTICALLY].bVisible;
               XPGroup_mc.SetVisible(param1.data.ModeVisibilityA[HUDUtils.XP_GROUP].bVisible);
               BottomCenterGroup_mc.SubtitleText_mc.adjustVertically = param1.data.ModeVisibilityA[HUDUtils.BOTTOM_CENTER_GROUP_ADJUST_VERTICALLY].bVisible;
               BottomCenterGroup_mc.visible = param1.data.ModeVisibilityA[HUDUtils.BOTTOM_CENTER_GROUP].bVisible;
               Location_mc.SetVisible(param1.data.ModeVisibilityA[HUDUtils.LOCATION].bVisible);
               LevelUpHolder_mc.visible = param1.data.ModeVisibilityA[HUDUtils.LEVEL_UP_PROMPT].bVisible;
            }
         });
         BSUIDataManager.Subscribe("QuestUpdateData",function(param1:FromClientDataEvent):*
         {
            var _loc2_:int = 0;
            var _loc3_:Boolean = false;
            var _loc4_:int = 0;
            if(param1.data.QuestUpdatesA.length > 0)
            {
               QuestUpdateDataA = QuestUpdateDataA.concat(param1.data.QuestUpdatesA);
               _loc2_ = 0;
               while(_loc2_ < param1.data.QuestUpdatesA.length)
               {
                  if(param1.data.QuestUpdatesA[_loc2_].uType == QuestMessage.QUEST_SET_ACTIVE || param1.data.QuestUpdatesA[_loc2_].uType == QuestMessage.QUEST_SET_INACTIVE)
                  {
                     _loc3_ = param1.data.QuestUpdatesA[_loc2_].uType == QuestMessage.QUEST_SET_ACTIVE;
                     _loc4_ = 0;
                     while(_loc4_ < QuestUpdateDataA.length)
                     {
                        if(QuestUpdateDataA[_loc4_].uQuestID == param1.data.QuestUpdatesA[_loc2_].uQuestID)
                        {
                           if(QuestUpdateDataA[_loc4_].uType == QuestMessage.QUEST_SET_ACTIVE && !_loc3_ || QuestUpdateDataA[_loc4_].uType == QuestMessage.QUEST_SET_INACTIVE && _loc3_)
                           {
                              QuestUpdateDataA.splice(_loc4_,1);
                           }
                           else if(QuestUpdateDataA[_loc4_].uType == QuestMessage.QUEST_SET_ACTIVE && HasAlwaysUpQuest(QuestUpdateDataA[_loc4_]))
                           {
                              QuestUpdateDataA.splice(_loc4_,1);
                           }
                           else
                           {
                              QuestUpdateDataA[_loc4_].bActiveQuest = _loc3_;
                              QuestUpdateDataA[_loc4_].bAlwaysUp = _loc3_;
                           }
                        }
                        _loc4_++;
                     }
                  }
                  _loc2_++;
               }
               addEventListener(Event.ENTER_FRAME,showQuestUpdates);
            }
         });
         BSUIDataManager.Subscribe("HUDOpacityData",function(param1:FromClientDataEvent):*
         {
            var _loc3_:MovieClip = null;
            var _loc2_:int = 0;
            while(_loc2_ < numChildren)
            {
               _loc3_ = getChildAt(_loc2_) as MovieClip;
               if(_loc3_)
               {
                  _loc3_.alpha = param1.data.fHUDOpacity;
               }
               _loc2_++;
            }
         });
         BSUIDataManager.Subscribe("FireForgetEventData",function(param1:FromClientDataEvent):*
         {
            if(GlobalFunc.HasFireForgetEvent(param1.data,"MonocleMenu_Opened") || GlobalFunc.HasFireForgetEvent(param1.data,"ShipHud_OnMonocleToggle_Opened"))
            {
               UpdateQuestUpdateObjectiveLists(true);
            }
            else if(GlobalFunc.HasFireForgetEvent(param1.data,"MonocleMenu_Closed") || GlobalFunc.HasFireForgetEvent(param1.data,"ShipHud_OnMonocleToggle_Closed"))
            {
               UpdateQuestUpdateObjectiveLists(false);
            }
         });
         try { this.hzcInit(); } catch(hzcErr:Error) { }
      }
      
      private function IsBlockingQuestUpdateShown() : Boolean
      {
         var _loc1_:* = false;
         var _loc2_:int = 0;
         while(_loc2_ < this.QuestUpdatesA.length)
         {
            if(!this.QuestUpdatesA[_loc2_].CanShowQuestUpdate())
            {
               _loc1_ = true;
               break;
            }
            _loc2_++;
         }
         return _loc1_;
      }
      
      private function HasAlwaysUpQuest(param1:Object) : Boolean
      {
         var _loc2_:* = false;
         var _loc3_:int = 0;
         while(_loc3_ < this.QuestUpdatesA.length)
         {
            if(Boolean(this.QuestUpdatesA[_loc3_].IsShowingThisQuest(param1)) && Boolean(this.QuestUpdatesA[_loc3_].IsAlwaysUp()))
            {
               _loc2_ = true;
               break;
            }
            _loc3_++;
         }
         return _loc2_;
      }
      
      public function showQuestUpdates(param1:Event) : void
      {
         var _loc7_:Object = null;
         var _loc8_:Boolean = false;
         var _loc9_:MovieClip = null;
         var _loc10_:String = null;
         var _loc11_:MovieClip = null;
         var _loc2_:Array = new Array();
         var _loc3_:Boolean = false;
         var _loc4_:int = 0;
         var _loc5_:QuestUpdate = null;
         var _loc6_:Boolean = false;
         for each(_loc7_ in this.QuestUpdateDataA)
         {
            if(_loc7_.uType != QuestMessage.QUEST_SET_INACTIVE && _loc7_.uType != QuestMessage.QUEST_EXPERIENCE_AWARDED)
            {
               if(_loc6_ || this.IsBlockingQuestUpdateShown())
               {
                  _loc6_ = true;
                  _loc2_.push(_loc7_);
                  continue;
               }
            }
            switch(_loc7_.uType)
            {
               case QuestMessage.QUEST_SET_ACTIVE:
               case QuestMessage.QUEST_ADDED:
               case QuestMessage.QUEST_COMPLETED:
               case QuestMessage.QUEST_FAILED:
               case QuestMessage.OBJECTIVE_ADDED:
               case QuestMessage.OBJECTIVE_COMPLETED:
               case QuestMessage.OBJECTIVE_FAILED:
               case QuestMessage.OBJECTIVE_DORMANT:
               case QuestMessage.OBJECTIVE_MOVE_TO_TOP:
                  _loc8_ = true;
                  _loc5_ = this.FindQuestUpdate(_loc7_);
                  if(_loc5_ != null)
                  {
                     if(_loc5_.CanShowQuestUpdate())
                     {
                        if(_loc7_.uType != QuestMessage.QUEST_ADDED)
                        {
                           this.hzcShowQuest(_loc5_,_loc7_);
                           if(this.CanShowMissionActiveWidget(_loc7_))
                           {
                              _loc5_.ShowMissionActiveButton();
                           }
                        }
                        _loc8_ = false;
                     }
                  }
                  else
                  {
                     _loc8_ = false;
                     if(this.QuestUpdatesA.length < this.MAX_NUMBER_OF_QUESTS)
                     {
                        _loc9_ = new QuestUpdate(stage,_loc7_.bActiveQuest == null || _loc7_.bActiveQuest == false);
                        _loc9_.addEventListener(REMOVE_QUEST_UPDATE,this.OnRemoveQuestUpdateEvent);
                        _loc9_.addEventListener(QuestUpdate.UPDATE_QUEST_UPDATE_POSITION,this.UpdatePositions);
                        _loc9_.ChangeObjectiveListVisibility(this.ShowingQuestObjectives);
                        this.addChild(_loc9_);
                        _loc10_ = _loc7_.strQuestName + "_" + _loc7_.uDisplayedQuestID + "_" + _loc9_.name;
                        _loc9_.name = _loc10_;
                        _loc11_ = this.QuestUpdatesA.length > 0 ? this.QuestUpdatesA[this.QuestUpdatesA.length - 1] : null;
                        this.QuestUpdatesA.push(_loc9_);
                        if(_loc11_)
                        {
                           _loc9_.x = _loc11_.x;
                           _loc9_.y = _loc11_.y + _loc11_.GetVisibleHeight();
                        }
                        else
                        {
                           _loc9_.x = this.StartingQuestUpdatePosition.x;
                           _loc9_.y = this.StartingQuestUpdatePosition.y;
                        }
                        GlobalFunc.LockToSafeRect(_loc9_,"L",SafeX,SafeY);
                        this.hzcShowQuest(_loc9_ as QuestUpdate,_loc7_);
                        if(this.CanShowMissionActiveWidget(_loc7_))
                        {
                           (_loc9_ as QuestUpdate).ShowMissionActiveButton();
                        }
                     }
                  }
                  if(_loc8_)
                  {
                     _loc2_.push(_loc7_);
                  }
                  break;
               case QuestMessage.QUEST_SET_INACTIVE:
                  _loc5_ = this.FindQuestUpdate(_loc7_);
                  if(_loc5_ != null)
                  {
                     if(_loc5_.CanShowQuestUpdate())
                     {
                        this.hzcShowQuest(_loc5_,_loc7_);
                     }
                     else if(_loc5_.IsShowingActiveQuest())
                     {
                        _loc2_.push(_loc7_);
                     }
                  }
                  break;
               case QuestMessage.QUEST_EXPERIENCE_AWARDED:
                  _loc5_ = this.FindQuestUpdate(_loc7_);
                  if(_loc5_ != null)
                  {
                     this.hzcShowQuest(_loc5_,_loc7_);
                  }
                  else
                  {
                     _loc2_.push(_loc7_);
                  }
                  break;
               case QuestMessage.HDT_QUEST_TEXT_UPDATED:
                  if(_loc7_.bActiveQuest)
                  {
                     _loc5_ = this.FindQuestUpdate(_loc7_);
                     if(_loc5_ != null)
                     {
                        this.hzcShowQuest(_loc5_,_loc7_);
                     }
                     else
                     {
                        _loc2_.push(_loc7_);
                     }
                  }
                  break;
               case QuestMessage.QUEST_TIMER_UPDATED:
                  _loc5_ = this.FindQuestUpdate(_loc7_);
                  if(_loc5_ != null)
                  {
                     if(_loc5_.CanShowQuestUpdate())
                     {
                        _loc5_.UpdateQuestTimer(_loc7_);
                     }
                     else
                     {
                        _loc2_.push(_loc7_);
                     }
                  }
                  break;
               case QuestMessage.QUEST_REJECTED:
                  _loc5_ = this.FindQuestUpdate(_loc7_);
                  if(_loc5_ != null)
                  {
                     this.RemoveQuestUpdate(_loc5_);
                  }
            }
         }
         this.QuestUpdateDataA.splice(0,this.QuestUpdateDataA.length);
         this.QuestUpdateDataA = this.QuestUpdateDataA.concat(_loc2_);
         if(this.QuestUpdateDataA.length == 0)
         {
            removeEventListener(Event.ENTER_FRAME,this.showQuestUpdates);
         }
      }
      
      private function SetActiveQuestUpdateVisiblity(param1:Boolean) : *
      {
         var _loc2_:int = 0;
         while(_loc2_ < this.QuestUpdatesA.length)
         {
            if(this.QuestUpdatesA[_loc2_].IsShowingActiveQuest())
            {
               this.QuestUpdatesA[_loc2_].visible = param1;
            }
            _loc2_++;
         }
      }
      
      private function FindQuestUpdate(param1:Object) : QuestUpdate
      {
         var _loc2_:QuestUpdate = null;
         var _loc3_:int = 0;
         while(_loc3_ < this.QuestUpdatesA.length)
         {
            if(this.QuestUpdatesA[_loc3_].IsShowingThisQuest(param1))
            {
               _loc2_ = this.QuestUpdatesA[_loc3_];
               break;
            }
            _loc3_++;
         }
         return _loc2_;
      }
      
      private function CanShowMissionActiveWidget(param1:Object) : Boolean
      {
         if(param1.bActiveQuest)
         {
            return false;
         }
         if(param1.uType != QuestMessage.QUEST_ADDED && (param1.uType != QuestMessage.OBJECTIVE_ADDED || !param1.bIsMiscQuest))
         {
            return false;
         }
         var _loc2_:Boolean = false;
         var _loc3_:int = 0;
         while(_loc3_ < this.QuestUpdatesA.length && !_loc2_)
         {
            if(this.QuestUpdatesA[_loc3_].IsShowingInputButton())
            {
               _loc2_ = true;
            }
            _loc3_++;
         }
         return !_loc2_;
      }
      
      private function OnRemoveQuestUpdateEvent(param1:Event) : *
      {
         var _loc2_:MovieClip = param1.target as MovieClip;
         this.RemoveQuestUpdate(_loc2_);
      }
      
      private function UpdateQuestUpdateObjectiveLists(param1:Boolean) : *
      {
         this.ShowingQuestObjectives = param1;
         var _loc2_:int = 0;
         while(_loc2_ < this.QuestUpdatesA.length)
         {
            this.QuestUpdatesA[_loc2_].ChangeObjectiveListVisibility(this.ShowingQuestObjectives);
            _loc2_++;
         }
         if(param1)
         {
            this.UpdatePositions();
         }
      }
      
      private function UpdatePositions() : *
      {
         var _loc2_:int = 0;
         var _loc3_:Point = null;
         var _loc1_:int = 0;
         while(_loc1_ < this.QuestUpdatesA.length)
         {
            if(_loc1_ > 0)
            {
               _loc2_ = _loc1_ - 1;
               _loc3_ = new Point(this.QuestUpdatesA[_loc2_].x,this.QuestUpdatesA[_loc2_].y);
               this.QuestUpdatesA[_loc1_].x = this.QuestUpdatesA[_loc2_].x;
               this.QuestUpdatesA[_loc1_].y = this.QuestUpdatesA[_loc2_].y + this.QuestUpdatesA[_loc2_].GetVisibleHeight();
               GlobalFunc.LockToSafeRect(this.QuestUpdatesA[_loc1_],"L",SafeX,SafeY);
            }
            _loc1_++;
         }
      }
      
      private function RemoveQuestUpdate(param1:MovieClip) : *
      {
         var _loc4_:int = 0;
         var _loc5_:Point = null;
         var _loc6_:Point = null;
         var _loc7_:Point = null;
         var _loc2_:int = -1;
         var _loc3_:int = 0;
         while(_loc3_ < this.QuestUpdatesA.length)
         {
            if(this.QuestUpdatesA[_loc3_] == param1)
            {
               _loc2_ = _loc3_;
               break;
            }
            _loc3_++;
         }
         if(_loc2_ != -1)
         {
            _loc4_ = _loc2_ + 1;
            _loc5_ = this.StartingQuestUpdatePosition;
            if(_loc4_ - 2 >= 0)
            {
               _loc5_ = new Point(this.QuestUpdatesA[_loc4_ - 2].x,this.QuestUpdatesA[_loc4_ - 2].y + this.QuestUpdatesA[_loc4_ - 2].GetVisibleHeight());
            }
            while(_loc4_ < this.QuestUpdatesA.length)
            {
               _loc6_ = new Point(this.QuestUpdatesA[_loc4_].x,this.QuestUpdatesA[_loc4_].y);
               this.QuestUpdatesA[_loc4_].x = _loc5_.x;
               this.QuestUpdatesA[_loc4_].y = _loc5_.y;
               GlobalFunc.LockToSafeRect(this.QuestUpdatesA[_loc4_],"L",SafeX,SafeY);
               _loc7_ = new Point(this.QuestUpdatesA[_loc4_].x,this.QuestUpdatesA[_loc4_].y);
               _loc5_ = new Point(_loc7_.x,_loc7_.y);
               _loc5_.y += this.QuestUpdatesA[_loc4_].GetVisibleHeight();
               this.QuestUpdatesA[_loc4_].x = _loc6_.x;
               this.QuestUpdatesA[_loc4_].y = _loc6_.y;
               this.QuestUpdatesA[_loc4_].TranslateToNewPosition(_loc7_);
               _loc4_++;
            }
            this.QuestUpdatesA.splice(_loc2_,1);
         }
         (this as MovieClip).removeChild(param1);
      }
      
      public function ProcessUserEvent(param1:String, param2:Boolean) : Boolean
      {
         var _loc3_:Boolean = false;
         var _loc4_:int = 0;
         while(_loc4_ < this.QuestUpdatesA.length)
         {
            if(this.QuestUpdatesA[_loc4_].IsShowingInputButton())
            {
               _loc3_ = Boolean(this.QuestUpdatesA[_loc4_].ProcessUserEvent(param1,param2));
            }
            _loc4_++;
         }
         if(!_loc3_ && Boolean(this.LevelUpHolder_mc.LevelUpWidget_mc.shown))
         {
            _loc3_ = Boolean(this.LevelUpHolder_mc.LevelUpWidget_mc.ProcessUserEvent(param1,param2));
         }
         return _loc3_;
      }
      
      override protected function OnControlMapChanged(param1:Object) : void
      {
         super.OnControlMapChanged(param1);
         var _loc2_:int = 0;
         while(_loc2_ < this.QuestUpdatesA.length)
         {
            this.QuestUpdatesA[_loc2_].SetPlatform(this.uiController);
            _loc2_++;
         }
      }

      // ===================== Horizon UI Comms (HUD Messages) v0.42.0 =====================
      // v0.42.0 r2: companion reaction card ([Comms] ReactionCard=1). The game's HUD message "<Name> liked that." (also loved /
      // disliked / hated, and the present tense loves / likes / dislikes / hates) is drawn as a Horizon card in the same
      // spot: a pill with a chevron tile (2 up loved, 1 up liked, 1 down disliked, 2 down hated), the name in the speaker color, the reaction in its
      // color (teal / green / amber / red). The game's line (HUDMessageItem.Internal_mc) stays in the list. Its alpha
      // is set to 0 only after a Horizon card for that line has been drawn. It is never removed.
      // v0.42.0.9: the DLL classifies the line (kind, subtype, name, value, raw text). This movie does not parse it.
      // Medical, crew, unavailable, and Kid Stuff use the same card slot. XP, skills, and quests are not touched here.
      // 0.44.1 round 4: the game's tutorial / help tip (TutorialTip, "TutorialTips" data) is a Horizon card ([Comms] TutorialCard).
      // v0.42.0.11: crime and generic credit cards use the same slot. Every Horizon card is a child of hzcRxLayer,
      // which F11 ARRANGE CARDS names HUD Messages. The vanilla fade is still it.alpha * Internal_mc.alpha * Messages_mc.alpha.
      // v0.42.0.7: HUDMessageData is the primary path. A value replayed during Subscribe is ignored, and the skip
      // flag is cleared when Subscribe returns so the first real message is kept. The DLL calls hzcCardPush. hzcRxPush remains.
      // The two paths pair in order, so the same text from both paths is one card and N reactions are N cards.
      // A DLL note that arrives after its linked line has left still pairs inside the 3 s window and does not open another card.
      // A card that links to a vanilla line stays up until that line leaves the list. A card that never links
      // lasts 4 s of time while Messages_mc is visible, so a line held through a conversation is still carded.
      // v0.40.1: the scan state also ends when the HUD's bottom-center group goes from shown to hidden.
      // v0.40: quest popups / the mission toast stay hidden for the whole scan (no 30 s cap); the scan state is cleared by
      // the scanner's close event or a frame gap over 1 s while scanning (a load). HideQuestPopupsWhileScanning defaults to 1.
      // v0.39: no behavior change
      // v0.38: no behavior change (American spelling in comments)
      // v0.37: settings come from HorizonUI.default.ini with HorizonUI.user.ini laid over it (legacy HorizonUI.ini when
      // there is no default file), read by the shared helper below (hzc37IniRead) - the same code as the HUD and the
      // dialogue movie. The poll / event re-reads stay, so F11 SAVE, preset APPLY / UNDO and RESTORE reach this movie
      // the same way a saved HorizonUI.ini did before (a changed merged text is re-applied).
      // v0.34: smaller default subtitle card (base text 27 -> 24, padding trimmed; SubSize range 0.70 - 1.80 keeps the old
      // largest size reachable), SubFont / FontFace 3 = the game's semibold face (run-time name, never bundled), and
      // [Comms] MissionToastScale (-1 = follow [Style] HudScale, else 0.60 - 1.60) for the mission toast.
      // ORIGINAL CODE (Horizon UI). Added as members of the vanilla HUDMessagesMenu class by apply_comms_hooks.ps1, with ONE
      // call in onAddedToStage. Everything else hooks in from outside: own BSUIDataManager subscriptions (registered after the
      // vanilla ones, so they run after them), Event.ADDED for new quest popups. A mission toast hides the quest banner's
      // art with alpha, visible, and a zero color transform, so a fade-in that writes alpha back stays hidden.
      // The game draws that banner inside ShowQuestUpdate, often when a conversation ends, and that call
      // undoes a mute that ran when the clip was added. The method is sealed, so the five typed calls
      // in this movie go through hzcShowQuest, which hides the art when the call returns.
      // Those calls sit outside the splice markers. Re-applying the splice keeps them.
      // One exit frame then covers the button show on that same frame, and the listener is removed.
      // The hold button is not one of those clips.
      // With [Comms] Subtitles=0, MissionToast=0, both [Scanner] keys 0 and XpToast=0 nothing vanilla is changed.
      // v0.33: subtitle text size never changes (SubMaxLines widens, then grows the card); SubOffsetX/Y apply on top
      // of the ARRANGE position too.
      // v0.32: mission toast (replaces the vanilla quest-update banner, which gets alpha 0), SubTextColor, SubCard,
      // SubOffsetX, card borders as a stroke on a fresh Shape (fixes the wedge), layout from the stored card size, and the
      // ini is re-applied whenever the file text changes (not only on a new HzRev) so ARRANGE positions always arrive.
      private static const HZC_LRG:Boolean = false;
      private static const HZC_ACC:Array = [0x3FD0E0,0x4FD1B8,0xF2B45F,0xB59CF2,0xA8E86F,0xE8F2F5,0xF2839F,0xF28A4F,0x6FB0F2,0xE8C547,0x9FF2D0,0x3E6478,0x1E4A8C];
      private static const HZC_STR:Object = {"SpeakerHex":1,"SubTextHex":1,"AccentHex":1,"SubtitleX":1,"SubtitleY":1,"SpeakerX":1,"SpeakerY":1,"MissionToastX":1,"MissionToastY":1,"HudMessagesX":1,"HudMessagesY":1,"Font":1};
      private static const HZC_SEMI:String = "$NB_Grotesk_Semibold";   // the game's own semibold face (run-time name only)
      // ---- generated font coverage (tools/build_font_coverage.js) ----
      private static const HZ_FONT_COVER:Object = {"en":31,"de":31,"fr":31,"it":31,"es":31,"es-mx":31,"ja":31,"pl":31,"pt-br":31,"zh-cn":31};
      // ---- end generated font coverage ----
      private static const HZ_FONT_FALLBACK:Array = ["Saira","Titillium","Exo2","HorizonStellar"];
      private var hzcFontLive:String = "Exo2";
      private static const HZC_EDGE:Number = 0.10;          // card edge: white @ .10, 1 px stroke
      // Same glyph map as the HUD's HZ_T19_PADK (GlobalFunc.NameToTextMap). An unknown glyph is not a key.
      private static const HZC_PADK:Object = {
         "A":"A","B":"B","C":"X","D":"Y","E":"VIEW","O":"MENU","G":"LB","L":"RB","I":"LT","N":"RT","Y":"LT","X":"RT",
         "F":"LS","H":"LS","K":"RS","M":"RS","1":"LB+RB","J":"LT+RT",
         "a":"A","d":"B","c":"X","b":"Y","z":"VIEW","p":"MENU","g":"LB","m":"RB","j":"LT","o":"RT","y":"LT","x":"RT",
         "i":"LS","f":"LS","n":"RS","l":"RS","h":"LB+RB","k":"LT+RT",
         "T":"LEFT","U":"RIGHT","V":"DOWN","W":"UP","t":"LEFT","u":"RIGHT","v":"DOWN","w":"UP","q":"D-PAD","r":"D-PAD","s":"D-PAD"
      };
      private static const HZC_TXT:uint = 0xE8F0F5;         // default subtitle text (off-white)
      private static const HZC_GRN:uint = 0x5EE3A1;
      private static const HZC_RED:uint = 0xFF5B5B;
      private static const HZC_TST_HEAD:Array = ["MISSION UPDATED","NEW MISSION","OBJECTIVE COMPLETE","MISSION COMPLETE","MISSION FAILED"];
      private static const HZC_TST_PRIO:Array = [1,3,2,4,5];   // merging two updates of one quest keeps the stronger state
      private var hzcCfg:Object = {"ReactionCard":1,"GameCardTitle":0,"TutorialCard":1,"Subtitles":1,"SubAutoPause":1,"SubSize":1,"SubWidth":50,"SubBgOpacity":0.7,"SubPosition":0,"SubOffsetY":0,"SubAlign":0,"ShowSpeaker":1,"SpeakerColor":-1,"SpeakerHex":"","SpeakerCard":1,"KeepInDialogue":1,"FixedInDialogue":1,"SubMaxLines":3,"SubFont":-1,"Dialogue":1,"DlgAutoPause":1,"HideQuestPopupsWhileScanning":1,"DimTraitPopupDuringBioscan":0,"TraitPopupDim":0.4,"XpToast":0,"FontFace":1,"Font":"Exo2","AccentColor":0,"AccentHex":"","TextScale":1,"ScreenHeight":0,"Margin":40,"SubtitleX":"-1","SubtitleY":"-1","SpeakerX":"-1","SpeakerY":"-1","SubTextColor":-1,"SubTextHex":"","SubCard":1,"SubOffsetX":0,"MissionToast":1,"MissionToastTime":5,"MissionToastMax":3,"MissionToastSound":1,"MissionToastScale":-1,"HudScale":1,"MissionToastX":"-1","MissionToastY":"-1","HudMessagesX":"-1","HudMessagesY":"-1","CardOpacity":1,"CardBgOpacity":92,"Compact":0,"HzRev":0};
      private var hzcIniState:int = 0;       // 0 loading, 1 read, 2 missing / unreadable (defaults)
      private var hzcSubBg:Shape = null;     // card art: a fresh Shape per draw (no stale path can survive)
      private var hzcSpkBg:Shape = null;
      private var hzcSubW:Number = 0;        // card size as drawn (layout uses these, never .width / .height)
      private var hzcSubH:Number = 0;
      private var hzcSpkW:Number = 0;
      private var hzcSpkH:Number = 0;
      private var hzcTstLayer:Sprite = null;
      private var hzcTsts:Array = [];        // live toasts, newest first
      private var hzcArt:Array = null;       // banner child alphas saved while a toast hides the art
      private var hzcTstPend:Array = [];     // updates that arrived before the ini was read
      private var hzcTstTick:Boolean = false;
      private var hzcRev:String = null;
      private var hzcReading:Boolean = false;
      private var hzcPoll:Timer = null;
      private var hzcIniPush:Boolean = false;   // arch-fixes Fix 2: the DLL announced its settings-saved push (hzcIniSaved)
      private var hzcReloadAgain:Boolean = false;   // arch-fixes Fix 2: a save landed while a read was in flight
      private var hzcLayer:Sprite = null;
      private var hzcSub:Sprite = null;
      private var hzcSubName:TextField = null;
      private var hzcSubBody:TextField = null;
      private var hzcSpk:Sprite = null;
      private var hzcSpkName:TextField = null;
      private var hzcSpkSub:TextField = null;
      private var hzcProbe:Object = {};      // es / dlg / edi / edi2 / font : 1 found, 0 not found
      private var hzcInDlg:Boolean = false;
      private var hzcGroupVis:Boolean = true;
      private var hzcQuestVis:Boolean = true;   // last QUEST_UPDATES bit from HudModeData
      private var hzcBanArm:Boolean = false;    // one exit-frame re-hide is waiting
      private var hzcMenuLive:Boolean = true;  // false once this menu leaves the stage
      private var hzcScan:Boolean = false;
      private var hzcScanT0:int = 0;
      private var hzcScanLast:int = 0;          // v0.40: last frame while scanning
      private var hzcScanTick:Boolean = false;
      private var hzcDllT:int = -100000;      // v0.41.0: last DLL push (getTimer)
      private var hzcDllOn:Boolean = false;
      private var hzcFFClosed:Boolean = false;   // r2: a MonocleMenu_Closed event came while the DLL said open (left to its closed push)
      private var hzcScanShip:Boolean = false; // v0.41.0: the scan state came from the ship scanner (the DLL push does not end it)
      private var hzcOpacity:Number = 1;
      private var hzcWho:String = "";
      private var hzcLine:String = "";
      private var hzcShown:Boolean = false;
      private var hzcSubLive:Boolean = false; // subtitle card sprites exist; earlier payloads wait in hzcSubHold
      private var hzcSubPend:Boolean = false; // a payload arrived before the card could draw it
      private var hzcSubHold:Object = null;   // copy of that payload (the shuttle reuses one object)
      private var hzcSubTick:int = -1;        // getTimer() when the line now on screen was drawn
      private var hzcSubDlg:Boolean = true;   // that line was drawn while a conversation was open
      private var hzcGameFont:String = null;
      private var hzcFontOk:Object = {};
      private var hzcL10n:Object = null;
      private var hzcL10nUsed:String = "en";
      private var hzcL10nC:Object = null;   // English chrome -> translated; filled at SetL10n / first lookup
      // Purpose: cache the HUD localization snapshot on this movie. One Invoke
      // per movie load / language reload. No file I/O. Lookups run at card /
      // panel / speaker build, never on the fade tick.
      // Author: Moragar. Last modified: 2026-11-27.
      public function hzcSetL10n(s:String) : void
      {
         try
         {
            if(s == null) { return; }
            var lines:Array = String(s).split("\n");
            if(lines.length == 0 || String(lines[0]).indexOf("#l10n1") != 0) { return; }
            var tab:Object = {};
            var i:int = 1;
            while(i < lines.length)
            {
               var ln:String = String(lines[i]);
               if(ln.length > 0 && ln.charAt(ln.length - 1) == "\r") { ln = ln.substr(0, ln.length - 1); }
               var tabAt:int = ln.indexOf("\t");
               if(tabAt > 0)
               {
                  var k:String = ln.substr(0, tabAt);
                  var v:String = this.hzcL10nUnesc(ln.substr(tabAt + 1));
                  if(k == "used") { this.hzcL10nUsed = v; }
                  else if(k != "g" && k != "gn" && k != "files" && k != "o") { tab[k] = v; }
               }
               i++;
            }
            this.hzcL10n = tab;
            this.hzcL10nC = {};
            this.hzcFontApply();
            if(this.hzcSpk != null && this.hzcSpk.visible)
            {
               try { this.hzcDrawSpeaker(this.hzcWho); } catch(eSpk:Error) { }
            }
         }
         catch(err:Error) { }
      }
      private function hzcL10nUnesc(s:String) : String
      {
         if(s == null) { return ""; }
         var o:String = "";
         var i:int = 0;
         while(i < s.length)
         {
            var c:String = s.charAt(i);
            if(c == "\\" && i + 1 < s.length)
            {
               var n:String = s.charAt(i + 1);
               if(n == "n") { o += "\n"; i += 2; continue; }
               if(n == "r") { o += "\r"; i += 2; continue; }
               if(n == "t") { o += "\t"; i += 2; continue; }
               if(n == "\\") { o += "\\"; i += 2; continue; }
               o += n; i += 2; continue;
            }
            o += c; i++;
         }
         return o;
      }
      private function hzcL(key:String, fb:String) : String
      {
         if(this.hzcL10n != null)
         {
            var v:* = this.hzcL10n[key];
            if(v != null)
            {
               var s:String = String(v);
               if(s.length > 0) { return s; }
            }
         }
         return fb != null ? fb : key;
      }
      private function hzcHasCjk(s:String) : Boolean
      {
         if(s == null) { return false; }
         var i:int = 0;
         while(i < s.length)
         {
            var c:int = s.charCodeAt(i);
            if(c >= 0x2E80 && c <= 0x9FFF) { return true; }
            if(c >= 0xAC00 && c <= 0xD7AF) { return true; }
            if(c >= 0xF900 && c <= 0xFAFF) { return true; }
            if(c >= 0xFF00 && c <= 0xFFEF) { return true; }
            i++;
         }
         return false;
      }
      private function hzcLSlug(s:String) : String
      {
         if(s == null) { return ""; }
         var o:String = "";
         var i:int = 0;
         var prevUs:Boolean = false;
         while(i < s.length && o.length < 48)
         {
            var code:int = s.charCodeAt(i);
            var ok:Boolean = (code >= 48 && code <= 57) || (code >= 65 && code <= 90) || (code >= 97 && code <= 122);
            if(ok)
            {
               o += s.charAt(i).toLowerCase();
               prevUs = false;
            }
            else if(o.length > 0 && !prevUs)
            {
               o += "_";
               prevUs = true;
            }
            i++;
         }
         if(o.length > 0 && o.charAt(o.length - 1) == "_") { o = o.substr(0, o.length - 1); }
         return o;
      }
      private function hzcLt(en:String) : String
      {
         if(en == null || en.length == 0) { return en; }
         if(this.hzcL10nC != null)
         {
            var cached:* = this.hzcL10nC[en];
            if(cached != null) { return String(cached); }
         }
         var slug:String = this.hzcLSlug(en);
         var out:String = en;
         if(slug.length > 0)
         {
            var pfx:Array = ["comms.hud_label.","comms.help.","dlg.hud_label.","settings.ui.","hud.hud_label.","hud."];
            var i:int = 0;
            while(i < pfx.length)
            {
               var v:String = this.hzcL(String(pfx[i]) + slug, "");
               if(v.length > 0) { out = v; break; }
               i++;
            }
         }
         if(this.hzcL10nC == null) { this.hzcL10nC = {}; }
         this.hzcL10nC[en] = out;
         return out;
      }

      private function hzcInit() : void
      {
         this.hzcLayer = new Sprite();
         this.hzcLayer.mouseEnabled = false;
         this.hzcLayer.mouseChildren = false;
         addChild(this.hzcLayer);
         this.hzcSub = new Sprite();
         this.hzcSubName = this.hzcField(true);
         this.hzcSubBody = this.hzcField(false);
         this.hzcSubBody.multiline = true;
         this.hzcSubBody.wordWrap = true;
         this.hzcSub.addChild(this.hzcSubName);
         this.hzcSub.addChild(this.hzcSubBody);
         this.hzcSub.visible = false;
         this.hzcLayer.addChild(this.hzcSub);
         this.hzcSpk = new Sprite();
         this.hzcSpkName = this.hzcField(true);
         this.hzcSpkSub = this.hzcField(true);
         this.hzcSpk.addChild(this.hzcSpkName);
         this.hzcSpk.addChild(this.hzcSpkSub);
         this.hzcSpk.visible = false;
         this.hzcLayer.addChild(this.hzcSpk);
         this.hzcTstLayer = new Sprite();
         this.hzcTstLayer.mouseEnabled = false;
         this.hzcTstLayer.mouseChildren = false;
         addChild(this.hzcTstLayer);
         try { this.hzcGameFont = this.BottomCenterGroup_mc.SubtitleText_mc.SubtitleText_tf.getTextFormat().font; } catch(e0:Error) { }
         if(this.hzcGameFont == null || this.hzcGameFont.length == 0) { this.hzcGameFont = "$MAIN_Font"; }
         this.hzcProbeFile("es","Enhanced Subtitles - My Edits.ini");
         this.hzcProbeFile("dlg","HorizonUI/modules/comms_dialogue.marker");
         this.hzcProbeFile("edi","Enhanced Dialogue Interface - My Edits.ini");
         this.hzcProbeFile("edi2","Enhanced Dialogue Interface.ini");
         this.hzcProbeFile("font","HorizonUI/modules/font.marker");
         this.hzcProbeFile("scan","HorizonUI/modules/scanner.marker");   // v0.40.3: the Horizon scanner (location banner)
         this.hzcSubLive = true;
         this.hzcSubPrime();
         BSUIDataManager.Subscribe("HudModeData",this.hzcOnMode);
         BSUIDataManager.Subscribe("HUDOpacityData",this.hzcOnOpacity);
         BSUIDataManager.Subscribe("FireForgetEventData",this.hzcOnFF);
         BSUIDataManager.Subscribe("QuestUpdateData",this.hzcOnQuest);
         try { BSUIDataManager.Subscribe("HUDLocationData",this.hzcOnLoc); } catch(eLoc:Error) { }
         try { BSUIDataManager.Subscribe("XPData",this.hzcOnXp); } catch(eXp:Error) { }
         try { BSUIDataManager.Subscribe("TutorialTips",this.hzcOnTut); } catch(eTut:Error) { }   // 0.44.1 round 4: tutorial hint card
         addEventListener(Event.ADDED,this.hzcOnAdded);
         addEventListener(Event.REMOVED_FROM_STAGE,this.hzcOnGone);
         try { this.hzcRxInit(); } catch(eRx0:Error) { }   // v0.42.0 r2: companion reaction card
         this.hzcReload();
      }

      // ---------- settings ----------
      private function hzcReload() : void
      {
         if(this.hzcReading) { return; }
         this.hzcReading = true;
         try { this.hzc37IniRead(this.hzcOnIniTxt); } catch(e:Error) { this.hzcReading = false; }
      }
      // the merged settings text (null = no settings file at all: built-in defaults)
      private function hzcOnIniTxt(txt:String) : void
      {
         this.hzcReading = false;
         if(this.hzcReloadAgain) { this.hzcReloadAgain = false; this.hzcReload(); return; }   // arch-fixes Fix 2: that text may predate the save
         if(txt == null)
         {
            if(this.hzcIniState == 0) { this.hzcIniState = 2; this.hzcApply(); }
            return;
         }
         try
         {
            // v0.32: re-apply whenever the file text changed. HzRev alone was not enough: a save that did not bump it
            // (or a bump the movie missed) left ARRANGE positions unapplied.
            if(txt == this.hzcRev) { return; }
            try { this.hzcRxDbgIni(txt); } catch(eDbgI:Error) { }   // v0.42.0 r3: [Debug] Debug (message log)
            var o:Object = this.hzcParse(txt);
            this.hzcRev = txt;
            this.hzcIniState = 1;
            for(var k:String in this.hzcCfg)
            {
               if(o[k] == undefined) { continue; }
               if(HZC_STR[k] != undefined) { this.hzcCfg[k] = String(o[k]); continue; }
               var n:Number = Number(o[k]);
               if(!isNaN(n)) { this.hzcCfg[k] = n; }
            }
            this.hzcRxRev++;   // 0.43.5: every card redraws once on the next frame (hzcRxPlace compares this number, not a string)
            this.hzcFontApply();
            this.hzcApply();
         }
         catch(e1:Error) { }
      }
      // [Comms] [Scanner] [Style] [Layout] [Effects]; the pre-v0.31 name [Effects v0.26] is used only when [Effects] lacks the key
      private function hzcParse(t:String) : Object
      {
         var o:Object = {};
         var old:Object = {};
         var sec:String = "";
         var want:Object = {"comms":1,"scanner":1,"style":1,"layout":1,"effects":1,"effects v0.26":2};
         for each(var raw:String in t.split("\r").join("").split("\n"))
         {
            var ln:String = this.hzcTrim(raw);
            if(ln.length == 0 || ln.charAt(0) == ";" || ln.charAt(0) == "#") { continue; }
            if(ln.charAt(0) == "[") { var e:int = ln.indexOf("]"); sec = (e > 0 ? ln.substring(1,e) : ln.substr(1)).replace(/^\s+|\s+$/g,"").toLowerCase(); continue; }
            if(want[sec] == undefined) { continue; }
            var i:int = ln.indexOf("=");
            if(i <= 0) { continue; }
            var v:String = ln.substr(i + 1);
            var c:int = v.indexOf(";");
            if(c >= 0) { v = v.substr(0,c); }
            var k:String = ln.substr(0,i).replace(/\s+$/,"");
            v = v.replace(/^\s+|\s+$/g,"");
            if(want[sec] == 2) { old[k] = v; } else { o[k] = v; }
         }
         for(var ok:String in old) { if(o[ok] == undefined) { o[ok] = old[ok]; } }
         return o;
      }
      // Leading and trailing space, tab, line breaks, NBSP, and BOM. No RegExp: Scaleform's PCRE rejects \u.
      private function hzcTrimC(c:int) : Boolean
      {
         return c == 9 || c == 10 || c == 11 || c == 12 || c == 13 || c == 32 || c == 0xA0 || c == 0xFEFF;
      }
      private function hzcTrim(s:String) : String
      {
         if(s == null) { return ""; }
         var a:int = 0;
         var b:int = s.length;
         while(a < b && this.hzcTrimC(s.charCodeAt(a))) { a++; }
         while(b > a && this.hzcTrimC(s.charCodeAt(b - 1))) { b--; }
         return a == 0 && b == s.length ? s : s.substring(a,b);
      }
      private function hzcApply() : void
      {
         // arch-fixes Fix 2: the 5 s re-read runs only with a DLL that never announced hzcIniSaved (an older DLL)
         var on:Boolean = (int(this.hzcCfg.Subtitles) == 1 || int(this.hzcCfg.MissionToast) == 1) && !this.hzcIniPush;
         if(on && this.hzcPoll == null)
         {
            this.hzcPoll = new Timer(5000);
            this.hzcPoll.addEventListener(TimerEvent.TIMER,this.hzcOnPoll);
            this.hzcPoll.start();
         }
         else if(!on && this.hzcPoll != null) { this.hzcPoll.stop(); this.hzcPoll.removeEventListener(TimerEvent.TIMER,this.hzcOnPoll); this.hzcPoll = null; }
         this.hzcFontOk = {};
         if(!this.hzcActive()) { try { this.BottomCenterGroup_mc.SubtitleText_mc.alpha = 1; } catch(eVan:Error) { } this.hzcHideCards(); }
         else if(this.hzcShown) { this.hzcShowLine(); }
         this.hzcXp();
         this.hzcRefreshAlphas();
         try { this.hzcToastApply(); } catch(e2:Error) { }
         try { this.hzcRxApply(); } catch(eRx1:Error) { }   // v0.42.0 r2
         try { this.hzcMsgLayout(); } catch(eMsg:Error) { }
         try { this.hzcTutApply(); } catch(eTutA:Error) { }   // 0.44.1 round 4 (hzcTutApply cleans up its own errors)
      }
      private function hzcOnPoll(e:TimerEvent) : void { this.hzcReload(); }
      // arch-fixes Fix 2: the DLL calls this from this movie's own AdvanceFrame (UI thread) once when it first sees this
      // movie (announce) and once after each write of HorizonUI.user.ini (F11 save, preset apply / restore / undo,
      // message log settings). It replaces the 5 s timer: stop it, then re-read once. Nothing may escape into the Invoke.
      public function hzcIniSaved(rev:*) : void
      {
         try
         {
            this.hzcIniPush = true;
            if(this.hzcPoll != null) { this.hzcPoll.stop(); this.hzcPoll.removeEventListener(TimerEvent.TIMER,this.hzcOnPoll); this.hzcPoll = null; }
            if(this.hzcReading) { this.hzcReloadAgain = true; }
            else { this.hzcReload(); }
         }
         catch(e:Error) { }
      }

      // ---------- probes (relative to Data/Interface) ----------
      private function hzcProbeFile(id:String, path:String) : void
      {
         try
         {
            var l:URLLoader = new URLLoader();
            var self:* = this;
            l.addEventListener(Event.COMPLETE,function(e:Event):void { self.hzcProbeDone(id,1); });
            l.addEventListener(IOErrorEvent.IO_ERROR,function(e:Event):void { self.hzcProbeDone(id,0); });
            l.addEventListener("securityError",function(e:Event):void { self.hzcProbeDone(id,0); });
            l.load(new URLRequest(path));
         }
         catch(e0:Error) { this.hzcProbe[id] = 0; }
      }
      public function hzcProbeDone(id:String, v:int) : void
      {
         this.hzcProbe[id] = v;
         try { if(!this.hzcActive()) { try { this.BottomCenterGroup_mc.SubtitleText_mc.alpha = 1; } catch(eVan:Error) { } this.hzcHideCards(); } this.hzcFontOk = {}; } catch(e:Error) { }
         if(id == "scan") { this.hzcBanner(); }
      }
      // Horizon subtitles run unless switched off, or another subtitle mod is installed and SubAutoPause=1
      private function hzcActive() : Boolean
      {
         if(int(this.hzcCfg.Subtitles) != 1) { return false; }
         if(int(this.hzcCfg.SubAutoPause) == 1 && this.hzcProbe.es === 1) { return false; }
         return true;
      }
      // during a conversation the Horizon dialogue file draws the speaker card (addendum 4)
      private function hzcDlgOwnsSpeaker() : Boolean
      {
         if(this.hzcProbe.dlg !== 1 || int(this.hzcCfg.Dialogue) != 1) { return false; }
         return !(int(this.hzcCfg.DlgAutoPause) == 1 && (this.hzcProbe.edi === 1 || this.hzcProbe.edi2 === 1));
      }

      // ---------- data ----------
      // Purpose: keep a copy of one CurrentSubtitleData payload. The shuttle
      // reuses the same object, so a line held until the card exists would
      // otherwise change into the next line.
      // Inputs: the event data, or null. Outputs: a plain object, or null.
      // Dependencies: none. Author: Moragar. Last modified: 2026-12-16.
      private function hzcSubCopy(d:Object) : Object
      {
         if(d == null) { return null; }
         var o:Object = {};
         o.bShouldDisplay = d.bShouldDisplay == true;
         o.sSpeakerName = d.sSpeakerName != null ? String(d.sSpeakerName) : "";
         o.sSubtitleText = d.sSubtitleText != null ? String(d.sSubtitleText) : "";
         return o;
      }
      // Purpose: draw or clear the subtitle card from one payload. Vanilla
      // stays visible until this card actually takes the line. A conversation
      // still keeps the last line when the game clears the flag (KeepInDialogue).
      // A conversation camera or a dialogue-menu mod can hold that flag for a
      // ship hail. Without those mods the flag stays off, and a real clear
      // still hides the card. Inputs: payload or null. Outputs: card shown or
      // hidden, vanilla alpha. Dependencies: hzcActive, hzcShowLine, hzcHideCards, hzcSubFresh.
      // Author: Moragar. Last modified: 2026-12-16.
      private function hzcSubApply(d:Object) : void
      {
         var vanilla:DisplayObject = this.BottomCenterGroup_mc.SubtitleText_mc;
         if(!this.hzcActive()) { vanilla.alpha = 1; this.hzcHideCards(); return; }
         if(d == null || d.bShouldDisplay != true)
         {
            if(this.hzcInDlg && int(this.hzcCfg.KeepInDialogue) == 1 && this.hzcLine.length > 0) { vanilla.alpha = 0; return; }
            // Not a conversation. A clear in the same wake as the show has not
            // been painted yet (the game was not advancing). Keep that line.
            // A face-to-face clear does not come through here while KeepInDialogue holds it.
            if(!this.hzcInDlg && this.hzcSubFresh()) { vanilla.alpha = 0; return; }
            this.hzcLine = "";
            this.hzcHideCards();
            vanilla.alpha = 1;
            return;
         }
         vanilla.alpha = 0;   // the vanilla Subtitles clip (text + its line backgrounds); vanilla only drives its visible
         this.hzcWho = d.sSpeakerName != null ? String(d.sSpeakerName) : "";
         this.hzcLine = d.sSubtitleText != null ? String(d.sSubtitleText) : "";
         this.hzcSubTick = getTimer();
         // True only when this line itself arrived during a conversation. A later
         // flash of the dialogue bit (the greeting menu, with or without a
         // dialogue-camera mod) must not adopt an intercom line.
         this.hzcSubDlg = this.hzcInDlg;
         this.hzcShowLine();
      }
      // Purpose: the line on screen was drawn in this same getTimer() wake.
      // bAlwaysActive=0 lets Starfield stop advancing while the window is not
      // the active one. The subtitle feed then delivers the show and the clear
      // together, before a frame is painted, and the clear used to erase the
      // first intercom line. A later wake still has a different getTimer().
      // Inputs: none. Outputs: true when that line should survive this wake.
      // Dependencies: getTimer. Author: Moragar. Last modified: 2026-12-16.
      private function hzcSubFresh() : Boolean
      {
         return this.hzcLine.length > 0 && getTimer() == this.hzcSubTick;
      }
      // Purpose: show a payload that arrived before the card sprites existed.
      // Inputs: none. Outputs: one apply, or none. Dependencies: hzcSubApply.
      // Author: Moragar. Last modified: 2026-12-16.
      private function hzcSubFlush() : void
      {
         if(!this.hzcSubPend || !this.hzcSubLive || this.hzcSub == null) { return; }
         this.hzcSubPend = false;
         var d:Object = this.hzcSubHold;
         this.hzcSubHold = null;
         try { this.hzcSubApply(d); }
         catch(e:Error) { try { this.BottomCenterGroup_mc.SubtitleText_mc.alpha = 1; this.hzcHideCards(); } catch(e2:Error) { } }
      }
      // Purpose: subscribe to CurrentSubtitleData, then hand this movie the
      // line the game is already showing when Subscribe does not. The listener
      // is called at once only when this movie was already watching that
      // provider. The first watch fills the payload and dispatches CHANGE
      // before the listener is attached, so that line never arrives. An
      // intercom, a PA announcement, or a ship hail that started while
      // HUDMessagesMenu was loading is that line. Later lines are ordinary
      // changes. One read at startup. No timer, no frame listener, no file I/O.
      // Inputs: none. Outputs: the listener, and at most one replay of a line
      // that should be on screen now. Dependencies: BSUIDataManager, hzcOnSub,
      // hzcSubFlush. Author: Moragar. Last modified: 2026-12-16.
      private function hzcSubPrime() : void
      {
         var p:* = null;
         var had:Boolean = false;
         try { p = BSUIDataManager.GetDataFromClient("CurrentSubtitleData",false); had = p != null && Boolean(p.dataReady); } catch(e0:Error) { had = false; }
         BSUIDataManager.Subscribe("CurrentSubtitleData",this.hzcOnSub);
         if(had) { this.hzcSubFlush(); return; }
         try { p = BSUIDataManager.GetDataFromClient("CurrentSubtitleData",false); } catch(e1:Error) { p = null; }
         if(p != null && Boolean(p.dataReady) && p.data != null && p.data.bShouldDisplay == true)
         {
            var txt:String = p.data.sSubtitleText != null ? String(p.data.sSubtitleText) : "";
            if(txt.length > 0) { this.hzcOnSub(new FromClientDataEvent(p)); return; }
         }
         this.hzcSubFlush();
      }
      private function hzcOnSub(ev:FromClientDataEvent) : void
      {
         try
         {
            var d:Object = ev != null ? ev.data : null;
            if(!this.hzcSubLive || this.hzcSub == null)
            {
               // The card cannot draw yet. Keep the newest line, but do not let a
               // clear that arrives in that same window erase a line the player
               // has not seen (the first intercom line is the one that lands here
               // on a slow load). Once the card is live, a clear hides it as usual.
               var c:Object = this.hzcSubCopy(d);
               if(this.hzcSubPend && this.hzcSubHold != null && this.hzcSubHold.bShouldDisplay == true && this.hzcSubHold.sSubtitleText.length > 0 && (c == null || c.bShouldDisplay != true)) { return; }
               this.hzcSubPend = true;
               this.hzcSubHold = c;
               return;
            }
            this.hzcSubPend = false;
            this.hzcSubHold = null;
            this.hzcSubApply(d);
         }
         catch(e:Error)
         {
            try { this.BottomCenterGroup_mc.SubtitleText_mc.alpha = 1; this.hzcHideCards(); } catch(e2:Error) { }
         }
      }
      private function hzcOnMode(ev:FromClientDataEvent) : void
      {
         try
         {
            var m:* = ev.data.ModeVisibilityA;
            if(m == null || m.length != HUDUtils.MODE_COUNT) { return; }
            var was:Boolean = this.hzcInDlg;
            var gvWas:Boolean = this.hzcGroupVis;
            var qWas:Boolean = this.hzcQuestVis;
            this.hzcInDlg = Boolean(m[HUDUtils.BOTTOM_CENTER_GROUP_ADJUST_VERTICALLY].bVisible);
            this.hzcGroupVis = Boolean(m[HUDUtils.BOTTOM_CENTER_GROUP].bVisible);
            this.hzcQuestVis = Boolean(m[HUDUtils.QUEST_UPDATES].bVisible);
            // v0.40.1 safety clear: the HUD group going away (menu, death, cutscene) ends the scan state
            if(gvWas && !this.hzcGroupVis && this.hzcScan && !(this.hzcDllFresh() && this.hzcDllOn)) { this.hzcScan = false; this.hzcRefreshAlphas(); this.hzcToastVis(); }   // v0.41.0: not while the DLL says the scanner is open
            this.hzcLayer.visible = this.hzcGroupVis;
            // Leaving a conversation clears the line that was drawn while that
            // conversation was open. Cinematic Conversation Camera and Player
            // Dialogue Overhaul hold this bit for the whole talk (PDO also
            // films ship hails), so KeepInDialogue already kept the greeting
            // and this clear runs when that talk actually ends. Without those
            // mods the bit only flashes at the greeting. A line drawn while it
            // was off is an intercom line, and the flash must not erase it.
            // A line drawn in this same wake has not been painted yet either.
            if(was && !this.hzcInDlg && this.hzcSubDlg && !this.hzcSubFresh()) { this.hzcLine = ""; this.hzcSubDlg = true; this.hzcHideCards(); }
            // 0.43.6 r4: with the DLL's settings-saved push (hzcIniSaved) every write already re-reads once; a HUD mode
            // change re-reads (three file loads and a 25 KB merge) only for an older DLL that never announced it, or
            // while no settings text has landed yet (the old retry).
            if(!this.hzcIniPush || this.hzcIniState == 0) { this.hzcReload(); }
            if(this.hzcShown) { this.hzcLayout(); }
            this.hzcToastVis();
         }
         catch(e:Error) { }
      }
      // Purpose: show one vanilla quest banner, then hide its art.
      // ShowQuestUpdate is a sealed trait method. A prototype assignment never
      // runs, because every call in this movie is typed. The five call sites in
      // both HUDMessagesMenu hosts sit outside the splice markers, so re-applying
      // the splice keeps them. They call this instead. A notification that waited
      // through a conversation is shown by one of those calls, and this hides it
      // when that call returns. No frame listener is kept while the pending list
      // still has entries.
      // Inputs: the QuestUpdate, and the update object the game was going to pass.
      // Outputs: the game's show, then hzcAfterShow.
      // Dependencies: QuestUpdate.ShowQuestUpdate, hzcAfterShow.
      // Author: Moragar. Last modified: 2026-12-10.
      private function hzcShowQuest(q:QuestUpdate, a:Object) : void
      {
         q.ShowQuestUpdate(a);
         this.hzcAfterShow(q);
      }
      // Purpose: re-apply the banner hide after ShowQuestUpdate returns, then cover
      // the mission-active button show that the game runs next on this same frame.
      // Inputs: the QuestUpdate the game just showed. Outputs: art hidden, and one
      // exit-frame listener. Dependencies: hzcMuteBanner, hzcArmExit.
      // Author: Moragar. Last modified: 2026-12-10.
      private function hzcAfterShow(q:DisplayObject) : void
      {
         if(q == null || !this.hzcMenuLive) { return; }
         if(!(this.hzcToastOn() && !(this.hzcScan && int(this.hzcCfg.HideQuestPopupsWhileScanning) == 1))) { return; }
         try { this.hzcMuteBanner(q as QuestUpdate); } catch(eM:Error) { }
         this.hzcArmExit();
      }
      // Purpose: arm one re-hide at the end of the frame that showed the banner.
      // The listener always removes itself. A pending notification does not keep it,
      // and it is not armed again until the next hzcShowQuest.
      // Inputs: none. Outputs: one EXIT_FRAME listener, or none if one is waiting.
      // Dependencies: hzcBannerExit. Author: Moragar. Last modified: 2026-12-10.
      private function hzcArmExit() : void
      {
         if(this.hzcBanArm || !this.hzcMenuLive) { return; }
         this.hzcBanArm = true;
         try { addEventListener(Event.EXIT_FRAME,this.hzcBannerExit,false,-1,true); }
         catch(eA:Error) { this.hzcBanArm = false; }
      }
      // Purpose: hide the banner art after the rest of the show frame, then drop the listener.
      // This runs once. It does not look at the pending list and it does not re-arm.
      // Inputs: the exit-frame event. Outputs: no EXIT_FRAME listener.
      // Dependencies: hzcRefreshAlphas. Author: Moragar. Last modified: 2026-12-10.
      private function hzcBannerExit(e:Event) : void
      {
         this.hzcBanArm = false;
         try { removeEventListener(Event.EXIT_FRAME,this.hzcBannerExit); } catch(eR:Error) { }
         if(!this.hzcMenuLive) { return; }
         try
         {
            if(this.hzcToastOn() && !(this.hzcScan && int(this.hzcCfg.HideQuestPopupsWhileScanning) == 1)) { this.hzcRefreshAlphas(); }
         }
         catch(eH:Error) { }
      }
      // Purpose: drop the show-frame listener when this menu leaves the stage.
      // Inputs: the removed-from-stage event. Outputs: no EXIT_FRAME listener.
      // Dependencies: hzcBannerExit. Author: Moragar. Last modified: 2026-12-10.
      private function hzcOnGone(e:Event) : void
      {
         this.hzcMenuLive = false;
         this.hzcBanArm = false;
         try { removeEventListener(Event.EXIT_FRAME,this.hzcBannerExit); } catch(eR:Error) { }
         try { removeEventListener(Event.REMOVED_FROM_STAGE,this.hzcOnGone); } catch(eG:Error) { }
      }
      // runs after the vanilla handler (same provider, subscribed later): re-apply our hides on top of fHUDOpacity
      private function hzcOnOpacity(ev:FromClientDataEvent) : void
      {
         try { this.hzcOpacity = Number(ev.data.fHUDOpacity); if(isNaN(this.hzcOpacity)) { this.hzcOpacity = 1; } } catch(e:Error) { }
         this.hzcLayer.alpha = this.hzcOpacity;
         if(this.hzcTstLayer) { this.hzcTstLayer.alpha = this.hzcOpacity; }
         this.hzcRefreshAlphas();
      }
      private function hzcOnFF(ev:FromClientDataEvent) : void
      {
         try
         {
            if(GlobalFunc.HasFireForgetEvent(ev.data,"MonocleMenu_Opened") || GlobalFunc.HasFireForgetEvent(ev.data,"ShipHud_OnMonocleToggle_Opened"))
            {
               this.hzcScanShip = !GlobalFunc.HasFireForgetEvent(ev.data,"MonocleMenu_Opened");
               this.hzcScan = true; this.hzcScanT0 = getTimer(); this.hzcScanLast = getTimer(); if(!this.hzcIniPush || this.hzcIniState == 0) { this.hzcReload(); }   // 0.43.6 r4: no file read on a scanner open once the DLL pushes saves
               if(!this.hzcScanTick) { this.hzcScanTick = true; addEventListener(Event.ENTER_FRAME,this.hzcScanFrame); }
            }
            else if(GlobalFunc.HasFireForgetEvent(ev.data,"MonocleMenu_Closed") || GlobalFunc.HasFireForgetEvent(ev.data,"ShipHud_OnMonocleToggle_Closed"))
            {
               // r2 (NIT-13): while the DLL says the hand scanner is open, its closed push ends the scan (a push during the close
               // animation would turn it back on for 100 - 200 ms: popup / banner flicker); 1.5 s without a push ends it anyway
               if(!this.hzcScanShip && this.hzcDllOn && this.hzcDllFresh() && GlobalFunc.HasFireForgetEvent(ev.data,"MonocleMenu_Closed")) { this.hzcFFClosed = true; return; }
               this.hzcScan = false;
            }
            else { return; }
            this.hzcRefreshAlphas();
            this.hzcToastVis();
         }
         catch(e:Error) { }
      }
      // v0.40: only while scanning. A frame gap over 1 s (a load screen) ends the scan state; so does the close event.
      private function hzcScanFrame(e:Event) : void
      {
         var now:int = getTimer();
         if(!this.hzcScan || now - this.hzcScanLast > 1000 || (this.hzcFFClosed && now - this.hzcDllT > 1500))
         {
            this.hzcFFClosed = false;
            this.hzcScanTick = false;
            removeEventListener(Event.ENTER_FRAME,this.hzcScanFrame);
            if(this.hzcScan) { this.hzcScan = false; this.hzcRefreshAlphas(); this.hzcToastVis(); }
            return;
         }
         this.hzcScanLast = now;
         this.hzcBanner();   // v0.41.0: every frame while scanning (the game re-shows the banner on a tool switch)
      }
      // ---------- v0.41.0: the DLL's scan state (main_v0410r2.cpp: every 100 ms while the hand scanner is open + one closed push) ----------
      public function hzcDllScan(on:Boolean) : void
      {
         try   // r2 (NIT-3): nothing may escape into the DLL's Invoke
         {
            this.hzcDllT = getTimer();
            this.hzcDllOn = on === true;
            if(!this.hzcDllOn) { this.hzcFFClosed = false; }
            if(this.hzcDllOn && !this.hzcScan)
            {
               this.hzcScanShip = false;
               this.hzcScan = true; this.hzcScanT0 = getTimer(); this.hzcScanLast = getTimer(); if(!this.hzcIniPush || this.hzcIniState == 0) { this.hzcReload(); }   // 0.43.6 r4: no file read on a scanner open once the DLL pushes saves
               if(!this.hzcScanTick) { this.hzcScanTick = true; addEventListener(Event.ENTER_FRAME,this.hzcScanFrame); }
               this.hzcRefreshAlphas();
               this.hzcToastVis();
            }
            else if(!this.hzcDllOn && this.hzcScan && !this.hzcScanShip)
            {
               this.hzcScan = false;
               this.hzcRefreshAlphas();
               this.hzcToastVis();
            }
         }
         catch(e:Error) { }
      }
      private function hzcDllFresh() : Boolean
      {
         return getTimer() - this.hzcDllT < 500;
      }
      private function hzcOnAdded(e:Event) : void
      {
         try
         {
            var c:DisplayObject = e.target as DisplayObject;
            if(c == null) { return; }
            // The banner is a QuestUpdate. Its art is often created, or faded back in, after the first
            // mute: NEW MISSION on the way in, then MISSION UPDATED on the same clip. Mute again when the
            // clip or any piece of it is added. The hold button is left live inside hzcMuteBanner.
            if(c.parent == this && this.hzcIsQuest(c))
            {
               c.alpha = this.hzcAlphaFor(c);
               if(this.hzcToastOn() && !(this.hzcScan && int(this.hzcCfg.HideQuestPopupsWhileScanning) == 1)) { this.hzcMuteBanner(c as QuestUpdate); }
            }
            else if(this.hzcToastOn())
            {
               var q:DisplayObject = this.hzcQuestHost(c);
               if(q != null) { this.hzcMuteBanner(q as QuestUpdate); }
            }
         }
         catch(err:Error) { }
      }
      // Purpose: a quest banner is the clip that owns the set-active button. Used instead of an `is`
      // check so a newly added child can find its banner without depending on the class name.
      // Inputs: a display object. Outputs: true for a QuestUpdate. Dependencies: none.
      // Author: Moragar. Last modified: 2026-12-10.
      private function hzcIsQuest(d:DisplayObject) : Boolean
      {
         return d != null && d.hasOwnProperty("SetMissionActiveButton_mc");
      }
      // Purpose: the quest banner that contains this clip, when that banner is a direct child of this menu.
      // Inputs: a clip added under a banner. Outputs: the banner, or null. Dependencies: hzcIsQuest.
      // Author: Moragar. Last modified: 2026-12-10.
      private function hzcQuestHost(d:DisplayObject) : DisplayObject
      {
         var p:DisplayObject = d;
         while(p != null)
         {
            if(this.hzcIsQuest(p) && p.parent == this) { return p; }
            p = p.parent;
         }
         return null;
      }
      // alpha for a direct child (quest popups, location / trait text); the rest keep the vanilla fHUDOpacity
      private function hzcAlphaFor(c:DisplayObject) : Number
      {
         var a:Number = this.hzcOpacity;
         if(!this.hzcScan) { return a; }
         if(c is QuestUpdate && int(this.hzcCfg.HideQuestPopupsWhileScanning) == 1) { return 0; }
         if(c == this.Location_mc && int(this.hzcCfg.DimTraitPopupDuringBioscan) == 1) { return a * Math.max(0.1,Math.min(0.9,Number(this.hzcCfg.TraitPopupDim))); }
         return a;
      }
      private function hzcRefreshAlphas() : void
      {
         try
         {
            var i:int = 0;
            while(i < numChildren)
            {
               var c:DisplayObject = getChildAt(i);
               if(c is QuestUpdate || c == this.Location_mc) { c.alpha = this.hzcAlphaFor(c); }
               if(c is QuestUpdate && this.hzcToastOn() && !(this.hzcScan && int(this.hzcCfg.HideQuestPopupsWhileScanning) == 1)) { this.hzcMuteBanner(c as QuestUpdate); }
               i++;
            }
         }
         catch(e:Error) { }
         if(!this.hzcToastOn() || (this.hzcScan && int(this.hzcCfg.HideQuestPopupsWhileScanning) == 1)) { this.hzcArtBack(); }
         this.hzcXp();
         this.hzcBanner();
      }
      // Purpose: hide the vanilla quest banner's art without putting the hold button
      // behind an alpha-0 ancestor. Scaleform drops a controller hold through alpha 0,
      // so the banner used to swallow the press and the button (often A) fell through
      // to jump. The button and its parents stay at alpha 1 and visible. Their drawn
      // children are stored once and hidden, and put back when the toast is off.
      // Alpha alone does not hold: the banner's fade-in writes alpha back on the next
      // frames (NEW MISSION, then MISSION UPDATED on the same clip), which is why the
      // vanilla card sat on the planet panel while Horizon's toast and quest card also
      // showed. The art's color transform stays at 0, so that fade cannot show it.
      // This does not resize the vanilla objective. The "I" of "JAFFA I" on its own line
      // is that banner's own wrap. Horizon's toast keeps the objective on one line.
      // Inputs: one QuestUpdate. Outputs: child alphas, visible, color transform.
      // Dependencies: hzcArtSave, hzcHideArt. Author: Moragar. Last modified: 2026-12-10.
      private function hzcMuteBanner(q:QuestUpdate) : void
      {
         if(q == null) { return; }
         var btn:DisplayObject = null;
         try { btn = q.SetMissionActiveButton_mc as DisplayObject; } catch(eBtn:Error) { btn = null; }
         var hold:DisplayObject = null;
         try { if(btn != null) { hold = btn["HoldButton_mc"] as DisplayObject; } } catch(eHold:Error) { hold = null; }
         var i:int = 0;
         while(i < q.numChildren)
         {
            var ch:DisplayObject = q.getChildAt(i);
            if(ch == btn)
            {
               this.hzcArtSave(ch);
               ch.alpha = 1;
               ch.visible = true;
               this.hzcMuteBtn(btn,hold);
            }
            else { this.hzcHideArt(ch); }
            i++;
         }
      }
      // Purpose: keep HoldButton_mc live and hide the other art on the set-active button.
      // Inputs: the button clip and its hold child. Outputs: child alphas.
      // Dependencies: hzcArtSave. Author: Moragar. Last modified: 2026-12-06.
      private function hzcMuteBtn(btn:DisplayObject, hold:DisplayObject) : void
      {
         var box:DisplayObjectContainer = btn as DisplayObjectContainer;
         if(box == null) { return; }
         var i:int = 0;
         while(i < box.numChildren)
         {
            var ch:DisplayObject = box.getChildAt(i);
            if(ch == hold)
            {
               this.hzcArtSave(ch);
               ch.alpha = 1;
               ch.visible = true;
               this.hzcMuteKids(ch as DisplayObjectContainer);
            }
            else { this.hzcHideArt(ch); }
            i++;
         }
      }
      // Purpose: hide the drawn children of the hold button. The button itself stays at alpha 1
      // so the game's hold still reaches it. Inputs: the hold button. Outputs: child alphas.
      // Dependencies: hzcArtSave. Author: Moragar. Last modified: 2026-12-06.
      private function hzcMuteKids(box:DisplayObjectContainer) : void
      {
         if(box == null) { return; }
         var i:int = 0;
         while(i < box.numChildren)
         {
            var ch:DisplayObject = box.getChildAt(i);
            this.hzcHideArt(ch);
            i++;
         }
      }
      // Purpose: remember a clip the first time a toast hides it.
      // Inputs: the clip. Outputs: one hzcArt entry (alpha, visible, color-transform alpha).
      // Dependencies: none. Author: Moragar. Last modified: 2026-12-10.
      private function hzcArtSave(d:DisplayObject) : void
      {
         if(d == null) { return; }
         if(this.hzcArt == null) { this.hzcArt = []; }
         var i:int = 0;
         while(i < this.hzcArt.length)
         {
            if(this.hzcArt[i].d == d) { return; }
            i++;
         }
         var cta:Number = 1;
         try { cta = d.transform.colorTransform.alphaMultiplier; } catch(eCt:Error) { cta = 1; }
         this.hzcArt.push({"d":d,"a":d.alpha,"v":d.visible,"cta":cta});
      }
      // Purpose: hide one piece of banner art so a later fade-in cannot show it.
      // Alpha is what 0.44.1 set. The banner timeline writes that alpha back, which is
      // why NEW MISSION and MISSION UPDATED still drew over the planet panel. Visible
      // and the color transform are not what that fade writes. The saved values are the
      // ones from the first hide. Inputs: the clip. Outputs: alpha 0, visible false,
      // color-transform alpha 0. Dependencies: hzcArtSave. Author: Moragar. Last modified: 2026-12-10.
      private function hzcHideArt(d:DisplayObject) : void
      {
         if(d == null) { return; }
         this.hzcArtSave(d);
         if(d.alpha != 0) { d.alpha = 0; }
         if(d.visible) { d.visible = false; }
         try
         {
            var ct:flash.geom.ColorTransform = d.transform.colorTransform;
            if(ct != null && ct.alphaMultiplier != 0)
            {
               d.transform.colorTransform = new flash.geom.ColorTransform(ct.redMultiplier,ct.greenMultiplier,ct.blueMultiplier,0,ct.redOffset,ct.greenOffset,ct.blueOffset,ct.alphaOffset);
            }
         }
         catch(eH:Error) { }
      }
      // Purpose: put the vanilla banner art back when the toast is gone.
      // Inputs: none. Outputs: the saved alpha, visible, and color transform, then an empty list.
      // Dependencies: none. Author: Moragar. Last modified: 2026-12-10.
      private function hzcArtBack() : void
      {
         if(this.hzcArt == null) { return; }
         var i:int = 0;
         while(i < this.hzcArt.length)
         {
            var d:DisplayObject = this.hzcArt[i].d as DisplayObject;
            if(d != null)
            {
               d.alpha = Number(this.hzcArt[i].a);
               if(this.hzcArt[i].v != undefined) { d.visible = Boolean(this.hzcArt[i].v); }
               try
               {
                  var back:flash.geom.ColorTransform = d.transform.colorTransform;
                  var cta:Number = this.hzcArt[i].cta != undefined ? Number(this.hzcArt[i].cta) : 1;
                  if(back != null)
                  {
                     d.transform.colorTransform = new flash.geom.ColorTransform(back.redMultiplier,back.greenMultiplier,back.blueMultiplier,cta,back.redOffset,back.greenOffset,back.blueOffset,back.alphaOffset);
                  }
               }
               catch(eB:Error) { }
            }
            i++;
         }
         this.hzcArt = null;
      }
      // v0.40.3: the game's planet location banner (Location_mc > PlanetLocationTextAnim_mc: the body name and its system /
      // type line) shows through the Horizon scanner's cards. The scanner and a location card share ONE saved alpha.
      // Each is a hold. The original is saved when the first hold starts and written back when the last hold ends.
      // Never removed; the trait popup (LocationTextAnim_mc) and the game's own queue / animation are not touched.
      private var hzcBanA:Number = NaN;
      private var hzcBanScan:Boolean = false;
      private var hzcBanPlace:Boolean = false;
      // Purpose: hide the vanilla location plate while the hand scanner is open.
      // The scan frame calls this every frame, because the game re-shows the plate on a tool switch.
      // The body only takes the scanner hold. It does not save alpha itself.
      // Inputs: none. Outputs: the scanner hold, through hzcBanHold.
      // Dependencies: hzcProbe.scan. Author: Moragar. Last modified: 2026-12-06.
      private function hzcBanner() : void
      {
         try
         {
            var want:Boolean = this.hzcScan && this.hzcProbe.scan === 1;
            this.hzcBanHold(true, want);
         }
         catch(e:*) { }
      }
      // Purpose: one owner for Location_mc.PlanetLocationTextAnim_mc.
      // The scanner and a location card both hide that plate. The original alpha is saved once,
      // when the first hold starts, and written back once, when the last hold ends. A later hold
      // must not save the 0 the first hold wrote, or the restore leaves the vanilla plate hidden
      // (or puts it back while the other hold is still up). While either hold is on, alpha stays 0.
      // The scan frame calls the scanner hold every frame; this writes alpha only when it is not already 0.
      // Inputs: none. Outputs: the clip's alpha.
      // Dependencies: hzcBanScan, hzcBanPlace, hzcBanA. Author: Moragar. Last modified: 2026-12-06.
      private function hzcBanApply() : void
      {
         try
         {
            var b:DisplayObject = this.Location_mc.PlanetLocationTextAnim_mc as DisplayObject;
            if(b == null) { return; }
            if(this.hzcBanScan || this.hzcBanPlace)
            {
               if(isNaN(this.hzcBanA)) { this.hzcBanA = b.alpha; }
               if(b.alpha != 0) { b.alpha = 0; }
            }
            else if(!isNaN(this.hzcBanA))
            {
               b.alpha = this.hzcBanA;
               this.hzcBanA = NaN;
            }
         }
         catch(e:Error) { }
      }
      // Purpose: take or release one hold on the vanilla location plate.
      // Inputs: scan true is the scanner hold, scan false is a location card. on is the new state.
      // Outputs: the clip's alpha, through hzcBanApply.
      // Dependencies: hzcBanApply. Author: Moragar. Last modified: 2026-12-06.
      private function hzcBanHold(scan:Boolean, on:Boolean) : void
      {
         if(scan) { this.hzcBanScan = on; }
         else { this.hzcBanPlace = on; }
         this.hzcBanApply();
      }
      // the game's +XP popup: hidden while the HUD's own XP toast is on ([Effects] XpToast=1)
      private function hzcXp() : void
      {
         try { this.XPGroup_mc.XPTextAnim_mc.alpha = int(this.hzcCfg.XpToast) == 1 ? 0 : 1; } catch(e:Error) { }
      }

      // ---------- drawing (1080p units; COMMS_BUILD_SPEC_v031.md 3) ----------
      private function hzcField(name:Boolean) : TextField
      {
         var t:TextField = new TextField();
         t.selectable = false;
         t.mouseEnabled = false;
         t.embedFonts = true;
         t.autoSize = TextFieldAutoSize.LEFT;
         t.text = "";
         return t;
      }
      private function hzcFontProbe(n:String) : Boolean
      {
         if(this.hzcFontOk[n] != undefined) { return this.hzcFontOk[n] == 1; }
         var ok:Boolean = false;
         try
         {
            var t:TextField = new TextField();
            t.embedFonts = true;
            var f:TextFormat = new TextFormat(n,20,0xFFFFFF);
            t.defaultTextFormat = f; t.text = "WMW"; t.setTextFormat(f);
            ok = t.textWidth > 8;
            if(ok)
            {
               var b:TextField = new TextField();
               b.embedFonts = true;
               var bf:TextFormat = new TextFormat("$Horizon_NoSuchFace_x",20,0xFFFFFF);
               b.defaultTextFormat = bf; b.text = "WMW"; b.setTextFormat(bf);
               if(b.textWidth > 0 && Math.abs(b.textWidth - t.textWidth) < 0.01) { ok = false; }
            }
         }
         catch(e:Error) { ok = false; }
         this.hzcFontOk[n] = ok ? 1 : 0;
         return ok;
      }
      // role: "nm" names (SemiBold / Medium), "rg" body. SubFont -1 = [Style] FontFace. Chosen face -> base face -> game font.
      private function hzcFontFamNorm(v:String) : String
      {
         if(v == null || v.length == 0) { return "Exo2"; }
         var s:String = "";
         var i:int = 0;
         while(i < v.length)
         {
            var c:int = v.charCodeAt(i);
            if(c != 32 && c != 9 && c != 45 && c != 95) { s += v.charAt(i); }
            i++;
         }
         s = s.toLowerCase();
         if(s == "saira") { return "Saira"; }
         if(s == "orbitron" || s == "horizonstellar") { return "HorizonStellar"; }
         if(s == "titillium" || s == "titilliumweb") { return "Titillium"; }
         if(s == "horizonaerospace" || s == "aerospace") { return "HorizonAerospace"; }
         return "Exo2";
      }
      private function hzcFontCovered(fam:String) : Boolean
      {
         var f:String = this.hzcFontFamNorm(fam);
         var lang:String = this.hzcL10nUsed != null && this.hzcL10nUsed.length > 0 ? this.hzcL10nUsed : "en";
         var bits:* = HZ_FONT_COVER[lang];
         if(bits == undefined) { bits = HZ_FONT_COVER["en"]; }
         if(bits == undefined) { return f == "Exo2"; }
         var b:int = int(bits);
         if(f == "Saira") { return (b & 2) != 0; }
         if(f == "HorizonStellar") { return (b & 4) != 0; }
         if(f == "Titillium") { return (b & 8) != 0; }
         if(f == "HorizonAerospace") { return (b & 16) != 0; }
         return (b & 1) != 0;
      }
      // Purpose: covering family for saved Font=. Bitmask only. Called from
      // hzcFontApply after INI / language, never per set-text.
      private function hzcFontFamLive() : String
      {
         var fam:String = this.hzcFontFamNorm(String(this.hzcCfg.Font));
         if(this.hzcFontCovered(fam)) { return fam; }
         var i:int = 0;
         while(i < HZ_FONT_FALLBACK.length)
         {
            var alt:String = String(HZ_FONT_FALLBACK[i]);
            if(this.hzcFontCovered(alt)) { return alt; }
            i++;
         }
         return "Saira";
      }
      private function hzcFontApply() : void
      {
         this.hzcFontLive = this.hzcFontFamLive();
      }
      private function hzcFontHorizonBase() : String
      {
         return this.hzcFontFamBase(this.hzcFontLive);
      }
      // Purpose: Scaleform alias for one Horizon family. Does not read the global Font=.
      // Inputs: family id. Outputs: $Horizon_Font* prefix. Author: Moragar.
      private function hzcFontFamBase(fam:String) : String
      {
         if(fam == "Saira") { return "$Horizon_Font_Saira"; }
         if(fam == "HorizonStellar") { return "$Horizon_Font_Stellar"; }
         if(fam == "Titillium") { return "$Horizon_Font_Titillium"; }
         if(fam == "HorizonAerospace") { return "$Horizon_Font_Aerospace"; }
         return "$Horizon_Font";
      }
      // Purpose: subtitle face. SubFont -1 follows the global HUD font.
      // 1 forces Exo 2. 4-7 force that family. 0 / 2 / 3 keep the old FontFace meaning.
      // An uncovered family falls back the same way as the global font, and the saved SubFont stays.
      // Inputs: hzcCfg.SubFont, FontFace, Font. Outputs: embedded face name. Author: Moragar.
      private function hzcFont(role:String) : String
      {
         var sf:int = int(this.hzcCfg.SubFont);
         if(sf < 0) { return this.hzcFontOf(int(this.hzcCfg.FontFace), role); }
         if(sf == 1) { return this.hzcFontFamOf("Exo2", role); }
         if(sf == 4) { return this.hzcFontFamOf("Saira", role); }
         if(sf == 5) { return this.hzcFontFamOf("HorizonStellar", role); }
         if(sf == 6) { return this.hzcFontFamOf("Titillium", role); }
         if(sf == 7) { return this.hzcFontFamOf("HorizonAerospace", role); }
         return this.hzcFontOf(sf, role);
      }
      // Purpose: draw one named Horizon family for subtitles, without changing the HUD font.
      private function hzcFontFamOf(fam:String, role:String) : String
      {
         if(this.hzcProbe.font !== 1) { return this.hzcGameFont; }
         var famUse:String = fam;
         if(!this.hzcFontCovered(famUse))
         {
            famUse = "Saira";
            var i:int = 0;
            while(i < HZ_FONT_FALLBACK.length)
            {
               var alt:String = String(HZ_FONT_FALLBACK[i]);
               if(this.hzcFontCovered(alt)) { famUse = alt; break; }
               i++;
            }
         }
         var base:String = this.hzcFontFamBase(famUse);
         if(!this.hzcFontProbe(base))
         {
            if(base != "$Horizon_Font" && this.hzcFontProbe("$Horizon_Font")) { base = "$Horizon_Font"; }
            else { return this.hzcGameFont; }
         }
         var want:String = role == "rg" ? base + "_Regular" : base;
         if(want != base && this.hzcFontProbe(want)) { return want; }
         return base;
      }
      // Purpose: the face for one Font setting value (0 game, 1 Horizon family, 2 alt, 3 game semibold) and role.
      // hzcFont passes the subtitle font; the mission toast hold row passes the HUD font ([Style] FontFace).
      private function hzcFontOf(f:int, role:String) : String
      {
         if(f == 3) { return this.hzcFontProbe(HZC_SEMI) ? HZC_SEMI : this.hzcGameFont; }   // one weight for every role
         // marker still loading or absent: game font, so a missing $Horizon_ face is not looked up
         if(this.hzcProbe.font !== 1) { return this.hzcGameFont; }
         var base:String = f == 2 ? "$Horizon_Font_Alt" : (f == 1 ? this.hzcFontHorizonBase() : null);
         if(base == null) { return this.hzcGameFont; }
         if(!this.hzcFontProbe(base))
         {
            if(base != "$Horizon_Font" && this.hzcFontProbe("$Horizon_Font")) { base = "$Horizon_Font"; }
            else { return this.hzcGameFont; }
         }
         var want:String = role == "rg" ? base + "_Regular" : base;
         if(want != base && this.hzcFontProbe(want)) { return want; }
         return base;
      }
      // a line with characters the Horizon faces don't carry (CJK, Greek in Exo 2...) uses the game font
      private function hzcFits(tf:TextField, s:String) : Boolean
      {
         var i:int = 0;
         while(i < s.length) { if(s.charCodeAt(i) > 0x52F && s.charCodeAt(i) != 0x2019 && s.charCodeAt(i) != 0x2026 && s.charCodeAt(i) != 0x2014 && s.charCodeAt(i) != 0x2013 && s.charCodeAt(i) != 0x201C && s.charCodeAt(i) != 0x201D) { return false; } i++; }
         return true;
      }
      private function hzcAccent() : uint
      {
         var hx:String = String(this.hzcCfg.AccentHex);
         var ai:int = int(this.hzcCfg.AccentColor);
         if(ai >= HZC_ACC.length && hx.length == 7 && hx.charAt(0) == "#") { return uint(parseInt(hx.substr(1),16)); }
         return uint(HZC_ACC[Math.max(0,Math.min(HZC_ACC.length - 1,ai))]);
      }
      private function hzcSpeakerCol() : uint
      {
         var sc:int = int(this.hzcCfg.SpeakerColor);
         var hx:String = String(this.hzcCfg.SpeakerHex);
         if(sc == 13 && hx.length == 7 && hx.charAt(0) == "#") { return uint(parseInt(hx.substr(1),16)); }
         if(sc >= 0 && sc < HZC_ACC.length) { return uint(HZC_ACC[sc]); }
         return this.hzcAccent();
      }
      private function hzcScale() : Number { return Number(this.hzcCfg.SubSize) * Number(this.hzcCfg.TextScale) * (HZC_LRG ? 1.25 : 1); }
      private function hzcSet(t:TextField, s:String, role:String, size:Number, col:uint, spacing:Number, align:String) : void
      {
         // CJK uses the game Chinese face when fonts_zhcn is loaded (game
         // language Chinese). Never embed a CJK font. Probe is cached.
         // "hnm" / "hrg": the same roles in the HUD font ([Style] FontFace), not the subtitle font (the toast hold row)
         var hud:Boolean = role == "hnm" || role == "hrg";
         if(hud) { role = role.substr(1); }
         var face:String = this.hzcFits(t,s) ? (hud ? this.hzcFontOf(int(this.hzcCfg.FontFace),role) : this.hzcFont(role))
            : (this.hzcFontProbe("DFZongYi-GB Otf W5 Regular") ? "DFZongYi-GB Otf W5 Regular" : this.hzcGameFont);
         var f:TextFormat = new TextFormat(face,Math.round(size),col);
         f.letterSpacing = spacing;
         f.align = align;
         if(role == "rg") { f.leading = Math.round(size * 0.38 - 4); }
         t.defaultTextFormat = f;
         t.text = s;
         t.setTextFormat(f);
      }
      private function hzcHideCards() : void
      {
         this.hzcShown = false;
         if(this.hzcSub) { this.hzcSub.visible = false; }
         if(this.hzcSpk) { this.hzcSpk.visible = false; }
      }
      private function hzcShowLine() : void
      {
         if(this.hzcLine.length == 0) { this.hzcHideCards(); return; }
         var sc:Number = this.hzcScale();
         var who:String = this.hzcWho;
         var withName:Boolean = int(this.hzcCfg.ShowSpeaker) == 1 && who.length > 0;
         var card:Boolean = int(this.hzcCfg.SubCard) != 0;
         var w:Number = Math.round(1920 * Math.max(30,Math.min(90,Number(this.hzcCfg.SubWidth))) / 100);
         // v0.34: trimmed defaults (was 34 / 30 / 18 / 20, text 27, name 16)
         var pl:Number = 28 * sc;
         var pr:Number = 26 * sc;
         var pt:Number = 14 * sc;
         var pb:Number = 16 * sc;
         var tcol:uint = this.hzcTextCol();
         this.hzcSubName.visible = withName;
         if(withName) { this.hzcSet(this.hzcSubName,who.toUpperCase(),"nm",15 * sc,this.hzcSpeakerCol(),Math.round(16 * sc * 0.2),"left"); }
         this.hzcSubName.x = Math.round(pl); this.hzcSubName.y = Math.round(pt);
         var al:String = int(this.hzcCfg.SubAlign) == 1 ? "center" : "left";
         // fixed-width body: the alignment is done by the TextFormat inside the field, so the field never moves
         this.hzcSubBody.autoSize = TextFieldAutoSize.LEFT;
         this.hzcSubBody.width = Math.round(w - pl - pr);
         var body:Number = 24 * sc;
         this.hzcSet(this.hzcSubBody,this.hzcLine,"rg",body,tcol,0,al);
         // v0.33: the text size is never changed. Above SubMaxLines the card first widens (in 4 % steps, up to 90 % of
         // 1920), then simply grows taller to show every line.
         var maxL:int = Math.max(2,Math.min(5,int(this.hzcCfg.SubMaxLines)));
         var wMax:Number = Math.round(1920 * 0.9);
         while(this.hzcSubBody.numLines > maxL && w < wMax)
         {
            w = Math.min(wMax,w + Math.round(1920 * 0.04));
            this.hzcSubBody.width = Math.round(w - pl - pr);
            this.hzcSet(this.hzcSubBody,this.hzcLine,"rg",body,tcol,0,al);
         }
         this.hzcSubBody.width = Math.round(w - pl - pr);
         this.hzcSubBody.x = Math.round(pl);
         this.hzcSubBody.y = Math.round(pt + (withName ? 24.6 * sc : 0));
         var h:Number = Math.round(this.hzcSubBody.y + this.hzcSubBody.textHeight + 4 + pb);
         this.hzcSubW = w;
         this.hzcSubH = h;
         // v0.32: card art on a fresh Shape each time; the edge is a stroke, not an even-odd ring (that ring leaked a
         // stale path point as a pale wedge and widened the bounds, which also pushed the card off-center)
         this.hzcSubBg = this.hzcFreshBg(this.hzcSub,this.hzcSubBg);
         if(card)
         {
            var bg:Number = Number(this.hzcCfg.SubBgOpacity);
            if(isNaN(bg)) { bg = 0.7; }
            this.hzcCard(this.hzcSubBg.graphics,w,h,14 * sc,Math.max(0,Math.min(1,bg)),this.hzcAccent(),12 * sc,4 * sc);
         }
         // SubCard=0: text only, with a soft dark outline so it stays readable on bright scenes
         var fl:Array = card ? [] : [new GlowFilter(0x000000,0.7,4,4,2,2)];
         this.hzcSubBody.filters = fl;
         this.hzcSubName.filters = card ? [] : [new GlowFilter(0x000000,0.7,4,4,2,2)];
         this.hzcSub.visible = true;
         this.hzcShown = true;
         var spk:Boolean = int(this.hzcCfg.SpeakerCard) == 1 && this.hzcInDlg && who.length > 0 && !this.hzcDlgOwnsSpeaker();
         this.hzcSpk.visible = spk;
         if(spk) { this.hzcDrawSpeaker(who); }
         this.hzcLayout();
      }
      // fill + 1 px edge stroke + accent stripe, all on one fresh Shape's graphics (g)
      private function hzcCard(g:*, w:Number, h:Number, r:Number, bg:Number, acc:uint, inset:Number, sw:Number) : void
      {
         g.clear();
         g.lineStyle();
         g.beginFill(0x0B1218,bg); g.drawRoundRect(0,0,w,h,r * 2,r * 2); g.endFill();
         g.lineStyle(1,0xFFFFFF,HZC_EDGE,true);
         g.beginFill(0xFFFFFF,0.004); g.drawRoundRect(0.5,0.5,w - 1,h - 1,r * 2 - 1,r * 2 - 1); g.endFill();   // v0.40.3: the fill closes the path
         g.lineStyle();
         g.beginFill(acc,1); g.drawRoundRect(0,Math.round(inset),Math.max(2,sw),Math.max(4,h - 2 * Math.round(inset)),Math.max(2,sw),Math.max(2,sw)); g.endFill();
      }
      private function hzcFreshBg(p:Sprite, old:Shape) : Shape
      {
         if(old != null && old.parent == p) { p.removeChild(old); }   // our own Shape, never a vanilla object
         var s:Shape = new Shape();
         p.addChildAt(s,0);
         return s;
      }
      // [Comms] SubTextColor: -1 off-white (default), 0 - 12 the Horizon accent palette, 13 = SubTextHex
      private function hzcTextCol() : uint
      {
         var c:int = int(this.hzcCfg.SubTextColor);
         var hx:String = String(this.hzcCfg.SubTextHex);
         if(c == 13 && hx.length == 7 && hx.charAt(0) == "#") { var v:Number = parseInt(hx.substr(1),16); if(!isNaN(v)) { return uint(v); } }
         if(c >= 0 && c < HZC_ACC.length) { return uint(HZC_ACC[c]); }
         return HZC_TXT;
      }
      private function hzcDrawSpeaker(who:String) : void
      {
         var ts:Number = Number(this.hzcCfg.TextScale) * (HZC_LRG ? 1.25 : 1);
         var w:Number = Math.round(400 * ts);
         var h:Number = Math.round(86 * ts);
         var acc:uint = this.hzcAccent();
         this.hzcSpkBg = this.hzcFreshBg(this.hzcSpk,this.hzcSpkBg);
         var g:* = this.hzcSpkBg.graphics;
         this.hzcCard(g,w,h,14 * ts,0.8,acc,14 * ts,4 * ts);
         g.lineStyle(2 * ts,acc,0.7); g.beginFill(acc,0.08); g.drawCircle(46 * ts,43 * ts,26 * ts); g.endFill(); g.lineStyle();
         // original person glyph: head + shoulders
         g.beginFill(acc,0.9); g.drawCircle(46 * ts,36 * ts,7 * ts); g.endFill();
         g.beginFill(acc,0.9); g.drawRoundRect(34 * ts,46 * ts,24 * ts,12 * ts,12 * ts,12 * ts); g.endFill();
         this.hzcSet(this.hzcSpkName,who.toUpperCase(),"nm",20 * ts,0xE8F0F5,Math.round(20 * ts * 0.16),"left");
         this.hzcSpkName.x = Math.round(90 * ts); this.hzcSpkName.y = Math.round(16 * ts);
         this.hzcSet(this.hzcSpkSub,this.hzcLt("SPEAKING"),"nm",13 * ts,acc,Math.round(13 * ts * 0.14),"left");
         this.hzcSpkSub.x = Math.round(100 * ts); this.hzcSpkSub.y = Math.round(50 * ts);
         var cw:Number = this.hzcSpkSub.textWidth + 20 * ts;
         g.lineStyle(1,acc,0.45,true); g.beginFill(acc,0.16); g.drawRoundRect(90 * ts,48 * ts,cw,this.hzcSpkSub.textHeight + 6 * ts,20 * ts,20 * ts); g.endFill(); g.lineStyle();
         this.hzcSpkW = w;
         this.hzcSpkH = h;
      }
      // visible rect in this movie's coordinates
      private function hzcVis() : Rectangle
      {
         try
         {
            var vr:Rectangle = Extensions.visibleRect;
            if(vr != null && vr.width >= 100 && stage != null)
            {
               var tl:Point = globalToLocal(new Point(vr.left,vr.top));
               var br:Point = globalToLocal(new Point(vr.right,vr.bottom));
               if(br.x - tl.x >= 100) { return new Rectangle(tl.x,tl.y,br.x - tl.x,br.y - tl.y); }
            }
         }
         catch(e:Error) { }
         return new Rectangle(0,0,1920,1080);
      }
      // [Layout] edge-anchored value ("L40", "R-20", "C0", "T10", "B60"); same rules as the HUD (offset from the Screen Margin line)
      private function hzcAnchor(v:String, axis:String, size:Number, lo:Number, hi:Number) : Number
      {
         if(v == null || v.length < 2) { return NaN; }
         var a:String = v.charAt(0).toUpperCase();
         var d:Number = Number(v.substr(1).replace(/\s/g,""));
         var m:Number = Number(this.hzcCfg.Margin);
         if(isNaN(m)) { m = 40; }
         if(!isNaN(d))
         {
            if(axis == "x") { if(a == "L") { return lo + m + d; } if(a == "R") { return hi - m - size - d; } if(a == "C") { return (lo + hi) / 2 - size / 2 + d; } }
            else { if(a == "T") { return lo + m + d; } if(a == "B") { return hi - m - size - d; } if(a == "C") { return (lo + hi) / 2 - size / 2 + d; } }
         }
         var f:Number = Number(v);   // a legacy 0-1 fraction
         return !isNaN(f) && f >= 0 && f <= 1 ? lo + f * (hi - lo) : NaN;
      }
      private function hzcSnap(v:Number) : Number
      {
         var sh:Number = Number(this.hzcCfg.ScreenHeight);
         var pu:Number = sh >= 360 ? 1080 / sh : 1;
         return Math.round(v / pu) * pu;
      }
      private function hzcLayout() : void
      {
         var vr:Rectangle = this.hzcVis();
         var w:Number = this.hzcSubW > 0 ? this.hzcSubW : 1040;
         var h:Number = this.hzcSubH > 0 ? this.hzcSubH : 120;
         var mid:Number = vr.x + vr.width / 2;
         var pos:int = int(this.hzcCfg.SubPosition);
         var x:Number = this.hzcAnchor(String(this.hzcCfg.SubtitleX),"x",w,vr.x,vr.right);
         var y:Number = this.hzcAnchor(String(this.hzcCfg.SubtitleY),"y",h,vr.y,vr.bottom);
         var placed:Boolean = !isNaN(x) || !isNaN(y);
         var ox:Number = Number(this.hzcCfg.SubOffsetX);
         var oy:Number = Number(this.hzcCfg.SubOffsetY);
         if(isNaN(x)) { x = mid - w / 2; }
         if(isNaN(y)) { y = pos == 2 ? vr.y + 120 : (pos == 1 ? vr.y + vr.height * 0.8 - h : vr.bottom - 80 - h); }
         // v0.33: the F11 offsets apply on top of the default spot and of the ARRANGE position (+Y = up)
         x += isNaN(ox) ? 0 : ox;
         y -= isNaN(oy) ? 0 : oy;
         // vanilla lifts its subtitles in dialogue (-230, -290 on a narrow aspect); FixedInDialogue=0 follows that
         if(this.hzcInDlg && int(this.hzcCfg.FixedInDialogue) == 0 && !placed) { y -= vr.width / vr.height < 1.7 ? 290 : 230; }
         this.hzcSub.x = this.hzcSnap(Math.max(vr.x,Math.min(vr.right - w,x)));
         this.hzcSub.y = this.hzcSnap(Math.max(vr.y,Math.min(vr.bottom - h,y)));
         if(this.hzcSpk.visible)
         {
            var sw:Number = this.hzcSpkW > 0 ? this.hzcSpkW : 400;
            var sh:Number = this.hzcSpkH > 0 ? this.hzcSpkH : 86;
            var sx:Number = this.hzcAnchor(String(this.hzcCfg.SpeakerX),"x",sw,vr.x,vr.right);
            var sy:Number = this.hzcAnchor(String(this.hzcCfg.SpeakerY),"y",sh,vr.y,vr.bottom);
            if(isNaN(sx)) { sx = vr.right - 710; }
            if(isNaN(sy)) { sy = vr.y + 300; }
            this.hzcSpk.x = this.hzcSnap(Math.max(vr.x,Math.min(vr.right - sw,sx)));
            this.hzcSpk.y = this.hzcSnap(Math.max(vr.y,Math.min(vr.bottom - sh,sy)));
         }
      }

      // ---------- v0.32 mission toast (mockup v032/mockups/mission_toast_v032.png) ----------
      // Reads the same QuestUpdateData the vanilla banner reads (subscribed after it). The vanilla QuestUpdate clips keep
      // running (sounds, the SET MISSION ACTIVE hold input, timers); only their alpha is 0 while MissionToast=1.
      // That alpha hides the hold hint. hzcHoldHint copies it onto the Horizon card for the quest the game's button is
      // offering. The hold still belongs to that button: it dispatches HUDNotification_SetMissionActive. This movie does not.
      private function hzcToastOn() : Boolean
      {
         return this.hzcIniState != 0 && int(this.hzcCfg.MissionToast) == 1;
      }
      private function hzcOnQuest(ev:FromClientDataEvent) : void
      {
         try
         {
            var a:* = ev != null && ev.data != null ? ev.data.QuestUpdatesA : null;
            if(a == null || a.length == 0) { return; }
            var i:int = 0;
            while(i < a.length)
            {
               try { this.hzcLogQuest(a[i]); } catch(eLg:Error) { }
               if(this.hzcIniState == 0) { if(this.hzcTstPend.length < 16) { this.hzcTstPend.push(a[i]); } }
               else if(this.hzcToastOn()) { this.hzcToastFrom(a[i]); }
               i++;
            }
            this.hzcRefreshAlphas();
         }
         catch(e:Error) { }
      }
      // after an ini read: pending updates become toasts (or are dropped when the toast is off: vanilla showed them)
      private function hzcToastApply() : void
      {
         var p:Array = this.hzcTstPend;
         this.hzcTstPend = [];
         if(!this.hzcToastOn())
         {
            while(this.hzcTsts.length > 0) { this.hzcToastKill(0); }
            this.hzcToastVis();
            return;
         }
         for each(var d:Object in p) { this.hzcToastFrom(d); }
         this.hzcToastLayout();
         this.hzcToastVis();
      }
      private function hzcIsOpt(s:String) : Boolean
      {
         var re:RegExp = new RegExp("^\\s*[(\\[]?\\s*optional\\b","i");
         return re.test(s) || s.toLowerCase().indexOf("(optional)") >= 0;
      }
      private function hzcOptText(s:String) : String
      {
         var lead:RegExp = new RegExp("^\\s*[(\\[]?\\s*optional\\s*[)\\]]?\\s*[:\\-]?\\s*","i");
         var mid:RegExp = new RegExp("\\s*\\(optional\\)\\s*","i");
         var t:String = s.replace(lead,"").replace(mid," ").replace(/^\s+|\s+$/g,"");
         return "Optional: " + t;
      }
      // Purpose: a new quest, or a new miscellaneous objective, may show the hold when that quest is not already active.
      // The game still shows only one button at a time. hzcHoldHint copies it for the quest that button is on.
      // One Small Step is not special.
      // Inputs: one QuestUpdatesA entry. Outputs: true when this entry is allowed to grow the hint.
      // Dependencies: QuestMessage. Author: Moragar. Last modified: 2026-12-05.
      private function hzcHoldEligible(d:Object) : Boolean
      {
         if(d == null || d.bActiveQuest === true) { return false; }
         var t:uint = uint(d.uType);
         if(t == QuestMessage.QUEST_ADDED) { return true; }
         return t == QuestMessage.OBJECTIVE_ADDED && d.bIsMiscQuest === true;
      }
      // Purpose: read one text field along a clip path. A "$..." token is still the untranslated source string.
      // Inputs: a button clip and a child path. Outputs: trimmed text, or "".
      // Dependencies: none. Author: Moragar. Last modified: 2026-12-05.
      private function hzcBtnText(d:Object, path:Array) : String
      {
         var o:Object = d;
         var i:int = 0;
         while(o != null && i < path.length)
         {
            try { o = o[path[i]]; } catch(ePath:Error) { return ""; }
            i++;
         }
         if(o == null) { return ""; }
         var t:String = "";
         try { t = o.text != null ? String(o.text) : ""; } catch(eTxt:Error) { return ""; }
         t = t.replace(/^\s+|\s+$/g,"");
         if(t.length == 0 || t.charAt(0) == "$") { return ""; }
         return t;
      }
      // Purpose: the key glyph is a short string on the PC button. The label is a longer field, so a long string is not a key.
      // Inputs: the PC button clip. Outputs: the key text, or "".
      // Dependencies: hzcBtnText. Author: Moragar. Last modified: 2026-12-05.
      private function hzcKeyText(d:Object, depth:int) : String
      {
         if(d == null || depth < 0) { return ""; }
         var direct:String = this.hzcBtnText(d, []);
         if(direct.length > 0 && direct.length <= 16) { return direct; }
         var n:int = 0;
         try { n = int(d.numChildren); } catch(eN:Error) { return ""; }
         if(n > 6) { n = 6; }
         var i:int = 0;
         while(i < n)
         {
            var c:Object = null;
            try { c = d.getChildAt(i); } catch(eC:Error) { c = null; }
            var s:String = this.hzcKeyText(c, depth - 1);
            if(s.length > 0) { return s; }
            i++;
         }
         return "";
      }
      // Purpose: a controller glyph character from the game's button, as a readable key name.
      // Inputs: ConsoleButton text. Outputs: the mapped name, or "" when the glyph is unknown.
      // Dependencies: HZC_PADK. Does not substitute a guessed letter. Author: Moragar. Last modified: 2026-12-05.
      private function hzcPadKey(raw:String) : String
      {
         if(raw == null || raw.length == 0) { return ""; }
         if(raw.length == 1) { var k1:* = HZC_PADK[raw]; return k1 != undefined ? String(k1) : ""; }
         var sep:String = raw.length == 3 && raw.charAt(1) == "/" ? "/" : (raw.length == 5 && raw.substr(1,3) == " + " ? "+" : "");
         if(sep.length == 0) { return ""; }
         var ka:* = HZC_PADK[raw.charAt(0)];
         var kb:* = HZC_PADK[raw.charAt(raw.length - 1)];
         if(ka == undefined || kb == undefined) { return ""; }
         return String(ka) + sep + String(kb);
      }
      // Purpose: true when the game is showing the controller button rather than the keyboard key.
      // Inputs: the hold button clip. Outputs: true only when a console clip is visible.
      // Dependencies: none. Author: Moragar. Last modified: 2026-12-05.
      private function hzcConsoleOn(btn:Object) : Boolean
      {
         if(btn == null) { return false; }
         var names:Array = ["ConsoleButtonInstance_mc","ConsoleButton_mc"];
         var i:int = 0;
         while(i < names.length)
         {
            var c:Object = null;
            try { c = btn[names[i]]; } catch(eC:Error) { c = null; }
            if(c != null && c.visible == true) { return true; }
            i++;
         }
         return false;
      }
      // Purpose: true when a text field is on screen through its parents.
      // Inputs: the field and the button that owns it. Outputs: true only when every clip up to the button is visible.
      // Dependencies: none. Author: Moragar. Last modified: 2026-12-06.
      private function hzcShownIn(d:DisplayObject, top:*) : Boolean
      {
         try { var c:DisplayObject = d; while(c != null && c != top) { if(c.visible === false) { return false; } c = c.parent; } return d != null; } catch(e:Error) { }
         return false;
      }
      // Purpose: true when the last input device is keyboard and mouse.
      // Inputs: IMenu.uiController (0 = PLATFORM_PC_KB_MOUSE), which the game updates through OnControlMapChanged.
      // Outputs: true for keyboard and mouse, and before the game has sent a controller value. Author: Moragar.
      private function hzcKbm() : Boolean
      {
         try { return !this.IsControllerValueValid() || this.uiController == 0; } catch(eKbm:Error) { }
         return true;
      }
      // Purpose: the hold row's font size: the agreed 13 px, not scaled with the toast. Author: Moragar.
      private function hzcHoldFs() : Number { return 13; }
      // Purpose: the key the game's hold button is actually showing.
      // On PC, Starfield 1.16.244 maps this hold to QuickMission. The compiled default is keyboard L
      // (0x4C) and the gamepad Menu/Start button (0x10010). ControlMap_Custom does not remap it.
      // The PC text field is the key the game resolved. It wins whenever it is shown, including when
      // the console clip is also flagged visible. The console glyph is used only when its field is
      // shown and the PC field is not. Accept ("A" / "a") is not this hold: that glyph is Menu/Start.
      // An unknown glyph is not a key. An empty result is not the fallback; the toast frame uses L
      // when the look ends with nothing, so a late PC field can still arrive during the eight frames.
      // The movie does not dispatch HUDNotification_SetMissionActive. HUDMessagesMenu.ProcessUserEvent
      // forwards the user-event name, unchanged, to each QuestUpdate while IsShowingInputButton is true.
      // Holding L is the game's QuickMission event on that path. The hold button stays at alpha 1
      // (hzcMuteBanner) so Scaleform does not drop the hold. This movie does not listen for the key code.
      // Inputs: HoldButton_mc. Outputs: the key text, or "".
      // Dependencies: hzcBtnText, hzcKeyText, hzcPadKey, hzcShownIn. Author: Moragar. Last modified: 2026-12-06.
      private function hzcHoldKey(btn:Object) : String
      {
         if(btn == null) { return ""; }
         var pc:String = this.hzcBtnText(btn, ["PCButtonInstance_mc","PCButton_tf"]);
         var pcField:DisplayObject = null;
         try { pcField = btn.PCButtonInstance_mc.PCButton_tf as DisplayObject; } catch(ePf:Error) { pcField = null; }
         if(pc.length == 0) { pc = this.hzcBtnText(btn, ["PCButtonInstance_mc","Text_tf"]); }
         if(pc.length == 0)
         {
            pc = this.hzcBtnText(btn, ["PCButton_mc","ButtonInstance_mc","PCButton_tf"]);
            try { if(pcField == null) { pcField = btn.PCButton_mc.ButtonInstance_mc.PCButton_tf as DisplayObject; } } catch(ePf2:Error) { }
         }
         if(pc.length == 0)
         {
            pc = this.hzcBtnText(btn, ["PCButton_mc","PCButton_tf"]);
            try { if(pcField == null) { pcField = btn.PCButton_mc.PCButton_tf as DisplayObject; } } catch(ePf3:Error) { }
         }
         if(pc.length == 0) { try { pc = this.hzcKeyText(btn.PCButtonInstance_mc, 2); pcField = btn.PCButtonInstance_mc as DisplayObject; } catch(eKey:Error) { pc = ""; } }
         var pcOn:Boolean = pc.length > 0 && (pcField == null || this.hzcShownIn(pcField, btn));
         var cs:String = this.hzcBtnText(btn, ["ConsoleButtonInstance_mc","ConsoleButton_tf"]);
         var csField:DisplayObject = null;
         try { csField = btn.ConsoleButtonInstance_mc.ConsoleButton_tf as DisplayObject; } catch(eCf:Error) { csField = null; }
         if(cs.length == 0) { cs = this.hzcBtnText(btn, ["ConsoleButtonInstance_mc","Text_tf"]); }
         if(cs.length == 0)
         {
            cs = this.hzcBtnText(btn, ["ConsoleButton_mc","ButtonInstance_mc","ConsoleButton_tf"]);
            try { if(csField == null) { csField = btn.ConsoleButton_mc.ButtonInstance_mc.ConsoleButton_tf as DisplayObject; } } catch(eCf2:Error) { }
         }
         if(cs.length == 0)
         {
            cs = this.hzcBtnText(btn, ["ConsoleButton_mc","ConsoleButton_tf"]);
            try { if(csField == null) { csField = btn.ConsoleButton_mc.ConsoleButton_tf as DisplayObject; } } catch(eCf3:Error) { }
         }
         var csOn:Boolean = cs.length > 0 && csField != null && this.hzcShownIn(csField, btn);
         // 0.44.1: the device is the game's own last-input signal (IMenu.uiController, set by OnControlMapChanged),
         // not which button clip happens to be flagged visible. On keyboard and mouse the cap is the PC key the game
         // resolved (or "" so the toast falls back to L), never a controller glyph.
         if(this.hzcKbm()) { return pc; }
         if(pcOn && !csOn) { return pc; }
         if(!csOn) { return ""; }
         var mapped:String = this.hzcPadKey(cs);
         if(mapped == "A") { return "MENU"; }
         if(mapped.length > 0) { return mapped; }
         var up:String = cs.toUpperCase();
         if(up == "MENU" || up == "START") { return "MENU"; }
         return "";
      }
      // Purpose: the hold hint for the quest the game's SetMissionActive button is showing.
      // The key is hzcHoldKey. Keyboard text is the key the game resolved (QuickMission, L by default).
      // A controller glyph is used only when that field is the one on screen, and Accept is shown as MENU.
      // Holding that key runs the button's hold callback, which dispatches HUDNotification_SetMissionActive
      // with questID and instanceID. The tap is hidden and opens the mission menu (keyboard) or the data menu (controller).
      // Inputs: the quest id on the Horizon toast. Outputs: {key, label}, or null when this quest has no button.
      // Dependencies: the live QuestUpdate. This function does not dispatch the event and does not call Quest.SetActive.
      // Author: Moragar. Last modified: 2026-12-05.
      private function hzcHoldHint(qid:*) : Object
      {
         if(qid == undefined || qid == null) { return null; }
         var i:int = 0;
         while(i < numChildren)
         {
            var c:DisplayObject = getChildAt(i);
            i++;
            var qUp:QuestUpdate = c as QuestUpdate;
            if(qUp == null || !qUp.IsShowingInputButton() || !qUp.IsShowingThisQuest({"uQuestID":qid})) { continue; }
            var btn:Object = null;
            try { btn = qUp.SetMissionActiveButton_mc.HoldButton_mc; } catch(eBtn:Error) { btn = null; }
            if(btn == null) { return null; }
            var label:String = this.hzcBtnText(btn, ["LabelInstance_mc","Label_tf"]);
            if(label.length == 0) { label = this.hzcLt("SET MISSION ACTIVE"); }
            var key:String = this.hzcHoldKey(btn);
            return {"key":key,"label":label};
         }
         return null;
      }
      // Purpose: the game shows one hold button at a time. A toast that is not that quest should not keep looking.
      // Inputs: none. Outputs: true when any quest update is showing the button.
      // Dependencies: QuestUpdate.IsShowingInputButton. Author: Moragar. Last modified: 2026-12-05.
      private function hzcHoldTaken() : Boolean
      {
         var i:int = 0;
         while(i < numChildren)
         {
            var qUp:QuestUpdate = getChildAt(i) as QuestUpdate;
            i++;
            if(qUp != null && qUp.IsShowingInputButton()) { return true; }
         }
         return false;
      }
      private function hzcToastFrom(d:Object) : void
      {
         if(d == null) { return; }
         var t:uint = uint(d.uType);
         var st:int = -1;
         if(t == QuestMessage.QUEST_ADDED) { st = 1; }
         else if(t == QuestMessage.QUEST_COMPLETED) { st = 3; }
         else if(t == QuestMessage.QUEST_FAILED) { st = 4; }
         else if(t == QuestMessage.OBJECTIVE_ADDED || t == QuestMessage.OBJECTIVE_FAILED) { st = 0; }
         else if(t == QuestMessage.OBJECTIVE_COMPLETED) { st = 2; }
         else if(t == QuestMessage.QUEST_SET_ACTIVE || t == QuestMessage.HDT_QUEST_TEXT_UPDATED) { st = 0; }
         if(st < 0) { return; }
         var title:String = d.strQuestName != null ? String(d.strQuestName) : "";
         var want:String = st == 2 ? "bCompleted" : (t == QuestMessage.OBJECTIVE_FAILED ? "bFailed" : (st == 0 ? "bAdded" : ""));
         var main:String = "";
         var opt:String = "";
         var first:String = "";
         var obs:* = d.ObjectiveDataA;
         var j:int = 0;
         while(obs != null && j < obs.length)
         {
            var o:Object = obs[j];
            j++;
            if(o == null || Boolean(o.bDormant)) { continue; }
            var tx:String = o.strObjectiveText != null ? String(o.strObjectiveText) : "";
            if(tx.length == 0) { continue; }
            var hit:Boolean = want.length == 0 || Boolean(o[want]);
            if(this.hzcIsOpt(tx)) { if(opt.length == 0 && hit) { opt = this.hzcOptText(tx); } continue; }
            if(first.length == 0) { first = tx; }
            if(hit && main.length == 0) { main = tx; }
         }
         if(main.length == 0 && st != 3 && st != 4) { main = first; }
         if(main.length == 0 && opt.length > 0) { main = opt; opt = ""; }
         var q:String = d.uQuestID != undefined ? String(d.uQuestID) : title;
         var now:int = getTimer();
         // the game often sends "quest added" + "objective added" (or objective + quest complete) together: one card
         for each(var e:Object in this.hzcTsts)
         {
            if(e.q == q && now - int(e.t0) < 2500)
            {
               if(int(HZC_TST_PRIO[st]) >= int(HZC_TST_PRIO[int(e.st)])) { e.st = st; if(main.length > 0) { e.line = main; } }
               else if(String(e.line).length == 0) { e.line = main; }
               if(String(e.sub).length == 0) { e.sub = opt; }
               if(title.length > 0) { e.title = title; }
               if(d.uQuestID != undefined) { e.qid = d.uQuestID; }
               var partsM:Object = this.hzcHoldHint(e.qid);
               var labM:String = partsM != null ? String(partsM.label) : "";
               var keyM:String = partsM != null ? String(partsM.key) : "";
               // An empty key is not finished. Keep looking for up to 8 frames, and do not paint a line that would hide a later key.
               if(keyM.length == 0 && this.hzcHoldEligible(d) && !(labM.length == 0 && this.hzcHoldTaken()))
               {
                  if(String(e.hintKey).length == 0) { e.hint = ""; e.hintKey = ""; e.holdN = 0; }
               }
               else { e.hint = labM; e.hintKey = keyM; e.holdN = -1; }
               e.t0 = now;
               this.hzcToastDraw(e);
               this.hzcToastLayout();
               return;
            }
         }
         var s:Sprite = new Sprite();
         var qid:* = d.uQuestID != undefined ? d.uQuestID : null;
         var partsN:Object = this.hzcHoldHint(qid);
         var hint:String = partsN != null ? String(partsN.label) : "";
         var hintKey:String = partsN != null ? String(partsN.key) : "";
         var holdN:int = -1;
         // Same wait as a merged toast: a label with no key stays unpainted until the key arrives or the 8 frames end.
         if(hintKey.length == 0 && this.hzcHoldEligible(d) && !(hint.length == 0 && this.hzcHoldTaken())) { hint = ""; hintKey = ""; holdN = 0; }
         var n:Object = {"s":s,"q":q,"qid":qid,"st":st,"title":title,"line":main,"sub":opt,"hint":hint,"hintKey":hintKey,"holdN":holdN,"t0":now,"h":0,"bar":null,"w":0};
         this.hzcTsts.unshift(n);   // newest on top
         this.hzcTstLayer.addChild(s);
         var mx:int = Math.max(1,Math.min(5,int(this.hzcCfg.MissionToastMax)));
         while(this.hzcTsts.length > mx) { this.hzcToastKill(this.hzcTsts.length - 1); }
         this.hzcToastDraw(n);
         this.hzcToastLayout();
         this.hzcToastVis();
         if(!this.hzcTstTick) { this.hzcTstTick = true; addEventListener(Event.ENTER_FRAME,this.hzcToastFrame); }
      }
      private function hzcToastKill(i:int) : void
      {
         var e:Object = this.hzcTsts[i];
         this.hzcTsts.splice(i,1);
         try { if(e && e.s && Sprite(e.s).parent == this.hzcTstLayer) { this.hzcTstLayer.removeChild(Sprite(e.s)); } } catch(err:Error) { }
      }
      private function hzcToastCol(st:int) : uint
      {
         if(st == 2 || st == 3) { return HZC_GRN; }
         if(st == 4) { return HZC_RED; }
         return this.hzcAccent();
      }
      // v0.34: MissionToastScale -1 = the global HUD SCALE, else the toast's own size (HUD SCALE no longer applies to it)
      private function hzcToastSize() : Number
      {
         var v:Number = Number(this.hzcCfg.MissionToastScale);
         if(!isNaN(v) && v > 0) { return Math.max(0.6,Math.min(1.6,v)); }
         var g:Number = Number(this.hzcCfg.HudScale);
         return isNaN(g) || g <= 0 ? 1 : Math.max(0.7,Math.min(1.4,g));
      }
      private function hzcToastScale() : Number { return Number(this.hzcCfg.TextScale) * (HZC_LRG ? 1.25 : 1) * this.hzcToastSize(); }
      // one-line field cut to maxW with "..."
      private function hzcFit(tf:TextField, maxW:Number) : void
      {
         if(tf.textWidth <= maxW) { return; }
         var s:String = tf.text;
         var f:TextFormat = tf.getTextFormat();
         var n:int = s.length;
         while(n > 1)
         {
            n--;
            tf.text = s.substr(0,n).replace(/\s+$/,"") + "...";
            tf.setTextFormat(f);
            if(tf.textWidth <= maxW) { return; }
         }
      }
      // Purpose: width and height of the key cap from the field hzcSet just filled.
      // The face is whatever hzcSet chose (the player's Font, then the language fallback).
      // 0.44.1 round 4: the cap is the height of the text line (the measured line plus padY = 1 px on each
      // side) with an even padX = 5 px on the left and right. It used to add 7 px above and below and 11 px at the
      // sides at 13 px, so the cap was about twice the line. The cap is our own drawing on our own toast sprite:
      // the game's HoldButton_mc art is muted and its scale never reaches it.
      // 0.44.1 round 5: padY 2 and padX 6, so the key's field (th + 4) and the inset ring (hzcCapDraw) fit the cap.
      // Inputs: the key field and the row's font size. Outputs: w, h, tw, th.
      // Dependencies: none. Author: Moragar. Last modified: 2026-12-07.
      private function hzcKeyBox(t:TextField, hs:Number) : Object
      {
         var padX:Number = 6;
         var padY:Number = 2;   // 0.44.1 round 5: was 1; the key's text field (line + 4 px gutter) now fits inside the ring
         var tw:Number = Math.ceil(t.textWidth);
         var th:Number = Math.ceil(t.textHeight);
         var fw:Number = Number(t.width) - 4;   // 0.44.1 round 6: the auto-sized field's own text width, when it is wider
         if(fw > tw) { tw = Math.ceil(fw); }
         if(!(tw > 0)) { tw = hs; }
         if(th < hs) { th = hs; }
         var ph:Number = th + padY * 2;
         var pw:Number = Math.max(ph,tw + padX * 2);
         return {"w":pw,"h":ph,"tw":tw,"th":th};
      }
      // Purpose: one key cap (toast hold row and tutorial card), drawn once per card draw.
      // 0.44.1 round 5: the cap's 1 px ring was stroked on the cap's outer edge (half of it outside the box) and the
      // key's text field (the line plus the 2 px gutter on each side, th + 4) was 2 px taller than the box (th + 2),
      // so it hung 1 px over the ring at the top and bottom and the ring cut through the key. The ring is now drawn
      // 0.5 px inside the box, and the box is the field's own height (hzcKeyBox padY 2), so the field, the key and the
      // whole ring sit inside the cap and inside the card. The key text size (hzcHoldFs, 13 px) is unchanged.
      // 0.44.1 round 6: the key was clipped on the right. Nothing on the card masks or covers the cap (the ring is
      // drawn on the card's own background shape, under every field), so the one thing that can cut the key is the
      // key's own field: it was a fixed box (autoSize NONE, width = the cap) and Flash cuts any glyph past its right
      // text edge (width - 2 px gutter); text wider than the box is laid out from the left, not centered, so the cut is
      // always on the right. The width came from a separate measuring pass, so any difference between that measure and
      // the drawn key (face, hinting, letter spacing) was cut off. The field now sizes itself to its text and is
      // centered on the cap by position, so it can never cut the key. The cap's left edge is a whole pixel, so the
      // 1 px ring and the key share one grid (the toast passed a fractional x after the measured HOLD word).
      // 0.44.1 round 7: the RIGHT edge of the ring was missing, not the key (pixels of an in-game capture: the 1 px right
      // column of the cap sat at the fill level for the whole straight part between the corner arcs, 22 of 22 rows,
      // while the left column stayed at ring level on every row). drawRoundRect strokes one closed path that starts and
      // ends on the right edge, and the game's renderer drops that last, closing segment (the v0.40.2 note in the scanner
      // key cap, hzsKeycap, says the same); one call for ring and fill did not cure it. The fill stays a drawRoundRect
      // with no stroke; the ring is its own open path (hzcCapRing) that starts on the top edge and draws its first
      // segment twice, so no segment that matters is the one the renderer drops.
      // Inputs: card graphics, the key field, cap left / top / width / height, the measured line height, key, size.
      // Outputs: the ring and fill on g; the field sized and placed. Dependencies: hzcSet. Author: Moragar.
      // Last modified: 2026-12-07.
      private function hzcCapDraw(g:*, kt:TextField, x:Number, y:Number, kw:Number, kh:Number, th:Number, key:String, hs:Number) : void
      {
         var word:uint = 0xC9D7DE;
         var r:Number = Math.min(kh,8) / 2;
         var x0:Number = Math.round(x);
         var y0:Number = Math.round(y);
         g.lineStyle();
         g.beginFill(word,0.12);
         g.drawRoundRect(x0 + 0.5,y0 + 0.5,kw - 1,kh - 1,r * 2 - 1,r * 2 - 1);
         g.endFill();
         this.hzcCapRing(g,x0 + 0.5,y0 + 0.5,kw - 1,kh - 1,r - 0.5,word,0.9);
         // 0.44.1 round 6: the field sizes itself to the key (no fixed box to cut it) and is centered on the cap
         kt.autoSize = flash.text.TextFieldAutoSize.LEFT;
         kt.embedFonts = true;
         this.hzcSet(kt,key,"hnm",hs,0xF4F8FA,0.4,"left");
         kt.x = x0 + Math.round((kw - kt.width) / 2);
         kt.y = Math.round(y0 + (kh - (th + 4)) / 2);
      }
      // Purpose: the 1 px ring of a key cap as an open path (never a closed drawRoundRect stroke, see hzcCapDraw).
      // The path starts at the middle of the top edge, runs clockwise on straight lines and 45 degree quadratic curves
      // (two per corner), comes back to the start, and repeats the first segment, so the renderer's dropped last segment
      // is a copy. Every point is inside [x, x + w] x [y, y + h]. Edge-driven: runs once per card draw.
      // Inputs: graphics, ring box left / top / width / height, corner radius, color, alpha. Outputs: the stroke on g.
      // Dependencies: none. Author: Moragar. Last modified: 2026-12-07.
      private function hzcCapRing(g:*, x:Number, y:Number, w:Number, h:Number, rad:Number, col:uint, a:Number) : void
      {
         var c:Number = Math.max(0,Math.min(rad,Math.min(w,h) / 2));
         var k:Number = 0.41421356 * c;
         var m:Number = 0.70710678 * c;
         var l:Number = x;
         var rt:Number = x + w;
         var t:Number = y;
         var b:Number = y + h;
         var mx:Number = Math.round(x + w / 2);
         g.lineStyle(1,col,a,true);
         g.moveTo(mx,t);
         g.lineTo(rt - c,t);
         g.curveTo(rt - c + k,t,rt - c + m,t + c - m);
         g.curveTo(rt,t + c - k,rt,t + c);
         g.lineTo(rt,b - c);
         g.curveTo(rt,b - c + k,rt - c + m,b - c + m);
         g.curveTo(rt - c + k,b,rt - c,b);
         g.lineTo(l + c,b);
         g.curveTo(l + c - k,b,l + c - m,b - c + m);
         g.curveTo(l,b - c + k,l,b - c);
         g.lineTo(l,t + c);
         g.curveTo(l,t + c - k,l + c - m,t + c - m);
         g.curveTo(l + c - k,t,l + c,t);
         g.lineTo(mx,t);
         g.lineTo(rt - c,t);
         g.lineStyle();
      }
      // Purpose: the hold line, drawn once from hzcToastDraw. HOLD, a key-cap pill, and the action label.
      // The pill matches the Settings footer key cap: a rounded box, a light fill, and a 1 px ring.
      // No key means the words only. The face is the player's Font setting through hzcSet
      // (Game font, Exo 2, Saira, Horizon Stellar, or Titillium Web, then the per-language
      // fallback, and the game font for Japanese and Chinese). The pill is sized from the
      // measured text in that face. 13 px (hzcHoldFs), in the HUD font (roles hnm / hrg).
      // Inputs: the toast sprite and its card graphics, the text column, the row top, the column width,
      // the toast scale, the game's key text, and the action label.
      // Outputs: the fields and the pill on that sprite. Dependencies: hzcField, hzcSet, hzcKeyBox, hzcFit, hzcLt.
      // Author: Moragar. Last modified: 2026-12-06.
      private function hzcHoldRow(s:Sprite, g:*, x:Number, y:Number, maxW:Number, z:Number, key:String, label:String) : void
      {
         var hs:Number = this.hzcHoldFs();
         var pillH:Number = Math.ceil(hs * 1.25) + 4;   // 0.44.1 round 5: no cap = one 13 px line plus the cap's 2 px padding
         var word:uint = 0xC9D7DE;
         var hold:TextField = this.hzcField(false);
         this.hzcSet(hold,this.hzcLt("HOLD"),"hrg",hs,word,0,"left");
         var kt:TextField = null;
         var box:Object = null;
         if(key != null && key.length > 0)
         {
            kt = this.hzcField(false);
            this.hzcSet(kt,key,"hnm",hs,0xF4F8FA,0.4,"left");
            box = this.hzcKeyBox(kt,hs);
            pillH = Number(box.h);
         }
         hold.x = x;
         hold.y = Math.round(y + (pillH - hold.textHeight) / 2 - 2);
         s.addChild(hold);
         var hx:Number = Math.round(x + hold.textWidth + 6 * z);   // 0.44.1 round 6: a whole pixel (hzcCapDraw)
         if(kt != null && box != null)
         {
            var kw:Number = Number(box.w);
            this.hzcCapDraw(g,kt,hx,y,kw,pillH,Number(box.th),key,hs);
            s.addChild(kt);
            hx += kw + Math.round(6 * z);
         }
         var lab:TextField = this.hzcField(false);
         this.hzcSet(lab,label,"hrg",hs,word,0,"left");
         var room:Number = maxW - (hx - x) - 4;   // 0.44.1 round 6: the label field's 2 px gutters stay inside the column
         if(room < 40) { room = 40; }
         this.hzcFit(lab,room);
         lab.x = hx;
         lab.y = Math.round(y + (pillH - lab.textHeight) / 2 - 2);
         s.addChild(lab);
      }
      // ---------- 0.44.1 round 4: tutorial hint card ([Comms] TutorialCard, default 1) ----------
      // Purpose: the game's tutorial and help tips (USE [W][A][S][D] TO MOVE. and every other tip the game sends to
      // its one TutorialTip clip through the "TutorialTips" data) drawn as a Horizon message card at the tip's own
      // top-center spot. Keys written as [W] are key caps in the toast hold-row style (hzcKeyBox, 13 px HUD font).
      // Change-driven: the card is built only when the tip text (or the settings) changes; an empty text removes it.
      // The game's clip is hidden only by a mask (one off-screen Sprite of our own, set once while the card is on);
      // its alpha, visibility and timeline are never written, so its open / dismiss animation keeps running.
      // A tip that is a raw $ key or carries an <img> button glyph is left to the game (no card, no mask).
      // Inputs: TutorialTips.sText, hzcCfg. Outputs: hzcTutCard. Dependencies: hzcCard, hzcV3Icon, hzcSet, hzcKeyBox.
      // Author: Moragar. Last modified: 2026-12-07.
      private var hzcTutText:String = "";
      private var hzcTutCard:Sprite = null;
      private var hzcTutLayer:Sprite = null;
      private var hzcTutClip:DisplayObject = null;
      private var hzcTutMask:Sprite = null;
      private var hzcTutPrev:DisplayObject = null;
      private var hzcTutMasked:Boolean = false;
      private var hzcTutOk:Boolean = false;
      private function hzcOnTut(e:FromClientDataEvent) : void
      {
         var t:String = "";
         try { if(e != null && e.data != null && e.data.sText != null) { t = String(e.data.sText); } else { return; } } catch(eT:Error) { return; }
         if(t == this.hzcTutText) { return; }   // the same tip again: no work
         this.hzcTutText = t;
         this.hzcTutApply();
      }
      private function hzcTutOn() : Boolean
      {
         return this.hzcIniState != 0 && int(this.hzcCfg.TutorialCard) == 1;
      }
      // the one clip the game shows tips in (an unnamed TutorialTip child of this menu); found once, kept
      private function hzcTutFind() : DisplayObject
      {
         if(this.hzcTutClip != null && this.hzcTutClip.parent == this) { return this.hzcTutClip; }
         this.hzcTutClip = null;
         var i:int = 0;
         while(i < numChildren)
         {
            var c:DisplayObject = getChildAt(i);
            i++;
            try { if(c is MovieClip && Object(c).TipText_mc != undefined && Object(c).TipTextBox_mc != undefined) { this.hzcTutClip = c; break; } } catch(eF:Error) { }
         }
         return this.hzcTutClip;
      }
      // the tip text the card can show, or "" when the game's own clip must show it
      private function hzcTutPlain(raw:String) : String
      {
         if(raw == null) { return ""; }
         if(raw.indexOf("<img") >= 0 || raw.indexOf("<IMG") >= 0) { return ""; }
         var t:String = raw.replace(/<br\s*\/?>/gi," ").replace(/<[^>]*>/g,"");
         t = t.split("&amp;").join("&").split("&lt;").join("<").split("&gt;").join(">").split("&quot;").join("\"").split("&apos;").join("'").split("&nbsp;").join(" ");
         t = t.split("\r").join(" ").split("\n").join(" ").replace(/\s+/g," ").replace(/^\s+|\s+$/g,"");
         if(t.length > 0 && t.charAt(0) == "$") { return ""; }
         return t;
      }
      // the text cut into words and [key] caps: {k: true for a cap, s, sp: a space before it}
      private function hzcTutParts(t:String) : Array
      {
         var out:Array = [];
         var re:RegExp = /\[([^\[\]]{1,14})\]/g;
         var last:int = 0;
         var sp:Boolean = false;
         var m:Object = re.exec(t);
         while(m != null)
         {
            sp = this.hzcTutWords(out,t.substring(last,int(m.index)),sp);
            var key:String = String(m[1]).replace(/^\s+|\s+$/g,"");
            if(key.length > 0) { out.push({"k":true,"s":key,"sp":sp}); sp = false; }
            last = int(m.index) + String(m[0]).length;
            m = re.exec(t);
         }
         this.hzcTutWords(out,t.substr(last),sp);
         return out;
      }
      private function hzcTutWords(out:Array, seg:String, sp:Boolean) : Boolean
      {
         if(seg.length == 0) { return sp; }
         var lead:Boolean = seg.charAt(0) == " ";
         var words:Array = seg.split(" ");
         var first:Boolean = true;
         for each(var w:String in words)
         {
            if(w.length == 0) { continue; }
            out.push({"k":false,"s":w,"sp":first ? (sp || lead) : true});
            first = false;
         }
         return seg.charAt(seg.length - 1) == " ";
      }
      // Purpose: the settings or the tip text changed. Builds, moves, or removes the card and sets the mask.
      // build the card for the current text, or fall back to the game's tip on any error
      private function hzcTutApply() : void
      {
         try { this.hzcTutBuild(); } catch(eB:Error) { this.hzcTutFail(); }
      }
      private function hzcTutBuild() : void
      {
         if(this.hzcTutCard != null && this.hzcTutCard.parent != null) { this.hzcTutCard.parent.removeChild(this.hzcTutCard); }
         this.hzcTutCard = null;
         this.hzcTutOk = false;
         var on:Boolean = this.hzcTutOn();
         var plain:String = on ? this.hzcTutPlain(this.hzcTutText) : "";
         // a tip the card cannot show (raw key, button glyph) or the card off: the game's clip shows
         if(!on || (this.hzcTutText.length > 0 && plain.length == 0)) { this.hzcTutUnmask(); return; }
         var tip:DisplayObject = this.hzcTutFind();
         if(tip == null) { this.hzcTutUnmask(); return; }
         if(plain.length == 0) { this.hzcTutOk = true; this.hzcTutMaskOn(tip); return; }   // dismissed: nothing to draw
         var c:Sprite = this.hzcTutDraw(plain);
         if(c == null) { this.hzcTutUnmask(); return; }
         if(this.hzcTutLayer == null)
         {
            this.hzcTutLayer = new Sprite();
            this.hzcTutLayer.mouseEnabled = false;
            this.hzcTutLayer.mouseChildren = false;
            addChild(this.hzcTutLayer);
         }
         var vr:Rectangle = this.hzcVis();
         var top:Number = NaN;
         try { var gp:Point = tip.localToGlobal(new Point(0,0)); top = this.globalToLocal(gp).y; } catch(eP:Error) { top = NaN; }
         var m:Number = Number(this.hzcCfg.Margin);
         if(isNaN(m)) { m = 40; }
         if(isNaN(top)) { top = vr.y + Math.max(28,m - 12); }
         c.x = this.hzcSnap(vr.x + (vr.width - Number(c.width)) / 2);
         c.y = this.hzcSnap(Math.max(vr.y + 8,Math.min(vr.bottom - 60,top)));
         this.hzcTutLayer.addChild(c);
         this.hzcTutCard = c;
         this.hzcTutOk = true;
         this.hzcTutMaskOn(tip);
      }
      // Purpose: one card in the v3 message-card style: the card panel, the accent bar, the round tile with the info
      // glyph, then the words and key caps laid out left to right, wrapped to the card width (up to 5 lines).
      // Inputs: the plain tip text. Outputs: the card sprite (not yet placed), or null.
      private function hzcTutDraw(t:String) : Sprite
      {
         var parts:Array = this.hzcTutParts(t);
         if(parts.length == 0) { return null; }
         var z:Number = this.hzcCardZ();
         var acc:uint = this.hzcAccent();
         var W:Number = Math.round(HZC_V3_W * z);
         var tx:Number = Math.round(80 * z);
         var maxW:Number = W - tx - Math.round(18 * z);
         var fs:Number = this.hzcV3Fs(16,z);
         var hs:Number = this.hzcHoldFs();
         var lineH:Number = Math.round(22 * z);
         var spW:Number = Math.round(5 * z);
         var capGap:Number = Math.round(3 * z);
         var c:Sprite = new Sprite();
         c.mouseEnabled = false;
         c.mouseChildren = false;
         var bg:Shape = new Shape();
         c.addChild(bg);
         var items:Array = [];
         var x:Number = 0;
         var ln:int = 0;
         var prevCap:Boolean = false;
         for each(var p:Object in parts)
         {
            var tf:TextField = this.hzcField(false);
            var w:Number = 0;
            var h:Number = 0;
            var th:Number = 0;
            if(p.k)
            {
               this.hzcSet(tf,String(p.s),"hnm",hs,0xF4F8FA,0.4,"left");
               var box:Object = this.hzcKeyBox(tf,hs);
               w = Number(box.w); h = Number(box.h); th = Number(box.th);
            }
            else
            {
               this.hzcSet(tf,String(p.s),"rg",fs,HZC_TXT,0,"left");
               w = Math.ceil(tf.textWidth); h = tf.height;
            }
            var gap:Number = x == 0 ? 0 : (p.sp ? spW : (p.k && prevCap ? capGap : Math.round(1 * z)));
            if(x > 0 && x + gap + w > maxW) { ln++; x = 0; gap = 0; }
            if(ln >= 5) { break; }
            items.push({"tf":tf,"k":p.k,"x":x + gap,"ln":ln,"w":w,"h":h,"th":th,"s":String(p.s)});
            x += gap + w;
            prevCap = Boolean(p.k);
         }
         var lines:int = ln + 1;
         if(lines > 5) { lines = 5; }
         // 0.44.1 round 5: a line is never shorter than its tallest key cap plus 1 px above and below
         for each(var itH:Object in items) { if(itH.k && Number(itH.h) + 2 > lineH) { lineH = Number(itH.h) + 2; } }
         var H:Number = Math.max(Math.round(56 * z),Math.round(23 * z + lines * lineH));
         var y0:Number = Math.round((H - (23 * z + lines * lineH)) / 2 + 10 * z);
         var g:* = bg.graphics;
         this.hzcCard(g,W,H,16 * z,this.hzcV3Fill(),acc,10 * z,3 * z);
         var cx:Number = Math.round(44 * z);
         var cy:Number = Math.round(Math.min(H / 2,44 * z));
         g.beginFill(0x060A0E,0.92); g.drawCircle(cx,cy,24 * z); g.endFill();
         g.lineStyle(1.4 * z,acc,0.45,true); g.drawCircle(cx,cy,19 * z); g.lineStyle();
         this.hzcV3Icon(g,"info",0,cx,cy,z,acc);
         for each(var it:Object in items)
         {
            var t2:TextField = TextField(it.tf);
            var ly:Number = y0 + int(it.ln) * lineH;
            var ix:Number = tx + Number(it.x);
            if(it.k)
            {
               var kh:Number = Number(it.h);
               var ky:Number = Math.round(ly + (lineH - kh) / 2);
               this.hzcCapDraw(g,t2,ix,ky,Number(it.w),kh,Number(it.th),String(it.s),hs);
            }
            else
            {
               t2.x = Math.round(ix);
               t2.y = Math.round(ly + (lineH - Number(it.h)) / 2);
            }
            c.addChild(t2);
         }
         return c;
      }
      private function hzcTutMaskOn(tip:DisplayObject) : void
      {
         if(tip == null) { return; }
         if(this.hzcTutMask == null)
         {
            var m:Sprite = new Sprite();
            m.mouseEnabled = false;
            m.graphics.beginFill(0,1);
            m.graphics.drawRect(0,0,1,1);
            m.graphics.endFill();
            m.x = -20000;
            m.y = -20000;
            addChild(m);
            this.hzcTutMask = m;
         }
         if(this.hzcTutMasked && tip.mask === this.hzcTutMask) { return; }
         this.hzcTutPrev = tip.mask;
         tip.mask = this.hzcTutMask;
         this.hzcTutMasked = true;
      }
      private function hzcTutUnmask() : void
      {
         if(!this.hzcTutMasked) { return; }
         this.hzcTutMasked = false;
         var tip:DisplayObject = this.hzcTutClip;
         try { if(tip != null && tip.mask === this.hzcTutMask) { tip.mask = this.hzcTutPrev; } } catch(eU:Error) { }
         this.hzcTutPrev = null;
      }
      // any error: no card, the game's tip shows (never a hidden hint)
      private function hzcTutFail() : void
      {
         try { if(this.hzcTutCard != null && this.hzcTutCard.parent != null) { this.hzcTutCard.parent.removeChild(this.hzcTutCard); } } catch(eR:Error) { }
         this.hzcTutCard = null;
         this.hzcTutOk = false;
         this.hzcTutUnmask();
      }
      private function hzcToastDraw(e:Object) : void
      {
         var s:Sprite = Sprite(e.s);
         while(s.numChildren > 0) { s.removeChildAt(0); }   // our own children only
         var z:Number = this.hzcToastScale();
         var st:int = int(e.st);
         var col:uint = this.hzcToastCol(st);
         var W:Number = Math.round(460 * z);
         var hasLine:Boolean = String(e.line).length > 0;
         var hasSub:Boolean = String(e.sub).length > 0;
         var hasHint:Boolean = String(e.hint).length > 0;
         // A toast with no hold line keeps the 66 / 88 height. The extra is the divider plus the hold row.
         // The row stays at least 13 px, so the added height follows that floor when the toast is scaled down.
         var H:Number = Math.round((hasLine ? 88 : 66) * z + (hasSub ? 22 * z : 0));
         var holdGap:Number = 10;   // 0.44.1 round 4: the even space above and below the divider, toast units
         if(hasHint)
         {
            var hsH:Number = this.hzcHoldFs();
            var hintH:Number = Math.ceil(hsH * 1.25) + 4;   // the same no-cap row height as hzcHoldRow
            var hintKey:String = String(e.hintKey);
            if(hintKey.length > 0)
            {
               var probe:TextField = this.hzcField(false);
               this.hzcSet(probe,hintKey,"hnm",hsH,0xF4F8FA,0.4,"left");
               hintH = Number(this.hzcKeyBox(probe,hsH).h);
            }
            // 0.44.1 round 4: the divider has holdGap above and below it (it used to sit 2 px under the line above
            // and 6 px over the row), and the card grows by the same amount. The bottom margin under the row is unchanged.
            H += Math.round(hintH + 12 * z + (2 * holdGap - 8) * z);
         }
         var bg:Shape = new Shape();
         s.addChild(bg);
         var g:* = bg.graphics;
         this.hzcCard(g,W,H,16 * z,0.8,col,10 * z,3 * z);
         // icon tile + state glyph (original vector art)
         var cx:Number = Math.round(44 * z);
         var cy:Number = Math.round((hasLine ? 44 : 33) * z);
         g.beginFill(0x060A0E,0.92); g.drawCircle(cx,cy,24 * z); g.endFill();
         g.lineStyle(1.4 * z,col,0.45,true); g.drawCircle(cx,cy,19 * z); g.lineStyle();
         this.hzcToastIcon(g,st,cx,cy,z,col);
         var tx:Number = Math.round(80 * z);
         var maxW:Number = W - tx - 18 * z;
         var hd:TextField = this.hzcField(true);
         this.hzcSet(hd,this.hzcLt(String(HZC_TST_HEAD[st])),"nm",13 * z,col,Math.round(13 * z * 0.18),"left");
         hd.x = tx; hd.y = Math.round(10 * z);
         s.addChild(hd);
         var tt:TextField = this.hzcField(true);
         this.hzcSet(tt,String(e.title).toUpperCase(),"nm",19 * z,0xF2F7F9,Math.round(19 * z * 0.12),"left");
         this.hzcFit(tt,maxW);
         tt.x = tx; tt.y = Math.round(27 * z);
         s.addChild(tt);
         if(hasLine)
         {
            var ln:TextField = this.hzcField(false);
            this.hzcSet(ln,String(e.line),"rg",16 * z,0x96A6AE,0,"left");
            this.hzcFit(ln,maxW);
            ln.x = tx; ln.y = Math.round(53 * z);
            s.addChild(ln);
         }
         if(hasSub)
         {
            var sb:TextField = this.hzcField(false);
            this.hzcSet(sb,String(e.sub),"rg",14 * z,0x6E7C84,0,"left");
            this.hzcFit(sb,maxW - 12 * z);
            sb.x = tx + Math.round(12 * z); sb.y = Math.round(75 * z);
            s.addChild(sb);
            var dy:Number = sb.y + sb.textHeight / 2 + 2;
            g.lineStyle(1.2,0x6E7C84,1,true);
            g.moveTo(tx + 4 * z,dy - 3.5 * z); g.lineTo(tx + 7.5 * z,dy); g.lineTo(tx + 4 * z,dy + 3.5 * z); g.lineTo(tx + 0.5 * z,dy); g.lineTo(tx + 4 * z,dy - 3.5 * z);
            g.lineStyle();
         }
         if(hasHint)
         {
            var rowY:Number = hasSub ? Math.round(93 * z) : (hasLine ? Math.round(73 * z) : Math.round(48 * z));
            var divY:Number = rowY + Math.round(holdGap * z);   // the same gap above and below the divider
            rowY = divY + Math.round(holdGap * z);
            g.lineStyle(1,0xFFFFFF,HZC_EDGE,true);
            g.moveTo(tx,divY);
            g.lineTo(tx + maxW,divY);
            g.lineStyle();
            this.hzcHoldRow(s,g,tx,rowY,maxW,z,String(e.hintKey),String(e.hint));
         }
         var bar:Shape = new Shape();
         bar.x = tx; bar.y = H - Math.round(10 * z);
         s.addChild(bar);
         e.bar = bar;
         e.w = W;
         e.h = H;
         e.bw = maxW;
         this.hzcToastBar(e,1);
      }
      private function hzcToastIcon(g:*, st:int, cx:Number, cy:Number, z:Number, col:uint) : void
      {
         if(st == 2 || st == 3)
         {
            g.lineStyle(2.4 * z,col,1,true,"normal","round","round");
            g.moveTo(cx - 7 * z,cy); g.lineTo(cx - 2 * z,cy + 5 * z); g.lineTo(cx + 8 * z,cy - 6 * z);
            g.lineStyle();
         }
         else if(st == 4)
         {
            g.lineStyle(2.4 * z,col,1,true,"normal","round");
            g.moveTo(cx - 6 * z,cy - 6 * z); g.lineTo(cx + 6 * z,cy + 6 * z);
            g.moveTo(cx + 6 * z,cy - 6 * z); g.lineTo(cx - 6 * z,cy + 6 * z);
            g.lineStyle();
         }
         else if(st == 1)
         {
            g.lineStyle(1.6 * z,col,1,true);
            g.moveTo(cx,cy - 10 * z); g.lineTo(cx + 10 * z,cy); g.lineTo(cx,cy + 10 * z); g.lineTo(cx - 10 * z,cy); g.lineTo(cx,cy - 10 * z);
            g.moveTo(cx - 4 * z,cy); g.lineTo(cx + 4 * z,cy);
            g.moveTo(cx,cy - 4 * z); g.lineTo(cx,cy + 4 * z);
            g.lineStyle();
         }
         else
         {
            g.beginFill(col,1);
            g.moveTo(cx,cy - 8 * z); g.lineTo(cx + 8 * z,cy); g.lineTo(cx,cy + 8 * z); g.lineTo(cx - 8 * z,cy); g.lineTo(cx,cy - 8 * z);
            g.endFill();
         }
      }
      // thin timer bar along the bottom: k = share of time left
      private function hzcToastBar(e:Object, k:Number) : void
      {
         var b:Shape = e.bar as Shape;
         if(b == null) { return; }
         var z:Number = this.hzcToastScale();
         var w:Number = Number(e.bw);
         var h:Number = Math.max(2,Math.round(2 * z));
         var col:uint = this.hzcToastCol(int(e.st));
         var g:* = b.graphics;
         g.clear();
         g.beginFill(0xFFFFFF,0.07); g.drawRoundRect(0,0,w,h,h,h); g.endFill();
         if(k > 0) { g.beginFill(col,0.67); g.drawRoundRect(0,0,Math.max(h,w * k),h,h,h); g.endFill(); }
      }
      private function hzcToastFrame(ev:Event) : void
      {
         try
         {
            var now:int = getTimer();
            var dur:Number = Math.max(2,Math.min(15,Number(this.hzcCfg.MissionToastTime))) * 1000;
            var i:int = this.hzcTsts.length - 1;
            var gone:Boolean = false;
            while(i >= 0)
            {
               var e:Object = this.hzcTsts[i];
               var age:Number = now - int(e.t0);
               if(age >= dur) { this.hzcToastKill(i); gone = true; }
               else
               {
                  var s:Sprite = Sprite(e.s);
                  s.alpha = age < 150 ? age / 150 : (dur - age < 300 ? (dur - age) / 300 : 1);
                  this.hzcToastBar(e,1 - age / dur);
                  // The key text can arrive a few frames after the label. Keep looking until it is non-empty, or 8 frames pass.
                  // A showing button with an empty key is not done. Another quest's button, with no label here, stops the look.
                  if(int(e.holdN) >= 0 && int(e.holdN) < 8)
                  {
                     e.holdN = int(e.holdN) + 1;
                     var partsF:Object = null;
                     try { partsF = this.hzcHoldHint(e.qid); } catch(eHold:Error) { partsF = null; }
                     var holdLine:String = partsF != null ? String(partsF.label) : "";
                     var holdKey:String = partsF != null ? String(partsF.key) : "";
                     // QuickMission's compiled keyboard default is L. Use it only when the look ends empty,
                     // so a PC field that arrives a few frames late still replaces this fallback.
                     // A controller falls back to its compiled default, the Menu / Start button.
                     if(holdLine.length > 0 && holdKey.length == 0 && int(e.holdN) >= 8) { holdKey = this.hzcKbm() ? "L" : "MENU"; }
                     // Paint once, when the key is ready or the short wait is over. Frames in between do not draw.
                     if(holdLine.length > 0 && (holdKey.length > 0 || int(e.holdN) >= 8))
                     {
                        e.hint = holdLine;
                        e.hintKey = holdKey;
                        e.holdN = -1;
                        this.hzcToastDraw(e);
                        this.hzcToastLayout();
                     }
                     else if(holdLine.length == 0 && (this.hzcHoldTaken() || int(e.holdN) >= 8)) { e.holdN = -1; }
                  }
               }
               i--;
            }
            if(gone) { this.hzcToastLayout(); }
            if(this.hzcTsts.length == 0) { this.hzcTstTick = false; removeEventListener(Event.ENTER_FRAME,this.hzcToastFrame); }
            this.hzcRefreshAlphas();   // vanilla never re-shows a banner under the toast
         }
         catch(err:Error) { }
      }
      // shown unless the scanner is open with [Scanner] HideQuestPopupsWhileScanning=1
      private function hzcToastVis() : void
      {
         if(this.hzcTstLayer == null) { return; }
         var hide:Boolean = this.hzcScan && int(this.hzcCfg.HideQuestPopupsWhileScanning) == 1;
         this.hzcTstLayer.visible = this.hzcToastOn() && !hide;
      }
      // HUD Messages box: default is the current column (layer at 0,0). A saved [Layout]
      // HudMessagesX/Y is an offset from that same default spot, so the fade coupling stays.
      // Home is the stable visible-rect default, not Messages_mc live bounds (those shift
      // when a line covers or fades).
      private function hzcMsgHome(vr:Rectangle, w:Number, h:Number) : Point
      {
         var x:Number = 40;
         var y:Number = 80;
         if(vr != null && !isNaN(vr.right))
         {
            x = vr.right - w - 40;
            y = vr.y + 80;
         }
         if(this.hzcRxDbgOn && !this.hzcMsgHomeLogged)
         {
            this.hzcMsgHomeLogged = true;
            var mx:String = "?";
            var my:String = "?";
            var bx:String = "?";
            var by:String = "?";
            var bw:String = "?";
            try
            {
               if(this.Messages_mc != null)
               {
                  mx = String(Math.round(Number(this.Messages_mc.x)));
                  my = String(Math.round(Number(this.Messages_mc.y)));
                  var r:Rectangle = this.Messages_mc.getBounds(this);
                  if(r != null && !isNaN(r.x)) { bx = String(Math.round(r.x)); by = String(Math.round(r.y)); bw = String(Math.round(r.width)); }
               }
            }
            catch(e0:Error) { }
            try { this.hzcRxDbgPush("hud messages home: x=" + Math.round(x) + " y=" + Math.round(y) + " clip=" + mx + "," + my + " bounds=" + bx + "," + by + " w=" + bw); } catch(eD:Error) { }
         }
         return new Point(x,y);
      }
      private function hzcMsgLayout() : void
      {
         if(this.hzcRxLayer == null || this.hzcCfg == null) { return; }
         var xs:String = String(this.hzcCfg.HudMessagesX);
         var ys:String = String(this.hzcCfg.HudMessagesY);
         var xd:Boolean = xs == "-1" || xs == "undefined" || xs == "null";
         var yd:Boolean = ys == "-1" || ys == "undefined" || ys == "null";
         if(xd && yd)
         {
            this.hzcRxLayer.x = 0;
            this.hzcRxLayer.y = 0;
            this.hzcMsgBox = null;
            return;
         }
         var vr:Rectangle = null;
         try { vr = this.hzcVis(); } catch(e1:Error) { vr = null; }
         if(vr == null) { this.hzcRxLayer.x = 0; this.hzcRxLayer.y = 0; this.hzcMsgBox = null; return; }
         var z:Number = this.hzcCardZ();
         var w:Number = Math.round(HZC_V3_W * z);   // 0.43.5: the v3 card box (the F11 stand-in is the same size)
         if(w < 280) { w = 280; }
         var h:Number = Math.round(88 * z);
         var home:Point = this.hzcMsgHome(vr,w,h);
         var x:Number = (xs == "-1" || xs == "undefined" || xs == "null") ? home.x : this.hzcAnchor(xs,"x",w,vr.x,vr.right);
         var y:Number = (ys == "-1" || ys == "undefined" || ys == "null") ? home.y : this.hzcAnchor(ys,"y",h,vr.y,vr.bottom);
         if(isNaN(x) || isNaN(y) || isNaN(home.x) || isNaN(home.y)) { this.hzcRxLayer.x = 0; this.hzcRxLayer.y = 0; this.hzcMsgBox = null; return; }
         x = Math.max(vr.x,Math.min(vr.right - w,x));
         y = Math.max(vr.y,Math.min(vr.bottom - h,y));
         this.hzcRxLayer.x = Math.round(x - home.x);
         this.hzcRxLayer.y = Math.round(y - home.y);
         // 0.43.4: the box is the ARRANGE stand-in; cards keep its anchored edge (unsaved axis: right / top, as before)
         var ax:String = xd ? "R" : xs.charAt(0).toUpperCase();
         if(ax != "L" && ax != "C" && ax != "R") { ax = "L"; }   // a legacy 0-1 fraction is a left / top spot
         var ay:String = yd ? "T" : ys.charAt(0).toUpperCase();
         if(ay != "T" && ay != "C" && ay != "B") { ay = "T"; }
         var bx:Number = Math.round(home.x);
         var by:Number = Math.round(home.y);
         var b:Object = this.hzcMsgBox;
         if(b == null || b.x != bx || b.y != by || b.w != w || b.h != h || b.ax != ax || b.ay != ay)
         {
            this.hzcMsgBox = {"x":bx,"y":by,"w":w,"h":h,"ax":ax,"ay":ay};
            this.hzcRxDirty = true;
         }
      }
      // 0.43.4: saved HUD MESSAGES spot: every card holds the box's anchored edge and grows away from it (L/C/R, T/C/B).
      // The first card sits on the edge; more cards stack away from it (down, or up for a B anchor, newest at the edge).
      // Runs only on an edge (a card drawn, shown, hidden, added or removed, or the box changed), never per frame.
      private function hzcRxArrPlace() : void
      {
         this.hzcRxDirty = false;
         var b:Object = this.hzcMsgBox;
         if(b == null) { return; }
         var vis:Array = [];
         for each(var e0:Object in this.hzcRx)
         {
            if(e0 != null && e0.st == 1 && e0.c != null && e0.c.visible == true) { vis.push(e0); }
         }
         var gap:Number = 8;
         var i:int = 0;
         var e:Object = null;
         var ew:Number = 0;
         var eh:Number = 0;
         var y:Number = 0;
         if(b.ay == "B")
         {
            y = Number(b.y) + Number(b.h);
            i = vis.length - 1;
            while(i >= 0)
            {
               e = vis[i];
               eh = Number(e.h);
               if(isNaN(eh)) { eh = 0; }
               y -= eh;
               e.c.y = Math.round(y);
               y -= gap;
               i--;
            }
         }
         else
         {
            y = Number(b.y);
            if(b.ay == "C" && vis.length > 0)
            {
               eh = Number(vis[0].h);
               y += (Number(b.h) - (isNaN(eh) ? 0 : eh)) / 2;
            }
            for each(var eT:Object in vis)
            {
               eh = Number(eT.h);
               if(isNaN(eh)) { eh = 0; }
               eT.c.y = Math.round(y);
               y += eh + gap;
            }
         }
         for each(var eX:Object in vis)
         {
            ew = Number(eX.w);
            if(isNaN(ew)) { ew = 0; }
            if(b.ax == "L") { eX.c.x = Math.round(Number(b.x)); }
            else if(b.ax == "C") { eX.c.x = Math.round(Number(b.x) + (Number(b.w) - ew) / 2); }
            else { eX.c.x = Math.round(Number(b.x) + Number(b.w) - ew); }
         }
      }
      // default spot top-center under the compass; [Layout] MissionToastX/Y anchor the newest card, the stack grows away
      // from the anchored edge (down, or up for a B anchor)
      private function hzcToastLayout() : void
      {
         if(this.hzcTsts.length == 0) { return; }
         var vr:Rectangle = this.hzcVis();
         var z:Number = this.hzcToastScale();
         var W:Number = Math.round(460 * z);
         var H0:Number = Math.round(88 * z);
         var m:Number = Number(this.hzcCfg.Margin);
         if(isNaN(m)) { m = 40; }
         var x:Number = this.hzcAnchor(String(this.hzcCfg.MissionToastX),"x",W,vr.x,vr.right);
         var ys:String = String(this.hzcCfg.MissionToastY);
         var y:Number = this.hzcAnchor(ys,"y",H0,vr.y,vr.bottom);
         if(isNaN(x)) { x = vr.x + vr.width / 2 - W / 2; }
         if(isNaN(y)) { y = vr.y + Math.max(28,m - 12) + 90; }
         var up:Boolean = ys.length > 1 && ys.charAt(0).toUpperCase() == "B";
         x = Math.max(vr.x,Math.min(vr.right - W,x));
         var gap:Number = Math.round(8 * z);
         var cy:Number = up ? y + H0 : y;
         for each(var e:Object in this.hzcTsts)
         {
            var s:Sprite = Sprite(e.s);
            var h:Number = Number(e.h);
            var top:Number = up ? cy - h : cy;
            s.x = this.hzcSnap(x);
            s.y = this.hzcSnap(Math.max(vr.y,Math.min(vr.bottom - h,top)));
            cy = up ? top - gap : top + h + gap;
         }
      }
      // ---------- v0.42.0 r2: companion reaction card ([Comms] ReactionCard) ----------
      // Category order is the past-tense form. loves/likes/dislikes/hates use the same slot, label, color, and chevrons.
      private static const HZC_RX_VERB:Array = ["loved","liked","disliked","hated"];
      private static const HZC_RX_LBL:Array = ["LOVED THAT","LIKED THAT","DISLIKED THAT","HATED THAT"];
      private static const HZC_RX_COL:Array = [0x4FD1B8,0x5EE3A1,0xF2A93B,0xFF5B5B];   // liked = the scanner's companion green (noted)
      private static const HZC_RX_DIR:Array = [2,1,-1,-2];
      // First word only (and the two-word "no one"). A later word such as a real name is allowed.
      private static const HZC_RX_NOT:Array = ["i","you","we","they","he","she","it","your","my","our","their","his","her","nobody","everyone","everybody","someone","somebody","none","all","some","the","a","an","crew","no one","who","not","people","this","that","many","most","each","several","both","what"];
      // A trailing period is a title or an initial, not a sentence. "Dr." and "J." match. "Okay." does not.
      private static const HZC_RX_TITLE:Array = ["dr","mr","mrs","ms","jr","sr","st","lt","capt","sgt","prof"];
      private static const HZC_RX_LABEL:uint = 0xC4D2D9;
      private static const HZC_RX_PAIR:int = 3000;  // a binding note and a DLL note of the same text pair inside this window
      private static const HZC_RX_VIS:int = 4000;    // unlinked cards only: shown time while the message slot is visible
      private static const HZC_RX_COOL:int = 5000;   // after three message misses, try the card again once this has passed
      private static const HZC_RX_STEP:int = 3;     // consecutive frames whose step threw, then the card turns off
      private var hzcRx:Array = [];          // {it, st, n, k, c, w, h, sig, key, t0, vis, tx, linked, src, paired, blamed, rebound, reboundAt}
      private var hzcRxGone:Array = [];      // {key, t0} linked binding cards that ended before their DLL note arrived
      private var hzcRxWait:Array = [];      // {it, f} text not ready yet
      // r6: identical messages while one is on screen are one card with an xN count (hzcRxSame). e.cnt = the count,
      // e.pend = game lines of the merged pushes not seen yet, e.dups = those lines once seen (covered, kept in the list).
      private var hzcRxPendN:int = 0;        // sum of e.pend; hzcRxLink looks for a merged line only while this is above 0
      private var hzcRxDupN:int = 0;         // sum of e.dups lengths; hzcRxLink skips a held line only while this is above 0
      private var hzcRxLayer:Sprite = null;
      private var hzcMsgHomeLogged:Boolean = false;
      // 0.43.4: the saved HUD MESSAGES box in layer units ({x,y,w,h,ax,ay}; null = unsaved, cards follow the game column)
      private var hzcMsgBox:Object = null;
      private var hzcRxDirty:Boolean = false;
      private var hzcRxRev:int = 0;          // 0.43.5: bumped when the settings text changes; a card drawn at another number is stale
      private var hzcRxOff:Boolean = false;  // after three message misses: lines stay the game's until the cooldown or a settings reload
      private var hzcRxOffAt:int = 0;
      private var hzcRxSkip:Boolean = true;  // true only while Subscribe may replay the cached value
      private var hzcRxSub:Boolean = false;
      private var hzcRxLast:int = 0;
      private var hzcRxFail:int = 0;         // misses in a row, one per message. A later success clears it.
      private var hzcRxStepN:int = 0;        // consecutive top-level step throws. Three turn the card off.
      private var hzcRxWhyLast:String = "";
      private var hzcRxSelf:String = "";   // one-time matcher self-test: "pass" or "fail"
      private var hzcAlerts:Array = [];    // 0.42.0.9: latest PersonalAlertsData rows, for a medical subtitle
      private static const HZC_CARD_AMB:uint = 0xF2A93B;
      private static const HZC_CARD_BG:uint = 0x0B0F14;
      private function hzcRxInit() : void
      {
         if(this.hzcRxLayer == null)
         {
            this.hzcRxLayer = new Sprite();
            this.hzcRxLayer.mouseEnabled = false;
            this.hzcRxLayer.mouseChildren = false;
            addChild(this.hzcRxLayer);
            addEventListener(Event.ADDED,this.hzcRxAdded);
            addEventListener(Event.ENTER_FRAME,this.hzcRxFrame);
         }
         if(this.hzcRxSub) { return; }
         this.hzcRxSub = true;
         this.hzcRxSkip = true;
         try { BSUIDataManager.Subscribe("HUDMessageData",this.hzcRxOnMsg); }
         catch(eSub:Error) { this.hzcRxSub = false; }
         this.hzcRxSkip = false;
         try { BSUIDataManager.Subscribe("PersonalAlertsData",this.hzcOnAlerts); } catch(eAl:Error) { }
         try { this.hzcRxSelfTest(); } catch(eSelf:Error) { this.hzcRxSelf = "fail"; }
      }
      private function hzcRxOn() : Boolean
      {
         return !this.hzcRxOff && this.hzcIniState != 0 && int(this.hzcCfg.ReactionCard) == 1 && this.Messages_mc != null;
      }
      // Present tense uses the same category as the past tense: card label, color, and chevrons.
      private function hzcRxVerb(v:String) : int
      {
         var s:String = v == null ? "" : v.toLowerCase();
         if(s == "loved" || s == "loves") { return 0; }
         if(s == "liked" || s == "likes") { return 1; }
         if(s == "disliked" || s == "dislikes") { return 2; }
         if(s == "hated" || s == "hates") { return 3; }
         return -1;
      }
      // Letters of a name word, for the pronoun, "and", "that", and verb checks. A title's period is not part of the word.
      private function hzcRxLead(w:String) : String
      {
         var s:String = w == null ? "" : w.toLowerCase();
         while(s.length > 0 && s.charAt(s.length - 1) == ".") { s = s.substr(0,s.length - 1); }
         return s;
      }
      // A-Z, a-z, or Latin-1 / Latin Extended (U+00C0 through U+024F). charCodeAt, not a regex:
      // Scaleform compiles AS3 RegExp with PCRE, and the pattern text keeps a literal \u (FFDec does not expand it).
      private function hzcRxLetter(c:int) : Boolean
      {
         return (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || (c >= 0xC0 && c <= 0x24F);
      }
      // Apostrophe, right single quotation mark, or hyphen.
      private function hzcRxMark(c:int) : Boolean
      {
         return c == 0x27 || c == 0x2019 || c == 0x2D;
      }
      // An initial is one letter and a period, or those pairs stuck together: "J." and "J.T.". "Okay." is neither.
      private function hzcRxInitial(w:String) : Boolean
      {
         if(w == null) { return false; }
         var n:int = w.length;
         if(n < 2 || (n & 1) != 0) { return false; }
         var i:int = 0;
         while(i < n)
         {
            if(!this.hzcRxLetter(w.charCodeAt(i)) || w.charCodeAt(i + 1) != 46) { return false; }
            i += 2;
         }
         return true;
      }
      // Letters, apostrophes, and hyphens. A trailing period is a title (Dr., Lt., Capt.) or an initial.
      // Any other period is a sentence break, so "Okay. Sam liked that." does not swallow the first sentence.
      private function hzcRxWordOk(w:String) : Boolean
      {
         if(w == null || w.length == 0) { return false; }
         if(this.hzcRxInitial(w)) { return true; }
         var body:String = w;
         var p:int = 0;
         if(w.charCodeAt(w.length - 1) == 46)
         {
            body = w.substr(0,w.length - 1);
            if(HZC_RX_TITLE.indexOf(body.toLowerCase()) < 0) { return false; }
         }
         else
         {
            while(p < w.length) { if(w.charCodeAt(p) == 46) { return false; } p++; }
         }
         if(body == null || body.length == 0 || !this.hzcRxLetter(body.charCodeAt(0))) { return false; }
         var i:int = 1;
         var prevMark:Boolean = false;
         while(i < body.length)
         {
            var c:int = body.charCodeAt(i);
            if(this.hzcRxMark(c))
            {
               if(prevMark) { return false; }
               prevMark = true;
            }
            else if(this.hzcRxLetter(c)) { prevMark = false; }
            else { return false; }
            i++;
         }
         return !prevMark;
      }
      // Whole line, English only. The game line may be any case ("Sam likes that" or "SAM COE LIKED THAT").
      // The name is 1 to 4 words. No capital is required. The first word cannot be a pronoun or a quantifier.
      // An initial ("A.", "I.") is a name word, not the article or the pronoun. "and", "that", and a reaction verb cannot be a name word.
      // "Dr. Barrett" is a name. A name that is only a title ("Mr.") is not.
      // The verb is the word immediately before a final "that" or "that.". The period is optional. Trailing space is ignored.
      // Case is folded with toLowerCase. The regex i flag only folds A-Z, and this path does not use a regex.
      // Returns {n, k} or null. k is the past-tense category. n keeps the matched letters; the card uppercases it.
      private function hzcRxTail(s:String, tail:String) : Boolean
      {
         if(s == null || tail == null || s.length < tail.length) { return false; }
         return s.substring(s.length - tail.length).toLowerCase() == tail;
      }
      private function hzcRxMatch(t:String) : Object
      {
         if(t != null)
         {
            var a0:int = 0;
            var b0:int = t.length;
            while(a0 < b0 && this.hzcRxTrimC(t.charCodeAt(a0))) { a0++; }
            while(b0 > a0 && this.hzcRxTrimC(t.charCodeAt(b0 - 1))) { b0--; }
            var mid:String = t.substring(a0,b0);
            if(mid.indexOf("\n") >= 0 || mid.indexOf("\r") >= 0) { return null; }
         }
         var s:String = this.hzcRxNorm(t);
         if(s == null) { return null; }
         if(s.length < 11 || s.length > 64) { return null; }
         var cut:int = 0;
         if(this.hzcRxTail(s," that.")) { cut = 6; }
         else if(this.hzcRxTail(s," that")) { cut = 5; }
         else { return null; }
         var head:String = s.substring(0,s.length - cut);
         var sp:int = -1;
         var j:int = head.length - 1;
         while(j >= 0) { if(head.charCodeAt(j) == 32) { sp = j; break; } j--; }
         if(sp <= 0) { return null; }
         var verb:String = head.substring(sp + 1);
         var n:String = head.substring(0,sp);
         var k:int = this.hzcRxVerb(verb);
         if(k < 0 || n.length < 1 || n.length > 40) { return null; }
         var ws:Array = n.split(" ");
         if(ws.length < 1 || ws.length > 4) { return null; }
         var i:int = 0;
         var named:Boolean = false;
         for each(var w:String in ws)
         {
            if(!this.hzcRxWordOk(w)) { return null; }
            var key:String = this.hzcRxLead(w);
            var initial:Boolean = this.hzcRxInitial(w);
            if(key == "and" || key == "that" || this.hzcRxVerb(key) >= 0) { return null; }
            // "A." and "I." are initials. "A" and "I" without the period stay in the leading-word list.
            if(!initial && i == 0 && HZC_RX_NOT.indexOf(key) >= 0) { return null; }
            if(!initial && i == 1 && HZC_RX_NOT.indexOf(this.hzcRxLead(String(ws[0])) + " " + key) >= 0) { return null; }
            if(HZC_RX_TITLE.indexOf(key) < 0) { named = true; }
            i++;
         }
         if(!named) { return null; }
         return {"n":n,"k":k};
      }
      // Tab, CR, LF, and the no-break spaces become a normal space. Zero-width space and BOM are dropped.
      // Ends are trimmed. Runs of spaces become one.
      private function hzcRxNorm(t:String) : String
      {
         if(t == null) { return null; }
         var raw:String = "";
         var i:int = 0;
         while(i < t.length)
         {
            var c:int = t.charCodeAt(i);
            if(c == 0x200B || c == 0xFEFF) { i++; continue; }
            if(c == 9 || c == 10 || c == 13 || c == 0xA0 || c == 0x2007 || c == 0x202F || c == 0x2009 || c == 0x200A) { raw += " "; }
            else { raw += t.charAt(i); }
            i++;
         }
         var a:int = 0;
         var b:int = raw.length;
         while(a < b && this.hzcRxTrimC(raw.charCodeAt(a))) { a++; }
         while(b > a && this.hzcRxTrimC(raw.charCodeAt(b - 1))) { b--; }
         var o:String = "";
         var spc:Boolean = false;
         i = a;
         while(i < b)
         {
            if(raw.charCodeAt(i) == 32)
            {
               if(!spc) { o += " "; spc = true; }
            }
            else { o += raw.charAt(i); spc = false; }
            i++;
         }
         return o;
      }
      private function hzcRxTrimC(c:int) : Boolean
      {
         return c == 9 || c == 10 || c == 11 || c == 12 || c == 13 || c == 32;
      }
      // One startup line for HorizonUI.log. Pass means "Sam Coe liked that." is Sam Coe, liked.
      // The three probes stay even though the matcher does not use them: they show whether this GFx build accepts \u.
      public function hzcRxSelfTest() : String
      {
         if(this.hzcRxSelf != null && this.hzcRxSelf.length > 0) { return this.hzcRxSelf; }
         var r:Object = null;
         try { r = this.hzcRxMatch("Sam Coe liked that."); } catch(eM:Error) { r = null; }
         var ok:Boolean = r != null && String(r.n) == "Sam Coe" && int(r.k) == 1;
         var uLit:String = "throw";
         var uNew:String = "throw";
         var xLit:String = "throw";
         try { uLit = /\u0041/.test("A") ? "true" : "false"; } catch(eU:Error) { uLit = "throw"; }
         try { uNew = new RegExp("\\u0041").test("A") ? "true" : "false"; } catch(eN:Error) { uNew = "throw"; }
         try { xLit = /\x41/.test("A") ? "true" : "false"; } catch(eX:Error) { xLit = "throw"; }
         this.hzcRxSelf = (ok ? "pass" : "fail") + "\n/\\u0041/.test('A')=" + uLit + "\nnew RegExp('\\\\u0041').test('A')=" + uNew + "\n/\\x41/.test('A')=" + xLit;
         return this.hzcRxSelf;
      }
      // ---------- 0.42.0.6: message log. HZC_MSG_LOG is the switch (false on this release). ----------
      // The DLL still writes the one-line status. Debug=0 in the ini also stops the queue.
      private static const HZC_MSG_LOG:Boolean = false;
      private static const HZC_BUILD:String = "0.44.3.1";
      private var hzcRxDbgOn:Boolean = false;   // 0.42.0.14: off for release. hzcRxDbgIni still follows Debug=0.
      private var hzcRxDbgQ:Array = [];
      private var hzcRxDbgSeen:Array = [];   // {it, f}
      private var hzcRxDbgHdr:Boolean = false;
      private var hzcRxErr:String = "";
      private var hzcRxErrSent:Boolean = false;
      private function hzcRxDbgIni(txt:String) : void
      {
         if(!HZC_MSG_LOG) { this.hzcRxDbgOn = false; this.hzcRxDbgQ = []; this.hzcRxDbgSeen = []; return; }
         var on:Boolean = true;
         var sec:String = "";
         if(txt != null)
         {
            for each(var raw:String in txt.split("\r").join("").split("\n"))
            {
               var ln:String = this.hzcTrim(raw);
               if(ln.length == 0 || ln.charAt(0) == ";" || ln.charAt(0) == "#") { continue; }
               if(ln.charAt(0) == "[") { var e:int = ln.indexOf("]"); sec = (e > 0 ? ln.substring(1,e) : ln.substr(1)).replace(/^\s+|\s+$/g,"").toLowerCase(); continue; }
               if(sec != "debug") { continue; }
               var i:int = ln.indexOf("=");
               if(i <= 0) { continue; }
               if(ln.substr(0,i).replace(/\s+$/,"").toLowerCase() != "debug") { continue; }
               var v:String = ln.substr(i + 1);
               var c:int = v.indexOf(";");
               if(c >= 0) { v = v.substr(0,c); }
               on = int(Number(v.replace(/^\s+|\s+$/g,""))) == 1;
            }
         }
         if(!on) { this.hzcRxDbgQ = []; this.hzcRxDbgSeen = []; }
         this.hzcRxDbgOn = on;
      }
      private function hzcRxDbgEsc(t:String) : String
      {
         var o:String = "";
         var i:int = 0;
         while(i < t.length && i < 200)
         {
            var c:int = t.charCodeAt(i);
            if(c < 32 || c > 126 || c == 92) { var h:String = c.toString(16).toUpperCase(); while(h.length < 4) { h = "0" + h; } o += "\\u" + h; }
            else { o += t.charAt(i); }
            i++;
         }
         return o;
      }
      private function hzcRxDbgPath(d:*) : String
      {
         var a:Array = [];
         var n:int = 0;
         try { while(d != null && n < 12) { a.unshift(String(d.name) + "(" + String(d).replace("[object ","").replace("]","") + ")"); if(d === this) { break; } d = d.parent; n++; } } catch(e:Error) { }
         return a.join(".");
      }
      private function hzcRxDbgPush(s:String) : void
      {
         if(this.hzcRxDbgQ.length >= 40) { this.hzcRxDbgQ.shift(); }
         this.hzcRxDbgQ.push(s);
      }
      // One line when the card code turns itself off. The DLL writes it as "comms msg: card code off after error: ...".
      private function hzcRxDbgErr() : void
      {
         if(this.hzcRxErrSent || !this.hzcRxOff || !HZC_MSG_LOG || !this.hzcRxDbgOn) { return; }
         this.hzcRxErrSent = true;
         var em:String = this.hzcRxErr != null ? this.hzcRxErr : "";
         this.hzcRxDbgPush("card code off after error: " + this.hzcRxDbgEsc(em));
      }
      // every new line once (waits up to 3 frames for its text)
      private function hzcRxDbgScan(arr:*) : void
      {
         if(!HZC_MSG_LOG || !this.hzcRxDbgOn || arr == null) { return; }
         if(!this.hzcRxDbgHdr) { this.hzcRxDbgHdr = true; this.hzcRxDbgPush("comms " + this.hzcBuildId() + ": message column " + this.hzcRxDbgPath(this.Messages_mc) + ", ReactionCard=" + this.hzcCfg.ReactionCard + ", ini state " + this.hzcIniState + ", card code " + (this.hzcRxOff ? "off after an error" : "on")); }
         var keep:Array = [];
         for each(var s0:Object in this.hzcRxDbgSeen) { if(arr.indexOf(s0.it) >= 0) { keep.push(s0); } }
         this.hzcRxDbgSeen = keep;
         var i:int = 0;
         while(i < arr.length)
         {
            var it:* = arr[i];
            i++;
            var se:Object = null;
            for each(var s1:Object in this.hzcRxDbgSeen) { if(s1.it === it) { se = s1; break; } }
            if(se == null) { se = {"it":it,"f":0,"done":false}; this.hzcRxDbgSeen.push(se); }
            if(se.done) { continue; }
            var tx:String = "";
            try { tx = String(it.Internal_mc.Text_tf.text); } catch(e0:Error) { tx = ""; }
            if(tx.length == 0 && se.f < 3) { se.f++; continue; }
            se.done = true;
            var tag:String = "none (stays the game's line)";
            var card:Object = this.hzcRxFind(it);
            if(card == null) { card = this.hzcRxOpen(tx); }
            if(card != null) { tag = String(card.kind != null && String(card.kind).length > 0 ? card.kind : "reaction") + "/" + String(card.sub != null ? card.sub : HZC_RX_VERB[int(card.k)]); }
            var tfp:String = "";
            try { tfp = this.hzcRxDbgPath(it.Internal_mc.Text_tf); } catch(e2:Error) { tfp = this.hzcRxDbgPath(it); }
            this.hzcRxDbgPush("line \"" + this.hzcRxDbgEsc(tx) + "\" len " + tx.length + " | " + tfp + " | match " + tag + " | ReactionCard " + this.hzcCfg.ReactionCard + (this.hzcRxOn() ? "" : " (cards off)"));
         }
      }
      public function hzcTakeDbg() : String
      {
         try
         {
            if(!HZC_MSG_LOG || !this.hzcRxDbgOn || this.hzcRxDbgQ.length == 0) { return ""; }
            var o:String = this.hzcRxDbgQ.join("\n");
            this.hzcRxDbgQ = [];
            return o;
         }
         catch(e:Error) { }
         return "";
      }
      public function hzcBuildId() : String
      {
         return HZC_BUILD;
      }

      // 0.43.0.1 Message Log P1: quest / location / XP forwarding. HUDMessageData stays with the DLL sink.
      private var hzcLogQ:Array = [];
      private var hzcLogDropped:int = 0;
      private var hzcLogLastLoc:String = "";
      // Purpose: hide or restore the vanilla planet-location banner while a Horizon location card is up.
      // The banner is Location_mc.PlanetLocationTextAnim_mc. It is not a HUD-message line, so the
      // message card never covered it and a new game showed the vanilla plate. This is the location
      // hold on the same owner the scanner uses. It does not keep a second saved alpha.
      // Inputs: true to hide, false to release this hold. Outputs: the clip's alpha, through hzcBanHold.
      // Dependencies: hzcBanHold. Author: Moragar. Last modified: 2026-12-06.
      private function hzcLocCover(on:Boolean) : void
      {
         this.hzcBanHold(false, on);
      }
      // Purpose: true while a location card is still showing.
      // A card this pass already ended has st 0, so two cards ending together do not each look live.
      // Inputs: hzcRx. Outputs: true when any entry is a live place card.
      // Dependencies: none. Author: Moragar. Last modified: 2026-12-07.
      private function hzcLocLive() : Boolean
      {
         var i:int = 0;
         while(i < this.hzcRx.length)
         {
            var o:Object = this.hzcRx[i];
            i++;
            if(o != null && o.st == 1 && String(o.sub) == "place") { return true; }
         }
         return false;
      }
      // Purpose: set the location hold from the cards that are still live.
      // The flag is that predicate. An unchanged result does not write the plate.
      // Inputs: none. Outputs: the place hold, through hzcLocCover.
      // Dependencies: hzcLocLive, hzcLocCover. Author: Moragar. Last modified: 2026-12-07.
      private function hzcLocSync() : void
      {
         var live:Boolean = this.hzcLocLive();
         if(this.hzcBanPlace == live) { return; }
         this.hzcLocCover(live);
      }
      // Purpose: release the location hold when its Horizon card leaves the list.
      // The card is marked ended first, then the hold is the live-card predicate.
      // A remaining location card keeps the plate hidden. Every path that removes a card calls this,
      // including the ninth-card shift, a same-pass timeout, a linked line leaving, and turning the cards off.
      // Inputs: the card that just left. Outputs: banner alpha, only for a location card.
      // Dependencies: hzcLocSync. Author: Moragar. Last modified: 2026-12-07.
      private function hzcLocEnded(e:Object) : void
      {
         if(e == null || String(e.sub) != "place") { return; }
         e.st = 0;
         this.hzcLocSync();
      }
      private function hzcLogPipe(s:String) : String
      {
         if(s == null) { return ""; }
         var t:String = String(s).split("|").join("/").split("\n").join(" ").split("\r").join(" ");
         if(t.length > 200) { t = t.substr(0,200); }
         return t;
      }
      private function hzcLogPush(kind:String, title:String, text:String) : void
      {
         if(text == null || String(text).length == 0) { return; }
         if(this.hzcLogQ.length >= 500)
         {
            this.hzcLogQ.shift();
            this.hzcLogDropped++;
         }
         this.hzcLogQ.push(kind + "|" + this.hzcLogPipe(title) + "|" + this.hzcLogPipe(text));
      }
      public function hzcTakeLog() : String
      {
         try
         {
            if(this.hzcLogQ.length == 0 && this.hzcLogDropped == 0) { return ""; }
            var n:int = this.hzcLogQ.length;
            if(n > 40) { n = 40; }
            var o:String = this.hzcLogQ.slice(0, n).join("\n");
            this.hzcLogQ = this.hzcLogQ.slice(n);
            if(this.hzcLogDropped > 0)
            {
               o = (o.length > 0) ? ("drop|" + String(this.hzcLogDropped) + "\n" + o) : ("drop|" + String(this.hzcLogDropped));
               this.hzcLogDropped = 0;
            }
            return o;
         }
         catch(e:Error) { }
         return "";
      }
      private function hzcLogQuest(d:Object) : void
      {
         if(d == null) { return; }
         var title:String = d.strQuestName != null ? String(d.strQuestName) : "";
         var main:String = "";
         var obs:* = d.ObjectiveDataA;
         var j:int = 0;
         while(obs != null && j < obs.length)
         {
            var o:Object = obs[j];
            j++;
            if(o == null) { continue; }
            var tx:String = o.strObjectiveText != null ? String(o.strObjectiveText) : "";
            if(tx.length > 0 && main.length == 0) { main = tx; }
         }
         if(main.length == 0) { main = title; }
         if(main.length == 0) { return; }
         this.hzcLogPush("quest",title,main);
      }
      private function hzcOnLoc(ev:FromClientDataEvent) : void
      {
         try
         {
            var d:Object = ev != null ? ev.data : null;
            if(d == null) { return; }
            var nm:String = "";
            if(d.sLocationName != null && String(d.sLocationName).length > 0) { nm = String(d.sLocationName); }
            else if(d.sName != null && String(d.sName).length > 0) { nm = String(d.sName); }
            else if(d.sText != null && String(d.sText).length > 0) { nm = String(d.sText); }
            if(nm.length == 0 || nm == this.hzcLogLastLoc) { return; }
            this.hzcLogLastLoc = nm;
            this.hzcLogPush("location",this.hzcLt("LOCATION"),nm);
            var pushed:String = "";
            try { pushed = this.hzcCardPush("game","place","LOCATION","LOCATION",nm); } catch(eCard:Error) { pushed = ""; }
            if(pushed != null && (pushed.indexOf("queued") == 0 || pushed.indexOf("merged") == 0)) { this.hzcLocCover(true); }
         }
         catch(e:Error) { }
      }
      private function hzcOnXp(ev:FromClientDataEvent) : void
      {
         try
         {
            var d:Object = ev != null ? ev.data : null;
            if(d == null) { return; }
            var a:Array = d.XPUpdatesA as Array;
            var n:Number = 0;
            var lv:int = 0;
            if(a != null)
            {
               var i:int = 0;
               while(i < a.length)
               {
                  var u:Object = a[i];
                  i++;
                  if(u == null) { continue; }
                  if(!isNaN(Number(u.uiXPAmount))) { n += Number(u.uiXPAmount); }
                  if(u.uiLevel != undefined && int(u.uiLevel) > lv) { lv = int(u.uiLevel); }
                  if(u.uLevel != undefined && int(u.uLevel) > lv) { lv = int(u.uLevel); }
                  if(u.bLevelUp === true && lv <= 0) { lv = 1; }
               }
            }
            if(lv > 1) { this.hzcLogPush("xp",this.hzcLt("LEVEL UP"),this.hzcLt("Level up! You are now level {n}.").split("{n}").join(String(lv))); }
            else if(n > 0) { this.hzcLogPush("xp","XP","+" + String(int(n)) + " XP"); }
         }
         catch(e:Error) { }
      }
      private function hzcRxFind(it:*) : Object
      {
         for each(var e:Object in this.hzcRx) { if(e != null && e.it === it) { return e; } }
         return null;
      }
      private function hzcRxOne(s:String) : String
      {
         if(s == null) { return ""; }
         var t:String = String(s).replace(/[\r\n]+/g," ");
         if(t.length > 160) { t = t.substr(0,160); }
         return t;
      }
      // Why the card is not running. Independent of Debug. hzcRxPush and hzcRxWhy both use this.
      private function hzcRxWhyText() : String
      {
         if(this.hzcRxOff) { return "off after error: " + this.hzcRxOne(this.hzcRxErr); }
         if(this.hzcIniState == 0) { return "cards off: settings not loaded"; }
         if(this.hzcCfg == null || int(this.hzcCfg.ReactionCard) != 1) { return "cards off: ReactionCard is off"; }
         if(this.Messages_mc == null) { return "cards off: message column missing"; }
         return "cards off: cards are off";
      }
      private function hzcRxKey(t:String) : String
      {
         var s:String = this.hzcRxNorm(t);
         if(s == null || s.length == 0) { return null; }
         return s.toLowerCase();
      }
      // Drop a trailing ASCII "..." so an ellipsized card can cover the game's longer line.
      private function hzcRxStem(k:String) : String
      {
         if(k == null || k.length < 4) { return k; }
         if(k.substring(k.length - 3) == "...") { return k.substring(0,k.length - 3); }
         return k;
      }
      private function hzcRxKeyMatch(a:String, b:String) : Boolean
      {
         if(a == null || b == null) { return false; }
         if(a == b) { return true; }
         if(a.length >= 19 && a.substring(a.length - 3) == "..." && b.indexOf(a.substring(0,a.length - 3)) == 0) { return true; }
         if(b.length >= 19 && b.substring(b.length - 3) == "..." && a.indexOf(b.substring(0,b.length - 3)) == 0) { return true; }
         return false;
      }
      // Oldest card for this key that does not have a vanilla line yet.
      private function hzcRxOpenKey(key:String) : Object
      {
         if(key == null) { return null; }
         for each(var e:Object in this.hzcRx) { if(e != null && this.hzcRxKeyMatch(e.key,key) && e.it == null) { return e; } }
         return null;
      }
      // Oldest card for this text that does not have a vanilla line yet.
      private function hzcRxOpen(tx:String) : Object
      {
         return this.hzcRxOpenKey(this.hzcRxKey(tx));
      }
      // Settings reload, a ReactionCard toggle, or the miss cooldown. The next message draws again.
      private function hzcRxRearm() : void
      {
         this.hzcRxOff = false;
         this.hzcRxOffAt = 0;
         this.hzcRxFail = 0;
         this.hzcRxStepN = 0;
         this.hzcRxErr = "";
         this.hzcRxErrSent = false;
         this.hzcRxWhyLast = "";
      }
      // Match the unchanged text. The first HUDMessageData event is the value replayed on subscribe.
      private function hzcRxOnMsg(ev:FromClientDataEvent) : void
      {
         try
         {
            if(this.hzcRxSkip) { this.hzcRxSkip = false; return; }
            if(ev == null || ev.data == null) { return; }
            var d:Object = ev.data;
            var clear:Boolean = false;
            try { clear = d.bClearMessages == true; } catch(eC:Error) { clear = false; }
            if(clear) { return; }
            var msg:Object = null;
            try { msg = d.NextMessage; } catch(eN:Error) { msg = null; }
            if(msg == null) { return; }
            var tx:* = null;
            try { tx = msg.sText; } catch(eT:Error) { tx = null; }
            if(tx == null) { return; }
            var raw:String = String(tx);
            if(raw.length == 0) { return; }
            // 0.42.0.9: the binding does not classify and does not hide. hzcCardPush owns the card.
         }
         catch(err:Error) { }
      }
      // queued / no match / cards off: reason / off after error: message.
      // fromDll pairs with the oldest unpaired binding note of the same text, and the other way around.
      private function hzcRxOffer(raw:String, fromDll:Boolean = false) : String
      {
         if(raw == null) { raw = ""; }
         if(this.hzcRxOff || !this.hzcRxOn()) { return this.hzcRxWhyText(); }
         if(String(raw).length == 0) { return "no match"; }
         var r:Object = null;
         try { r = this.hzcRxMatch(String(raw)); } catch(eM:Error) { r = null; }
         if(r == null) { return "no match"; }
         var key:String = this.hzcRxKey(String(raw));
         if(key == null) { return "no match"; }
         var now:int = getTimer();
         var want:String = fromDll ? "b" : "d";
         for each(var e0:Object in this.hzcRx)
         {
            if(e0 == null || e0.key != key || e0.paired == true || e0.src != want) { continue; }
            var age:int = now - int(e0.t0);
            if(age >= 0 && age < HZC_RX_PAIR) { e0.paired = true; e0.src = "both"; return "queued"; }
         }
         if(fromDll && this.hzcRxPairGone(key, now)) { return "queued"; }
         var src:String = fromDll ? "d" : "b";
         this.hzcRx.push({"it":null,"st":1,"n":r.n,"k":r.k,"c":null,"w":0,"h":0,"sig":"","key":key,"t0":now,"vis":0,"tx":String(raw),"linked":false,"src":src,"paired":false,"blamed":false,"covered":false,"rebound":false,"reboundAt":0});
         if(this.hzcRx.length > 8)
         {
            var old:Object = this.hzcRx.shift();
            this.hzcRxShow(old);
            this.hzcRxEnd(old);
            this.hzcRxDrop(old);
            this.hzcLocEnded(old);
         }
         return "queued";
      }
      // The line already left. A DLL note of that same text, still inside the pair window, is the backup for it.
      private function hzcRxRemember(e:Object) : void
      {
         if(e == null || e.linked != true || e.paired == true || e.src != "b" || e.key == null) { return; }
         this.hzcRxGone.push({"key":e.key,"t0":int(e.t0)});
         if(this.hzcRxGone.length > 8) { this.hzcRxGone.shift(); }
      }
      private function hzcRxPairGone(key:String, now:int) : Boolean
      {
         var keepG:Array = [];
         var ate:Boolean = false;
         for each(var g0:Object in this.hzcRxGone)
         {
            if(g0 == null) { continue; }
            var gage:int = now - int(g0.t0);
            if(gage < 0 || gage >= HZC_RX_PAIR) { continue; }
            if(!ate && g0.key == key) { ate = true; continue; }
            keepG.push(g0);
         }
         this.hzcRxGone = keepG;
         return ate;
      }
      // DLL backup. The sink thread never calls this. Poll does, and only while HUDMessagesMenu is open.
      public function hzcRxPush(text:String) : String
      {
         try { return this.hzcRxOffer(text == null ? "" : String(text),true); }
         catch(err:Error)
         {
            var em:String = "";
            try { em = err != null && err.message != null ? String(err.message) : ""; } catch(e2:Error) { em = ""; }
            this.hzcRxErr = this.hzcRxOne(em);
            return "off after error: " + this.hzcRxErr;
         }
      }
      private function hzcRxSubK(s:String) : int
      {
         if(s == "loved") { return 0; }
         if(s == "liked") { return 1; }
         if(s == "disliked") { return 2; }
         if(s == "hated") { return 3; }
         return -1;
      }
      // Purpose: queue a DLL-classified card. A late push whose text matches a
      // card rebound inside HZC_RX_PAIR is the same reaction, so it is not added
      // again. The merge is one-shot: rebound clears so a later identical line
      // still gets its own card. Inputs: kind, sub, name, value, raw line.
      // Output: queued / no match / cards-off reason. The movie does not parse.
      public function hzcCardPush(kind:String, sub:String, name:String, value:String, raw:String) : String
      {
         try
         {
            if(kind == null) { kind = ""; }
            if(sub == null) { sub = ""; }
            if(name == null) { name = ""; }
            if(value == null) { value = ""; }
            if(raw == null) { raw = ""; }
            if(this.hzcRxOff || !this.hzcRxOn()) { return this.hzcRxWhyText(); }
            if(String(kind).length == 0) { return "no match"; }
            var key:String = this.hzcRxKey(String(raw));
            if(key == null) { return "no match"; }
            var now:int = getTimer();
            var k:int = -1;
            if(String(kind) == "reaction")
            {
               k = this.hzcRxSubK(String(sub));
               if(k < 0) { return "no match"; }
            }
            for each(var eR:Object in this.hzcRx)
            {
               if(eR == null || eR.key != key || eR.rebound != true) { continue; }
               var rage:int = now - int(eR.reboundAt);
               if(rage >= 0 && rage < HZC_RX_PAIR) { eR.rebound = false; return "queued"; }
            }
            // r6: the same message while its card is still up: one card, xN, its time starts again (no new card)
            var same:Object = this.hzcRxSame(String(kind),String(sub),String(name),String(value),key);
            if(same != null)
            {
               same.cnt = int(same.cnt) > 1 ? int(same.cnt) + 1 : 2;
               same.pend = int(same.pend) + 1;
               this.hzcRxPendN++;
               same.vis = 0;
               same.sig = "";
               return "merged x" + int(same.cnt);
            }
            this.hzcRx.push({"it":null,"st":1,"n":String(name),"k":k,"c":null,"w":0,"h":0,"sig":"","key":key,"t0":now,"vis":0,"tx":String(raw),"linked":false,"src":"d","paired":false,"blamed":false,"kind":String(kind),"sub":String(sub),"value":String(value),"covered":false,"rebound":false,"reboundAt":0});
            if(this.hzcRx.length > 8)
            {
               var old:Object = this.hzcRx.shift();
               this.hzcRxShow(old);
               this.hzcRxEnd(old);
               this.hzcRxDrop(old);
               this.hzcLocEnded(old);
            }
            return "queued";
         }
         catch(err:Error)
         {
            var em2:String = "";
            try { em2 = err != null && err.message != null ? String(err.message) : ""; } catch(e2:Error) { em2 = ""; }
            this.hzcRxErr = this.hzcRxOne(em2);
            return "off after error: " + this.hzcRxErr;
         }
      }
      // Empty while cards are on, while settings are still loading, or when this reason was already returned.
      public function hzcRxWhy() : String
      {
         try
         {
            if(this.hzcIniState == 0 && !this.hzcRxOff) { return ""; }
            if(this.hzcRxOn()) { this.hzcRxWhyLast = ""; return ""; }
            var why:String = this.hzcRxWhyText();
            if(why == this.hzcRxWhyLast) { return ""; }
            this.hzcRxWhyLast = why;
            return why;
         }
         catch(err:Error) { return ""; }
      }
      private function hzcRxItemTx(it:*) : String
      {
         if(it == null) { return ""; }
         try
         {
            var im:* = it.Internal_mc;
            if(im == null || im.Text_tf == null) { return ""; }
            var tx:* = im.Text_tf.text;
            return tx == null ? "" : String(tx);
         }
         catch(e:Error) { return ""; }
      }
      // The timeline fades Internal_mc. Never write that alpha. These two children are not tweened.
      private function hzcRxReveal(it:*) : void
      {
         try
         {
            if(it == null || it.Internal_mc == null) { return; }
            var im:* = it.Internal_mc;
            if(im.Text_tf != null) { im.Text_tf.visible = true; }
            if(im.Background_mc != null) { im.Background_mc.visible = true; }
         }
         catch(e:Error) { }
      }
      // Hide the game's text and background after the Horizon card has drawn. The clip stays in the list.
      private function hzcRxCover(e:Object, it:*) : void
      {
         try
         {
            if(e == null || it == null || it.Internal_mc == null) { return; }
            var im:* = it.Internal_mc;
            // already covered and still hidden: a visibility read only, no write (shown cards call this each frame)
            if(e.covered == true)
            {
               var hid:Boolean = true;
               if(im.Text_tf != null && im.Text_tf.visible == true) { hid = false; }
               if(im.Background_mc != null && im.Background_mc.visible == true) { hid = false; }
               if(hid) { return; }
            }
            if(im.Text_tf != null) { im.Text_tf.visible = false; e.covered = true; }
            if(im.Background_mc != null) { im.Background_mc.visible = false; e.covered = true; }
         }
         catch(err:Error) { }
      }
      private function hzcRxWaits(it:*) : int
      {
         var i:int = 0;
         while(i < this.hzcRxWait.length)
         {
            var w:Object = this.hzcRxWait[i];
            if(w != null && w.it === it) { w.f = int(w.f) + 1; return int(w.f); }
            i++;
         }
         this.hzcRxWait.push({"it":it,"f":1});
         return 1;
      }
      private function hzcRxWaitClear(it:*) : void
      {
         var keep:Array = [];
         for each(var w:Object in this.hzcRxWait)
         {
            if(w == null || w.it == null || w.it === it) { continue; }
            try { if(w.it.parent == null) { continue; } } catch(e:Error) { continue; }
            keep.push(w);
         }
         this.hzcRxWait = keep;
      }
      // A later clip with the same text is a real repeat, not a rebuilt list.
      // Claim it only when no pending card already owns this text.
      private function hzcRxClaim(arr:*, key:String) : *
      {
         if(arr == null || key == null) { return null; }
         if(this.hzcRxOpenKey(key) != null) { return null; }
         var i:int = 0;
         while(i < arr.length)
         {
            var it:* = arr[i];
            i++;
            if(it == null || this.hzcRxFind(it) != null) { continue; }
            var tx:String = this.hzcRxItemTx(it);
            if(tx.length == 0) { continue; }
            if(this.hzcRxKeyMatch(this.hzcRxKey(tx),key)) { return it; }
         }
         return null;
      }
      // Attach a shown line to an open card. A line with no card is left alone, fade included.
      private function hzcRxLink(arr:*) : void
      {
         if(arr == null) { return; }
         var i:int = 0;
         while(i < arr.length)
         {
            var it:* = arr[i];
            i++;
            if(it == null || this.hzcRxFind(it) != null) { continue; }
            if(this.hzcRxDupN > 0 && this.hzcRxDupOf(it) != null) { continue; }   // r6: a held line of a merged card
            var tx:String = this.hzcRxItemTx(it);
            var n:int = this.hzcRxWaits(it);
            if(tx.length == 0 && n < 3) { continue; }
            this.hzcRxWaitClear(it);
            if(tx.length == 0) { continue; }
            var before:Object = this.hzcRxOpen(tx);
            if(before != null)
            {
               before.it = it;
               before.linked = true;
            }
            else if(this.hzcRxPendN > 0) { this.hzcRxTakeDup(it,tx); }   // r6: the line of a merged push
         }
      }
      private function hzcRxSlot(m:*) : Boolean
      {
         if(m == null) { return false; }
         try { return m.visible == true; } catch(e:Error) { return false; }
      }
      private function hzcRxLatch() : void
      {
         this.hzcRxOff = true;
         this.hzcRxOffAt = getTimer();
         try { this.hzcRxAll(); } catch(eAll:Error) { }
         try { this.hzcRxUnhide(); } catch(eUn:Error) { }
         try { this.hzcRxDbgErr(); } catch(eDbg:Error) { }
      }
      // Only a line this movie covered comes back. Every other HUD line keeps the game's fade.
      private function hzcRxUnhide() : void
      {
         for each(var e:Object in this.hzcRx) { this.hzcRxShow(e); this.hzcRxEnd(e); }
      }
      // One miss is recoverable: the next message draws again. The caller turns the card off after three.
      private function hzcRxHit(err:Error) : void
      {
         this.hzcRxFail++;
         try { this.hzcRxErr = err != null && err.message != null ? String(err.message) : ""; } catch(e:Error) { this.hzcRxErr = ""; }
         this.hzcRxErr = this.hzcRxOne(this.hzcRxErr);
      }
      // A new game line stays visible. The card covers its text and background only after that card has drawn.
      private function hzcRxAdded(ev:Event) : void
      {
         if(ev == null) { return; }
      }
      // r6: the live card of this exact message (same text key, kind, subtype, name and value), or null.
      private function hzcRxSame(kind:String, sub:String, name:String, value:String, key:String) : Object
      {
         for each(var e:Object in this.hzcRx)
         {
            if(e == null || e.st != 1 || e.key != key) { continue; }
            if(String(e.kind) != kind || String(e.sub) != sub || String(e.n) != name || String(e.value) != value) { continue; }
            return e;
         }
         return null;
      }
      // r6: the merged card that holds this game line, or null.
      private function hzcRxDupOf(it:*) : Object
      {
         for each(var e:Object in this.hzcRx)
         {
            if(e == null || e.dups == null) { continue; }
            var held:Array = e.dups;
            if(held.indexOf(it) >= 0) { return e; }
         }
         return null;
      }
      // r6: a new game line of a merged push. The card keeps its own line; this one is covered and held, so the
      // column shows one card. When the card's line leaves, hzcRxClaim moves the card to a held line (its time goes on).
      private function hzcRxTakeDup(it:*, tx:String) : void
      {
         var key:String = this.hzcRxKey(tx);
         if(key == null) { return; }
         for each(var e:Object in this.hzcRx)
         {
            if(e == null || e.st != 1 || int(e.pend) <= 0 || !this.hzcRxKeyMatch(e.key,key)) { continue; }
            e.pend = int(e.pend) - 1;
            this.hzcRxPendN = Math.max(0,this.hzcRxPendN - 1);
            if(e.dups == null) { e.dups = []; }
            var held:Array = e.dups;
            held.push(it);
            this.hzcRxDupN++;
            try
            {
               var im:* = it.Internal_mc;
               if(im != null && im.Text_tf != null) { im.Text_tf.visible = false; }
               if(im != null && im.Background_mc != null) { im.Background_mc.visible = false; }
            }
            catch(eC:Error) { }
            return;
         }
      }
      // r6: a card ended (its line left, its time ran out, overflow, cards off). Its held lines get their children back.
      private function hzcRxEnd(e:Object) : void
      {
         if(e == null) { return; }
         if(int(e.pend) > 0) { this.hzcRxPendN = Math.max(0,this.hzcRxPendN - int(e.pend)); }
         e.pend = 0;
         var d:Array = e.dups;
         e.dups = null;
         if(d == null) { return; }
         this.hzcRxDupN = Math.max(0,this.hzcRxDupN - d.length);
         for each(var it:Object in d) { if(it != null && it !== e.it) { this.hzcRxReveal(it); } }
      }
      // r7 (S-3): a held line the game no longer shows (gone from ShownMessageArray, or moved off Messages_mc) leaves e.dups
      // and gets its text and background back, so a clip the game reuses for another message is never skipped by
      // hzcRxDupOf or left covered. Called from hzcRxStep only while lines are held (hzcRxDupN > 0); O(held lines).
      private function hzcRxPrune(e:Object, arr:*, m:*) : void
      {
         var held:Array = e.dups;
         if(held == null || arr == null) { return; }
         var j:int = held.length - 1;
         while(j >= 0)
         {
            var h:* = held[j];
            var keep:Boolean = false;
            try { keep = h != null && arr.indexOf(h) >= 0 && h.parent === m; } catch(eP:Error) { keep = false; }
            if(!keep)
            {
               held.splice(j,1);
               this.hzcRxDupN = Math.max(0,this.hzcRxDupN - 1);
               if(h != null && h !== e.it) { this.hzcRxReveal(h); }
            }
            j--;
         }
      }
      private function hzcRxShow(e:Object) : void
      {
         try
         {
            if(e != null && e.covered == true)
            {
               this.hzcRxReveal(e.it);
               e.covered = false;
            }
         }
         catch(err:Error) { }
         if(e != null && e.c != null) { e.c.visible = false; }
      }
      private function hzcRxDrop(e:Object) : void
      {
         if(e != null && e.c != null && this.hzcRxLayer != null && e.c.parent == this.hzcRxLayer) { this.hzcRxLayer.removeChild(e.c); }
         if(e != null) { e.c = null; }
      }
      // everything back to the game's lines (ReactionCard=0, an error).
      // st is cleared before the location hold is released, so a later card in this
      // same list is not still counted as a live location card.
      private function hzcRxAll() : void
      {
         for each(var e:Object in this.hzcRx)
         {
            this.hzcRxShow(e);
            this.hzcRxEnd(e);
            this.hzcRxDrop(e);
            if(e != null) { e.st = 0; this.hzcLocEnded(e); }
         }
         this.hzcRx = [];
         this.hzcRxGone = [];
         this.hzcRxPendN = 0;
         this.hzcRxDupN = 0;
         this.hzcLocSync();
      }
      private function hzcRxApply() : void
      {
         this.hzcRxRearm();
         if(!this.hzcRxOn()) { this.hzcRxAll(); return; }
         for each(var e:Object in this.hzcRx) { if(e != null) { e.sig = ""; } }
      }
      private function hzcRxFrame(ev:Event) : void
      {
         if(this.hzcRxOff)
         {
            // getTimer is a signed int and wraps. Unsigned subtraction keeps a real elapsed time across that wrap.
            // A backward step becomes a value above 2147483647 and stays latched until settings reload.
            var woke:uint = uint(getTimer()) - uint(this.hzcRxOffAt);
            if(woke >= uint(HZC_RX_COOL) && woke <= uint(2147483647)) { this.hzcRxRearm(); }
            else
            {
               if(this.hzcRxDbgOn) { try { this.hzcRxDbgErr(); this.hzcRxDbgScan(this.Messages_mc != null ? this.Messages_mc.ShownMessageArray : null); } catch(eDbg2:Error) { } }
               return;
            }
         }
         try { this.hzcRxStep(); this.hzcRxStepN = 0; }
         catch(err:Error)
         {
            this.hzcRxStepN++;
            if(this.hzcRxStepN == 1) { this.hzcRxHit(err); }
            if(this.hzcRxStepN >= HZC_RX_STEP) { this.hzcRxLatch(); }
         }
      }
      // Time counts only while Messages_mc is visible. A hidden slot does not age a pending card, and nothing here uses a 30 s wall clock.
      private function hzcRxStep() : void
      {
         var m:* = this.Messages_mc;
         if(m == null || this.hzcRxLayer == null) { return; }
         var arr:* = null;
         try { arr = m.ShownMessageArray; } catch(eArr:Error) { arr = null; }
         var now:int = getTimer();
         var dt:int = 0;
         if(this.hzcRxLast != 0)
         {
            dt = now - this.hzcRxLast;
            if(dt < 0) { dt = 0; }
            if(dt > 100) { dt = 100; }
         }
         this.hzcRxLast = now;
         var slot:Boolean = this.hzcRxSlot(m);
         if(!this.hzcRxOn()) { this.hzcRxAll(); return; }
         try { this.hzcMsgLayout(); } catch(eLay:Error) { }
         this.hzcRxLink(arr);
         var keep:Array = [];
         for each(var e0:Object in this.hzcRx)
         {
            if(e0 == null || e0.st != 1) { continue; }
            if(this.hzcRxDupN > 0 && e0.dups != null) { this.hzcRxPrune(e0,arr,m); }   // r7 (S-3): only while lines are held
            if(e0.linked == true)
            {
               var inList:Boolean = false;
               try { inList = e0.it != null && arr != null && arr.indexOf(e0.it) >= 0 && e0.it.parent === m; } catch(eIn:Error) { inList = false; }
               // The card ends with its line. A later clip with the same text is a real repeat.
               if(!inList)
               {
                  var nxt:* = this.hzcRxClaim(arr,e0.key);
                  if(nxt != null)
                  {
                     this.hzcRxReveal(e0.it);
                     e0.covered = false;
                     var held:Array = e0.dups;
                     if(held != null && held.indexOf(nxt) >= 0) { held.splice(held.indexOf(nxt),1); this.hzcRxDupN = Math.max(0,this.hzcRxDupN - 1); }
                     e0.it = nxt;
                     e0.linked = true;
                     e0.rebound = true;
                     e0.reboundAt = now;
                  }
                  else { e0.st = 0; this.hzcRxShow(e0); this.hzcRxRemember(e0); this.hzcRxEnd(e0); this.hzcRxDrop(e0); this.hzcLocEnded(e0); continue; }
               }
            }
            else
            {
               if(slot) { e0.vis = int(e0.vis) + dt; }
               if(int(e0.vis) >= HZC_RX_VIS) { e0.st = 0; this.hzcRxShow(e0); this.hzcRxEnd(e0); this.hzcRxDrop(e0); this.hzcLocEnded(e0); continue; }
            }
            keep.push(e0);
         }
         var dropped:Boolean = keep.length != this.hzcRx.length;
         if(dropped) { this.hzcRxDirty = true; }
         this.hzcRx = keep;
         if(dropped) { this.hzcLocSync(); }
         if(this.hzcRxDbgOn) { try { this.hzcRxDbgScan(arr); } catch(eDbg:Error) { } }
         var newest:Object = null;
         for each(var eN:Object in this.hzcRx) { if(eN != null && eN.st == 1) { newest = eN; } }
         var drew:Boolean = false;
         var capN:int = 0;
         var capI:int = this.hzcRx.length - 1;
         while(capI >= 0)   // 0.43.5: the newest HZC_V3_MAX cards show (newest = last in the list); older ones are capped
         {
            var eC:Object = this.hzcRx[capI];
            capI--;
            if(eC == null || eC.st != 1) { continue; }
            capN++;
            if((capN > HZC_V3_MAX) != (eC.capped == true)) { eC.capped = capN > HZC_V3_MAX; this.hzcRxDirty = true; }   // written on a change only
         }
         for each(var e:Object in this.hzcRx)
         {
            if(e == null || e.st != 1) { continue; }
            try
            {
               this.hzcRxPlace(e,e === newest,m,slot);
               if(e.judged != true) { e.judged = true; drew = true; }
            }
            catch(err:Error)
            {
               if(e.blamed != true) { e.blamed = true; e.judged = true; this.hzcRxHit(err); }
               e.sig = "";
               try { if(e.c != null) { e.c.visible = false; } } catch(eHide:Error) { }
               // 0.43.5: fail-open. A capped card may already have hidden the game line; if this place/draw
               // throws, show the line again so the message is not lost.
               try { if(e.covered == true && e.it != null) { this.hzcRxReveal(e.it); e.covered = false; } } catch(eRev:Error) { }
            }
         }
         if(drew) { this.hzcRxFail = 0; }
         if(this.hzcMsgBox != null) { if(this.hzcRxDirty) { try { this.hzcRxArrPlace(); } catch(eAp:Error) { this.hzcRxDirty = false; } } }
         else if(this.hzcRxDirty) { this.hzcRxDirty = false; try { this.hzcRxStack(); } catch(eSt:Error) { } }   // 0.43.5: only on an edge (card drawn, shown, hidden, moved, added or removed)
         if(this.hzcRxFail >= 3) { this.hzcRxLatch(); return; }
      }
      // A card is taller than the gap between game lines. The top card stays. Lower cards move down. x stays.
      private function hzcRxStack() : void
      {
         var vis:Array = [];
         for each(var e0:Object in this.hzcRx)
         {
            if(e0 == null || e0.c == null || e0.c.visible != true) { continue; }
            // 0.43.5: sy = the spot the game line / column gave the card (hzcRxPlace, hzcRxAnchor); a card pushed down
            // earlier goes back up here when the card above it ends
            e0.sy = isNaN(Number(e0.ly)) ? Number(e0.c.y) : Number(e0.ly);
            if(isNaN(e0.sy) || isNaN(Number(e0.h))) { continue; }
            vis.push(e0);
         }
         var i:int = 0;
         while(i < vis.length)
         {
            var j:int = i + 1;
            while(j < vis.length)
            {
               if(Number(vis[j].sy) < Number(vis[i].sy))
               {
                  var tmp:Object = vis[i];
                  vis[i] = vis[j];
                  vis[j] = tmp;
               }
               j++;
            }
            i++;
         }
         var gap:Number = 8;
         var p:int = 0;
         var y:Number = 0;
         while(p < vis.length)
         {
            var cur:Object = vis[p];
            y = Number(cur.sy);
            if(p > 0)
            {
               var prev:Object = vis[p - 1];
               var floorY:Number = Number(prev.c.y) + Number(prev.h) + gap;
               if(y < floorY) { y = Math.round(floorY); }
            }
            if(cur.c.y != y) { cur.c.y = y; }
            p++;
         }
      }
      private function hzcRxScale() : Number
      {
         var s:Number = this.hzcScale();
         if(isNaN(s) || s <= 0) { s = 1; }
         return Math.max(13 / 14,Math.min(1.3,s));   // 13 px text at least; at most 1.3 so it stays near the game's line height
      }
      // 0.43.4: a card with no game line to follow. With a saved [Layout] HudMessagesX/Y it starts on the stable home
      // spot (the layer offset from hzcMsgLayout then puts it exactly on the saved ARRANGE CARDS spot, right edges
      // together), not on the live bounds of the game's message column, which differ from that home and shift as lines
      // come and fade (the first card used to land a few units off and later ones closer). No bounds read then.
      private function hzcMsgArranged() : Boolean
      {
         var xs:String = String(this.hzcCfg.HudMessagesX);
         var ys:String = String(this.hzcCfg.HudMessagesY);
         return !((xs == "-1" || xs == "undefined" || xs == "null") && (ys == "-1" || ys == "undefined" || ys == "null"));
      }
      private function hzcRxAnchor(e:Object, m:*) : void
      {
         if(e == null || e.c == null) { return; }
         // 0.43.5: a card with no game line carries the game's HUD opacity itself (the line's own alpha chain does that for
         // the others); the fill does not, so the opacity is applied once
         var av:Number = Number(this.hzcOpacity);
         if(isNaN(av)) { av = 1; }
         av = Math.max(0,Math.min(1,av));
         if(e.c.alpha != av) { e.c.alpha = av; }
         if(this.hzcMsgBox != null)
         {
            // 0.43.4: a saved spot: hzcRxArrPlace puts it on the box's anchored edge (this frame, on the show edge)
            if(e.c.visible != true) { this.hzcRxDirty = true; }
            e.lm = 1;
            e.c.visible = true;
            return;
         }
         var x:Number = 40;
         var y:Number = 80;
         var r:Rectangle = null;
         if(m != null && !this.hzcMsgArranged()) { try { r = m.getBounds(this); } catch(e0:Error) { r = null; } }
         if(r != null && !isNaN(r.x) && !isNaN(r.y) && !isNaN(r.width) && r.width > 2 && r.height > 2)
         {
            x = r.x + r.width - Number(e.w);
            y = r.y;
         }
         else
         {
            var vr:Rectangle = null;
            try { vr = this.hzcVis(); } catch(e1:Error) { vr = null; }
            if(vr != null && !isNaN(vr.right)) { x = vr.right - Number(e.w) - 40; y = vr.y + 80; }
         }
         if(isNaN(x) || isNaN(y)) { e.c.visible = false; return; }
         x = Math.round(x);
         y = Math.round(y);
         // written (and the stack pass asked for) only when the spot, or the way it is placed, changed
         if(e.lm != 0 || e.lx != x || e.ly != y) { e.lm = 0; e.lx = x; e.ly = y; e.c.x = x; e.c.y = y; this.hzcRxDirty = true; }
         if(e.c.visible != true) { e.c.visible = true; this.hzcRxDirty = true; }
      }
      private function hzcRxPlace(e:Object, newest:Boolean, m:*, slot:Boolean) : void
      {
         if(e == null || m == null || this.hzcRxLayer == null) { return; }
         var it:* = e.it;
         if(e.capped == true)
         {
            // 0.43.5: only the newest HZC_V3_MAX cards show. A capped card is not drawn (a burst of messages does not build
            // cards nobody sees); its game line stays covered. It is drawn on the edge where it stops being capped.
            if(e.c != null && e.c.visible == true) { e.c.visible = false; this.hzcRxDirty = true; }
            if(it != null && e.covered != true) { this.hzcRxCover(e,it); }
            return;
         }
         // 0.43.5: stale = never drawn, forced (sig ""), the settings text changed (hzcRxRev), or the message changed. Plain
         // compares: no string is built per frame.
         if(e.c == null || e.sig != "1" || e.sigRev != this.hzcRxRev || e.sigK != e.k || e.sigN != e.n || e.sigKind != e.kind || e.sigSub != e.sub || e.sigVal != e.value)
         {
            this.hzcRxDraw(e,newest);
            e.sig = "1"; e.sigRev = this.hzcRxRev; e.sigK = e.k; e.sigN = e.n; e.sigKind = e.kind; e.sigSub = e.sub; e.sigVal = e.value;
            e.ly = NaN;
            this.hzcRxDirty = true;   // 0.43.4: new content / size: the saved-spot pass runs once
         }
         if(e.c == null)
         {
            // 0.43.5: fail-open. A never-drawn capped card already covered its game line; if the later
            // draw left no card, show the line again so the message is not lost.
            if(e.covered == true && it != null) { this.hzcRxReveal(it); e.covered = false; }
            return;
         }
         if(!slot) { if(e.c.visible == true) { this.hzcRxDirty = true; } e.c.visible = false; return; }
         var placed:Boolean = false;
         if(it != null)
         {
            var im:* = null;
            try { im = it.Internal_mc; } catch(eIm:Error) { im = null; }
            if(im != null)
            {
               var bg:* = null;
               try { bg = im.Background_mc; } catch(eBg:Error) { bg = null; }
               if(bg != null && this.hzcMsgBox != null)
               {
                  // 0.43.4: a saved spot does not follow the game line's x / y (its width and height change per
                  // message); hzcRxArrPlace sets x / y on the edge. The line still drives the fade.
                  var a0:Number = 1;
                  try { a0 = Number(it.alpha) * Number(im.alpha) * Number(m.alpha); } catch(eA0:Error) { a0 = 1; }
                  if(isNaN(a0)) { a0 = 1; }
                  a0 = Math.max(0,Math.min(1,a0));
                  if(e.c.visible != true) { this.hzcRxDirty = true; }
                  if(e.c.alpha != a0) { e.c.alpha = a0; }
                  e.lm = 1;
                  e.c.visible = true;
                  placed = true;
                  if(Number(e.w) > 0) { this.hzcRxCover(e, it); }
               }
               else if(bg != null)
               {
                  var gp:Point = null;
                  try { gp = im.localToGlobal(new Point(Number(bg.x) + Number(bg.width),Number(bg.y) + Number(bg.height) / 2)); } catch(eGp:Error) { gp = null; }
                  var lp:Point = null;
                  if(gp != null) { try { lp = this.globalToLocal(gp); } catch(eLp:Error) { lp = null; } }
                  if(lp != null && !isNaN(lp.x) && !isNaN(lp.y))
                  {
                     var px:Number = Math.round(lp.x - Number(e.w));
                     var py:Number = Math.round(lp.y - Number(e.h) / 2);
                     // 0.43.5: x / y are written, and the stack pass asked for, only when the game line moved. e.ly stays
                     // the line's own spot; hzcRxStack pushes a card down from it and back up again.
                     if(e.lm != 0 || e.lx != px || e.ly != py) { e.lm = 0; e.lx = px; e.ly = py; e.c.x = px; e.c.y = py; this.hzcRxDirty = true; }
                     var a:Number = 1;
                     try { a = Number(it.alpha) * Number(im.alpha) * Number(m.alpha); } catch(eA:Error) { a = 1; }
                     if(isNaN(a)) { a = 1; }
                     a = Math.max(0,Math.min(1,a));
                     if(e.c.alpha != a) { e.c.alpha = a; }
                     if(e.c.visible != true) { e.c.visible = true; this.hzcRxDirty = true; }
                     placed = true;
                     if(Number(e.w) > 0) { this.hzcRxCover(e, it); }
                  }
               }
            }
         }
         if(!placed)
         {
            if(e.linked == true && e.c.visible == true) { this.hzcRxDirty = true; }
            if(e.linked == true) { this.hzcRxShow(e); return; }
            this.hzcRxAnchor(e,m);
         }
      }
      private function hzcOnAlerts(ev:FromClientDataEvent) : void
      {
         try
         {
            if(ev == null || ev.data == null) { return; }
            var a:Array = ev.data.aPersonalAlerts as Array;
            if(a == null) { return; }
            var keep:Array = [];
            var i:int = 0;
            while(i < a.length && keep.length < 8)
            {
               var o:Object = a[i];
               i++;
               if(o == null) { continue; }
               var txt:String = o.sAlertText != null ? String(o.sAlertText) : "";
               var sub:String = o.sAlertSubText != null ? String(o.sAlertSubText) : "";
               var icon:String = o.sEffectIcon != null ? String(o.sEffectIcon) : "";
               keep.push({"txt":txt,"sub":sub,"icon":icon});
            }
            this.hzcAlerts = keep;
         }
         catch(e:Error) { }
      }
      private function hzcSplitCamel(s:String) : String
      {
         if(s == null || s.length < 2) { return s == null ? "" : s; }
         var o:String = s.charAt(0);
         var i:int = 1;
         while(i < s.length)
         {
            var p:int = s.charCodeAt(i - 1);
            var c:int = s.charCodeAt(i);
            if(p >= 97 && p <= 122 && c >= 65 && c <= 90) { o += " "; }
            o += s.charAt(i);
            i++;
         }
         return o;
      }
      private function hzcIconName(icon:String) : String
      {
         var s:String = icon == null ? "" : String(icon);
         var pre:String = "PersonalEffect_";
         if(s.length >= pre.length && s.substr(0,pre.length) == pre) { s = s.substr(pre.length); }
         var neg:String = "_Negative";
         var pos:String = "_Positive";
         if(s.length > neg.length && s.substr(s.length - neg.length) == neg) { s = s.substr(0,s.length - neg.length); }
         if(s.length > pos.length && s.substr(s.length - pos.length) == pos) { s = s.substr(0,s.length - pos.length); }
         return this.hzcSplitCamel(s);
      }
      private function hzcAlertGroup(name:String) : String
      {
         if(name == null || name.length == 0) { return ""; }
         var want:String = name.toLowerCase();
         var i:int = 0;
         while(i < this.hzcAlerts.length)
         {
            var o:Object = this.hzcAlerts[i];
            i++;
            if(o == null) { continue; }
            var txt:String = o.txt != null ? String(o.txt) : "";
            var pretty:String = this.hzcIconName(o.icon != null ? String(o.icon) : "");
            if(txt.toLowerCase() != want && pretty.toLowerCase() != want) { continue; }
            var sub:String = o.sub != null ? String(o.sub) : "";
            if(sub.length > 0 && sub.toLowerCase() != want) { return sub; }
            if(pretty.length > 0 && pretty.toLowerCase() != want) { return pretty; }
         }
         return "";
      }
      private function hzcCardZ() : Number
      {
         var z:Number = 1;
         var ts:Number = Number(this.hzcCfg.TextScale);
         if(isNaN(ts) || ts <= 0) { ts = 1; }
         var hs:Number = Number(this.hzcCfg.HudScale);
         if(isNaN(hs) || hs <= 0) { hs = 1; }
         z = ts * hs;
         if(HZC_LRG) { z = z * 1.25; }
         if(z < 0.75) { z = 0.75; }
         if(z > 2.2) { z = 2.2; }
         return z;
      }
      // DLL payload -> card the movie draws. Crime and credits use kind/sub; the movie does not parse the line.
      private function hzcCardMatch(kind:String, sub:String, name:String, value:String) : Object
      {
         if(kind == null) { kind = ""; }
         if(sub == null) { sub = ""; }
         if(name == null) { name = ""; }
         if(value == null) { value = ""; }
         if(String(kind).length == 0) { return null; }
         return {"kind":String(kind),"sub":String(sub),"title":this.hzcCardTitle(kind,sub,name),"tone":this.hzcCardTone(kind,sub),"value":(kind == "game" && value == "GAME") ? this.hzcGameTitle() : String(value)};
      }
      // [Comms] GameCardTitle: the small label on the DLL's generic game notice (kind "game", name / value "GAME",
      // hz_msg_match.h GameNotice): 0 NONE (default, just the message), 1 DATA, 2 MISC. 3 (the old GAME title) is
      // read as NONE (the card hides both INFO and GAME). Read once per card draw (hzcCardDraw -> hzcCardMatch);
      // ARTIFACT labels and the Message Log are unchanged. No text matching.
      private static const HZC_GAME_TITLES:Array = ["INFO","DATA","MISC","GAME"];
      private function hzcGameTitle() : String
      {
         var i:int = this.hzcCfg != null ? int(this.hzcCfg.GameCardTitle) : 0;
         if(i < 0 || i >= HZC_GAME_TITLES.length) { i = 0; }
         return this.hzcLt(String(HZC_GAME_TITLES[i]));
      }
      // -1 means the F11 accent. Tone is the icon and the chip. The left bar stays the accent.
      private function hzcCardTone(kind:String, sub:String) : int
      {
         if(kind == "credits")
         {
            if(sub == "gain") { return HZC_GRN; }
            return HZC_RED;
         }
         if(sub == "gained" || sub == "worse" || sub == "furious" || sub == "caught" || sub == "takeback" || sub == "lock" || sub == "alarm" || sub == "bounty-add") { return HZC_RED; }
         if(sub == "improved" || sub == "severity" || sub == "cured" || sub == "friend" || sub == "ally" || sub == "partner" || sub == "calm") { return HZC_GRN; }
         if(sub == "attempted" || sub == "unfollow" || sub == "follow-unavailable" || sub == "uncompanion" || sub == "companion-unavailable" || sub == "uncrew" || sub == "crew-unavailable" || sub == "busy" || sub == "angry" || sub == "trespass" || sub == "witness") { return HZC_CARD_AMB; }
         return -1;
      }
      private function hzcCardPhrase(sub:String) : String
      {
         if(sub == "gained") { return this.hzcLt("Gained"); }
         if(sub == "worse") { return this.hzcLt("Became worse"); }
         if(sub == "improved") { return this.hzcLt("Prognosis improved"); }
         if(sub == "severity") { return this.hzcLt("Severity improved"); }
         if(sub == "attempted") { return this.hzcLt("Attempted to cure"); }
         if(sub == "cured") { return this.hzcLt("Cured"); }
         if(sub == "follow") { return this.hzcLt("Is now following you."); }
         if(sub == "unfollow") { return this.hzcLt("Is no longer following you."); }
         if(sub == "follow-available") { return this.hzcLt("Is available to be your follower."); }
         if(sub == "follow-unavailable") { return this.hzcLt("Is no longer available to be your follower."); }
         if(sub == "companion") { return this.hzcLt("Is now your Active Companion."); }
         if(sub == "uncompanion") { return this.hzcLt("Is no longer your Active Companion."); }
         if(sub == "companion-available") { return this.hzcLt("Is available to be your Companion."); }
         if(sub == "companion-unavailable") { return this.hzcLt("Is no longer available to be your companion."); }
         if(sub == "crew") { return this.hzcLt("Is now an Active Crew Member."); }
         if(sub == "uncrew") { return this.hzcLt("Is no longer an Active Crew Member."); }
         if(sub == "crew-available") { return this.hzcLt("Is available for your Crew."); }
         if(sub == "crew-unavailable") { return this.hzcLt("Is no longer available for your Crew."); }
         if(sub == "friend") { return this.hzcLt("Considers you a friend."); }
         if(sub == "ally") { return this.hzcLt("Considers you an ally."); }
         if(sub == "partner") { return this.hzcLt("Considers you a committed partner."); }
         if(sub == "angry") { return this.hzcLt("Is angry with you."); }
         if(sub == "calm") { return this.hzcLt("Is no longer angry with you."); }
         if(sub == "furious") { return this.hzcLt("Is furious with you and will no longer be your companion."); }
         return "";
      }
      private function hzcCardTitle(kind:String, sub:String, name:String) : String
      {
         var n:String = name == null ? "" : String(name);
         if(kind == "credits")
         {
            if(sub == "kid") { return this.hzcLt("KID STUFF"); }
            if(sub == "bounty") { return this.hzcLt("BOUNTY PAID"); }
            return this.hzcLt("CREDITS");
         }
         if(kind == "crime")
         {
            if(sub == "takeback" || sub == "lock") { return this.hzcLt("CAUGHT"); }
            if(sub == "caught") { return this.hzcLt("PICKPOCKET"); }
            if(sub == "alarm") { return this.hzcLt("ALARM"); }
            if(sub == "trespass") { return this.hzcLt("TRESPASS"); }
            if(sub == "witness") { return this.hzcLt("WITNESS"); }
            if(sub == "bounty-add") { return this.hzcLt("BOUNTY"); }
            return this.hzcLt("CRIME");
         }
         if(kind == "game" && n == "GAME") { return this.hzcGameTitle(); }   // [Comms] GameCardTitle
         if(n.length > 0) { return n.toUpperCase(); }
         if(kind == "medical") { return this.hzcLt("AFFLICTION"); }
         if(kind == "crew") { return this.hzcLt("CREW"); }
         if(sub == "busy") { return this.hzcLt("BUSY"); }
         if(sub == "calmed") { return this.hzcLt("CALMED"); }
         if(sub == "caught") { return this.hzcLt("PICKPOCKET"); }
         if(kind == "game") { return n.length > 0 ? n.toUpperCase() : this.hzcLt("GAME"); }
         return this.hzcLt("NOTICE");
      }
      // =================== 0.43.5 message card v3 ===================
      // One chrome for every Horizon message card (the DLL cards and the companion reaction card): 460 wide, 16 radius, the
      // mission toast's fill, edge and accent bar, a round icon tile, a small tone header, an uppercase title and up to two
      // body lines. There is no timer line: the card fades with the game's own line (hzcRxPlace). The fill follows
      // [Style] CardBgOpacity / CardOpacity (the F11 panel rule); the whole card (fill and text) fades with the game's HUD
      // opacity once, through the card's alpha.
      // [Style] Compact = 1 draws the 56 unit one-line card. At most HZC_V3_MAX cards show at once (the newest); the
      // game's own lines stay covered, so a hidden card never reveals one. Drawn on an edge only (hzcRxPlace compares hzcRxRev and the message).
      private static const HZC_V3_W:Number = 460;
      private static const HZC_V3_MAX:int = 3;
      private static const HZC_V3_TTL:uint = 0xF2F7F9;
      private static const HZC_V3_BODY:uint = 0x96A6AE;
      private function hzcV3Fs(size:Number, z:Number) : Number { return Math.max(13,Math.round(size * z)); }
      private function hzcV3Fill() : Number
      {
         var bg:Number = Number(this.hzcCfg.CardBgOpacity);
         if(isNaN(bg)) { bg = 92; }
         var a:Number = Math.max(0,Math.min(100,bg)) / 100;
         var co:Number = Number(this.hzcCfg.CardOpacity);
         if(isNaN(co)) { co = 1; }
         if(co < 1) { a = a * Math.max(0.2,co); }   // above 1 adds nothing: the same rule as the F11 panels
         return Math.max(0,Math.min(1,a));   // the game's HUD opacity is not in here: the card's alpha carries it once (hzcRxPlace / hzcRxAnchor)
      }
      // one-line field cut to maxW with "...": a binary search (about log2 of the length passes, not one per character)
      private function hzcV3Fit(tf:TextField, maxW:Number) : void
      {
         if(tf.textWidth <= maxW) { return; }
         var s:String = tf.text;
         var f:TextFormat = tf.getTextFormat();
         var lo:int = 1;
         var hi:int = s.length - 1;
         var best:int = 1;
         var last:int = 0;
         while(lo <= hi)
         {
            var mid:int = (lo + hi) >> 1;
            last = mid;
            tf.text = s.substr(0,mid).replace(/\s+$/,"") + "...";
            tf.setTextFormat(f);
            if(tf.textWidth <= maxW) { best = mid; lo = mid + 1; } else { hi = mid - 1; }
         }
         if(last != best)
         {
            tf.text = s.substr(0,best).replace(/\s+$/,"") + "...";
            tf.setTextFormat(f);
         }
      }
      // body text: wraps at maxW and keeps at most maxLines lines; the rest is cut at a word boundary and ends in "..."
      // one pass: getLineOffset(maxLines) is the first character of the line after the last we keep; then at most two
      // word step-backs if the ellipsis still overflows (1 to 3 relayouts). Binary search is the fallback if
      // getLineOffset is missing or the one-pass cut still overflows.
      private function hzcV3Body(tf:TextField, s:String, size:Number, col:uint, maxW:Number, maxLines:int) : void
      {
         tf.multiline = true;
         tf.wordWrap = true;
         tf.autoSize = TextFieldAutoSize.LEFT;
         tf.width = Math.round(maxW);
         this.hzcSet(tf,s,"rg",size,col,0,"left");
         if(tf.numLines <= maxLines) { return; }
         var f:TextFormat = tf.getTextFormat();
         var cut:int = -1;
         try { cut = int(tf.getLineOffset(maxLines)); } catch(eOff:Error) { cut = -1; }
         if(cut > 0)
         {
            var sp0:int = s.lastIndexOf(" ",cut - 1);
            if(sp0 > 0) { cut = sp0; }
            var n:int = 0;
            while(n < 3)
            {
               tf.text = s.substr(0,cut).replace(/[\s,;:.\-]+$/,"") + "...";
               tf.setTextFormat(f);
               if(tf.numLines <= maxLines) { return; }
               var sp1:int = s.lastIndexOf(" ",cut - 1);
               if(sp1 <= 0) { break; }
               cut = sp1;
               n++;
            }
            if(tf.numLines <= maxLines) { return; }
         }
         var lo:int = 1;
         var hi:int = s.length - 1;
         var best:int = 1;
         while(lo <= hi)
         {
            var mid:int = (lo + hi) >> 1;
            tf.text = s.substr(0,mid).replace(/[\s,;:.\-]+$/,"") + "...";
            tf.setTextFormat(f);
            if(tf.numLines <= maxLines) { best = mid; lo = mid + 1; } else { hi = mid - 1; }
         }
         var spb:int = s.lastIndexOf(" ",best);
         if(spb > 0) { best = spb; }
         tf.text = s.substr(0,best).replace(/[\s,;:.\-]+$/,"") + "...";
         tf.setTextFormat(f);
      }
      private function hzcV3Icon(g:*, glyph:String, dir:int, cx:Number, cy:Number, z:Number, col:uint) : void
      {
         if(glyph == "credits")
         {
            g.lineStyle(2 * z,col,1,true);
            g.drawCircle(cx - 3.5 * z,cy,6.5 * z);
            g.drawCircle(cx + 3.5 * z,cy,6.5 * z);
            g.lineStyle();
            return;
         }
         if(glyph == "crew")
         {
            g.lineStyle(2 * z,col,1,true,"normal","round","round");
            g.drawCircle(cx,cy - 4.5 * z,4 * z);
            g.moveTo(cx - 8 * z,cy + 9 * z);
            g.curveTo(cx,cy - 0.5 * z,cx + 8 * z,cy + 9 * z);
            g.lineStyle();
            return;
         }
         if(glyph == "medical")
         {
            g.lineStyle(3 * z,col,1,true,"normal","round","round");
            g.moveTo(cx - 8 * z,cy); g.lineTo(cx + 8 * z,cy);
            g.moveTo(cx,cy - 8 * z); g.lineTo(cx,cy + 8 * z);
            g.lineStyle();
            return;
         }
         if(glyph == "pause")
         {
            g.beginFill(col,1);
            g.drawRoundRect(cx - 7 * z,cy - 8 * z,4.5 * z,16 * z,2 * z,2 * z);
            g.drawRoundRect(cx + 2.5 * z,cy - 8 * z,4.5 * z,16 * z,2 * z,2 * z);
            g.endFill();
            return;
         }
         if(glyph == "rx")
         {
            var n:int = dir < 0 ? -dir : dir;
            var j:int = 0;
            g.lineStyle(2.4 * z,col,1,true,"normal","round","round");
            while(j < n)
            {
               var oy:Number = n == 2 ? (j == 0 ? -4.2 * z : 4.2 * z) : 0;
               if(dir > 0) { g.moveTo(cx - 6.5 * z,cy + oy + 3.2 * z); g.lineTo(cx,cy + oy - 3.2 * z); g.lineTo(cx + 6.5 * z,cy + oy + 3.2 * z); }
               else { g.moveTo(cx - 6.5 * z,cy + oy - 3.2 * z); g.lineTo(cx,cy + oy + 3.2 * z); g.lineTo(cx + 6.5 * z,cy + oy - 3.2 * z); }
               j++;
            }
            g.lineStyle();
            return;
         }
         // info
         g.lineStyle(2 * z,col,1,true);
         g.drawCircle(cx,cy,9 * z);
         g.lineStyle();
         g.beginFill(col,1);
         g.drawCircle(cx,cy - 4 * z,1.5 * z);
         g.drawRoundRect(cx - 1.2 * z,cy - 1 * z,2.4 * z,6.5 * z,1.2 * z,1.2 * z);
         g.endFill();
      }
      // The one card builder. hdr: small tone line; ttl: the uppercase title; txt: the body; both of the first two may be empty.
      private function hzcV3Card(e:Object, hdr:String, ttl:String, txt:String, tone:uint, ttlCol:uint, glyph:String, dir:int) : Boolean
      {
         if(e == null || this.hzcRxLayer == null || this.hzcCfg == null) { return false; }
         var z:Number = this.hzcCardZ();
         var cmp:Boolean = int(this.hzcCfg.Compact) == 1;
         var acc:uint = this.hzcAccent();
         var W:Number = Math.round(HZC_V3_W * z);
         if(txt == null) { txt = ""; }
         txt = txt.split("\r").join(" ").split("\n").join(" ");
         if(hdr.length == 0 && ttl.length == 0 && txt.length == 0) { ttl = "NOTICE"; }
         var c:Sprite = new Sprite();
         c.mouseEnabled = false;
         c.mouseChildren = false;
         var g:* = c.graphics;
         if(g == null) { return false; }
         var H:Number = 0;
         var tx:Number = 0;
         var maxW:Number = 0;
         var hd:TextField = null;
         var tt:TextField = null;
         var bd:TextField = null;
         var cx:Number = 0;
         var cy:Number = 0;
         var isc:Number = z;
         var fs:Number = 0;
         if(!cmp)
         {
            tx = Math.round(80 * z);
            maxW = W - tx - Math.round(18 * z);
            if(hdr.length > 0)
            {
               fs = this.hzcV3Fs(13,z);
               hd = this.hzcField(true);
               this.hzcSet(hd,hdr,"nm",fs,tone,Math.round(fs * 0.18),"left");
               this.hzcV3Fit(hd,maxW);
            }
            if(ttl.length > 0)
            {
               fs = this.hzcV3Fs(19,z);
               tt = this.hzcField(true);
               this.hzcSet(tt,ttl,"nm",fs,ttlCol,Math.round(fs * 0.12),"left");
               this.hzcV3Fit(tt,maxW);
            }
            var nb:int = 0;
            if(txt.length > 0)
            {
               bd = this.hzcField(false);
               this.hzcV3Body(bd,txt,this.hzcV3Fs(16,z),(hd == null && tt == null) ? HZC_TXT : HZC_V3_BODY,maxW,2);   // a card that is only a message: the full text color
               nb = Math.max(1,Math.min(2,bd.numLines));
            }
            var rowsH:Number = (hd != null ? 17 : 0) + (tt != null ? 26 : 0) + nb * 22;
            H = Math.max(Math.round(56 * z),Math.round((23 + rowsH) * z));
            var off:Number = Math.round((H - (23 + rowsH) * z) / 2);
            var yy:Number = off + Math.round(10 * z);
            if(hd != null) { hd.x = tx; hd.y = yy; yy += Math.round(17 * z); c.addChild(hd); }
            if(tt != null) { tt.x = tx; tt.y = yy; yy += Math.round(26 * z); c.addChild(tt); }
            if(bd != null) { bd.x = tx; bd.y = yy; c.addChild(bd); }
            cx = Math.round(44 * z);
            cy = Math.round(Math.min(H / 2,44 * z));
            this.hzcCard(g,W,H,16 * z,this.hzcV3Fill(),acc,10 * z,3 * z);
            g.beginFill(0x060A0E,0.92); g.drawCircle(cx,cy,24 * z); g.endFill();
            g.lineStyle(1.4 * z,tone,0.45,true); g.drawCircle(cx,cy,19 * z); g.lineStyle();
         }
         else
         {
            // Compact: one line, 56 units. The title (or the body when there is none) and, if it fits whole, a muted snippet.
            H = Math.round(56 * z);
            tx = Math.round(58 * z);
            maxW = W - tx - Math.round(18 * z);
            var sCol:uint = HZC_V3_BODY;
            var snip:String = txt;
            if(ttl.length == 0 && hdr.length > 0) { ttl = hdr; ttlCol = tone; hdr = ""; }
            if(snip.length == 0 && hdr.length > 0 && ttl.length > 0) { snip = hdr; sCol = tone; }
            if(ttl.length > 0)
            {
               fs = this.hzcV3Fs(16,z);
               tt = this.hzcField(true);
               this.hzcSet(tt,ttl,"nm",fs,ttlCol,Math.round(fs * 0.08 * 10) / 10,"left");
               this.hzcV3Fit(tt,maxW);
               tt.x = tx; tt.y = Math.round(H / 2 - tt.height / 2);
               c.addChild(tt);
               if(snip.length > 0)
               {
                  var room:Number = maxW - Math.ceil(tt.textWidth) - Math.round(12 * z);
                  if(room >= Math.round(60 * z))
                  {
                     bd = this.hzcField(false);
                     this.hzcSet(bd,snip,"rg",this.hzcV3Fs(14,z),sCol,0,"left");
                     if(bd.textWidth <= room)   // measured once: it fits whole or it is left out (no cut-off stub)
                     {
                        bd.x = tx + Math.ceil(tt.textWidth) + Math.round(12 * z);
                        bd.y = Math.round(tt.y + (tt.height - bd.height) * 0.8);
                        c.addChild(bd);
                     }
                  }
               }
            }
            else
            {
               fs = this.hzcV3Fs(15,z);
               bd = this.hzcField(false);
               this.hzcSet(bd,txt,"rg",fs,HZC_TXT,0,"left");
               this.hzcV3Fit(bd,maxW);
               bd.x = tx; bd.y = Math.round(H / 2 - bd.height / 2);
               c.addChild(bd);
            }
            cx = Math.round(30 * z);
            cy = Math.round(H / 2);
            isc = z * 0.67;
            this.hzcCard(g,W,H,16 * z,this.hzcV3Fill(),acc,10 * z,3 * z);
            g.beginFill(0x060A0E,0.92); g.drawCircle(cx,cy,16 * z); g.endFill();
            g.lineStyle(1.2 * z,tone,0.45,true); g.drawCircle(cx,cy,12.5 * z); g.lineStyle();
         }
         this.hzcV3Icon(g,glyph,dir,cx,cy,isc,tone);
         c.visible = false;
         this.hzcRxLayer.addChild(c);
         e.c = c;
         e.w = W;
         e.h = H;
         return true;
      }
      private function hzcCardDraw(e:Object) : void
      {
         if(e == null) { return; }
         this.hzcRxDrop(e);
         if(this.hzcRxLayer == null || this.hzcCfg == null) { return; }
         var kind:String = e.kind != null ? String(e.kind) : "";
         var sub:String = e.sub != null ? String(e.sub) : "";
         var name:String = e.n != null ? String(e.n) : "";
         var value:String = e.value != null ? String(e.value) : "";
         var raw:String = e.tx != null ? String(e.tx) : "";
         var hit:Object = this.hzcCardMatch(kind,sub,name,value);
         if(hit == null) { return; }
         var toneI:int = int(hit.tone);
         var tone:uint = toneI < 0 ? this.hzcAccent() : uint(toneI);
         value = String(hit.value);
         var phrase:String = "";
         if(kind == "unavailable" || kind == "credits" || kind == "crime") { phrase = raw; }
         else
         {
            phrase = this.hzcCardPhrase(sub);
            if(kind == "medical")
            {
               var grp:String = this.hzcAlertGroup(name);
               if(grp.length > 0) { phrase = phrase.length > 0 ? phrase + " · " + grp : grp; }
            }
            if(phrase.length == 0) { phrase = raw; }
         }
         // header (small, tone color) / title (large, white) / body. The generic game notice has no type label:
         // INFO and GAME are hidden; DATA, MISC and ARTIFACT still show as the header.
         var hdr:String = "";
         var ttl:String = "";
         var glyph:String = "info";
         var ttlCol:uint = HZC_V3_TTL;
         if(kind == "credits")
         {
            hdr = String(hit.title);
            ttl = value.length > 0 ? value + " " + this.hzcLt("CR") : "";
            ttlCol = tone;
            glyph = "credits";
         }
         else if(kind == "game")
         {
            var gh:String = String(hit.title);
            hdr = (gh == "INFO" || gh == "GAME") ? "" : gh;
         }
         else
         {
            hdr = value.toUpperCase();
            ttl = String(hit.title);
            glyph = kind == "crew" ? "crew" : (kind == "medical" ? "medical" : "pause");
         }
         if(hdr.length > 0 && hdr == ttl) { hdr = ""; }
         if(int(e.cnt) > 1)   // r6: merged identical messages
         {
            if(ttl.length > 0) { ttl = ttl + "  x" + int(e.cnt); }
            else if(hdr.length > 0) { hdr = hdr + "  x" + int(e.cnt); }
            else { hdr = "X" + int(e.cnt); }
         }
         if(!this.hzcV3Card(e,hdr,ttl,phrase,tone,ttlCol,glyph,0)) { return; }
         if(kind == "crew" && this.hzcRxDbgOn)
         {
            try { this.hzcRxDbgPush("crew card: path=hzcCardDraw sub=" + sub + " name=\"" + this.hzcRxDbgEsc(name) + "\" raw=\"" + this.hzcRxDbgEsc(raw) + "\""); } catch(eCrew:Error) { }
         }
      }
      private function hzcRxDraw(e:Object, newest:Boolean) : void
      {
         if(e == null) { return; }
         if(e.kind != null && String(e.kind).length > 0 && String(e.kind) != "reaction")
         {
            this.hzcCardDraw(e);
            return;
         }
         this.hzcRxDrop(e);
         if(this.hzcRxLayer == null || this.hzcCfg == null) { return; }
         var k:int = int(e.k);
         if(k < 0 || k >= HZC_RX_LBL.length || k >= HZC_RX_COL.length || k >= HZC_RX_DIR.length) { return; }
         if(int(this.hzcCfg.SubCard) == 1)
         {
            // 0.43.5: the card form is the v3 card (header = the reaction, title = the name); the text-only form below (SubCard other than 1) is unchanged
            if(e.n == null) { e.n = ""; }
            var rlb:String = this.hzcLt(String(HZC_RX_LBL[k])) + (int(e.cnt) > 1 ? "  x" + int(e.cnt) : "");   // r6: xN
            var rnc:uint = int(this.hzcCfg.SpeakerColor) >= 0 ? this.hzcSpeakerCol() : HZC_V3_TTL;
            this.hzcV3Card(e,rlb,String(e.n).toUpperCase(),"",uint(HZC_RX_COL[k]),rnc,"rx",int(HZC_RX_DIR[k]));
            return;
         }
         var c:Sprite = new Sprite();
         c.mouseEnabled = false;
         c.mouseChildren = false;
         var z:Number = this.hzcRxScale();
         var col:uint = uint(HZC_RX_COL[e.k]);
         var fs:Number = Math.max(13,Math.round(14 * z));
         var h:Number = Math.round(44 * z);
         var nm:TextField = this.hzcField(true);
         if(nm == null) { return; }
         // Same uppercase as the subtitle speaker and the speaker card. All-caps game text is not a second style.
         if(e.n == null) { e.n = ""; }
         this.hzcSet(nm,String(e.n).toUpperCase(),"nm",fs,this.hzcSpeakerCol(),Math.round(fs * 0.1 * 10) / 10,"left");
         var lb:TextField = this.hzcField(true);
         if(lb == null) { return; }
         this.hzcSet(lb,this.hzcLt(String(HZC_RX_LBL[e.k])) + (int(e.cnt) > 1 ? "  x" + int(e.cnt) : ""),"nm",fs,col,Math.round(fs * 0.12 * 10) / 10,"left");   // r6: xN
         var nx:Number = Math.round((14 + 30 + 12) * z);
         var nw:Number = Math.ceil(nm.textWidth);
         if(isNaN(nw) || nw < 0) { nw = 0; }
         var lx:Number = Math.round(nx + nw + 14 * z);
         var lw:Number = Math.ceil(lb.textWidth);
         if(isNaN(lw) || lw < 0) { lw = 0; }
         var w:Number = Math.round(lx + lw + 18 * z);
         if(w < 40) { w = 40; }
         if(h < 20) { h = 20; }
         var g:* = c.graphics;
         if(g == null) { return; }
         // chevron tile
         var tr:Number = 15 * z;
         var tcx:Number = 14 * z + tr;
         var tcy:Number = h / 2;
         g.lineStyle(1,col,170 / 255,true);
         g.beginFill(0xFFFFFF,12 / 255); g.drawCircle(tcx,tcy,tr); g.endFill();
         var d:int = int(HZC_RX_DIR[e.k]);
         var n:int = d < 0 ? -d : d;
         var hw:Number = 6 * z;
         var hh:Number = 3 * z;
         var j:int = 0;
         g.lineStyle(2.2 * z,col,1,true,"normal","round","round");
         while(j < n)
         {
            var oy:Number = n == 2 ? (j == 0 ? -4 * z : 4 * z) : 0;
            var cy:Number = tcy + oy;
            if(d > 0) { g.moveTo(tcx - hw,cy + hh); g.lineTo(tcx,cy - hh); g.lineTo(tcx + hw,cy + hh); }
            else { g.moveTo(tcx - hw,cy - hh); g.lineTo(tcx,cy + hh); g.lineTo(tcx + hw,cy - hh); }
            j++;
         }
         g.lineStyle();
         // separator dot
         g.beginFill(HZC_RX_LABEL,160 / 255); g.drawCircle(nx + nw + 7 * z,tcy,1.5 * z); g.endFill();
         nm.x = nx; nm.y = Math.round(h / 2 - nm.height / 2);
         lb.x = lx; lb.y = Math.round(h / 2 - lb.height / 2);
         var gf:GlowFilter = new GlowFilter(0x000000,0.85,4,4,3,1);   // the text-only form: a soft dark outline so it stays readable
         nm.filters = [gf]; lb.filters = [gf];
         c.addChild(nm);
         c.addChild(lb);
         c.visible = false;
         this.hzcRxLayer.addChild(c);
         e.c = c; e.w = w; e.h = h;
      }
      // =================== v0.37 shared settings reader (hzc37) ===================
      // ONE helper, spliced into every movie that reads the settings (hudmenu + hudmenu_lrg as hz37, hudmessagesmenu
      // x2 as hzc37, dialoguemenu x2 as hzd37; generated from hzini_shared.as, so the copies are
      // identical apart from the prefix). It reads HorizonUI.default.ini, HorizonUI.user.ini, HorizonUI.state.ini and the
      // legacy HorizonUI.ini (paths relative to Data/Interface) one after the other and hands every waiting callback the
      // merged text: the defaults with user.ini laid over (hzc37Compose; mirrors HZF::Compose in HorizonUI.dll). A missing
      // file is normal: its IOErrorEvent is caught and counts as no file. The game logs every failed open, so
      // HorizonUI.ini is opened at most once, and only when Compose still needs that unshipped file.
      // No defaults file -> the legacy HorizonUI.ini is the base. Nothing at all -> null (callers keep built-in defaults).
      private static const hzc37_FILES:Array = ["HorizonUI/HorizonUI.default.ini","HorizonUI/HorizonUI.user.ini","HorizonUI/HorizonUI.state.ini","HorizonUI/HorizonUI.ini"];
      private static const hzc37_BOM:String = String.fromCharCode(0xFEFF);
      private var hzc37Ldr:URLLoader = null;
      private var hzc37Step:int = 0;          // 0 idle, n = reading hzc37_FILES[n - 1]
      private var hzc37T0:Number = 0;
      private var hzc37Got:Array = null;
      private var hzc37Q:Array = [];          // callbacks of the running read
      private var hzc37N:Array = [];          // callbacks that arrived meanwhile (they get a fresh read)
      private var hzc37Leg:String = null;     // last text of HorizonUI.ini, or null when that open missed
      private var hzc37LegTry:int = 0;        // 0 = not opened yet, 1 = opened once
      private function hzc37Ws(c:String) : Boolean { return c == " " || c == "\t" || c == "\r" || c == "\n"; }
      private function hzc37Trim(s:String) : String
      {
         var b:int = 0;
         var e:int = s.length;
         while(b < e && (this.hzc37Ws(s.charAt(b)) || s.charAt(b) == hzc37_BOM)) { b++; }
         while(e > b && this.hzc37Ws(s.charAt(e - 1))) { e--; }
         return s.substring(b,e);
      }
      private function hzc37Blank(s:String) : Boolean { return this.hzc37Trim(s).length == 0; }
      private function hzc37Lines(t:String) : Array
      {
         var out:Array = [];
         if(t == null || t.length == 0) { return out; }
         if(t.charAt(0) == hzc37_BOM) { t = t.substr(1); }
         var p:int = 0;
         while(p < t.length)
         {
            var q:int = t.indexOf("\n",p);
            var ln:String = q < 0 ? t.substr(p) : t.substring(p,q);
            if(ln.length > 0 && ln.charAt(ln.length - 1) == "\r") { ln = ln.substr(0,ln.length - 1); }
            out.push(ln);
            if(q < 0) { break; }
            p = q + 1;
         }
         return out;
      }
      // "[Name]" -> canonical section name (lower case; pre-v0.31 names aliased), or null
      private function hzc37Hdr(ln:String) : String
      {
         var t:String = this.hzc37Trim(ln);
         if(t.length < 3 || t.charAt(0) != "[") { return null; }
         var e:int = t.indexOf("]");
         if(e < 2) { return null; }
         return this.hzc37Trim(t.substring(1,e)).toLowerCase();
      }
      private function hzc37Alias(n:String) : String
      {
         if(n == "cards v0.26") { return "cards extra"; }
         if(n == "effects v0.26") { return "effects"; }
         return n;
      }
      // key=value line -> {k: key lower case without blanks, o: key as written, v: value up to ';'}; null otherwise
      private function hzc37KV(ln:String) : Object
      {
         var t:String = this.hzc37Trim(ln);
         if(t.length == 0) { return null; }
         var c:String = t.charAt(0);
         if(c == ";" || c == "#" || c == "[") { return null; }
         var eq:int = t.indexOf("=");
         if(eq <= 0) { return null; }
         var o:String = this.hzc37Trim(t.substr(0,eq));
         var k:String = o.split(" ").join("").split("\t").join("").toLowerCase();
         if(k.length == 0) { return null; }
         var v:String = t.substr(eq + 1);
         var sc:int = v.indexOf(";");
         if(sc >= 0) { v = v.substr(0,sc); }
         return {"k":k,"o":o,"v":this.hzc37Trim(v)};
      }
      // sections; a second copy / the pre-v0.31 name merges into the first, old names first so the new name wins
      private function hzc37Parse(t:String) : Object
      {
         var d:Object = {"secs":[{"n":"","raw":[],"order":[],"kv":{}}],"idx":{"s_":0}};
         var lines:Array = this.hzc37Lines(t);
         var pass:int = 0;
         while(pass < 2)
         {
            var cur:Object = d.secs[0];
            var old:Boolean = false;
            for each(var ln:String in lines)
            {
               var h:String = this.hzc37Hdr(ln);
               if(h != null)
               {
                  old = h == "cards v0.26" || h == "effects v0.26";
                  var n:String = this.hzc37Alias(h);
                  if((pass == 0) != old) { cur = null; continue; }
                  if(d.idx["s_" + n] == undefined) { d.idx["s_" + n] = d.secs.length; d.secs.push({"n":n,"raw":[],"order":[],"kv":{}}); }
                  cur = d.secs[int(d.idx["s_" + n])];
                  cur.raw.push(ln);
                  continue;
               }
               if(cur == null) { continue; }
               if(pass == 0 && cur.n == "") { continue; }
               cur.raw.push(ln);
               var kv:Object = this.hzc37KV(ln);
               if(kv == null) { continue; }
               if(cur.kv["k_" + kv.k] == undefined) { cur.order.push(kv.k); }
               cur.kv["k_" + kv.k] = [kv.o,kv.v];
            }
            pass++;
         }
         return d;
      }
      private function hzc37SecOf(d:Object, kl:String) : String
      {
         for each(var s:Object in d.secs) { if(s.n != "" && s.kv["k_" + kl] != undefined) { return String(s.n); } }
         return "";
      }
      private function hzc37Flush(out:Array, sec:String, U:Object, ext:Object, flushed:Object) : void
      {
         if(sec == "" || flushed["s_" + sec] == true) { return; }
         flushed["s_" + sec] = true;
         var e:Array = ext["s_" + sec];
         if(e == null || e.length == 0) { return; }
         var blanks:int = 0;
         while(out.length > 0 && this.hzc37Blank(String(out[out.length - 1]))) { out.pop(); blanks++; }
         for each(var k:String in e)
         {
            var p:Array = U["s_" + sec]["k_" + k];
            out.push(String(p[0]) + "=" + String(p[1]));
         }
         while(blanks > 0) { out.push(""); blanks--; }
      }
      // base with the player's values laid over it: known keys replace the base value in place, unknown keys of a known
      // section are appended to it, sections the base lacks are appended verbatim. CRLF out.
      private function hzc37Overlay(base:String, over:String) : String
      {
         var B:Object = this.hzc37Parse(base);
         var O:Object = this.hzc37Parse(over);
         var U:Object = {};
         var ext:Object = {};
         var unk:Array = [];
         for each(var s:Object in O.secs)
         {
            if(s.n != "" && B.idx["s_" + s.n] == undefined) { unk.push(s); continue; }
            for each(var kl:String in s.order)
            {
               var sec:String = s.n == "" ? this.hzc37SecOf(B,kl) : String(s.n);
               if(sec == "") { continue; }
               if(U["s_" + sec] == undefined) { U["s_" + sec] = {}; }
               var m:Object = U["s_" + sec];
               if(m["k_" + kl] == undefined && B.secs[int(B.idx["s_" + sec])].kv["k_" + kl] == undefined)
               {
                  if(ext["s_" + sec] == undefined) { ext["s_" + sec] = []; }
                  (ext["s_" + sec] as Array).push(kl);
               }
               m["k_" + kl] = s.kv["k_" + kl];
            }
         }
         var out:Array = [];
         var cur:String = "";
         var flushed:Object = {};
         for each(var ln:String in this.hzc37Lines(base))
         {
            var h:String = this.hzc37Hdr(ln);
            if(h != null) { this.hzc37Flush(out,cur,U,ext,flushed); cur = this.hzc37Alias(h); out.push(ln); continue; }
            if(cur != "")
            {
               var kv:Object = this.hzc37KV(ln);
               if(kv != null && U["s_" + cur] != undefined && U["s_" + cur]["k_" + kv.k] != undefined)
               {
                  out.push(kv.o + "=" + String(U["s_" + cur]["k_" + kv.k][1]));
                  continue;
               }
            }
            out.push(ln);
         }
         this.hzc37Flush(out,cur,U,ext,flushed);
         for each(var us:Object in unk)
         {
            if(out.length > 0 && !this.hzc37Blank(String(out[out.length - 1]))) { out.push(""); }
            var r:Array = (us.raw as Array).concat();
            while(r.length > 0 && this.hzc37Blank(String(r[r.length - 1]))) { r.pop(); }
            for each(var rl:String in r) { out.push(rl); }
         }
         return out.length == 0 ? "" : out.join("\r\n") + "\r\n";
      }
      // def / user / state / legacy texts (null = file missing) -> the effective settings text, or null
      private function hzc37Compose(def:String, user:String, state:String, leg:String) : String
      {
         var hd:Boolean = def != null && def.length > 0;
         var hl:Boolean = leg != null && leg.length > 0;
         var base:String = hd ? def : (hl ? leg : null);
         var over:String = user != null ? user : (state == null && hd && hl ? leg : null);   // an old DLL still saves HorizonUI.ini
         if(base == null) { return over == null ? null : this.hzc37Overlay(over,""); }
         return this.hzc37Overlay(base,over != null ? over : "");
      }
      // read all four files, then cb(mergedText or null). Requests during a read get one fresh read afterwards.
      private function hzc37IniRead(cb:Function) : void
      {
         var now:Number = new Date().getTime();
         if(this.hzc37Step != 0 && now - this.hzc37T0 < 3000)
         {
            if(this.hzc37N.indexOf(cb) < 0) { this.hzc37N.push(cb); }
            return;
         }
         if(this.hzc37Step != 0 && this.hzc37Ldr != null) { try { this.hzc37Ldr.close(); } catch(e0:Error) { } }   // stuck: start over
         var q:Array = this.hzc37Step != 0 ? this.hzc37Q.concat(this.hzc37N) : [];
         this.hzc37N = [];
         if(q.indexOf(cb) < 0) { q.push(cb); }
         this.hzc37Q = q;
         this.hzc37Begin();
      }
      private function hzc37Begin() : void
      {
         this.hzc37Got = [null,null,null,null];
         this.hzc37T0 = new Date().getTime();
         this.hzc37Next(0);
      }
      private function hzc37IsLeg(i:int) : Boolean
      {
         if(i < 0 || i >= hzc37_FILES.length) { return false; }
         var pth:String = String(hzc37_FILES[i]);
         return pth.length >= 13 && pth.substr(pth.length - 13) == "HorizonUI.ini";
      }
      // HorizonUI.ini is not shipped. Skip it when Compose would ignore it, and open it only once when it would not.
      private function hzc37SkipLeg(i:int) : Boolean
      {
         if(!this.hzc37IsLeg(i)) { return false; }
         if(this.hzc37LegTry != 0) { return true; }
         var def:String = this.hzc37Got[0] == null ? null : String(this.hzc37Got[0]);
         var hd:Boolean = def != null && def.length > 0;
         if(hd && (this.hzc37Got[1] != null || this.hzc37Got[2] != null)) { return true; }
         return false;
      }
      private function hzc37Next(i:int) : void
      {
         this.hzc37Step = i + 1;
         if(i >= hzc37_FILES.length) { this.hzc37Ldr = null; this.hzc37Done(); return; }
         if(this.hzc37SkipLeg(i))
         {
            this.hzc37Got[i] = this.hzc37LegTry != 0 ? this.hzc37Leg : null;
            this.hzc37Next(i + 1);
            return;
         }
         try
         {
            this.hzc37Ldr = new URLLoader();
            this.hzc37Ldr.addEventListener(Event.COMPLETE,this.hzc37OnOk);
            this.hzc37Ldr.addEventListener(IOErrorEvent.IO_ERROR,this.hzc37OnErr);
            this.hzc37Ldr.addEventListener("securityError",this.hzc37OnErr);
            this.hzc37Ldr.load(new URLRequest(String(hzc37_FILES[i])));
         }
         catch(err:Error) { this.hzc37Next(i + 1); }
      }
      private function hzc37OnOk(e:Event) : void
      {
         if(e == null || e.target != this.hzc37Ldr) { return; }
         var i:int = this.hzc37Step - 1;
         try { this.hzc37Got[i] = String(this.hzc37Ldr.data); } catch(err:Error) { }
         if(this.hzc37IsLeg(i)) { this.hzc37Leg = this.hzc37Got[i] == null ? null : String(this.hzc37Got[i]); this.hzc37LegTry = 1; }
         this.hzc37Next(i + 1);
      }
      private function hzc37OnErr(e:Event) : void
      {
         if(e == null || e.target != this.hzc37Ldr) { return; }
         if(this.hzc37IsLeg(this.hzc37Step - 1)) { this.hzc37Leg = null; this.hzc37LegTry = 1; }
         this.hzc37Next(this.hzc37Step);   // missing file: counted once, not opened again
      }
      private function hzc37Done() : void
      {
         this.hzc37Step = 0;
         var g:Array = this.hzc37Got;
         var txt:String = null;
         try { txt = this.hzc37Compose(g[0],g[1],g[2],g[3]); } catch(errC:Error) { txt = null; }
         var cbs:Array = this.hzc37Q;
         this.hzc37Q = [];
         for each(var cb:Function in cbs) { try { cb(txt); } catch(errCb:Error) { } }
         if(this.hzc37N.length > 0 && this.hzc37Step == 0) { this.hzc37Q = this.hzc37N; this.hzc37N = []; this.hzc37Begin(); }
      }
      // =================== end shared settings reader ===================

      // =================== end Horizon UI Comms (HUD Messages) v0.35 ===================
   }
}

