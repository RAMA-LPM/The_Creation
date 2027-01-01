#!/usr/bin/env python3
"""Deterministic pixel-art UI & logo baker for The Creation (Aporla Studio).

Outputs crisp nearest-neighbor RGBA8 PNG assets (strictly alpha 0 or 255) into assets/ui/:
- title_logo.png: Hand-crafted carved gold/bronze pixel-art "THE CREATION" emblem + mini world crest
- aporla_logo.png: Hand-crafted "APORLA STUDIO" sunrise-peak pixel crest + bold pixel wordmark
- btn_{amber,timber,crimson}_{normal,hover,pressed}.png: 24x24 9-slice beveled wood/brass game buttons
"""

from __future__ import annotations

from pathlib import Path
from typing import Dict, List, Tuple

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "ui"
RGBA = Tuple[int, int, int, int]
T: RGBA = (0, 0, 0, 0)


def hx(h: str, a: int = 255) -> RGBA:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


# Chunky handcrafted 6x7 pixel block glyphs (bold, heavy horizontal bars, zero generic thin sans)
GLYPHS: Dict[str, List[str]] = {
    "A": ["011110", "110011", "110011", "111111", "110011", "110011", "110011"],
    "C": ["011111", "110000", "110000", "110000", "110000", "110000", "011111"],
    "D": ["111100", "110011", "110011", "110011", "110011", "110011", "111100"],
    "E": ["111111", "110000", "110000", "111110", "110000", "110000", "111111"],
    "H": ["110011", "110011", "110011", "111111", "110011", "110011", "110011"],
    "I": ["111111", "001100", "001100", "001100", "001100", "001100", "111111"],
    "L": ["110000", "110000", "110000", "110000", "110000", "110000", "111111"],
    "N": ["110011", "111011", "111111", "110111", "110011", "110011", "110011"],
    "O": ["011110", "110011", "110011", "110011", "110011", "110011", "011110"],
    "P": ["111110", "110011", "110011", "111110", "110000", "110000", "110000"],
    "R": ["111110", "110011", "110011", "111110", "110110", "110011", "110011"],
    "S": ["011111", "110000", "110000", "011110", "000011", "000011", "111110"],
    "T": ["111111", "001100", "001100", "001100", "001100", "001100", "001100"],
    "U": ["110011", "110011", "110011", "110011", "110011", "110011", "011110"],
    " ": ["000", "000", "000", "000", "000", "000", "000"],
}


def render_wordmark(
    text: str,
    ramp: List[RGBA],
    ext_col: RGBA,
    ink_col: RGBA,
    scale: int = 1,
    spacing: int = 1,
    ext_depth: int = 2,
) -> Image.Image:
    # Build raw 1px bitmap mask
    cols: List[List[int]] = []
    for ch in text:
        g = GLYPHS[ch]
        w = len(g[0])
        for x in range(w):
            cols.append([1 if g[y][x] == "1" else 0 for y in range(7)])
        for _ in range(spacing):
            cols.append([0] * 7)
    if spacing > 0:
        cols = cols[:-spacing]
    bw, bh = len(cols), 7
    sw, sh = bw * scale, bh * scale
    pad = 2 * scale
    iw = sw + pad * 2
    ih = sh + pad * 2 + ext_depth * scale
    mask = [[False] * iw for _ in range(ih)]
    for x in range(bw):
        for y in range(bh):
            if cols[x][y]:
                for sx in range(scale):
                    for sy in range(scale):
                        mask[pad + y * scale + sy][pad + x * scale + sx] = True

    img = Image.new("RGBA", (iw, ih), T)
    px = img.load()

    # 1. Draw deep extruded drop face (warm bronze/umber 3D block depth)
    for d in range(ext_depth * scale, 0, -1):
        for y in range(ih):
            for x in range(iw):
                if mask[y][x] and y + d < ih:
                    px[x, y + d] = ext_col

    # 2. Draw vertical hue-shifted face ramp (top sunlit highlight -> bottom warm bronze)
    for y in range(ih):
        for x in range(iw):
            if mask[y][x]:
                row_norm = (y - pad) / max(1, sh - 1)
                idx = min(len(ramp) - 1, max(0, int(row_norm * len(ramp))))
                px[x, y] = ramp[idx]

    # 3. Selective 1px dark crisp outline around silhouette + bottom extrusion
    solid = [[px[x, y][3] > 0 for x in range(iw)] for y in range(ih)]
    for y in range(ih):
        for x in range(iw):
            if solid[y][x]:
                continue
            touch = False
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    if dx == 0 and dy == 0:
                        continue
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < iw and 0 <= ny < ih and solid[ny][nx]:
                        touch = True
                        break
                if touch:
                    break
            if touch:
                px[x, y] = ink_col
    return img


