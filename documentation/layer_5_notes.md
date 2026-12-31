# Layer 5 — Life Creation and Population Simulation

## 1. Tujuan
Menghadirkan kehidupan nyata di atas peta *WorldBox* `World View` maupun simulasi abstrak di seluruh dunia: penciptaan spesies kustom dengan atribut biologis, simulasi populasi yang dipengaruhi makanan/air/lingkungan/kapasitas, **Primordial Energy** dari kematian makhluk dengan proteksi anti-duplikat dan anti-exploit, visual makhluk piksel yang berkeliaran, serta panel inspeksi spesies.

## 2. Arsitektur Layer 5
- **Data Spesies (`scripts/data/species_data.gd`, `class_name SpeciesData`):**
  - 5 arketipe awal: `Verdan` (Grassland), `Sylvan` (Forest), `Emberling` (Desert), `Frostkin` (Frozen Land), `Aquari` (Ocean).
  - Atribut inti: `species_id`, `species_name`, `world_id`, `color`, `preferred_env`, `population`, `health`, `lifespan`, `intelligence`, `strength`, `adaptability`, `reproduction_rate`, `rarity`, `evolution_level`, `creation_cost`.
  - Telemetri & guard: `last_births`, `last_deaths`, `last_starved`, `last_growth_delta`, `total_births`, `total_deaths`, `last_energy_yield`, `total_energy_harvested`, `last_adaptation_score`, `last_processed_tick`, `status_note`, serta `birth_accum` / `death_accum` agar populasi kecil tumbuh/menyusut mulus antar-tick.
- **Simulasi Populasi (`scripts/systems/population_system.gd`, `class_name PopulationSystem`):**
  - **Daya tampung dunia (`get_world_carrying_capacity()`):** `20..400` berdasarkan `fertility`, `water_level`, `food`, dan `water` (hard ceiling `1.25×` kapasitas).
  - **Konsumsi sumber daya:** setiap spesies mengonsumsi `food` (`0.055`/pop) dan `water` (`0.040`/pop) per tick.
  - **Pertumbuhan & penurunan:** dipengaruhi kecocokan bioma + toleransi suhu/air (`adaptability`), kelaparan, kepadatan berlebih (`crowding > 1.0`), kesehatan, dan kematian alami berbasis `lifespan`.
  - **Energi dari kematian (`compute_death_energy()`):** dipengaruhi `strength`, `evolution_level`, dan `rarity`, dibatasi maks `12.0 E / spesies / tick`.
  - **Anti-duplikat & anti-exploit:** `last_processed_tick` mencegah satu tick dihitung dua kali; biaya kuas spawn (`get_spawn_energy_cost()`) diskalakan dengan `rarity` dan `strength` sehingga taktik spawn-lalu-mati tidak pernah memberi profit instan pada `evolution_level = 1`.
- **Visual Makhluk Hidup (`scripts/world/creature_overlay.gd`, `class_name CreatureOverlay`):**
  - Ditempatkan di dalam `MapViewport/MapRoot` (setelah `PropsSprite`, sebelum `BrushCursor`), memakai koordinat bulat art-pixel (`448×272`) dengan batas tampilan maks `30`/spesies dan `120` total agar tetap ringan di `GL Compatibility`.
  - Bergerak organik di darat (dan perairan dangkal untuk `Aquari`), menghindari laut dalam/gunung/salju, menampilkan bayangan kontak 1px dan percikan energi emas naik ke atas saat makhluk mati.
- **Integrasi Manager & Data:**
  - `scripts/data/world_data.gd` — Menambahkan `species`, `pending_death_sparks`, `allocate_species_id()`, `get_species()`, `recalculate_population()`.
  - `scripts/managers/world_manager.gd` — Menambahkan `create_species()`, `spawn_species_population()`, dan sinyal `species_changed`.
  - `scripts/managers/resource_manager.gd` — Memanggil `PopulationSystem.process_world_tick()` tiap tick dan menambahkan `death_energy` satu kali per dunia lewat `add_energy()`.
  - `scripts/managers/game_manager.gd` — Memperbarui label ke `"Layer 5 — Life & Population"`.
