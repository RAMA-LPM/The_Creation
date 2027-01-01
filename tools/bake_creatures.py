#!/usr/bin/env python3
"""Deterministic pixel-art sprite-sheet baker for The Creation.

Outputs 64x16 RGBA8 horizontal strips (4 frames of 16x16: idle_a, idle_b, walk_a, walk_b)
into assets/sprites/creatures/<slug>.png with:
- Hue-shifted 3-4 step ramps (cool shadows, warm highlights, top-left sun vector)
- Selective dark colored outlines (selout: lighter ink on top-left lit edges)
- Strict binary alpha (0 or 255 only; zero partial alpha)
- Feet grounded at row 14 (row 15 clear for engine contact shadow)
"""

from __future__ import annotations

import json
import math
import os
from pathlib import Path
from typing import Dict, List, Optional, Tuple

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "sprites" / "creatures"
W, H = 16, 16
FRAMES = 4

RGBA = Tuple[int, int, int, int]
TRANSPARENT: RGBA = (0, 0, 0, 0)


def hex_rgba(h: str, a: int = 255) -> RGBA:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def mix(c1: RGBA, c2: RGBA, t: float) -> RGBA:
    return (
        int(round(c1[0] + (c2[0] - c1[0]) * t)),
        int(round(c1[1] + (c2[1] - c1[1]) * t)),
        int(round(c1[2] + (c2[2] - c1[2]) * t)),
        255,
    )


def build_selout(grid: List[List[Optional[RGBA]]], ink_dark: RGBA, ink_lit: RGBA, skip_outline_coords: Optional[set] = None) -> Image.Image:
    """Apply selective 1px outline around composed figure (top-left lit = softer ink).
    Weapon/thin pixels can sit outside the body outline pass so 1px shafts stay crisp!"""
    img = Image.new("RGBA", (W, H), TRANSPARENT)
    px = img.load()
    # Outline only body pixels (non-skipped) so 1px spears/staves stay slender
    for y in range(H):
        for x in range(W):
            if grid[y][x] is not None:
                px[x, y] = grid[y][x]
    for y in range(H):
        for x in range(W):
            if grid[y][x] is not None:
                continue
            def body_at(bx: int, by: int) -> bool:
                if not (0 <= bx < W and 0 <= by < H):
                    return False
                if skip_outline_coords and (bx, by) in skip_outline_coords:
                    return False
                return grid[by][bx] is not None
            has_n = body_at(x, y - 1)
            has_s = body_at(x, y + 1)
            has_w = body_at(x - 1, y)
            has_e = body_at(x + 1, y)
            if has_n or has_s or has_w or has_e:
                if (has_s or has_e) and not (has_n or has_w):
                    px[x, y] = ink_lit
                else:
                    px[x, y] = ink_dark
    return img


def make_grid() -> List[List[Optional[RGBA]]]:
    return [[None for _ in range(W)] for _ in range(H)]


def parse_art(rows: List[str], pal: Dict[str, RGBA], dx: int = 0, dy: int = 0) -> List[List[Optional[RGBA]]]:
    g = make_grid()
    for y, row in enumerate(rows):
        if len(row) != W:
            raise ValueError(f"Row length {len(row)} != {W}: {row}")
        ty = y + dy
        if not (0 <= ty < H):
            continue
        for x, ch in enumerate(row):
            tx = x + dx
            if 0 <= tx < W and ch != "." and ch != " ":
                if ch not in pal:
                    raise KeyError(f"Unknown palette symbol '{ch}' in row: {row}")
                g[ty][tx] = pal[ch]
    return g


def save_strip(slug: str, frames: List[List[List[Optional[RGBA]]]], ink_dark: RGBA, ink_lit: RGBA, weapon_x_min: int = 99) -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    sheet = Image.new("RGBA", (W * FRAMES, H), TRANSPARENT)
    for idx, grid in enumerate(frames):
        skip = None
        if weapon_x_min < W:
            skip = {(x, y) for y in range(H) for x in range(weapon_x_min, W) if grid[y][x] is not None}
        fr = build_selout(grid, ink_dark, ink_lit, skip)
        sheet.paste(fr, (idx * W, 0))
    # Strict verification: binary alpha only
    for p in sheet.get_flattened_data():
        assert p[3] in (0, 255), f"Partial alpha found in {slug}: {p}"
    sheet.save(OUT_DIR / f"{slug}.png")


# ---------------------------------------------------------------------------
# Color Palettes (hue-shifted: cool shadow -> mid -> warm highlight)
# ---------------------------------------------------------------------------

INK_WARM = hex_rgba("#241820")
INK_WARM_LIT = hex_rgba("#523c42")
INK_COOL = hex_rgba("#18202c")
INK_COOL_LIT = hex_rgba("#3c4c64")
INK_DARK_GREEN = hex_rgba("#16281c")
INK_GREEN_LIT = hex_rgba("#36593a")


def pal_human() -> Dict[str, RGBA]:
    return {
        "h": hex_rgba("#6e442c"), "H": hex_rgba("#9c653e"),  # hair
        "s": hex_rgba("#d89c78"), "S": hex_rgba("#f5cfa8"), "d": hex_rgba("#a86e54"),  # skin
        "e": hex_rgba("#241820"),  # eye
        "t": hex_rgba("#2f63a6"), "T": hex_rgba("#5a98d8"), "u": hex_rgba("#1f3f70"),  # cobalt tunic
        "g": hex_rgba("#d9ab43"),  # brass belt / trim
        "p": hex_rgba("#4e3429"), "P": hex_rgba("#7a5038"),  # boots / spear shaft
        "i": hex_rgba("#cfdbe6"), "I": hex_rgba("#8c9fb0"),  # spear tip
    }