def bake_title_logo() -> None:
    # Carved miniature living world crest (green isle + blue sea + sunlit gold halo)
    crest_art = [
        "........yy........",
        "......yyYYyy......",
        ".....yYwwwwYy.....",
        "....yYwbGGbwYy....",
        "..gg.YwbGGbwY.gg..",
        ".gGGg.bGGGGb.gGGg.",
        "..gg..bBGGbb..gg..",
        "......bBBBBb......",
        ".......bbbb.......",
    ]
    cpal = {
        "y": hx("#d89428"), "Y": hx("#f8d868"), "w": hx("#fff8de"),
        "b": hx("#2268a8"), "B": hx("#5cb6d6"),
        "g": hx("#2e7a3a"), "G": hx("#6ec454"),
    }
    cw, ch = len(crest_art[0]), len(crest_art)
    crest = Image.new("RGBA", (cw + 2, ch + 2), T)
    cpx = crest.load()
    ink = hx("#1e1416")
    for y, row in enumerate(crest_art):
        for x, chv in enumerate(row):
            if chv in cpal:
                cpx[x + 1, y + 1] = cpal[chv]
    # outline crest
    sol = [[cpx[x, y][3] > 0 for x in range(cw + 2)] for y in range(ch + 2)]
    for y in range(ch + 2):
        for x in range(cw + 2):
            if not sol[y][x]:
                if any(
                    0 <= x + dx < cw + 2 and 0 <= y + dy < ch + 2 and sol[y + dy][x + dx]
                    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1))
                ):
                    cpx[x, y] = ink
    crest2 = crest.resize((crest.width * 2, crest.height * 2), Image.Resampling.NEAREST)

    the_img = render_wordmark(
        "THE",
        [hx("#fff8dc"), hx("#f4dfa8"), hx("#cfb176")],
        hx("#523420"),
        ink,
        scale=2,
        spacing=2,
        ext_depth=1,
    )
    creation_img = render_wordmark(
        "CREATION",
        [hx("#fff6c4"), hx("#fae06e"), hx("#f0bc42"), hx("#d68e28"), hx("#b0681e")],
        hx("#4e2616"),
        ink,
        scale=3,
        spacing=1,
        ext_depth=2,
    )

    tw = max(creation_img.width, the_img.width + crest2.width + 20) + 12
    th = crest2.height + the_img.height + creation_img.height + 6
    canvas = Image.new("RGBA", (tw, th), T)
    # Place mini world crest cleanly above THE with breathing room, then bold CREATION below
    canvas.alpha_composite(crest2, ((tw - crest2.width) // 2, 0))
    canvas.alpha_composite(the_img, ((tw - the_img.width) // 2, crest2.height + 2))
    canvas.alpha_composite(creation_img, ((tw - creation_img.width) // 2, crest2.height + the_img.height + 0))
    # Tiny crisp corner glint stars (4-connected crosses)
    glints = [(14, crest2.height + 16, hx("#fff6c8")), (tw - 16, crest2.height + 24, hx("#fae06e"))]
    gpx = canvas.load()
    for gx, gy, gc in glints:
        for dx, dy in ((0, 0), (-1, 0), (1, 0), (0, -1), (0, 1)):
            if 0 <= gx + dx < tw and 0 <= gy + dy < th:
                gpx[gx + dx, gy + dy] = gc
    canvas.save(OUT_DIR / "title_logo.png")


def bake_aporla_logo() -> None:
    # Clean iconic golden pixel-art compass/seed crest (unmistakable, zero pareidolia eyes!)
    emblem = [
        "..........Y..........",
        ".........yYy.........",
        ".........YMY.........",
        "....y....YMY....y....",
        ".....y...YMY...y.....",
        "......Y..YMY..Y......",
        "....y..yYwwYy..y.....",
        "....Y.yYwMMwYy.Y.....",
        "YYYMMYYwMwwMwYYMMYYYY",
        "....Y.yYwMMwYy.Y.....",
        "....y..yYwwYy..y.....",
        "......Y..YMY..Y......",
        ".....y...YMY...y.....",
        "....y....YMY....y....",
        ".........yYy.........",
        "..........Y..........",
    ]
    epal = {
        "Y": hx("#e8a232"), "y": hx("#a65a1e"),
        "M": hx("#fae078"), "w": hx("#fffbe0"),
    }
    ew, eh = len(emblem[0]), len(emblem)
    em = Image.new("RGBA", (ew + 2, eh + 2), T)
    epx = em.load()
    for y, row in enumerate(emblem):
        for x, chv in enumerate(row):
            if chv in epal:
                epx[x + 1, y + 1] = epal[chv]
    em2 = em.resize((em.width * 3, em.height * 3), Image.Resampling.NEAREST)

    word = render_wordmark(
        "APORLA STUDIO",
        [hx("#fff4d2"), hx("#f4d084"), hx("#d4963c"), hx("#a86428")],
        hx("#3e1e1c"),
        hx("#160e12"),
        scale=2,
        spacing=1,
        ext_depth=1,
    )
    tw = max(em2.width, word.width) + 12
    th = em2.height + word.height + 10
    canvas = Image.new("RGBA", (tw, th), T)
    canvas.alpha_composite(em2, ((tw - em2.width) // 2, 0))
    canvas.alpha_composite(word, ((tw - word.width) // 2, em2.height + 6))
    canvas.save(OUT_DIR / "aporla_logo.png")


def bake_button(name: str, top_lit: RGBA, face: RGBA, bottom_lip: RGBA, border_outer: RGBA, border_inner: RGBA, rivet: RGBA, pressed: bool = False) -> None:
    w, h = 24, 24
    img = Image.new("RGBA", (w, h), T)
    px = img.load()
    # Chamfered pixel corners (cut 4 corner pixels)
    for y in range(h):
        for x in range(w):
            is_corner = (x in (0, w - 1) and y in (0, h - 1))
            if is_corner:
                continue
            if x == 0 or x == w - 1 or y == 0 or y == h - 1:
                px[x, y] = border_outer
            elif pressed:
                # Pressed sinks down: dark inner lip at top, flat face below
                if y == 1:
                    px[x, y] = bottom_lip
                elif y == 2:
                    px[x, y] = border_inner
                elif y == h - 2:
                    px[x, y] = border_inner
                elif x == 1 or x == w - 2:
                    px[x, y] = border_inner
                else:
                    px[x, y] = face
            else:
                if y == 1:
                    px[x, y] = top_lit
                elif y == h - 2 or y == h - 3:
                    px[x, y] = bottom_lip
                elif x == 1:
                    px[x, y] = top_lit
                elif x == w - 2:
                    px[x, y] = border_inner
                else:
                    px[x, y] = face
    # Subtle brass/iron corner rivets
    ry_off = 1 if pressed else 0
    for rx, ry in ((3, 3 + ry_off), (w - 4, 3 + ry_off), (3, h - 5 + ry_off), (w - 4, h - 5 + ry_off)):
        px[rx, ry] = rivet
    img.save(OUT_DIR / f"{name}.png")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    bake_title_logo()
    bake_aporla_logo()

    # Warm amber-brass primary button (New World)
    bake_button("btn_amber_normal", hx("#ffe688"), hx("#cc8a24"), hx("#7d4812"), hx("#261610"), hx("#996018"), hx("#fff2b4"), False)
    bake_button("btn_amber_hover", hx("#fff2b4"), hx("#e0a032"), hx("#8e5416"), hx("#261610"), hx("#aa6c1c"), hx("#ffffff"), False)
    bake_button("btn_amber_pressed", hx("#ffe688"), hx("#b0721c"), hx("#683a0e"), hx("#261610"), hx("#885214"), hx("#ffe688"), True)

    # Carved dark oak timber secondary button (Continue / Settings / Credits)
    bake_button("btn_timber_normal", hx("#8a6244"), hx("#4c3324"), hx("#2c1b13"), hx("#1c110d"), hx("#3a2519"), hx("#d6ae62"), False)
    bake_button("btn_timber_hover", hx("#b08056"), hx("#634430"), hx("#382218"), hx("#1c110d"), hx("#4a2e20"), hx("#f4d47c"), False)
    bake_button("btn_timber_pressed", hx("#8a6244"), hx("#3c261b"), hx("#22140e"), hx("#1c110d"), hx("#2e1c14"), hx("#b89048"), True)

    # Weathered brick-crimson Quit button
    bake_button("btn_crimson_normal", hx("#a8524c"), hx("#6b2b2c"), hx("#3e161a"), hx("#1e0c10"), hx("#501e20"), hx("#e0b278"), False)
    bake_button("btn_crimson_hover", hx("#c4685e"), hx("#843838"), hx("#4a1b1e"), hx("#1e0c10"), hx("#642628"), hx("#f4d498"), False)
    bake_button("btn_crimson_pressed", hx("#a8524c"), hx("#562122"), hx("#301014"), hx("#1e0c10"), hx("#42181a"), hx("#c89862"), True)

    for p in OUT_DIR.glob("*.png"):
        im = Image.open(p)
        for px in im.get_flattened_data():
            assert px[3] in (0, 255), f"Partial alpha in {p.name}: {px}"
    print("Baked UI pixel-art assets into", OUT_DIR)


if __name__ == "__main__":
    main()
