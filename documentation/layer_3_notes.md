# Layer 3 — World Creation System

## 1. Tujuan & Keputusan Desain
Mengimplementasikan mekanik penciptaan dan pengelolaan banyak dunia (6 lingkungan dengan atribut berbeda, ID unik, penempatan orbit tanpa tumpang tindih, daftar dunia, dan rename) **sekaligus** fondasi peta permukaan 2D pixel art bergaya *WorldBox* di dalam `World View` sesuai keputusan [D-001](design_decisions.md).

## 2. Arsitektur Layer 3
- **Data & Presets:**
  - `scripts/data/world_data.gd` — Diperluas dengan `surface_seed`, nilai numerik `temperature_c`, `water_level`, `fertility`, dan `resources: Dictionary` terpisah per dunia.
  - `scripts/data/environment_presets.gd` (`class_name EnvironmentPresets`) — Sumber tunggal untuk 6 lingkungan: `Grassland`, `Forest`, `Desert`, `Mountain`, `Ocean`, `Frozen Land`.
- **World Management (`scripts/managers/world_manager.gd`, Autoload):**
  - Menyimpan registry dunia aktif, ID unik monotonik (`world_0001`, ...), generator nama acak, validasi nama (non-kosong, maks 24 karakter), hook validasi biaya energi (`validate_creation_cost()` untuk Layer 4), penempatan posisi planet di cincin orbit tanpa overlap, serta `rename_world()`.
  - Dunia awal (`aurelia`, `thalassa`, `solisara`, `borealis`) diduplikasi secara mendalam agar resource template tidak pernah berubah.
- **Pixel-Art Surface Map (D-001):**
  - `assets/tiles/world_biome_tiles.png` (`128×32`, 16 tile `16×16` opaque whole-pixel grid) + `resources/tilesets/world_biome_tileset.tres` (dibuat dengan `tools/make_world_tileset.gd`).
  - `scripts/world/surface_generator.gd` (`class_name SurfaceGenerator`) — Generator bioma deterministik `64×40` berbasis `FastNoiseLite` (elevasi + kelembapan terpisah) untuk 6 lingkungan.
  - `scenes/world/world.tscn` & `scripts/world/world_view.gd` — Merender peta melalui `TileMapLayer` (`TEXTURE_FILTER_NEAREST`) lengkap dengan drag pan, wheel/tombol zoom (`75%–300%`), `Reset` fit-to-viewport, dan sinkronisasi rename.
- **UI Manajemen Dunia:**
  - `scenes/ui/world_list_panel.tscn` & `world_list_item.tscn` — Daftar dunia di sisi kiri Void (collapsible) + tombol `+ Create World`.
  - `scenes/ui/create_world_popup.tscn` — Modal penciptaan dunia (nama, tombol Random, 6 lingkungan, seed opsional, preview atribut & warna).
  - `scenes/ui/rename_world_popup.tscn` — Modal rename dengan propagasi langsung ke `WorldData`, planet Void, `WorldListPanel`, `WorldPanel`, dan `WorldView`.

## 3. Hasil Pengujian (Godot 4.8.stable)
- **`check_godot_project.py`:** `0 errors, 0 warnings`.
- **`check_scripts_compile.gd`:** `scripts checked: 28, broken: 0`.
- **Layer 1 Smoke Test:** `38 checks, 0 failures`.
- **Layer 2 Smoke Test:** `65 checks, 0 failures`.
- **Layer 3 Smoke Test (`tests/layer3_smoke_test.tscn`):** `47 checks, 0 failures` (6 preset lingkungan, determinisme `SurfaceGenerator` per seed, `TileSet` 16×16, validasi nama kosong, ID unik, bebas overlap, isolasi dictionary resource, alur UI `CreateWorldPopup`, spawn planet live, `RenameWorldPopup` propagasi penuh, dan render `64×40` tile di `TileMapLayer`).
- **Audit Visual Windowed (`OpenGL Compatibility`, `1280x720`):** Seluruh layar Void, `WorldListPanel`, `CreateWorldPopup`, `WorldPanel`, dan peta pixel art untuk `Grassland`, `Forest`, `Desert`, `Ocean`, dan `Frozen Land` telah diperiksa; perbaikan diterapkan pada tinggi `WorldPanel`, distribusi elevasi `SurfaceGenerator`, dan fit zoom awal `WorldView`.

## 4. Layer 3.1 — Pixel-Art Foundation Lock (`gd-pixel-art`)
- **Palet terkunci bersama:** `resources/palettes/world_palette.hex` (34 warna, arah cahaya konsisten top-left).
- **Guard konfigurasi:** `docs/design/gd.config.json` (`*assets/tiles/*`: `tile: 16`, `max_colors: 8`, `orphan_permille: 2`).
- **Script bake reprodusibel di repo:** `tools/generate_world_tileset.py`.
- **Hasil `pixel_check.py --strict`:**
  - Sebelum: `87 colours · orphans 65.4‰` (noise acak, pola gunung berulang, zoom awal `91%`).
  - Sesudah: **`34 colours · orphans 0.7‰ · 0 problems · 0 notes`**.
- **Zoom integer pixel-perfect:** Ukuran peta diubah ke **`56×34`** (`896×544px`) sehingga `World View` tampil penuh pada zoom bulat **`100%` / `200%` / `300%`**, dan pola garis bata pada gunung/mesa telah diganti menjadi klaster batu organik.
- **Masih dapat dikembangkan nanti:** Transisi tepi pantai/bioma masih berbentuk grid kotak (`16×16`), sedangkan unit, pohon terpisah, dan bangunan bertumbuh hadir di Layers 5–9.
- **Verifikasi ulang setelah Layer 3.1:** `check_godot_project.py` (`0 errors, 0 warnings`), `check_scripts_compile.gd` (`29/29`), Layer 1 (`38/38`), Layer 2 (`65/65`), Layer 3 (`47/47`), `shader_audit.py` (`0 problems · 0 notes`).