def pal_orc() -> Dict[str, RGBA]:
    return {
        "h": hex_rgba("#241a1c"),  # topknot hair
        "s": hex_rgba("#5a8c38"), "S": hex_rgba("#86b84e"), "d": hex_rgba("#365929"),  # olive skin
        "e": hex_rgba("#ffdf5a"),  # yellow eyes
        "w": hex_rgba("#f2e8cc"),  # tusks
        "t": hex_rgba("#6b4028"), "T": hex_rgba("#945a36"), "u": hex_rgba("#422519"),  # leather
        "g": hex_rgba("#8c9db0"), "i": hex_rgba("#cfdbe6"),  # axe iron
        "p": hex_rgba("#3b2820"), "P": hex_rgba("#6e4a30"),  # boots / handle
    }


def pal_elf() -> Dict[str, RGBA]:
    return {
        "h": hex_rgba("#d4a438"), "H": hex_rgba("#fae078"),  # golden hair
        "s": hex_rgba("#e2b89a"), "S": hex_rgba("#fae0c8"), "d": hex_rgba("#b08270"),  # pale skin
        "e": hex_rgba("#244a3c"),  # green eye
        "t": hex_rgba("#287046"), "T": hex_rgba("#54b868"), "u": hex_rgba("#19452d"),  # emerald cloak
        "g": hex_rgba("#e8c858"),  # gold trim
        "p": hex_rgba("#543a24"), "P": hex_rgba("#8a5e36"),  # boots / bow
        "i": hex_rgba("#e8f0f2"),  # bowstring
    }


def pal_dwarf() -> Dict[str, RGBA]:
    return {
        "h": hex_rgba("#8c9db0"), "H": hex_rgba("#cfdbe6"), "m": hex_rgba("#4c5868"),  # iron helm
        "g": hex_rgba("#e2b444"),  # helm band / buckle
        "s": hex_rgba("#d89474"), "S": hex_rgba("#f2c2a2"), "d": hex_rgba("#9c604c"),  # skin
        "e": hex_rgba("#241820"),
        "b": hex_rgba("#c8682c"), "B": hex_rgba("#f09848"), "v": hex_rgba("#7a361a"),  # vivid copper beard
        "t": hex_rgba("#7a1d2c"), "T": hex_rgba("#a82c38"), "u": hex_rgba("#44101c"),  # deep crimson tunic
        "p": hex_rgba("#4a3026"), "P": hex_rgba("#7a4e34"),  # boots / handle
    }


def pal_demon() -> Dict[str, RGBA]:
    return {
        "k": hex_rgba("#38283e"), "K": hex_rgba("#5c4466"),  # curved horns
        "s": hex_rgba("#a82c32"), "S": hex_rgba("#de5440"), "d": hex_rgba("#5e1624"),  # crimson skin
        "e": hex_rgba("#ffe058"),  # ember eyes
        "c": hex_rgba("#2c1c30"), "C": hex_rgba("#4e3052"),  # tattered wing/cape
        "t": hex_rgba("#3e1e2c"), "T": hex_rgba("#642838"), "g": hex_rgba("#ff9234"),  # belt / ember trident
        "p": hex_rgba("#24141e"), "P": hex_rgba("#5a2028"),
    }


def pal_dragon() -> Dict[str, RGBA]:
    return {
        "r": hex_rgba("#b82c26"), "R": hex_rgba("#eb5e38"), "d": hex_rgba("#691820"),  # scales
        "b": hex_rgba("#d89a38"), "B": hex_rgba("#fae078"),  # gold belly
        "w": hex_rgba("#8a2028"), "W": hex_rgba("#c84434"),  # wing membrane
        "k": hex_rgba("#f0dfc0"),  # horn / claw
        "e": hex_rgba("#ffdf5a"),  # fierce eye
    }


# ---------------------------------------------------------------------------
# Sentient Race Sprite Frames (16x16, feet on row 14)
# ---------------------------------------------------------------------------

def human_frames() -> List[List[List[Optional[RGBA]]]]:
    idle_a = [
        "................",
        "................",
        "................",
        "................",
        "......HHH...i...",
        ".....hHHHh..I...",
        ".....dSsSe..P...",
        "......sSSs..P...",
        ".....uTTTtS.P...",
        "....s.tTtt..P...",
        "......gTTg..P...",
        "......uTTu..P...",
        "......u..u..P...",
        "......p..p..p...",
        "......p..p......",
        "................",
    ]
    idle_b = [
        "................",
        "................",
        "................",
        "................",
        "............i...",
        "......HHH...I...",
        ".....hHHHh..P...",
        ".....dSsSe..P...",
        "......sSSs..P...",
        ".....uTTTtS.P...",
        "....s.tTtt..P...",
        "......gTTg..P...",
        "......u..u..P...",
        "......p..p..p...",
        "......p..p......",
        "................",
    ]
    walk_a = [
        "................",
        "................",
        "................",
        "................",
        "......HHH....i..",
        ".....hHHHh...I..",
        ".....dSsSe...P..",
        "......sSSs...P..",
        ".....uTTTt...P..",
        "...s.utTTtS..P..",
        "......gTTg...P..",
        ".....u...u...P..",
        "....p.....u..P..",
        "...p.......p.p..",
        "...p.......p....",
        "................",
    ]
    walk_b = [
        "................",
        "................",
        "................",
        "................",
        "......HHH..i....",
        ".....hHHHh.I....",
        ".....dSsSe.P....",
        "......sSSs.P....",
        ".....uTTTt.P....",
        "....s.tTTt.P....",
        "......gTTg.P....",
        "......u..u.P....",
        "......p..p.P....",
        ".....p...p.p....",
        ".....p...p......",
        "................",
    ]
    p = pal_human()
    return [parse_art(r, p) for r in (idle_a, idle_b, walk_a, walk_b)]


