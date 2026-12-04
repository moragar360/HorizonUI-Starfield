# Horizon Survival Framework mockups

These are display mockups only. Horizon Survival Framework (HSF) shows survival needs from a mod that is already running. It does not apply hunger, thirst, rest, or any other need, and it does not change the game. Cards use the same panel, radius, gold accent, and Exo 2 type as the vitals, character, and target cards. The settings tab uses the Settings 2.0 shell (cyan accent, sidebar, live preview, keyboard and controller footer). The needs card is 440 wide, against the 330 vitals card, so longer German and French labels still clear the value. The same gap is left on settings rows. The ten Horizon languages are English, German, French, Italian, Spanish (Spain), Spanish (Latin America), Polish, Brazilian Portuguese, Japanese, and Simplified Chinese. Japanese and Simplified Chinese keep the game font.

Regenerate with `python3 mockups/hsf_1203/generate_hsf_mockups.py`. Exo 2 is the variable font in `fonts/`, under the SIL Open Font License (`fonts/OFL.txt`). The script downloads it from Google Fonts if that file is missing.

## needs_card_peak_performance.png

Peak Performance 2.5, normal, warning, and critical, at 2× the 1440p card. Hunger, thirst, and sleep run 0 to 256. The bar fills as the need gets worse, with ticks at 64, 128, and 192. Green is under 128, amber is 128 to 191, and red is 192 and above. Intoxication runs 0 to 16 with ticks at 4, 8, and 12. Sleep on the normal card stays on Waiting for first rest, because the mod reads 0 until the first rest and that 0 must not look like an empty or critical bar. Cleanliness has no published 0–256 range in the research notes, so it is a stage word: Clean, Dusty, or Filthy.

## needs_card_oishii.png

oishii 5, the same three states, at 2×. Hunger, thirst, and rest run 0 to 100 and the bar is how much is left. Warning and critical are floors: hunger 70 and 30, thirst 75 and 45, rest 45 and 25. Anything at 15 or under is marked Deadly. Caffeine is only an indicator, Off or Active, not a fourth meter.

## needs_style_list.png

The optional List style, for Peak Performance and oishii, each in normal, warning, and critical, at 2×. This is a card: an icon, a short label, and a value or state, with no bars and no rings. The value uses green, amber, or red. Sleep on the normal Peak card stays on Waiting for first rest. oishii still marks Deadly at 15 and under, and caffeine stays an Off or Active pill. The row is wide enough that a long German or French label and a long value can sit on the same line with a gap between them.

## needs_style_rings.png

Icons only and Icons + text, for Peak Performance and oishii, each in normal, warning, and critical, at 2×. Both styles use the same circular icons. The ring around the icon is the meter. It fills clockwise from the top in green, amber, or red, and the empty part of the ring stays dim. Peak Performance hunger, thirst, and sleep fill by 256. Intoxication fills by 16. oishii fills by 100, and that ring is how much is left. Sleep waiting for the first rest is a dashed ring, not an empty need. Deadly (15 and under) keeps the red ring and adds a red pip; Icons + text also prints Deadly under the number. Caffeine is a full amber ring when active and an empty ring when off. Cleanliness is a full ring in the stage color, because it has no 0–256 range. Icons + text puts a short label and the value under each ring, with room for a longer German or French label.

## needs_card_vanilla.png

Starfield with no survival mod. There is no hunger, thirst, or sleep meter. The card lists active food and drink buffs with the time remaining, then injuries and infections. Two empty behaviors are shown as alternatives, not as two cards on screen at once: a one-line collapsed card, or nothing drawn at all.

## needs_compact_icons.png

The compact bar with a need icon at the start of each segment, for Peak Performance and oishii, in normal, warning, and critical. Each block is shown at HUD size and again at 2×. A is the icon alone, which replaces the letter and does not depend on language. B is the same icon plus the English initial. The glyphs are the fork, drop, moon, flask, sparkle, and cup used on the rings, drawn heavy enough to stay readable at HUD size. Sleep waiting for the first rest keeps a muted icon and an empty bar. Caffeine is a full bar when active and an empty bar when off.

## needs_compact_variants.png

The five display styles side by side, labeled Full card, List, Icons + text, Icons only, and Compact bar. All five use the same Peak Performance reading so only the style changes. Full card is the default. List is the card with no bars. Icons only and Icons + text share the ring icons. Compact bar is variant A: the need icon leads each segment, with no letter. Sleep on that reading is still waiting for the first rest, so its ring is dashed and its compact bar stays empty.

## in_context_1440.png

The full 2560×1440 HUD. Health and oxygen stay at the lower left. The needs card sits to their right, bottom-aligned with oxygen, which is the default placement. The sample is a mixed Peak Performance reading: hunger in the warning band, thirst still fine, sleep waiting for the first rest.

## settings_hsf_tab.png

The F11 Settings 2.0 tab, with a survival mod detected. Show survival needs defaults to off. Provider is Auto, Peak Performance, oishii, or Vanilla only, and Detected is a read-only line (here, Peak Performance). Each need has its own switch. Display style is open on Full card, and the list is Full card, List, Icons + text, Icons only, and Compact bar. The menu is wide enough for the longer German and French names. The card can limit itself to warning or critical, and the critical edge can flash. Placement and scale sit with the other card layout controls. Opacity runs from clear to solid in steps of 10%, and each block on the track is visibly more solid than the one before it. Color thresholds use the Horizon green, amber, and red. Reset puts the layout back, or clears every survival setting without touching other tabs.

## settings_hsf_not_detected.png

The same tab when no survival mod is found, in the same shape as the scanner module-not-installed page. Hunger, thirst, rest, intoxication, cleanliness, caffeine, the warning-only switch, and the warning flash are unavailable. Food and drink buffs and afflictions can still show, and placement, scale, and opacity still apply to that card.

## Performance

HSF reads values on the existing frame hook with a 1-second gate, updates the HUD only on change, adds no new polling, and does no UI-thread I/O. The gate skips work on the frames in between. A draw happens only when a shown value, a buff, or an affliction actually changes. Opening this settings tab builds its rows then, the same way the other F11 pages do, and does not tick with the HUD.
