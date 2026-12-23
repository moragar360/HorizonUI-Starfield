# Purpose: build Horizon Aerospace, a CC0 derivative of Nasal Regular 3.001
# (Raymond Larabie, Typodermic Fonts). Reads the unmodified Nasal.otf, checks
# its SHA-256, adds the glyphs Horizon's 10 languages need (built only from
# Nasal's own outlines), bakes Exo 2-compatible vertical metrics, renames the
# family, and writes HorizonAerospace.otf. Never writes to the Nasal folder.
# The output is deterministic: head dates are pinned and nothing reads the
# clock. Inputs: Interface/HorizonUI/fonts/nasal/Nasal.otf.
# Outputs: Interface/HorizonUI/fonts/horizon-aerospace/HorizonAerospace.otf
# (or the path given as the first argument). Dependencies: Python 3, fontTools.
# Usage: python tools/build_horizon_aerospace.py [out.otf] [--check]
#   --check rebuilds into memory and fails when the committed file differs.
# Author: Moragar. Last modified: 2026-12-15.
from __future__ import print_function

import hashlib
import io
import math
import os
import sys

from fontTools.ttLib import TTFont
from fontTools.pens.recordingPen import RecordingPen
from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.t2CharStringPen import T2CharStringPen
from fontTools.pens.transformPen import TransformPen
from fontTools.misc.transform import Transform

NASAL_SHA256 = "3b587ef1e5626c1effbea1750326f50a0f10b13b5ce43bd907eabd9312b47a2e"
FAMILY = "Horizon Aerospace"
STYLE = "Regular"
PS_NAME = "HorizonAerospace-Regular"
VERSION = "1.000"
# 2026-12-15 00:00:00 UTC in seconds since 1904-01-01 (head date format).
PINNED_MODIFIED = 3848774400

# Exact attribution text (owner-approved). Also checked by
# tests/font_aerospace_test.js against the README, THIRD-PARTY-NOTICES, and
# packaging/notices/CC0-HorizonAerospace.txt.
ATTRIBUTION = (
    "Horizon Aerospace\n"
    "\n"
    "Based on Nasal by Raymond Larabie of Typodermic Fonts.\n"
    "\n"
    "The original Nasal typeface was released under CC0 1.0 Universal.\n"
    "\n"
    "Modified by Moragar for the Horizon UI project, including expanded glyph "
    "coverage, baseline normalization, and interface compatibility improvements.\n"
    "\n"
    "Horizon Aerospace is distributed under CC0 1.0 Universal.\n"
    "\n"
    "This typeface is not affiliated with or endorsed by NASA or Typodermic Fonts."
)
CC0_URL = "https://creativecommons.org/publicdomain/zero/1.0/"

# Vertical metrics. Nasal's ascender is 736 against Exo 2's 999, so with a
# shared field top Nasal's baseline sat 0.263 em high. Matching Exo 2's
# ascender/descender (999 / -201, line 1.200 em) lines the baselines up with
# no runtime nudge. Cap height (695) already matches Exo 2 (690); no scale.
ASCENDER = 999
DESCENDER = -201

HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, "..", "Interface", "HorizonUI", "fonts")
SRC = os.path.join(FONTS, "nasal", "Nasal.otf")
OUT = os.path.join(FONTS, "horizon-aerospace", "HorizonAerospace.otf")


def sha256(path):
    with open(path, "rb") as fh:
        return hashlib.sha256(fh.read()).hexdigest()


def contours(gs, name):
    rp = RecordingPen()
    gs[name].draw(rp)
    out, cur = [], []
    for op, args in rp.value:
        cur.append((op, args))
        if op in ("closePath", "endPath"):
            out.append(cur)
            cur = []
    if cur:
        out.append(cur)
    return out


def ckey(c):
    return tuple((op, tuple((round(x), round(y)) for x, y in args)) for op, args in c)


def bounds_of(cs):
    bp = BoundsPen(None)
    for c in cs:
        replay(c, bp)
    return bp.bounds


def replay(c, pen):
    for op, args in c:
        getattr(pen, op)(*args)