def orc_frames() -> List[List[List[Optional[RGBA]]]]:
    idle_a = [
        "................",
        "................",
        "................",
        ".......hh...gi..",
        "......dSSd..gi..",
        ".....dSsSe..P...",
        ".....dSwSw..P...",
        "....dSSTTTd.P...",
        "...S.STTTTS.P...",
        "...S.uTTTTu.P...",
        ".....utTTtu.P...",
        ".....u.TT.u.P...",
        ".....d....d.P...",
        ".....p....p.p...",
        ".....p....p.....",
        "................",
    ]
    idle_b = [
        "................",
        "................",
        "................",
        "............gi..",
        ".......hh...gi..",
        "......dSSd..P...",
        ".....dSsSe..P...",
        ".....dSwSw..P...",
        "....dSSTTTd.P...",
        "...S.STTTTS.P...",
        "...S.uTTTTu.P...",
        ".....utTTtu.P...",
        ".....d....d.P...",
        ".....p....p.p...",
        ".....p....p.....",
        "................",
    ]
    walk_a = [
        "................",
        "................",
        "................",
        ".......hh....gi.",
        "......dSSd...gi.",
        ".....dSsSe...P..",
        ".....dSwSw...P..",
        "....dSSTTTd..P..",
        "..S..STTTTS..P..",
        ".....uTTTTu..P..",
        ".....utTTtu..P..",
        "....u.....u..P..",
        "...p.......p.P..",
        "...p.......p.p..",
        "..p.........p...",
        "................",
    ]
    walk_b = [
        "................",
        "................",
        "................",
        ".......hh..gi...",
        "......dSSd.gi...",
        ".....dSsSe.P....",
        ".....dSwSw.P....",
        "....dSSTTTdP....",
        "...S.STTTTSS....",
        ".....uTTTTuP....",
        ".....utTTtuP....",
        ".....d...d.P....",
        ".....p...p.P....",
        "....p....p.p....",
        "....p....p......",
        "................",
    ]
    p = pal_orc()
    return [parse_art(r, p) for r in (idle_a, idle_b, walk_a, walk_b)]


def elf_frames() -> List[List[List[Optional[RGBA]]]]:
    idle_a = [
        "................",
        "................",
        "................",
        "......HHH...P...",
        ".....hHHHh...P..",
        "....SSsSeS...iP.",
        ".....hSSs....iP.",
        ".....uTTTtS..iP.",
        "....h.TTTt...P..",
        ".....uTTTtu..P..",
        ".....uTgTgu.P...",
        ".....uTTTtu.....",
        "......u..u......",
        "......p..p......",
        "......p..p......",
        "................",
    ]
    idle_b = [
        "................",
        "................",
        "................",
        "............P...",
        "......HHH....P..",
        ".....hHHHh...iP.",
        "....SSsSeS...iP.",
        ".....hSSs....iP.",
        ".....uTTTtS..P..",
        "....h.TTTt...P..",
        ".....uTgTgu.P...",
        ".....uTTTtu.....",
        "......u..u......",
        "......p..p......",
        "......p..p......",
        "................",
    ]
    walk_a = [
        "................",
        "................",
        "................",
        "......HHH....P..",
        ".....hHHHh....P.",
        "....SSsSeS....iP",
        ".....hSSs.....iP",
        ".....uTTTt....iP",
        "...h.tTTTtS...P.",
        ".....uTgTgu...P.",
        "....u.TTT.u..P..",
        "...u.......u....",
        "...p.......p....",
        "...p.......p....",
        "..p.........p...",
        "................",
    ]
    walk_b = [
        "................",
        "................",
        "................",
        "......HHH..P....",
        ".....hHHHh..P...",
        "....SSsSeS..iP..",
        ".....hSSs...iP..",
        ".....uTTTtS.iP..",
        "....h.TTTt..P...",
        ".....uTgTgu.P...",
        ".....uTTTtu.P...",
        ".....u...u......",
        "......p..p......",
        "......p..p......",
        "......p..p......",
        "................",
    ]
    p = pal_elf()
    return [parse_art(r, p) for r in (idle_a, idle_b, walk_a, walk_b)]


def dwarf_frames() -> List[List[List[Optional[RGBA]]]]:
    idle_a = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "......HHH...mm..",
        ".....mHgHm..mm..",
        ".....dSsSe..P...",
        "....vBBBBBv.P...",
        "....vBBBBBSS.P..",
        "....uTBBBTu.P...",
        "....uTgTgTu.P...",
        ".....u...u..P...",
        ".....p...p..p...",
        "....pp...pp.....",
        "................",
    ]
    idle_b = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "............mm..",
        "......HHH...mm..",
        ".....mHgHm..P...",
        ".....dSsSe..P...",
        "....vBBBBBvS.P..",
        "....uTBBBTu.P...",
        "....uTgTgTu.P...",
        ".....u...u..P...",
        ".....p...p..p...",
        "....pp...pp.....",
        "................",
    ]
    walk_a = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "......HHH....mm.",
        ".....mHgHm...mm.",
        ".....dSsSe...P..",
        "....vBBBBBv..P..",
        "...S.BBBBBSS.P..",
        "....uTBBBTu..P..",
        "....uTgTgTu..P..",
        "...u......u..P..",
        "...p......p..p..",
        "..pp......pp....",
        "................",
    ]
    walk_b = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "......HHH..mm...",
        ".....mHgHm.mm...",
        ".....dSsSe.P....",
        "....vBBBBBvP....",
        "....vBBBBBS.P...",
        "....uTBBBTu.P...",
        "....uTgTgTu.P...",
        ".....p...p..P...",
        ".....p...p..p...",
        "....pp...pp.....",
        "................",
    ]
    p = pal_dwarf()
    return [parse_art(r, p) for r in (idle_a, idle_b, walk_a, walk_b)]


