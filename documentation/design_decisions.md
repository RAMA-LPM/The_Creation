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
    - Layer 7: Growing pixel settlements (5 stages) & expanding civilization borders.
    - Layer 8: Visual Divine Power effects directly on the surface map.
    - Layer 9: Distinct palettes/structures for 6 civilization paths & hybrids.
    - Layer 10: Interworld route/portal cues in Void + cross-world effects.
- **Accepted Risk:** Higher visual craft scope in Layers 3–9 compared to pure stat-panel UI.
- **Revisit When:** If sprite/tile authoring slows a layer past one cycle, switch to simpler iconic `16×16` pixel glyphs + palette/shader swaps.
