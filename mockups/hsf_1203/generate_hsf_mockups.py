#!/usr/bin/env python3
# Purpose: draw Horizon Survival Framework (HSF) mockups in the existing
# Horizon UI style. HSF only displays survival needs. It does not run survival.
# Inputs: Exo 2 (fonts/Exo2-Variable.ttf, downloaded from Google Fonts if missing)
# and the palette taken from the HUD movie (horizon_block.as) and the
# Settings 2.0 v5 references.
# Outputs: PNG mockups in this folder.
# Dependencies: Pillow. No game files are read or written.
# Last modified: 2026-12-04.

"""HSF mockup generator.

The cards are drawn at 2x game pixels (a 2560x1440 HUD, cropped around each
card). The context frame is the full 2560x1440 HUD. Settings use the F11
Settings 2.0 shell (cyan accent, Exo 2, sidebar, preview, footer).

Nothing in this script is loaded by the game.
"""

from __future__ import annotations

import math
import sys
import urllib.request
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent
FONT_PATH = ROOT / "fonts" / "Exo2-Variable.ttf"
FONT_URL = "https://raw.githubusercontent.com/google/fonts/main/ofl/exo2/Exo2%5Bwght%5D.ttf"

# HUD movie tokens (horizon_block.as / hz51). Gold is the accent on the
# attached vitals, character, and target cards. Settings stay on the default
# cyan used by the v5 tabs.
GOLD = (230, 196, 90, 255)       # sampled vitals label, near accent E8C547
GREEN = (94, 227, 161, 255)      # HZ_GREEN 0x5EE3A1
AMBER = (242, 169, 59, 255)      # HZ_AMB 0xF2A93B
RED = (255, 91, 91, 255)         # HZ_RED 0xFF5B5B
BLUE = (77, 182, 255, 255)       # HZ_O2_BLUE 0x4DB6FF
CYAN = (63, 208, 224, 255)       # HZ_ACCENT 0x3FD0E0
TXT = (242, 247, 249, 255)       # 0xF2F7F9
LAB = (196, 210, 217, 255)       # 0xC4D2D9
MUT = (150, 166, 174, 255)       # 0x96A6AE
DIM = (142, 156, 164, 255)       # 0x8E9CA4
WHITE = (255, 255, 255, 255)
FILL = (11, 18, 24, 238)         # 0x0B1218 at the panel alpha
WIN = (10, 16, 22, 255)
BG = (7, 11, 16, 255)

_FONTS: dict[tuple[int, int], ImageFont.FreeTypeFont] = {}


def ensure_font() -> None:
    """Download Exo 2 variable if the local OFL file is not already here."""
    if FONT_PATH.exists() and FONT_PATH.stat().st_size > 10000:
        return
    FONT_PATH.parent.mkdir(parents=True, exist_ok=True)
    print("Downloading Exo 2 from Google Fonts...")
    urllib.request.urlretrieve(FONT_URL, FONT_PATH)


def font(size: int, weight: int = 600) -> ImageFont.FreeTypeFont:
    key = (int(size), int(weight))
    hit = _FONTS.get(key)
    if hit is not None:
        return hit
    face = ImageFont.truetype(str(FONT_PATH), int(size))
    face.set_variation_by_axes([int(weight)])
    _FONTS[key] = face
    return face


def rgba(color, alpha: int | None = None) -> tuple[int, int, int, int]:
    r, g, b = color[:3]
    a = color[3] if len(color) > 3 else 255
    if alpha is not None:
        a = alpha
    return (r, g, b, a)


def lerp(a, b, t: float):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def blit(base: Image.Image, ov: Image.Image, xy: tuple[int, int]) -> None:
    x, y = int(round(xy[0])), int(round(xy[1]))
    if x < 0 or y < 0:
        ov = ov.crop((-min(x, 0), -min(y, 0), ov.width, ov.height))
        x, y = max(0, x), max(0, y)
    if x >= base.width or y >= base.height or ov.width < 1 or ov.height < 1:
        return
    w = min(ov.width, base.width - x)
    h = min(ov.height, base.height - y)
    if w < 1 or h < 1:
        return
    if w != ov.width or h != ov.height:
        ov = ov.crop((0, 0, w, h))
    base.alpha_composite(ov, (x, y))


def round_rect(base, box, radius, fill=None, outline=None, width=1) -> None:
    x0, y0, x1, y1 = box
    pad = int(width) + 2
    rw, rh = max(1, int(math.ceil(x1 - x0))), max(1, int(math.ceil(y1 - y0)))
    ov = Image.new("RGBA", (rw + pad * 2, rh + pad * 2), (0, 0, 0, 0))
    ImageDraw.Draw(ov).rounded_rectangle(
        (pad, pad, pad + rw, pad + rh),
        radius=max(0, radius),
        fill=fill,
        outline=outline,
        width=width if outline else 0,
    )
    blit(base, ov, (x0 - pad, y0 - pad))


def text_width(text: str, face, tracking: float = 0) -> float:
    if not text:
        return 0
    probe = ImageDraw.Draw(Image.new("RGB", (4, 4)))
    widths = [probe.textlength(ch, font=face) for ch in text]
    return sum(widths) + tracking * (len(text) - 1)


def draw_text(base, x, y, text, face, fill, tracking: float = 0, align: str = "left") -> float:
    """Draw Exo 2. y is the top of the em square (Pillow's text origin)."""
    if not text:
        return 0
    width = text_width(text, face, tracking)
    if align == "right":
        x = x - width
    elif align == "center":
        x = x - width / 2
    if tracking <= 0.05:
        ImageDraw.Draw(base).text((x, y), text, font=face, fill=fill)
        return width
    probe = ImageDraw.Draw(base)
    cursor = x
    for ch in text:
        probe.text((cursor, y), ch, font=face, fill=fill)
        cursor += probe.textlength(ch, font=face) + tracking
    return width


def ink_height(face, sample: str = "Hg") -> tuple[int, int]:
    box = font_bbox(face, sample)
    return box[1], box[3] - box[1]


def font_bbox(face, text: str):
    return ImageDraw.Draw(Image.new("RGB", (4, 4))).textbbox((0, 0), text, font=face)


def panel(base, box, radius, fill=FILL, edge_a: int = 46, shadow: bool = True) -> None:
    x0, y0, x1, y1 = box
    if shadow:
        for i, alpha in enumerate((28, 20, 14, 10)):
            round_rect(
                base,
                (x0 - i, y0 + 2 + i * 0.6, x1 + i, y1 + 4 + i * 1.4),
                radius + i,
                fill=(0, 0, 0, alpha),
            )
    round_rect(base, box, radius, fill=fill, outline=(255, 255, 255, edge_a), width=1)


def stripe(base, x, y, h, color, scale: float = 1) -> None:
    inset = max(8 * scale, min(16 * scale, h * 0.22))
    thick = max(3, 4 * scale)
    if h - inset * 2 < thick:
        return
    round_rect(base, (x, y + inset, x + thick, y + h - inset), thick / 2, fill=color)


def pill(base, x, y, text, face, fg, bg, pad_x: float = 10, h: float = 22) -> float:
    tw = text_width(text, face, 0.6)
    w = tw + pad_x * 2
    round_rect(base, (x, y, x + w, y + h), h / 2, fill=bg, outline=rgba(fg, 180), width=1)
    top, ih = ink_height(face, text)
    draw_text(base, x + pad_x, y + (h - ih) / 2 - top, text, face, fg, 0.6)
    return w


def icon_image(kind: str, size: int, color, stroke_scale: float = 1.0) -> Image.Image:
    """Line icons in the accent color. Drawn large and scaled so the stroke stays even.

    stroke_scale thickens the same glyph for the compact bar, where the icon
    is about 18px and a hairline fork or flask would disappear.
    """
    big = max(64, size * 4)
    im = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    stroke = max(3, int(big / 14 * stroke_scale))
    col = rgba(color)
    cx = big / 2

    if kind == "heart":
        pts = []
        for i in range(72):
            t = math.tau * i / 72
            x = 16 * math.sin(t) ** 3
            y = -(13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))
            pts.append((cx + x * big / 44, cx + y * big / 44 + big * 0.04))
        d.line(pts + [pts[0]], fill=col, width=stroke, joint="curve")
    elif kind == "o2":
        face = font(int(big * 0.62), 600)
        draw_text(im, big * 0.08, big * 0.12, "O", face, col)
        face2 = font(int(big * 0.32), 700)
        draw_text(im, big * 0.52, big * 0.40, "2", face2, col)
    elif kind == "hunger":
        # Fork: three prongs into a handle.
        top, mid, bot = big * 0.10, big * 0.48, big * 0.90
        for dx in (-0.20, 0.0, 0.20):
            x = cx + dx * big
            d.line([(x, top), (x, mid)], fill=col, width=stroke, joint="curve")
        d.arc((cx - big * 0.22, mid - big * 0.08, cx + big * 0.22, mid + big * 0.28), 200, 340, fill=col, width=stroke)
        d.line([(cx, mid + big * 0.08), (cx, bot)], fill=col, width=stroke)
    elif kind == "thirst":
        d.polygon(
            [(cx, big * 0.08), (big * 0.22, big * 0.52), (big * 0.78, big * 0.52)],
            fill=col,
        )
        d.ellipse((big * 0.20, big * 0.38, big * 0.80, big * 0.94), fill=col)
        # Cut a highlight so it reads as a drop, not a blob.
        d.ellipse((big * 0.34, big * 0.48, big * 0.48, big * 0.66), fill=(11, 18, 24, 0))
    elif kind == "sleep":
        mask = Image.new("L", (big, big), 0)
        md = ImageDraw.Draw(mask)
        md.ellipse((big * 0.12, big * 0.10, big * 0.88, big * 0.90), fill=255)
        md.ellipse((big * 0.34, big * 0.02, big * 0.98, big * 0.78), fill=0)
        glyph = Image.new("RGBA", (big, big), col)
        glyph.putalpha(mask)
        im = glyph
    elif kind == "intox":
        d.rounded_rectangle((cx - big * 0.10, big * 0.08, cx + big * 0.10, big * 0.28), int(big * 0.06), outline=col, width=stroke)
        d.polygon(
            [
                (cx - big * 0.10, big * 0.26),
                (cx + big * 0.10, big * 0.26),
                (cx + big * 0.28, big * 0.48),
                (cx + big * 0.28, big * 0.78),
                (cx - big * 0.28, big * 0.78),
                (cx - big * 0.28, big * 0.48),
            ],
            outline=col,
        )
        d.line([(cx - big * 0.28, big * 0.48), (cx + big * 0.28, big * 0.48)], fill=col, width=stroke)
        d.arc((cx - big * 0.28, big * 0.58, cx + big * 0.28, big * 0.92), 0, 180, fill=col, width=stroke)
        d.line([(cx - big * 0.28, big * 0.75), (cx - big * 0.28, big * 0.50)], fill=col, width=stroke)
        d.line([(cx + big * 0.28, big * 0.75), (cx + big * 0.28, big * 0.50)], fill=col, width=stroke)
    elif kind == "clean":
        def star(cx_, cy_, r_):
            pts = []
            for i in range(8):
                ang = -math.pi / 2 + i * math.pi / 4
                rad = r_ if i % 2 == 0 else r_ * 0.38
                pts.append((cx_ + math.cos(ang) * rad, cy_ + math.sin(ang) * rad))
            d.polygon(pts, fill=col)
        star(cx, cx, big * 0.34)
        star(big * 0.22, big * 0.24, big * 0.10)
        star(big * 0.78, big * 0.72, big * 0.08)
    elif kind == "cup":
        d.rounded_rectangle((big * 0.16, big * 0.28, big * 0.68, big * 0.72), int(big * 0.08), outline=col, width=stroke)
        d.arc((big * 0.58, big * 0.34, big * 0.90, big * 0.64), 270, 90, fill=col, width=stroke)
        d.line([(big * 0.22, big * 0.82), (big * 0.70, big * 0.82)], fill=col, width=stroke)
        d.arc((big * 0.28, big * 0.08, big * 0.42, big * 0.28), 200, 340, fill=col, width=max(2, stroke - 1))
    elif kind == "buff":
        d.rounded_rectangle((big * 0.22, big * 0.16, big * 0.78, big * 0.84), int(big * 0.12), outline=col, width=stroke)
        d.line([(cx, big * 0.32), (cx, big * 0.68)], fill=col, width=stroke)
        d.line([(big * 0.36, cx), (big * 0.64, cx)], fill=col, width=stroke)
    elif kind == "injury":
        d.line([(big * 0.22, big * 0.78), (big * 0.78, big * 0.22)], fill=col, width=stroke + 1)
        d.line([(big * 0.18, big * 0.48), (big * 0.48, big * 0.18)], fill=col, width=stroke)
        d.line([(big * 0.52, big * 0.82), (big * 0.82, big * 0.52)], fill=col, width=stroke)
    elif kind == "lock":
        d.arc((big * 0.26, big * 0.08, big * 0.74, big * 0.58), 180, 0, fill=col, width=stroke)
        d.rounded_rectangle((big * 0.18, big * 0.42, big * 0.82, big * 0.90), int(big * 0.08), outline=col, width=stroke)
    else:
        d.ellipse((big * 0.2, big * 0.2, big * 0.8, big * 0.8), outline=col, width=stroke)

    return im.resize((size, size), Image.Resampling.LANCZOS)