def demon_frames() -> List[List[List[Optional[RGBA]]]]:
    idle_a = [
        "................",
        "................",
        "....K...K...g.g.",
        ".....k.k....ggg.",
        ".....dSSd....g..",
        ".....dSeSe...P..",
        "..C..sSSSs...P..",
        ".Cc.cSSSScS..P..",
        ".Cc.ctTTTtc..P..",
        "..c.c.tTt.c..P..",
        "......gtg....P..",
        ".....d...d...P..",
        ".....d...d...P..",
        ".....p...p...p..",
        ".....p...p......",
        "................",
    ]
    idle_b = [
        "................",
        "................",
        "............g.g.",
        "....K...K...ggg.",
        ".....k.k.....g..",
        ".....dSSd....P..",
        ".....dSeSe...P..",
        "..C..sSSSs...P..",
        ".Cc.cSSSScS..P..",
        ".Cc.ctTTTtc..P..",
        "..c.c.tTt.c..P..",
        "......gtg....P..",
        ".....d...d...P..",
        ".....p...p...p..",
        ".....p...p......",
        "................",
    ]
    walk_a = [
        "................",
        "................",
        "....K...K....g.g",
        ".....k.k.....ggg",
        ".....dSSd.....g.",
        ".....dSeSe....P.",
        ".C...sSSSs....P.",
        "Cc..cSSSScS...P.",
        "Cc..ctTTTtc...P.",
        ".c...tTTTt....P.",
        "......gtg.....P.",
        "....d....d....P.",
        "...d......d...P.",
        "...p......p...p.",
        "..p........p....",
        "................",
    ]
    walk_b = [
        "................",
        "................",
        "....K...K..g.g..",
        ".....k.k...ggg..",
        ".....dSSd...g...",
        ".....dSeSe..P...",
        "..C..sSSSs..P...",
        ".Cc.cSSSScS.P...",
        ".Cc.ctTTTtc.P...",
        "..c..tTTTt..P...",
        "......gtg...P...",
        ".....d...d..P...",
        ".....p...p..P...",
        "....p....p..p...",
        "....p....p......",
        "................",
    ]
    p = pal_demon()
    return [parse_art(r, p) for r in (idle_a, idle_b, walk_a, walk_b)]


def dragon_frames() -> List[List[List[Optional[RGBA]]]]:
    up = [
        "................",
        ".W..........W...",
        "WwW........WwW..",
        ".Www..k...wwW...",
        "..WwrRRRRrwW....",
        "...weRReRReW....",
        "....dRRRRRd.....",
        ".....rBBBr......",
        "....drBBBrd.....",
        "....drBBBrd.r...",
        ".....rBBBr..dr..",
        "....d.rrr..rd...",
        "...k..d.d.dr....",
        "......k.k..k....",
        "................",
        "................",
    ]
    mid = [
        "................",
        "................",
        "................",
        "......k...k.....",
        ".W..rRRRRRr..W..",
        "WwWweRReRRewWwW.",
        ".WwwdRRRRRdwwW..",
        ".....rBBBr......",
        "....drBBBrd.....",
        "....drBBBrd.r...",
        ".....rBBBr..dr..",
        "....d.rrr..rd...",
        "...k..d.d.dr....",
        "......k.k..k....",
        "................",
        "................",
    ]
    down = [
        "................",
        "................",
        "................",
        "......k...k.....",
        "....rRRRRRr.....",
        "...weRReRRew....",
        "..WwdRRRRRdWW...",
        ".WwW.rBBBr.WwW..",
        ".W..drBBBrd..W..",
        "....drBBBrd.r...",
        ".....rBBBr..dr..",
        "....d.rrr..rd...",
        "...k..d.d.dr....",
        "......k.k..k....",
        "................",
        "................",
    ]
    p = pal_dragon()
    return [parse_art(r, p) for r in (up, mid, down, mid)]


# ---------------------------------------------------------------------------
# Fauna Sprite Builders (all 24 species from SpeciesData.FAUNA_IDS)
# ---------------------------------------------------------------------------

def make_fauna_pal(base_hex: str, belly_hex: Optional[str] = None, accent_hex: Optional[str] = None) -> Dict[str, RGBA]:
    b = hex_rgba(base_hex)
    hi = mix(b, (255, 248, 224, 255), 0.34)
    lo = mix(b, (24, 26, 48, 255), 0.36)
    bl = hex_rgba(belly_hex) if belly_hex else mix(b, (250, 242, 226, 255), 0.45)
    ac = hex_rgba(accent_hex) if accent_hex else hex_rgba("#ffe068")
    return {
        "b": b, "B": hi, "d": lo, "c": bl, "a": ac, "e": hex_rgba("#1e1820"),
        "f": hex_rgba("#4a362a"), "w": hex_rgba("#f4f6fa"), "g": hex_rgba("#64e4ff"),
    }


