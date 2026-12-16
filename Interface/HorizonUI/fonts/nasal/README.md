# Nasal (original, unmodified)

This folder holds the official Nasal release exactly as Typodermic Fonts distributes it. Horizon UI never edits these files. The derivative that Horizon ships is **Horizon Aerospace**, in `../horizon-aerospace/`.

| Item | Value |
|---|---|
| Font | Nasal |
| Style | Regular |
| Version | 3.001 (name ID 5 `Version 3.001`, unique ID `3.001;TYPO;Nasal-Regular`) |
| PostScript name | `Nasal-Regular` |
| Designer | Raymond Larabie (name IDs 8 and 9) |
| Publisher | Typodermic Fonts (vendor ID `TYPO`, name ID 12 `https://typodermicfonts.com`) |
| License | CC0 1.0 Universal, https://creativecommons.org/publicdomain/zero/1.0/ (name IDs 0, 10 and 14) |
| Source | https://typodermicfonts.com/assets/downloads/cc0-fonts/nasal.zip, linked from https://typodermicfonts.com/public-domain/#nasal |
| Zip SHA-256 | `2305c00786a0aafdcde3bb34751ab5d26e050806dea2fae33736272d2379d9fe` (76,254 bytes) |

## Files

| File | SHA-256 | Notes |
|---|---|---|
| `Nasal.otf` | `3b587ef1e5626c1effbea1750326f50a0f10b13b5ce43bd907eabd9312b47a2e` | 33,824 bytes. Read-only input of `tools/build_horizon_aerospace.py`, which checks this hash and refuses to write into this folder. |
| `read-this.html` | `4e7b5a58c9b26ac66c79b7ea50cd3b73e654c8a46332c67cb12ca71217c8bac3` | Typodermic's public-domain guide from the same zip. Kept in source. It is not copied into the FOMOD. |

Name ID 10 of the font says the font "has been released under a 'no rights reserved' Creative Commons Zero license" and that "Raymond Larabie has waived all copyright and related or neighboring rights to this font. This work is published from Japan."

## Modifications

None. Both files are the official bytes. `tests/font_aerospace_test.js` checks both hashes.

This font is Nasal. It is not Nasalization. No file from any NASA-style font replacer is used anywhere in Horizon UI.
