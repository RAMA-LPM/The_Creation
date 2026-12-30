# Layer 4.5 — WorldBox-Style Organic Pixel Map & Terrain Brush

## 1. Tujuan & Keputusan (`D-002`)
Menanggapi evaluasi visual setelah Layer 4 (peta `56×34` kotak `16×16` terasa kaku, tanpa transisi pantai, dan puncak gunung berulang identik), `World View` dirombak menjadi **layered organic pixel-art map** bergaya *WorldBox* sekaligus memperkenalkan tool langsung pertama di dalam dunia: **Terrain Brush** yang terhubung ke **Primordial Energy** dan sumber daya lokal.

Lihat keputusan lengkap di [design_decisions.md](design_decisions.md) (`D-002`).

## 2. Arsitektur Baru
- **Data Peta (`scripts/world/world_map_data.gd`, `class_name WorldMapData`):**
  - Grid logis **`224 × 136`** (`PackedByteArray`: `terrain`, `height`, `moisture`, `props`) — ringan untuk kuas medan, batas kerajaan (Layer 7), dan bencana/lava (Layer 6).
  - Kanvas art pixel **`448 × 272`** (`CELL_PX = 2`), dirender dengan zoom integer bulat **`[2, 4, 6]`** (`100%` = `896×544px`, `200%`, `300%`) dan `TEXTURE_FILTER_NEAREST`.
  - Generasi benua menggunakan **domain-warped FBM Simplex + ridged elevation noise** serta `edge_drop` agar setiap dunia mengambang organik dikelilingi lautan dengan 6 karakter bioma berbeda (`Grassland`, `Forest`, `Desert` tanpa salju + mesa + oasis, `Mountain`, `Ocean` archipelago, `Frozen Land` fjord & es).
  - Disimpan malas (`lazy`) pada `WorldData.map_data` sehingga setiap perubahan medan bertahan saat keluar ke Void lalu masuk kembali ke `World View`.
- **Renderer Berlapis (`scripts/world/world_map_renderer.gd`, `class_name WorldMapRenderer`):**
  1. `terrain_img` (`448×272` RGBA8): pembulatan sudut sub-cell (*beveling*), gradasi kedalaman laut, bayangan lereng elevasi `NW → SE` (`_nw_slope()`), dan garis kontak tebing.
  2. `foam_img_a` / `foam_img_b` (`448×272` RGBA8 transparan): ombak/buih pantai putih-sian 2 frame yang berganti pelan tiap `0.55s` agar laut terasa hidup.
  3. `props_img` (`448×272` RGBA8 transparan): vegetasi & geologi multi-pixel **Y-sorted** (`OAK_SMALL`, `OAK_LARGE`, `PINE`, `PINE_SNOW`, `PALM`, `CACTUS`, `BUSH`, `FLOWERS`, `BOULDER`, `ORE_IRON`, `ORE_GOLD`) lengkap dengan bayangan kontak tenggara.
  - Menggunakan `render_dirty_rect()` saat menggambar kuas sehingga sapuan kuas hanya memperbarui area lokal (bukan rebake seluruh peta).
- **Palet Terkunci (`resources/palettes/world_palette.hex`):** Diperluas ke **42 warna** dengan hue-shift alami (biru abyss → sian buih, hijau bayangan → olive → kuning-hijau cerah, tanah hangat, dan batu slate).
- **Toolbar `TerrainRail` & Kuas Medan (`scenes/world/world.tscn` & `scripts/world/world_view.gd`):**
  - Rail vertikal di sisi kiri (`Pan`, `Deep`, `Water`, `Sand`, `Grass`, `Forest`, `Hills`, `Mtn`, `Snow`, `Oasis`), ukuran kuas **`S` / `M` / `L`** (`radius 2/5/9`, biaya **`1` / `2` / `4` Energy**).
  - Klik/seret kiri memodifikasi medan (jika tool ≠ `Pan`) dan memotong Primordial Energy secara ketat + memberi dorongan kecil ke sumber daya lokal (`food`/`biological` untuk hutan/rumput, `water` untuk laut/oasis, `minerals` untuk bukit/gunung) tetap terbatas oleh *carrying capacity*.
  - Klik/seret kanan atau tengah selalu menggeser peta; scroll roda mouse selalu zoom.
  - `BrushCursor` menggambar pratinjau lingkaran kuas di atas peta (kuning saat energi cukup, merah saat kurang).

## 3. Roadmap Lanjutan Mekanik *WorldBox* × Identitas *Primordial*
1. **Layer 5:** `Life` brush + makhluk piksel berkeliaran & kematian menghasilkan Primordial Energy.
2. **Layer 6:** `Disasters` (Drought, Flood, Volcano/Lava, Suhu Ekstrem, Penyakit) + riwayat evolusi.
3. **Layer 7:** **Sistem Kerajaan** (batas wilayah berwarna, ibu kota, bangunan 5 tahap, ekspansi & perang otomatis).
4. **Layer 8:** **Divine Blessings & Interventions** (berbayar Primordial Energy + upgrade level).
5. **Layer 9:** **6 Jalur Peradaban & Hybrid** (*Magic, Cultivation, Martial Arts, Tech, Steampunk, Biology* → *Magitech*, *Arcane Cultivation*, dll.) dengan arsitektur & aura khas langsung di peta.

## 4. Hasil Verifikasi (Godot 4.8.stable)
- **`check_godot_project.py`:** `Summary: 0 errors, 0 warnings in 104 files checked`.
- **`check_scripts_compile.gd`:** `scripts checked: 37, broken: 0`.
- **Smoke Tests (`--headless --audio-driver Dummy`):**
  - Layer 1: `38 checks, 0 failures` (`EXIT:0`)
  - Layer 2: `65 checks, 0 failures` (`EXIT:0`)
  - Layer 3: `47 checks, 0 failures` (`EXIT:0`) — assertion akhir diperbarui ke `get_rendered_cell_count() == 224 * 136`.
  - Layer 4: `34 checks, 0 failures` (`EXIT:0`)
  - Layer 4.5 (`tests/layer4_5_smoke_test.tscn`): `31 checks, 0 failures` (`EXIT:0`) — determinisme 6 bioma, ukuran `448×272`, kuas & dirty-rect update, pengurangan energi eksak (`2 E`), blokir saat energi `0`, dan persistensi edit saat kembali ke Void.
- **Audit Visual Windowed (`1280×720`, `OpenGL Compatibility`):**
  - Seluruh 6 bioma (`Aurelia`, `Thalassa`, `Solisara`, `Borealis`, `Sylva`, `Ironcrag`), zoom `200%`, dan hasil sapuan kuas (`Forest` + `Mountain` + `Oasis`) telah diperiksa visual.
  - Perbaikan yang diterapkan setelah capture pertama: (1) mengunci lebar tombol `TerrainRail` (`82px` total) agar tidak melebar ke belakang `MapViewport`, (2) mengkalibrasi ulang elevasi & `edge_drop` agar `Grassland`/`Forest`/`Desert`/`Mountain` proporsional seperti `Thalassa` (menghapus salju dari puncak `Desert`), dan (3) merapikan ritme buih pantai serta kilau laut.
  - Lembar perbandingan sebelum/sesudah disimpan sementara di folder scratch (`before_after_aurelia.png`), sedangkan `tests/_tmp_capture_l45.*` sudah dihapus.
- **Catatan palet/alpha:** bayangan kontak pohon (`C_SHADOW_PROP`) memakai semi-transparansi `alpha = 145` di atas `props_img` sehingga piksel bayangan membaur mulus dengan warna rumput/pasir di bawahnya.
