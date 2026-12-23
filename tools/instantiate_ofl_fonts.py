# Purpose: pin static Regular/SemiBold/Bold instances from the OFL variable
# TTFs so JPEXS can embed them as DefineFont3. Includes Exo 2 so pack builds
# can ffdec-replace FontLib ids 1-3 (the original FontLib is Latin-1), and
# Horizon Stellar for ids 10-12. Also writes a TrueType (quadratic) copy of
# the CC0 Horizon Aerospace OTF for id 16, since the FFDec import path is
# TrueType. Only that copy's outline format changes; names, advances, and
# vertical metrics stay as built.
# Inputs: Exo2-Variable, Saira-Variable, HorizonStellar-Variable (the OFL
# derivative of Orbitron), Titillium Web statics, HorizonAerospace.otf.
# Outputs: thirteen static TTFs. Does not embed CJK. Does not write a FOMOD.
# Author: Moragar. Last modified: 2026-12-15.
from __future__ import print_function
import os
import sys

from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

WEIGHTS = (
    (400, "Regular"),
    (600, "SemiBold"),
    (700, "Bold"),
)


def set_names(tt, family, subfamily, full, ps):
    name = tt["name"]
    for platform, enc, lang in ((3, 1, 0x409), (1, 0, 0)):
        name.setName(family, 1, platform, enc, lang)
        name.setName(subfamily, 2, platform, enc, lang)
        name.setName(full, 4, platform, enc, lang)
        name.setName(ps, 6, platform, enc, lang)
        name.setName(family, 16, platform, enc, lang)
        name.setName(subfamily, 17, platform, enc, lang)


def instance_one(src, family, out_dir):
    axes = {}
    probe = TTFont(src)
    if "fvar" in probe:
        for ax in probe["fvar"].axes:
            tag = ax.axisTag
            if tag == "wght":
                continue
            axes[tag] = ax.defaultValue
    probe.close()
    for wght, sub in WEIGHTS:
        loc = dict(axes)
        loc["wght"] = wght
        print("instance", family, sub, loc)
        tt = instantiateVariableFont(TTFont(src), loc, inplace=False)
        full = family + " " + sub
        ps = family.replace(" ", "") + "-" + sub
        set_names(tt, family, sub, full, ps)
        if "STAT" in tt:
            del tt["STAT"]
        dest = os.path.join(out_dir, ("%s-%s.ttf" % (family.replace(" ", ""), sub)))
        tt.save(dest)
        print("wrote", dest, os.path.getsize(dest))


def copy_named(src, family, sub, out_dir):
    tt = TTFont(src)
    full = family + " " + sub
    ps = family.replace(" ", "") + "-" + sub
    set_names(tt, family, sub, full, ps)
    dest = os.path.join(out_dir, ("%s-%s.ttf" % (family.replace(" ", ""), sub)))
    tt.save(dest)
    print("wrote", dest, os.path.getsize(dest))


def otf_to_ttf(src, dest):
    # Cubic CFF to quadratic glyf, same glyph order, cmap, hmtx, and names.
    from fontTools.pens.cu2quPen import Cu2QuPen
    from fontTools.pens.ttGlyphPen import TTGlyphPen
    from fontTools.ttLib import newTable

    tt = TTFont(src)
    if "CFF " not in tt:
        raise SystemExit("expected a CFF OTF: " + src)
    order = tt.getGlyphOrder()
    gs = tt.getGlyphSet()
    glyf = newTable("glyf")
    glyf.glyphOrder = order
    glyf.glyphs = {}
    for gname in order:
        pen = TTGlyphPen(gs)
        gs[gname].draw(Cu2QuPen(pen, 1.0, reverse_direction=True))
        glyf.glyphs[gname] = pen.glyph()
    tt["glyf"] = glyf
    loca = newTable("loca")
    tt["loca"] = loca
    del tt["CFF "]
    if "VORG" in tt:
        del tt["VORG"]
    maxp = tt["maxp"]
    maxp.tableVersion = 0x00010000
    for attr in ("maxZones", "maxTwilightPoints", "maxStorage", "maxFunctionDefs",
                 "maxInstructionDefs", "maxStackElements", "maxSizeOfInstructions",
                 "maxComponentElements"):
        setattr(maxp, attr, 0)
    maxp.maxZones = 1
    maxp.maxComponentDepth = 0
    tt["head"].glyphDataFormat = 0
    tt["post"].formatType = 2.0
    tt["post"].extraNames = []
    tt["post"].mapping = {}
    tt["post"].glyphOrder = order
    tt.sfntVersion = "\x00\x01\x00\x00"
    tt.recalcTimestamp = False
    tt.save(dest)
    back = TTFont(dest)
    if back.getBestCmap() != TTFont(src).getBestCmap():
        raise SystemExit("cmap changed in the TrueType copy")
    for gname in order:
        if back["hmtx"][gname][0] != TTFont(src)["hmtx"][gname][0]:
            raise SystemExit("advance changed in the TrueType copy: " + gname)
    print("wrote", dest, os.path.getsize(dest))


def main():
    if len(sys.argv) != 2:
        print("usage: instantiate_ofl_fonts.py <out_dir>")
        return 2
    out_dir = sys.argv[1]
    os.makedirs(out_dir, exist_ok=True)
    here = os.path.dirname(os.path.abspath(__file__))
    repo = os.path.join(here, "..", "Interface", "HorizonUI", "fonts")
    instance_one(os.path.join(repo, "exo2", "Exo2-Variable.ttf"), "Exo 2", out_dir)
    instance_one(os.path.join(repo, "saira", "Saira-Variable.ttf"), "Saira", out_dir)
    # ids 10-12 come from the Horizon Stellar derivative, never from the
    # upstream Orbitron file (Reserved Font Name; and the derivative has the
    # Polish letters, guillemets, low quotes, and middle dot).
    instance_one(os.path.join(repo, "horizon-stellar", "HorizonStellar-Variable.ttf"), "Horizon Stellar", out_dir)
    copy_named(os.path.join(repo, "titilliumweb", "TitilliumWeb-Regular.ttf"), "Titillium Web", "Regular", out_dir)
    copy_named(os.path.join(repo, "titilliumweb", "TitilliumWeb-SemiBold.ttf"), "Titillium Web", "SemiBold", out_dir)
    copy_named(os.path.join(repo, "titilliumweb", "TitilliumWeb-Bold.ttf"), "Titillium Web", "Bold", out_dir)
    otf_to_ttf(os.path.join(repo, "horizon-aerospace", "HorizonAerospace.otf"),
               os.path.join(out_dir, "HorizonAerospace-Regular.ttf"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
