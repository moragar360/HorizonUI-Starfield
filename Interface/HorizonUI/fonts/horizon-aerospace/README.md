# Horizon Aerospace

```
Horizon Aerospace

Based on Nasal by Raymond Larabie of Typodermic Fonts.

The original Nasal typeface was released under CC0 1.0 Universal.

Modified by Moragar for the Horizon UI project, including expanded glyph coverage, baseline normalization, and interface compatibility improvements.

Horizon Aerospace is distributed under CC0 1.0 Universal.

This typeface is not affiliated with or endorsed by NASA or Typodermic Fonts.
```

Horizon Aerospace is Horizon UI's CC0 derivative of Nasal Regular 3.001. It is a separate file from the original. The original stays byte-for-byte in `../nasal/`.

| Item | Value |
|---|---|
| File | `HorizonAerospace.otf` (CFF outlines, 197 glyphs, 194 mapped characters) |
| Family / style | Horizon Aerospace / Regular. PostScript `HorizonAerospace-Regular`. Version 1.000 |
| Built from | `../nasal/Nasal.otf`, SHA-256 `3b587ef1e5626c1effbea1750326f50a0f10b13b5ce43bd907eabd9312b47a2e` |
| Build script | `tools/build_horizon_aerospace.py` (Python 3 + fontTools). `--check` rebuilds in memory and fails when this file is stale |
| Original designer | Raymond Larabie, published by Typodermic Fonts |
| Modifications | Moragar, for the Horizon UI project |
| License | CC0 1.0 Universal, https://creativecommons.org/publicdomain/zero/1.0/ |
| Shipped notice | `packaging/notices/CC0-HorizonAerospace.txt` (FOMOD: `00 Core` and `01 Horizon Font`) |

Horizon Aerospace is not covered by Horizon UI's GPL. See the "Third-party fonts" block in `EXCEPTIONS`.

## Reproducible build

```
python tools/build_horizon_aerospace.py          # writes HorizonAerospace.otf
python tools/build_horizon_aerospace.py --check  # fails if the committed file differs
```

The script checks the Nasal SHA-256, refuses to write into the Nasal folder, checks that Nasal.otf is unchanged after the build, pins `head.modified` to 2026-12-15 00:00 UTC (keeps Nasal's `head.created`), and does not let fontTools stamp the clock. Two runs give the same bytes.

## Every modification, and why

### 1. New glyphs (30), built only from Nasal's own outlines

Nasal draws its lowercase as caps, so each new lowercase letter uses Nasal's own lowercase base, which is the cap form. No CJK is drawn: Japanese and Simplified Chinese text stays on the game's CJK face.

| Char | Glyph | Built from | Why |
|---|---|---|---|
| Ć ć | Cacute cacute | C / c + the acute from Eacute / eacute, placed as Nasal places it on E | Polish |
| Ń ń Ś ś Ź ź | Nacute ... zacute | base + the acute from Oacute / oacute, placed as on O | Polish |
| Ż ż | Zdotaccent zdotaccent | Z / z + one dot of the dieresis from Odieresis / odieresis, centered at the dieresis height | Polish |
| Ą ą Ę ę | Aogonek ... eogonek | base + Nasal's cedilla (from Ccedilla), mirrored, hung under the right foot | Polish. Nasal has no ogonek |
| Ł ł | Lslash lslash | L / l + Nasal's hyphen, shortened to 300 units with its round caps kept, 75 percent height, rotated 25 degrees through the stem | Polish. Nasal has no stroke mark |
| ß | germandbls | two of Nasal's s, one advance apart (the all-caps SS form) | German |
| Œ œ | OE oe | O / o + E / e, the E overlapping the O by 150 units | French |
| « » | guillemotleft guillemotright | two of Nasal's own < or >, 230 units apart | French, Italian, Spanish |
| ‹ › | guilsinglleft guilsinglright | copies of < and > | Single guillemets, so a game string with them has a glyph |
| „ ‚ | quotedblbase quotesinglbase | Nasal's ” and ’ lowered to the comma line | German |
| · | periodcentered | Nasal's period raised to half cap height | Compass and HUD separator (every language) |
| … | ellipsis | three periods, 240 units apart | HUD truncation and strings |
| ° | degree | Nasal's ring accent, scaled 1.8x, top at cap height | Compass, temperature (every language) |
| × | multiply | Nasal's plus, rotated 45 degrees | HUD multiplier text |
| − | minus | copy of Nasal's hyphen | HUD minus sign |

Not added: ª º (not in any Horizon language file), arrows (Horizon draws arrows as vector art, not text), CJK.

### 2. Vertical metrics, to line up with Exo 2 without runtime code

Nasal's ascender is 736 against Exo 2's 999. In a shared text field Nasal's baseline sat about 0.263 em too high. Instead of a runtime nudge, the font carries Exo 2's vertical metrics. Cap height already matches (Nasal 695, Exo 2 SemiBold 690), so nothing is scaled.

| Field | Nasal 3.001 | Horizon Aerospace |
|---|---|---|
| hhea ascender / descender / line gap | 736 / -182 / 0 | 999 / -201 / 0 |
| OS/2 typo ascender / descender / line gap | 736 / -182 / 0 | 999 / -201 / 0 |
| OS/2 win ascent / descent | 736 / 185 | 1010 / 218 (covers the tallest accent and the cedilla) |
| OS/2 fsSelection USE_TYPO_METRICS | off | on (as in Exo 2) |
| OS/2 version | 3 | 4 (needed for USE_TYPO_METRICS) |
| Line height | 0.918 em | 1.200 em (same as Exo 2) |

Glyph outlines, advances, side bearings and the 206 kern pairs of the existing 167 glyphs are unchanged. Nasal's OS/2 sCapHeight (1210) and sxHeight (500) are left as Nasal ships them.

### 3. Names and metadata

The family is renamed so it cannot be mistaken for Nasal. Name IDs 10 and 13 carry the attribution text above word for word; name ID 14 is the CC0 URL. Vendor ID `TYPO` becomes `NONE`, so the file does not claim to be a Typodermic release. The CFF FontName, FullName and FamilyName match the name table. OS/2 code page and Unicode range bits now include Latin 2 and Latin Extended-A.

### 4. In Horizon UI

The F11 FONT row offers HORIZON AEROSPACE (token `Font=HorizonAerospace`, coverage bit 16) once `fonts_horizon.swf` contains it. There is one weight: `$Horizon_Font_Aerospace`, `_Regular` and `_Bold` all map to "Horizon Aerospace Regular", so headers are the same weight as body text and nothing is faked bold. Exo 2 stays the default.
