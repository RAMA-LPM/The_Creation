#!/usr/bin/env python3
"""Reproducible bake script for assets/tiles/world_biome_tiles.png (128x32, 8x2 tiles of 16x16).

Uses ONLY colors from resources/palettes/world_palette.hex (locked 34-color palette).
Draws clustered horizontal/organic pixel patches instead of salt-and-pepper noise so
World View reads crisp and WorldBox-inspired with low orphan counts.

Run from project root:
    python tools/generate_world_tileset.py
"""

import os
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PALETTE_PATH = ROOT / "resources" / "palettes" / "world_palette.hex"
OUT_PATH = ROOT / "assets" / "tiles" / "world_biome_tiles.png"

TILE = 16
COLS = 8
ROWS = 2
W = TILE * COLS
H = TILE * ROWS


def load_palette(path: Path) -> set[str]:
    pal = set()
    for line in path.read_text(encoding="utf-8").splitlines():
        clean = line.strip().lower().lstrip("#")
        if len(clean) == 6 and all(c in "0123456789abcdef" for c in clean):
            pal.add(clean)
    return pal


PALETTE = load_palette(PALETTE_PATH)


def c(hex_str: str) -> tuple[int, int, int, int]:
    key = hex_str.lower().lstrip("#")
    if key not in PALETTE:
        raise ValueError(f"Color #{key} is NOT in locked palette {PALETTE_PATH}")
    return (int(key[0:2], 16), int(key[2:4], 16), int(key[4:6], 16), 255)


def new_canvas(w: int, h: int, fill: tuple[int, int, int, int]) -> list[list[tuple[int, int, int, int]]]:
    return [[fill for _ in range(w)] for _ in range(h)]


def put(img, tx: int, ty: int, lx: int, ly: int, col: tuple[int, int, int, int]) -> None:
    if 0 <= lx < TILE and 0 <= ly < TILE:
        img[ty * TILE + ly][tx * TILE + lx] = col


def fill_tile(img, tx: int, ty: int, col: tuple[int, int, int, int]) -> None:
    for y in range(TILE):
        for x in range(TILE):
            put(img, tx, ty, x, y, col)


def span(img, tx: int, ty: int, x: int, y: int, length: int, col: tuple[int, int, int, int]) -> None:
    for i in range(length):
        put(img, tx, ty, x + i, y, col)


def rect(img, tx: int, ty: int, x: int, y: int, w: int, h: int, col: tuple[int, int, int, int]) -> None:
    for dy in range(h):
        for dx in range(w):
            put(img, tx, ty, x + dx, y + dy, col)


def draw_tree(img, tx: int, ty: int, cx: int, cy: int, deep, mid, lit, trunk) -> None:
    # Crisp clustered 5x5 pixel canopy (top-left light direction) + 2px trunk
    span(img, tx, ty, cx - 1, cy - 2, 3, lit)
    span(img, tx, ty, cx - 2, cy - 1, 3, mid)
    put(img, tx, ty, cx + 1, cy - 1, mid)
    put(img, tx, ty, cx + 2, cy - 1, deep)
    put(img, tx, ty, cx - 1, cy - 2, lit)
    put(img, tx, ty, cx, cy - 2, lit)
    span(img, tx, ty, cx - 2, cy, 4, mid)
    put(img, tx, ty, cx + 2, cy, deep)
    span(img, tx, ty, cx - 2, cy + 1, 5, deep)
    put(img, tx, ty, cx, cy + 2, trunk)
    put(img, tx, ty, cx, cy + 3, trunk)


def draw_peak(img, tx: int, ty: int, cx: int, top_y: int, height: int, shadow, mid, lit, snow_lit=None, snow_sh=None) -> None:
    for dy in range(height):
        half = dy
        for dx in range(-half, half + 1):
            if snow_lit and dy <= 2:
                col = snow_lit if dx <= 0 else snow_sh
            elif dx < 0:
                col = lit if dx <= -dy + 1 or dy <= 2 else mid
            elif dx > 0:
                col = shadow
            else:
                col = mid
            put(img, tx, ty, cx + dx, top_y + dy, col)


def save_png(path: Path, img) -> None:
    raw = bytearray()
    for row in img:
        raw.append(0)
        for r, g, b, a in row:
            raw.extend((r, g, b, a))

    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", W, H, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(png)