def crab_frames(base_hex: str, accent_hex: str = "#ff9a68") -> List[List[List[Optional[RGBA]]]]:
    # Truly compact crab (9x6 pixels) so it is much smaller than a 16px oak tree!
    a = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "....a......a....",
        "...a.bBBBBb.a...",
        "...dbBBBBBBbd...",
        "...d.dBBbBd.d...",
        "....d.e..e.d....",
        "................",
        "................",
    ]
    b = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "...a........a...",
        "...a.bBBBBb.a...",
        "...dbBBBBBBbd...",
        "....d.bBBb.d....",
        "...d..e..e..d...",
        "................",
        "................",
    ]
    p = make_fauna_pal(base_hex, "#ffcfb0", accent_hex)
    return [parse_art(r, p) for r in (a, b, b, a)]


def scorpion_frames(base_hex: str) -> List[List[List[Optional[RGBA]]]]:
    a = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "..........a.....",
        "...........d....",
        "....a.....d.....",
        "...a.dBBBBb.....",
        "....dbBBBBbd....",
        "...d..d..d..d...",
        "......d..d......",
        "................",
        "................",
    ]
    b = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "...........a....",
        "..........d.....",
        "...a......d.....",
        "...a.dBBBBb.....",
        "....dbBBBBbd....",
        "....d.d..d.d....",
        "...d..d..d..d...",
        "................",
        "................",
    ]
    p = make_fauna_pal(base_hex, "#e0aa72", "#ffe064")
    return [parse_art(r, p) for r in (a, b, b, a)]


def sheep_frames(base_hex: str) -> List[List[List[Optional[RGBA]]]]:
    a = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        ".....bBBBBb.....",
        "....bBBBBBBb....",
        "....BBbBBbBf....",
        "....dBBBBbdfe...",
        ".....dbbbbdf....",
        ".....f...f......",
        ".....f...f......",
        "................",
        "................",
    ]
    b = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        ".....bBBBBb.....",
        "....bBBBBBBb....",
        "....BBbBBbBf....",
        "....dBBBBbdfe...",
        ".....dbbbbdf....",
        "....f.....f.....",
        ".....f...f......",
        "................",
        "................",
    ]
    p = make_fauna_pal(base_hex, "#faf8f0", "#3a2e2c")
    return [parse_art(r, p) for r in (a, a, b, a)]


def rabbit_frames(base_hex: str) -> List[List[List[Optional[RGBA]]]]:
    a = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "........B.B.....",
        "........b.b.....",
        "......wBBBBb....",
        ".....wBBBBBe....",
        "......dBBbbd....",
        "......f...f.....",
        "................",
        "................",
    ]
    hop = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "........B.B.....",
        "........b.b.....",
        "......wBBBBb....",
        ".....wBBBBBe....",
        "......dBBbbd....",
        ".....f.....f....",
        "................",
        "................",
        "................",
        "................",
    ]
    p = make_fauna_pal(base_hex, "#f6eee2", "#ed9aa8")
    return [parse_art(r, p) for r in (a, a, hop, a)]


def quadruped_frames(base_hex: str, tail_up: bool = True, accent: str = "#f0f4f8") -> List[List[List[Optional[RGBA]]]]:
    # Wolf / Arctic Fox graceful canine/vulpine silhouette
    a = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "..........B.B...",
        "...B.....bBBb...",
        "..BaB...dBBBe...",
        "...dbBBBBBbbd...",
        "....dbBBBBd.....",
        "....d.dddd.d....",
        "....d..d...d....",
        "....f..f...f....",
        "................",
        "................",
    ]
    b = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "..........B.B...",
        "..B......bBBb...",
        "..BaB...dBBBe...",
        "...dbBBBBBbbd...",
        "....dbBBBBd.....",
        "...d.d...d.d....",
        "...f..f...f.....",
        "................",
        "................",
        "................",
    ]
    if not tail_up:
        a[7] = "..........B.B..."
        b[7] = "..........B.B..."
    p = make_fauna_pal(base_hex, "#dfe8f0", accent)
    return [parse_art(r, p) for r in (a, a, b, a)]


def antler_frames(base_hex: str, goat: bool = False) -> List[List[List[Optional[RGBA]]]]:
    if goat:
        a = [
            "................",
            "................",
            "................",
            "................",
            ".........aa.a...",
            "..........a.a...",
            "..........BBb...",
            "...w.....bBBe...",
            "....bBBBBBbbd...",
            "....dBBBBBb.w...",
            ".....dbbbbd.....",
            ".....d...d......",
            ".....d...d......",
            ".....f...f......",
            "................",
            "................",
        ]
        b = [
            "................",
            "................",
            "................",
            "................",
            ".........aa.a...",
            "..........a.a...",
            "..........BBb...",
            "...w.....bBBe...",
            "....bBBBBBbbd...",
            "....dBBBBBb.w...",
            ".....dbbbbd.....",
            "....d.....d.....",
            "....d.....d.....",
            "...f.......f....",
            "................",
            "................",
        ]
        p = make_fauna_pal(base_hex, "#f6f6f0", "#7c6858")
    else:
        a = [
            "................",
            "................",
            "................",
            ".........a..a.a.",
            "..........aa.aa.",
            "...........a.a..",
            "..........bBBb..",
            "...w.....dBBBe..",
            "....bBBBBBbbd...",
            "....dBBBBBBd....",
            ".....dbbbbd.....",
            ".....d...d......",
            ".....d...d......",
            ".....f...f......",
            "................",
            "................",
        ]
        b = [
            "................",
            "................",
            "................",
            ".........a..a.a.",
            "..........aa.aa.",
            "...........a.a..",
            "..........bBBb..",
            "...w.....dBBBe..",
            "....bBBBBBbbd...",
            "....dBBBBBBd....",
            ".....dbbbbd.....",
            "....d.....d.....",
            "...d.......d....",
            "...f.......f....",
            "................",
            "................",
        ]
        p = make_fauna_pal(base_hex, "#efe0c4", "#e8d6b0")
    return [parse_art(r, p) for r in (a, a, b, a)]


