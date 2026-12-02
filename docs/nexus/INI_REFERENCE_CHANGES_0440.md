# Advanced INI Configuration Reference v0.44.0.0: changes against HorizonUI.default.ini

Compared the article text (the 0.44.0.0 `HorizonUI.default.ini` that still says TargetAnchor is only 0 crosshair and 1 follow the target, has no `ObjectRingColor` key, and keeps `ObjectRing=0` with the comment "0 off, 1 container lists only, 2 vanilla") with `HorizonUI.default.ini`. The first comparison was commit `2f25c4c`. Later commits added `ObjectRingCustomColor`.

`[Cards]`, `[Style]`, and `[Scanner]` differ from that article text. No key was removed or renamed. `TargetAnchor` and `ObjectRingColor` keep the defaults they already had (`0` and `0`). `ObjectRingCustomColor` is new, and its default is empty. `AfflictionColorMode` and `AfflictionColorHex` are new in `[Style]`. `ScanShowInfo`, `ScanInfoX`, `ScanInfoY`, and `ScanInfoScale` are new in `[Scanner]`. Scanner name wrap and the Equipment "Weapon drawn only" reticle rule are behavior, not new keys. They are listed at the end so the article does not grow a setting for them.

## Unchanged sections

These match that 0.44.0.0 text, including NameHover and the Quick Menu keys:

General, Hotkeys, Compass, Cards Extra, Effects, Rules, Layout, UI, Comms, Scope, MessageLog, Debug.

NameHover is still in [Cards], default 0, with the same two comment lines. ObjectRing is still 0, with the same comment. QuickMenuHorizon, QuickMenuExtended, QuickMenuSlotCount, QuickMenuSlotsPerRow, QuickMenuExtendedLayout, and the empty-slot comment are unchanged in [Cards Extra].

## [Cards]

Comment only. The default stays `TargetAnchor=0`.

The article comment stops at "1 follow the target on screen". The current comment adds value 2 (Line End): the vanilla leader-line end, a fixed point. Only 2 sits on that point. 0 and 1 hide the vanilla line while the circle stays.

Replace the article's [Cards] block with:

