# CURSOR REVIEW 478b483

Independent re-check of `478b483ea9d64ecf8794a40ecad0b9a3215d858a` on `cursor/l10n-plan-cf98`. Its parent is `c86b5ad`. `d9deb8c` is the parent of that commit. This review is the exclusion commit, read against the tree on top of `d9deb8c`. The commit author is Moragar. This reviewer did not write the code. The coder's branch was not changed. Nothing was packed or built.

## Verdict

**PASS**

Must-fix: none.

The earlier warning is resolved. Compass strip letters are no longer written by text opacity, at any percent.

## Compass letters

`HZ_CARD` is `N`, `NE`, `E`, `SE`, `S`, `SW`, `W`, `NW`. `hzBuildCmp19` builds those eight fields with `hzT(..., true)`. That sets `cmpL` on the registry object and on no other `hzT` call. `hzApplyTextAlpha` reads the percent once, then `continue`s when `o.cmpL` is set. `hzApplyFmt19` writes `hzTextA()` only when `o.cmpL` is not set. `hzCmpTick19` is byte-identical to the copy from before `d9deb8c` (`bd47cd0`, 2279 characters). It still sets each letter with `Math.pow(Math.max(0, 1 - Math.abs(lx - cx) / (cx - 16)), 0.6)`. It does not read `hzTextA`. There is no second letter-alpha function.

The degree readouts are separate fields. `hzCmpHead19` and `hzCmpHeadIn` are `hzT` calls without the flag, so a format and the opacity walk still set their alpha. The tick only replaces their text.

At any percent the eight letters match the pre-opacity fade. A text-size, shadow, card-color, or opacity change no longer flattens them, because those paths no longer write their alpha. The production tick and walk were run at 20 percent: the eight letters kept the old fade, and an ordinary field became 0.2.

## Scanner cache and the Style block

`hzsTextA` starts at 1. `hzsParse` clamps `TextOpacity` once, after the style object is stored, and `hzsT` multiplies that number. `hzsTick` does not read it. The same three lines are in both Monocle copies. A missing or non-numeric percent still caches 1.

`docs/nexus/INI_REFERENCE_0.44.0.bbcode` puts the same comment and `TextOpacity=100` in the `[Style]` block, between `TextScale=1.0` and `ContainerScale`.

The message log still multiplies 0.45 and 1. It reads the percent once per paint. F11 and Arrange text are still outside the walk. Role muting is still a color mix. The card fill is unchanged.

Added lines have no machine path, no username, no `.pdb`, and no `/tmp`.

## 13. Performance against 0.43.4

The plan paragraph was not extended. The code adds no poll, no per-frame work, no UI-thread file read, and no clip.

The walk runs only when the stored percent changes, and the letter skip is a flag check. It does not allocate. The compass tick is the same function as before text opacity, and it still runs only when the heading moves. The scanner clamp moved from every `hzsT` call to the existing ini parse. The message-log percent is one read per paint, not one read per row. The diff adds no `ENTER_FRAME`, no `setInterval`, and no `new TextField`.

## Suites

101 top-level JavaScript files and 11 C++ files, all exit 0. `text_opacity_test.js` now runs the production tick and the walk together. No C++ file changed.