def bulky_frames(base_hex: str, polar: bool = False) -> List[List[List[Optional[RGBA]]]]:
    a = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "..........B.B...",
        "....bBBBBBBBBb..",
        "...bBBBBBBBBBe..",
        "...bBBBBBBBBbd..",
        "...dBBBBBBBbd...",
        "...dbBBBBbbbd...",
        "...d.d...d..d...",
        "...d.d...d..d...",
        "...f.f...f..f...",
        "................",
        "................",
    ]
    b = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "..........B.B...",
        "....bBBBBBBBBb..",
        "...bBBBBBBBBBe..",
        "...bBBBBBBBBbd..",
        "...dBBBBBBBbd...",
        "...dbBBBBbbbd...",
        "..d..d...d...d..",
        "..d..d...d...d..",
        "..f..f...f...f..",
        "................",
        "................",
    ]
    p = make_fauna_pal(base_hex, "#eef6fc" if polar else "#a0724c", "#443630")
    return [parse_art(r, p) for r in (a, a, b, a)]


def camel_frames(base_hex: str) -> List[List[List[Optional[RGBA]]]]:
    a = [
        "................",
        "................",
        "................",
        "................",
        "...........BBb..",
        "...........bBe..",
        ".....BB....bB...",
        "....bBBb...bB...",
        "...bBBBBBBBBd...",
        "...dBBBBBBbbd...",
        "....dbBBBBd.....",
        "....d....d......",
        "....d....d......",
        "....f....f......",
        "................",
        "................",
    ]
    b = [
        "................",
        "................",
        "................",
        "................",
        "...........BBb..",
        "...........bBe..",
        ".....BB....bB...",
        "....bBBb...bB...",
        "...bBBBBBBBBd...",
        "...dBBBBBBbbd...",
        "....dbBBBBd.....",
        "...d......d.....",
        "...d......d.....",
        "..f........f....",
        "................",
        "................",
    ]
    p = make_fauna_pal(base_hex, "#ead0a2", "#784c28")
    return [parse_art(r, p) for r in (a, a, b, a)]


def glider_frames(base_hex: str) -> List[List[List[Optional[RGBA]]]]:
    a = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "......BB........",
        "....bBBBBb......",
        "..dBBBBBBBBB....",
        ".dBBBBBBBBBBBe..",
        "..dBBBBBBBBBb...",
        "....dBBBBb......",
        "......b.d.......",
        ".....d..d.......",
        "....d...........",
        "................",
        "................",
    ]
    b = [
        "................",
        "................",
        "................",
        "................",
        "................",
        ".....BB.........",
        "...bBBBBb.......",
        "..dBBBBBBBBb....",
        ".dBBBBBBBBBBBe..",
        "..dBBBBBBBBb....",
        "...dBBBBb.......",
        ".....b.d........",
        "......d.d.......",
        ".......d........",
        "................",
        "................",
    ]
    p = make_fauna_pal(base_hex, "#bce8fa", "#eefaff")
    return [parse_art(r, p) for r in (a, b, a, b)]


def winged_frames(base_hex: str, accent_hex: str, flame_tail: bool = False) -> List[List[List[Optional[RGBA]]]]:
    up = [
        "................",
        "..a.........a...",
        ".aBa.......aBa..",
        "..BBb..B..bBB...",
        "...bBbbBe.BB....",
        "....dBBBBad.....",
        "....dBBBBd......",
        ".....dbbd.......",
        "...a..dd........",
        "..a...f.f.......",
        ".a..............",
        "................",
        "................",
        "................",
        "................",
        "................",
    ]
    down = [
        "................",
        "................",
        ".......B........",
        "......bBe.......",
        "..a..bBBBa..a...",
        ".aBabBBBBBaBa...",
        "..B.dBBBBd.B....",
        ".....dbbd.......",
        "...a..dd........",
        "..a...f.f.......",
        ".a..............",
        "................",
        "................",
        "................",
        "................",
        "................",
    ]
    if not flame_tail:
        up[8] = "....d.dd........"
        up[9] = "...d..f.f......."
        up[10] = "................"
        down[8] = "....d.dd........"
        down[9] = "...d..f.f......."
        down[10] = "................"
    p = make_fauna_pal(base_hex, "#fff2cc", accent_hex)
    return [parse_art(r, p) for r in (up, down, up, down)]


def unicorn_frames(base_hex: str) -> List[List[List[Optional[RGBA]]]]:
    a = [
        "................",
        "................",
        ".............a..",
        "............a...",
        "...........aB...",
        "..........cBBe..",
        ".........cBBBB..",
        "..c.....dBBBBd..",
        ".cc.bBBBBBBbd...",
        "...dBBBBBBBBd...",
        "....dbBBBBbd....",
        "....d.d..d.d....",
        "....d.d..d.d....",
        "....f.f..f.f....",
        "................",
        "................",
    ]
    b = [
        "................",
        "................",
        ".............a..",
        "............a...",
        "...........aB...",
        "..........cBBe..",
        ".........cBBBB..",
        ".cc.....dBBBBd..",
        "..c.bBBBBBBbd...",
        "...dBBBBBBBBd...",
        "....dbBBBBbd....",
        "...d.d....d.d...",
        "...d.......d....",
        "..f.........f...",
        "................",
        "................",
    ]
    p = make_fauna_pal(base_hex, "#c896ff", "#ffe878")
    return [parse_art(r, p) for r in (a, a, b, a)]


