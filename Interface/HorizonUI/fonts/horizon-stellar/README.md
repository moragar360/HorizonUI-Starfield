# Horizon Stellar (SIL OFL 1.1 derivative)

Horizon Stellar is Horizon UI's Modified Version, under the SIL Open Font License 1.1, of the Orbitron variable font. Orbitron was originally designed by Matt McInerney (The League of Moveable Type); the variable version credits Eli Heuer as a contributor. The upstream copyright is:

> Copyright 2018 The Orbitron Project Authors (https://github.com/theleagueof/orbitron), with Reserved Font Name: "Orbitron".

Horizon Stellar is not endorsed by the original authors. It is not CC0, and it is not covered by Horizon UI's GPL. The complete OFL 1.1 ships in `packaging/notices/OFL-HorizonStellar.txt`.

| Item | Value |
|---|---|
| File | `HorizonStellar-Variable.ttf` (TrueType, variable `wght` 400-900, 292 glyphs, 230 mapped characters) |
| Built from | `../orbitron/Orbitron-Variable.ttf` (upstream 2.001, kept byte-for-byte), SHA-256 `f42db2dd16e642258e35782916eceb1dcdbea06fb958d77ad71dc5963587e8fd` |
| Build script | `tools/build_horizon_stellar.py` (Python 3 + fontTools). `--check` fails when this file is stale |
| Embedded | `fonts_horizon.swf` ids 10, 11, 12 = static instances at wght 400, 600, 700 ("Horizon Stellar Regular / SemiBold / Bold"), made by `tools/instantiate_ofl_fonts.py` at pack time |
| License | SIL Open Font License 1.1 |

## Reserved Font Name

Orbitron declares the Reserved Font Name "Orbitron". No font-name record of the derivative uses it: name IDs 1-6, 16, 17, 25 and the fvar / STAT instance names (256-268, for example `HorizonStellar-Bold`) all say Horizon Stellar. The build fails if any name record other than the copyright line (ID 0) contains "Orbitron". ID 0 keeps the upstream copyright line word for word, as the OFL requires, followed by the Horizon modification line.

The INI value `Font=Orbitron` is an old setting token. Horizon reads it and treats it as `HorizonStellar`. It is never a font name: it is not in the font file, the SWF face names, the fontconfig maps, or the F11 list (which shows HORIZON STELLAR). So it is not a Reserved Font Name use.

## Reproducible build

```
python tools/build_horizon_stellar.py          # writes HorizonStellar-Variable.ttf
python tools/build_horizon_stellar.py --check  # fails if the committed file differs
```

The script checks the Orbitron SHA-256 and axis, refuses to write into the orbitron folder, checks that the source is unchanged after the build, pins `head.modified` to 2026-12-15 00:00 UTC (keeps the upstream `head.created`), and does not stamp the clock.

## Every modification, and why

1. **23 new glyphs**, so every non-CJK character in Horizon's 10 languages has a native glyph, including Polish (Horizon Stellar used to be hidden for Polish), and so the Horizon Stellar punctuation swap is no longer needed.

| Char | Glyph | Built from | Variable handling |
|---|---|---|---|
| Ć ć Ń ń Ś ś Ź ź | Cacute ... zacute | composite: base + Orbitron's `acutecomb`, centered on the base (caps raised 140 units, as Orbitron's own Eacute / Scaron); C and c use Orbitron's Eacute shift for open-right letters | components follow their own gvar; offsets measured in both masters |
| Ż ż | Zdotaccent zdotaccent | composite: base + Orbitron's `uni0307` dot | same |
| Ą ą Ę ę | Aogonek ... eogonek | composite: base + Orbitron's own `ogonek` bar, right edges flush | same |
| Ł ł | Lslash lslash | composite: base + Orbitron's hyphen, 55 percent length, rotated 30 degrees through the stem at 45 percent cap height | component transform; the bar thickens with the weight like the hyphen |
| „ ‚ | quotedblbase quotesinglbase | composite: Orbitron's ” and ’ lowered to the comma line | offset per master |
| · | periodcentered | composite: Orbitron's period raised to the bullet's center line | offset per master |
| « » ‹ › | guillemotleft ... guilsinglright | simple glyphs: chevrons at 65 percent of Orbitron's < > size, using the flat apex and square arm cuts measured from Orbitron's own < > in each master, at 80 percent of that stroke (a full stroke fills the small chevrons in from SemiBold up) | compatible outlines in both masters, gvar deltas per point |

Not added: ª º (not in any Horizon language file), arrows (drawn as vector art), CJK. Orbitron already has ° × … − ß Œ œ.

2. **gvar and HVAR.** Every new glyph has gvar data for the single upstream region (wght peak 1.0); HVAR is rebuilt from gvar. The axis (400-900, default 400), avar map, and the named instances are unchanged.

3. **Names.** Family renamed to Horizon Stellar in every name record (see Reserved Font Name), version 1.000, vendor `NONE`, Latin 2 code page bit set, and the upstream DSIG removed (the signature cannot cover a modified file).

4. **Unchanged:** every existing glyph outline and advance at wght 400, 600, 700 and 900 (checked by `tests/font_stellar_test.js`), the GPOS kerning, GSUB, vertical metrics (hhea and typo 1011 / -243, win 1011 / 243) and cap height (720). No metric correction was needed in the build; questions about metrics are listed in the review notes, not applied.

## Pack

`tools/instantiate_ofl_fonts.py` instances this file (not the upstream Orbitron file) at 400 / 600 / 700, and `tools/build_fonts_horizon.ps1` replaces SWF ids 10-12 with those instances. `tools/rename_horizon_stellar.js` stays: it still renames an older base SWF whose ids 10-12 were named Orbitron and fixes the DefineFontName copyright lines. With the new instances it finds nothing to rename, so it is a no-op for names.
