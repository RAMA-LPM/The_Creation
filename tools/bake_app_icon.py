#!/usr/bin/env python3
"""Deterministic pixel-art application icon baker for The Creation (Aporla Studio).

Outputs:
- assets/icons/icon.png (256x256 nearest-neighbor upscaled from crisp 32x32 emblem)
- assets/icons/icon.ico (multi-size 16/32/48/64/128/256 Windows executable icon)
"""

from __future__ import annotations

import math
from pathlib import Path
from typing import Tuple

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "icons"
RGBA = Tuple[int, int, int, int]
T: RGBA = (0, 0, 0, 0)


def hx(h: str, a: int = 255) -> RGBA:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    S = 32
    img = Image.new("RGBA", (S, S), T)
    px = img.load()

    # Palette (matches splash plum + world_palette.hex + antique brass frame)
    ink = hx("#161016")
    bg_dark = hx("#1c1526")
    bg_mid = hx("#281e38")
    brass_hi = hx("#fae072")
    brass_mid = hx("#cc9230")
    brass_lo = hx("#784c1c")
    ocean_deep = hx("#18487c")
    ocean_mid = hx("#286aa8")
    ocean_lit = hx("#5cb6d6")
    land_dark = hx("#246032")
    land_mid = hx("#449a48")
    land_lit = hx("#82d458")
    cloud = hx("#f2fbff")
    ring_hi = hx("#ffe884")
    ring_mid = hx("#e0a434")
    ring_lo = hx("#9a6422")
    star_hi = hx("#fff8d4")
    star_mid = hx("#f4c848")

    # 1. Rounded beveled badge (opaque cosmic plum-indigo fill + brass frame)
    for y in range(S):
        for x in range(S):
            dx = max(0, 4 - x, x - (S - 5))
            dy = max(0, 4 - y, y - (S - 5))
            corner_d = math.hypot(dx, dy)
            if corner_d > 4.2:
                continue
            if x == 0 or x == S - 1 or y == 0 or y == S - 1 or corner_d > 3.1:
                px[x, y] = ink
            elif x == 1 or y == 1 or x == S - 2 or y == S - 2 or corner_d > 2.0:
                if (x + y) < S:
                    px[x, y] = brass_hi if (x == 1 or y == 1) else brass_mid
                else:
                    px[x, y] = brass_lo
            elif x == 2 or y == 2 or x == S - 3 or y == S - 3 or corner_d > 1.2:
                px[x, y] = ink
            else:
                cd = math.hypot(x - 15.5, y - 15.5)
                px[x, y] = bg_mid if cd < 11.5 else bg_dark

    # Helper to test tilted orbital ring ellipse
    cx, cy = 15.5, 16.0
    ang = -0.42
    ca, sa = math.cos(ang), math.sin(ang)

    def ring_info(x: int, y: int) -> Tuple[bool, bool]:
        rx = (x - cx) * ca + (y - cy) * sa
        ry = -(x - cx) * sa + (y - cy) * ca
        nd = math.hypot(rx / 11.4, ry / 3.6)
        on_ring = 0.90 <= nd <= 1.10
        is_front = ry >= 0.0
        return on_ring, is_front

    # 2. Back half of tilted golden orbital ring
    for y in range(3, S - 3):
        for x in range(3, S - 3):
            on_r, is_front = ring_info(x, y)
            if on_r and not is_front:
                px[x, y] = ring_mid if y < cy else ring_lo

    # 3. Hand-tuned sunlit living pixel planet orb (r = 8.4)
    pr = 8.4
    # Simple iconic world continents inside planet coords (-1..1)
    def is_land(u: float, v: float) -> bool:
        b1 = math.hypot((u + 0.12) / 0.50, (v + 0.10) / 0.42) < 1.0
        b2 = math.hypot((u - 0.36) / 0.28, (v - 0.22) / 0.30) < 1.0
        b3 = math.hypot((u + 0.32) / 0.24, (v + 0.36) / 0.22) < 1.0
        return b1 or b2 or b3

    for y in range(3, S - 3):
        for x in range(3, S - 3):
            dx = x - cx
            dy = y - cy
            d = math.hypot(dx, dy)
            if d <= pr + 1.0 and d > pr:
                px[x, y] = ink
            elif d <= pr:
                z = math.sqrt(max(0.0, 1.0 - (d / pr) ** 2))
                u, v = dx / pr, dy / pr
                # Sun from top-left (-0.58, -0.52, 0.63)
                ndl = max(0.0, u * -0.58 + v * -0.52 + z * 0.63)
                if math.hypot((u + 0.18) / 0.24, (v + 0.56) / 0.12) < 1.0 and ndl > 0.45:
                    px[x, y] = cloud
                elif is_land(u, v):
                    px[x, y] = land_lit if ndl > 0.68 else (land_mid if ndl > 0.36 else land_dark)
                else:
                    px[x, y] = ocean_lit if ndl > 0.72 else (ocean_mid if ndl > 0.34 else ocean_deep)

    # 4. Front half of tilted golden orbital ring (arcs cleanly across planet!)
    for y in range(3, S - 3):
        for x in range(3, S - 3):
            on_r, is_front = ring_info(x, y)
            if on_r and is_front:
                px[x, y] = ring_hi if x < 17 else ring_mid

    # 5. Crisp twinkling compass star (top-right, floating cleanly clear of ring!) & cyan star
    for dx, dy, col in (
        (0, 0, star_hi), (-1, 0, star_mid), (1, 0, star_mid), (0, -1, star_mid), (0, 1, star_mid),
    ):
        px[25 + dx, 6 + dy] = col
    px[6, 25] = hx("#8ee8ff")
    px[5, 25] = hx("#4aa8d8")
    px[7, 25] = hx("#4aa8d8")
    px[6, 24] = hx("#4aa8d8")
    px[6, 26] = hx("#4aa8d8")
    px[6, 6] = hx("#ffe89a")
    px[23, 25] = hx("#706498")

    # Export crisp 256x256 PNG (window icon) and multi-size ICO (Windows .exe)
    png_256 = img.resize((256, 256), Image.Resampling.NEAREST)
    png_256.save(OUT_DIR / "icon.png")

    sizes = [(16, 16), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]
    ico_frames = [img.resize(s, Image.Resampling.NEAREST) for s in sizes]
    ico_frames[-1].save(OUT_DIR / "icon.ico", format="ICO", sizes=sizes, append_images=ico_frames[:-1])
    print("Baked clean icon.png (256x256) and icon.ico (multi-size)!")


if __name__ == "__main__":
    main()
