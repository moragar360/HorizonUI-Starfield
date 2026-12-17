# Purpose: build the Horizon Stellar variable font, an SIL OFL 1.1 derivative
# of the upstream Orbitron variable font (Matt McInerney, The Orbitron Project
# Authors). Reads the unmodified Orbitron-Variable.ttf, checks its SHA-256,
# adds the glyphs Horizon's 10 languages need (Polish letters, guillemets,
# low quotes, middle dot) as composites of Orbitron's own glyphs or as simple
# glyphs whose strokes are measured from Orbitron's own < and > in each
# master, renames every name record so the Reserved Font Name is not used as
# a font name, rebuilds HVAR from gvar, and writes
# Interface/HorizonUI/fonts/horizon-stellar/HorizonStellar-Variable.ttf.
# Existing glyph outlines, advances, kerning and vertical metrics are not
# changed. The weight axis (400-900) and its avar map are kept.
# Deterministic: head dates are pinned and nothing reads the clock.
# Dependencies: Python 3, fontTools. Usage:
#   python tools/build_horizon_stellar.py [out.ttf] [--check]
# Author: Moragar. Last modified: 2026-12-15.
from __future__ import print_function

import hashlib
import io
import math
import os
import sys

from fontTools.ttLib import TTFont
from fontTools.ttLib.tables._g_l_y_f import Glyph, GlyphComponent, GlyphCoordinates
from fontTools.ttLib.tables.TupleVariation import TupleVariation
from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.varLib.instancer import instantiateVariableFont
from fontTools.varLib.hvar import add_HVAR

ORBITRON_SHA256 = "f42db2dd16e642258e35782916eceb1dcdbea06fb958d77ad71dc5963587e8fd"
FAMILY = "Horizon Stellar"
PS_FAMILY = "HorizonStellar"
VERSION = "1.000"
# 2026-12-15 00:00:00 UTC in seconds since 1904-01-01 (head date format).
PINNED_MODIFIED = 3848774400
RESERVED_NAME = "Orbitron"
PEAK = {"wght": (0.0, 1.0, 1.0)}

HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, "..", "Interface", "HorizonUI", "fonts")
SRC = os.path.join(FONTS, "orbitron", "Orbitron-Variable.ttf")
OUT = os.path.join(FONTS, "horizon-stellar", "HorizonStellar-Variable.ttf")


def sha256(path):
    with open(path, "rb") as fh:
        return hashlib.sha256(fh.read()).hexdigest()


class Master(object):
    """Glyph boxes and outlines at one end of the weight axis."""

    def __init__(self, font):
        self.font = font
        self.gs = font.getGlyphSet()
        self.hm = font["hmtx"]

    def bbox(self, name):
        bp = BoundsPen(self.gs)
        self.gs[name].draw(bp)
        return bp.bounds

    def adv(self, name):
        return self.hm[name][0]

    def points(self, name):
        """Simple-glyph on-curve points of a straight-line contour."""
        g = self.font["glyf"][name]
        coords, ends, _flags = g.getCoordinates(self.font["glyf"])
        return [tuple(p) for p in coords], list(ends)


def cx(b):
    return (b[0] + b[2]) / 2.0


def cy(b):
    return (b[1] + b[3]) / 2.0


