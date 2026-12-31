# Layer 6 — Evolution, Environment, Fauna, Disasters & Curses

## 1. Tujuan
Menghubungkan dinamika lingkungan, bencana alam, kutukan, ekosistem hewan liar (`Fauna`), edit ulang statistik ras, dan sistem evolusi otomatis beserta riwayat per dunia (`Evolution Log`) — sambil mempertahankan fondasi Layer 1–5.5 dan nuansa *WorldBox*.

## 2. Arsitektur Layer 6
- **Dynamic Environment & Disasters (`scripts/systems/environment_system.gd`, `class_name EnvironmentSystem`):**
  - 6 bencana/kutukan berdurasi terbatas yang dapat dipasang langsung dari tab **`Curse`**:
    | Tool | Biaya | Durasi | Dampak Utama |
    |---|---:|---:|---|
    | `Drought` (`Dry`) | `16 E` | `8 yr` | Suhu `+18°C`, air & makanan terkuras |
    | `Flood` (`Flood`) | `18 E` | `7 yr` | Menggenangi cekungan air di peta (`stamp_flood_pool`), mengisi stok `water` |
    | `Volcano` (`Lava`) | `30 E` | `9 yr` | Membentuk kawah **`LAVA`** + cincin gunung & abu (`stamp_volcano_crater`), korban jiwa lokal, tambah `minerals` |
    | `Cold Snap` (`Cold`) | `14 E` | `8 yr` | Suhu `-24°C`, menguji adaptasi dingin |
    | `Plague` (`Plag`) | `22 E` | `8 yr` | Menurunkan kesehatan & menaikkan mortalitas |
    | `Curse` (`Curse`) | `12 E` | `10 yr` | Mengutuk **ras berakal** (`cursed_ticks`), membiarkan hewan liar |
  - Osilasi musim ringan (`±2.5°C`), seluruh bencana mereda otomatis saat durasi habis, dan `DisasterTint` mewarnai atmosfer `MapViewport` sementara aktif.
- **Evolution & History (`scripts/systems/evolution_system.gd`, `class_name EvolutionSystem`):**
  - Tekanan iklim, kelaparan, kutukan, dan bencana menaikkan `evolution_progress` (hanya untuk `is_sentient_race = true`, anti-duplikat via `last_evo_tick`).
  - Saat mencapai `100`, `evolution_level` naik (`maks 10`), memutasi sifat nyata sesuai tekanan (`+Adaptability`, `food_efficiency`, `+Health/+Lifespan`, `+Intelligence`, atau `+Strength`), memberi bonus **Primordial Energy** terbatas (`maks 10 E`), dan mencatat log kronologis di `world.evolution_history` (`maks 40` entri).
- **Terrain `LAVA` (`scripts/world/world_map_data.gd`, `scripts/world/world_map_renderer.gd`, `resources/palettes/world_palette.hex`):**
  - Palet terkunci diperluas menjadi **45 warna** (`#cc2e14`, `#ff621f`, `#ffad33`).
  - Makhluk hidup menghindari `Terrain.LAVA` saat bergerak dan saat di-spawn.
- **Fauna / Hewan Liar (`scripts/data/species_data.gd`, `scripts/systems/population_system.gd`, `scripts/world/creature_overlay.gd`):**
  - 6 preset `FAUNA_PRESETS` (`is_sentient_race = false`): **Herbivora** (`Sheep 8E`, `Rabbit 6E`, `Deer 10E`, `Crab 8E`) yang memperkaya `food`/`biological` lokal, dan **Predator** (`Wolf 16E`, `Bear 20E`) yang memberi tekanan berburu ringan.
  - Siluet piksel hewan berbeda di `CreatureOverlay` (kaki empat, tanduk rusa, capit kepiting, beruang besar, titik kutukan ungu di atas kepala makhluk terkutuk).
- **Edit Statistik Ras (`scenes/ui/edit_species_popup.{tscn,gd}`):**
  - Mengatur ulang `Health`, `Lifespan`, `Strength`, `Intelligence`, `Adaptability`, dan `Reproduction` pada ras yang sudah hidup. Menaikkan statistik memotong **Primordial Energy** (`compute_edit_stats_cost()`); menurunkan statistik gratis tanpa refund.
- **UI Terintegrasi (`scenes/world/world.tscn`, `scripts/world/world_view.gd`, `scenes/ui/species_info_popup.{tscn,gd}`):**
  - Rail kiri kini memiliki 3 tab: **`Land` | `Life` | `Curse`**, lengkap dengan daftar `FAUNA` di bawah `Life` dan daftar bencana di `Curse`.
  - `SpeciesInfoPopup` menjadi **`Life & Evolution`** dengan tab **`Species & Fauna` | `Evolution Log`**, label `[RACE]` vs `[FAUNA]`, progres `Evo`, tombol **`Edit`**, serta log berwarna semantik.

## 3. Hasil Verifikasi (Godot 4.8.stable)
- **`check_godot_project.py`:** `Summary: 0 errors, 0 warnings in 128 files checked` (sebelum penghapusan file capture sementara).
- **`check_scripts_compile.gd`:** `scripts checked: 48, broken: 0`.
- **Smoke Tests (`--headless --audio-driver Dummy`, semua `EXIT:0`):**
  - Layer 1: `38/38`, Layer 2: `65/65`, Layer 3: `47/47`, Layer 4: `34/34`, Layer 4.5: `31/31`, Layer 5: `30/30`, Layer 5.5: `21/21`
  - Layer 6 (`tests/layer6_smoke_test.tscn`): **`22 checks, 0 failures`** — `Fauna` herbivora/predator, `Edit Stats` gratis turun / berbayar naik, `Volcano` membentuk `LAVA`, `Cold Snap` menurunkan suhu efektif, `Curse` hanya menyerang ras, evolusi mengubah atribut nyata + bonus energi + anti-duplikat, bencana mereda otomatis, dan alur UI `Curse` / `Fauna` / `EditSpeciesPopup` / `Evolution Log`.
- **Audit Visual Windowed (`1280×720`, `GL Compatibility`):**
  - 6 tangkapan layar diverifikasi (`Life/Fauna` tab, `Curse` tab + kawah `Volcano` menyala, zoom `200%`, `Species & Fauna` Inspector, `Evolution Log`, `Edit Traits — Human`), seluruh teks dan layout bersih tanpa tumpang tindih. File capture sementara sudah dihapus.

## 4. Catatan Balancing & Next Step
- Saat dua bencana aktif bersamaan, ras dapat naik evolusi cukup cepat (`Evo 1 → Evo 4` dalam ~14 tahun). Ambang `EVO_THRESHOLD` dapat dinaikkan pada tahap balancing (Layer 11) jika dirasa terlalu cepat.
- **Next Step:** **Layer 7 — Civilization Development (`Sistem Kerajaan`)** — hanya ras berakal (`is_sentient_race = true`) membentuk kerajaan, perbatasan wilayah berwarna di peta, pemukiman piksel 5 tahap, ekspansi, dan riwayat peradaban!