def paste_icon(base, kind, x, y, size, color, stroke_scale: float = 1.0) -> None:
    blit(base, icon_image(kind, int(round(size)), color, stroke_scale), (x, y))


def bar(base, box, fill_amt, color, ticks=(), empty: bool = False, ghost: float | None = None) -> None:
    x0, y0, x1, y1 = box
    h = y1 - y0
    radius = h / 2
    round_rect(base, box, radius, fill=(255, 255, 255, 32))
    if empty:
        # Hatched rest so a 0 from the mod is not drawn as an empty red need.
        step = max(6, h * 1.15)
        x = x0 + 4
        while x < x1 - 4:
            round_rect(base, (x, y0 + h * 0.28, min(x + step * 0.38, x1 - 4), y1 - h * 0.28), 2, fill=(255, 255, 255, 36))
            x += step
        return
    if ghost is not None and ghost > fill_amt + 0.01:
        gw = max(h, (x1 - x0) * min(1, ghost))
        round_rect(base, (x0, y0, x0 + gw, y1), radius, fill=rgba(color, 90))
    if fill_amt > 0.004:
        fw = max(h, (x1 - x0) * min(1, fill_amt))
        round_rect(base, (x0, y0, x0 + fw, y1), radius, fill=color)
    for t in ticks:
        tx = x0 + (x1 - x0) * t
        round_rect(base, (tx - 1, y0 - 2, tx + 1, y1 + 2), 1, fill=(11, 18, 24, 210))


def chevrons(base, x, y, h, color, count: int = 4) -> None:
    d = ImageDraw.Draw(base)
    gap = h * 0.72
    for i in range(count):
        cx = x + i * gap
        d.line(
            [(cx, y + 1.5), (cx + h * 0.38, y + h / 2), (cx, y + h - 1.5)],
            fill=color,
            width=max(1, int(h * 0.16)),
            joint="curve",
        )


def paint_world(w: int, h: int, blur: float = 1.2) -> Image.Image:
    """Original dusk ridge. Not a game screenshot."""
    im = Image.new("RGBA", (w, h), (20, 16, 14, 255))
    d = ImageDraw.Draw(im)
    horizon = int(h * 0.58)
    # Bands instead of single pixel rows, so the sky does not read as scanlines.
    band = 6
    y = 0
    while y < h:
        if y < horizon:
            t = y / max(1, horizon)
            col = lerp((14, 20, 28), (112, 74, 58), t ** 0.85)
        else:
            t = (y - horizon) / max(1, h - horizon)
            col = lerp((86, 56, 44), (32, 20, 16), t)
        d.rectangle((0, y, w, min(h, y + band)), fill=col + (255,))
        y += band
    # A pale moon, then soft ridges. Shapes are generic, not a copied skybox.
    moon = h * 0.22
    d.ellipse((w * 0.74, h * 0.08, w * 0.74 + moon, h * 0.08 + moon), fill=(210, 206, 196, 255))
    d.ellipse((w * 0.74 + moon * 0.18, h * 0.08 + moon * 0.08, w * 0.74 + moon * 0.95, h * 0.08 + moon * 0.92), fill=(196, 188, 176, 255))
    ridges = [
        [(0, horizon + 8), (w * 0.18, horizon - h * 0.08), (w * 0.34, horizon + 4), (w * 0.5, horizon - h * 0.12),
         (w * 0.68, horizon + 6), (w * 0.84, horizon - h * 0.05), (w, horizon + 10), (w, h), (0, h)],
        [(0, horizon + h * 0.08), (w * 0.22, horizon + h * 0.02), (w * 0.4, horizon + h * 0.1),
         (w * 0.62, horizon - h * 0.01), (w * 0.8, horizon + h * 0.07), (w, horizon + h * 0.04), (w, h), (0, h)],
    ]
    colors = [(62, 42, 36, 255), (48, 32, 28, 255)]
    for pts, col in zip(ridges, colors):
        d.polygon(pts, fill=col)
    d.rectangle((0, int(h * 0.78), w, h), fill=(36, 24, 20, 255))
    if blur > 0:
        im = im.filter(ImageFilter.GaussianBlur(radius=blur))
    # Lower vignette so HUD cards sit on a darker band, the way the game does.
    veil = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    vd = ImageDraw.Draw(veil)
    for i, alpha in enumerate(range(0, 110, 2)):
        y = int(h * 0.45) + i * (h * 0.55) / 55
        vd.line([(0, y), (w, y)], fill=(6, 8, 12, alpha))
    im.alpha_composite(veil)
    return im


def state_color(name: str):
    return {"green": GREEN, "amber": AMBER, "red": RED, "muted": MUT, "gold": GOLD, "blue": BLUE, "cyan": CYAN}[name]


def peak_color(value: float, scale_max: float, warn_at: float, crit_at: float) -> str:
    """Higher is worse. warn_at and crit_at are absolute values on scale_max."""
    if value >= crit_at:
        return "red"
    if value >= warn_at:
        return "amber"
    return "green"


def draw_needs_card(base, x, y, scale: float, spec: dict) -> tuple[float, float]:
    """Grouped needs card. Same panel, radius, and bar as the vitals cards.

    The card is wider than the 330px vitals card so German and French labels
    still clear the value. Returns width, height in pixels.
    """
    rows = spec["rows"]
    s = scale
    width = 440 * s
    pad = 16 * s
    header = 46 * s
    radius = 16 * s
    row_h = 54 * s
    height = header + pad * 0.35
    for row in rows:
        if row.get("waiting"):
            height += row_h + 18 * s
        elif row.get("indicator"):
            height += 40 * s
        else:
            height += row_h
    height += 14 * s
    stripe_col = state_color(spec.get("stripe", "gold"))
    panel(base, (x, y, x + width, y + height), radius)
    stripe(base, x, y, height, stripe_col, s)
    if spec.get("flash"):
        round_rect(
            base,
            (x - 3 * s, y - 3 * s, x + width + 3 * s, y + height + 3 * s),
            radius + 3 * s,
            outline=rgba(RED, 170),
            width=max(2, int(2 * s)),
        )

    title_f = font(13 * s, 600)
    sub_f = font(11 * s, 500)
    draw_text(base, x + 18 * s, y + 10 * s, spec.get("title", "NEEDS"), title_f, GOLD, 1.6 * s)
    draw_text(base, x + 18 * s, y + 26 * s, spec.get("provider", ""), sub_f, MUT, 0.8 * s)
    pill_f = font(10 * s, 700)
    pill_text = spec.get("pill", "")
    if pill_text:
        pw = text_width(pill_text, pill_f, 0.7 * s) + 16 * s
        px = x + width - pad - pw
        py = y + 12 * s
        pcol = state_color(spec.get("pill_color", "green"))
        round_rect(base, (px, py, px + pw, py + 18 * s), 9 * s, fill=rgba(pcol, 36), outline=rgba(pcol, 200), width=1)
        top, ih = ink_height(pill_f, pill_text)
        draw_text(base, px + 8 * s, py + (18 * s - ih) / 2 - top, pill_text, pill_f, pcol, 0.7 * s)

    cy = y + header
    label_f = font(13 * s, 600)
    value_f = font(15 * s, 600)
    wait_f = font(12 * s, 600)
    for row in rows:
        icon = row["icon"]
        isize = 20 * s
        paste_icon(base, icon, x + 16 * s, cy + 2 * s, isize, GOLD if not row.get("waiting") else MUT)
        label_col = MUT if row.get("waiting") else GOLD
        draw_text(base, x + 44 * s, cy, row["label"], label_f, label_col, 1.15 * s)
        if row.get("indicator"):
            # Caffeine is a flag, not a 0-100 need, so it is a pill and not a bar.
            on = row.get("value") not in ("OFF", "")
            pcol = AMBER if on else MUT
            pill_label = row["value"]
            pf = font(11 * s, 700)
            pw = text_width(pill_label, pf, 0.6 * s) + 18 * s
            px = x + width - pad - pw
            round_rect(base, (px, cy + 2 * s, px + pw, cy + 22 * s), 11 * s, fill=rgba(pcol, 36), outline=rgba(pcol, 200), width=1)
            top, ih = ink_height(pf, pill_label)
            draw_text(base, px + 9 * s, cy + (22 * s - ih) / 2 - top + 2 * s, pill_label, pf, pcol, 0.6 * s)
            cy += 40 * s
            continue
        if row.get("waiting"):
            draw_text(base, x + 44 * s, cy + 18 * s, row["value"], wait_f, LAB, 0.4 * s)
            bar(
                base,
                (x + pad, cy + 40 * s, x + width - pad, cy + 48 * s),
                0,
                MUT,
                ticks=row.get("ticks", ()),
                empty=True,
            )
            cy += row_h + 18 * s
            continue
        val_col = state_color(row["tone"]) if row.get("value_tone") else TXT
        extra = row.get("tag")
        right = x + width - pad
        if extra:
            tag_f = font(10 * s, 700)
            tw = text_width(extra, tag_f, 0.5 * s) + 12 * s
            round_rect(
                base,
                (right - tw, cy + 1 * s, right, cy + 16 * s),
                8 * s,
                fill=rgba(RED, 40),
                outline=rgba(RED, 210),
                width=1,
            )
            top, ih = ink_height(tag_f, extra)
            draw_text(base, right - tw + 6 * s, cy + (16 * s - ih) / 2 - top + 1 * s, extra, tag_f, RED, 0.5 * s)
            right -= tw + 8 * s
        draw_text(base, right, cy - 1 * s, row["value"], value_f, val_col, 0.3 * s, align="right")
        bar(
            base,
            (x + pad, cy + 24 * s, x + width - pad, cy + 32 * s),
            row["fill"],
            state_color(row["tone"]),
            ticks=row.get("ticks", ()),
            ghost=row.get("ghost"),
        )
        cy += row_h
    return width, height


def draw_vital(base, x, y, scale, kind: str, label: str, value: str, fill_amt: float, color, extra: str | None = None, chev: bool = False) -> tuple[float, float]:
    """One vitals card, 330 x 58 at scale 1, matching hzBuildVitNew."""
    s = scale
    w, h = 330 * s, 58 * s
    panel(base, (x, y, x + w, y + h), 16 * s)
    paste_icon(base, kind, x + 14 * s, y + 8 * s, 22 * s, GOLD)
    lab_f = font(13 * s, 600)
    draw_text(base, x + 46 * s, y + 8 * s, label, lab_f, GOLD, 1.5 * s)
    val_f = font(16 * s, 600)
    draw_text(base, x + w - 14 * s, y + 6 * s, value, val_f, TXT, 0.4 * s, align="right")
    if extra:
        ex_f = font(13 * s, 600)
        vw = text_width(value, val_f, 0.4 * s)
        draw_text(base, x + w - 22 * s - vw, y + 8 * s, extra, ex_f, GREEN, 0.3 * s, align="right")
    bx0, by0 = x + 14 * s, y + 36 * s
    bx1, by1 = x + w - 14 * s, by0 + 8 * s
    bar(base, (bx0, by0, bx1, by1), fill_amt, color)
    if chev:
        chevrons(base, bx1 - 46 * s, by0, 8 * s, (232, 255, 244, 230))
    return w, h


def draw_buff_card(base, x, y, scale, buffs, afflictions) -> tuple[float, float]:
    s = scale
    w = 440 * s
    head = 40 * s
    line = 28 * s
    sec = 22 * s
    h = head + sec + line * len(buffs) + 10 * s + sec + line * len(afflictions) + 16 * s
    panel(base, (x, y, x + w, y + h), 16 * s)
    stripe(base, x, y, h, GOLD, s)
    title_f = font(13 * s, 600)
    sec_f = font(10 * s, 700)
    name_f = font(12 * s, 600)
    meta_f = font(11 * s, 500)
    draw_text(base, x + 18 * s, y + 8 * s, "EFFECTS", title_f, GOLD, 1.5 * s)
    draw_text(base, x + 18 * s, y + 24 * s, "VANILLA", font(11 * s, 500), MUT, 0.8 * s)
    cy = y + head
    draw_text(base, x + 16 * s, cy, "FOOD AND DRINK", sec_f, CYAN, 1.1 * s)
    rule_y = cy + 16 * s
    round_rect(base, (x + 16 * s, rule_y, x + w - 16 * s, rule_y + 1), 0, fill=rgba(CYAN, 90))
    cy += sec
    for name, effect, time in buffs:
        paste_icon(base, "buff", x + 16 * s, cy + 2 * s, 16 * s, GREEN)
        draw_text(base, x + 40 * s, cy + 1 * s, name, name_f, TXT, 0.5 * s)
        draw_text(base, x + w - 16 * s, cy + 2 * s, time, meta_f, LAB, 0.3 * s, align="right")
        tw = text_width(time, meta_f, 0.3 * s)
        draw_text(base, x + w - 24 * s - tw, cy + 2 * s, effect, meta_f, GREEN, 0.3 * s, align="right")
        cy += line
    cy += 8 * s
    draw_text(base, x + 16 * s, cy, "AFFLICTIONS", sec_f, RED, 1.1 * s)
    rule_y = cy + 16 * s
    round_rect(base, (x + 16 * s, rule_y, x + w - 16 * s, rule_y + 1), 0, fill=rgba(RED, 90))
    cy += sec
    for name, kind, tone in afflictions:
        col = state_color(tone)
        paste_icon(base, "injury", x + 16 * s, cy + 2 * s, 16 * s, col)
        draw_text(base, x + 40 * s, cy + 1 * s, name, name_f, TXT, 0.5 * s)
        draw_text(base, x + w - 16 * s, cy + 2 * s, kind, meta_f, col, 0.6 * s, align="right")
        cy += line
    return w, h


