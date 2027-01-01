#!/usr/bin/env python3
"""Deterministic pixel-art world asset baker for The Creation.

Bakes crisp 1:1 RGBA8 PNG assets (binary alpha 0 or 255 only) into:
- assets/sprites/props/      (trees, pines, palms, cactus, bushes, flowers, boulders, ores)
- assets/sprites/buildings/  (Era 1-7 capitals 32x32, settlements 18x18, ruins)
- assets/ui/panel_slate_brass.png (24x24 9-slice warm dark-timber-slate & brass HUD frame)

Follows locked hue-shifted palette harmony (cool blue-green/plum shadows, warm yellow-green/amber highlights),
top-left sun lighting, selective outline (no continuous bottom outline on standing props!).
"""

from __future__ import annotations

from pathlib import Path
from typing import Dict, List, Optional, Tuple

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
PROPS_DIR = ROOT / "assets" / "sprites" / "props"
BLD_DIR = ROOT / "assets" / "sprites" / "buildings"
UI_DIR = ROOT / "assets" / "ui"

RGBA = Tuple[int, int, int, int]
T: RGBA = (0, 0, 0, 0)


def hx(h: str, a: int = 255) -> RGBA:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def assert_binary_alpha(img: Image.Image, name: str) -> None:
    for p in img.get_flattened_data():
        assert p[3] in (0, 255), f"Partial alpha in {name}: {p}"


def save_grid(
    out_dir: Path,
    name: str,
    rows: List[str],
    pal: Dict[str, RGBA],
    outline_dark: Optional[RGBA] = None,
    outline_lit: Optional[RGBA] = None,
    skip_bottom_outline: bool = True,
) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    h = len(rows)
    w = len(rows[0])
    for r in rows:
        assert len(r) == w, f"{name}: row width mismatch ({len(r)} != {w}): {r}"
    grid: List[List[Optional[RGBA]]] = [[None] * w for _ in range(h)]
    lowest_y = -1
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch != "." and ch != " ":
                grid[y][x] = pal[ch]
                if y > lowest_y:
                    lowest_y = y

    img = Image.new("RGBA", (w, h), T)
    px = img.load()
    for y in range(h):
        for x in range(w):
            if grid[y][x] is not None:
                px[x, y] = grid[y][x]

    if outline_dark is not None:
        ol_lit = outline_lit if outline_lit is not None else outline_dark
        for y in range(h):
            for x in range(w):
                if grid[y][x] is not None:
                    continue
                if skip_bottom_outline and y > lowest_y:
                    continue
                has_n = y > 0 and grid[y - 1][x] is not None
                has_s = y < h - 1 and grid[y + 1][x] is not None
                has_w = x > 0 and grid[y][x - 1] is not None
                has_e = x < w - 1 and grid[y][x + 1] is not None
                if has_n or has_s or has_w or has_e:
                    if (has_s or has_e) and not (has_n or has_w):
                        px[x, y] = ol_lit
                    else:
                        px[x, y] = outline_dark

    assert_binary_alpha(img, name)
    img.save(out_dir / f"{name}.png")


