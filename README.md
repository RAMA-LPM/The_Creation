# The Creation

A 2D cosmic god game and civilization sandbox by **Aporla Studio**, built in Godot 4.8.

You start in the Primordial Void and shape worlds from orbit or up close on a pixel-art surface map. There is no player avatar — every interaction happens through world creation, terrain sculpting, species seeding, blessings, disasters, interworld links, and Divine Power.

## Features

- **Primordial Void & Multi-World Sandbox:** Orbiting worlds around the Primordial Core, custom planet creation (6 biomes), interworld portals (Migration, Trade, Conflict, Alliance, Knowledge Exchange, Resonance), and multi-world comparison.
- **Pixel-Art World View (`896×544` logical canvas, integer zoom `100%–400%`):** Sculpt beaches, oceans, forests, hills, mountains, snow, and oases; animated surf foam, drifting cloud shadows, bird flocks, and handcrafted `1:1` trees, rocks, and ores.
- **Life & Autonomous Fauna:** 6 sentient starter races (`Human`, `Orc`, `Elf`, `Dwarf`, `Demon`, `Dragon`) with editable stats plus 24 biome-tiered wild fauna (`Natural`, `Mythical`, `Experimental`) that emerge autonomously. All 30 units use animated 4-frame `16×16` pixel-art sprite sheets.
- **7-Era Civilization Growth & Total War:** Kingdoms advance from Stone Age (`Era 1`) to Cosmic Age (`Era 7`) with distinct capital and settlement sprites, evolving roads/rails/energy conduits, orbital craft, and smoking ruins when wars wipe empires out.
- **6 Base Paths & 5 Hybrid Evolutions:** `Magic`, `Cultivation`, `Martial Arts`, `Technology`, `Steampunk`, and `Biology` — plus fusion hybrids when neighboring realms meet.
- **Divine Powers (`Lv 1–5`) & Disasters:** Cast targeted blessings (`Fertility`, `Climate Harmony`, `Life Surge`, `Wisdom Beam`, `Evolution Catalyst`, `World Ascend`) or disasters (`Meteor`, `Volcano`, `Plague`, `Earthquake`, `Blizzard`, `Drought`).
- **Save/Load & Procedural Audio:** Atomic versioned JSON saves with `.bak` recovery, `Master`/`Music`/`SFX` audio buses, procedural ambient music and SFX, and accessibility toggles (`Reduce Motion`, display/resolution settings).

## Screenshots

![Main Menu — Live Pixel Archipelago](documentation/screenshots/main_menu.png)

![Primordial Void View](documentation/screenshots/void_view.png)

![World View — Pixel Props, Castles, and Animated Creatures](documentation/screenshots/world_view.png)

## Gameplay Loop

1. Start a **New World** in the Primordial Void with starter planets (`Aurelia`, `Thalassa`, `Solisara`, `Borealis`).
2. Spend Primordial Energy to create worlds, seed sentient races or fauna, and sculpt terrain.
3. Let simulation time run (`1x`, `2x`, `4x`) or pause while observing species adaptation, kingdom expansion, wars, eras, and hybrid paths.
4. Intervene with blessings, curses, and interworld links to harvest energy and push civilizations toward `Era 7`.
5. Save progress to any slot via **Save / Load** (`user://saves/`).

## Installation

### From Release Build (Windows)
1. Download the Windows build zip from GitHub Releases or itch.io.
2. Extract all files into a folder (keep `TheCreation.exe` and `TheCreation.pck` together).
3. Run `TheCreation.exe`. No Godot installation is required.

### From Source (Godot 4.8)
1. Install **Godot 4.8 (Standard)**.
2. Clone this repository:
   ```bash
   git clone https://github.com/RAMA-LPM/The_Creation.git
   ```
3. Open `project.godot` in Godot 4.8 and press **F5** (or run from CLI):
   ```bash
   godot --path .
   ```

### Rebuilding Pixel-Art Assets (Optional)
Requires Python 3.10+ and Pillow:
```bash
python tools/bake_creatures.py
python tools/bake_ui_art.py
python tools/bake_world_assets.py
```

## Controls

| Action | Input |
|---|---|
| Pan Void / Map | Left-drag (in Pan mode), Right-drag, Middle-drag, or `WASD` |
| Zoom Void / Map | Mouse Wheel or `-` / `+` buttons (`Reset` to recenter) |
| Paint Terrain / Seed Life / Cast Power | Left-click in **World View** with a tool tab selected |
| Pause / Resume In-Game Menu | `Esc` or **Menu** button |
| Toggle Fullscreen | `F11` |
| Skip Studio Splash | Any key or mouse click |

## Requirements

- **OS:** Windows 10/11 (64-bit) — Linux preset included in `export_presets.cfg`
- **Graphics:** OpenGL 3.3 compatible GPU (`GL Compatibility` renderer)
- **Memory:** 2 GB RAM minimum
- **Storage:** ~100 MB

## Development Status

**v1.0.0 — Initial Public Release.** All 12 roadmap layers are implemented and verified by 13 automated headless smoke tests (`tests/layer1_smoke_test.tscn`–`tests/layer11_smoke_test.tscn`) plus a static project check (`0` errors, `0` warnings).

See [CHANGELOG.md](CHANGELOG.md) and [documentation/itch_io_page.md](documentation/itch_io_page.md) for release notes and distribution details.

## Credits

- **Design & Programming:** Rama Alfira (**Aporla Studio**)
- **Engine:** Godot Engine 4.8 (`GL Compatibility`)
- **Font:** Pixelify Sans (`assets/fonts/PixelifySans.ttf`, SIL Open Font License 1.1)
- **Sprites, Logos, Props, Buildings & UI Plaques:** Deterministically baked in-repo via `tools/bake_*.py`

## License

Source code and original assets are licensed under the **MIT License** — see [LICENSE](LICENSE).
`assets/fonts/PixelifySans.ttf` is licensed under the **SIL Open Font License 1.1** — see [assets/fonts/OFL.txt](assets/fonts/OFL.txt).