def draw_collapsed(base, x, y, scale) -> tuple[float, float]:
    s = scale
    w, h = 440 * s, 40 * s
    panel(base, (x, y, x + w, y + h), 14 * s, shadow=True)
    stripe(base, x, y, h, MUT, s)
    face = font(12 * s, 600)
    draw_text(base, x + w / 2, y + 10 * s, "NOTHING TO SHOW", face, MUT, 1.2 * s, align="center")
    return w, h


def caption(base, x, y, text, size=16, color=LAB, weight=500, tracking=0.4) -> None:
    draw_text(base, x, y, text, font(size, weight), color, tracking)


def credit(base, x, y, size=14) -> None:
    draw_text(base, x, y, "Horizon UI", font(size, 600), rgba(TXT, 150), 1.2)


def board_background(w, h) -> Image.Image:
    world = paint_world(w, h, blur=0)
    world = world.filter(ImageFilter.GaussianBlur(radius=7))
    dim = Image.new("RGBA", (w, h), (6, 8, 12, 80))
    world.alpha_composite(dim)
    return world


def peak_rows(levels: dict, sleep_waiting: bool) -> list[dict]:
    ticks = (64 / 256, 128 / 256, 192 / 256)
    iticks = (4 / 16, 8 / 16, 12 / 16)
    rows = [
        {
            "icon": "hunger",
            "label": "HUNGER",
            "value": f"{levels['hunger']} / 256",
            "fill": levels["hunger"] / 256,
            "tone": peak_color(levels["hunger"], 256, 128, 192),
            "ticks": ticks,
        },
        {
            "icon": "thirst",
            "label": "THIRST",
            "value": f"{levels['thirst']} / 256",
            "fill": levels["thirst"] / 256,
            "tone": peak_color(levels["thirst"], 256, 128, 192),
            "ticks": ticks,
        },
    ]
    if sleep_waiting:
        rows.append({
            "icon": "sleep",
            "label": "SLEEP",
            "value": "WAITING FOR FIRST REST",
            "waiting": True,
            "ticks": ticks,
        })
    else:
        rows.append({
            "icon": "sleep",
            "label": "SLEEP",
            "value": f"{levels['sleep']} / 256",
            "fill": levels["sleep"] / 256,
            "tone": peak_color(levels["sleep"], 256, 128, 192),
            "ticks": ticks,
        })
    rows.append({
        "icon": "intox",
        "label": "INTOXICATION",
        "value": f"{levels['intox']} / 16",
        "fill": levels["intox"] / 16,
        "tone": peak_color(levels["intox"], 16, 8, 12),
        "ticks": iticks,
    })
    clean_fill = {"CLEAN": 0.92, "DUSTY": 0.48, "FILTHY": 0.16}[levels["clean"]]
    clean_tone = {"CLEAN": "green", "DUSTY": "amber", "FILTHY": "red"}[levels["clean"]]
    rows.append({
        "icon": "clean",
        "label": "CLEANLINESS",
        "value": levels["clean"],
        "fill": clean_fill,
        "tone": clean_tone,
        "ticks": (),
    })
    return rows


def oishii_tone(value: int, warn: int, crit: int) -> str:
    """Higher is better. warn and crit are floors."""
    if value < crit:
        return "red"
    if value < warn:
        return "amber"
    return "green"


def oishii_rows(levels: dict) -> list[dict]:
    spec = (
        ("hunger", "HUNGER", 70, 30),
        ("thirst", "THIRST", 75, 45),
        ("sleep", "REST", 45, 25),
    )
    rows = []
    for key, label, warn, crit in spec:
        value = levels[key]
        tone = oishii_tone(value, warn, crit)
        row = {
            "icon": {"hunger": "hunger", "thirst": "thirst", "sleep": "sleep"}[key],
            "label": label,
            "value": str(value),
            "fill": value / 100,
            "tone": tone,
            "ticks": (crit / 100, warn / 100),
        }
        if value <= 15:
            row["tag"] = "DEADLY"
        rows.append(row)
    caffeine = levels.get("caffeine", "off")
    rows.append({
        "icon": "cup",
        "label": "CAFFEINE",
        "value": "ACTIVE" if caffeine == "on" else "OFF",
        "indicator": True,
        "tone": "amber" if caffeine == "on" else "muted",
    })
    return rows


# Icons + text is wider than a one-line English label needs. The extra width
# is the German and French room: a long label and a long value can share a row.
ICONS_TEXT_W = 480


def draw_icons_text(base, x, y, scale: float, spec: dict) -> tuple[float, float]:
    """Icon, short label, and value or state. No bars.

    Same panel, stripe, and type as the full card. The value takes the state
    color so warning and critical still read without a meter.
    """
    rows = spec["rows"]
    s = scale
    width = ICONS_TEXT_W * s
    pad = 16 * s
    header = 46 * s
    row_h = 40 * s
    radius = 16 * s
    height = header + row_h * len(rows) + 14 * s
    stripe_col = state_color(spec.get("stripe", "gold"))
    panel(base, (x, y, x + width, y + height), radius)
    stripe(base, x, y, height, stripe_col, s)
    if spec.get("flash"):
        round_rect(
            base,
            (x - 3 * s, y - 3 * s, x + width + 3 * s, y + height + 3 * s),
            radius + 3 * s,
            outline=rgba(RED, 170),
            width=max(2, int(2 * s)),
        )
    draw_text(base, x + 18 * s, y + 10 * s, spec.get("title", "NEEDS"), font(13 * s, 600), GOLD, 1.6 * s)
    draw_text(base, x + 18 * s, y + 26 * s, spec.get("provider", ""), font(11 * s, 500), MUT, 0.8 * s)
    pill_text = spec.get("pill", "")
    if pill_text:
        pill_f = font(10 * s, 700)
        pw = text_width(pill_text, pill_f, 0.7 * s) + 16 * s
        px = x + width - pad - pw
        py = y + 12 * s
        pcol = state_color(spec.get("pill_color", "green"))
        round_rect(base, (px, py, px + pw, py + 18 * s), 9 * s, fill=rgba(pcol, 36), outline=rgba(pcol, 200), width=1)
        top, ih = ink_height(pill_f, pill_text)
        draw_text(base, px + 8 * s, py + (18 * s - ih) / 2 - top, pill_text, pill_f, pcol, 0.7 * s)

    label_f = font(13 * s, 600)
    value_f = font(14 * s, 600)
    cy = y + header
    for row in rows:
        waiting = row.get("waiting")
        tone = "muted" if waiting else row.get("tone", "green")
        icon_col = MUT if waiting else state_color(tone)
        isize = 22 * s
        paste_icon(base, row["icon"], x + 16 * s, cy + (row_h - isize) / 2 - 2 * s, isize, icon_col)
        label_top, label_h = ink_height(label_f, row["label"])
        label_y = cy + (row_h - label_h) / 2 - label_top - 2 * s
        draw_text(base, x + 46 * s, label_y, row["label"], label_f, GOLD if not waiting else MUT, 0.8 * s)
        right = x + width - pad
        if row.get("indicator"):
            on = row.get("value") == "ACTIVE"
            pcol = AMBER if on else MUT
            pf = font(11 * s, 700)
            word = row["value"]
            pw = text_width(word, pf, 0.5 * s) + 16 * s
            py = cy + (row_h - 20 * s) / 2
            round_rect(base, (right - pw, py, right, py + 20 * s), 10 * s, fill=rgba(pcol, 36), outline=rgba(pcol, 200), width=1)
            top, ih = ink_height(pf, word)
            draw_text(base, right - pw + 8 * s, py + (20 * s - ih) / 2 - top, word, pf, pcol, 0.5 * s)
        else:
            if row.get("tag"):
                tag_f = font(10 * s, 700)
                tag = row["tag"]
                tw = text_width(tag, tag_f, 0.4 * s) + 12 * s
                py = cy + (row_h - 16 * s) / 2
                round_rect(base, (right - tw, py, right, py + 16 * s), 8 * s, fill=rgba(RED, 40), outline=rgba(RED, 210), width=1)
                top, ih = ink_height(tag_f, tag)
                draw_text(base, right - tw + 6 * s, py + (16 * s - ih) / 2 - top, tag, tag_f, RED, 0.4 * s)
                right -= tw + 8 * s
            val_col = LAB if waiting else state_color(tone)
            val_top, val_h = ink_height(value_f, row["value"])
            draw_text(base, right, cy + (row_h - val_h) / 2 - val_top - 2 * s, row["value"], value_f, val_col, 0.25 * s, align="right")
        cy += row_h
    return width, height


def make_peak() -> Image.Image:
    w, h = 2920, 980
    im = board_background(w, h)
    caption(im, 48, 28, "PEAK PERFORMANCE", 22, TXT, 700, 1.6)
    caption(im, 48, 58, "Normal, warning, and critical. The bar fills as the need gets worse.", 16, LAB, 500, 0.2)
    cards = [
        ("NORMAL", "green", {"hunger": 48, "thirst": 36, "sleep": 0, "intox": 2, "clean": "CLEAN"}, True, "STABLE", False),
        ("WARNING", "amber", {"hunger": 164, "thirst": 40, "sleep": 176, "intox": 9, "clean": "DUSTY"}, False, "WARNING", False),
        ("CRITICAL", "red", {"hunger": 236, "thirst": 214, "sleep": 208, "intox": 14, "clean": "FILTHY"}, False, "CRITICAL", True),
    ]
    x = 48
    for name, tone, levels, waiting, pill_name, flash in cards:
        caption(im, x, 100, name, 15, state_color(tone), 700, 1.4)
        draw_needs_card(im, x, 132, 2, {
            "provider": "PEAK PERFORMANCE",
            "pill": pill_name,
            "pill_color": tone,
            "stripe": "gold" if tone == "green" else tone,
            "flash": flash,
            "rows": peak_rows(levels, waiting),
        })
        x += 440 * 2 + 36
    caption(im, 48, 920, "Ticks at 64, 128, and 192 (intoxication at 4, 8, and 12). Sleep stays on Waiting for first rest while the mod still reads 0.", 15, LAB, 500, 0.15)
    credit(im, 48, 948, 16)
    return im


def make_oishii() -> Image.Image:
    w, h = 2920, 900
    im = board_background(w, h)
    caption(im, 48, 28, "oishii", 22, TXT, 700, 1.4)
    caption(im, 48, 58, "Normal, warning, and critical, plus caffeine. The bar is how much is left.", 16, LAB, 500, 0.2)
    cards = [
        ("NORMAL", "green", {"hunger": 88, "thirst": 84, "sleep": 72, "caffeine": "off"}, "STABLE", False),
        ("WARNING", "amber", {"hunger": 52, "thirst": 58, "sleep": 34, "caffeine": "on"}, "WARNING", False),
        ("CRITICAL", "red", {"hunger": 12, "thirst": 22, "sleep": 16, "caffeine": "on"}, "CRITICAL", True),
    ]
    x = 48
    for name, tone, levels, pill_name, flash in cards:
        caption(im, x, 100, name, 15, state_color(tone), 700, 1.4)
        draw_needs_card(im, x, 132, 2, {
            "provider": "oishii",
            "pill": pill_name,
            "pill_color": tone,
            "stripe": "gold" if tone == "green" else tone,
            "flash": flash,
            "rows": oishii_rows(levels),
        })
        x += 440 * 2 + 36
    caption(im, 48, 848, "Warning / critical: hunger 70 / 30, thirst 75 / 45, rest 45 / 25. Deadly is 15 and under. Caffeine is an indicator, not a need.", 15, LAB, 500, 0.15)
    credit(im, 48, 874, 16)
    return im


def _style_spec(provider: str, tone: str, levels: dict, waiting: bool, pill_name: str, flash: bool, kind: str) -> dict:
    rows = peak_rows(levels, waiting) if kind == "peak" else oishii_rows(levels)
    return {
        "provider": provider,
        "pill": pill_name,
        "pill_color": tone,
        "stripe": "gold" if tone == "green" else tone,
        "flash": flash,
        "rows": rows,
    }