def bake_props() -> None:
    # Shared hue-shifted foliage & earth palette matching world_palette.hex
    p = {
        "0": hx("#193d24"),  # canopy deep cool shadow
        "1": hx("#265c31"),  # canopy dark
        "2": hx("#357a3c"),  # canopy mid olive-green
        "3": hx("#5ab052"),  # canopy sunlit green
        "4": hx("#82d159"),  # canopy warm highlight
        "t": hx("#4a2f1d"),  # trunk shadow
        "T": hx("#694329"),  # trunk mid bark
        "b": hx("#8c5e3a"),  # trunk lit bark
        "w": hx("#c9dfee"),  # snow shade
        "W": hx("#f0f7fc"),  # snow lit
        "c": hx("#bf9a54"),  # sand dark / coconut rim
        "p": hx("#ed8aa8"),  # pink blossom
        "y": hx("#f5e25d"),  # gold flower / ore
        "Y": hx("#fff4b0"),  # bright gold glint
        "r": hx("#323a44"),  # cliff/rock dark
        "R": hx("#4a5562"),  # rock mid-dark
        "m": hx("#687686"),  # rock mid
        "M": hx("#8c9aa8"),  # rock lit
        "i": hx("#9fd1e6"),  # iron glint
        "I": hx("#e8f4fc"),  # iron highlight
        "g": hx("#2e8a42"),  # cactus mid
        "G": hx("#64c05c"),  # cactus lit
    }
    ink_veg = hx("#14281a")
    ink_veg_lit = hx("#2e5832")
    ink_rock = hx("#202630")
    ink_rock_lit = hx("#485464")

    # Oak small (16x20) — clustered sunlit crown, grounded roots, no bottom outline!
    save_grid(PROPS_DIR, "oak_small", [
        "................",
        "......343.......",
        "....3444332.....",
        "...344333221....",
        "..34333222110...",
        "..33322221100...",
        ".2322221111000..",
        ".2222111110000..",
        "..11111000000...",
        "...000000000....",
        "......bTt0......",
        "......bTt.......",
        "......bTt.......",
        "......bTt.......",
        "......bTt.......",
        ".....bTTtt......",
        "................",
        "................",
        "................",
        "................",
    ], p, ink_veg, ink_veg_lit)

    # Oak large (20x24) — heroic billowing canopy with organic sub-lobes!
    save_grid(PROPS_DIR, "oak_large", [
        "....................",
        ".......3443.........",
        ".....34444332.......",
        "....3444333221......",
        "..3343333222110.....",
        ".344333222211100....",
        ".3433222221110000...",
        ".3322221111100000...",
        ".2222211111000000...",
        ".2221111110000000...",
        "..11111000000000....",
        "...000000000000.....",
        ".....000000000......",
        "........bTTt........",
        "........bTTt........",
        "........bTTt........",
        "........bTTt........",
        ".......bTTTtt.......",
        "......bT.TT.tt......",
        "....................",
        "....................",
        "....................",
        "....................",
        "....................",
    ], p, ink_veg, ink_veg_lit)

    # Pine (16x22) — tiered spruce boughs with cool underside shadow!
    save_grid(PROPS_DIR, "pine", [
        "................",
        ".......4........",
        "......342.......",
        "......231.......",
        ".....33210......",
        ".....22100......",
        "....3322100.....",
        "....2211000.....",
        "...332211000....",
        "...211000000....",
        "..33221110000...",
        "..22110000000...",
        "...110000000....",
        ".......bTt......",
        ".......bTt......",
        ".......bTt......",
        "......bTTtt.....",
        "................",
        "................",
        "................",
        "................",
        "................",
    ], p, ink_veg, ink_veg_lit)

    # Pine Snow (16x22) — crisp alpine spruce laden with sunlit snow!
    save_grid(PROPS_DIR, "pine_snow", [
        "................",
        ".......W........",
        "......WWw.......",
        "......231.......",
        ".....WWWw0......",
        ".....w2100......",
        "....WWWWw10.....",
        "....w211000.....",
        "...WWWWw1100....",
        "...211000000....",
        "..WWWWw111000...",
        "..w2110000000...",
        "...110000000....",
        ".......bTt......",
        ".......bTt......",
        ".......bTt......",
        "......bTTtt.....",
        "................",
        "................",
        "................",
        "................",
        "................",
    ], p, ink_veg, hx("#7c9eb8"))

    # Palm (18x22) — swaying tropical trunk + arching fronds + coconuts
    save_grid(PROPS_DIR, "palm", [
        "..................",
        "......34...34.....",
        "...34432..23443...",
        "..33222111122233..",
        ".221..21ct12..122.",
        ".1....11TT11....1.",
        "......1.bT........",
        "........bTt.......",
        ".........bTt......",
        ".........bTt......",
        "..........bTt.....",
        "..........bTt.....",
        ".........bTt......",
        ".........bTt......",
        "........bTt.......",
        "........bTt.......",
        ".......bTTtt......",
        "..................",
        "..................",
        "..................",
        "..................",
        "..................",
    ], p, ink_veg, ink_veg_lit)

    # Cactus (12x18) — ribbed saguaro with tiny pink flower!
    save_grid(PROPS_DIR, "cactus", [
        "............",
        ".....p......",
        "....G3g.....",
        "....G3g.....",
        "..g.G3g.....",
        ".G3gG3g..g..",
        ".G3gG3g.G3g.",
        ".G3GG3g.G3g.",
        "..gGG3GG3g..",
        "....G3g.g...",
        "....G3g.....",
        "....G3g.....",
        "....G3g.....",
        "....G3g.....",
        "....G3g.....",
        "............",
        "............",
        "............",
    ], p, ink_veg, ink_veg_lit)

    # Bush & Berry Bush (12x10)
    save_grid(PROPS_DIR, "bush", [
        "............",
        "....3432....",
        "..3433221...",
        ".332221110..",
        ".222111000..",
        "..1100000...",
        "............",
        "............",
        "............",
        "............",
    ], p, ink_veg, ink_veg_lit)

    save_grid(PROPS_DIR, "bush_berry", [
        "............",
        "....3432....",
        "..3p33221...",
        ".3322p1y10..",
        ".22y111000..",
        "..1100000...",
        "............",
        "............",
        "............",
        "............",
    ], p, ink_veg, ink_veg_lit)

    # Meadow Flowers (8x8)
    save_grid(PROPS_DIR, "flowers_gold", [
        "........",
        "........",
        "..y..Y..",
        ".yYy..y.",
        "..3..3..",
        ".....2..",
        "........",
        "........",
    ], p, None, None, False)

    save_grid(PROPS_DIR, "flowers_pink", [
        "........",
        "........",
        "..p..W..",
        ".pWp..p.",
        "..3..3..",
        ".....2..",
        "........",
        "........",
    ], p, None, None, False)

    # Boulder (14x12) — faceted sunlit granite
    save_grid(PROPS_DIR, "boulder", [
        "..............",
        ".....MMMM.....",
        "...MMmmmmMR...",
        "..MmmmmmRRrr..",
        ".mmmmmRRRrrrr.",
        ".mmRRRRrrrrrr.",
        "..RRRRrrrrrr..",
        "...rrrrrrrr...",
        "..............",
        "..............",
        "..............",
        "..............",
    ], p, ink_rock, ink_rock_lit)

    # Iron & Gold Ore (14x12)
    save_grid(PROPS_DIR, "ore_iron", [
        "..............",
        ".....MMIM.....",
        "...MMmIIimR...",
        "..MmIimmRRrr..",
        ".mmmimRRiirrr.",
        ".mmRRRIRrrrrr.",
        "..RRRRrrrrrr..",
        "...rrrrrrrr...",
        "..............",
        "..............",
        "..............",
        "..............",
    ], p, ink_rock, ink_rock_lit)

    save_grid(PROPS_DIR, "ore_gold", [
        "..............",
        ".....MMYM.....",
        "...MMmYYymR...",
        "..MmYymmRRrr..",
        ".mmmymRRyyrrr.",
        ".mmRRRYRrrrrr.",
        "..RRRRrrrrrr..",
        "...rrrrrrrr...",
        "..............",
        "..............",
        "..............",
        "..............",
    ], p, ink_rock, ink_rock_lit)


