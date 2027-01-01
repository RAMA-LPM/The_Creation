#!/usr/bin/env python3
"""Deterministic baker for Phase 2C (Path Wonders) & Phase 2D (Race Ruins).

Generates 84 genuinely unique pixel-art sprites packed into 18 compact atlases:
  - assets/sprites/buildings/modular/wonder_<race>.png     (288x28 = 12 path cols x 1 row of 24x28) -> 72 sprites
  - assets/sprites/buildings/modular/ruin_cap_<race>.png   (32x32) -> 6 capital ruins
  - assets/sprites/buildings/modular/ruin_minor_<race>.png (18x18) -> 6 minor ruins

Grand total with Phase 2A (504) + Phase 2B (3,528): 4,116 unique building sprites!
Strictly leaves approved Phase 2A & 2B PNGs untouched.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import sys
from pathlib import Path
from typing import Dict, List, Tuple

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bake_modular_buildings as b2a

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "sprites" / "buildings" / "modular"

RGBA = Tuple[int, int, int, int]
T: RGBA = (0, 0, 0, 0)
WW, WH, WFOOT = 24, 28, 24

RACES = b2a.RACES
PATHS = b2a.PATHS
HYBRID_PARENTS = b2a.HYBRID_PARENTS
RACE_PALETTES = b2a.RACE_PALETTES
PATH_ACCENTS = b2a.PATH_ACCENTS
hx = b2a.hx


def _draw_plinth(cv: b2a.Canvas, pal: Dict, acc: Tuple, width: int = 12) -> int:
    x0 = (WW - width) // 2
    cv.shaded_rect(x0, WFOOT - 3, width, 3, pal["wall"])
    cv.rect(x0 + 1, WFOOT - 4, width - 2, 1, acc[2])
    return WFOOT - 4


def _draw_wonder_base(cv: b2a.Canvas, pal: Dict, acc: Tuple, race: str, path: str) -> None:
    cx = WW // 2
    w, r, tr, gl = pal["wall"], pal["roof"], pal["trim"], pal["glow"]
    top_p = _draw_plinth(cv, pal, acc, 14 if path in HYBRID_PARENTS else 12)

    if path == "unaligned":
        # Royal Founder Obelisk tailored to each race's material & crown
        cv.shaded_rect(cx - 3, top_p - 12, 6, 12, w)
        cv.rect(cx - 1, top_p - 10, 2, 8, acc[2])
        if race == "elf":
            cv.dome_roof(cx, top_p - 12, 4, 4, r)
        elif race == "demon":
            cv.line(cx - 2, top_p - 12, cx - 5, top_p - 17, r[3])
            cv.line(cx + 2, top_p - 12, cx + 5, top_p - 17, r[2])
        elif race == "orc":
            cv.line(cx - 3, top_p - 10, cx - 6, top_p - 15, tr[3])
            cv.line(cx + 3, top_p - 10, cx + 6, top_p - 15, tr[2])
            cv.pitched_roof(cx, top_p - 12, 3, 4, tr)
        elif race == "dragon":
            cv.shaded_rect(cx - 4, top_p - 14, 8, 3, r)
            cv.put(cx, top_p - 16, gl[3]); cv.put(cx - 1, top_p - 16, gl[3])
        elif race == "dwarf":
            cv.shaded_rect(cx - 4, top_p - 11, 8, 3, r)
            cv.shaded_rect(cx - 2, top_p - 15, 4, 4, tr)
        else:
            cv.pitched_roof(cx, top_p - 12, 3, 5, r)
        cv.put(cx, top_p - 6, gl[3])

    elif path == "magic":
        # Floating violet Arcane Crystal Spire anchored above carved rune pedestal
        cv.shaded_rect(cx - 4, top_p - 4, 8, 4, w)
        cv.rect(cx - 1, top_p - 5, 2, 1, acc[3])
        cv.pitched_roof(cx, top_p - 12, 3, 7, acc)
        for ry in range(3):
            sp = 2 - ry
            cv.rect(cx - sp, top_p - 11 + ry, sp * 2 + 1, 1, acc[1 if ry > 0 else 2])
        cv.put(cx - 1, top_p - 16, hx("#ffffff"))
        cv.circle_outline(cx, top_p - 11, 7, 2, acc[3])

    elif path == "cultivation":
        # Curved multi-tier Jade Immortal Pagoda
        cv.shaded_rect(cx - 5, top_p - 4, 10, 4, w)
        cv.rect(cx - 7, top_p - 5, 14, 1, acc[2]); cv.put(cx - 8, top_p - 6, acc[3]); cv.put(cx + 8, top_p - 6, acc[2])
        cv.shaded_rect(cx - 4, top_p - 10, 8, 5, w)
        cv.rect(cx - 6, top_p - 11, 12, 1, acc[2]); cv.put(cx - 7, top_p - 12, acc[3]); cv.put(cx + 7, top_p - 12, acc[2])
        cv.shaded_rect(cx - 3, top_p - 15, 6, 4, acc)
        cv.pitched_roof(cx, top_p - 15, 4, 3, r)
        cv.put(cx, top_p - 19, hx("#d6fff8"))

    elif path == "martial_arts":
        # Colossal War-Blade Monument & crimson dojo gate
        cv.shaded_rect(cx - 5, top_p - 3, 10, 3, w)
        cv.rect(cx - 2, top_p - 17, 4, 14, hx("#c8d2dc"))
        cv.rect(cx - 2, top_p - 17, 2, 14, hx("#f0f4f8"))
        cv.rect(cx - 1, top_p - 19, 2, 2, hx("#ffffff"))
        cv.rect(cx - 5, top_p - 8, 10, 2, tr[3])
        cv.rect(cx - 6, top_p - 7, 2, 2, acc[2]); cv.rect(cx + 4, top_p - 7, 2, 2, acc[2])
        cv.rect(3, top_p - 11, 1, 11, tr[1]); cv.rect(2, top_p - 11, 2, 5, acc[2])
        cv.rect(WW - 4, top_p - 11, 1, 11, tr[1]); cv.rect(WW - 4, top_p - 11, 2, 5, acc[2])

    elif path == "technology":
        # Cyan Star Reactor Dome + twin dish pylons
        cv.shaded_rect(cx - 5, top_p - 5, 10, 5, w)
        cv.dome_roof(cx, top_p - 5, 6, 7, acc)
        cv.rect(cx - 2, top_p - 9, 4, 4, hx("#e4faff"))
        cv.rect(cx - 1, top_p - 17, 2, 5, acc[3])
        cv.put(cx, top_p - 18, hx("#ffffff"))
        cv.rect(3, top_p - 12, 1, 12, w[2]); cv.rect(2, top_p - 13, 3, 2, acc[3])
        cv.rect(WW - 4, top_p - 12, 1, 12, w[1]); cv.rect(WW - 5, top_p - 13, 3, 2, acc[3])

    elif path == "steampunk":
        # Grand Brass Clocktower + boiler stack + cog crown
        cv.shaded_rect(cx - 4, top_p - 15, 8, 15, w)
        cv.rect(cx - 3, top_p - 13, 6, 5, hx("#f8e090"))
        cv.put(cx, top_p - 11, hx("#281c14")); cv.put(cx + 1, top_p - 11, hx("#281c14")); cv.put(cx, top_p - 12, hx("#281c14"))
        cv.pitched_roof(cx, top_p - 15, 5, 4, acc)
        cv.rect(3, top_p - 11, 3, 11, acc[1]); cv.put(4, top_p - 13, hx("#dad6ce"))
        cv.circle_outline(WW - 5, top_p - 7, 3, 3, acc[3]); cv.put(WW - 5, top_p - 7, tr[0])

    elif path == "biology":
        # Pulsing Emerald Bio-Titan Spore Spire + living tendrils
        cv.shaded_rect(cx - 4, top_p - 9, 8, 9, w)
        cv.dome_roof(cx, top_p - 9, 5, 6, acc)
        cv.rect(cx - 1, top_p - 11, 2, 4, hx("#e0ffb8"))
        cv.line(cx - 5, top_p, 3, top_p - 9, acc[1]); cv.rect(2, top_p - 11, 3, 3, acc[3])
        cv.line(cx + 5, top_p, WW - 4, top_p - 9, acc[0]); cv.rect(WW - 5, top_p - 11, 3, 3, acc[2])

    elif path == "magitech":
        # Crystal core inside twin cyan reactor ring
        cv.shaded_rect(cx - 5, top_p - 5, 10, 5, w)
        cv.pitched_roof(cx, top_p - 10, 3, 6, PATH_ACCENTS["magic"])
        cv.circle_outline(cx, top_p - 11, 7, 4, PATH_ACCENTS["technology"][3])
        cv.rect(cx - 1, top_p - 18, 2, 3, hx("#ffffff"))

    elif path == "spiritual_evolution":
        # Living Jade World-Tree Pagoda with spore bulbs
        cv.shaded_rect(cx - 4, top_p - 8, 8, 8, w)
        cv.rect(cx - 6, top_p - 9, 12, 1, PATH_ACCENTS["cultivation"][2])
        cv.dome_roof(cx, top_p - 9, 7, 6, PATH_ACCENTS["biology"])
        cv.put(cx - 6, top_p - 11, hx("#ccffe0")); cv.put(cx + 6, top_p - 11, hx("#ccffe0"))
        cv.put(cx, top_p - 17, hx("#ffffff"))

    elif path == "biomechanical":
        # Brass-ribbed living organon tower with copper chimney & emerald bulb
        cv.shaded_rect(cx - 5, top_p - 12, 10, 12, w)
        cv.circle_outline(cx, top_p - 8, 3, 3, PATH_ACCENTS["steampunk"][3])
        cv.dome_roof(cx, top_p - 12, 5, 5, PATH_ACCENTS["biology"])
        cv.rect(3, top_p - 12, 2, 12, PATH_ACCENTS["steampunk"][2]); cv.put(3, top_p - 14, hx("#dad6ce"))
        cv.line(cx + 5, top_p, WW - 4, top_p - 10, PATH_ACCENTS["biology"][2])
        cv.rect(WW - 5, top_p - 12, 3, 3, PATH_ACCENTS["biology"][3])

    elif path == "cyber_martial_arts":
        # Plasma Nova-Blade Monument framed by cyan antenna pylons
        cv.shaded_rect(cx - 5, top_p - 4, 10, 4, w)
        cv.rect(cx - 2, top_p - 18, 4, 14, PATH_ACCENTS["martial_arts"][2])
        cv.rect(cx - 1, top_p - 19, 2, 15, hx("#ffd2b4"))
        cv.rect(cx - 6, top_p - 9, 12, 2, PATH_ACCENTS["technology"][3])
        cv.rect(3, top_p - 12, 1, 12, PATH_ACCENTS["technology"][2]); cv.put(3, top_p - 13, hx("#c4f2ff"))
        cv.rect(WW - 4, top_p - 12, 1, 12, PATH_ACCENTS["technology"][2]); cv.put(WW - 4, top_p - 13, hx("#c4f2ff"))

    else:  # arcane_cultivation
        # Celestial Starlight Rune Pagoda
        cv.shaded_rect(cx - 5, top_p - 5, 10, 5, w)
        cv.rect(cx - 7, top_p - 6, 14, 1, PATH_ACCENTS["cultivation"][3])
        cv.shaded_rect(cx - 3, top_p - 12, 6, 6, PATH_ACCENTS["magic"])
        cv.circle_outline(cx, top_p - 14, 8, 3, acc[3])
        cv.rect(cx - 1, top_p - 19, 2, 4, hx("#ffffff"))

    # Add a tiny distinct race badge pixel pair on the plinth front so all 72 wonders differ per race too
    cv.put(cx - 2, WFOOT - 2, r[2]); cv.put(cx + 1, WFOOT - 2, gl[3])


def _draw_ruin_cap(cv: b2a.Canvas, pal: Dict, race: str) -> None:
    w, r, tr, gl = pal["wall"], pal["roof"], pal["trim"], pal["glow"]
    fy = 26
    # Collapsed rubble mound base
    cv.shaded_rect(6, fy - 4, 20, 4, w)
    cv.shaded_rect(8, fy - 7, 15, 3, (w[0], w[0], w[1], w[2]))
    # Broken jagged left wall
    cv.shaded_rect(7, fy - 12, 6, 8, w)
    cv.rect(9, fy - 14, 2, 2, w[2])
    # Crumbled doorway & scattered fallen bricks
    cv.rect(14, fy - 5, 4, 5, pal["ink"][0])
    cv.rect(20, fy - 9, 4, 5, w[1])
    cv.rect(4, fy - 2, 2, 2, w[2]); cv.rect(26, fy - 2, 2, 2, w[1])

    if race == "elf":
        # Overgrown emerald vines & snapped white arch
        cv.line(9, fy - 13, 14, fy - 10, w[3])
        cv.rect(6, fy - 6, 4, 2, r[2]); cv.rect(20, fy - 7, 5, 2, r[3])
        cv.put(12, fy - 3, r[3]); cv.put(18, fy - 2, r[2])
    elif race == "dwarf":
        # Cracked bronze keystone & dying furnace ember
        cv.rect(10, fy - 8, 8, 2, r[1])
        cv.put(15, fy - 3, gl[2]); cv.put(16, fy - 2, gl[1])
    elif race == "orc":
        # Charred spikes & snapped bone tusk lying sideways
        cv.line(8, fy - 12, 6, fy - 16, tr[2])
        cv.line(21, fy - 9, 25, fy - 6, tr[3])
        cv.put(15, fy - 2, gl[1])
    elif race == "demon":
        # Shattered obsidian horn + glowing cooling lava crack
        cv.line(8, fy - 12, 5, fy - 18, r[2])
        cv.line(22, fy - 4, 27, fy - 9, r[1])
        cv.rect(15, fy - 5, 2, 5, gl[1]); cv.put(15, fy - 3, gl[2])
    elif race == "dragon":
        # Fallen golden ziggurat blocks + charred wing strut
        cv.rect(10, fy - 10, 5, 3, r[2]); cv.rect(18, fy - 6, 4, 2, r[3])
        cv.line(21, fy - 8, 26, fy - 13, r[2])
        cv.put(16, fy - 3, gl[2])
    else:  # human
        # Crumbled terracotta roof patch & broken timber beam
        cv.rect(7, fy - 13, 5, 2, r[1])
        cv.line(18, fy - 9, 23, fy - 5, tr[2])


def _draw_ruin_minor(cv: b2a.Canvas, pal: Dict, race: str) -> None:
    w, r, tr, gl = pal["wall"], pal["roof"], pal["trim"], pal["glow"]
    fy = 15
    cv.shaded_rect(4, fy - 3, 10, 3, w)
    cv.shaded_rect(5, fy - 6, 4, 3, w)
    cv.rect(10, fy - 5, 3, 2, w[1])
    cv.put(3, fy - 1, w[2]); cv.put(14, fy - 1, w[1])
    if race == "elf":
        cv.rect(5, fy - 6, 3, 1, r[2]); cv.put(11, fy - 4, r[3])
    elif race == "dwarf":
        cv.rect(6, fy - 3, 4, 1, r[2]); cv.put(8, fy - 2, gl[1])
    elif race == "orc":
        cv.line(5, fy - 6, 3, fy - 8, tr[3]); cv.put(11, fy - 3, gl[1])
    elif race == "demon":
        cv.line(12, fy - 5, 14, fy - 8, r[2]); cv.put(8, fy - 2, gl[2])
    elif race == "dragon":
        cv.rect(6, fy - 4, 4, 1, r[3]); cv.put(11, fy - 3, gl[2])
    else:
        cv.rect(5, fy - 7, 3, 1, r[1]); cv.put(11, fy - 3, tr[2])


def bake_wonders_and_ruins() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    wonder_hashes = set()
    ruin_hashes = set()
    wonders_map: Dict[str, str] = {}
    ruin_cap_map: Dict[str, str] = {}
    ruin_minor_map: Dict[str, str] = {}

    for race in RACES:
        pal = RACE_PALETTES[race]
        sheet = Image.new("RGBA", (WW * len(PATHS), WH), T)
        for ci, path in enumerate(PATHS):
            cv = b2a.Canvas(WW, WH)
            _draw_wonder_base(cv, pal, PATH_ACCENTS[path], race, path)
            sp = cv.apply_selective_outline(pal["ink"][0], pal["ink"][2])
            raw = bytes(sp.tobytes())
            for ai in range(3, len(raw), 4):
                assert raw[ai] in (0, 255), f"Partial alpha in wonder {race}/{path}"
            wonder_hashes.add(hashlib.sha1(raw).digest())
            sheet.paste(sp, (ci * WW, 0))
        wp = OUT_DIR / f"wonder_{race}.png"
        sheet.save(wp)
        wonders_map[race] = f"res://assets/sprites/buildings/modular/wonder_{race}.png"

        # Capital ruin (32x32)
        rc = b2a.Canvas(32, 32)
        _draw_ruin_cap(rc, pal, race)
        rc_img = rc.apply_selective_outline(pal["ink"][0], pal["ink"][2])
        ruin_hashes.add(hashlib.sha1(bytes(rc_img.tobytes())).digest())
        rcp = OUT_DIR / f"ruin_cap_{race}.png"
        rc_img.save(rcp)
        ruin_cap_map[race] = f"res://assets/sprites/buildings/modular/ruin_cap_{race}.png"

        # Minor ruin (18x18)
        rm = b2a.Canvas(18, 18)
        _draw_ruin_minor(rm, pal, race)
        rm_img = rm.apply_selective_outline(pal["ink"][0], pal["ink"][2])
        ruin_hashes.add(hashlib.sha1(bytes(rm_img.tobytes())).digest())
        rmp = OUT_DIR / f"ruin_minor_{race}.png"
        rm_img.save(rmp)
        ruin_minor_map[race] = f"res://assets/sprites/buildings/modular/ruin_minor_{race}.png"

    manifest = {
        "wonder_w": WW,
        "wonder_h": WH,
        "wonder_foot_y": WFOOT,
        "total_wonders": len(RACES) * len(PATHS),
        "unique_wonder_hashes": len(wonder_hashes),
        "total_ruins": len(RACES) * 2,
        "unique_ruin_hashes": len(ruin_hashes),
        "grand_total_all_modular_sprites": 504 + 3528 + len(RACES) * len(PATHS) + len(RACES) * 2,
        "wonders": wonders_map,
        "ruin_cap": ruin_cap_map,
        "ruin_minor": ruin_minor_map,
    }
    (OUT_DIR / "wonders_ruins_manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(f"BAKED: {manifest['total_wonders']} wonders ({len(wonder_hashes)} unique), {manifest['total_ruins']} ruins ({len(ruin_hashes)} unique) | GRAND TOTAL = {manifest['grand_total_all_modular_sprites']}")


def write_preview(out_path: Path) -> None:
    zoom = 2
    pad = 4
    bg = hx("#4e8f48")
    # Top 6 rows: 6 races x 12 path wonders; bottom row: 6 cap ruins + 6 minor ruins
    cols = len(PATHS)
    cw_p = WW * zoom + pad
    ch_p = WH * zoom + pad
    sheet = Image.new("RGBA", (cols * cw_p + pad, (len(RACES) + 2) * ch_p + pad), bg)

    for ri, race in enumerate(RACES):
        atlas = Image.open(OUT_DIR / f"wonder_{race}.png").convert("RGBA")
        for ci in range(cols):
            crop = atlas.crop((ci * WW, 0, (ci + 1) * WW, WH))
            big = crop.resize((WW * zoom, WH * zoom), Image.NEAREST)
            sheet.paste(big, (pad + ci * cw_p, pad + ri * ch_p), big)

    ry = len(RACES) * ch_p + pad
    for ci, race in enumerate(RACES):
        rc = Image.open(OUT_DIR / f"ruin_cap_{race}.png").convert("RGBA").resize((48, 48), Image.NEAREST)
        sheet.paste(rc, (pad + ci * cw_p, ry), rc)
        rm = Image.open(OUT_DIR / f"ruin_minor_{race}.png").convert("RGBA").resize((36, 36), Image.NEAREST)
        sheet.paste(rm, (pad + ci * cw_p + 6, ry + ch_p), rm)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path)
    print(f"PREVIEW: {out_path}")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", type=str, default="")
    args = ap.parse_args()
    bake_wonders_and_ruins()
    if args.preview:
        write_preview(Path(args.preview))


if __name__ == "__main__":
    main()