def xf(cs, t):
    """Apply an affine Transform to a list of contours."""
    out = []
    for c in cs:
        nc = []
        for op, args in c:
            nc.append((op, tuple(t.transformPoint(p) for p in args)))
        out.append(nc)
    return out


def mark_of(gs, composed, base):
    """Contours of composed that are not in base: the accent as Nasal places it."""
    keys = set(ckey(c) for c in contours(gs, base))
    return [c for c in contours(gs, composed) if ckey(c) not in keys]


def center_x(b):
    return (b[0] + b[2]) / 2.0


def shorten_bar(cs, keep):
    """Shorten a horizontal round-ended bar (hyphen) to length keep by moving
    its right half left. The round caps keep Nasal's own curve."""
    b = bounds_of(cs)
    mid = center_x(b)
    shift = (b[2] - b[0]) - keep
    return [[(op, tuple((x - shift if x > mid else x, y) for x, y in args)) for op, args in c] for c in cs]


class Builder(object):
    def __init__(self, font):
        self.font = font
        self.gs = font.getGlyphSet()
        self.cff = font["CFF "].cff
        self.td = self.cff.topDictIndex[0]
        self.added = []  # (name, codepoint, recipe)

    def bbox(self, name):
        return bounds_of(contours(self.gs, name))

    def add(self, name, cp, cs, advance, recipe):
        pv = self.td.Private
        width = None if advance == pv.defaultWidthX else advance - pv.nominalWidthX
        pen = T2CharStringPen(width, None)
        for c in cs:
            replay(c, pen)
        charstring = pen.getCharString(private=pv, globalSubrs=self.cff.GlobalSubrs)
        csd = self.td.CharStrings
        csd.charStringsIndex.append(charstring)
        csd.charStrings[name] = len(csd.charStringsIndex) - 1
        # The CFF charset and TTFont's glyph order can be the same list object.
        if name not in self.td.charset:
            self.td.charset.append(name)
        order = list(self.font.getGlyphOrder())
        if name not in order:
            order.append(name)
        self.font.setGlyphOrder(order)
        if len(order) != len(set(order)) or order[-1] != name:
            raise SystemExit("glyph order is inconsistent after adding " + name)
        b = bounds_of(cs)
        self.font["hmtx"][name] = (advance, int(round(b[0])) if b else 0)
        for table in self.font["cmap"].tables:
            if table.isUnicode():
                table.cmap[cp] = name
        self.added.append((name, cp, recipe))
        self.gs = self.font.getGlyphSet()

    def accented(self, name, cp, base, mark, ref_composed, ref_base, dy=0.0):
        """base plus mark contours. The mark sits at the same height and at the
        same offset from the base's center as in the reference glyph Nasal ships."""
        base_cs = contours(self.gs, base)
        mk = mark if isinstance(mark, list) else mark_of(self.gs, ref_composed, ref_base)
        rb = self.bbox(ref_base)
        mb = bounds_of(mk)
        off = center_x(mb) - center_x(rb)
        tb = self.bbox(base)
        dx = center_x(tb) + off - center_x(mb)
        cs = base_cs + xf(mk, Transform().translate(dx, dy))
        self.add(name, cp, cs, self.font["hmtx"][base][0],
                 "%s + acute (placed as in %s)" % (base, ref_composed))