def serpent_frames(base_hex: str, accent_hex: str) -> List[List[List[Optional[RGBA]]]]:
    a = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "..........a.....",
        ".........bBBe...",
        "....bB...dBBd...",
        "...dBBd...dbB...",
        "..bB.dBb.bBd....",
        ".aB...dBBBd.....",
        ".......ddd......",
        "................",
        "................",
        "................",
        "................",
    ]
    b = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "...........a....",
        "..........bBBe..",
        ".....bB...dBBd..",
        "....dBBd...dbB..",
        "..bB..dBb.bBd...",
        ".aB....dBBBd....",
        "........ddd.....",
        "................",
        "................",
        "................",
        "................",
    ]
    p = make_fauna_pal(base_hex, "#bfe8ff", accent_hex)
    return [parse_art(r, p) for r in (a, b, a, b)]


def construct_frames(base_hex: str, accent_hex: str, hound: bool = False) -> List[List[List[Optional[RGBA]]]]:
    if hound:
        a = [
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "..........BB.a..",
            "..a......bBBae..",
            "...dBBBBBBBbd...",
            "...dbBBBBbbbd...",
            "....d.ddd..d....",
            "....d..d...d....",
            "....f..f...f....",
            "................",
            "................",
            "................",
        ]
        b = [
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "..........BB.a..",
            "..a......bBBae..",
            "...dBBBBBBBbd...",
            "...dbBBBBbbbd...",
            "...d..ddd...d...",
            "...d..d....d....",
            "..f...f...f.....",
            "................",
            "................",
            "................",
        ]
    else:
        a = [
            "................",
            "................",
            "................",
            "......BBBB......",
            ".....bBBBBb.....",
            "....bBaaBBbB....",
            "...dB.BBBB.Bd...",
            "...dBBBBBBBBd...",
            "...d.daBBad.d...",
            ".....dBBBBd.....",
            ".....dB..Bd.....",
            ".....dB..Bd.....",
            ".....dB..Bd.....",
            ".....ff..ff.....",
            "................",
            "................",
        ]
        b = [
            "................",
            "................",
            "................",
            "......BBBB......",
            ".....bBBBBb.....",
            "....bBaaBBbB....",
            "...dB.BBBB.Bd...",
            "...dBBBBBBBBd...",
            "...d.daBBad.d...",
            ".....dBBBBd.....",
            "....dB....Bd....",
            "....dB....Bd....",
            "....dB....Bd....",
            "...ff......ff...",
            "................",
            "................",
        ]
    p = make_fauna_pal(base_hex, "#d8e6f4", accent_hex)
    return [parse_art(r, p) for r in (a, a, b, a)]


def mutant_frames(base_hex: str) -> List[List[List[Optional[RGBA]]]]:
    a = [
        "................",
        "................",
        "................",
        "................",
        ".....a...a......",
        "....aBa.aBa.....",
        "....dBBBBBd.....",
        "...dBBeBBeBd....",
        "...dBBBBBBBd....",
        "....dbBBBBd.....",
        "....d.d..d.d....",
        "....d.d..d.d....",
        "....f.f..f.f....",
        "................",
        "................",
        "................",
    ]
    b = [
        "................",
        "................",
        "................",
        "................",
        "....a.....a.....",
        "...aBa...aBa....",
        "....dBBBBBd.....",
        "...dBBeBBeBd....",
        "...dBBBBBBBd....",
        "....dbBBBBd.....",
        "...d..d..d..d...",
        "...d..d..d..d...",
        "...f..f..f..f...",
        "................",
        "................",
        "................",
    ]
    p = make_fauna_pal(base_hex, "#c8ffda", "#e8ff78")
    return [parse_art(r, p) for r in (a, b, b, a)]


def beetle_frames(base_hex: str) -> List[List[List[Optional[RGBA]]]]:
    # Distinct faceted scarab beetle with curved antennae + 6 legs!
    a = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "............a...",
        ".....bBBBBb.a...",
        "....bBBaaBBBe...",
        "....dbBBBBbbd...",
        "...d..d..d..d...",
        "....d.d..d.d....",
        "................",
        "................",
        "................",
    ]
    b = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        ".............a..",
        ".....bBBBBb.a...",
        "....bBBaaBBBe...",
        "....dbBBBBbbd...",
        "....d.d..d.d....",
        "...d..d..d..d...",
        "................",
        "................",
        "................",
    ]
    p = make_fauna_pal(base_hex, "#e0ffff", "#ffffff")
    return [parse_art(r, p) for r in (a, b, b, a)]


def crystal_frames(base_hex: str) -> List[List[List[Optional[RGBA]]]]:
    # Floating jagged prism-shard construct with orbiting micro-shards!
    a = [
        "................",
        "................",
        ".......a........",
        "......aBa.......",
        ".....bBBBb......",
        "...a.bBaaB..a...",
        "....dBBBBBBd....",
        ".....dBBBBd.....",
        "......dBBd......",
        ".......dd.......",
        "....a......a....",
        "................",
        "................",
        "................",
        "................",
        "................",
    ]
    b = [
        "................",
        ".......a........",
        "......aBa.......",
        ".....bBBBb......",
        "..a..bBaaB.a....",
        "....dBBBBBBd....",
        ".....dBBBBd.....",
        "......dBBd......",
        ".......dd.......",
        ".....a....a.....",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
    ]
    p = make_fauna_pal(base_hex, "#e0ffff", "#ffffff")
    return [parse_art(r, p) for r in (a, b, a, b)]