def make_icons_text() -> Image.Image:
    """List style: the card rows with an icon, label, and value, and no bars."""
    w, h = 3000, 1560
    im = board_background(w, h)
    caption(im, 48, 28, "LIST", 22, TXT, 700, 1.6)
    caption(im, 48, 58, "Optional card style. Icon, short label, and value or state, with no bars and no rings.", 16, LAB, 500, 0.2)
    groups = [
        ("PEAK PERFORMANCE", "peak", [
            ("NORMAL", "green", {"hunger": 48, "thirst": 36, "sleep": 0, "intox": 2, "clean": "CLEAN"}, True, "STABLE", False),
            ("WARNING", "amber", {"hunger": 164, "thirst": 40, "sleep": 176, "intox": 9, "clean": "DUSTY"}, False, "WARNING", False),
            ("CRITICAL", "red", {"hunger": 236, "thirst": 214, "sleep": 208, "intox": 14, "clean": "FILTHY"}, False, "CRITICAL", True),
        ]),
        ("oishii", "oishii", [
            ("NORMAL", "green", {"hunger": 88, "thirst": 84, "sleep": 72, "caffeine": "off"}, False, "STABLE", False),
            ("WARNING", "amber", {"hunger": 52, "thirst": 58, "sleep": 34, "caffeine": "on"}, False, "WARNING", False),
            ("CRITICAL", "red", {"hunger": 12, "thirst": 22, "sleep": 16, "caffeine": "on"}, False, "CRITICAL", True),
        ]),
    ]
    y = 108
    for title, kind, cards in groups:
        caption(im, 48, y, title, 15, CYAN, 700, 1.3)
        y += 32
        x = 48
        card_h = 0
        for name, tone, levels, waiting, pill_name, flash in cards:
            caption(im, x, y, name, 14, state_color(tone), 700, 1.3)
            _cw, ch = draw_icons_text(im, x, y + 26, 2, _style_spec(
                "PEAK PERFORMANCE" if kind == "peak" else "oishii", tone, levels, waiting, pill_name, flash, kind,
            ))
            card_h = max(card_h, ch)
            x += ICONS_TEXT_W * 2 + 32
        y += 26 + card_h + 28
    caption(im, 48, y, "Sleep still says Waiting for first rest. oishii marks Deadly at 15 and under. Caffeine stays an Off or Active pill.", 15, LAB, 500, 0.15)
    credit(im, 48, y + 26, 16)
    return im.crop((0, 0, w, int(y + 64)))


def make_vanilla() -> Image.Image:
    w, h = 2200, 820
    im = board_background(w, h)
    caption(im, 48, 28, "VANILLA", 22, TXT, 700, 1.6)
    caption(im, 48, 58, "No hunger, thirst, or sleep. Food and drink buffs keep their remaining time. Injuries and infections stay on the same card.", 16, LAB, 500, 0.2)
    caption(im, 48, 108, "BUFFS AND AFFLICTIONS", 15, GREEN, 700, 1.2)
    draw_buff_card(
        im, 48, 140, 2,
        [("ALIEN TEA", "+10% O2", "4:12"), ("CHUNKS", "+15% DMG", "12:40"), ("BEER", "+5 CARRY", "6:05")],
        [("LACERATION", "INJURY", "red"), ("INFECTION", "INFECTION", "red")],
    )
    caption(im, 1040, 108, "COLLAPSED", 15, LAB, 700, 1.2)
    draw_collapsed(im, 1040, 140, 2)
    caption(im, 1040, 250, "One line when you want the slot kept, with nothing active.", 15, MUT, 500, 0.15)
    caption(im, 1040, 340, "HIDDEN", 15, LAB, 700, 1.2)
    # Dashed placeholder is an annotation, not a HUD element.
    dash = ImageDraw.Draw(im)
    x0, y0, x1, y1 = 1040, 380, 1040 + 880, 380 + 220
    for x in range(x0, x1, 18):
        dash.line([(x, y0), (min(x + 8, x1), y0)], fill=(150, 166, 174, 140), width=2)
        dash.line([(x, y1), (min(x + 8, x1), y1)], fill=(150, 166, 174, 140), width=2)
    for y in range(y0, y1, 18):
        dash.line([(x0, y), (x0, min(y + 8, y1))], fill=(150, 166, 174, 140), width=2)
        dash.line([(x1, y), (x1, min(y + 8, y1))], fill=(150, 166, 174, 140), width=2)
    caption(im, 1080, 470, "Nothing is drawn.", 20, TXT, 600, 0.3)
    caption(im, 1080, 504, "The card hides when no buff or affliction is active.", 15, MUT, 500, 0.15)
    caption(im, 48, 760, "Collapsed and hidden are the two empty behaviors. Pick one in Settings. They are not both on screen at once.", 15, LAB, 500, 0.15)
    credit(im, 48, 788, 16)
    return im


# Compact bar stays in the 40px vitals-row family. The icon is the same glyph
# as the ring, drawn large enough that the fork, flask, and cup still read.
COMPACT_ICON = 18
COMPACT_LETTERS = {
    "HUNGER": "H",
    "THIRST": "T",
    "SLEEP": "S",
    "REST": "R",
    "INTOXICATION": "I",
    "CLEANLINESS": "C",
    "CAFFEINE": "C",
}


def compact_parts(rows: list[dict]) -> list[dict]:
    """One segment per need. Fill uses the same fraction as the card bar."""
    parts = []
    for row in rows:
        waiting = bool(row.get("waiting"))
        if waiting:
            fill, empty = 0.0, True
            muted = True
            tone = "muted"
        elif row.get("indicator"):
            active = row.get("value") == "ACTIVE"
            fill, empty = (1.0 if active else 0.0), False
            muted = not active
            tone = "amber" if active else "muted"
        else:
            fill, empty = float(row.get("fill", 0)), False
            muted = False
            tone = row.get("tone", "green")
        parts.append({
            "icon": row["icon"],
            "letter": COMPACT_LETTERS[row["label"]],
            "fill": fill,
            "tone": tone,
            "empty": empty,
            "muted": muted,
        })
    return parts


def compact_strip(base, x, y, scale, parts, variant: str = "icon") -> tuple[float, float]:
    """Compact bar. The icon leads each segment.

    variant "icon" is A: the icon replaces the letter.
    variant "letter" is B: the icon plus the English initial.
    The bar stays under that mark, in the state color. A waiting sleep is hatched.
    """
    s = scale
    icon_px = max(14, round(COMPACT_ICON * s))
    bar_h = max(6, round(7 * s))
    gap = 4 * s
    seg_gap = 12 * s
    pad_x = 12 * s
    pad_y = 6 * s
    lab_f = font(max(9, round(11 * s)), 700)
    letter_track = 0.35 * s
    widths = []
    for part in parts:
        mark = icon_px
        if variant == "letter":
            mark += gap + text_width(part["letter"], lab_f, letter_track)
        widths.append(max(mark, 40 * s))
    height = pad_y * 2 + icon_px + gap + bar_h
    width = pad_x * 2 + sum(widths) + seg_gap * (len(parts) - 1)
    panel(base, (x, y, x + width, y + height), 14 * s)
    cursor = x + pad_x
    for part, seg_w in zip(parts, widths):
        col = MUT if part["muted"] else GOLD
        paste_icon(base, part["icon"], cursor, y + pad_y, icon_px, col, stroke_scale=1.45)
        if variant == "letter":
            top, ih = ink_height(lab_f, part["letter"])
            letter_x = cursor + icon_px + gap
            letter_y = y + pad_y + (icon_px - ih) / 2 - top
            draw_text(base, letter_x, letter_y, part["letter"], lab_f, col, letter_track)
        bar(
            base,
            (cursor, y + pad_y + icon_px + gap, cursor + seg_w, y + pad_y + icon_px + gap + bar_h),
            part["fill"],
            state_color(part["tone"]),
            empty=part["empty"],
        )
        cursor += seg_w + seg_gap
    return width, height


# Ring diameter at 1x HUD size. Icons only and Icons + text share this disc.
RING_D = 46

# Column width uses these so a longer German or French label still fits under the ring.
RING_LABEL_ROOM = {
    "HUNGER": ("HUNGER", "FAIM"),
    "THIRST": ("THIRST", "DURST", "SOIF"),
    "SLEEP": ("SLEEP", "SCHLAF", "SOMMEIL"),
    "REST": ("REST", "ERHOLUNG", "REPOS"),
    "INTOXICATION": ("INTOXICATION", "INTOXIKATION", "BETRUNKENHEIT"),
    "CLEANLINESS": ("CLEANLINESS", "SAUBERKEIT", "PROPRETÉ"),
    "CAFFEINE": ("CAFFEINE", "KOFFEIN", "CAFÉINE"),
}


def _polar(cx: float, cy: float, radius: float, deg: float) -> tuple[float, float]:
    """PIL arc angle: 0 is 3 o'clock, clockwise, on a y-down canvas."""
    rad = math.radians(deg)
    return cx + math.cos(rad) * radius, cy + math.sin(rad) * radius


def _ring_fill(row: dict) -> float | None:
    """Fraction of the ring, or None when the mod has no reading yet.

    Peak Performance hunger, thirst, and sleep use 0..256. Intoxication uses
    0..16. oishii uses 0..100 and the ring is how much is left. Cleanliness
    and caffeine are states, so the ring is empty or complete rather than a
    fake percentage.
    """
    if row.get("waiting"):
        return None
    if row.get("indicator"):
        return 1.0 if row.get("value") == "ACTIVE" else 0.0
    if row.get("label") == "CLEANLINESS":
        return 1.0
    return float(row.get("fill", 0))


def compose_ring(diameter: float, row: dict) -> Image.Image:
    """Circular need icon. The ring is the meter and fills clockwise from the top.

    The empty part of the ring stays dim. A waiting sleep is a dashed ring so
    a 0 from the mod is not drawn as an empty need. Deadly adds a red pip.
    """
    ss = 4
    size = max(8, int(round(diameter)))
    canvas = size * ss
    im = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    draw = ImageDraw.Draw(im)
    stroke = max(ss * 3, int(round(diameter * 0.13 * ss)))
    margin = stroke / 2 + ss
    box = (margin, margin, canvas - margin, canvas - margin)
    track = (150, 166, 174, 115)
    waiting = bool(row.get("waiting"))
    fill = _ring_fill(row)
    tone = "muted" if waiting else row.get("tone", "green")
    color = state_color(tone)
    if waiting:
        for start in range(0, 360, 24):
            draw.arc(box, start - 90, start - 80, fill=track, width=stroke)
    else:
        draw.ellipse(box, outline=track, width=stroke)
        amount = 0.0 if fill is None else max(0.0, min(1.0, fill))
        if amount > 0.004:
            sweep = 360.0 if amount >= 0.995 else max(10.0, amount * 360.0)
            start = -90.0
            end = start + sweep
            draw.arc(box, start, end, fill=color, width=stroke)
            if sweep < 350:
                radius = (box[2] - box[0]) / 2
                cap = stroke / 2 - 0.5
                for ang in (start, end):
                    px, py = _polar(canvas / 2, canvas / 2, radius, ang)
                    draw.ellipse((px - cap, py - cap, px + cap, py + cap), fill=color)
    inner = margin + stroke / 2 + ss * 0.8
    draw.ellipse((inner, inner, canvas - inner, canvas - inner), fill=(6, 10, 14, 238))
    out = im.resize((size, size), Image.Resampling.LANCZOS)
    icon_px = max(8, int(round(diameter * 0.40)))
    icon_col = MUT if waiting or (row.get("indicator") and fill == 0) else GOLD
    paste_icon(out, row["icon"], (size - icon_px) / 2, (size - icon_px) / 2 - diameter * 0.02, icon_px, icon_col)
    if row.get("tag") == "DEADLY":
        pip = max(7, int(round(diameter * 0.24)))
        badge = Image.new("RGBA", (pip, pip), (0, 0, 0, 0))
        ImageDraw.Draw(badge).ellipse((1, 1, pip - 2, pip - 2), fill=RED)
        blit(out, badge, (size - pip + 1, size - pip + 1))
    return out


def _wrap_words(text: str, face, max_w: float, tracking: float) -> list[str]:
    words = text.split()
    if not words:
        return [text]
    lines: list[str] = []
    current = words[0]
    for word in words[1:]:
        trial = current + " " + word
        if text_width(trial, face, tracking) <= max_w:
            current = trial
        else:
            lines.append(current)
            current = word
    lines.append(current)
    return lines


def _ring_col_width(row: dict, scale: float) -> float:
    """Wide enough for the ring, the value, and a longer German or French label."""
    s = scale
    label_f = font(max(8, round(11 * s)), 600)
    value_f = font(max(8, round(12 * s)), 600)
    label_track = 0.3 * s
    value_track = 0.12 * s
    names = RING_LABEL_ROOM.get(row["label"], (row["label"],))
    width = max(text_width(name, label_f, label_track) for name in names)
    if row.get("waiting"):
        chunks = ("WAITING", "FOR FIRST", "WARTET AUF", "ERSTE RUHE", "EN ATTENTE", "DU PREMIER", "REPOS")
        width = max(width, max(text_width(chunk, value_f, value_track) for chunk in chunks))
    else:
        width = max(width, text_width(str(row.get("value", "")), value_f, value_track))
        if row.get("tag"):
            width = max(width, text_width(row["tag"], font(max(8, round(10 * s)), 700), 0.25 * s))
    return max(RING_D * s, width)


