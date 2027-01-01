#!/usr/bin/env python3
"""Deterministic modular pixel-art building atlas baker for The Creation (Phase 2A).

Generates 504 genuinely distinct 32x32 Capital sprites packed into 6 compact race atlases:
  assets/sprites/buildings/modular/cap_<race>.png   (384x224 = 12 path cols x 7 era rows)

Why atlases instead of 4,032 loose files?
- Every (race, era, path) cell is a uniquely composed 32x32 pixel-art building
  combining distinct race silhouettes, era-tier geometry (Era 1->7), and
  path-specific architectural attachments & material ramps (Unaligned + 6 base + 5 hybrid).
- Only 6 PNGs / 6 Godot .import files instead of 504, instant loading, ~120 KB total.
- Strictly 1:1 pixel grid, binary alpha (0 or 255), top-left sunlight, selective outline
  with NO bottom ground-contact outline (matching bake_world_assets.py & eye-rules).

Usage:
  python tools/bake_modular_buildings.py
  python tools/bake_modular_buildings.py --preview <out_png_path>
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import Dict, List, Optional, Tuple

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "sprites" / "buildings" / "modular"

RGBA = Tuple[int, int, int, int]
T: RGBA = (0, 0, 0, 0)
CELL_W = 32
CELL_H = 32
FOOT_Y = 26  # Consistent ground-contact baseline across ALL 504 capitals!

RACES: List[str] = ["human", "elf", "dwarf", "orc", "demon", "dragon"]
PATHS: List[str] = [
    "unaligned",
    "magic",
    "cultivation",
    "martial_arts",
    "technology",
    "steampunk",
    "biology",
    "magitech",
    "spiritual_evolution",
    "biomechanical",
    "cyber_martial_arts",
    "arcane_cultivation",
]
HYBRID_PARENTS: Dict[str, Tuple[str, str]] = {
    "magitech": ("magic", "technology"),
    "spiritual_evolution": ("cultivation", "biology"),
    "biomechanical": ("steampunk", "biology"),
    "cyber_martial_arts": ("technology", "martial_arts"),
    "arcane_cultivation": ("magic", "cultivation"),
}
ERAS: List[int] = [1, 2, 3, 4, 5, 6, 7]


def hx(s: str, a: int = 255) -> RGBA:
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


# Hue-shifted 4-step material ramps: (shadow, dark, mid, lit)
RACE_PALETTES: Dict[str, Dict[str, Tuple[RGBA, RGBA, RGBA, RGBA]]] = {
    "human": {
        "wall": (hx("#524844"), hx("#766b64"), hx("#9b9188"), hx("#c2b8aa")),
        "roof": (hx("#3e1c24"), hx("#68292c"), hx("#9e3e36"), hx("#c85a48")),
        "trim": (hx("#3c2618"), hx("#5c3a22"), hx("#845533"), hx("#ac7648")),
        "glow": (hx("#704218"), hx("#b87424"), hx("#f0b440"), hx("#fff0a8")),
        "ink":  (hx("#1a1414"), hx("#2b211f"), hx("#3d2f2b"), hx("#52423a")),
    },
    "elf": {
        "wall": (hx("#586258"), hx("#8a9486"), hx("#bec4b6"), hx("#e4e8dc")),
        "roof": (hx("#143426"), hx("#22583a"), hx("#388850"), hx("#6ac070")),
        "trim": (hx("#4e3e26"), hx("#785e38"), hx("#a8864c"), hx("#dab86c")),
        "glow": (hx("#185e62"), hx("#2c9c9a"), hx("#5ee0cc"), hx("#c8fff0")),
        "ink":  (hx("#14221a"), hx("#203628"), hx("#2d4e38"), hx("#426c4c")),
    },
    "dwarf": {
        "wall": (hx("#2c323c"), hx("#485260"), hx("#6c7886"), hx("#94a2b0")),
        "roof": (hx("#482c1c"), hx("#764628"), hx("#ae6c38"), hx("#dc9852")),
        "trim": (hx("#3c3024"), hx("#665238"), hx("#94784e"), hx("#c4a26c")),
        "glow": (hx("#7e2214"), hx("#c8441c"), hx("#ff8628"), hx("#ffe088")),
        "ink":  (hx("#141820"), hx("#222832"), hx("#343d4c"), hx("#485466")),
    },
    "orc": {
        "wall": (hx("#36261e"), hx("#563a2a"), hx("#7a543a"), hx("#a07250")),
        "roof": (hx("#2e221a"), hx("#523a28"), hx("#7c5436"), hx("#a8784e")),
        "trim": (hx("#685c48"), hx("#9a8c74"), hx("#c8b89c"), hx("#eae0cc")),
        "glow": (hx("#721c18"), hx("#ba3422"), hx("#f06628"), hx("#ffd068")),
        "ink":  (hx("#1a1010"), hx("#2b1c18"), hx("#402a22"), hx("#583a2e")),
    },
    "demon": {
        "wall": (hx("#18121e"), hx("#2c2036"), hx("#463452"), hx("#664e74")),
        "roof": (hx("#320e18"), hx("#5c1624"), hx("#922230"), hx("#c83842")),
        "trim": (hx("#2c2028"), hx("#4c343c"), hx("#765058"), hx("#a07276")),
        "glow": (hx("#88161c"), hx("#d62a20"), hx("#ff6622"), hx("#ffd85c")),
        "ink":  (hx("#100a14"), hx("#1e1424"), hx("#322038"), hx("#4c2e48")),
    },
    "dragon": {
        "wall": (hx("#48281c"), hx("#764228"), hx("#ae6434"), hx("#d8904c")),
        "roof": (hx("#6e4414"), hx("#aa6c1e"), hx("#e0a02c"), hx("#fae068")),
        "trim": (hx("#481618"), hx("#7c2220"), hx("#b8382c"), hx("#e86442")),
        "glow": (hx("#8a3410"), hx("#d8681c"), hx("#ffb82e"), hx("#fff4aa")),
        "ink":  (hx("#1c100e"), hx("#301c16"), hx("#482a1e"), hx("#663c28")),
    },
}

PATH_ACCENTS: Dict[str, Tuple[RGBA, RGBA, RGBA, RGBA]] = {
    "unaligned":            (hx("#504436"), hx("#7c6850"), hx("#ac926c"), hx("#dac290")),
    "magic":                (hx("#341e66"), hx("#6036a8"), hx("#9c62ea"), hx("#e0c2ff")),
    "cultivation":          (hx("#124844"), hx("#20847a"), hx("#42ccbc"), hx("#b6fff2")),
    "martial_arts":         (hx("#5c1614"), hx("#9c2620"), hx("#dc4436"), hx("#ffa082")),
    "technology":           (hx("#143c64"), hx("#206ca8"), hx("#42b4f6"), hx("#c4f2ff")),
    "steampunk":            (hx("#4e2c14"), hx("#8c5024"), hx("#cc8438"), hx("#f8c86c")),
    "biology":              (hx("#184822"), hx("#2a8436"), hx("#58cc54"), hx("#c4ff9a")),
    "magitech":             (hx("#2a3276"), hx("#4a5cc4"), hx("#7ea4ff"), hx("#e4e8ff")),
    "spiritual_evolution":  (hx("#125238"), hx("#229464"), hx("#4ce098"), hx("#ccffe0")),
    "biomechanical":        (hx("#344418"), hx("#607c26"), hx("#98c03c"), hx("#e0f498")),
    "cyber_martial_arts":   (hx("#64241e"), hx("#ae4232"), hx("#f0704e"), hx("#ffc6a0")),
    "arcane_cultivation":   (hx("#322a6c"), hx("#5c4eb4"), hx("#9c8cf2"), hx("#e8e2ff")),
}


class Canvas:
    def __init__(self, w: int = CELL_W, h: int = CELL_H) -> None:
        self.w = w
        self.h = h
        self.px: List[List[Optional[RGBA]]] = [[None] * w for _ in range(h)]

    def put(self, x: int, y: int, c: RGBA) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[y][x] = c

    def get(self, x: int, y: int) -> Optional[RGBA]:
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.px[y][x]
        return None

    def rect(self, x0: int, y0: int, w: int, h: int, c: RGBA) -> None:
        for y in range(y0, y0 + h):
            for x in range(x0, x0 + w):
                self.put(x, y, c)

    def shaded_rect(self, x0: int, y0: int, w: int, h: int, ramp: Tuple[RGBA, RGBA, RGBA, RGBA]) -> None:
        """Top-left sunlit 4-step shaded masonry/surface block (no pillow shading)."""
        for y in range(y0, y0 + h):
            for x in range(x0, x0 + w):
                rx = x - x0
                ry = y - y0
                if rx == w - 1 or (ry == h - 1 and h > 2):
                    col = ramp[0]
                elif rx >= int(w * 0.68):
                    col = ramp[1]
                elif ry == 0 or (rx == 0 and ry < h - 1):
                    col = ramp[3]
                else:
                    col = ramp[2]
                # Clean architectural brick/course line texture (no noisy orphan dots!)
                if w >= 8 and h >= 7 and ry % 3 == 1 and 0 < rx < w - 1 and (x + ry) % 4 == 0:
                    col = ramp[1] if rx >= int(w * 0.55) else ramp[2]
                self.put(x, y, col)

    def pitched_roof(self, cx: int, y_base: int, half_w: int, height: int, ramp: Tuple[RGBA, RGBA, RGBA, RGBA]) -> None:
        for row in range(height):
            y = y_base - row
            span = max(0, int(round(half_w * (1.0 - float(row) / max(1.0, float(height))))))
            for x in range(cx - span, cx + span + 1):
                if x < cx - 1:
                    col = ramp[3] if row == height - 1 or x == cx - span else ramp[2]
                elif x <= cx:
                    col = ramp[2] if row < height - 1 else ramp[3]
                elif x == cx + span:
                    col = ramp[0]
                else:
                    col = ramp[1]
                self.put(x, y, col)

    def dome_roof(self, cx: int, y_base: int, half_w: int, height: int, ramp: Tuple[RGBA, RGBA, RGBA, RGBA]) -> None:
        for row in range(height + 1):
            y = y_base - row
            t = float(row) / max(1.0, float(height))
            span = int(round(half_w * max(0.0, (1.0 - t * t) ** 0.58)))
            for x in range(cx - span, cx + span + 1):
                if x < cx - max(1, span // 3):
                    col = ramp[3] if row >= height // 2 else ramp[2]
                elif x <= cx + max(0, span // 4):
                    col = ramp[2]
                elif x == cx + span:
                    col = ramp[0]
                else:
                    col = ramp[1]
                self.put(x, y, col)

    def line(self, x0: int, y0: int, x1: int, y1: int, c: RGBA) -> None:
        dx = abs(x1 - x0)
        dy = abs(y1 - y0)
        sx = 1 if x0 < x1 else -1
        sy = 1 if y0 < y1 else -1
        err = dx - dy
        while True:
            self.put(x0, y0, c)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 > -dy:
                err -= dy
                x0 += sx
            if e2 < dx:
                err += dx
                y0 += sy

    def circle_outline(self, cx: int, cy: int, rx: int, ry: int, c: RGBA) -> None:
        steps = max(12, (rx + ry) * 4)
        import math
        for i in range(steps):
            ang = (math.tau * i) / steps
            px = int(round(cx + math.cos(ang) * rx))
            py = int(round(cy + math.sin(ang) * ry))
            self.put(px, py, c)

    def find_top_y(self, x0: int = 8, x1: int = 24) -> int:
        for y in range(self.h):
            for x in range(maxi(0, x0), min(self.w, x1)):
                if self.px[y][x] is not None:
                    return y
        return FOOT_Y - 6

    def find_edge_x(self, side: str, y0: int, y1: int) -> int:
        if side == "left":
            best = 12
            for y in range(maxi(0, y0), min(self.h, y1)):
                for x in range(0, 16):
                    if self.px[y][x] is not None:
                        if x < best:
                            best = x
                        break
            return best
        best = 19
        for y in range(maxi(0, y0), min(self.h, y1)):
            for x in range(self.w - 1, 15, -1):
                if self.px[y][x] is not None:
                    if x > best:
                        best = x
                    break
        return best

    def apply_selective_outline(self, ink_dark: RGBA, ink_lit: RGBA) -> Image.Image:
        out = Image.new("RGBA", (self.w, self.h), T)
        dst = out.load()
        lowest_y = -1
        for y in range(self.h):
            for x in range(self.w):
                if self.px[y][x] is not None:
                    dst[x, y] = self.px[y][x]
                    if y > lowest_y:
                        lowest_y = y

        for y in range(self.h):
            for x in range(self.w):
                if self.px[y][x] is not None:
                    continue
                # Eye-rule: never outline the ground-contact row below the base!
                if y > lowest_y:
                    continue
                has_n = y > 0 and self.px[y - 1][x] is not None
                has_s = y < self.h - 1 and self.px[y + 1][x] is not None
                has_w = x > 0 and self.px[y][x - 1] is not None
                has_e = x < self.w - 1 and self.px[y][x + 1] is not None
                if has_n or has_s or has_w or has_e:
                    if y == lowest_y and has_n and not (has_w or has_e):
                        continue
                    dst[x, y] = ink_lit if (has_s or has_e) and not (has_n or has_w) else ink_dark
        return out


# ---------------- Race Base Silhouettes (Era 1..7 distinct geometry!) ----------------

def draw_human(cv: Canvas, pal: Dict[str, Tuple[RGBA, RGBA, RGBA, RGBA]], acc: Tuple[RGBA, RGBA, RGBA, RGBA], era: int) -> None:
    cx = 16
    w, r, tr, gl = pal["wall"], pal["roof"], pal["trim"], pal["glow"]
    if era == 1:
        # Timber & hide camp hall with campfire
        cv.shaded_rect(10, FOOT_Y - 6, 12, 6, tr)
        cv.pitched_roof(cx, FOOT_Y - 6, 7, 5, r)
        cv.rect(14, FOOT_Y - 3, 4, 3, pal["ink"][0])
        cv.put(8, FOOT_Y - 1, gl[2]); cv.put(9, FOOT_Y - 1, gl[3]); cv.put(8, FOOT_Y - 2, gl[3])
    elif era == 2:
        # Palisaded timber longhouse
        cv.shaded_rect(8, FOOT_Y - 8, 16, 8, tr)
        cv.pitched_roof(cx, FOOT_Y - 8, 9, 6, r)
        cv.rect(14, FOOT_Y - 4, 4, 4, pal["ink"][0])
        cv.put(11, FOOT_Y - 5, gl[2]); cv.put(20, FOOT_Y - 5, gl[2])
        cv.rect(6, FOOT_Y - 5, 2, 5, tr[2]); cv.rect(24, FOOT_Y - 5, 2, 5, tr[1])
    elif era == 3:
        # Stone plinth hall + bronze twin braziers
        cv.shaded_rect(7, FOOT_Y - 10, 18, 10, w)
        cv.pitched_roof(cx, FOOT_Y - 10, 10, 6, r)
        cv.rect(14, FOOT_Y - 5, 4, 5, pal["ink"][0])
        cv.rect(11, FOOT_Y - 7, 2, 2, gl[2]); cv.rect(19, FOOT_Y - 7, 2, 2, gl[2])
        cv.rect(5, FOOT_Y - 3, 2, 3, acc[2]); cv.put(5, FOOT_Y - 4, gl[3])
        cv.rect(25, FOOT_Y - 3, 2, 3, acc[1]); cv.put(25, FOOT_Y - 4, gl[3])
    elif era == 4:
        # Medieval stone castle keep + side battlements & corner towers
        cv.shaded_rect(6, FOOT_Y - 13, 6, 13, w)
        cv.shaded_rect(20, FOOT_Y - 13, 6, 13, w)
        cv.shaded_rect(10, FOOT_Y - 11, 12, 11, w)
        for bx in (6, 8, 10, 20, 22, 24):
            cv.rect(bx, FOOT_Y - 15, 2, 2, w[3] if bx < 16 else w[2])
        cv.pitched_roof(cx, FOOT_Y - 11, 6, 7, r)
        cv.pitched_roof(8, FOOT_Y - 15, 3, 4, r)
        cv.pitched_roof(22, FOOT_Y - 15, 3, 4, r)
        cv.rect(14, FOOT_Y - 5, 4, 5, pal["ink"][0])
        cv.put(15, FOOT_Y - 9, gl[3]); cv.put(8, FOOT_Y - 10, gl[2]); cv.put(22, FOOT_Y - 10, gl[2])
    elif era == 5:
        # Industrial clock-brick citadel + twin smokestacks
        cv.shaded_rect(5, FOOT_Y - 12, 22, 12, w)
        cv.shaded_rect(12, FOOT_Y - 19, 8, 7, w)
        cv.rect(7, FOOT_Y - 19, 3, 7, r[1]); cv.put(7, FOOT_Y - 20, tr[3])
        cv.rect(22, FOOT_Y - 19, 3, 7, r[0]); cv.put(22, FOOT_Y - 20, tr[2])
        cv.pitched_roof(cx, FOOT_Y - 19, 5, 4, acc)
        cv.rect(14, FOOT_Y - 17, 4, 4, gl[2]); cv.put(15, FOOT_Y - 16, pal["ink"][0])
        for wx in (8, 12, 18, 22):
            cv.rect(wx, FOOT_Y - 8, 2, 3, gl[2])
        cv.rect(14, FOOT_Y - 5, 4, 5, pal["ink"][0])
    elif era == 6:
        # Quantum glass arcology + glowing arc dome
        cv.shaded_rect(6, FOOT_Y - 9, 20, 9, w)
        cv.shaded_rect(10, FOOT_Y - 18, 12, 9, acc)
        cv.dome_roof(cx, FOOT_Y - 18, 6, 4, gl)
        cv.rect(15, FOOT_Y - 25, 2, 4, acc[3])
        for wy in (FOOT_Y - 15, FOOT_Y - 12):
            cv.rect(12, wy, 8, 1, gl[3])
        cv.rect(14, FOOT_Y - 5, 4, 5, pal["ink"][0])
        cv.rect(4, FOOT_Y - 5, 2, 5, acc[2]); cv.rect(26, FOOT_Y - 5, 2, 5, acc[1])
    else:
        # Cosmic zenith citadel with levitating upper halo
        cv.shaded_rect(7, FOOT_Y - 8, 18, 8, w)
        cv.shaded_rect(11, FOOT_Y - 16, 10, 8, acc)
        cv.pitched_roof(cx, FOOT_Y - 16, 6, 7, acc)
        cv.circle_outline(cx, FOOT_Y - 18, 9, 3, gl[3])
        cv.rect(15, FOOT_Y - 27, 2, 5, gl[3])
        cv.put(15, FOOT_Y - 28, hx("#ffffff")); cv.put(16, FOOT_Y - 28, hx("#ffffff"))
        cv.rect(14, FOOT_Y - 4, 4, 4, gl[2])


def draw_elf(cv: Canvas, pal: Dict[str, Tuple[RGBA, RGBA, RGBA, RGBA]], acc: Tuple[RGBA, RGBA, RGBA, RGBA], era: int) -> None:
    cx = 16
    w, r, tr, gl = pal["wall"], pal["roof"], pal["trim"], pal["glow"]
    if era == 1:
        # Living hollow-tree dome
        cv.shaded_rect(11, FOOT_Y - 6, 10, 6, w)
        cv.dome_roof(cx, FOOT_Y - 6, 7, 5, r)
        cv.rect(15, FOOT_Y - 4, 2, 4, pal["ink"][0])
        cv.put(12, FOOT_Y - 4, gl[2]); cv.put(19, FOOT_Y - 4, gl[2])
    elif era == 2:
        # Curved birch pavilion with leaf canopy
        cv.rect(10, FOOT_Y - 9, 2, 9, w[3]); cv.rect(20, FOOT_Y - 9, 2, 9, w[2])
        cv.rect(12, FOOT_Y - 7, 8, 7, w[1])
        cv.dome_roof(cx, FOOT_Y - 9, 9, 6, r)
        cv.put(cx, FOOT_Y - 16, tr[3]); cv.put(15, FOOT_Y - 15, gl[3])
        cv.rect(14, FOOT_Y - 4, 4, 4, pal["ink"][0])
    elif era == 3:
        # Gracefully arched sanctuary + golden crescent tip
        cv.shaded_rect(8, FOOT_Y - 11, 16, 11, w)
        cv.dome_roof(cx, FOOT_Y - 11, 9, 6, r)
        cv.dome_roof(8, FOOT_Y - 8, 3, 4, r)
        cv.dome_roof(24, FOOT_Y - 8, 3, 4, r)
        cv.rect(15, FOOT_Y - 21, 2, 4, tr[3])
        cv.put(14, FOOT_Y - 21, tr[3]); cv.put(17, FOOT_Y - 21, tr[2])
        cv.rect(14, FOOT_Y - 6, 4, 6, gl[1]); cv.rect(15, FOOT_Y - 5, 2, 5, gl[3])
    elif era == 4:
        # Sweeping Elven spire citadel + flanking canopy gazebos
        cv.shaded_rect(11, FOOT_Y - 16, 10, 16, w)
        cv.rect(5, FOOT_Y - 10, 6, 10, w[2]); cv.rect(21, FOOT_Y - 10, 6, 10, w[1])
        cv.dome_roof(8, FOOT_Y - 10, 4, 5, r)
        cv.dome_roof(24, FOOT_Y - 10, 4, 5, r)
        cv.dome_roof(cx, FOOT_Y - 16, 6, 6, r)
        cv.rect(15, FOOT_Y - 26, 2, 5, tr[3])
        cv.put(14, FOOT_Y - 25, tr[3]); cv.put(17, FOOT_Y - 25, gl[3])
        cv.rect(14, FOOT_Y - 7, 4, 7, gl[2]); cv.rect(15, FOOT_Y - 6, 2, 6, pal["ink"][0])
        cv.put(7, FOOT_Y - 6, gl[3]); cv.put(24, FOOT_Y - 6, gl[2])
    elif era == 5:
        # Tall porcelain greenhouse spire with sweeping glass ribs
        cv.shaded_rect(6, FOOT_Y - 10, 20, 10, w)
        cv.shaded_rect(10, FOOT_Y - 19, 12, 9, acc)
        cv.dome_roof(cx, FOOT_Y - 19, 7, 5, r)
        cv.line(10, FOOT_Y - 10, 15, FOOT_Y - 24, tr[3])
        cv.line(22, FOOT_Y - 10, 17, FOOT_Y - 24, tr[2])
        cv.rect(15, FOOT_Y - 27, 2, 4, tr[3])
        cv.rect(13, FOOT_Y - 6, 6, 6, gl[2]); cv.rect(14, FOOT_Y - 5, 4, 5, pal["ink"][0])
    elif era == 6:
        # Crystalline world-tree spire with luminous floating boughs
        cv.shaded_rect(8, FOOT_Y - 8, 16, 8, w)
        cv.shaded_rect(12, FOOT_Y - 19, 8, 11, acc)
        cv.dome_roof(cx, FOOT_Y - 19, 8, 4, gl)
        cv.rect(5, FOOT_Y - 14, 5, 3, r[3]); cv.rect(22, FOOT_Y - 14, 5, 3, r[2])
        cv.rect(15, FOOT_Y - 27, 2, 5, gl[3])
        cv.rect(14, FOOT_Y - 6, 4, 6, gl[2])
    else:
        # Celestial Moon-Tree Arcology
        cv.shaded_rect(8, FOOT_Y - 9, 16, 9, w)
        cv.shaded_rect(12, FOOT_Y - 18, 8, 9, acc)
        cv.dome_roof(cx, FOOT_Y - 18, 9, 5, gl)
        cv.circle_outline(cx, FOOT_Y - 20, 10, 4, tr[3])
        cv.rect(15, FOOT_Y - 28, 2, 6, hx("#ffffff"))
        cv.rect(14, FOOT_Y - 5, 4, 5, gl[3])


def draw_dwarf(cv: Canvas, pal: Dict[str, Tuple[RGBA, RGBA, RGBA, RGBA]], acc: Tuple[RGBA, RGBA, RGBA, RGBA], era: int) -> None:
    cx = 16
    w, r, tr, gl = pal["wall"], pal["roof"], pal["trim"], pal["glow"]
    if era == 1:
        # Squat stone mound bunker with warm forge mouth
        cv.shaded_rect(8, FOOT_Y - 7, 16, 7, w)
        cv.rect(10, FOOT_Y - 9, 12, 2, w[3])
        cv.rect(13, FOOT_Y - 5, 6, 5, pal["ink"][0])
        cv.rect(14, FOOT_Y - 4, 4, 3, gl[2]); cv.put(15, FOOT_Y - 3, gl[3])
    elif era == 2:
        # Stepped basalt vault + brass door arch
        cv.shaded_rect(6, FOOT_Y - 9, 20, 9, w)
        cv.shaded_rect(9, FOOT_Y - 12, 14, 3, r)
        cv.rect(12, FOOT_Y - 6, 8, 6, tr[2])
        cv.rect(13, FOOT_Y - 5, 6, 5, pal["ink"][0])
        cv.rect(14, FOOT_Y - 4, 4, 2, gl[2])
    elif era == 3:
        # Bronze-capped hold + twin short hearth chimneys
        cv.shaded_rect(5, FOOT_Y - 11, 22, 11, w)
        cv.rect(7, FOOT_Y - 16, 3, 5, r[2]); cv.rect(22, FOOT_Y - 16, 3, 5, r[1])
        cv.shaded_rect(9, FOOT_Y - 14, 14, 3, r)
        cv.rect(12, FOOT_Y - 7, 8, 7, tr[2]); cv.rect(13, FOOT_Y - 6, 6, 6, pal["ink"][0])
        cv.rect(14, FOOT_Y - 5, 4, 2, gl[3])
        cv.put(8, FOOT_Y - 17, gl[2]); cv.put(23, FOOT_Y - 17, gl[2])
    elif era == 4:
        # Massive iron-bearded fortress gate + rune monolith face
        cv.shaded_rect(4, FOOT_Y - 14, 24, 14, w)
        cv.shaded_rect(8, FOOT_Y - 18, 16, 4, r)
        for bx in (5, 9, 21, 25):
            cv.rect(bx, FOOT_Y - 16, 2, 2, w[3])
        cv.rect(11, FOOT_Y - 9, 10, 9, tr[2]); cv.rect(13, FOOT_Y - 8, 6, 8, pal["ink"][0])
        cv.rect(14, FOOT_Y - 6, 4, 2, gl[2]); cv.put(15, FOOT_Y - 15, gl[3]); cv.put(16, FOOT_Y - 15, gl[3])
        cv.rect(6, FOOT_Y - 8, 2, 4, gl[2]); cv.rect(24, FOOT_Y - 8, 2, 4, gl[2])
    elif era == 5:
        # Foundry citadel with massive brass gear dome & triple stacks
        cv.shaded_rect(4, FOOT_Y - 13, 24, 13, w)
        for sx in (6, 15, 23):
            cv.rect(sx, FOOT_Y - 22, 3, 9, r[1] if sx > 18 else r[2])
            cv.rect(sx - 1, FOOT_Y - 23, 5, 1, tr[3])
        cv.shaded_rect(10, FOOT_Y - 17, 12, 4, acc)
        cv.rect(12, FOOT_Y - 7, 8, 7, pal["ink"][0])
        cv.rect(13, FOOT_Y - 6, 6, 3, gl[2])
        cv.circle_outline(16, FOOT_Y - 11, 3, 3, tr[3])
    elif era == 6:
        # Deep-core reactor vault + energy conduit ribs
        cv.shaded_rect(4, FOOT_Y - 12, 24, 12, w)
        cv.shaded_rect(8, FOOT_Y - 20, 16, 8, acc)
        cv.rect(11, FOOT_Y - 22, 10, 2, tr[3])
        cv.rect(13, FOOT_Y - 17, 6, 4, gl[3])
        cv.rect(5, FOOT_Y - 8, 22, 2, gl[2])
        cv.rect(13, FOOT_Y - 6, 6, 6, pal["ink"][0])
    else:
        # Star-Forge Citadel with golden gyroscope rings
        cv.shaded_rect(5, FOOT_Y - 13, 22, 13, w)
        cv.shaded_rect(9, FOOT_Y - 20, 14, 7, acc)
        cv.circle_outline(cx, FOOT_Y - 21, 9, 4, tr[3])
        cv.rect(13, FOOT_Y - 18, 6, 5, gl[3])
        cv.rect(15, FOOT_Y - 28, 2, 6, gl[3])
        cv.rect(13, FOOT_Y - 6, 6, 6, pal["ink"][0])


def draw_orc(cv: Canvas, pal: Dict[str, Tuple[RGBA, RGBA, RGBA, RGBA]], acc: Tuple[RGBA, RGBA, RGBA, RGBA], era: int) -> None:
    cx = 16
    w, r, tr, gl = pal["wall"], pal["roof"], pal["trim"], pal["glow"]
    if era == 1:
        # Spiked hide tent + bone rib poles
        cv.pitched_roof(cx, FOOT_Y - 1, 8, 9, r)
        cv.line(9, FOOT_Y - 1, 14, FOOT_Y - 12, tr[3])
        cv.line(23, FOOT_Y - 1, 18, FOOT_Y - 12, tr[2])
        cv.rect(14, FOOT_Y - 4, 4, 4, pal["ink"][0])
    elif era == 2:
        # Timber palisade war-hut + crossed tusks
        cv.shaded_rect(8, FOOT_Y - 7, 16, 7, w)
        cv.pitched_roof(cx, FOOT_Y - 7, 9, 7, r)
        cv.line(7, FOOT_Y - 11, 13, FOOT_Y - 17, tr[3])
        cv.line(25, FOOT_Y - 11, 19, FOOT_Y - 17, tr[2])
        for sx in (5, 26):
            cv.rect(sx, FOOT_Y - 7, 2, 7, w[2]); cv.put(sx, FOOT_Y - 8, tr[3])
        cv.rect(14, FOOT_Y - 4, 4, 4, pal["ink"][0])
    elif era == 3:
        # Spiked stronghold + skull totem + iron braziers
        cv.shaded_rect(6, FOOT_Y - 10, 20, 10, w)
        cv.pitched_roof(cx, FOOT_Y - 10, 11, 7, r)
        cv.line(6, FOOT_Y - 10, 4, FOOT_Y - 19, tr[3])
        cv.line(26, FOOT_Y - 10, 28, FOOT_Y - 19, tr[2])
        cv.rect(14, FOOT_Y - 21, 4, 4, tr[3]); cv.put(15, FOOT_Y - 19, gl[2]); cv.put(16, FOOT_Y - 19, gl[2])
        cv.rect(14, FOOT_Y - 5, 4, 5, pal["ink"][0])
        cv.put(8, FOOT_Y - 6, gl[3]); cv.put(23, FOOT_Y - 6, gl[3])
    elif era == 4:
        # Brutal jagged war-fortress with vertical palisade ribs, crimson banner & skull keystone
        cv.shaded_rect(5, FOOT_Y - 13, 22, 13, w)
        for rx in (8, 12, 19, 23):
            cv.rect(rx, FOOT_Y - 13, 1, 13, w[0])
        for sx in (5, 9, 13, 18, 22, 26):
            cv.line(sx, FOOT_Y - 13, sx, FOOT_Y - 17, tr[3] if sx < 16 else tr[2])
        cv.pitched_roof(cx, FOOT_Y - 13, 8, 8, r)
        cv.line(10, FOOT_Y - 16, 7, FOOT_Y - 23, tr[3])
        cv.line(22, FOOT_Y - 16, 25, FOOT_Y - 23, tr[2])
        cv.rect(14, FOOT_Y - 13, 4, 3, tr[3])
        cv.put(15, FOOT_Y - 11, pal["ink"][0]); cv.put(16, FOOT_Y - 11, pal["ink"][0])
        cv.rect(7, FOOT_Y - 10, 3, 5, hx("#a82c26")); cv.put(7, FOOT_Y - 10, hx("#df5846"))
        cv.rect(22, FOOT_Y - 10, 3, 5, hx("#7c1e1c")); cv.put(22, FOOT_Y - 10, hx("#a82c26"))
        cv.rect(13, FOOT_Y - 6, 6, 6, pal["ink"][0])
        cv.rect(6, FOOT_Y - 7, 3, 2, gl[2]); cv.rect(23, FOOT_Y - 7, 3, 2, gl[2])
    elif era == 5:
        # Iron scrap-bastion with riveted smokestacks & huge spikes
        cv.shaded_rect(4, FOOT_Y - 14, 24, 14, w)
        cv.shaded_rect(10, FOOT_Y - 20, 12, 6, acc)
        cv.rect(5, FOOT_Y - 22, 4, 8, pal["ink"][2]); cv.rect(23, FOOT_Y - 22, 4, 8, pal["ink"][1])
        cv.line(10, FOOT_Y - 20, 16, FOOT_Y - 27, tr[3])
        cv.line(22, FOOT_Y - 20, 16, FOOT_Y - 27, tr[2])
        cv.rect(13, FOOT_Y - 6, 6, 6, gl[1]); cv.rect(14, FOOT_Y - 5, 4, 5, pal["ink"][0])
        cv.put(6, FOOT_Y - 23, gl[3]); cv.put(24, FOOT_Y - 23, gl[3])
    elif era == 6:
        # Mech-warlord fortress with claw-antennas & plasma furnace
        cv.shaded_rect(5, FOOT_Y - 12, 22, 12, w)
        cv.shaded_rect(9, FOOT_Y - 20, 14, 8, acc)
        cv.line(9, FOOT_Y - 20, 4, FOOT_Y - 27, tr[3])
        cv.line(23, FOOT_Y - 20, 28, FOOT_Y - 27, tr[2])
        cv.rect(13, FOOT_Y - 16, 6, 4, gl[3])
        cv.rect(13, FOOT_Y - 6, 6, 6, pal["ink"][0])
    else:
        # Star-Breaker spiked dread-citadel
        cv.shaded_rect(5, FOOT_Y - 11, 22, 11, w)
        cv.shaded_rect(10, FOOT_Y - 19, 12, 8, acc)
        cv.circle_outline(cx, FOOT_Y - 20, 10, 4, gl[2])
        for sx in (5, 11, 21, 27):
            cv.line(sx, FOOT_Y - 14, sx + (-2 if sx < 16 else 2), FOOT_Y - 27, tr[3])
        cv.rect(14, FOOT_Y - 26, 4, 6, gl[3])
        cv.rect(13, FOOT_Y - 5, 6, 5, pal["ink"][0])


def draw_demon(cv: Canvas, pal: Dict[str, Tuple[RGBA, RGBA, RGBA, RGBA]], acc: Tuple[RGBA, RGBA, RGBA, RGBA], era: int) -> None:
    cx = 16
    w, r, tr, gl = pal["wall"], pal["roof"], pal["trim"], pal["glow"]
    if era == 1:
        # Obsidian shard altar with lava fissure
        cv.pitched_roof(cx, FOOT_Y - 1, 7, 10, w)
        cv.rect(15, FOOT_Y - 6, 2, 6, gl[2]); cv.put(15, FOOT_Y - 4, gl[3])
    elif era == 2:
        # Horned obsidian shrine + ember pits
        cv.shaded_rect(10, FOOT_Y - 9, 12, 9, w)
        cv.line(10, FOOT_Y - 9, 7, FOOT_Y - 15, r[3])
        cv.line(22, FOOT_Y - 9, 25, FOOT_Y - 15, r[2])
        cv.rect(14, FOOT_Y - 6, 4, 6, gl[1]); cv.rect(15, FOOT_Y - 5, 2, 5, gl[3])
        cv.put(6, FOOT_Y - 2, gl[2]); cv.put(25, FOOT_Y - 2, gl[2])
    elif era == 3:
        # Jagged twin-spired temple with crimson arch
        cv.shaded_rect(7, FOOT_Y - 11, 18, 11, w)
        cv.pitched_roof(10, FOOT_Y - 11, 3, 8, r)
        cv.pitched_roof(22, FOOT_Y - 11, 3, 8, r)
        cv.rect(14, FOOT_Y - 7, 4, 7, gl[2]); cv.rect(15, FOOT_Y - 6, 2, 6, gl[3])
        cv.rect(13, FOOT_Y - 12, 6, 2, acc[2])
    elif era == 4:
        # Iconic horned obsidian citadel + shoulder buttresses + blazing lava arch
        cv.shaded_rect(6, FOOT_Y - 10, 4, 10, w)
        cv.shaded_rect(22, FOOT_Y - 10, 4, 10, w)
        cv.shaded_rect(9, FOOT_Y - 15, 14, 15, w)
        cv.line(9, FOOT_Y - 15, 5, FOOT_Y - 24, r[3]); cv.line(10, FOOT_Y - 15, 6, FOOT_Y - 24, r[2])
        cv.line(22, FOOT_Y - 15, 26, FOOT_Y - 24, r[2]); cv.line(21, FOOT_Y - 15, 25, FOOT_Y - 24, r[1])
        cv.pitched_roof(cx, FOOT_Y - 15, 6, 7, r)
        cv.rect(13, FOOT_Y - 9, 6, 9, r[0])
        cv.rect(14, FOOT_Y - 8, 4, 8, gl[1]); cv.rect(15, FOOT_Y - 7, 2, 7, gl[3])
        cv.put(11, FOOT_Y - 11, gl[3]); cv.put(20, FOOT_Y - 11, gl[2])
        cv.put(7, FOOT_Y - 11, gl[2]); cv.put(24, FOOT_Y - 11, gl[2])
    elif era == 5:
        # Hell-iron forge spire with glowing molten core
        cv.shaded_rect(6, FOOT_Y - 12, 20, 12, w)
        cv.shaded_rect(10, FOOT_Y - 21, 12, 9, acc)
        cv.line(8, FOOT_Y - 12, 4, FOOT_Y - 23, r[3])
        cv.line(24, FOOT_Y - 12, 28, FOOT_Y - 23, r[2])
        cv.rect(13, FOOT_Y - 18, 6, 4, gl[3])
        cv.rect(14, FOOT_Y - 7, 4, 7, gl[2])
    elif era == 6:
        # Void-rift monolith with levitating shard ring
        cv.shaded_rect(9, FOOT_Y - 19, 14, 19, w)
        cv.rect(12, FOOT_Y - 23, 8, 4, acc[2])
        cv.rect(5, FOOT_Y - 17, 2, 5, gl[2]); cv.rect(25, FOOT_Y - 17, 2, 5, gl[2])
        cv.rect(14, FOOT_Y - 14, 4, 14, gl[2]); cv.rect(15, FOOT_Y - 12, 2, 12, gl[3])
    else:
        # Abyssal Star-Crown Citadel
        cv.shaded_rect(8, FOOT_Y - 16, 16, 16, w)
        cv.pitched_roof(cx, FOOT_Y - 16, 7, 8, acc)
        cv.circle_outline(cx, FOOT_Y - 20, 10, 4, gl[2])
        cv.line(8, FOOT_Y - 16, 3, FOOT_Y - 27, r[3])
        cv.line(24, FOOT_Y - 16, 29, FOOT_Y - 27, r[2])
        cv.rect(14, FOOT_Y - 9, 4, 9, gl[3])


def draw_dragon(cv: Canvas, pal: Dict[str, Tuple[RGBA, RGBA, RGBA, RGBA]], acc: Tuple[RGBA, RGBA, RGBA, RGBA], era: int) -> None:
    cx = 16
    w, r, tr, gl = pal["wall"], pal["roof"], pal["trim"], pal["glow"]
    if era == 1:
        # Sun-stone roost nest & glowing egg
        cv.shaded_rect(9, FOOT_Y - 5, 14, 5, w)
        cv.rect(14, FOOT_Y - 8, 4, 4, gl[2]); cv.put(15, FOOT_Y - 7, gl[3])
    elif era == 2:
        # Two-step gold ziggurat roost
        cv.shaded_rect(7, FOOT_Y - 5, 18, 5, w)
        cv.shaded_rect(10, FOOT_Y - 10, 12, 5, r)
        cv.rect(14, FOOT_Y - 4, 4, 4, pal["ink"][0])
        cv.put(15, FOOT_Y - 11, gl[3]); cv.put(16, FOOT_Y - 11, gl[3])
    elif era == 3:
        # Three-tier solar ziggurat + flame bowls
        cv.shaded_rect(6, FOOT_Y - 5, 20, 5, w)
        cv.shaded_rect(9, FOOT_Y - 10, 14, 5, w)
        cv.shaded_rect(12, FOOT_Y - 15, 8, 5, r)
        cv.put(6, FOOT_Y - 7, gl[3]); cv.put(25, FOOT_Y - 7, gl[3])
        cv.rect(14, FOOT_Y - 5, 4, 5, tr[1]); cv.rect(15, FOOT_Y - 4, 2, 4, pal["ink"][0])
    elif era == 4:
        # Monumental winged sun-temple with sturdy 2px golden wing-arches!
        cv.shaded_rect(5, FOOT_Y - 5, 22, 5, w)
        cv.shaded_rect(8, FOOT_Y - 11, 16, 6, w)
        cv.shaded_rect(12, FOOT_Y - 17, 8, 6, r)
        for dy in (0, 1):
            cv.line(8, FOOT_Y - 10 - dy, 3, FOOT_Y - 18 - dy, r[3] if dy == 1 else r[2])
            cv.line(24, FOOT_Y - 10 - dy, 29, FOOT_Y - 18 - dy, r[2] if dy == 1 else r[1])
        cv.line(4, FOOT_Y - 17, 8, FOOT_Y - 13, tr[3])
        cv.line(28, FOOT_Y - 17, 24, FOOT_Y - 13, tr[2])
        cv.rect(14, FOOT_Y - 6, 4, 6, gl[1]); cv.rect(15, FOOT_Y - 5, 2, 5, gl[3])
        cv.put(15, FOOT_Y - 19, gl[3]); cv.put(16, FOOT_Y - 19, gl[3])
    elif era == 5:
        # Gilded sky-aerie with copper turbine rings
        cv.shaded_rect(5, FOOT_Y - 6, 22, 6, w)
        cv.shaded_rect(9, FOOT_Y - 14, 14, 8, acc)
        cv.shaded_rect(12, FOOT_Y - 21, 8, 7, r)
        cv.line(9, FOOT_Y - 14, 2, FOOT_Y - 20, r[3])
        cv.line(23, FOOT_Y - 14, 30, FOOT_Y - 20, r[2])
        cv.rect(14, FOOT_Y - 18, 4, 4, gl[3])
        cv.rect(14, FOOT_Y - 5, 4, 5, pal["ink"][0])
    elif era == 6:
        # Solar-core dragon spire with radiant energy wings
        cv.shaded_rect(6, FOOT_Y - 6, 20, 6, w)
        cv.shaded_rect(10, FOOT_Y - 18, 12, 12, acc)
        cv.line(10, FOOT_Y - 14, 2, FOOT_Y - 24, gl[3])
        cv.line(22, FOOT_Y - 14, 30, FOOT_Y - 24, gl[2])
        cv.dome_roof(cx, FOOT_Y - 18, 5, 4, gl)
        cv.rect(14, FOOT_Y - 6, 4, 6, gl[2])
    else:
        # Astral Sun-Wyrm Citadel
        cv.shaded_rect(6, FOOT_Y - 6, 20, 6, w)
        cv.shaded_rect(10, FOOT_Y - 17, 12, 11, r)
        cv.circle_outline(cx, FOOT_Y - 18, 11, 5, gl[3])
        cv.line(10, FOOT_Y - 15, 2, FOOT_Y - 26, acc[3])
        cv.line(22, FOOT_Y - 15, 30, FOOT_Y - 26, acc[2])
        cv.rect(15, FOOT_Y - 28, 2, 7, hx("#ffffff"))
        cv.rect(14, FOOT_Y - 5, 4, 5, gl[3])


DRAW_RACE = {
    "human": draw_human,
    "elf": draw_elf,
    "dwarf": draw_dwarf,
    "orc": draw_orc,
    "demon": draw_demon,
    "dragon": draw_dragon,
}


# ---------------- Path Attachments (12 variants: unaligned + 6 base + 5 hybrid!) ----------------

def apply_path_overlay(cv: Canvas, path: str, era: int) -> None:
    top_y = cv.find_top_y(8, 24)
    if path == "unaligned":
        # Grounded royal banner pole anchored near the right edge of the building
        if era >= 2:
            rx = min(28, cv.find_edge_x("right", FOOT_Y - 8, FOOT_Y) + 1)
            pole_h = min(14, FOOT_Y - top_y + 2)
            cv.rect(rx, FOOT_Y - pole_h, 1, pole_h, hx("#4e3824"))
            cv.rect(rx + 1, FOOT_Y - pole_h, 3, 2, hx("#dab46c"))
        return

    acc = PATH_ACCENTS[path]
    if path in HYBRID_PARENTS:
        pa, pb = HYBRID_PARENTS[path]
        _attach_single_motif(cv, pa, PATH_ACCENTS[pa], era, top_y, side="left")
        _attach_single_motif(cv, pb, PATH_ACCENTS[pb], era, top_y, side="right")
        # Hybrid crown jewel anchored directly above the real roof apex (never floating in space!)
        jy = maxi(2, top_y - 3)
        cv.rect(15, jy, 2, 2, acc[3])
        cv.put(14, jy + 1, acc[2]); cv.put(17, jy + 1, acc[2])
        cv.put(15, jy + 2, acc[1]); cv.put(16, jy + 2, acc[1])
        return

    _attach_single_motif(cv, path, acc, era, top_y, side="both")


def _attach_single_motif(cv: Canvas, motif: str, acc: Tuple[RGBA, RGBA, RGBA, RGBA], era: int, top_y: int, side: str) -> None:
    mid_y = maxi(6, (top_y + FOOT_Y) // 2)
    do_l = side in ("left", "both")
    do_r = side in ("right", "both")
    lx = maxi(2, cv.find_edge_x("left", top_y + 2, FOOT_Y) - 2)
    rx = min(29, cv.find_edge_x("right", top_y + 2, FOOT_Y) + 2)
    mast_h = min(18, maxi(7, FOOT_Y - top_y + 1))

    if motif == "magic":
        # Hovering violet crystal prism tethered just 1-2px beside the roof edge
        if do_l:
            cv.rect(lx, mid_y - 2, 2, 3, acc[2]); cv.put(lx, mid_y - 3, acc[3]); cv.put(lx + 1, mid_y + 1, acc[1])
        if do_r:
            cv.rect(rx - 1, mid_y - 2, 2, 3, acc[2]); cv.put(rx, mid_y - 3, acc[3]); cv.put(rx - 1, mid_y + 1, acc[1])
    elif motif == "cultivation":
        # Floating jade spirit pearl aligned close to the eaves
        if do_l:
            cv.rect(lx - 1, mid_y - 1, 3, 2, acc[2]); cv.put(lx, mid_y - 2, acc[3]); cv.put(lx, mid_y + 1, acc[1])
        if do_r:
            cv.rect(rx - 1, mid_y - 1, 3, 2, acc[1]); cv.put(rx, mid_y - 2, acc[3]); cv.put(rx, mid_y + 1, acc[2])
    elif motif == "martial_arts":
        # Grounded crimson war banners planted firmly on FOOT_Y
        if do_l:
            cv.rect(lx, FOOT_Y - mast_h, 1, mast_h, hx("#543a24"))
            cv.rect(maxi(0, lx - 2), FOOT_Y - mast_h + 1, 2, 4, acc[2]); cv.put(maxi(0, lx - 2), FOOT_Y - mast_h + 1, acc[3])
        if do_r:
            cv.rect(rx, FOOT_Y - mast_h, 1, mast_h, hx("#543a24"))
            cv.rect(min(30, rx + 1), FOOT_Y - mast_h + 1, 2, 4, acc[2]); cv.put(min(31, rx + 2), FOOT_Y - mast_h + 1, acc[3])
    elif motif == "technology":
        # Grounded steel antenna mast with glowing cyan dish tip
        if do_l:
            cv.rect(lx, FOOT_Y - mast_h, 1, mast_h, acc[1])
            cv.rect(maxi(0, lx - 1), FOOT_Y - mast_h, 3, 2, acc[3]); cv.put(lx, FOOT_Y - mast_h + 1, acc[2])
        if do_r:
            cv.rect(rx, FOOT_Y - mast_h, 1, mast_h, acc[1])
            cv.rect(min(29, rx - 1), FOOT_Y - mast_h, 3, 2, acc[3]); cv.put(rx, FOOT_Y - mast_h + 1, acc[2])
    elif motif == "steampunk":
        # Grounded copper boiler smokestack (left) & brass cogwheel (right)
        stack_h = min(14, maxi(6, FOOT_Y - top_y))
        if do_l:
            cv.rect(maxi(1, lx - 1), FOOT_Y - stack_h, 3, stack_h, acc[1])
            cv.rect(maxi(1, lx - 1), FOOT_Y - stack_h, 3, 1, acc[3])
            cv.put(lx, FOOT_Y - stack_h - 2, hx("#d8d4cc"))
        if do_r:
            cv.rect(min(27, rx - 1), FOOT_Y - 5, 3, 5, acc[1])
            cv.circle_outline(min(28, rx), FOOT_Y - 6, 2, 2, acc[3]); cv.put(min(28, rx), FOOT_Y - 6, acc[0])
    elif motif == "biology":
        # Grounded living vine rising from FOOT_Y into glowing emerald spore bulb
        if do_l:
            cv.line(min(15, lx + 2), FOOT_Y - 1, lx, mid_y, acc[1])
            cv.rect(maxi(1, lx - 1), mid_y - 2, 3, 3, acc[2]); cv.put(lx, mid_y - 2, acc[3])
        if do_r:
            cv.line(maxi(16, rx - 2), FOOT_Y - 1, rx, mid_y, acc[0])
            cv.rect(min(28, rx - 1), mid_y - 2, 3, 3, acc[2]); cv.put(rx, mid_y - 2, acc[3])


def maxi(a: int, b: int) -> int:
    return a if a >= b else b


def bake_capitals() -> Dict[str, object]:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    total_sprites = 0
    unique_hashes = set()
    manifest = {
        "cell_w": CELL_W,
        "cell_h": CELL_H,
        "foot_y": FOOT_Y,
        "races": RACES,
        "paths": PATHS,
        "eras": ERAS,
        "atlases": {},
    }

    for race in RACES:
        sheet = Image.new("RGBA", (CELL_W * len(PATHS), CELL_H * len(ERAS)), T)
        pal = RACE_PALETTES[race]
        draw_fn = DRAW_RACE[race]
        for row_i, era in enumerate(ERAS):
            for col_i, path in enumerate(PATHS):
                cv = Canvas(CELL_W, CELL_H)
                acc = PATH_ACCENTS[path]
                draw_fn(cv, pal, acc, era)
                apply_path_overlay(cv, path, era)
                sprite = cv.apply_selective_outline(pal["ink"][0], pal["ink"][2])
                # Verify binary alpha strictly
                raw = bytes(sprite.tobytes())
                for a_i in range(3, len(raw), 4):
                    assert raw[a_i] in (0, 255), f"Partial alpha in {race}/{era}/{path}"
                unique_hashes.add(hash(raw))
                sheet.paste(sprite, (col_i * CELL_W, row_i * CELL_H))
                total_sprites += 1

        out_path = OUT_DIR / f"cap_{race}.png"
        sheet.save(out_path)
        manifest["atlases"][race] = f"res://assets/sprites/buildings/modular/cap_{race}.png"

    manifest["total_capitals"] = total_sprites
    manifest["unique_capital_hashes"] = len(unique_hashes)
    (OUT_DIR / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(f"BAKED: {total_sprites} capitals across {len(RACES)} atlases ({len(unique_hashes)} unique sprites)")
    return manifest


def write_preview_sheet(out_path: Path) -> None:
    """Renders a crisp 2x showcase sheet comparing all 6 races across Eras 1, 4, 7 & key paths."""
    sample_paths = ["unaligned", "magic", "cultivation", "technology", "steampunk", "magitech"]
    sample_eras = [1, 4, 7]
    zoom = 2
    pad = 4
    cols = len(sample_paths)
    rows = len(RACES) * len(sample_eras)
    cell_px_w = CELL_W * zoom + pad
    cell_px_h = CELL_H * zoom + pad
    bg = hx("#4e8f48")  # World grass ground for true in-game visual contrast!
    sheet = Image.new("RGBA", (cols * cell_px_w + pad, rows * cell_px_h + pad), bg)

    r_idx = 0
    for race in RACES:
        atlas = Image.open(OUT_DIR / f"cap_{race}.png").convert("RGBA")
        for era in sample_eras:
            ey = (era - 1) * CELL_H
            for ci, path in enumerate(sample_paths):
                px_col = PATHS.index(path) * CELL_W
                crop = atlas.crop((px_col, ey, px_col + CELL_W, ey + CELL_H))
                big = crop.resize((CELL_W * zoom, CELL_H * zoom), Image.NEAREST)
                sheet.paste(big, (pad + ci * cell_px_w, pad + r_idx * cell_px_h), big)
            r_idx += 1

    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path)
    print(f"PREVIEW: {out_path}")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", type=str, default="")
    args = ap.parse_args()
    bake_capitals()
    if args.preview:
        write_preview_sheet(Path(args.preview))


if __name__ == "__main__":
    main()
