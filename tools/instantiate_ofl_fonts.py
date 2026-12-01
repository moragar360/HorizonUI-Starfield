# Purpose: pin static Regular/SemiBold/Bold instances from the OFL variable
# TTFs so JPEXS can embed them as DefineFont3. Includes Exo 2 so pack builds
# can ffdec-replace FontLib ids 1-3 (the original FontLib is Latin-1).
# Inputs: Exo2-Variable, Saira-Variable, Orbitron-Variable, Titillium Web
# statics. Outputs: twelve static TTFs. Does not embed CJK. Does not write a
# FOMOD. Author: Moragar. Last modified: 2026-11-28.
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
    instance_one(os.path.join(repo, "orbitron", "Orbitron-Variable.ttf"), "Orbitron", out_dir)
    copy_named(os.path.join(repo, "titilliumweb", "TitilliumWeb-Regular.ttf"), "Titillium Web", "Regular", out_dir)
    copy_named(os.path.join(repo, "titilliumweb", "TitilliumWeb-SemiBold.ttf"), "Titillium Web", "SemiBold", out_dir)
    copy_named(os.path.join(repo, "titilliumweb", "TitilliumWeb-Bold.ttf"), "Titillium Web", "Bold", out_dir)
    return 0


if __name__ == "__main__":
    sys.exit(main())