- **Antarmuka (`scenes/world/world.tscn`, `scripts/world/world_view.gd`, `scenes/main/game.tscn`, `scripts/ui/game_scene.gd`, `scripts/ui/world_panel.gd`):**
  - Left rail kini punya tab **`Land` | `Life`**: di tab `Life`, pemain bisa memilih `Pan`, membuat spesies baru (`+ New`), atau memilih spesies untuk kuas drop populasi **`S` (`+5`) / `M` (`+10`) / `L` (`+20`)** berbayar Primordial Energy.
  - **`CreateSpeciesPopup`** (`scenes/ui/create_species_popup.{gd,tscn}`) — memilih arketipe, nama kustom/acak, warna tubuh, 4 slider sifat, pratinjau `World Fit %` & biaya live, serta menonaktifkan tombol saat energi kurang.
  - **`SpeciesInfoPopup`** (`scenes/ui/species_info_popup.{gd,tscn}`) — menampilkan kapasitas dunia dan kartu per spesies (`Status`, `Pop`, `Health`, `Births/Deaths`, `Adaptation`, `Repro Rate`, `Lifespan`, `Strength/Int`, `Energy Yield`).
  - `WorldPanel` & `InfoCard` menampilkan `Population` sebagai `pop / capacity` serta status `Living`.

## 3. Hasil Verifikasi (Godot 4.8.stable)
- **`check_godot_project.py`:** `0 errors, 0 warnings` (setelah memperbaiki typo `parent=` pada `RepVal` di `create_species_popup.tscn`).
- **`check_scripts_compile.gd`:** `scripts checked: 43, broken: 0`.
- **Smoke Tests (`--headless --audio-driver Dummy`):**
  - Layer 1: `38 checks, 0 failures`
  - Layer 2: `65 checks, 0 failures`
  - Layer 3: `47 checks, 0 failures`
  - Layer 4: `34 checks, 0 failures`
  - Layer 4.5: `31 checks, 0 failures`
  - Layer 5 (`tests/layer5_smoke_test.tscn`): `30 checks, 0 failures` — validasi nama, potong energi, blokir saat energi 0, isolasi antar dunia, pertumbuhan populasi, mortalitas overpopulasi & kelaparan, anti-duplikat `tick_number`, skala & cap energi kematian, anti-exploit biaya spawn, alur UI `CreateSpeciesPopup`, `CreatureOverlay`, kuas `Life`, dan `SpeciesInfoPopup`.
- **Audit Visual Windowed (`1280×720`, `OpenGL Compatibility`):**
  - *Temuan yang diperbaiki:* `CreatureOverlay` (`z_index = 4`) dan `BrushCursor` (`z_index = 5`) sempat tampil di atas popup modal karena berada di dalam `CanvasLayer` yang sama. Diperbaiki dengan menghapus `z_index` kustom (mengikuti urutan tree `MapRoot`), serta menghapus pemotongan `left(6)` pada label tombol spesies di rail `Life`.
  - *Capture ulang:* seluruh 5 tangkapan layar (`Life` tab + 3 spesies di `Aurelia`, `200%` zoom, `CreateSpeciesPopup`, `SpeciesInfoPopup` kondisi `Thriving` & `Overpopulated` pada `Borealis`) bersih tanpa tumpang tindih atau bleed-through. Script sementara `tests/_tmp_capture_l5.*` sudah dihapus.

## 4. Keterbatasan Saat Ini
- Evolusi otomatis (`evolution_level`, mutasi trait, riwayat evolusi) dan bencana alam (*Drought, Flood, Volcano/Lava, Disease*) akan hadir pada **Layer 6**.
- Pemukiman/kerajaan, batas wilayah berwarna, dan perang otomatis hadir pada **Layer 7**.