def bake_buildings() -> None:
    p = {
        # Stone & timber
        "w": hx("#4a2e1d"), "W": hx("#7a4f30"), "h": hx("#a67044"),  # timber/wood
        "t": hx("#b88e56"), "T": hx("#e2be76"),  # thatch/hide
        "s": hx("#4c5664"), "S": hx("#748292"), "l": hx("#a0b0c0"), "L": hx("#d2dee8"),  # stone/masonry
        "d": hx("#2a1f24"),  # dark door/window recess
        "r": hx("#7a2428"), "R": hx("#b43c38"), "p": hx("#dc644c"),  # clay/terracotta roof
        "b": hx("#8e5224"), "B": hx("#d48a34"), "g": hx("#f6d258"), "G": hx("#fff4b0"),  # bronze/gold
        "f": hx("#ff6822"), "F": hx("#ffda52"),  # fire/hearth/lit windows
        "c": hx("#2688a8"), "C": hx("#56e0ff"), "e": hx("#c4ffff"),  # quantum plasma cyan
        "k": hx("#6e2c26"), "K": hx("#a8483c"),  # brick industrial
        "m": hx("#2e5830"), "M": hx("#529244"),  # moss ruin overgrowth
        "a": hx("#303842"),  # iron/soot
        "z": hx("#e4ecf4"),  # bright marble/ivory
    }
    ink = hx("#1c1418")
    ink_l = hx("#443438")

    # ---- CAPITALS (32x32, bottom base ~row 28) ----
    # Era 1: Stone Age Camp (3 hide tents + stone campfire ring + totem rack)
    save_grid(BLD_DIR, "cap_era1", [
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "...............W................",
        "..............WTW...............",
        ".............WTTTW..............",
        "............WTTTTTW.............",
        "...........WTTTtTTTW............",
        "...........WTTdddTTW............",
        ".....W.....WTTdddTTW.....W......",
        "....WTW....WTTTTTTTW....WTW.....",
        "...WTTTW...............WTTTW....",
        "..WTTTTTW.............WTTTTTW...",
        "..WTTtTTW.............WTTtTTW...",
        "..WTTdTTW...ss.f.ss...WTTdTTW...",
        "..WTTdTTW..s..fFf..s..WTTdTTW...",
        "..WTTTTTW...ssFFFss...WTTTTTW...",
        ".............sssss..............",
        "..............wWw...............",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
    ], p, ink, ink_l)

    # Era 2: Tribal Timber Longhouse + Palisade + Banners
    save_grid(BLD_DIR, "cap_era2", [
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "...............g................",
        "...............W................",
        "..............TTT...............",
        ".............TTTTT..............",
        "............TTTTTTT.............",
        "...........TTTtttTTT............",
        "..........TTTtTTTtTTT...........",
        ".........TTTtTTTTTtTTT..........",
        "........TTTtTTTTTTTtTTT.........",
        ".......wWWWWWWWWWWWWWWWw........",
        ".......wWWhhWWFWWWhhWWw.........",
        "...W...wWWhhWWdWWWhhWWw...W.....",
        "..WWW..wWWWWWWdddWWWWWW..WWW....",
        "..WwW..wWWWWWWdddWWWWWW..WwW....",
        "..WwW..wWWWWWWWWWWWWWWW..WwW....",
        "..WwWWWWwWWWWWwwwWWWWwWWWWwW....",
        "..WwWWWWwWWWWWWWWWwwwWWWWwWw....",
        "..wWWWWwWWWWWWWWWWWWWWwWWWWw....",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
    ], p, ink, ink_l)

    # Era 3: Bronze Age Terraced Ziggurat Temple + Twin Braziers
    save_grid(BLD_DIR, "cap_era3", [
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "............gGGGGg..............",
        "...........bBBBBBBb.............",
        "...........bBgGGgBb.............",
        "...........bBBBBBBb.............",
        "..........TTbBBBBbTT............",
        ".........TTTTTddTTTTT...........",
        "........TTTtTTddTTtTTT..........",
        "........TTTtTTTTTTtTTT..........",
        "......b.TTTTTTTTTTTTTT.b........",
        ".....fF.TTtttttttttTTT.Ff.......",
        ".....bB.TTtbbTTTTbbTTT.Bb.......",
        ".....TTtTTtbbTddTbbTTtTTT.......",
        "....TTTTTTtTTTddTTTtTTTTTT......",
        "...TTTTtttTTTTddTTTTtttTTTT.....",
        "...TTTtTTbTTTTddTTTTbTTtTTT.....",
        "..TTTTtTTbTTTTddTTTTbTTtTTTT....",
        "..TTTTTTTbTTTTddTTTTbTTTTTTT....",
        "..ttttttttbbbttttbbbtttttttt....",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
    ], p, ink, ink_l)

    # Era 4: Medieval Grand Stone Keep Castle (twin turrets, red roofs, keep, gate, lit windows!)
    save_grid(BLD_DIR, "cap_era4", [
        "................................",
        "...............ggG..............",
        "...............W................",
        "..............pRp...............",
        ".............pRRRp..............",
        "............pRRRRRp.............",
        "...........pRRrrrRRp............",
        "....pR.....Lllllllls.....Rp.....",
        "...pRRp....LllFFFlls....pRRp....",
        "..pRRRRp...LllFFFlls...pRRRRp...",
        ".pRRrrRRp..Lllllllls..pRRrrRRp..",
        ".Lllsllls..Llslllsll..Lllsllls..",
        ".LlsFslls..Lllllllls..LlsFslls..",
        ".LlsFslls..sSsSsSsSs..LlsFslls..",
        ".Lllsllls..Lllllllls..Lllsllls..",
        ".Lllsllls..LllSSSlls..Lllsllls..",
        ".LllssllLSSLLLSSSLSSSSLllsslls..",
        ".LllsllllsLlFFlllFFlLsllllslls..",
        ".LllsllllsLlllllllllLsllllslls..",
        ".LllsllllsLllgWWWgllLsllllslls..",
        ".LllsllllsLllWWdWWllLsllllslls..",
        ".LllsllllsLllWdddWllLsllllslls..",
        ".LllsllllsLllWdddWllLsllllslls..",
        ".ssssssSSsSsswWWWwssSsSSssssss..",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
    ], p, ink, ink_l)

    # Era 5: Industrial Clocktower Brick Foundry + Smokestacks
    save_grid(BLD_DIR, "cap_era5", [
        "................................",
        "......................LL........",
        "......................aa........",
        "......................aa........",
        ".................aa...aa........",
        "............LLL..aa...aa........",
        "...........LaaaL.KK...KK........",
        "...........LKGKL.KK...KK........",
        "...........LaaaL.KK...KK........",
        "...........KKKKK.KK...KK........",
        "...........KFFFK.KK...KK........",
        "...........KKKKK.KK...KK........",
        "....KKKKK..KKKKK.KK...KK........",
        "...KaaaaKKKKKaaaKKKKKaaaKK......",
        "...KKKKKKKKKKKKKKKKKKKKKKK......",
        "...KKFFKKFFKKFFKKFFKKFFKKK......",
        "...KKFFKKFFKKFFKKFFKKFFKKK......",
        "...KKKKKKKKKKKKKKKKKKKKKKK......",
        "...KKFFKKFFKKdddKFFKKFFKKK......",
        "...KKKKKKKKKddFddKKKKKKKKK......",
        "...KKaKKKKKKdFFFdKKKKKKaKK......",
        "...KKaKKKKKKdFFFdKKKKKKaKK......",
        "...kkkkkkkkkkkkkkkkkkkkkkk......",
        "...aaaaaaaaaaaaaaaaaaaaaaa......",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
    ], p, ink, ink_l)

    # Era 6: Quantum Age Glass Eco-Dome + Cyan Solar Pylons
    save_grid(BLD_DIR, "cap_era6", [
        "................................",
        "...............e................",
        "..............CeC...............",
        "..............cCc...............",
        "............lLLLLLl.............",
        "..........lLLeeCeLLLl...........",
        ".........LLeeCCCCeeLLs..........",
        "........LLeCCCeeCCCLLss.........",
        "...e...LLeCCcCCCCcCCLLss...e....",
        "..CeC..LeCCcCCCCCCcCLLss..CeC...",
        "..cCc..LLCCCCCCCCCCLLLss..cCc...",
        "..sLs..LLLLLLLLLLLLLLsss..sLs...",
        "..sLs..sLsCCsCCCCsCCsLss..sLs...",
        "..sLs..sLsCCsCCCCsCCsLss..sLs...",
        "..sLs..ssLLLLLLLLLLLLsss..sLs...",
        "..sLsssLLLLLsCCCCsLLLLsssLsLs...",
        "..sLsLLCCCCCsCCCCsCCCCCLLLsLs...",
        "..sLsLLCCCCCsCCCCsCCCCCLLLsLs...",
        "..sLsLLLLLLLLLddLLLLLLLLLLsLs...",
        "..ssLLLLLLLLsCeeCsLLLLLLLLsss...",
        "..ssLLLLLLLLsCCCCsLLLLLLLLsss...",
        "...ssssssssssccccsssssssssss....",
        "....CCCCCCCCCCeeCCCCCCCCCCC.....",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
    ], p, ink, hx("#3a6a82"))

    # Era 7: Cosmic Age Golden Star-Citadel + Orbital Ring
    save_grid(BLD_DIR, "cap_era7", [
        "...............G................",
        "..............GgG...............",
        "..............GGG...............",
        "..............zGz...............",
        ".............zzGzz..............",
        "............zzgGgzs.............",
        "...........zLzgGgLzs............",
        "..........zLzzGGGzzzs...........",
        ".........gzzLzeceLzgz...........",
        "........gG.zLzeCeLz.Gg..........",
        ".......gG..zzLCCCzz..Gg.........",
        "......gG..zzzLLLLLzz..Gg........",
        ".....gg.zzzzLzeceLzzzz.gg.......",
        "....gGGGGGGGzLCCCzGGGGGGGg......",
        "...gGGzzzzzzLzeCeLzzzzzzGGg.....",
        "....gg..zzzzLCCCCLzzzz..gg......",
        "........zzgGLCCCCLGgzz..........",
        "........zzgGLzGGzLGgzz..........",
        ".......zzggGLzGGzLGggzz.........",
        "......zzggGLzLGGzLGgggzz........",
        "......zzggGLzLceLzLGggzz........",
        ".....zzggggLzzCCzzLggggzz.......",
        ".....bbbbbbbbbGGbbbbbbbbb.......",
        "......GGGGGGGGeeGGGGGGGG........",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
    ], p, hx("#281c28"), hx("#846444"))

    # Collapsed Capital Ruin (32x32)
    save_grid(BLD_DIR, "ruin_cap", [
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "...Ss...........................",
        "...Lls..........................",
        "...Llmss..............s.........",
        "...LlmMs.............sLs........",
        "...Llsms.............Lms........",
        "...Lllsmm...ss......Lmsm........",
        "...Lllsms..sMs...s..Lmmm........",
        "...sllsms..mms..ms..slls........",
        "...ssmsmm..ssms..s..slss........",
        "...smsmsssssmsmmss..ssss........",
        "...smmmssssmssmsss.sssss........",
        "...ssssssssdssssdsssssss........",
        "...aaasaaasaaasaaasaaaaa........",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
        "................................",
    ], p, ink, ink_l)

    # ---- MINOR SETTLEMENTS (18x18) ----
    save_grid(BLD_DIR, "set_era1", [
        "..................",
        "..................",
        "..................",
        "..................",
        "..................",
        "........W.........",
        ".......WTW........",
        "......WTTTW.......",
        ".....WTTTTTW..f...",
        ".....WTTdTTW.fFf..",
        ".....WTTdTTW..s...",
        ".....wWWWWWw......",
        "..................",
        "..................",
        "..................",
        "..................",
        "..................",
        "..................",
    ], p, ink, ink_l)

    save_grid(BLD_DIR, "set_era2", [
        "..................",
        "..................",
        "..................",
        "..................",
        ".......TTTT.......",
        "......TTTTTT......",
        ".....TTTttTTT.....",
        "....wWWWWWWWWw....",
        "....wWWhWWhWWw....",
        "....wWWdWWdWWw....",
        "....wWWWWWWWWw....",
        "...TwwWWWWWWwwT...",
        "..................",
        "..................",
        "..................",
        "..................",
        "..................",
        "..................",
    ], p, ink, ink_l)

    save_grid(BLD_DIR, "set_era3", [
        "..................",
        "..................",
        "..................",
        "........gG........",
        "......bBBBBb......",
        ".....TTTTTTTT.....",
        "....TTtTTTTtTT....",
        "....TTTtddtTTT....",
        "....TTTtddtTTT....",
        "...TTTTTddTTTTT...",
        "...bbbTTTTTTbbb...",
        "...tttttttttttt...",
        "..................",
        "..................",
        "..................",
        "..................",
        "..................",
        "..................",
    ], p, ink, ink_l)

    save_grid(BLD_DIR, "set_era4", [
        "..................",
        "..................",
        ".......pRRp.......",
        "......pRRRRp..R...",
        ".....pRRrrRRp.s...",
        ".....Llllllls.Ls..",
        ".....LllFFlls.Ls..",
        ".....LllWWlls.Ls..",
        ".....LllWWlls.Ls..",
        ".....Lllddlls.Ls..",
        ".....sssssssssss..",
        "..................",
        "..................",
        "..................",
        "..................",
        "..................",
        "..................",
        "..................",
    ], p, ink, ink_l)

    save_grid(BLD_DIR, "set_era5", [
        "..................",
        "............aa....",
        "............aa....",
        "............KK....",
        ".....KKKKKK.KK....",
        "....KaaaaKKKKK....",
        "....KKKKKKKKKK....",
        "....KKFFKKFFKK....",
        "....KKKKKKKKKK....",
        "....KKdKKKFFKK....",
        "....kkkkkkkkkk....",
        "....aaaaaaaaaa....",
        "..................",
        "..................",
        "..................",
        "..................",
        "..................",
        "..................",
    ], p, ink, ink_l)

    save_grid(BLD_DIR, "set_era6", [
        "..................",
        "..................",
        "........eC........",
        "......lLLLLl......",
        ".....LLeCCeLL.....",
        "....LLCCCCCCLL....",
        "....LLcCCCCcLL....",
        "....LLLLLLLLLL....",
        "....sLsCeeCsLs....",
        "....sLsCCCCsLs....",
        "....ssssssssss....",
        ".....cccccccc.....",
        "..................",
        "..................",
        "..................",
        "..................",
        "..................",
        "..................",
    ], p, ink, hx("#3a6a82"))

    save_grid(BLD_DIR, "set_era7", [
        "........G.........",
        ".......GgG........",
        ".......zGz........",
        "......zzGzz.......",
        ".....zLzeLz.......",
        "....zzLzCLzz......",
        "....zzLLLLzz......",
        "...ggzLceLzgg.....",
        "...gGGzCCzGGg.....",
        "....bbzGGzbb......",
        ".....GGGGGG.......",
        "......eeee........",
        "..................",
        "..................",
        "..................",
        "..................",
        "..................",
        "..................",
    ], p, hx("#281c28"), hx("#846444"))

    save_grid(BLD_DIR, "ruin_minor", [
        "..................",
        "..................",
        "..................",
        "..................",
        "..................",
        "..................",
        ".....s............",
        ".....Ls....m......",
        "....sLms..sMs.....",
        "....smss..sms.....",
        "....sssssssss.....",
        "....aasaaasaa.....",
        "..................",
        "..................",
        "..................",
        "..................",
        "..................",
        "..................",
    ], p, ink, ink_l)