[code]
[Cards]
; Card on/off. When each card shows is set in [Rules].
ShowJetpack=1
ShowVitals=1
ShowPlanet=1
ShowAfflictions=1
ShowAmmo=1
ShowQuests=1
ShowCompass=1
; Vehicle exit prompt: 1 = Horizon pill (the key the game shows, EXIT, a hold sweep). 0 = the game's prompt.
VehicleExitPill=1
; Planet pill: extra system / gravity line
PlanetDetails=0
; Target card (restyled activate prompt). 0 = vanilla prompt untouched. Scanner / inventory prompts always stay vanilla
ShowTarget=1
; Target anchor: 0 crosshair, 1 follow the target on screen, 2 the vanilla leader-line end (a fixed point). Only 2 sits on that point. 0 and 1 hide the vanilla line while the circle stays, so the line does not end away from the card
TargetAnchor=0
TargetShowValue=1
; ShowAmmo = the EQUIPMENT card (always the v0.26 layout: A normally, C in compact mode)
; v0.34 card size: -1 = GLOBAL ([Style] HudScale), 0.60 - 1.60 = CUSTOM (this card's own size; HudScale no longer applies to it)
; CompactScale = the compact strips card. Hover / container sizes are [Style] HoverScale / ContainerScale
JetpackScale=-1
VitalsScale=-1
CharacterScale=-1
XpToastScale=-1
PlanetScale=-1
AfflictionsScale=-1
EquipmentScale=-1
QuestsScale=-1
CompassScale=-1
EnemyScale=-1
StealthScale=-1
HazardScale=-1
CompactScale=-1
WatchScale=-1
; v0.42 vitals card layout: 0 = vertical (health above O2, default), 1 = horizontal (O2 beside health, one row); F11 > CARDS or ARRANGE CARDS (L)
VitalsLayout=0
; Name hover on the target card: 0 = compact one-line pill (default), 1 = the full card.
; Empty or any other value uses compact.
NameHover=0
; Health and oxygen: 0 = full cards (default), 1 = the COMPACT MODE card (boost, health, and oxygen together).
; If COMPACT MODE is on, that same card shows either way. Empty or any other value uses full.
VitalsBars=0
; v0.34 card compact form: -1 = GLOBAL ([Style] Compact), 0 off, 1 on. Jetpack / vitals / afflictions follow the global Compact
CharacterCompact=-1
PlanetCompact=-1
EquipmentCompact=-1
QuestsCompact=-1
CompassCompact=-1
HazardCompact=-1
; v0.43.3 quest tracker: QuestsWidth 380 - 660 (380 = the classic width), QuestsMaxHeight 100 - 300 (the card never grows past it),
;   QuestsWrap 1 = long text starts a new line at the same font size (only text still too long at the max height ends in ...), 0 = one line
QuestsWidth=380
QuestsMaxHeight=160
QuestsWrap=1
[/code]

## [Style]

`ObjectRingColor` was already in the file at `2f25c4c`, default `0`. `ObjectRingCustomColor` was added after that comparison. The ObjectRing comment and `ObjectRing=0` are unchanged.

`ObjectRingColor`: 0 is vanilla (the game's own color, the default). 1 is the live HUD accent. The values after 1 are the Accent Color swatches in that same order, Custom last (2 through 15). Applied when the value changes or when the ring appears, not every frame.

`ObjectRingCustomColor`: the `#RRGGBB` used only when that Custom swatch is selected. Same six-digit check as `AccentHex`. Empty after trim means none: Custom uses the built-in accent, not `AccentHex`, and a later empty re-read clears a color that was already saved. An invalid non-empty value such as `#GG0000` keeps the last good color. Applied when the value changes or when the ring appears, not every frame.

Replace the article's [Style] block with:

[code]
[Style]
; Card opacity 0.2 - 1.6 (above 1.0: fully opaque, then darker on dark cards / brighter on light cards)
CardOpacity=1.0
; Card background 0 - 100. Linear alpha. 0 is clear, 92 is 92 percent, 100 is solid. Empty or non-numeric = 92.
CardBgOpacity=92
; Card shadow 0 - 100. 0 is none, 12 is the built-in strength, 100 is strong. Empty or non-numeric = 12.
CardShadow=12
; Container / crosshair card opacity 0.2 - 1.6 (target tag, container list, item card); CardOpacity is for the HUD cards
ContainerOpacity=1.0
; F11 window background 30 - 100. Linear alpha. 30 is the minimum, 93 is 93 percent, 100 is solid. Empty or non-numeric = 93.
SettingsOpacity=93
; 0 cyan, 1 teal, 2 amber, 3 violet, 4 lime, 5 white, 6 rose, 7 orange, 8 sky, 9 gold, 10 mint, 11 steel, 12 deep blue, 13 custom (AccentHex)
AccentColor=0
; Optional custom accent, e.g. AccentHex=#FF8800 (leave empty for none)
AccentHex=
; Card background: 0 slate, 1 graphite, 2 navy, 3 deep teal, 4 plum, 5 crimson, 6 storm gray,
;   7 light gray, 8 white, 9 pale blue, 10 pale amber, 11 pale mint, 12 custom (CardHex). Light cards use dark text.
CardColor=0
; Optional custom card color, e.g. CardHex=#E8ECEF (leave empty for none)
CardHex=
; Size of all Horizon cards 0.7 - 1.4
HudScale=1.0
SmoothBars=1
FadeCards=1
CombatDim=1
; Opacity of cards out of combat when CombatDim=1
DimOpacity=0.6
HazardAlert=1
Compact=0
; Distance of cards from the screen edges (20 - 200). Every card follows it: default spots sit this far in, cards moved
;   in ARRANGE CARDS keep their distance from this line at their nearest edge. The compass top follows it too.
Margin=40
; Text tone: 0 auto (dark text on light cards), 1 always light text, 2 always dark text
TextTone=0
; F11 APPEARANCE > FONT is one dropdown. It still reads and writes both keys:
;   FontFace 0 = Game font, 1 = Horizon family (Font=), 2 = Roboto, 3 = game semibold.
;   Font= Exo2 (default) | Saira | HorizonStellar | Titillium when FontFace=1.
; Old INIs/presets load to the same look: FontFace=0 stays Game, FontFace=1 + Font=Saira stays Saira,
; FontFace=2 stays Roboto, FontFace=3 stays semibold. Default look is Exo 2 (FontFace=1 Font=Exo2).
; Exo 2 / Roboto / extra families need Interface/fonts_horizon.swf + fontconfig; the game font is used if missing.
FontFace=1
; Horizon family when FontFace=1: Exo2 (default), Saira, Horizon Stellar, Titillium. SIL OFL.
; A family the packed FontLib cannot cover for the active language keeps this INI value and draws the first covering face (Saira, then Titillium Web). Resolved once after load / F11 Font or Language apply.
Font=Exo2
; Planet card time: 0 off, 1 LOCAL planet time (GAME hh:mm UT where there is no local day), 2 PC clock, 3 both
TimeDisplay=3
; Clock format for LOCAL, GAME, and PC: 0 12-hour (AM/PM), 1 24-hour
ClockFormat=0
; Temperature units on the planet card and scanner: 0 Celsius, 1 Fahrenheit
TempUnit=0
; Afflictions: 0 column of chips, 1 row, 2 icons only
AfflictionLayout=0
; Size of all Horizon text 0.8 - 1.3 (on top of HudScale)
TextScale=1.0
; Size of the container window (full item list): -1 = GLOBAL (HudScale), 0.60 - 1.60 = its own size (v0.34; set in F11 > CARDS)
ContainerScale=1.125
; Size of the hover cards (activate prompt, loose item / take card, compare, enemy tag): -1 = GLOBAL, 0.60 - 1.60
HoverScale=1
; Your vertical screen resolution (e.g. 1440) so crosshair cards snap to whole pixels; 0 = off
ScreenHeight=0
; Crosshair while aiming at something you can use: 0 vanilla ring, 1 Horizon dot, 2 Horizon cross, 3 none
CrosshairStyle=1
; Ring + leader line around the object you look at: 0 off, 1 container lists only, 2 vanilla
ObjectRing=0
; Object ring color: 0 vanilla (the game's own color, default), 1 the HUD accent, then the Accent Color swatches in that same order, Custom last. Applied when this changes or when the ring appears, not every frame
ObjectRingColor=0
; Object ring custom color, used only when ObjectRingColor is Custom. Same six-digit check as AccentHex, e.g. ObjectRingCustomColor=#FF8800. Leave empty for none (Custom then uses the built-in accent, not AccentHex). An empty value clears a color that was already saved. A bad value such as #GG0000 keeps the last good color. Applied when this changes or when the ring appears, not every frame
ObjectRingCustomColor=
; Card titles: 0 CAPS + letter-spaced, 1 Title Case with tight spacing
HeaderStyle=0
; Hard 1px text shadow (no blur). 0 = off (sharpest, default), 1 = on (helps over bright scenery)
TextShadow=0
[/code]

## Behavior that is not a new key

**Scanner names wrap.** POI marker names, fauna and flora world tags, full planet names, full Signals rows, and bioscan biome lines wrap at the same size. The extra height is measured on the pooled text field (`numLines` and `textHeight`) when that card's content changes. Extra lines grow the card down. Compact strips, resource chips, social rows, and hint labels stay one line. No scratch clip and no per-frame measure.

**Equipment "Weapon drawn only".** The existing rule (value 3) shows the card when a weapon reticle is up (rifle, pistol, shotgun, laser, cutter), even if the HUD crosshair is off. Unarmed and fists stay hidden. When the plugin has reported drawn or holstered, that report decides. Otherwise the last reticle type the crosshair event already delivered decides. There is no weapon poll and no new INI key.

## [Style] affliction color

Two new keys, after `AfflictionLayout`. No existing key was removed.

`AfflictionColorMode=0`. 0 is dynamic: green for a benefit whose effect icon ends in `_Positive` (Fed, Hydrated), red for an injury, amber for an environmental hazard below 66 percent soak or for being overweight. Fed and Hydrated are not base-game afflictions. The green benefit chips apply when a survival or needs mod adds those positive effects. Vanilla afflictions use red or amber. 1 is one color for every chip. 2 is vanilla red for every chip. The color is applied when the effect list or this setting changes.

`AfflictionColorHex=` is used only when the mode is 1. Empty uses the accent. A bad value such as `#GG0000` keeps the last good color.

## [Scanner] scanned flora and fauna

Four new keys. No existing key was removed.

`ScanShowInfo=1` shows temperament, the scanned lines (usually the resource names), the harvest name when the game sent one, and the plant rarity when the name plate is not the standard frame. Hidden until that target is scanned. `ScanInfoX=-1` and `ScanInfoY=-1` are the ARRANGE SCANNER position (`-1` is the default spot on the left stack). `ScanInfoScale=-1` follows the HUD scale. The card updates when the pick event is dirty, and it is skipped on the 6-frame poll.