class Builder(object):
    def __init__(self, font, lo, hi):
        self.font = font
        self.lo = lo
        self.hi = hi
        self.added = []

    def _register(self, name, cp, glyph, var_coords, adv_lo, adv_hi, recipe):
        font = self.font
        order = list(font.getGlyphOrder())
        if name in order:
            raise SystemExit("glyph already exists: " + name)
        order.append(name)
        font.setGlyphOrder(order)
        glyf = font["glyf"]
        glyf.glyphOrder = order
        glyf.glyphs[name] = glyph
        glyph.recalcBounds(glyf)
        lsb = glyph.xMin if hasattr(glyph, "xMin") else 0
        font["hmtx"][name] = (int(adv_lo), int(lsb))
        # gvar: one delta per point (or per component offset), then the four
        # phantom points: origin, advance, top, bottom.
        deltas = list(var_coords) + [(0, 0), (int(adv_hi - adv_lo), 0), (0, 0), (0, 0)]
        if any(d != (0, 0) for d in deltas):
            font["gvar"].variations[name] = [TupleVariation(dict(PEAK), deltas)]
        else:
            font["gvar"].variations[name] = []
        for table in font["cmap"].tables:
            if table.isUnicode():
                table.cmap[cp] = name
        gdef = font["GDEF"].table
        if gdef.GlyphClassDef:
            gdef.GlyphClassDef.classDefs[name] = 1
        self.added.append((name, cp, recipe))

    def composite(self, name, cp, parts, adv_from, recipe):
        """parts: list of (glyph, rule, matrix). rule(master) -> (dx, dy).
        The offset is computed in each master so gvar moves it with the weight."""
        g = Glyph()
        g.numberOfContours = -1
        g.components = []
        var = []
        for gname, rule, matrix in parts:
            c = GlyphComponent()
            c.glyphName = gname
            x0, y0 = rule(self.lo)
            x1, y1 = rule(self.hi)
            c.x, c.y = int(round(x0)), int(round(y0))
            c.flags = 0x4  # ROUND_XY_TO_GRID
            if matrix is not None:
                c.transform = [[matrix[0], matrix[1]], [matrix[2], matrix[3]]]
            g.components.append(c)
            var.append((int(round(x1)) - c.x, int(round(y1)) - c.y))
        g.components[0].flags |= 0x200  # USE_MY_METRICS from the base glyph
        self._register(name, cp, g, var, self.lo.adv(adv_from), self.hi.adv(adv_from), recipe)

    def simple(self, name, cp, make, recipe):
        """make(master) -> (contours as point lists, advance). Same topology in
        both masters, so the deltas interpolate."""
        lo_c, lo_adv = make(self.lo)
        hi_c, hi_adv = make(self.hi)
        pen = TTGlyphPen(None)
        for contour in lo_c:
            pen.moveTo(contour[0])
            for p in contour[1:]:
                pen.lineTo(p)
            pen.closePath()
        g = pen.glyph()
        var = []
        for a, b in zip(lo_c, hi_c):
            if len(a) != len(b):
                raise SystemExit("incompatible masters for " + name)
            for p, q in zip(a, b):
                var.append((int(round(q[0])) - int(round(p[0])), int(round(q[1])) - int(round(p[1]))))
        self._register(name, cp, g, var, lo_adv, hi_adv, recipe)


def chevron_params(m, src):
    """Stroke measurements of Orbitron's own < (or >) in one master."""
    pts, _ = m.points(src)
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    b = (min(xs), min(ys), max(xs), max(ys))
    # The < contour: apex flat on the left, arm ends on the right.
    if src == "less":
        apex = [p for p in pts if abs(p[0] - b[0]) < 1]
        ends = [p for p in pts if abs(p[0] - b[2]) < 1]
        inner = min((p for p in pts if b[0] + 1 < p[0] < b[2] - 1), key=lambda p: p[0])
    else:
        apex = [p for p in pts if abs(p[0] - b[2]) < 1]
        ends = [p for p in pts if abs(p[0] - b[0]) < 1]
        inner = max((p for p in pts if b[0] + 1 < p[0] < b[2] - 1), key=lambda p: p[0])
    apex_flat = max(p[1] for p in apex) - min(p[1] for p in apex)
    end_ys = sorted(set(round(p[1]) for p in ends))
    end_cut = end_ys[1] - end_ys[0]
    t = abs(inner[0] - (b[0] if src == "less" else b[2]))
    return {"h": b[3] - b[1], "w": b[2] - b[0], "flat": apex_flat, "cut": end_cut, "t": t, "cy": cy(b)}


def chevron(pr, x0, scale, left, stroke=1.0):
    """A chevron with the stroke of Orbitron's own < > (flat apex, square
    arm cuts, same horizontal stroke t), at a smaller size."""
    h = pr["h"] * scale
    w = pr["w"] * scale
    y0 = pr["cy"] - h / 2.0
    mid = y0 + h / 2.0
    f, c = pr["flat"] * stroke, pr["cut"] * stroke
    # Inner apex where the inner arm edges (parallel to the outer ones, one
    # square cut c lower) meet the center line. Keeps Orbitron's stroke at a
    # smaller size instead of thickening it.
    k = (h / 2.0 - f / 2.0) / w
    t = w - (h / 2.0 - c) / k
    if left:
        pts = [(x0 + w, y0), (x0, mid - f / 2.0), (x0, mid + f / 2.0), (x0 + w, y0 + h),
               (x0 + w, y0 + h - c), (x0 + t, mid), (x0 + w, y0 + c)]
    else:
        pts = [(x0, y0), (x0, y0 + c), (x0 + w - t, mid), (x0, y0 + h - c),
               (x0, y0 + h), (x0 + w, mid + f / 2.0), (x0 + w, mid - f / 2.0)]
    return [(round(x), round(y)) for x, y in pts], w, t


