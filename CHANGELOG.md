# Changelog

All notable changes to **The Creation** (by Aporla Studio) are documented here.
Versioning follows Semantic Versioning.

## [1.0.0] — 2027-01-01
### Added
- Layer 12 release readiness: `export_presets.cfg` (`Windows Desktop` and `Linux`), `README.md`, `LICENSE` (MIT), `CHANGELOG.md`, `documentation/itch_io_page.md`, and release screenshots in `documentation/screenshots/`.
- `run/flush_stdout_on_print=true` in `project.godot` and startup version logging (`The Creation v1.0.0 started.`) in `GameManager`.
- 30 animated `64×16` pixel-art sprite sheets (4 frames each) for all 6 sentient races and 24 fauna (`tools/bake_creatures.py`, `assets/sprites/creatures/`).
- 13 handcrafted `1:1` pixel-art world props (`oak_small`, `oak_large`, `pine`, `pine_snow`, `palm`, `cactus`, `bush`, `bush_berry`, `flowers_gold`, `flowers_pink`, `boulder`, `ore_iron`, `ore_gold`).
- 16 handcrafted pixel-art building sprites covering Era 1–7 capitals (`32×32`), minor settlements (`18×18`), and collapsed ruins (`tools/bake_world_assets.py`).
- Custom pixel-art `THE CREATION` and `APORLA STUDIO` logos, 9-slice carved timber/amber/crimson buttons, and `panel_slate_brass.png` (`tools/bake_ui_art.py`), paired with **Pixelify Sans** (SIL OFL-1.1).
- Live sunlit pixel-art archipelago `MainMenu` (`MenuWorldBackdrop`) with castle, banner, smoke, surf foam, birds, clouds, and wandering sprites, plus stepped pixel-curtain `SplashIntroOverlay`.

### Changed
- Expanded `WorldView` pixel canvas from `448×272` (`CELL_PX=2`) to `896×544` (`CELL_PX=4`) while keeping logical map dimensions `224×136` compatible with `v1` saves.
- Unified `base_theme.tres`, `ui_styles.gd`, and `world.tscn` around `Pixelify Sans` and warm dark-timber-slate/brass plaques.
- Resized `MapViewport` in `world.tscn` to exact `896px` width at `1280×720` (no horizontal clipping at `100%` zoom) and scaled brush cursors for `CELL_PX=4`.
- Bumped project version from `0.8.0` to `1.0.0`.

## [0.8.0] — Beta (Layers 1–11.6)
- Completed **Layer 11**: atomic versioned JSON Save/Load with `.bak` recovery, `Master`/`Music`/`SFX` procedural audio, animations, accessibility (`Reduce Motion`), and anti-slop theme pass.
- Completed **Layer 11.6**: 24 autonomous biome-tiered fauna (`fauna_system.gd`), Total War without forced ceasefire floors, Era 1–7 architecture & pipes, drifting clouds/birds/water sparkles, zombie-kingdom refound cooldown & collapsed archive cap (`REFOUND_COOLDOWN_TICKS=40`, `MAX_COLLAPSED_ARCHIVE=6`), and `get_meta` safety fixes.
- Completed **Layer 10**: interworld portal links, comparison UI, cross-world synergy/migration/war/trade/resonance.
- Completed **Layer 9**: 6 base civilization paths + 5 hybrid fusions.
- Completed **Layer 8**: 6 upgradeable Divine Powers (`Lv 1–5`).
- Completed **Layer 7**: 7-Era civilization growth, technology, diplomacy, and wars.
- Completed **Layer 6**: Evolution tracking, 6 disasters/curses, editable race stats, and wild fauna spawning.
- Completed **Layer 5 / 5.5**: Life seeding, autonomous population simulation, and death-energy economy.
- Completed **Layer 4 / 4.5**: Simulation clock, resource stocks, WorldBox-style layered pixel-art terrain map and brush toolbar.
- Completed **Layer 3 / 3.1**: Procedural planet creation across 6 biomes and pixel-art polish pass.
- Completed **Layer 2**: Primordial Void camera, Core shader, orbiting worlds, and Void HUD.
- Completed **Layer 1**: Project foundation, `MainMenu`, `Settings`, `SceneManager`, `GameManager`, and smoke tests.
