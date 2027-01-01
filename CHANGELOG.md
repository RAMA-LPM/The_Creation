# Changelog

All notable changes to **The Creation** (by Aporla Studio) are documented here.
Versioning follows Semantic Versioning.

## [1.2.0] — 2027-01-01
### Added
- **Phase 2A — Modular Capitals (504 unique `32×32` sprites):** 6 race atlases (`cap_human.png` .. `cap_dragon.png`) covering `6 races × 7 eras × 12 paths` (Unaligned + 6 base + 5 hybrid) with distinct silhouettes and grounded path attachments (`tools/bake_modular_buildings.py`).
- **Phase 2B — Living City Districts & Settlements (3,528 unique `18×18` sprites):** 42 race atlases covering `set`, `farm`, `mine`, `market`, `barracks`, `dock`, and `watchtower` (`tools/bake_modular_districts.py`). Kingdoms autonomously build functional districts around capitals/settlements with real stat/resource bonuses and full Save v2 persistence.
- **Phase 2C — Path Wonders (72 unique `24×28` sprites):** 6 atlases (`wonder_<race>.png`) erected beside kingdoms at Era 3+ or upon awakening a Path / Hybrid fusion (`tools/bake_modular_wonders_ruins.py`).
- **Phase 2D — Race Ruins & Kingdom Banner Identity (12 unique ruins):** `ruin_cap_<race>.png` & `ruin_minor_<race>.png` for fallen empires, district rubble on collapse, and prominent `banner_color` foundation crest bars to distinguish same-race kingdoms.
- **Grand Total:** **4,116** SHA-1-unique modular building sprites packed into **66 compact PNG atlases**!
- Automated test suite: `tests/v1_2b_districts_test.tscn`.

## [1.1.0] — 2027-01-01
### Added
- **Titanic Worlds:** Dynamic world size presets — `Classic (224×136)`, `Standard (320×200, default)`, `Large (416×260, +12 E)`, and `Titanic (512×320, +20 E, 2048×1280 art px)` with noise scaling, scaled pop/settlement/agent caps, and `CreateWorldPopup` size selector.
- **Interactive Minimap & Navigation:** Click/drag antique-brass minimap showing terrain, kingdom dots, and camera view rect; automatic fit-to-viewport zoom on `Reset`; `WASD`/Arrow camera pan; viewport culling in `CreatureOverlay`; cached prop bytes in `WorldMapRenderer`.
- **Save Format v2 (`FastLZ` Compression):** Compact Base64+FastLZ map layers with `map_w`/`map_h`/`map_size_preset` metadata and full backward compatibility for legacy uncompressed `v1` saves.
- **CC0 Adaptive Soundtrack:** 5 human-made Public Domain `.ogg` tracks from OpenGameArt.org (`assets/audio/` + `CREDITS.txt`) with dual-player crossfades across `MainMenu`, `Primordial Void`, `World View`, and conflict/disaster states.
- Automated test suite: `tests/v1_1_titanic_test.tscn`.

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