def bake_hud_panel() -> None:
    """24x24 9-slice warm dark-timber-slate & antique brass frame matching Main Menu plaques!"""
    w, h = 24, 24
    img = Image.new("RGBA", (w, h), T)
    px = img.load()
    outer = hx("#18100f")
    brass_lit = hx("#d4aa54")
    brass_mid = hx("#946a2c")
    brass_dark = hx("#52361a")
    inner_trim = hx("#2e221e")
    fill = hx("#1c1718")  # Warm dark slate-espresso (matches splash + timber menu, NOT AI #050810 navy!)
    rivet = hx("#fae084")
    for y in range(h):
        for x in range(w):
            if x in (0, w - 1) and y in (0, h - 1):
                continue
            if x == 0 or x == w - 1 or y == 0 or y == h - 1:
                px[x, y] = outer
            elif y == 1:
                px[x, y] = brass_lit
            elif x == 1:
                px[x, y] = brass_mid
            elif y == h - 2 or x == w - 2:
                px[x, y] = brass_dark
            elif x == 2 or x == w - 3 or y == 2 or y == h - 3:
                px[x, y] = inner_trim
            else:
                px[x, y] = fill
    for rx, ry in ((3, 3), (w - 4, 3), (3, h - 4), (w - 4, h - 4)):
        px[rx, ry] = rivet
    assert_binary_alpha(img, "panel_slate_brass")
    img.save(UI_DIR / "panel_slate_brass.png")


def main() -> None:
    bake_props()
    bake_buildings()
    bake_hud_panel()
    print(
        f"Baked {len(list(PROPS_DIR.glob('*.png')))} props, "
        f"{len(list(BLD_DIR.glob('*.png')))} buildings, and panel_slate_brass.png"
    )


if __name__ == "__main__":
    main()