def draw_ring_strip(base, x, y, scale: float, rows: list[dict], with_text: bool) -> tuple[float, float]:
    """Icons only, or the same rings with a short label and value under each one.

    Text sits under the icon. A row of five beside-labels is wider than the
    vitals cluster at HUD size, and the label still has room to wrap.
    """
    s = scale
    cols = [_ring_col_width(row, s) for row in rows] if with_text else [RING_D * s for _ in rows]
    gap = (14 if with_text else 12) * s
    pad_x = 14 * s
    pad_y = 12 * s
    diameter = RING_D * s
    label_f = font(max(8, round(11 * s)), 600)
    value_f = font(max(8, round(12 * s)), 600)
    tag_f = font(max(8, round(10 * s)), 700)
    label_track = 0.3 * s
    value_track = 0.12 * s
    _, label_h = ink_height(label_f, "Hg")
    _, value_h = ink_height(value_f, "Hg")
    wrapped: list[list[str]] = []
    text_h = 0.0
    if with_text:
        deepest = 1
        for row, col_w in zip(rows, cols):
            lines = _wrap_words(str(row.get("value", "")), value_f, col_w, value_track)
            if row.get("tag"):
                lines.append(row["tag"])
            wrapped.append(lines)
            deepest = max(deepest, len(lines))
        text_h = 8 * s + label_h + 4 * s + deepest * (value_h + 2 * s)
    width = pad_x * 2 + sum(cols) + gap * (len(rows) - 1)
    height = pad_y * 2 + diameter + text_h
    panel(base, (x, y, x + width, y + height), 16 * s)
    cursor = x + pad_x
    for index, row in enumerate(rows):
        col_w = cols[index]
        glyph = compose_ring(diameter, row)
        blit(base, glyph, (cursor + (col_w - diameter) / 2, y + pad_y))
        if with_text:
            tone = "muted" if row.get("waiting") else row.get("tone", "green")
            label_col = MUT if row.get("waiting") else GOLD
            cx = cursor + col_w / 2
            label_y = y + pad_y + diameter + 8 * s
            draw_text(base, cx, label_y, row["label"], label_f, label_col, label_track, align="center")
            line_y = label_y + label_h + 4 * s
            for line_index, line in enumerate(wrapped[index]):
                is_tag = bool(row.get("tag")) and line_index == len(wrapped[index]) - 1
                face = tag_f if is_tag else value_f
                col = RED if is_tag else (LAB if row.get("waiting") else state_color(tone))
                draw_text(base, cx, line_y, line, face, col, 0.25 * s if is_tag else value_track, align="center")
                line_y += value_h + 2 * s
        cursor += col_w + gap
    return width, height


def cluster(base, ox, oy, scale, mode: str) -> None:
    """Vitals plus the needs card in one of the three placements."""
    s = scale
    vw, vh = draw_vital(base, ox, oy, s, "heart", "HEALTH", "482 / 580", 482 / 580, GREEN, "+33%", True)
    draw_vital(base, ox, oy + (58 + 8) * s, s, "o2", "OXYGEN", "100%", 1, BLUE)
    levels = {"hunger": 164, "thirst": 40, "sleep": 0, "intox": 2, "clean": "CLEAN"}
    spec = {
        "provider": "PEAK PERFORMANCE",
        "pill": "WARNING",
        "pill_color": "amber",
        "stripe": "amber",
        "rows": peak_rows(levels, True),
    }
    if mode == "below":
        draw_needs_card(base, ox, oy + (58 + 8) * 2 * s + 10 * s, s, spec)
    elif mode == "right":
        draw_needs_card(base, ox + vw + 12 * s, oy, s, spec)
    else:
        compact_strip(
            base,
            ox + vw + 12 * s,
            oy + (58 + 8) * s,
            s,
            compact_parts(spec["rows"]),
            variant="icon",
        )


def _sample_states():
    """Normal, warning, and critical readings used by the ring sheet."""
    return {
        "peak": [
            ("NORMAL", "green", {"hunger": 48, "thirst": 36, "sleep": 0, "intox": 2, "clean": "CLEAN"}, True),
            ("WARNING", "amber", {"hunger": 164, "thirst": 40, "sleep": 176, "intox": 9, "clean": "DUSTY"}, False),
            ("CRITICAL", "red", {"hunger": 236, "thirst": 214, "sleep": 208, "intox": 14, "clean": "FILTHY"}, False),
        ],
        "oishii": [
            ("NORMAL", "green", {"hunger": 88, "thirst": 84, "sleep": 72, "caffeine": "off"}, False),
            ("WARNING", "amber", {"hunger": 52, "thirst": 58, "sleep": 34, "caffeine": "on"}, False),
            ("CRITICAL", "red", {"hunger": 12, "thirst": 22, "sleep": 16, "caffeine": "on"}, False),
        ],
    }


def make_rings() -> Image.Image:
    """Icons only and Icons + text, for both providers and all three states."""
    scale = 2
    states = _sample_states()
    scratch = Image.new("RGBA", (2400, 800), (0, 0, 0, 0))
    measured = []
    for kind in ("peak", "oishii"):
        for name, _tone, levels, waiting in states[kind]:
            rows = peak_rows(levels, waiting) if kind == "peak" else oishii_rows(levels)
            measured.append(draw_ring_strip(scratch, 0, 0, scale, rows, False)[0])
            measured.append(draw_ring_strip(scratch, 0, 0, scale, rows, True)[0])
    gap = 28
    margin = 48
    # Three states side by side. Icons + text is the wider of the two.
    block = max(measured) 
    canvas_w = int(margin * 2 + block * 3 + gap * 2)
    # Two providers x two styles, plus captions. Height is filled after layout.
    im = board_background(max(canvas_w, 2800), 2200)
    caption(im, margin, 28, "RING ICONS", 22, TXT, 700, 1.6)
    caption(im, margin, 58, "The ring is the meter. It fills clockwise from the top, in the state color. The rest of the ring stays dim.", 16, LAB, 500, 0.2)
    y = 104
    for style_name, with_text, blurb in (
        ("ICONS ONLY", False, "Each need is the ring icon. No label."),
        ("ICONS + TEXT", True, "The same rings, with a short label and the value under each icon."),
    ):
        caption(im, margin, y, style_name, 16, CYAN, 700, 1.2)
        caption(im, margin + 220, y + 2, blurb, 14, MUT, 500, 0.15)
        y += 32
        for provider, kind in (("PEAK PERFORMANCE", "peak"), ("oishii", "oishii")):
            caption(im, margin, y, provider, 14, LAB, 700, 1.0)
            y += 26
            x = margin
            row_h = 0
            for name, tone, levels, waiting in states[kind]:
                rows = peak_rows(levels, waiting) if kind == "peak" else oishii_rows(levels)
                caption(im, x, y, name, 13, state_color(tone), 700, 1.1)
                _w, h = draw_ring_strip(im, x, y + 22, scale, rows, with_text)
                row_h = max(row_h, h)
                x += block + gap
            y += 22 + row_h + 22
        y += 8
    caption(im, margin, y, "Peak Performance fills by 256 (intoxication by 16). oishii fills by 100, and that ring is how much is left. Sleep waiting is the dashed ring. Deadly is 15 and under. Caffeine and cleanliness are full or empty, because they are states.", 15, LAB, 500, 0.12)
    credit(im, margin, y + 26, 16)
    return im.crop((0, 0, im.width, int(y + 64)))


def make_compact() -> Image.Image:
    """The five display styles, side by side, on one Peak Performance reading."""
    scale = 1.12
    levels = {"hunger": 164, "thirst": 40, "sleep": 0, "intox": 2, "clean": "CLEAN"}
    spec = _style_spec("PEAK PERFORMANCE", "amber", levels, True, "WARNING", False, "peak")
    rows = spec["rows"]
    parts_bar = compact_parts(rows)
    scratch = Image.new("RGBA", (2200, 1000), (0, 0, 0, 0))
    drawers = [
        ("FULL CARD", lambda b, x, y: draw_needs_card(b, x, y, scale, spec)),
        ("LIST", lambda b, x, y: draw_icons_text(b, x, y, scale, spec)),
        ("ICONS + TEXT", lambda b, x, y: draw_ring_strip(b, x, y, scale, rows, True)),
        ("ICONS ONLY", lambda b, x, y: draw_ring_strip(b, x, y, scale, rows, False)),
        ("COMPACT BAR", lambda b, x, y: compact_strip(b, x, y, scale, parts_bar, variant="icon")),
    ]
    sizes = [draw(scratch, 0, 0) for _label, draw in drawers]
    gap = 24
    margin = 40
    content_w = sum(w for w, _h in sizes) + gap * (len(sizes) - 1)
    canvas_w = max(2560, int(content_w + margin * 2))
    top = 118
    canvas_h = int(top + 28 + max(h for _w, h in sizes) + 86)
    im = Image.new("RGBA", (canvas_w, canvas_h), (7, 14, 20, 255))
    grad = ImageDraw.Draw(im)
    for y in range(canvas_h):
        col = lerp((6, 12, 18), (10, 22, 30), y / canvas_h)
        grad.line([(0, y), (canvas_w, y)], fill=col + (255,))
    caption(im, margin, 32, "NEEDS  ·  FIVE DISPLAY STYLES", 26, TXT, 700, 1.4)
    caption(im, margin, 72, "Same Peak Performance reading in each style. Full card is the default.", 16, LAB, 500, 0.2)
    x = (canvas_w - content_w) / 2
    for (label, draw), (sw, _sh) in zip(drawers, sizes):
        caption(im, x, top, label, 14, CYAN, 700, 1.2)
        draw(im, x, top + 26)
        x += sw + gap
    caption(im, margin, canvas_h - 58, "List is the card with no bars. Icons + text uses the same rings as Icons only, with the label and value under each icon.", 15, LAB, 500, 0.15)
    caption(im, margin, canvas_h - 36, "Sleep is waiting for the first rest, so that ring is dashed and its compact bar stays empty. Compact bar uses the icon, with no letter.", 15, LAB, 500, 0.15)
    credit(im, canvas_w - 180, canvas_h - 28, 16)
    return im


def make_compact_icons() -> Image.Image:
    """Icon-led compact bars at HUD size and at 2x, for both providers and all three states."""
    states = _sample_states()
    margin = 48
    # Measure both scales so the two variants can sit side by side without overlap.
    scratch = Image.new("RGBA", (1600, 400), (0, 0, 0, 0))
    measured = {1: [0.0, 0.0], 2: [0.0, 0.0]}
    for kind in ("peak", "oishii"):
        for _name, _tone, levels, waiting in states[kind]:
            rows = peak_rows(levels, waiting) if kind == "peak" else oishii_rows(levels)
            parts = compact_parts(rows)
            for scale in (1, 2):
                for index, variant in enumerate(("icon", "letter")):
                    measured[scale][index] = max(measured[scale][index], compact_strip(scratch, 0, 0, scale, parts, variant)[0])
    label_w = 168
    gap = 36
    canvas_w = int(margin * 2 + label_w + gap + measured[2][0] + gap + measured[2][1])
    im = Image.new("RGBA", (canvas_w, 1600), (7, 14, 20, 255))
    grad = ImageDraw.Draw(im)
    for y in range(im.height):
        col = lerp((6, 12, 18), (10, 22, 30), y / im.height)
        grad.line([(0, y), (im.width, y)], fill=col + (255,))
    caption(im, margin, 28, "COMPACT BAR", 22, TXT, 700, 1.4)
    caption(im, margin, 58, "A need icon leads each segment. A replaces the letter. B keeps the letter beside the icon. A is the compact bar used with the other styles.", 16, LAB, 500, 0.15)
    y = 104
    for scale_name, scale in (("HUD SIZE", 1), ("2×", 2)):
        caption(im, margin, y, scale_name, 16, CYAN, 700, 1.2)
        y += 28
        ax = margin + label_w
        bx = ax + measured[scale][0] + gap
        caption(im, ax, y, "A  ·  ICON ONLY", 13, GOLD, 700, 0.8)
        caption(im, bx, y, "B  ·  ICON + LETTER", 13, GOLD, 700, 0.8)
        y += 24
        for provider, kind in (("PEAK PERFORMANCE", "peak"), ("oishii", "oishii")):
            caption(im, margin, y, provider, 13, LAB, 700, 0.8)
            y += 22
            for name, tone, levels, waiting in states[kind]:
                rows = peak_rows(levels, waiting) if kind == "peak" else oishii_rows(levels)
                parts = compact_parts(rows)
                caption(im, margin, y + 8 * scale, name, 12, state_color(tone), 700, 0.8)
                _wa, ha = compact_strip(im, ax, y, scale, parts, "icon")
                _wb, hb = compact_strip(im, bx, y, scale, parts, "letter")
                y += max(ha, hb) + (14 if scale == 1 else 18)
            y += 8
        y += 10
    caption(im, margin, y, "Sleep waiting for the first rest keeps a muted icon and an empty bar. oishii caffeine is a full bar when active and an empty bar when off.", 15, LAB, 500, 0.12)
    credit(im, margin, y + 26, 16)
    return im.crop((0, 0, im.width, int(y + 64)))


