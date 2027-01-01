# Design Decisions — Primordial: The Void Architect

## D-001 — Hybrid WorldBox-Inspired Living 2D Pixel-Art Surface Map
- **Status:** Accepted (2026-12-30)
- **Context:** Player wants to visually *watch* civilizations grow inside worlds (referencing WorldBox), not only read stats/logs, while keeping the game lightweight and faithful to the 12-layer multi-world roadmap.
- **Decision:**
  - Keep **Primordial Void** (cosmic multi-world view, planet shaders, camera) as the macro layer.
  - Transform **`World View`** into a **2D Pixel-Art Top-Down Living Surface Map** (`TileMapLayer` with crisp nearest-neighbor `16×16` pixel-art tiles, inspired by WorldBox).
  - **Simulation Separation:** Keep world simulation abstract and deterministic (seeded via `surface_seed`) in data across all worlds; render live tilemap/settlements/cosmetic entities **only for the active `World View`**.
  - **Phased Rollout across Roadmap Layers:**
    - Layer 3: Deterministic seeded pixel-art biome island/continent map (6 environments).
    - Layer 4–5: Resource nodes + lightweight wandering species markers matching population data.
    - Layer 6: Visual disaster overlays & environment shifts.
    - Layer 7: Growing pixel settlements (7 eras: Stone Age → Cosmic Age) & expanding civilization borders.
    - Layer 8: Visual Divine Power effects directly on the surface map.
    - Layer 9: Distinct palettes/structures for 6 civilization paths & hybrids.
    - Layer 10: Interworld route/portal cues in Void + cross-world effects.
- **Accepted Risk:** Higher visual craft scope in Layers 3–9 compared to pure stat-panel UI.
- **Revisit When:** If sprite/tile authoring slows a layer past one cycle, switch to simpler iconic `16×16` pixel glyphs + palette/shader swaps.

## D-002 — Layered High-Density WorldBox-Style Pixel Map & Terrain Brush
- **Status:** Accepted (2026-12-30)
- **Context:** After Layer 4, the user reviewed `World View` (`56×34` coarse `16×16` tiles) and noted it looked too blocky/repetitive (staircase coastlines, identical stamped snow peaks, paired tile-locked trees) compared to WorldBox. They also requested WorldBox-style in-world tools (terrain painting, life spawning, blessings, disasters, kingdoms) while preserving *Primordial*'s own core mechanics.
- **Decision:**
  - Supersede the `56×34` `TileMapLayer` visual renderer with a **layered organic pixel-art map** (`WorldMapData` + `WorldMapRenderer`):
    - **Logical grid:** `224 × 136` cells (`PackedByteArray` terrain, elevation, moisture, props) — fast for brushes, borders, and simulation queries, stored lazily per `WorldData`.
    - **Art-pixel canvas:** `448 × 272` (`CELL_PX = 2`), displayed at exact integer zoom levels `[2, 4, 6]` (`100%` = `896×544px`, `200%`, `300%`) with `TEXTURE_FILTER_NEAREST`.
    - **Visual layers:** (1) Beveled/rounded organic terrain with NW→SE elevation cliff shading, (2) 2-frame animated coastal surf foam, (3) Y-sorted multi-pixel props (varied oaks, pines, palms, cacti, bushes, flowers, boulders, ores with SE contact shadows).
    - **Palette:** Expanded & locked `resources/palettes/world_palette.hex` (42 colors).
  - **Phased WorldBox Tool Rollout (no unverified mega-dump):**
    - **Layer 4.5 (now):** Layered pixel map overhaul + functional **Terrain Brush** rail (`Pan`, `Deep`, `Water`, `Sand`, `Grass`, `Forest`, `Hills`, `Mtn`, `Snow`, `Oasis`, brush sizes `S/M/L`, costing Primordial Energy).
    - **Layer 5:** Spawnable living species brush + wandering pixel creatures + death energy.
    - **Layer 6:** Interactive disasters (Drought, Flood, Volcano/Lava, Extreme Temp, Disease) + evolution history.
    - **Layer 7:** Autonomous kingdoms, colored borders, 5-stage growing settlements, wars.
    - **Layer 8:** Divine blessings, interventions, and upgrades costing Primordial Energy.
    - **Layer 9:** 6 unique civilization paths & hybrids (`Magitech`, `Arcane Cultivation`, etc.) rendered directly on the living map.
- **Accepted Risk:** Retires `TileMapLayer` rendering in `World View`; `assets/tiles/world_biome_tiles.png` & `SurfaceGenerator` remain preserved temporarily for Layer 3 determinism checks.
- **Revisit When:** If full-map rebake exceeds ~120 ms on lower-end CPUs or painting drops frames, cache chunked `64×64` textures.
