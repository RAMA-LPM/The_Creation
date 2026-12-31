# Layer 9 — Multiple Civilizations & Hybrid Civilizations

## 1. Tujuan
Menghadirkan **6 jalur peradaban ekstrem** (*Magic*, *Cultivation*, *Martial Arts*, *Technology*, *Steampunk*, *Biology*) serta **5 peradaban Hybrid** yang seluruhnya memiliki identitas mekanik, statistik, gelar puncak **Era 7**, dan visual peta berbeda — sambil memastikan **kedua kerajaan asal tidak pernah rusak atau terhapus** saat proses penggabungan Hybrid.

## 2. Enam Jalur Peradaban Dasar (`scripts/systems/civ_path_system.gd`)
Biaya membangkitkan jalur (*Awaken Path*, satu kali per kerajaan): **`25 E`**.

| Jalur | Gelar Puncak Era 7 | Efek Gameplay Utama | Visual Peta (`CivilizationOverlay`) |
|---|---|---|---|
| **Magic** | *God of Magic* | `+50%` Knowledge, `+20%` Tech, tahan kutukan, `+1.5 E` milestone | Kristal rune ungu melayang |
| **Cultivation** | *Immortal Ascendant* | `+40%` Culture, `+2.2` Stability, `+3` Health/tick, `+1.0 E` milestone | Halo & mutiara giok-sian mengorbit |
| **Martial Arts** | *World-Breaker* | `+55%` Military, `-35%` korban perang, `+1.2` Stability | Lambang pedang silang merah |
| **Technology** | *Star-Destroyer* | `+50%` Tech, `+25%` Economy, `+25%` Military | Cincin orbital & menara laser biru |
| **Steampunk** | *Sky-Citadel* | `+45%` Economy, `+30%` Tech, pemukiman lebih murah (`18`) | Roda gigi kuningan & percikan uap |
| **Biology** | *Apex Bio-Monster* | `+6` Evo Progress/tick, `+4` Health/tick, `+35%` Military | Spora bio-hijau berdenyut |

## 3. Lima Peradaban Hybrid Resmi
Syarat penggabungan: **2 kerajaan aktif berbeda (`Era 2+`)** dengan jalur dasar sesuai resep, biaya **`65 E`**. Penggabungan menciptakan **kerajaan BARU** sehingga kedua kerajaan asal tetap utuh (`is_hybrid = true`, `parent_civ_ids`, `parent_paths`).

| Kombinasi | Hasil Hybrid | Gelar Puncak Era 7 | Efek Gameplay Utama |
|---|---|---|---|
| `Magic + Technology` | **Magitech** | *Arcane Star-Engine* | `+55%` Tech, `+50%` Know, `+25%` Mil, `+2.0 E` milestone |
| `Cultivation + Biology` | **Spiritual Evolution** | *Primordial Deity-Beast* | `+45%` Culture, `+10` Evo/tick, `+5` Health/tick, `+2.5` Stab |
| `Steampunk + Biology` | **Biomechanical** | *Living Sky-Titan* | `+50%` Econ, `+40%` Tech & Mil, Settlements (`16`), `+4` Evo/tick |
| `Martial Arts + Technology` | **Cyber Martial Arts** | *Nova-Blade Sovereign* | `+75%` Military, `+35%` Tech, `-50%` korban perang, `+1.5` Stab |
| `Magic + Cultivation` | **Arcane Cultivation** | *Celestial Arch-Immortal* | `+60%` Know & Culture, `+3.0` Stab, `+4` Health/tick, `+3.0 E` |

- **Visual Hybrid di peta:** halo konsentris emas-warna hybrid + mahkota emas berdenyut, ditambah garis silsilah tipis menghubungkan ibu kota Hybrid ke kedua ibu kota asal.

## 4. Arsitektur & File Layer 9
- **Baru:**
  - `scripts/systems/civ_path_system.gd` (`class_name CivPathSystem`)
  - `tests/layer9_smoke_test.{gd,tscn}` (`29` checks)
- **Diperbarui:**
  - `scripts/data/civilization_data.gd` (`is_hybrid`, `parent_civ_ids`, `parent_paths`, `get_path_display()`, `get_era_pinnacle_note()`)
  - `scripts/systems/civilization_system.gd` (multiplier nyata jalur & hybrid, regenerasi kesehatan, bonus evolusi, reduksi korban perang, ketahanan kutukan, dan kelangsungan hidup Hybrid selama minimal 1 ras induk hidup)
  - `scripts/managers/world_manager.gd` (`unlock_civ_path()`, `fuse_hybrid_civ()`)
  - `scripts/managers/game_manager.gd` (`Layer 9 — Paths & Hybrids`)
  - `scripts/world/civilization_overlay.gd` (aura piksel 6 jalur + mahkota emas & garis silsilah Hybrid)
  - `scenes/ui/civilization_info_popup.tscn` & `scripts/ui/civilization_info_popup.gd` (tab ke-3 **`Hybrids (L9)`**, badge jalur/gelar Era 7, dropdown **`PathOption`** + **`Awaken (25 E)`**, dan **5 kartu resep `Fuse (65 E)`**)
  - `scripts/world/world_view.gd` (teks `note_label` diarahkan ke `World Links (L10)`)

## 5. Hasil Verifikasi (Godot 4.8.stable)
- **`check_godot_project.py`:** `0 errors, 0 warnings`.
- **`check_scripts_compile.gd`:** `scripts checked: 58, broken: 0`.
- **11 Smoke Test Headless (`--audio-driver Dummy`, seluruhnya `EXIT:0`, total `365 checks, 0 failures`):**
  - Layer 1 `38/38`, Layer 2 `65/65`, Layer 3 `47/47`, Layer 4 `34/34`, Layer 4.5 `31/31`, Layer 5 `30/30`, Layer 5.5 `21/21`, Layer 6 `22/22`, Layer 7 `17/17`, Layer 8 `31/31`
  - **Layer 9 (`tests/layer9_smoke_test.tscn`):** **`29 checks, 0 failures`**, log bersih (`L9_LOG_CLEAN`).
- **Audit Visual Windowed (`1280×720`, `GL Compatibility`):**
  - 4 tangkapan layar diverifikasi (`l9_map_hybrids.png`, `l9_kingdoms_tab.png`, `l9_hybrids_tab.png`, `l9_civ_history.png`). Ukuran panel diperlebar ke `820×620` sehingga seluruh 5 kartu resep Hybrid + legenda 6 jalur dasar muat utuh tanpa scrollbar. File capture sementara sudah dihapus.

## 6. Next Step
- **Layer 10 — Multiple Worlds & World Connection:** portal/koneksi antar-planet di `Primordial Void`, pertukaran sumber daya/teknologi/migrasi, serta konflik lintas-dunia.
