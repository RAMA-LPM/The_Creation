# Layer 7 — Civilization Development (7 Eras & Kingdoms)

## 1. Tujuan
Mengembangkan ras berakal (`is_sentient_race = true`) menjadi kerajaan mandiri yang tumbuh otomatis melintasi **7 Era** (*Stone Age → Cosmic Age*), menampilkan **batas wilayah berwarna ala WorldBox** dan **arsitektur piksel berevolusi** langsung di `World View`, berekspansi membentuk pemukiman baru, berperang/berdamai otomatis, dan mencatat riwayat kronologis (`Civ History`).

## 2. Progression 7 Era (`scripts/data/civilization_data.gd`)
| Era | Nama | Ambang Tech | Visual Ibu Kota di Peta (`CivilizationOverlay`) |
|---:|---|---:|---|
| **1** | **Stone Age** | `0` | Api unggun menyala & 2 tenda primitif |
| **2** | **Tribal Age** | `20` | Pondok kayu & petak ladang emas |
| **3** | **Bronze Age** | `45` | Balai batu, menara jaga & panji kerajaan |
| **4** | **Medieval Age** | `75` | Kastil/benteng beratap panji & menara kembar |
| **5** | **Industrial Age** | `110` | Gedung bata, cerobong asap & kubah observatorium |
| **6** | **Quantum Age** | `155` | Kubah baja & menara plasma sian bercahaya |
| **7** | **Cosmic Age** | `210` | Citadel monolit emas-sian dengan cincin halo berdenyut |

## 3. Arsitektur Layer 7
- **Data Kerajaan (`scripts/data/civilization_data.gd`, `class_name CivilizationData`):**
  - Menyimpan `civ_id`, `civ_name`, `species_id`, `archetype`, `banner_color`, `era` (`1..7`), `capital_cell`, `settlements` (maks `5`), `territory_radius`, statistik lengkap (`population`, `intelligence`, `knowledge`, `technology`, `culture`, `stability`, `military_strength`, `economy`), status diplomasi/perang (`at_war_with`, `war_ticks_remaining`, `collapsed`), guard `last_processed_tick`, serta hook `civ_path` untuk **Layer 9**.
- **Simulasi Kerajaan (`scripts/systems/civilization_system.gd`, `class_name CivilizationSystem`):**
  - Hanya **ras berakal** (`Population >= 12`, `Intelligence >= 18`, `Health >= 40`) yang dapat mendirikan kerajaan — `Fauna` liar tidak pernah mendirikan kerajaan.
  - Memperbarui seluruh statistik, kemajuan `technology` melintasi 7 Era (memberi milestone **Primordial Energy** terbatas maks `9 E` per era dengan guard anti-duplikat), ekspansi `New Settlement`, perang otonom (`War Started` / korban jiwa nyata / `Peace Treaty`), serta keruntuhan (`Collapsed`) saat ras punah.
  - Status makro dunia berubah menjadi `Era X`, lalu **`Cosmic`** saat ada kerajaan mencapai Era 7.
- **Renderer Wilayah & Kota (`scripts/world/civilization_overlay.gd`, `class_name CivilizationOverlay`):**
  - Grid wilayah ringan `56×34` (`BLOCK = 4`, `8×8` art px), mengisi warna transparan (`alpha = 0.22`) di atas daratan (menghindari air & lava) dengan garis batas luar cerah (`alpha = 0.85`).
  - Menampilkan garis konflik merah berdenyut antar ibu kota yang sedang berperang, bangunan ibu kota **7 Era** yang berevolusi secara visual, dan pemukiman sekunder yang ikut meningkat seiring Era.
- **Integrasi & UI:**
  - `scripts/data/world_data.gd` — Menambahkan `civilizations`, `civ_history` (maks `50`), `civ_map_dirty`, `allocate_civ_id()`, `get_civ()`, `log_civ_event()`.
  - `scripts/managers/world_manager.gd`, `scripts/managers/resource_manager.gd`, `scripts/managers/game_manager.gd` — Menjalankan `CivilizationSystem.process_world_tick()` tiap tick dan mencatat milestone energi.
  - `scenes/world/world.tscn` & `scripts/world/world_view.gd` — Memasang `CivilizationOverlay` di dalam `MapRoot` (di bawah `CreatureOverlay`) dan menambah tombol **`Civs`** di `InfoCard` (`Civs | Species | Void`).
  - `scenes/ui/civilization_info_popup.{tscn,gd}` — Modal **`Civilizations`** dengan tab **`Kingdoms (7 Eras)`** (progress bar tech menuju Era berikutnya + seluruh statistik) dan tab **`Civ History`** (kronologi berwarna semantik).

## 4. Hasil Verifikasi (Godot 4.8.stable)
- **`check_godot_project.py`:** `Summary: 0 errors, 0 warnings in 140 files checked` (sebelum penghapusan file capture sementara).
- **`check_scripts_compile.gd`:** `scripts checked: 53, broken: 0`.
- **Smoke Tests (`--headless --audio-driver Dummy`, semua `EXIT:0` — total `305 checks, 0 failures`):**
  - Layer 1 `38/38`, Layer 2 `65/65`, Layer 3 `47/47`, Layer 4 `34/34`, Layer 4.5 `31/31`, Layer 5 `30/30`, Layer 5.5 `21/21`, Layer 6 `22/22`
  - Layer 7 (`tests/layer7_smoke_test.tscn`): **`17 checks, 0 failures`** — definisi 7 Era, `Fauna` diabaikan, fondasi kerajaan, guard anti-duplikat, progres sampai **Era 7 (`Cosmic Age`)**, status dunia `Cosmic`, milestone energi, ekspansi pemukiman, perang otonom, keruntuhan saat punah, dan integrasi UI `CivilizationInfoPopup` + `Civ History`.
- **Audit Visual Windowed (`1280×720`, `GL Compatibility`):**
  - 4 tangkapan layar diverifikasi (`Aurelia` dengan 3 kerajaan & batas wilayah + garis perang, zoom `200%` citadel **Era 7 Cosmic Age** bercincin halo, modal `Kingdoms (7 Eras)`, dan `Civ History`). File capture sementara sudah dihapus.

## 5. Catatan Balancing & Next Step
- Pada laju simulasi saat ini, kerajaan dapat mencapai **Era 7** dalam ~33 tahun ketika sumber daya melimpah. Ambang `ERA_TECH_THRESHOLDS` dapat diperlebar pada tahap polish/balancing (**Layer 11**) agar tempo perkembangan terasa lebih epik.
- **Next Step:** **Layer 8 — Divine Power System (`Bless` tab)** — *Divine Guidance*, *Blessings* (kesuburan, pertumbuhan, penyembuhan, **penghapus Curse/Plague**, percikan evolusi), *Interventions*, dan upgrade level kekuatan memakai Primordial Energy.