def build(src_path):
    got = sha256(src_path)
    if got != ORBITRON_SHA256:
        raise SystemExit("Orbitron-Variable.ttf SHA-256 mismatch: %s (want %s)" % (got, ORBITRON_SHA256))
    with open(src_path, "rb") as fh:
        data = fh.read()
    font = TTFont(io.BytesIO(data))
    # Decompile every table before the glyph order grows (gvar and glyf check counts).
    font.ensureDecompiled()
    axes = [(a.axisTag, a.minValue, a.defaultValue, a.maxValue) for a in font["fvar"].axes]
    if axes != [("wght", 400.0, 400.0, 900.0)]:
        raise SystemExit("unexpected axes: %r" % (axes,))
    lo = Master(TTFont(io.BytesIO(data)))
    hi = Master(instantiateVariableFont(TTFont(io.BytesIO(data)), {"wght": 900}, inplace=False))
    B = Builder(font, lo, hi)

    def zero(m):
        return (0, 0)

    # Acute and dot above. The mark glyphs are zero-width and drawn around x=0.
    eacute_shift = 398 - cx(lo.bbox("E"))  # Orbitron's own Eacute shift for an open-right letter
    for base, cp, mark, raise_by, open_right in (
            ("C", 0x0106, "acutecomb", 140, True), ("c", 0x0107, "acutecomb", 0, True),
            ("N", 0x0143, "acutecomb", 140, False), ("n", 0x0144, "acutecomb", 0, False),
            ("S", 0x015A, "acutecomb", 140, False), ("s", 0x015B, "acutecomb", 0, False),
            ("Z", 0x0179, "acutecomb", 140, False), ("z", 0x017A, "acutecomb", 0, False),
            ("Z", 0x017B, "uni0307", 140, False), ("z", 0x017C, "uni0307", 0, False)):
        nm = {"acutecomb": "acute", "uni0307": "dotaccent"}[mark]
        shift = eacute_shift if (open_right and raise_by) else 0

        def rule(m, base=base, raise_by=raise_by, shift=shift):
            return (cx(m.bbox(base)) + shift, raise_by)
        gname = base + nm
        B.composite(gname, cp, [(base, zero, None), (mark, rule, None)], base,
                    "%s + %s, centered on the base like Orbitron's own Scaron / Zcaron" % (base, mark))

    # Ogonek: Orbitron's own ogonek bar, flush with the right edge of the base.
    for base, cp in (("A", 0x0104), ("a", 0x0105), ("E", 0x0118), ("e", 0x0119)):
        def rule(m, base=base):
            return (m.bbox(base)[2] - m.bbox("ogonek")[2], 0)
        B.composite(base + "ogonek", cp, [(base, zero, None), ("ogonek", rule, None)], base,
                    base + " + ogonek, right edge flush with the base")

    # L with stroke: Orbitron's hyphen at 55 percent length, rotated 30 degrees,
    # through the stem at 45 percent of the cap height.
    ang = math.radians(30)
    sx = 0.55
    mtx = (round(sx * math.cos(ang), 4), round(sx * math.sin(ang), 4), round(-math.sin(ang), 4), round(math.cos(ang), 4))
    for base, cp in (("L", 0x0141), ("l", 0x0142)):
        def rule(m, base=base):
            hb = m.bbox("hyphen")
            stem = hb[3] - hb[1]  # Orbitron's stem and bar weights match
            bx = m.bbox(base)
            tx = bx[0] + stem / 2.0 + 40
            ty = 720 * 0.45
            hx, hy = cx(hb), cy(hb)
            px = mtx[0] * hx + mtx[2] * hy
            py = mtx[1] * hx + mtx[3] * hy
            return (tx - px, ty - py)
        B.composite(base + "slash", cp, [(base, zero, None), ("hyphen", rule, mtx)], base,
                    base + " + hyphen scaled to 55 percent length and rotated 30 degrees")

    # Low quotes: Orbitron's right quotes lowered to the comma line.
    for src, name, cp in (("quotedblright", "quotedblbase", 0x201E), ("quoteright", "quotesinglbase", 0x201A)):
        def rule(m, src=src):
            return (0, m.bbox("comma")[1] - m.bbox(src)[1])
        B.composite(name, cp, [(src, rule, None)], src, src + " lowered to the comma line")

    # Middle dot: Orbitron's period raised to the bullet's center line.
    def mid_rule(m):
        return (0, cy(m.bbox("bullet")) - cy(m.bbox("period")))
    B.composite("periodcentered", 0x00B7, [("period", mid_rule, None)], "period",
                "period raised to the bullet's center line")

    # Guillemets: chevrons with the stroke of Orbitron's own < and >, at 65 percent size, 80 percent stroke.
    SCALE = 0.65
    # Stroke at 80 percent of the < stroke: at full stroke the small chevrons
    # fill in from SemiBold up. Flagged for review.
    STROKE = 0.8
    SB = 40
    GAP = 70

    def guil(src, double):
        left = src == "less"

        def make(m):
            pr = chevron_params(m, src)
            a, w, t = chevron(pr, SB, SCALE, left, STROKE)
            step = t + GAP
            cs = [a]
            width = w
            if double:
                b, _w, _t = chevron(pr, SB + step, SCALE, left, STROKE)
                cs.append(b)
                width = w + step
            return cs, int(round(SB + width + SB))
        return make
    B.simple("guillemotleft", 0x00AB, guil("less", True), "two chevrons with the stroke of <, 65 percent size, 80 percent stroke")
    B.simple("guillemotright", 0x00BB, guil("greater", True), "two chevrons with the stroke of >, 65 percent size, 80 percent stroke")
    B.simple("guilsinglleft", 0x2039, guil("less", False), "one chevron with the stroke of <, 65 percent size, 80 percent stroke")
    B.simple("guilsinglright", 0x203A, guil("greater", False), "one chevron with the stroke of >, 65 percent size, 80 percent stroke")

    # HVAR from the gvar phantom points (same axis, now covering the new glyphs).
    del font["HVAR"]
    add_HVAR(font)

    # Names. Orbitron is a Reserved Font Name, so no font-name record uses it.
    # The copyright record keeps the upstream notice word for word, as the OFL requires.
    name = font["name"]
    upstream_copy = name.getDebugName(0)
    ofl_desc = name.getDebugName(13)
    ofl_url = name.getDebugName(14)
    strings = {
        0: upstream_copy + " Horizon Stellar modifications Copyright 2026 Moragar.",
        1: FAMILY,
        2: "Regular",
        3: VERSION + ";NONE;" + PS_FAMILY + "-Regular",
        4: FAMILY + " Regular",
        5: "Version " + VERSION,
        6: PS_FAMILY + "-Regular",
        8: "Moragar (Horizon UI project); original by The League of Moveable Type",
        9: "Matt McInerney (original design); Moragar (Horizon Stellar modifications)",
        10: ("Horizon Stellar is a Modified Version of an SIL Open Font License 1.1 typeface "
             "originally designed by Matt McInerney. Modified by Moragar for the Horizon UI project: "
             "Polish letters, guillemets, low quotes and the middle dot added, family renamed. "
             "Not endorsed by the original authors."),
        11: "https://github.com/moragar360/HorizonUI-Starfield",
        12: "http://matt.cc/",
        13: ofl_desc,
        14: ofl_url,
        25: PS_FAMILY,
    }
    keep = {}
    for rec in name.names:
        if rec.nameID >= 256:
            keep[rec.nameID] = rec.toUnicode()
    for nid, s in list(keep.items()):
        if s.startswith(RESERVED_NAME + "-"):
            keep[nid] = PS_FAMILY + s[len(RESERVED_NAME):]
    name.names = []
    for platform, enc, lang in ((1, 0, 0), (3, 1, 0x409)):
        for nid in sorted(strings):
            name.setName(strings[nid], nid, platform, enc, lang)
        for nid in sorted(keep):
            name.setName(keep[nid], nid, platform, enc, lang)
    for rec in name.names:
        if rec.nameID != 0 and RESERVED_NAME.lower() in rec.toUnicode().lower():
            raise SystemExit("Reserved Font Name in name %d: %r" % (rec.nameID, rec.toUnicode()))

    os2 = font["OS/2"]
    os2.achVendID = "NONE"
    os2.ulCodePageRange1 |= 1 << 1  # Latin 2 (Polish)
    head = font["head"]
    head.fontRevision = float(VERSION)
    head.modified = PINNED_MODIFIED
    if "DSIG" in font:
        del font["DSIG"]  # the upstream signature does not cover a modified file
    font.recalcTimestamp = False
    out = io.BytesIO()
    font.save(out)
    return out.getvalue(), B.added


def main(argv):
    check = "--check" in argv
    args = [a for a in argv[1:] if a != "--check"]
    out_path = os.path.abspath(args[0]) if args else os.path.abspath(OUT)
    if os.path.dirname(out_path) == os.path.dirname(os.path.abspath(SRC)):
        raise SystemExit("refusing to write into the upstream Orbitron folder")
    before = sha256(SRC)
    data, added = build(SRC)
    if sha256(SRC) != before:
        raise SystemExit("Orbitron-Variable.ttf changed during the build")
    if check:
        with open(out_path, "rb") as fh:
            if fh.read() != data:
                print("HorizonStellar-Variable.ttf is stale; rebuild with tools/build_horizon_stellar.py")
                return 1
        print("HorizonStellar-Variable.ttf matches the build (%d bytes, %d new glyphs)" % (len(data), len(added)))
        return 0
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    with open(out_path, "wb") as fh:
        fh.write(data)
    print("wrote %s (%d bytes, sha256 %s)" % (out_path, len(data), hashlib.sha256(data).hexdigest()))
    for gname, cp, recipe in added:
        print("  U+%04X %-16s %s" % (cp, gname, recipe))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