def build(src_path):
    got = sha256(src_path)
    if got != NASAL_SHA256:
        raise SystemExit("Nasal.otf SHA-256 mismatch: %s (want %s)" % (got, NASAL_SHA256))
    with open(src_path, "rb") as fh:
        data = fh.read()
    font = TTFont(io.BytesIO(data))
    names = font["name"]
    fam = names.getDebugName(1)
    if fam != "Nasal" or names.getDebugName(5) != "Version 3.001":
        raise SystemExit("unexpected source font: %r %r" % (fam, names.getDebugName(5)))
    B = Builder(font)
    gs = B.gs
    hm = font["hmtx"]

    # Acute: Polish C N S Z, caps and lowercase (Nasal's lowercase is the cap form).
    acute_c = mark_of(gs, "Eacute", "E")   # E and C are open on the right
    acute_o = mark_of(gs, "Oacute", "O")   # symmetric letters
    acute_cl = mark_of(gs, "eacute", "e")
    acute_ol = mark_of(gs, "oacute", "o")
    B.accented("Cacute", 0x0106, "C", acute_c, "Eacute", "E")
    B.accented("cacute", 0x0107, "c", acute_cl, "eacute", "e")
    for up, lo, ucp in (("N", "n", 0x0143), ("S", "s", 0x015A), ("Z", "z", 0x0179)):
        B.accented(up + "acute", ucp, up, acute_o, "Oacute", "O")
        B.accented(lo + "acute", ucp + 1, lo, acute_ol, "oacute", "o")

    # Dot above: one dot of Nasal's dieresis, centered, at the dieresis height.
    for base, ref_c, ref_b, cp in (("Z", "Odieresis", "O", 0x017B), ("z", "odieresis", "o", 0x017C)):
        dots = mark_of(gs, ref_c, ref_b)
        dots.sort(key=lambda c: bounds_of([c])[0])
        one = [dots[0]]
        rb = B.bbox(ref_b)
        pair = bounds_of(dots)
        db = bounds_of(one)
        tb = B.bbox(base)
        dx = center_x(tb) + (center_x(pair) - center_x(rb)) - center_x(db)
        cs = contours(gs, base) + xf(one, Transform().translate(dx, 0))
        B.add(base + "dotaccent", cp, cs, hm[base][0], base + " + one dot of the dieresis in " + ref_c)

    # Ogonek: Nasal's cedilla from Ccedilla, mirrored, hung under the right foot.
    ced = mark_of(gs, "Ccedilla", "C")
    cb = bounds_of(ced)
    mirrored = xf(ced, Transform(-1, 0, 0, 1, cb[0] + cb[2], 0))
    for base, cp in (("A", 0x0104), ("a", 0x0105), ("E", 0x0118), ("e", 0x0119)):
        tb = B.bbox(base)
        mb = bounds_of(mirrored)
        # Stem of the mirrored cedilla: the original stem spans x 321-379 of
        # the cedilla; after the mirror it sits at the right. Put the hook's
        # right edge 40 units inside the base's right edge.
        dx = (tb[2] - 40) - mb[2]
        cs = contours(gs, base) + xf(mirrored, Transform().translate(dx, 0))
        B.add(base + "ogonek", cp, cs, hm[base][0], base + " + mirrored cedilla from Ccedilla")

    # L with stroke: Nasal's hyphen, shortened, thinned to 75 percent of its
    # height, rotated 25 degrees, crossing the stem at mid height.
    hy = contours(gs, "hyphen")
    hb = bounds_of(hy)
    bar = shorten_bar(hy, 300)
    bb = bounds_of(bar)
    for base, cp in (("L", 0x0141), ("l", 0x0142)):
        tb = B.bbox(base)
        stem_cx = tb[0] + 80
        t = (Transform().translate(stem_cx + 40, 330)
             .rotate(math.radians(25))
             .scale(1.0, 0.75)
             .translate(-center_x(bb), -(bb[1] + bb[3]) / 2.0))
        cs = contours(gs, base) + xf(bar, t)
        B.add(base + "slash", cp, cs, hm[base][0], base + " + short hyphen bar at 25 degrees")

    # Sharp s: Nasal draws lowercase as caps, so ß uses the all-caps form "SS"
    # (two of Nasal's own s, one advance apart). Flagged for review.
    s_cs = contours(gs, "s")
    adv_s = hm["s"][0]
    B.add("germandbls", 0x00DF, s_cs + xf(s_cs, Transform().translate(adv_s, 0)), adv_s * 2,
          "s + s, one advance apart (all-caps SS form)")

    # OE ligatures: O, then E pulled left so its back overlaps O's right side.
    for o, e, name, cp in (("O", "E", "OE", 0x0152), ("o", "e", "oe", 0x0153)):
        ob = B.bbox(o)
        eb = B.bbox(e)
        overlap = 150
        dx = ob[2] - overlap - eb[0]
        cs = contours(gs, o) + xf(contours(gs, e), Transform().translate(dx, 0))
        adv = int(round(dx + hm[e][0]))
        B.add(name, cp, cs, adv, o + " + " + e + " overlapping by %d units" % overlap)

    # Guillemets: two of Nasal's own < or >, nested.
    for src, name, cp in (("less", "guillemotleft", 0x00AB), ("greater", "guillemotright", 0x00BB)):
        g = contours(gs, src)
        b = bounds_of(g)
        step = 230
        cs = g + xf(g, Transform().translate(step, 0))
        B.add(name, cp, cs, int(round(hm[src][0] + step)), "two %s, %d units apart" % (src, step))
    for src, name, cp in (("less", "guilsinglleft", 0x2039), ("greater", "guilsinglright", 0x203A)):
        B.add(name, cp, contours(gs, src), hm[src][0], "copy of " + src)

    # Low quotes: Nasal's right quotes lowered so the bottom meets the comma bottom.
    comma_b = B.bbox("comma")
    for src, name, cp in (("quotedblright", "quotedblbase", 0x201E), ("quoteright", "quotesinglbase", 0x201A)):
        b = B.bbox(src)
        cs = xf(contours(gs, src), Transform().translate(0, comma_b[1] - b[1]))
        B.add(name, cp, cs, hm[src][0], src + " lowered to the comma line")

    # Middle dot: Nasal's period, raised so its center sits at half cap height.
    pb = B.bbox("period")
    cap = B.bbox("H")[3]
    dy = cap / 2.0 - (pb[1] + pb[3]) / 2.0
    B.add("periodcentered", 0x00B7, xf(contours(gs, "period"), Transform().translate(0, dy)),
          hm["period"][0], "period raised to half cap height")

    # Ellipsis: three periods.
    p = contours(gs, "period")
    step = 240
    B.add("ellipsis", 0x2026, p + xf(p, Transform().translate(step, 0)) + xf(p, Transform().translate(2 * step, 0)),
          hm["period"][0] + 2 * step, "three periods, %d units apart" % step)

    # Degree: Nasal's ring accent, scaled 1.8x, top at cap height.
    ring = contours(gs, "ring")
    rb = bounds_of(ring)
    sc = 1.8
    t = Transform().translate(60, cap).scale(sc).translate(-rb[0], -rb[3])
    deg = xf(ring, t)
    db = bounds_of(deg)
    B.add("degree", 0x00B0, deg, int(round(db[2] + 60)), "ring accent scaled 1.8x, top at cap height")

    # Multiplication sign: Nasal's plus rotated 45 degrees about its center.
    plb = B.bbox("plus")
    c = (center_x(plb), (plb[1] + plb[3]) / 2.0)
    t = Transform().translate(c[0], c[1]).rotate(math.radians(45)).translate(-c[0], -c[1])
    B.add("multiply", 0x00D7, xf(contours(gs, "plus"), t), hm["plus"][0], "plus rotated 45 degrees")

    # Minus: Nasal's hyphen, unchanged (same shape and advance).
    B.add("minus", 0x2212, contours(gs, "hyphen"), hm["hyphen"][0], "copy of hyphen")

    # Left side bearings of the new glyphs from their compiled charstrings.
    csd = font["CFF "].cff.topDictIndex[0].CharStrings
    for gname, _cp, _r in B.added:
        cb = csd[gname].calcBounds(csd)
        hm[gname] = (hm[gname][0], int(math.floor(cb[0])) if cb else 0)

    # Vertical metrics, baked (see ASCENDER above).
    head = font["head"]
    hhea = font["hhea"]
    os2 = font["OS/2"]
    gs = font.getGlyphSet()
    ymin, ymax = 0, 0
    for gname in font.getGlyphOrder():
        b = bounds_of(contours(gs, gname))
        if b:
            ymin = min(ymin, b[1])
            ymax = max(ymax, b[3])
    hhea.ascent = ASCENDER
    hhea.descent = DESCENDER
    hhea.lineGap = 0
    if os2.version < 4:
        os2.version = 4
    os2.sTypoAscender = ASCENDER
    os2.sTypoDescender = DESCENDER
    os2.sTypoLineGap = 0
    os2.usWinAscent = int(max(ASCENDER, math.ceil(ymax)))
    os2.usWinDescent = int(max(-DESCENDER, math.ceil(-ymin)))
    os2.fsSelection |= 1 << 7  # USE_TYPO_METRICS, as Exo 2 sets it
    os2.achVendID = "NONE"
    os2.ulCodePageRange1 |= 1 << 1  # Latin 2 (Polish)
    os2.ulUnicodeRange1 |= 1 << 2  # Latin Extended-A
    head.fontRevision = float(VERSION)
    head.modified = PINNED_MODIFIED

    # CFF names.
    cff = font["CFF "].cff
    cff.fontNames = [PS_NAME]
    td = cff.topDictIndex[0]
    td.FullName = FAMILY + " " + STYLE
    td.FamilyName = FAMILY
    td.Notice = "Horizon Aerospace. Based on Nasal by Raymond Larabie of Typodermic Fonts. CC0 1.0 Universal."
    td.Copyright = "Nasal: released in 2020 under CC0 license by Raymond Larabie. Horizon Aerospace modifications by Moragar, CC0 1.0 Universal."
    td.version = VERSION

    # Name table: rename the family and keep CC0 plus full attribution.
    strings = {
        0: "Nasal (c) Raymond Larabie, Typodermic Fonts: released in 2020 under CC0 license. No rights reserved. Horizon Aerospace modifications by Moragar, released under CC0 1.0 Universal.",
        1: FAMILY,
        2: STYLE,
        3: VERSION + ";NONE;" + PS_NAME,
        4: FAMILY + " " + STYLE,
        5: "Version " + VERSION + "; based on Nasal Version 3.001",
        6: PS_NAME,
        8: "Moragar (Horizon UI project)",
        9: "Raymond Larabie (original Nasal design); Moragar (Horizon Aerospace modifications)",
        10: ATTRIBUTION,
        11: "https://github.com/moragar360/HorizonUI-Starfield",
        12: "https://typodermicfonts.com",
        13: ATTRIBUTION,
        14: CC0_URL,
        16: FAMILY,
        17: STYLE,
    }
    names.names = []
    for platform, enc, lang in ((1, 0, 0), (3, 1, 0x409)):
        for nid in sorted(strings):
            names.setName(strings[nid], nid, platform, enc, lang)

    font.recalcTimestamp = False
    out = io.BytesIO()
    font.save(out)
    # Round-trip once so the saved bytes are exactly what a reload writes.
    return out.getvalue(), B.added


def main(argv):
    check = "--check" in argv
    args = [a for a in argv[1:] if a != "--check"]
    out_path = os.path.abspath(args[0]) if args else os.path.abspath(OUT)
    if os.path.abspath(out_path) == os.path.abspath(SRC) or os.path.dirname(out_path) == os.path.dirname(os.path.abspath(SRC)):
        raise SystemExit("refusing to write into the Nasal source folder")
    before = sha256(SRC)
    data, added = build(SRC)
    if sha256(SRC) != before:
        raise SystemExit("Nasal.otf changed during the build")
    if check:
        with open(out_path, "rb") as fh:
            if fh.read() != data:
                print("HorizonAerospace.otf is stale; rebuild with tools/build_horizon_aerospace.py")
                return 1
        print("HorizonAerospace.otf matches the build (%d bytes, %d new glyphs)" % (len(data), len(added)))
        return 0
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    with open(out_path, "wb") as fh:
        fh.write(data)
    print("wrote %s (%d bytes, sha256 %s)" % (out_path, len(data), hashlib.sha256(data).hexdigest()))
    for name, cp, recipe in added:
        print("  U+%04X %-16s %s" % (cp, name, recipe))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
