# Purpose: subset the static Exo 2 faces the pack just instantiated so
# FontLib ids 1-3 carry Latin-1, Latin Extended-A, general punctuation, and
# every non-CJK glyph used by the six Latin localization JSON files.
# Inputs: a directory of Exo2-Regular/SemiBold/Bold.ttf from
# instantiate_ofl_fonts.py, plus the Localization JSON files.
# Outputs: those three TTFs replaced in place, smaller than the full instance.
# Does not embed CJK. Does not write a SWF or a FOMOD.
# Author: Moragar. Last modified: 2026-11-28.
from __future__ import print_function
import json
import os
import sys

from fontTools.ttLib import TTFont
from fontTools.subset import Options, Subsetter

WEIGHTS = ("Regular", "SemiBold", "Bold")
LATIN_JSON = ("en", "de", "fr", "es", "es-mx", "pl")
# German low-9 quote, English quotes, dashes, ellipsis, bullets, middot,
# euro, trademark, minus. The blocks below already include most of these.
MUST = (
    0x00B7, 0x2013, 0x2014, 0x201C, 0x201D, 0x201E,
    0x2022, 0x2026, 0x20AC, 0x2122, 0x2212,
)
# Polish letters. The Latin Extended-A block includes them; listed so a
# failed cmap is obvious in the log.
POLISH = (
    0x0104, 0x0105, 0x0106, 0x0107, 0x0118, 0x0119,
    0x0141, 0x0142, 0x0143, 0x0144, 0x015A, 0x015B,
    0x0179, 0x017A, 0x017B, 0x017C,
)


def is_cjk(cp):
    return (0x2E80 <= cp <= 0x9FFF) or (0xAC00 <= cp <= 0xD7AF) or (0xF900 <= cp <= 0xFAFF) or (0xFF00 <= cp <= 0xFFEF) or (0x20000 <= cp <= 0x2FA1F)


def walk_strings(obj, out):
    if isinstance(obj, dict):
        for k, v in obj.items():
            if k in ("_meta", "_comment"):
                continue
            walk_strings(v, out)
    elif isinstance(obj, list):
        for v in obj:
            walk_strings(v, out)
    elif isinstance(obj, str):
        out.append(obj)


def json_cps(repo):
    loc = os.path.join(repo, "Data", "SFSE", "Plugins", "HorizonUI", "Localization")
    cps = set()
    for code in LATIN_JSON:
        with open(os.path.join(loc, code + ".json"), "r", encoding="utf-8") as f:
            strings = []
            walk_strings(json.load(f), strings)
        for s in strings:
            for ch in s:
                cp = ord(ch)
                if cp > 0x20 and not is_cjk(cp):
                    cps.add(cp)
    return cps


def cmap_of(tt):
    found = set()
    for table in tt["cmap"].tables:
        if table.isUnicode():
            found.update(table.cmap.keys())
    return found


def keep_set(repo, source_cmap):
    keep = set()
    for cp in range(0x0020, 0x007F):
        keep.add(cp)
    for cp in range(0x00A0, 0x0100):
        keep.add(cp)
    for cp in range(0x0100, 0x0180):
        keep.add(cp)
    for cp in range(0x2000, 0x2070):
        keep.add(cp)
    for cp in MUST:
        keep.add(cp)
    for cp in json_cps(repo):
        keep.add(cp)
    # Drop codepoints this face cannot draw. Coverage then hides Exo 2
    # for a language that still needs one of them.
    return set(cp for cp in keep if cp in source_cmap)


def set_names(tt, sub):
    family = "Exo 2"
    full = family + " " + sub
    ps = "Exo2-" + sub
    name = tt["name"]
    for platform, enc, lang in ((3, 1, 0x409), (1, 0, 0)):
        name.setName(family, 1, platform, enc, lang)
        name.setName(sub, 2, platform, enc, lang)
        name.setName(full, 4, platform, enc, lang)
        name.setName(ps, 6, platform, enc, lang)
        name.setName(family, 16, platform, enc, lang)
        name.setName(sub, 17, platform, enc, lang)


def main():
    if len(sys.argv) != 2:
        print("usage: subset_exo2.py <ttf_dir>")
        return 2
    ttf_dir = sys.argv[1]
    here = os.path.dirname(os.path.abspath(__file__))
    repo = os.path.normpath(os.path.join(here, ".."))
    regular = os.path.join(ttf_dir, "Exo2-Regular.ttf")
    if not os.path.isfile(regular):
        print("missing " + regular + " (run instantiate_ofl_fonts.py first)")
        return 1
    source = TTFont(regular)
    source_cmap = cmap_of(source)
    source.close()
    needed = json_cps(repo)
    missing = sorted(cp for cp in needed if cp not in source_cmap)
    if missing:
        shown = " ".join("U+%04X" % cp for cp in missing[:24])
        print("Exo 2 source TTF is missing %d JSON glyphs: %s" % (len(missing), shown))
        return 1
    for cp in list(MUST) + list(POLISH):
        if cp not in source_cmap:
            print("Exo 2 source TTF is missing required U+%04X" % cp)
            return 1
    keep = keep_set(repo, source_cmap)
    print("subset keep %d codepoints (source cmap %d)" % (len(keep), len(source_cmap)))
    for sub in WEIGHTS:
        path = os.path.join(ttf_dir, "Exo2-" + sub + ".ttf")
        before = os.path.getsize(path)
        tt = TTFont(path)
        opt = Options()
        opt.layout_features = ["kern"]
        opt.name_IDs = ["*"]
        opt.notdef_outline = True
        opt.recommended_glyphs = True
        opt.hinting = True
        opt.desubroutinize = False
        subsetter = Subsetter(options=opt)
        subsetter.populate(unicodes=keep)
        subsetter.subset(tt)
        set_names(tt, sub)
        tt.save(path)
        tt.close()
        after_tt = TTFont(path)
        got = cmap_of(after_tt)
        after_tt.close()
        after = os.path.getsize(path)
        lack = [cp for cp in list(MUST) + list(POLISH) if cp not in got]
        if lack:
            print("subset dropped required glyphs from " + sub)
            return 1
        print("Exo2-%s.ttf %d -> %d bytes, cmap %d" % (sub, before, after, len(got)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
