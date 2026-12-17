# Purpose: fontTools checks for the two derivative fonts, called by
# tests/font_aerospace_test.js and tests/font_stellar_test.js.
# Prints one JSON object. Reads only the repo font files; writes nothing.
# Usage: font_derivative_check.py aerospace|stellar <repo root>
# Author: Moragar. Last modified: 2026-12-15.
import json
import os
import sys

from fontTools.ttLib import TTFont
from fontTools.pens.recordingPen import DecomposingRecordingPen


def rec(gs, name):
    pen = DecomposingRecordingPen(gs)
    gs[name].draw(pen)
    return pen.value


def aerospace(root):
    fonts = os.path.join(root, "Interface", "HorizonUI", "fonts")
    src = TTFont(os.path.join(fonts, "nasal", "Nasal.otf"))
    out = TTFont(os.path.join(fonts, "horizon-aerospace", "HorizonAerospace.otf"))
    s_cmap, o_cmap = src.getBestCmap(), out.getBestCmap()
    s_gs, o_gs = src.getGlyphSet(), out.getGlyphSet()
    changed_adv, changed_outline, lost = [], [], []
    for cp, g in s_cmap.items():
        if cp not in o_cmap:
            lost.append(cp)
            continue
        og = o_cmap[cp]
        if src["hmtx"][g][0] != out["hmtx"][og][0]:
            changed_adv.append(g)
        if rec(s_gs, g) != rec(o_gs, og):
            changed_outline.append(g)
    new = sorted(set(o_cmap) - set(s_cmap))
    empty = [cp for cp in new if not rec(o_gs, o_cmap[cp])]
    os2 = out["OS/2"]
    return {
        "glyphs": len(out.getGlyphOrder()),
        "cmap": len(o_cmap),
        "new": new,
        "empty_new": empty,
        "lost": lost,
        "changed_adv": changed_adv,
        "changed_outline": changed_outline,
        "upm": out["head"].unitsPerEm,
        "created_same": out["head"].created == src["head"].created,
        "modified": out["head"].modified,
        "is_cff": "CFF " in out,
        "cff_name": out["CFF "].cff.fontNames[0],
        "use_typo": bool(os2.fsSelection & (1 << 7)),
        "bold_bits": bool(os2.fsSelection & (1 << 5)) or bool(out["head"].macStyle & 1),
        "weight": os2.usWeightClass,
    }


def stellar(root):
    from fontTools.varLib.instancer import instantiateVariableFont
    fonts = os.path.join(root, "Interface", "HorizonUI", "fonts")
    src_path = os.path.join(fonts, "orbitron", "Orbitron-Variable.ttf")
    out_path = os.path.join(fonts, "horizon-stellar", "HorizonStellar-Variable.ttf")
    out = TTFont(out_path)
    fvar = out["fvar"]
    axes = [(a.axisTag, a.minValue, a.defaultValue, a.maxValue) for a in fvar.axes]
    names = out["name"]
    inst = [names.getDebugName(i.subfamilyNameID) for i in fvar.instances]
    res = {"axes": axes, "instances": inst, "has_gvar": "gvar" in out, "has_hvar": "HVAR" in out,
           "glyphs": len(out.getGlyphOrder()), "weights": {}}
    want = [0x0104, 0x0105, 0x0106, 0x0107, 0x0118, 0x0119, 0x0141, 0x0142, 0x0143, 0x0144,
            0x015A, 0x015B, 0x0179, 0x017A, 0x017B, 0x017C, 0x00AB, 0x00BB, 0x2039, 0x203A,
            0x201A, 0x201E, 0x00B7]
    for w in (400, 600, 700, 900):
        a = instantiateVariableFont(TTFont(src_path), {"wght": w}, inplace=False)
        b = instantiateVariableFont(TTFont(out_path), {"wght": w}, inplace=False)
        ag, bg = a.getGlyphSet(), b.getGlyphSet()
        changed_outline = [g for g in a.getGlyphOrder() if rec(ag, g) != rec(bg, g)]
        changed_adv = [g for g in a.getGlyphOrder() if a["hmtx"][g][0] != b["hmtx"][g][0]]
        cmap = b.getBestCmap()
        missing = [cp for cp in want if cp not in cmap]
        empty = [cp for cp in want if cp in cmap and not rec(bg, cmap[cp])]
        # A new glyph must change with the weight, the way its base does.
        same_as_regular = []
        res["weights"][str(w)] = {"changed_outline": changed_outline, "changed_adv": changed_adv,
                                  "missing": missing, "empty": empty,
                                  "hhea": [b["hhea"].ascent, b["hhea"].descent],
                                  "_rec": {str(cp): repr(rec(bg, cmap[cp])) for cp in want if cp in cmap}}
    reg = res["weights"]["400"]["_rec"]
    bold = res["weights"]["700"]["_rec"]
    res["same_400_700"] = [cp for cp in reg if reg[cp] == bold.get(cp)]
    for w in res["weights"].values():
        del w["_rec"]
    return res


if __name__ == "__main__":
    kind, root = sys.argv[1], sys.argv[2]
    print(json.dumps(aerospace(root) if kind == "aerospace" else stellar(root)))