def build_tileset():
    img = new_canvas(W, H, c("153b6b"))

    # (0,0) Deep Ocean — clean dark swells (only 3 colors, zero salt-and-pepper noise)
    fill_tile(img, 0, 0, c("153b6b"))
    span(img, 0, 0, 1, 3, 5, c("1d4f8a"))
    span(img, 0, 0, 8, 4, 6, c("1d4f8a"))
    span(img, 0, 0, 2, 9, 6, c("1d4f8a"))
    span(img, 0, 0, 9, 12, 5, c("1d4f8a"))
    span(img, 0, 0, 2, 3, 2, c("286aa8"))
    span(img, 0, 0, 10, 12, 2, c("286aa8"))

    # (1,0) Shallow Water — clear turquoise ripples
    fill_tile(img, 1, 0, c("286aa8"))
    span(img, 1, 0, 0, 2, 6, c("3485bd"))
    span(img, 1, 0, 7, 6, 7, c("3485bd"))
    span(img, 1, 0, 1, 11, 8, c("3485bd"))
    span(img, 1, 0, 10, 13, 5, c("3485bd"))
    span(img, 1, 0, 2, 2, 3, c("5cb6d6"))
    span(img, 1, 0, 9, 6, 2, c("5cb6d6"))
    span(img, 1, 0, 4, 11, 2, c("5cb6d6"))

    # (2,0) Sand / Beach — warm clustered patches
    fill_tile(img, 2, 0, c("e0c178"))
    rect(img, 2, 0, 2, 3, 3, 2, c("bf9a54"))
    rect(img, 2, 0, 10, 8, 3, 2, c("bf9a54"))
    span(img, 2, 0, 4, 12, 4, c("bf9a54"))
    span(img, 2, 0, 9, 2, 4, c("e8ae64"))
    span(img, 2, 0, 1, 10, 3, c("e8ae64"))

    # (3,0) Grassland — soft meadow patches + small grass tufts
    fill_tile(img, 3, 0, c("58ab49"))
    rect(img, 3, 0, 1, 2, 4, 2, c("78c75e"))
    rect(img, 3, 0, 9, 7, 4, 2, c("78c75e"))
    rect(img, 3, 0, 4, 11, 3, 2, c("78c75e"))
    span(img, 3, 0, 3, 5, 2, c("3f8538"))
    span(img, 3, 0, 11, 12, 2, c("3f8538"))
    span(img, 3, 0, 11, 3, 2, c("3f8538"))

    # (4,0) Forest — two lush WorldBox trees on shaded woodland floor
    fill_tile(img, 4, 0, c("3f8538"))
    rect(img, 4, 0, 1, 1, 6, 3, c("357a3c"))
    rect(img, 4, 0, 8, 10, 6, 4, c("357a3c"))
    draw_tree(img, 4, 0, 4, 5, c("193d24"), c("265c31"), c("5ab052"), c("694329"))
    draw_tree(img, 4, 0, 11, 9, c("193d24"), c("265c31"), c("5ab052"), c("694329"))

    # (5,0) Mountain Rock Base — broken organic slate boulders (no brick stripes!)
    fill_tile(img, 5, 0, c("5f6b78"))
    rect(img, 5, 0, 2, 2, 5, 3, c("84919e"))
    rect(img, 5, 0, 9, 7, 5, 3, c("84919e"))
    rect(img, 5, 0, 1, 10, 4, 2, c("84919e"))
    rect(img, 5, 0, 3, 5, 4, 2, c("404954"))
    rect(img, 5, 0, 10, 10, 4, 2, c("404954"))
    rect(img, 5, 0, 10, 2, 3, 2, c("404954"))

    # (6,0) Snow / Glacier — clean broad sunlit drifts
    fill_tile(img, 6, 0, c("f0f7fc"))
    rect(img, 6, 0, 1, 3, 6, 2, c("c9dfee"))
    rect(img, 6, 0, 8, 9, 7, 3, c("c9dfee"))
    span(img, 6, 0, 2, 13, 5, c("c9dfee"))
    span(img, 6, 0, 10, 2, 4, c("c9dfee"))

    # (7,0) Ice Shelf — soft staggered frost floes (no rigid grid squares)
    fill_tile(img, 7, 0, c("9fd1e6"))
    rect(img, 7, 0, 2, 2, 5, 3, c("c9dfee"))
    rect(img, 7, 0, 9, 9, 5, 3, c("c9dfee"))
    span(img, 7, 0, 2, 6, 4, c("6ca5bf"))
    span(img, 7, 0, 9, 13, 4, c("6ca5bf"))
    span(img, 7, 0, 10, 3, 3, c("6ca5bf"))

    # (0,1) Desert Sand — staggered soft wind dunes
    fill_tile(img, 0, 1, c("e8ae64"))
    span(img, 0, 1, 1, 3, 6, c("c27b3c"))
    span(img, 0, 1, 3, 4, 5, c("e0c178"))
    span(img, 0, 1, 8, 9, 6, c("c27b3c"))
    span(img, 0, 1, 6, 10, 5, c("e0c178"))
    span(img, 0, 1, 2, 13, 4, c("bf9a54"))

    # (1,1) Desert Mesa / Sandstone — organic rock outcrops (no horizontal brick lines!)
    fill_tile(img, 1, 1, c("a65e3b"))
    rect(img, 1, 1, 2, 2, 6, 3, c("cf8054"))
    rect(img, 1, 1, 9, 8, 5, 3, c("cf8054"))
    rect(img, 1, 1, 1, 10, 4, 2, c("cf8054"))
    rect(img, 1, 1, 3, 5, 5, 2, c("733f28"))
    rect(img, 1, 1, 10, 11, 4, 2, c("733f28"))
    rect(img, 1, 1, 10, 2, 3, 2, c("733f28"))

    # (2,1) Lush Flower Meadow — clean meadow + 3 tiny clustered blossoms
    fill_tile(img, 2, 1, c("58ab49"))
    rect(img, 2, 1, 2, 2, 4, 2, c("78c75e"))
    rect(img, 2, 1, 8, 10, 5, 2, c("78c75e"))
    rect(img, 2, 1, 3, 5, 2, 2, c("f5e25d"))
    rect(img, 2, 1, 11, 4, 2, 2, c("ed8aa8"))
    rect(img, 2, 1, 6, 12, 2, 2, c("f0f7fc"))

    # (3,1) Dense Pine Forest — deep evergreen canopy clusters
    fill_tile(img, 3, 1, c("265c31"))
    rect(img, 3, 1, 1, 1, 6, 3, c("193d24"))
    rect(img, 3, 1, 8, 10, 6, 3, c("193d24"))
    draw_tree(img, 3, 1, 5, 5, c("193d24"), c("265c31"), c("357a3c"), c("694329"))
    draw_tree(img, 3, 1, 11, 9, c("193d24"), c("265c31"), c("357a3c"), c("694329"))

    # (4,1) Snow Peak — solitary dramatic summit placed sparingly by SurfaceGenerator
    fill_tile(img, 4, 1, c("5f6b78"))
    rect(img, 4, 1, 2, 12, 12, 2, c("404954"))
    draw_peak(img, 4, 1, 8, 2, 10, c("404954"), c("5f6b78"), c("84919e"), c("f0f7fc"), c("c9dfee"))

    # (5,1) Oasis Water — bright calm turquoise spring
    fill_tile(img, 5, 1, c("2ea8ad"))
    span(img, 5, 1, 2, 4, 6, c("6ce0d8"))
    span(img, 5, 1, 8, 10, 6, c("6ce0d8"))
    span(img, 5, 1, 3, 12, 4, c("3485bd"))

    # (6,1) Fertile Plains / Steppe — warm sunlit golden-green bands
    fill_tile(img, 6, 1, c("9cc45a"))
    rect(img, 6, 1, 1, 3, 5, 2, c("7ea844"))
    rect(img, 6, 1, 8, 8, 6, 2, c("7ea844"))
    rect(img, 6, 1, 3, 12, 4, 2, c("7ea844"))
    span(img, 6, 1, 10, 3, 3, c("78c75e"))

    # (7,1) Tundra Soil — frost-rimmed moss-slate patches
    fill_tile(img, 7, 1, c("6e858f"))
    rect(img, 7, 1, 1, 2, 5, 2, c("5f6b78"))
    rect(img, 7, 1, 9, 9, 5, 2, c("5f6b78"))
    rect(img, 7, 1, 9, 3, 4, 2, c("c9dfee"))
    rect(img, 7, 1, 2, 11, 4, 2, c("c9dfee"))

    return img


def main() -> None:
    canvas = build_tileset()
    save_png(OUT_PATH, canvas)
    print(f"Baked {OUT_PATH} ({W}x{H}) strictly from {len(PALETTE)}-color palette.")


if __name__ == "__main__":
    main()
