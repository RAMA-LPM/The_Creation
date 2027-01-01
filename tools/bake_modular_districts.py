#!/usr/bin/env python3
"""Deterministic modular pixel-art district & settlement atlas baker (Phase 2B).

Generates 3,528 genuinely distinct 18x18 sprites packed into 42 compact atlases:
  assets/sprites/buildings/modular/<type>_<race>.png  (216x126 = 12 path cols x 7 era rows)

Building types (7):
  set, farm, mine, market, barracks, dock, watchtower
Combined with Phase 2A's 504 unique 32x32 capitals:
  6 races x 7 eras x 12 paths x 8 buildings = 4,032 unique building sprites!

Strictly keeps Phase 2A's approved cap_*.png atlases untouched.
All sprites obey: 1:1 grid, binary alpha (0/255), top-left sunlight,
selective outline with NO bottom ground-contact outline, grounded FOOT_Y=15.
"""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
from typing import Dict, List, Optional, Tuple

from PIL import Image

# Reuse exact locked race/path palettes & Canvas primitives from Phase 2A!
import sys
sys.path.insert(0, str(Path(__file__).resolve().parent))
import bake_modular_buildings as b2a

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "sprites" / "buildings" / "modular"

RGBA = Tuple[int, int, int, int]
T: RGBA = (0, 0, 0, 0)
CW = 18
CH = 18
FOOT_Y = 15

DISTRICT_TYPES: List[str] = ["set", "farm", "mine", "market", "barracks", "dock", "watchtower"]
RACES = b2a.RACES
PATHS = b2a.PATHS
ERAS = b2a.ERAS
HYBRID_PARENTS = b2a.HYBRID_PARENTS
RACE_PALETTES = b2a.RACE_PALETTES
PATH_ACCENTS = b2a.PATH_ACCENTS
hx = b2a.hx


class MiniCanvas(b2a.Canvas):
    def __init__(self) -> None:
        super().__init__(CW, CH)