def make_context() -> Image.Image:
    w, h = 2560, 1440
    im = paint_world(w, h, blur=8)
    # Compass, the same 420 x 36 pill the HUD uses, in the gold accent of these cards.
    cw, ch = 420, 36
    cx = (w - cw) / 2
    panel(im, (cx, 28, cx + cw, 28 + ch), 16)
    face = font(14, 600)
    letters = [("NW", MUT), ("N", GOLD), ("NE", LAB), ("E", MUT)]
    gap = 36
    total = sum(text_width(t, face, 1.2) for t, _ in letters) + gap * (len(letters) - 1)
    pen = cx + (cw - total) / 2
    for text, col in letters:
        draw_text(im, pen, 36, text, face, col, 1.2)
        pen += text_width(text, face, 1.2) + gap
    round_rect(im, (cx + cw / 2 - 22, 28 + ch - 3, cx + cw / 2 + 22, 28 + ch - 1), 1, fill=rgba(GOLD, 220))

    # Crosshair, kept quiet so it does not read as the scanner.
    hx, hy = w / 2, h / 2 - 40
    d = ImageDraw.Draw(im)
    d.ellipse((hx - 7, hy - 7, hx + 7, hy + 7), outline=(242, 247, 249, 160), width=1)
    d.ellipse((hx - 1, hy - 1, hx + 1, hy + 1), fill=(242, 247, 249, 200))

    # A generic objective card. No character name.
    qw, qh = 280, 72
    qx, qy = w - qw - 40, 88
    panel(im, (qx, qy, qx + qw, qy + qh), 16)
    stripe(im, qx, qy, qh, GOLD, 1)
    draw_text(im, qx + 16, qy + 12, "OBJECTIVE", font(11, 700), GOLD, 1.2)
    draw_text(im, qx + 16, qy + 32, "Survey the ridge", font(15, 600), TXT, 0.2)
    draw_text(im, qx + qw - 14, qy + 36, "0.4 km", font(12, 500), MUT, 0.3, align="right")

    # Vitals cluster, bottom left, with the needs card to its right.
    ox, oy = 40, h - 40 - (58 + 8 + 58)
    draw_vital(im, ox, oy, 1, "heart", "HEALTH", "482 / 580", 482 / 580, GREEN, "+33%", True)
    draw_vital(im, ox, oy + 66, 1, "o2", "OXYGEN", "100%", 1, BLUE)
    spec = {
        "provider": "PEAK PERFORMANCE",
        "pill": "WARNING",
        "pill_color": "amber",
        "stripe": "amber",
        "rows": peak_rows({"hunger": 164, "thirst": 40, "sleep": 0, "intox": 2, "clean": "CLEAN"}, True),
    }
    # Measure on a scratch image so the real frame is not drawn twice.
    scratch = Image.new("RGBA", (700, 700), (0, 0, 0, 0))
    _nw, nh = draw_needs_card(scratch, 0, 0, 1, spec)
    ny = oy + 66 + 58 - nh
    draw_needs_card(im, ox + 330 + 14, ny, 1, spec)
    credit(im, w - 160, h - 36, 14)
    return im


# --- Settings 2.0 shell -------------------------------------------------------

def keycap(base, x, y, text, h=22) -> float:
    face = font(11, 700)
    tw = text_width(text, face, 0.4)
    w = max(h + 6, tw + 14)
    round_rect(base, (x, y, x + w, y + h), 5, fill=(8, 18, 22, 255), outline=rgba(CYAN, 200), width=1)
    top, ih = ink_height(face, text)
    draw_text(base, x + (w - tw) / 2, y + (h - ih) / 2 - top, text, face, CYAN, 0.4)
    return w


def toggle(base, right, cy, on: bool, enabled: bool = True) -> None:
    """38 x 18 switch, label to its left. Matches hzSetSwitch, drawn a little larger for the mock."""
    w, h = 46, 24
    x = right - w
    y = cy - h / 2
    if not enabled:
        round_rect(base, (x, y, x + w, y + h), h / 2, fill=(40, 48, 54, 255))
        round_rect(base, (x + 3, y + 3, x + 21, y + h - 3), (h - 6) / 2, fill=(170, 180, 186, 255))
        return
    track = rgba(CYAN, 220) if on else (70, 84, 94, 255)
    round_rect(base, (x, y, x + w, y + h), h / 2, fill=track)
    knob_x = x + w - 21 if on else x + 3
    round_rect(base, (knob_x, y + 3, knob_x + 18, y + h - 3), 9, fill=(11, 18, 24, 255) if on else (230, 236, 240, 255))
    word = "ON" if on else "OFF"
    face = font(12, 700)
    col = CYAN if on else MUT
    draw_text(base, x - 8, y + 3, word, face, col, 0.8, align="right")


# English labels on the mock. The box is sized for the longer German and French
# names as well (Symbole und Text, Icônes et texte, Kompakter Balken).
STYLE_OPTIONS = ["FULL CARD", "LIST", "ICONS + TEXT", "ICONS ONLY", "COMPACT BAR"]
STYLE_OPTION_ROOM = ["SYMBOLE UND TEXT", "ICÔNES ET TEXTE", "KOMPAKTER BALKEN", "CARTE COMPLÈTE", "NUR SYMBOLE", "LISTE"]


def style_menu_width() -> int:
    face = font(12, 600)
    widest = max(text_width(name, face, 0.4) for name in STYLE_OPTIONS + STYLE_OPTION_ROOM)
    return int(max(188, widest + 36))


def _style_dropdown(base, right, cy, open_menu: bool = False) -> None:
    """Closed style box. The open list is drawn later so rows underneath do not cover it."""
    dropdown(base, right, cy, "FULL CARD", style_menu_width(), True)


def draw_style_menu(base, right, cy) -> None:
    """Open Display Style list: Full card, List, Icons + text, Icons only, Compact bar."""
    width = style_menu_width()
    face = font(12, 600)
    item_h = 28
    x = right - width
    top = cy + 20
    menu_h = 8 + item_h * len(STYLE_OPTIONS)
    for i, alpha in enumerate((36, 24, 16)):
        round_rect(base, (x - i, top + 3 + i, x + width + i, top + menu_h + 6 + i * 2), 8, fill=(0, 0, 0, alpha))
    round_rect(base, (x, top, x + width, top + menu_h), 6, fill=(8, 14, 18, 250), outline=rgba(CYAN, 200), width=1)
    for i, name in enumerate(STYLE_OPTIONS):
        iy = top + 4 + i * item_h
        selected = name == "FULL CARD"
        if selected:
            round_rect(base, (x + 4, iy, x + width - 4, iy + item_h - 2), 4, fill=rgba(CYAN, 36))
        top_ink, ih = ink_height(face, name)
        draw_text(base, x + 12, iy + (item_h - 2 - ih) / 2 - top_ink, name, face, CYAN if selected else TXT, 0.4)


def dropdown(base, right, cy, text, width=176, enabled=True) -> None:
    h = 30
    x = right - width
    y = cy - h / 2
    border = rgba(CYAN, 180) if enabled else rgba(MUT, 80)
    fill = (8, 16, 22, 255) if enabled else (16, 22, 26, 255)
    round_rect(base, (x, y, x + width, y + h), 6, fill=fill, outline=border, width=1)
    face = font(12, 600)
    col = TXT if enabled else DIM
    top, ih = ink_height(face, text)
    draw_text(base, x + 12, y + (h - ih) / 2 - top, text, face, col, 0.4)
    d = ImageDraw.Draw(base)
    ax = x + width - 16
    ay = cy
    d.polygon([(ax - 5, ay - 2), (ax + 5, ay - 2), (ax, ay + 4)], fill=CYAN if enabled else DIM)


def unavailable(base, right, cy) -> None:
    face = font(11, 700)
    text = "UNAVAILABLE"
    tw = text_width(text, face, 0.6)
    w, h = tw + 18, 24
    x = right - w
    y = cy - h / 2
    round_rect(base, (x, y, x + w, y + h), 5, fill=(28, 36, 42, 255), outline=rgba(MUT, 70), width=1)
    top, ih = ink_height(face, text)
    draw_text(base, x + 9, y + (h - ih) / 2 - top, text, face, DIM, 0.6)


def lock_value(base, right, cy, text) -> None:
    face = font(13, 700)
    tw = text_width(text, face, 0.5)
    paste_icon(base, "lock", right - tw - 26, cy - 9, 18, MUT)
    top, ih = ink_height(face, text)
    draw_text(base, right, cy - ih / 2 - top, text, face, LAB, 0.5, align="right")


def info_dot(base, x, y) -> None:
    d = ImageDraw.Draw(base)
    d.ellipse((x, y, x + 14, y + 14), outline=rgba(CYAN, 200), width=1)
    draw_text(base, x + 5, y + 0, "i", font(10, 700), CYAN)


def section_head(base, x, y, w, text) -> int:
    face = font(12, 700)
    draw_text(base, x, y, text, face, CYAN, 1.3)
    tw = text_width(text, face, 1.3)
    round_rect(base, (x + tw + 12, y + 8, x + w, y + 9), 0, fill=rgba(CYAN, 70))
    return 28


def setting_row(base, x, y, w, title, help_text, selected=False, enabled=True, control=None, height=58) -> int:
    if selected:
        round_rect(base, (x, y, x + w, y + height), 4, fill=rgba(CYAN, 28))
        round_rect(base, (x, y + 10, x + 3, y + height - 10), 2, fill=CYAN)
    title_c = TXT if enabled else DIM
    help_c = MUT if enabled else (90, 102, 110, 255)
    face = font(14, 700)
    draw_text(base, x + 16, y + 8, title, face, title_c, 0.45)
    tw = text_width(title, face, 0.45)
    info_dot(base, x + 24 + tw, y + 10)
    draw_text(base, x + 16, y + 30, help_text, font(12, 500), help_c, 0.1)
    if control:
        control(y + height / 2)
    round_rect(base, (x, y + height - 1, x + w, y + height), 0, fill=(255, 255, 255, 18))
    return height


def opacity_slider(base, right, cy) -> None:
    """Ten steps from clear to solid. Each block is its own opacity over a light checker.

    A 1% slider would look the same from one click to the next. These blocks
    are 10% apart, painted on a bright checker, so every step covers visibly
    more of the checker until the last block is solid card fill.
    """
    # 0, 10, 20 ... 100. Eleven blocks so clear and solid are both on the track.
    steps = 11
    seg_w, gap, h = 22, 4, 26
    track_w = steps * seg_w + (steps - 1) * gap
    x = right - track_w - 70
    y = cy - h / 2
    chosen = 8  # 80%
    cell = 4
    for i in range(steps):
        sx = int(x + i * (seg_w + gap))
        seg = Image.new("RGBA", (seg_w, h), (0, 0, 0, 0))
        sd = ImageDraw.Draw(seg)
        for gy in range(0, h, cell):
            for gx in range(0, seg_w, cell):
                light = (gx // cell + gy // cell) % 2 == 0
                sd.rectangle((gx, gy, gx + cell - 1, gy + cell - 1), fill=(236, 240, 242, 255) if light else (128, 138, 146, 255))
        alpha = int(round(255 * i / (steps - 1)))
        seg.alpha_composite(Image.new("RGBA", (seg_w, h), (11, 18, 24, alpha)))
        mask = Image.new("L", (seg_w, h), 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, seg_w - 1, h - 1), 4, fill=255)
        clipped = Image.new("RGBA", (seg_w, h), (0, 0, 0, 0))
        clipped.paste(seg, (0, 0), mask)
        blit(base, clipped, (sx, y))
        if i == chosen:
            round_rect(base, (sx - 3, y - 4, sx + seg_w + 3, y + h + 4), 6, outline=CYAN, width=2)
    face = font(14, 700)
    draw_text(base, x - 10, y + 2, "−", face, CYAN, 0, align="right")
    draw_text(base, x + track_w + 8, y + 2, "+", face, CYAN, 0)
    draw_text(base, right, y + 3, "80%", font(14, 700), TXT, 0.3, align="right")


def needs_grid(base, x, y, w, detected: bool) -> int:
    """Per-need switches. Two columns so the labels still have room to grow."""
    items = [
        ("HUNGER", True, True),
        ("CLEANLINESS", True, True),
        ("THIRST", True, True),
        ("CAFFEINE", True, True),
        ("SLEEP / REST", True, True),
        ("FOOD AND DRINK", True, False),
        ("INTOXICATION", True, True),
        ("AFFLICTIONS", True, False),
    ]
    # (label, default on, requires a survival mod)
    cols = 2
    col_w = w / cols
    row_h = 36
    rows = 4
    box_h = 16 + rows * row_h
    round_rect(base, (x, y, x + w, y + box_h), 8, fill=(6, 12, 16, 180), outline=rgba(CYAN, 40), width=1)
    face = font(13, 700)
    for i, (label, default_on, needs_mod) in enumerate(items):
        col = i % cols
        row = i // cols
        cx = x + col * col_w
        cy = y + 10 + row * row_h
        enabled = detected or not needs_mod
        draw_text(base, cx + 14, cy + 6, label, face, TXT if enabled else DIM, 0.4)
        right = cx + col_w - 14
        if enabled:
            toggle(base, right, cy + 16, default_on, True)
        else:
            unavailable(base, right, cy + 16)
    return int(box_h)