def jelly_frames(base_hex: str) -> List[List[List[Optional[RGBA]]]]:
    a = [
        "................",
        "................",
        "................",
        "......BBBB......",
        ".....bBBBBb.....",
        "....bBBaaBBb....",
        "....dbBBBBbd....",
        ".....g.a..g.....",
        "....g..g...g....",
        ".....g..a.g.....",
        "....g...g.......",
        "................",
        "................",
        "................",
        "................",
        "................",
    ]
    b = [
        "................",
        "................",
        "......BBBB......",
        ".....bBBBBb.....",
        "....bBBaaBBb....",
        "....dbBBBBbd....",
        "....g..g...g....",
        ".....g..a.g.....",
        "....g...g..g....",
        ".....g.a..g.....",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
    ]
    p = make_fauna_pal(base_hex, "#e0d4ff", "#64f0ff")
    return [parse_art(r, p) for r in (a, b, a, b)]


def main() -> None:
    manifest: Dict[str, str] = {}

    def emit(display_name: str, slug: str, frames, ink_d=INK_WARM, ink_l=INK_WARM_LIT, weapon_x_min: int = 99):
        save_strip(slug, frames, ink_d, ink_l, weapon_x_min)
        manifest[display_name] = f"res://assets/sprites/creatures/{slug}.png"

    # 6 Sentient Races (weapons kept outside heavy double-sided outline so shafts stay crisp!)
    emit("Human", "human", human_frames(), INK_WARM, INK_WARM_LIT, 11)
    emit("Orc", "orc", orc_frames(), INK_DARK_GREEN, INK_GREEN_LIT, 12)
    emit("Elf", "elf", elf_frames(), INK_DARK_GREEN, INK_GREEN_LIT, 12)
    emit("Dwarf", "dwarf", dwarf_frames(), INK_WARM, INK_WARM_LIT, 11)
    emit("Demon", "demon", demon_frames(), INK_WARM, INK_WARM_LIT, 12)
    emit("Dragon", "dragon", dragon_frames(), INK_WARM, INK_WARM_LIT)

    # 24 Fauna across 6 biomes
    emit("Sheep", "sheep", sheep_frames("#ebeae0"), INK_WARM, INK_WARM_LIT)
    emit("Rabbit", "rabbit", rabbit_frames("#d8c2a8"), INK_WARM, INK_WARM_LIT)
    emit("Griffin", "griffin", winged_frames("#e8b84e", "#fff2b0", False), INK_WARM, INK_WARM_LIT)
    emit("Clockwork Hound", "clockwork_hound", construct_frames("#c89852", "#68f2ff", True), INK_WARM, INK_WARM_LIT)

    emit("Deer", "deer", antler_frames("#b87c4b", False), INK_WARM, INK_WARM_LIT)
    emit("Wolf", "wolf", quadruped_frames("#7c8794", True, "#cfd8e2"), INK_COOL, INK_COOL_LIT)
    emit("Unicorn", "unicorn", unicorn_frames("#eef0ff"), INK_COOL, INK_COOL_LIT)
    emit("Spore Chimera", "spore_chimera", mutant_frames("#5eb878"), INK_DARK_GREEN, INK_GREEN_LIT)

    emit("Camel", "camel", camel_frames("#cfa468"), INK_WARM, INK_WARM_LIT)
    emit("Scorpion", "scorpion", scorpion_frames("#b86e38"), INK_WARM, INK_WARM_LIT)
    emit("Phoenix", "phoenix", winged_frames("#ff6e24", "#ffe45c", True), INK_WARM, INK_WARM_LIT)
    emit("Glass Beetle", "glass_beetle", beetle_frames("#4adcc4"), INK_COOL, INK_COOL_LIT)

    emit("Mountain Goat", "mountain_goat", antler_frames("#dcdad2", True), INK_COOL, INK_COOL_LIT)
    emit("Bear", "bear", bulky_frames("#784e30", False), INK_WARM, INK_WARM_LIT)
    emit("Roc", "roc", winged_frames("#88a4cc", "#e0ecfc", False), INK_COOL, INK_COOL_LIT)
    emit("Core Golem", "core_golem", construct_frames("#8094a8", "#ffd44a", False), INK_COOL, INK_COOL_LIT)

    emit("Crab", "crab", crab_frames("#e05e42", "#ff9a68"), INK_WARM, INK_WARM_LIT)
    emit("Manta Ray", "manta_ray", glider_frames("#4a8ec2"), INK_COOL, INK_COOL_LIT)
    emit("Leviathan", "leviathan", serpent_frames("#2e5ed6", "#88f2ff"), INK_COOL, INK_COOL_LIT)
    emit("Aether Jelly", "aether_jelly", jelly_frames("#a87cff"), INK_COOL, INK_COOL_LIT)

    emit("Arctic Fox", "arctic_fox", quadruped_frames("#e4eef6", True, "#b8d0e4"), INK_COOL, INK_COOL_LIT)
    emit("Polar Bear", "polar_bear", bulky_frames("#d8e4ee", True), INK_COOL, INK_COOL_LIT)
    emit("Frost Wyrm", "frost_wyrm", serpent_frames("#48c8ee", "#e8fcff"), INK_COOL, INK_COOL_LIT)
    emit("Cryo-Simulacrum", "cryo_simulacrum", crystal_frames("#88d8ff"), INK_COOL, INK_COOL_LIT)

    # Save manifest for Godot loader reference
    manifest_path = OUT_DIR / "manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"Baked {len(manifest)} animated 64x16 sprite sheets into {OUT_DIR}")


if __name__ == "__main__":
    main()