def _draw_minor_settlement(cv: MiniCanvas, pal: Dict, acc: Tuple, race: str, era: int) -> None:
    w, r, tr, gl = pal["wall"], pal["roof"], pal["trim"], pal["glow"]
    cx = 9
    if race == "elf":
        cv.shaded_rect(5, FOOT_Y - 5 - (era // 3), 8, 5 + (era // 3), w)
        cv.dome_roof(cx, FOOT_Y - 5 - (era // 3), 5 + (1 if era >= 4 else 0), 4, r)
    elif race == "dwarf":
        h = 5 + (1 if era >= 3 else 0) + (1 if era >= 6 else 0)
        cv.shaded_rect(4, FOOT_Y - h, 10, h, w)
        cv.rect(5, FOOT_Y - h - 2, 8, 2, r[2] if era < 6 else acc[2])
        cv.rect(7, FOOT_Y - 3, 4, 3, pal["ink"][0])
        cv.put(8, FOOT_Y - 2, gl[2]); cv.put(9, FOOT_Y - 2, gl[3])
        if era >= 2:
            cv.put(5, FOOT_Y - 4, gl[2])
        if era >= 4:
            cv.put(12, FOOT_Y - 4, gl[2])
        if era >= 5:
            cv.rect(11, FOOT_Y - h - 4, 2, 3, r[1])
            cv.put(11, FOOT_Y - h - 5, hx("#dad6ce"))
        if era >= 7:
            cv.rect(8, max(0, FOOT_Y - h - 4), 2, 2, hx("#ffffff"))
        return
    elif race == "orc":
        h = 6 + (era // 3)
        cv.pitched_roof(cx, FOOT_Y, 5 + (1 if era >= 4 else 0), h, r)
        cv.line(4, FOOT_Y - 1, 7, FOOT_Y - h - 1, tr[3])
        cv.line(13, FOOT_Y - 1, 10, FOOT_Y - h - 1, tr[2])
    elif race == "demon":
        h = 5 + (era // 2)
        cv.shaded_rect(5, FOOT_Y - h, 8, h, w)
        cv.line(5, FOOT_Y - h, 3, FOOT_Y - h - 3, r[3])
        cv.line(12, FOOT_Y - h, 14, FOOT_Y - h - 3, r[2])
        cv.rect(8, FOOT_Y - 4, 2, 4, gl[2]); cv.put(8, FOOT_Y - 3, gl[3])
        if era >= 3:
            cv.put(6, FOOT_Y - 4, gl[3])
        if era >= 5:
            cv.put(11, FOOT_Y - 4, gl[3])
        if era >= 6:
            cv.rect(6, FOOT_Y - h, 6, 1, gl[3])
        if era >= 7:
            cv.rect(8, max(0, FOOT_Y - h - 3), 2, 2, hx("#ffffff"))
        return
    elif race == "dragon":
        cv.shaded_rect(4, FOOT_Y - 3, 10, 3, w)
        cv.shaded_rect(6, FOOT_Y - 6 - (era // 4), 6, 3 + (era // 4), r)
        if era >= 4:
            cv.line(6, FOOT_Y - 5, 3, FOOT_Y - 9, r[3])
            cv.line(12, FOOT_Y - 5, 14, FOOT_Y - 9, r[2])
    else:  # human
        h = 5 + (1 if era >= 3 else 0) + (1 if era >= 5 else 0)
        cv.shaded_rect(5, FOOT_Y - h, 8, h, w if era >= 3 else tr)
        cv.pitched_roof(cx, FOOT_Y - h, 5 + (1 if era >= 4 else 0), 4, r if era < 6 else acc)

    cv.rect(8, FOOT_Y - 3, 2, 3, pal["ink"][0])
    if era >= 2:
        cv.put(6, FOOT_Y - 4, gl[2])
    if era >= 3:
        cv.put(11, FOOT_Y - 2, tr[3])
    if era >= 4:
        cv.put(11, FOOT_Y - 4, gl[2])
    if era >= 5:
        cv.rect(11, FOOT_Y - 10, 2, 4, tr[1])
        cv.put(11, FOOT_Y - 12, hx("#dad6ce"))
    if era >= 6:
        cv.rect(6, FOOT_Y - 10, 6, 1, gl[3])
    if era >= 7:
        cv.rect(8, max(1, cv.find_top_y(5, 13) - 2), 2, 2, hx("#ffffff"))


def _draw_farm(cv: MiniCanvas, pal: Dict, acc: Tuple, race: str, era: int) -> None:
    w, r, tr, gl = pal["wall"], pal["roof"], pal["trim"], pal["glow"]
    # Soil & crop rows tinted per race vibe!
    soil_dark = hx("#4e3420") if race not in ("demon", "dwarf") else hx("#322228")
    soil_lit = hx("#704e32") if race not in ("demon", "dwarf") else hx("#50343a")
    crop_mid = hx("#d4a438")
    crop_lit = hx("#f6dc62")
    if race == "elf":
        crop_mid, crop_lit = hx("#4ea848"), hx("#a4ea78")
    elif race == "dwarf":
        crop_mid, crop_lit = hx("#a864b8"), hx("#e4a2ee")  # glowing cavern mushrooms!
    elif race == "orc":
        crop_mid, crop_lit = hx("#9a5230"), hx("#d68448")
    elif race == "demon":
        crop_mid, crop_lit = hx("#c83824"), hx("#ff8a3c")  # ember-ash pods
    elif race == "dragon":
        crop_mid, crop_lit = hx("#e08824"), hx("#ffe070")

    # Furrowed plots on ground plane
    for ry in range(FOOT_Y - 6, FOOT_Y):
        cv.rect(2, ry, 14, 1, soil_dark if ry % 2 == 0 else soil_lit)
        if ry % 2 == 1:
            for rx in range(3, 15, 2):
                cv.put(rx, ry - 1, crop_lit if rx < 9 else crop_mid)
                cv.put(rx + 1, ry - 1, crop_mid)
    # Tiny fence or greenhouse frame evolving with Era
    if era >= 2:
        for fx in (2, 15):
            cv.rect(fx, FOOT_Y - 7, 1, 2, tr[2])
    if era >= 3:
        # Small grain silo / barn shed at back-left
        cv.shaded_rect(2, FOOT_Y - 11, 5, 5, w if era >= 4 else tr)
        cv.pitched_roof(4, FOOT_Y - 11, 3, 2, r)
    if era >= 5:
        # Windmill sails / iron irrigation pump
        cv.rect(12, FOOT_Y - 13, 2, 7, tr[1])
        cv.line(10, FOOT_Y - 13, 15, FOOT_Y - 9, acc[3])
        cv.line(15, FOOT_Y - 13, 10, FOOT_Y - 9, acc[2])
    if era >= 6:
        # Hydroponic glowing glass arch over crops
        cv.circle_outline(9, FOOT_Y - 5, 6, 4, gl[2])
    if era >= 7:
        cv.put(9, FOOT_Y - 10, hx("#ffffff"))


def _draw_mine(cv: MiniCanvas, pal: Dict, acc: Tuple, race: str, era: int) -> None:
    w, r, tr, gl = pal["wall"], pal["roof"], pal["trim"], pal["glow"]
    rock = pal["wall"]
    # Rock mound behind mine shaft
    cv.dome_roof(9, FOOT_Y, 7, 8 + (1 if era >= 4 else 0), rock)
    # Dark tunnel mouth + timber/iron arch
    cv.rect(6, FOOT_Y - 6, 6, 6, pal["ink"][0])
    cv.rect(5, FOOT_Y - 7, 8, 1, tr[3] if era < 5 else acc[2])
    cv.rect(5, FOOT_Y - 6, 1, 6, tr[2]); cv.rect(12, FOOT_Y - 6, 1, 6, tr[1])
    # Ore vein glint matching race
    ore = gl[3] if race in ("dragon", "dwarf") else (hx("#a4e6ff") if race == "elf" else hx("#e0c45c"))
    cv.put(4, FOOT_Y - 5, ore); cv.put(13, FOOT_Y - 4, ore)
    if era >= 2:
        # Tiny ore cart / rail sleepers in front
        cv.rect(7, FOOT_Y - 2, 4, 2, tr[1]); cv.put(8, FOOT_Y - 3, ore); cv.put(9, FOOT_Y - 3, ore)
    if era >= 3:
        # Timber support brace across mine face
        cv.rect(6, FOOT_Y - 8, 6, 1, tr[3])
    if era >= 4:
        # Pulley crane mast
        cv.rect(13, FOOT_Y - 12, 1, 6, tr[2])
        cv.rect(10, FOOT_Y - 12, 4, 1, tr[3])
    if era >= 5:
        # Industrial smokestack
        cv.rect(3, FOOT_Y - 13, 3, 6, r[1])
        cv.put(4, FOOT_Y - 15, hx("#dad6ce"))
    if era >= 6:
        cv.rect(6, FOOT_Y - 8, 6, 1, gl[3])
    if era >= 7:
        cv.rect(8, 2, 2, 4, gl[3])


def _draw_market(cv: MiniCanvas, pal: Dict, acc: Tuple, race: str, era: int) -> None:
    w, r, tr, gl = pal["wall"], pal["roof"], pal["trim"], pal["glow"]
    # Cobble plaza base
    cv.rect(2, FOOT_Y - 2, 14, 2, w[1])
    cv.rect(2, FOOT_Y - 2, 10, 1, w[2])
    # Striped market awning!
    awning_h = 3 + (1 if era >= 4 else 0)
    ay = FOOT_Y - 6 - awning_h
    for x in range(3, 15):
        stripe_col = r[2] if (x // 2) % 2 == 0 else hx("#f4ead8")
        if race == "demon":
            stripe_col = r[2] if (x // 2) % 2 == 0 else w[2]
        elif race == "elf":
            stripe_col = r[3] if (x // 2) % 2 == 0 else hx("#eef4e0")
        elif era >= 6:
            stripe_col = acc[2] if (x // 2) % 2 == 0 else gl[3]
        cv.rect(x, ay, 1, awning_h, stripe_col)
    # Stall posts & goods crates
    cv.rect(3, ay + awning_h, 1, 5, tr[2]); cv.rect(14, ay + awning_h, 1, 5, tr[1])
    cv.rect(5, FOOT_Y - 4, 3, 3, tr[2]); cv.put(6, FOOT_Y - 5, hx("#f6dc58"))
    cv.rect(10, FOOT_Y - 4, 3, 3, tr[1]); cv.put(11, FOOT_Y - 5, acc[2])
    if era >= 2:
        # Side trade basket & cloth pennant
        cv.put(4, FOOT_Y - 3, r[3]); cv.put(13, FOOT_Y - 3, acc[3])
    if era >= 3:
        # Merchant lantern & sign
        cv.put(9, ay - 1, gl[3])
    if era >= 4:
        # Upper guild cupola
        cv.shaded_rect(6, ay - 3, 6, 3, w)
        cv.pitched_roof(9, ay - 3, 3, 2, r)
    if era >= 5:
        cv.rect(2, FOOT_Y - 12, 2, 6, acc[2])
    if era >= 6:
        cv.rect(4, ay - 1, 10, 1, gl[3])
    if era >= 7:
        cv.circle_outline(9, ay - 3, 4, 2, gl[3])


def _draw_barracks(cv: MiniCanvas, pal: Dict, acc: Tuple, race: str, era: int) -> None:
    w, r, tr, gl = pal["wall"], pal["roof"], pal["trim"], pal["glow"]
    # Fortified squat garrison hall
    h = 6 + (era // 3)
    cv.shaded_rect(3, FOOT_Y - h, 12, h, w if era >= 2 else tr)
    if race == "orc" or era <= 2:
        for sx in (3, 6, 9, 12, 14):
            cv.put(sx, FOOT_Y - h - 1, tr[3] if sx < 9 else tr[2])
    else:
        for bx in (3, 6, 9, 12):
            cv.rect(bx, FOOT_Y - h - 2, 2, 2, w[3] if bx < 9 else w[2])
    # Dark door + crossed blades emblem above door
    cv.rect(7, FOOT_Y - 4, 4, 4, pal["ink"][0])
    cv.line(7, FOOT_Y - 6, 11, FOOT_Y - 9, hx("#dce4ee"))
    cv.line(11, FOOT_Y - 6, 7, FOOT_Y - 9, hx("#c2ccd8"))
    if era >= 3:
        # Crimson / race war banner
        cv.rect(14, FOOT_Y - h - 5, 1, 5, tr[2])
        cv.rect(15, FOOT_Y - h - 5, 2, 3, r[2] if era < 6 else acc[2])
    if era >= 4:
        # Iron shield keystone & corner brazier
        cv.rect(4, FOOT_Y - 3, 2, 2, gl[2]); cv.put(4, FOOT_Y - 4, gl[3])
        cv.put(13, FOOT_Y - 3, r[3])
    if era >= 5:
        cv.rect(2, FOOT_Y - h - 4, 2, 4, acc[1])
    if era >= 6:
        cv.rect(5, FOOT_Y - h - 1, 8, 1, gl[3])
    if era >= 7:
        cv.rect(8, FOOT_Y - h - 6, 2, 4, gl[3])


def _draw_dock(cv: MiniCanvas, pal: Dict, acc: Tuple, race: str, era: int) -> None:
    w, r, tr, gl = pal["wall"], pal["roof"], pal["trim"], pal["glow"]
    # Rippling harbor water base
    water_d = hx("#1d4f8a")
    water_l = hx("#3c8ed6")
    cv.rect(1, FOOT_Y - 2, 16, 2, water_d)
    cv.rect(2, FOOT_Y - 2, 5, 1, water_l); cv.rect(10, FOOT_Y - 1, 4, 1, hx("#7ed8f2"))
    # Timber / stone pier extending over water
    cv.rect(2, FOOT_Y - 5, 9, 2, tr[3] if era < 4 else w[3])
    for px in (3, 6, 9):
        cv.rect(px, FOOT_Y - 3, 1, 3, tr[0])
    # Tiny harbor boat moored right beside pier!
    boat_col = r[2] if race != "elf" else w[3]
    cv.rect(11, FOOT_Y - 4, 5, 2, boat_col)
    cv.rect(13, FOOT_Y - 9, 1, 5, tr[2])
    sail = hx("#f6f0e0") if era < 6 else acc[3]
    cv.rect(14, FOOT_Y - 9, 2, 3, sail)
    if era >= 2:
        # Mooring bollard & dockside barrel
        cv.rect(4, FOOT_Y - 7, 2, 2, tr[2]); cv.put(4, FOOT_Y - 7, tr[3])
    if era >= 3:
        # Pier warehouse crate + lantern post
        cv.shaded_rect(3, FOOT_Y - 9, 4, 4, w if era >= 4 else tr)
        cv.put(8, FOOT_Y - 8, gl[3]); cv.rect(8, FOOT_Y - 7, 1, 2, tr[2])
    if era >= 5:
        # Steamship funnel!
        cv.rect(12, FOOT_Y - 7, 2, 3, tr[0]); cv.put(12, FOOT_Y - 9, hx("#dedad4"))
    if era >= 6:
        cv.rect(11, FOOT_Y - 4, 5, 1, gl[3])
    if era >= 7:
        cv.put(13, FOOT_Y - 11, hx("#ffffff"))


def _draw_watchtower(cv: MiniCanvas, pal: Dict, acc: Tuple, race: str, era: int) -> None:
    w, r, tr, gl = pal["wall"], pal["roof"], pal["trim"], pal["glow"]
    th = 8 + (era // 2) + (1 if era >= 5 else 0)
    top_y = max(3, FOOT_Y - th)
    # Tapered slender guard tower!
    cv.shaded_rect(6, top_y, 6, FOOT_Y - top_y, w if era >= 3 else tr)
    cv.shaded_rect(5, top_y - 2, 8, 2, w if era >= 3 else tr)
    if race == "demon":
        cv.line(5, top_y - 2, 3, top_y - 5, r[3])
        cv.line(12, top_y - 2, 14, top_y - 5, r[2])
        cv.put(8, top_y - 1, gl[3]); cv.put(9, top_y - 1, gl[3])
    elif race == "elf":
        cv.dome_roof(9, top_y - 2, 4, 3, r)
    elif race == "orc":
        cv.line(5, top_y - 2, 4, top_y - 5, tr[3])
        cv.line(12, top_y - 2, 13, top_y - 5, tr[2])
        cv.rect(8, top_y - 4, 2, 2, tr[3])
    else:
        cv.pitched_roof(9, top_y - 2, 4, 3, r if era < 6 else acc)
    # Glowing beacon slit
    cv.rect(8, top_y + 2, 2, 2, gl[3])
    cv.rect(8, FOOT_Y - 3, 2, 3, pal["ink"][0])
    if era >= 5:
        cv.rect(4, top_y + 1, 1, 4, acc[2])
    if era >= 6:
        cv.circle_outline(9, top_y - 3, 4, 2, gl[3])
    if era >= 7:
        cv.put(9, 1, hx("#ffffff"))


DRAW_TYPE = {
    "set": _draw_minor_settlement,
    "farm": _draw_farm,
    "mine": _draw_mine,
    "market": _draw_market,
    "barracks": _draw_barracks,
    "dock": _draw_dock,
    "watchtower": _draw_watchtower,
}


def apply_mini_path_stamp(cv: MiniCanvas, path: str, era: int, btype: str) -> None:
    """Adds subtle crisp corner path stamp ensuring all 12 paths stay uniquely shaped."""
    if path == "unaligned":
        # Tiny grounded royal pennant on right edge (no floating pixels!)
        px = 15 if btype != "dock" else 1
        py = max(2, FOOT_Y - 6 - (era // 3))
        cv.rect(px, py, 1, FOOT_Y - py, hx("#543b24"))
        cv.put(min(CW - 1, px + 1), py, hx("#dab46c"))
        return

    acc = PATH_ACCENTS[path]
    if path in HYBRID_PARENTS:
        pa, pb = HYBRID_PARENTS[path]
        _stamp_corner(cv, pa, PATH_ACCENTS[pa], "left", era)
        _stamp_corner(cv, pb, PATH_ACCENTS[pb], "right", era)
        top_y = cv.find_top_y(4, 14)
        jy = max(1, top_y - 1) if btype == "dock" else max(0, top_y - 2)
        cv.rect(8, jy, 2, 1, acc[3]); cv.put(8, max(0, jy - 1), acc[2])
        return

    _stamp_corner(cv, path, acc, "both", era)


def _stamp_corner(cv: MiniCanvas, motif: str, acc: Tuple, side: str, era: int) -> None:
    do_l = side in ("left", "both")
    do_r = side in ("right", "both")
    h = min(10, 4 + era)
    y = FOOT_Y - h
    if motif == "magic":
        if do_l:
            cv.rect(1, max(3, y + 1), 1, 3, acc[2]); cv.put(1, max(2, y), acc[3])
        if do_r:
            cv.rect(16, max(3, y + 2), 1, 2, acc[2]); cv.put(16, max(2, y + 1), acc[3])
    elif motif == "cultivation":
        if do_l:
            cv.rect(0, max(3, y + 2), 2, 2, acc[2]); cv.put(1, max(2, y + 1), acc[3])
        if do_r:
            cv.rect(16, max(3, y + 2), 2, 2, acc[1]); cv.put(16, max(2, y + 1), acc[3])
    elif motif == "martial_arts":
        if do_l:
            cv.rect(1, y, 1, h, hx("#4e3622")); cv.rect(0, y, 1, 3, acc[2])
        if do_r:
            cv.rect(16, y, 1, h, hx("#4e3622")); cv.rect(17, y, 1, 3, acc[2])
    elif motif == "technology":
        if do_l:
            cv.rect(1, y, 1, h, acc[1]); cv.rect(0, y, 2, 1, acc[3])
        if do_r:
            cv.rect(16, y, 1, h, acc[1]); cv.rect(16, y, 2, 1, acc[3])
    elif motif == "steampunk":
        if do_l:
            cv.rect(0, max(3, FOOT_Y - 6), 2, 6, acc[1]); cv.put(1, max(2, FOOT_Y - 7), acc[3])
        if do_r:
            cv.rect(16, FOOT_Y - 4, 2, 4, acc[1]); cv.put(16, FOOT_Y - 5, acc[3])
    elif motif == "biology":
        if do_l:
            cv.line(3, FOOT_Y - 1, 1, max(4, y + 2), acc[1]); cv.put(1, max(3, y + 1), acc[3])
        if do_r:
            cv.line(14, FOOT_Y - 1, 16, max(4, y + 2), acc[0]); cv.put(16, max(3, y + 1), acc[3])


def bake_all_districts() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    total = 0
    unique_hashes = set()
    atlases: Dict[str, str] = {}

    for btype in DISTRICT_TYPES:
        draw_fn = DRAW_TYPE[btype]
        for race in RACES:
            pal = RACE_PALETTES[race]
            sheet = Image.new("RGBA", (CW * len(PATHS), CH * len(ERAS)), T)
            for row_i, era in enumerate(ERAS):
                for col_i, path in enumerate(PATHS):
                    cv = MiniCanvas()
                    acc = PATH_ACCENTS[path]
                    draw_fn(cv, pal, acc, race, era)
                    apply_mini_path_stamp(cv, path, era, btype)
                    sprite = cv.apply_selective_outline(pal["ink"][0], pal["ink"][2])
                    raw = bytes(sprite.tobytes())
                    for ai in range(3, len(raw), 4):
                        assert raw[ai] in (0, 255), f"Partial alpha in {btype}/{race}/{era}/{path}"
                    digest = hashlib.sha1(raw).digest()
                    unique_hashes.add(digest)
                    sheet.paste(sprite, (col_i * CW, row_i * CH))
                    total += 1
            out_name = f"{btype}_{race}.png"
            sheet.save(OUT_DIR / out_name)
            atlases[f"{btype}_{race}"] = f"res://assets/sprites/buildings/modular/{out_name}"

    manifest = {
        "cell_w": CW,
        "cell_h": CH,
        "foot_y": FOOT_Y,
        "types": DISTRICT_TYPES,
        "races": RACES,
        "paths": PATHS,
        "eras": ERAS,
        "atlas_count": len(atlases),
        "total_districts_and_settlements": total,
        "unique_hashes": len(unique_hashes),
        "grand_total_with_capitals": total + 504,
        "atlases": atlases,
    }
    (OUT_DIR / "districts_manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(f"BAKED: {total} sprites across {len(atlases)} atlases ({len(unique_hashes)} unique hashes) | GRAND TOTAL WITH CAPITALS = {total + 504}")


def write_preview(out_path: Path) -> None:
    """2x visual preview: rows = 7 building types x 3 eras (1, 4, 7), cols = 6 races (Era 4 path varied)."""
    sample_eras = [1, 4, 7]
    zoom = 2
    pad = 4
    bg = hx("#4e8f48")
    cols = len(RACES)
    rows = len(DISTRICT_TYPES) * len(sample_eras)
    cw_p = CW * zoom + pad
    ch_p = CH * zoom + pad
    sheet = Image.new("RGBA", (cols * cw_p + pad, rows * ch_p + pad), bg)

    row_y = 0
    for btype in DISTRICT_TYPES:
        for era in sample_eras:
            for ci, race in enumerate(RACES):
                atlas = Image.open(OUT_DIR / f"{btype}_{race}.png").convert("RGBA")
                path_i = (ci + (0 if era == 1 else (1 if era == 4 else 7))) % len(PATHS)
                crop = atlas.crop((path_i * CW, (era - 1) * CH, (path_i + 1) * CW, era * CH))
                big = crop.resize((CW * zoom, CH * zoom), Image.NEAREST)
                sheet.paste(big, (pad + ci * cw_p, pad + row_y * ch_p), big)
            row_y += 1
    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path)
    print(f"PREVIEW: {out_path}")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", type=str, default="")
    args = ap.parse_args()
    bake_all_districts()
    if args.preview:
        write_preview(Path(args.preview))


if __name__ == "__main__":
    main()