def draw_preview_card(base, x, y, w, detected: bool) -> None:
    round_rect(base, (x, y, x + w, y + 210), 10, fill=(5, 10, 14, 255), outline=rgba(CYAN, 50), width=1)
    caption(base, x + 14, y + 10, "LIVE PREVIEW", 12, CYAN, 700, 1.2)
    if detected:
        # Tiny vitals and a needs card, the "card is on" preview.
        draw_vital(base, x + 16, y + 40, 0.55, "heart", "HEALTH", "482", 0.83, GREEN, None, True)
        spec = {
            "provider": "PEAK PERFORMANCE",
            "pill": "WARNING",
            "pill_color": "amber",
            "stripe": "amber",
            "rows": peak_rows({"hunger": 164, "thirst": 40, "sleep": 0, "intox": 2, "clean": "CLEAN"}, True),
        }
        draw_needs_card(base, x + 16, y + 78, 0.42, spec)
    else:
        draw_buff_card(
            base, x + 14, y + 40, 0.48,
            [("ALIEN TEA", "+10% O2", "4:12")],
            [("LACERATION", "INJURY", "red")],
        )
    note = "Shown when the card is on. The switch defaults to off, so nothing is drawn until you enable it." if detected else "No survival mod. Food, drink, and afflictions can still show."
    # Wrap the note by hand at the preview width.
    words = note.split()
    face = font(11, 500)
    line = ""
    ty = y + 168 if not detected else y + 168
    # The detected preview is taller; push the note below a fixed band.
    ty = y + 250
    # Redraw a taller well. Simpler: paint the note under the well.
    # The well above is 210 tall and the detected card may overflow it.
    # Callers place the note themselves. This function only fills the well.
    return


def details_block(base, x, y, w, title, body) -> None:
    caption(base, x, y, "SETTING DETAILS", 12, CYAN, 700, 1.3)
    tw = text_width("SETTING DETAILS", font(12, 700), 1.3)
    round_rect(base, (x + tw + 10, y + 6, x + w, y + 7), 0, fill=rgba(CYAN, 80))
    caption(base, x, y + 28, title, 14, TXT, 700, 0.4)
    face = font(12, 500)
    # Wrap body to the column.
    words = body.split()
    lines = []
    cur = ""
    for word in words:
        trial = word if not cur else cur + " " + word
        if text_width(trial, face, 0.1) <= w:
            cur = trial
        else:
            if cur:
                lines.append(cur)
            cur = word
    if cur:
        lines.append(cur)
    for i, line in enumerate(lines):
        draw_text(base, x, y + 54 + i * 16, line, face, LAB, 0.1)


def draw_settings(detected: bool) -> Image.Image:
    style_anchor = []
    width = 1920
    side_w = 250
    prev_w = 300
    margin = 22
    # Body is measured, then the canvas is cropped to the footer.
    # A tall first image is trimmed at the end.
    canvas_h = 1680
    im = Image.new("RGBA", (width, canvas_h), (5, 9, 13, 255))
    # Soft lift behind the window, like the v5 shots.
    glow = Image.new("RGBA", (width, canvas_h), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((200, 40, width - 200, 900), fill=(16, 40, 48, 50))
    glow = glow.filter(ImageFilter.GaussianBlur(radius=40))
    im.alpha_composite(glow)

    cap = "SURVIVAL  ·  NEEDS" if detected else "SURVIVAL  ·  NO MOD DETECTED"
    draw_text(im, margin, 10, "Horizon UI", font(13, 600), LAB, 0.4)
    draw_text(im, margin + 92, 10, "·  Settings Menu 2.0 mockup  ·  " + cap + "  ·  concept mockup", font(13, 500), MUT, 0.2)

    win_x, win_y = margin, 36
    win_w = width - margin * 2
    # Window height is filled after the footer is placed; draw a tall window then we crop.
    win_h = canvas_h - 52
    round_rect(im, (win_x, win_y, win_x + win_w, win_y + win_h), 12, fill=WIN, outline=rgba(CYAN, 70), width=1)

    # Header.
    draw_text(im, win_x + 22, win_y + 16, "HORIZON UI", font(20, 700), TXT, 1.6)
    brand_w = text_width("HORIZON UI", font(20, 700), 1.6)
    draw_text(im, win_x + 30 + brand_w, win_y + 22, "SETTINGS", font(13, 600), MUT, 1.4)
    pill_x = win_x + 30 + brand_w + text_width("SETTINGS", font(13, 600), 1.4) + 16
    round_rect(im, (pill_x, win_y + 20, pill_x + 92, win_y + 40), 10, fill=(8, 14, 18, 255), outline=rgba(WHITE, 30), width=1)
    ImageDraw.Draw(im).ellipse((pill_x + 8, win_y + 26, pill_x + 16, win_y + 34), fill=CYAN)
    draw_text(im, pill_x + 22, win_y + 22, "v0.43.5.0", font(11, 600), LAB, 0.2)

    # Compact + Arrange, on every tab in this shell.
    arr_f = font(12, 700)
    arr = "ARRANGE CARDS"
    arr_w = text_width(arr, arr_f, 0.6) + 28
    arr_x = win_x + win_w - 22 - arr_w
    round_rect(im, (arr_x, win_y + 14, arr_x + arr_w, win_y + 42), 7, fill=CYAN)
    top, ih = ink_height(arr_f, arr)
    draw_text(im, arr_x + 14, win_y + 14 + (28 - ih) / 2 - top, arr, arr_f, (11, 18, 24, 255), 0.6)
    # Compact switch to the left of Arrange. The label sits clear of the OFF word.
    compact_right = arr_x - 18
    toggle(im, compact_right, win_y + 28, False, True)
    compact_face = font(11, 600)
    compact_label = "COMPACT MODE (STRIPS)"
    off_w = text_width("OFF", font(12, 700), 0.8)
    label_right = compact_right - 46 - 10 - off_w - 12
    draw_text(im, label_right, win_y + 18, compact_label, compact_face, MUT, 0.3, align="right")

    # Tabs.
    tab_y = win_y + 58
    round_rect(im, (win_x + 12, tab_y, win_x + win_w - 12, tab_y + 1), 0, fill=(255, 255, 255, 22))
    tabs = ["CARDS", "APPEARANCE", "SCANNER", "COMMS", "SURVIVAL", "SYSTEM"]
    tx = win_x + 22
    tx += keycap(im, tx, tab_y + 10, "LB", 20) + 14
    tab_f = font(13, 700)
    for name in tabs:
        col = CYAN if name == "SURVIVAL" else LAB
        tw = draw_text(im, tx, tab_y + 12, name, tab_f, col, 1.0)
        if name == "SURVIVAL":
            round_rect(im, (tx, tab_y + 34, tx + tw, tab_y + 37), 1, fill=CYAN)
        tx += tw + 28
    keycap(im, tx, tab_y + 10, "RB", 20)
    draw_text(im, win_x + win_w - 22, tab_y + 14, "PGUP  /  PGDN", font(11, 600), MUT, 0.6, align="right")
    round_rect(im, (win_x + 12, tab_y + 44, win_x + win_w - 12, tab_y + 45), 0, fill=(255, 255, 255, 18))

    body_top = tab_y + 56
    # Sidebar.
    side_x = win_x
    round_rect(im, (side_x + side_w, body_top, side_x + side_w + 1, win_y + win_h - 110), 0, fill=(255, 255, 255, 18))
    sy = body_top + 8
    draw_text(im, side_x + 18, sy, "SURVIVAL", font(12, 700), CYAN, 1.4)
    sw = text_width("SURVIVAL", font(12, 700), 1.4)
    round_rect(im, (side_x + 26 + sw, sy + 8, side_x + side_w - 16, sy + 9), 0, fill=rgba(CYAN, 80))
    sy += 28
    # Single page. The outline under it is the sections on this page, not extra screens.
    round_rect(im, (side_x + 8, sy, side_x + side_w - 8, sy + 64), 6, fill=rgba(CYAN, 26))
    round_rect(im, (side_x + 8, sy + 10, side_x + 11, sy + 54), 2, fill=CYAN)
    draw_text(im, side_x + 22, sy + 8, "NEEDS", font(13, 700), TXT, 0.6)
    draw_text(im, side_x + 22, sy + 30, "Show  ·  Style  ·  Place", font(11, 500), MUT, 0.15)
    sy += 84
    draw_text(im, side_x + 18, sy, "ON THIS PAGE", font(11, 700), DIM, 1.1)
    sy += 22
    for line in ("Display", "What to show", "Style", "Placement", "Colors", "Reset"):
        draw_text(im, side_x + 22, sy, line, font(12, 500), LAB, 0.2)
        sy += 22

    main_x = win_x + side_w + 18
    main_w = win_w - side_w - prev_w - 36
    prev_x = win_x + win_w - prev_w - 8
    y = body_top + 4
    crumb_f = font(12, 600)
    draw_text(im, main_x, y, "SURVIVAL", crumb_f, MUT, 0.8)
    cw = text_width("SURVIVAL", crumb_f, 0.8)
    draw_text(im, main_x + cw + 8, y, "›", crumb_f, DIM, 0)
    draw_text(im, main_x + cw + 22, y, "NEEDS", crumb_f, CYAN, 0.8)
    y += 22
    draw_text(im, main_x, y, "SURVIVAL NEEDS", font(26, 700), TXT, 0.6)
    y += 40

    right = main_x + main_w - 8

    if detected:
        round_rect(im, (main_x, y, main_x + main_w, y + 36), 8, fill=rgba(CYAN, 22), outline=rgba(CYAN, 90), width=1)
        draw_text(im, main_x + 14, y + 8, "SURVIVAL DISPLAY", font(13, 700), TXT, 0.7)
        pill(im, main_x + 14 + text_width("SURVIVAL DISPLAY", font(13, 700), 0.7) + 12, y + 7, "DISPLAY ONLY", font(10, 700), CYAN, rgba(CYAN, 30), 8, 20)
        draw_text(im, right, y + 8, "PEAK PERFORMANCE", font(12, 700), CYAN, 0.6, align="right")
        y += 48
    else:
        round_rect(im, (main_x, y, main_x + main_w, y + 64), 8, fill=rgba(CYAN, 18), outline=rgba(CYAN, 80), width=1)
        paste_icon(im, "lock", main_x + 12, y + 8, 16, CYAN)
        draw_text(im, main_x + 34, y + 8, "SURVIVAL MOD  —  NOT DETECTED", font(13, 700), TXT, 0.5)
        pill(im, main_x + 34 + text_width("SURVIVAL MOD  —  NOT DETECTED", font(13, 700), 0.5) + 10, y + 7, "DISPLAY", font(10, 700), CYAN, rgba(CYAN, 28), 8, 20)
        draw_text(im, right - 4, y + 8, "NOT DETECTED", font(12, 700), MUT, 0.7, align="right")
        draw_text(im, main_x + 34, y + 34, "No survival mod was found. Need rows stay off. Food, drink, and afflictions can still show.", font(12, 500), LAB, 0.1)
        y += 76

    y += section_head(im, main_x, y, main_w, "DISPLAY")
    y += setting_row(
        im, main_x, y, main_w,
        "SHOW SURVIVAL NEEDS",
        "Default is off. Horizon reads the mod and draws the card. It does not change hunger, thirst, or rest.",
        selected=False,
        control=lambda cy: toggle(im, right, cy, False, True),
    )
    y += setting_row(
        im, main_x, y, main_w,
        "PROVIDER",
        "Auto, Peak Performance, oishii, or Vanilla only.",
        control=lambda cy: dropdown(im, right, cy, "AUTO" if detected else "AUTO", 168, True),
    )
    y += setting_row(
        im, main_x, y, main_w,
        "DETECTED",
        "Read-only. This is the mod Horizon found on this load." if detected else "Read-only. Auto found no survival mod.",
        selected=True,
        control=lambda cy: lock_value(im, right, cy, "PEAK PERFORMANCE" if detected else "NONE"),
    )

    y += section_head(im, main_x, y, main_w, "WHAT TO SHOW")
    draw_text(im, main_x + 16, y, "Turn a need off to leave it off the card. Food, drink, and afflictions do not need a survival mod.", font(12, 500), MUT, 0.1)
    y += 22
    y += needs_grid(im, main_x, y, main_w, detected) + 12

    y += section_head(im, main_x, y, main_w, "STYLE")
    y += setting_row(
        im, main_x, y, main_w,
        "DISPLAY STYLE",
        "Full card, list, icons and text, icons only, or compact bar.",
        enabled=True,
        control=lambda cy: (_style_dropdown(im, right, cy), style_anchor.append(cy) if detected else None),
    )
    y += setting_row(
        im, main_x, y, main_w,
        "ONLY WHEN WARNING OR CRITICAL",
        "Hides the card while every shown need is in the normal band.",
        enabled=detected,
        control=lambda cy: toggle(im, right, cy, False, True) if detected else unavailable(im, right, cy),
    )
    y += setting_row(
        im, main_x, y, main_w,
        "WARNING FLASH",
        "The card edge flashes while any need is critical. Off keeps the red bar and the red stripe.",
        enabled=detected,
        control=lambda cy: toggle(im, right, cy, True, True) if detected else unavailable(im, right, cy),
    )

    y += section_head(im, main_x, y, main_w, "PLACEMENT")
    y += setting_row(
        im, main_x, y, main_w,
        "PLACEMENT",
        "Below vitals, right of vitals, or in the vitals row.",
        control=lambda cy: dropdown(im, right, cy, "RIGHT OF VITALS", 200, True),
    )
    y += setting_row(
        im, main_x, y, main_w,
        "SCALE",
        "Card size. 100% matches the vitals type size.",
        control=lambda cy: dropdown(im, right, cy, "100%", 140, True),
    )
    y += setting_row(
        im, main_x, y, main_w,
        "OPACITY",
        "Clear at 0%, solid at 100%. Each step is 10%, so every click changes the card.",
        height=64,
        control=lambda cy: opacity_slider(im, right, cy),
    )

    y += section_head(im, main_x, y, main_w, "COLORS")
    # Swatches row.
    round_rect(im, (main_x, y, main_x + main_w, y + 58), 0, fill=(0, 0, 0, 0))
    draw_text(im, main_x + 16, y + 8, "COLOR THRESHOLDS", font(14, 700), TXT if detected else DIM, 0.45)
    info_dot(im, main_x + 24 + text_width("COLOR THRESHOLDS", font(14, 700), 0.45), y + 10)
    help_c = MUT if detected else DIM
    draw_text(im, main_x + 16, y + 30, "Peak stages at 64, 128, and 192. oishii uses each need's own lines. Deadly is 15.", font(12, 500), help_c, 0.1)
    chip_face = font(11, 700)
    cursor = right
    for name, col in (("CRITICAL", RED), ("WARNING", AMBER), ("NORMAL", GREEN)):
        shown = name if detected else name
        tw = text_width(shown, chip_face, 0.35)
        cursor -= tw
        draw_text(im, cursor, y + 16, shown, chip_face, col if detected else DIM, 0.35)
        cursor -= 22
        round_rect(im, (cursor, y + 16, cursor + 16, y + 32), 3, fill=col if detected else DIM)
        cursor -= 14
    round_rect(im, (main_x, y + 57, main_x + main_w, y + 58), 0, fill=(255, 255, 255, 18))
    y += 66

    y += section_head(im, main_x, y, main_w, "RESET")
    def reset_btn(cy, enabled=True):
        face = font(12, 700)
        text = "RESET"
        tw = text_width(text, face, 0.6)
        bw, bh = tw + 22, 26
        x = right - bw
        yy = cy - bh / 2
        if enabled:
            round_rect(im, (x, yy, x + bw, yy + bh), 6, fill=(8, 16, 22, 255), outline=rgba(CYAN, 180), width=1)
            top, ih = ink_height(face, text)
            draw_text(im, x + 11, yy + (bh - ih) / 2 - top, text, face, CYAN, 0.6)
        else:
            unavailable(im, right, cy)
    y += setting_row(
        im, main_x, y, main_w,
        "RESET SURVIVAL LAYOUT",
        "Puts the card back at the right of the vitals, at 100% size and 80% opacity.",
        control=lambda cy: reset_btn(cy, True),
    )
    y += setting_row(
        im, main_x, y, main_w,
        "RESET ALL SURVIVAL SETTINGS",
        "Turns the card off and restores every survival setting. Other tabs stay as they are.",
        control=lambda cy: reset_btn(cy, True),
    )

    # Preview column.
    round_rect(im, (prev_x - 10, body_top, prev_x - 9, y), 0, fill=(255, 255, 255, 16))
    caption(im, prev_x, body_top + 4, "LIVE PREVIEW", 12, CYAN, 700, 1.3)
    well_h = 250
    round_rect(im, (prev_x, body_top + 26, prev_x + prev_w - 18, body_top + 26 + well_h), 10, fill=(5, 10, 14, 255), outline=rgba(CYAN, 45), width=1)
    if detected:
        draw_vital(im, prev_x + 14, body_top + 40, 0.62, "heart", "HEALTH", "482", 0.83, GREEN, None, False)
        draw_vital(im, prev_x + 14, body_top + 82, 0.62, "o2", "OXYGEN", "100%", 1, BLUE)
        # Icon-only compact bar, the same variant as the five-style sheet.
        preview_rows = peak_rows({"hunger": 164, "thirst": 40, "sleep": 0, "intox": 2, "clean": "CLEAN"}, True)
        compact_strip(im, prev_x + 14, body_top + 140, 0.62, compact_parts(preview_rows), variant="icon")
        draw_text(im, prev_x + 14, body_top + 200, "Card hidden in game while", font(12, 500), MUT, 0.1)
        draw_text(im, prev_x + 14, body_top + 218, "Show survival needs is off.", font(12, 500), MUT, 0.1)
    else:
        draw_buff_card(
            im, prev_x + 12, body_top + 40, 0.5,
            [("ALIEN TEA", "+10% O2", "4:12")],
            [("LACERATION", "INJURY", "red")],
        )
        draw_text(im, prev_x + 14, body_top + 210, "Buffs and afflictions only.", font(12, 500), MUT, 0.1)
    draw_text(im, prev_x, body_top + 26 + well_h + 12, "Updates while you change values.", font(12, 500), MUT, 0.1)
    draw_text(im, prev_x, body_top + 26 + well_h + 28, "Cancel puts the saved values back.", font(12, 500), MUT, 0.1)

    if detected:
        details_block(
            im, prev_x, body_top + 26 + well_h + 64, prev_w - 18,
            "DETECTED",
            "Read-only. Auto is the choice in Provider. This line is the mod Horizon found: Peak Performance, oishii, Vanilla only, or nothing. It is set when a save loads. Horizon does not install a mod and does not run survival.",
        )
    else:
        details_block(
            im, prev_x, body_top + 26 + well_h + 64, prev_w - 18,
            "DETECTED",
            "No survival mod was found, so hunger, thirst, rest, intoxication, cleanliness, and caffeine stay unavailable. Food and drink buffs and afflictions can still show. Horizon only displays them.",
        )

    if detected and style_anchor:
        draw_style_menu(im, right, style_anchor[0])

    # Footer.
    foot = y + 18
    round_rect(im, (win_x + 12, foot, win_x + win_w - 12, foot + 1), 0, fill=(255, 255, 255, 20))
    fy = foot + 14
    draw_text(im, win_x + 18, fy + 4, "KEYBOARD", font(11, 700), MUT, 0.8)
    kx = win_x + 110
    keys = [("UP/DN", "SELECT"), ("L/R", "CHANGE"), ("PGUP", "TAB"), ("ENTER", "OK"), ("ESC", "CANCEL")]
    for cap_k, label in keys:
        kx += keycap(im, kx, fy, cap_k, 22) + 6
        draw_text(im, kx, fy + 4, label, font(11, 600), LAB, 0.4)
        kx += text_width(label, font(11, 600), 0.4) + 14
    # OK / Cancel
    ok_w = text_width("OK", font(14, 700), 0.8) + 36
    cancel_w = text_width("CANCEL", font(14, 700), 0.6) + 28
    ok_x = win_x + win_w - 22 - cancel_w - 10 - ok_w
    round_rect(im, (ok_x, fy - 2, ok_x + ok_w, fy + 28), 7, fill=CYAN)
    draw_text(im, ok_x + ok_w / 2, fy + 3, "OK", font(14, 700), (11, 18, 24, 255), 0.8, align="center")
    cxb = ok_x + ok_w + 10
    round_rect(im, (cxb, fy - 2, cxb + cancel_w, fy + 28), 7, fill=(10, 16, 22, 255), outline=rgba(WHITE, 40), width=1)
    draw_text(im, cxb + cancel_w / 2, fy + 3, "CANCEL", font(14, 700), TXT, 0.6, align="center")

    fy2 = fy + 40
    draw_text(im, win_x + 18, fy2 + 4, "CONTROLLER", font(11, 700), MUT, 0.8)
    kx = win_x + 120
    pad = [("LB", ""), ("RB", "TABS"), ("D-PAD", ""), ("LS", "SECTION / SETTING"), ("A", "SELECT"), ("B", "BACK")]
    for cap_k, label in pad:
        kx += keycap(im, kx, fy2, cap_k, 22) + 6
        if label:
            draw_text(im, kx, fy2 + 4, label, font(11, 600), LAB, 0.3)
            kx += text_width(label, font(11, 600), 0.3) + 12
        else:
            kx += 8
    draw_text(im, kx, fy2 + 4, "CHANGE VALUE", font(11, 600), LAB, 0.3)
    kx += text_width("CHANGE VALUE", font(11, 600), 0.3) + 8
    kx += keycap(im, kx, fy2, "RS", 22) + 6
    draw_text(im, kx, fy2 + 4, "SCROLL", font(11, 600), LAB, 0.3)

    bottom = fy2 + 40
    # Repaint a clean window edge by cropping into a fresh background of the right height.
    cropped = im.crop((0, 0, width, bottom + 16))
    # Cover the window fill that ran past the footer, by drawing the real bottom edge.
    round_rect(cropped, (win_x, win_y, win_x + win_w, bottom), 12, outline=rgba(CYAN, 80), width=1)
    return cropped


def assert_label_room() -> None:
    """German and French labels must fit the columns these mockups actually draw."""
    card_value = font(24, 600)  # 12px at 2x, the waiting line
    card_label = font(26, 600)  # 13px at 2x
    # Waiting line uses the full inner width: 440*2 - 32 pad - 88 icon gutter.
    wait_max = 440 * 2 - 44 * 2 - 16
    label_max = 260  # room before a right-aligned value on the 2x card
    setting = font(14, 700)
    # Main column is roughly 1920 - 44 - 250 - 300 - 36, minus the control.
    setting_max = 1920 - 44 - 250 - 300 - 36 - 220
    grid = font(13, 700)
    grid_max = ((1920 - 44 - 250 - 300 - 36) / 2) - 150
    checks = [
        ("EN ATTENTE DU PREMIER REPOS", card_value, wait_max, 0.8),
        ("WARTET AUF ERSTE RUHE", card_value, wait_max, 0.8),
        ("OCZEKIWANIE NA PIERWSZY ODPOCZYNEK", card_value, wait_max, 0.8),
        ("INTOXICATION", card_label, label_max, 2.3),
        ("BETRUNKENHEIT", card_label, label_max, 2.3),
        ("SAUBERKEIT", card_label, label_max, 2.3),
        ("NUR BEI WARNUNG ODER KRITISCH", setting, setting_max, 0.45),
        ("AFFICHER UNIQUEMENT SI AVERTISSEMENT OU CRITIQUE", setting, setting_max, 0.45),
        ("NAHRUNG UND GETRÄNKE", grid, grid_max, 0.4),
        ("NOURRITURE ET BOISSONS", grid, grid_max, 0.4),
    ]
    # Icons + text: a long label and a long value share one row, with a gap.
    icon_label = font(26, 600)  # 13px at 2x
    icon_value = font(28, 600)  # 14px at 2x
    icon_inner = ICONS_TEXT_W * 2 - 16 * 2 - 46 * 2
    long_label = text_width("BETRUNKENHEIT", icon_label, 1.6)
    long_value = text_width("EN ATTENTE DU PREMIER REPOS", icon_value, 0.5)
    gap_need = 36 * 2
    if long_label + gap_need + long_value > icon_inner:
        raise SystemExit(
            f"Icons + text row is short by {long_label + gap_need + long_value - icon_inner:.0f}px"
        )
    checks.extend([
        ("BETRUNKENHEIT", icon_label, icon_inner - gap_need - long_value, 1.6),
        ("SAUBERKEIT", icon_label, icon_inner - gap_need - long_value, 1.6),
        ("PROPRETÉ", icon_label, icon_inner - gap_need - long_value, 1.6),
        ("EN ATTENTE DU PREMIER REPOS", icon_value, icon_inner - gap_need - long_label, 0.5),
        ("WARTET AUF ERSTE RUHE", icon_value, icon_inner - gap_need - long_label, 0.5),
        ("SYMBOLE UND TEXT", font(12, 600), style_menu_width() - 28, 0.4),
        ("ICÔNES ET TEXTE", font(12, 600), style_menu_width() - 28, 0.4),
    ])
    ring_row = {"label": "INTOXICATION", "value": "14 / 16", "fill": 14 / 16, "tone": "red", "icon": "intox"}
    ring_col = _ring_col_width(ring_row, 2)
    betrunken = text_width("BETRUNKENHEIT", font(22, 600), 0.6)
    if betrunken > ring_col:
        raise SystemExit(f"Ring column is short for BETRUNKENHEIT by {betrunken - ring_col:.0f}px")
    checks.append(("BETRUNKENHEIT", font(22, 600), ring_col, 0.6))
    print("Label room (width vs column):")
    for text, face, limit, tracking in checks:
        width = text_width(text, face, tracking)
        status = "ok" if width <= limit else "TIGHT"
        print(f"  {status:4}  {width:6.0f} / {limit:6.0f}  {text}")
        if width > limit:
            raise SystemExit(f"Label does not fit: {text}")


def save(im: Image.Image, name: str) -> None:
    path = ROOT / name
    im.save(path, "PNG")
    print(f"wrote {name}  {im.size[0]}x{im.size[1]}")


def main() -> None:
    ensure_font()
    assert_label_room()
    save(make_peak(), "needs_card_peak_performance.png")
    save(make_oishii(), "needs_card_oishii.png")
    save(make_icons_text(), "needs_style_list.png")
    save(make_rings(), "needs_style_rings.png")
    save(make_vanilla(), "needs_card_vanilla.png")
    save(make_compact(), "needs_compact_variants.png")
    save(make_compact_icons(), "needs_compact_icons.png")
    save(make_context(), "in_context_1440.png")
    save(draw_settings(True), "settings_hsf_tab.png")
    save(draw_settings(False), "settings_hsf_not_detected.png")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"HSF mockup generator failed: {exc}", file=sys.stderr)
        raise
