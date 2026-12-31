# Layer 8 — Divine Power System

## 1. Tujuan
Menambahkan sistem kekuatan ilahi (**Divine Powers**), **Divine Guidance** untuk mengarahkan fokus kerajaan, dan **Divine Power Upgrades** yang seluruhnya memakai **Primordial Energy** secara nyata, memiliki efek visual jelas di `World View`, dan tercatat di log/ledger tanpa mengganggu mode observasi (`Pan` tetap read-only).

## 2. Daftar 6 Divine Powers (`scripts/systems/divine_power_system.gd`)
| Power ID | Nama | Biaya Cast | Upgrade Dasar | Efek Nyata di Dunia |
|---|---|---:|---:|---|
| `rain_bless` | **Fertility Rain** | `12 E` | `35 E` | Mengisi stok `water` & `food`, menaikkan `fertility_offset`, melukis petak `FERTILE_GRASS` |
| `heal_bless` | **Purify & Heal** | `14 E` | `40 E` | Menyembuhkan **Plague** & **Curse**, mereset `cursed_ticks`, memulihkan `health` |
| `growth_boom` | **Growth Boom** | `16 E` | `45 E` | Meningkatkan populasi secara aman di bawah batas `1.25×` carrying capacity |
| `resource_bloom` | **Resource Bloom** | `15 E` | `40 E` | Mengisi ulang `food`, `water`, `minerals`, `biological`, melukis petak `FOREST_FLOOR` |
| `evo_spark` | **Evolution Spark** | `24 E` | `55 E` | Menambah `evolution_progress` ras berakal & langsung menyelesaikan evolusi lewat `resolve_pending_evolutions()` |
| `calm_storm` | **Calm Disasters** | `20 E` | `50 E` | Menghentikan seluruh bencana aktif & memulihkan `temp_offset_c`/`water_offset`/`cursed_ticks` |

- **Upgrade Scaling:** Maks **Lv 5** (`MAX_POWER_LEVEL = 5`), biaya `round(upgrade_base × 1.45^(lv - 1))`, multiplier efek `+25%/level` (`x1.00 → x2.00`).
- **Divine Guidance (`GUIDANCE_MODES`):** `Balanced` (gratis), `Research` (`+40%` knowledge), `Tech` (`+40%` tech), `Agriculture` (`+2.2` stability & `+35%` economy), `Military` (`+35%` military strength), `Exploration` (`+35%` economy & ekspansi pemukiman lebih murah `18` vs `24`). Biaya ganti selain `Balanced`: `10 E`.

## 3. Arsitektur & File Layer 8
- **Baru:**
  - `scripts/systems/divine_power_system.gd` (`class_name DivinePowerSystem`) — Definisi 6 kekuatan, `GUIDANCE_MODES`, formula upgrade, dan eksekusi `apply_power()`.
  - `scenes/ui/divine_upgrade_popup.tscn` & `scripts/ui/divine_upgrade_popup.gd` — Modal **`Divine Powers & Upgrades`** dengan tab **`Upgrades`** (6 kartu sekaligus tanpa scrollbar di `1280×720`) dan tab **`Divine Log`** (kronologi BBCode berwarna).
  - `tests/layer8_smoke_test.{gd,tscn}` — Test integrasi otomatis **31 pemeriksaan**.
- **Diperbarui:**
  - `scripts/systems/evolution_system.gd` — Menambahkan `resolve_pending_evolutions()` agar `evo_spark` dapat memicu evolusi instan **tanpa** merusak `last_evo_tick` dengan tick palsu di masa depan.
  - `scripts/data/civilization_data.gd` & `scripts/systems/civilization_system.gd` — Menambahkan `guidance: String = "Balanced"` dan multiplier nyata untuk ke-6 mode guidance.
  - `scripts/managers/simulation_manager.gd` — State & API `divine_levels`, `divine_log` (maks `40`), `divine_state_changed`, `upgrade_divine_power()`, `record_divine_action()`, `reset_divine_state()`.
  - `scripts/managers/world_manager.gd` — `cast_divine_power()` dan `set_civ_guidance()` (validasi energi + logging konsisten `(-X E)` / `(Free)`).
  - `scripts/managers/game_manager.gd` — Memperbarui label fase menjadi `Layer 8 — Divine Powers`.
  - `scripts/world/creature_overlay.gd` — Cincin burst konsentris berdenyut (`spawn_bless_ring()`) yang tetap beranimasi mulus bahkan saat simulasi `Paused`.
  - `scenes/world/world.tscn` & `scripts/world/world_view.gd` — Mengubah `ModeRow` menjadi grid **`2×2`** (`Land | Life`, `Curse | Bless`) dengan lebar rail tetap `104px`, menyembunyikan `S/M/L SizeRow` pada `Curse`/`Bless`, casting & flash tint lembut, ring kursor berwarna, status sementara di `note_label`, serta tombol **`Upgrades`**.
  - `scripts/ui/civilization_info_popup.{tscn,gd}` — Menambahkan dropdown **`Divine Guidance`** (`GuidanceOption`) ringkas di tiap kartu kerajaan aktif & menyesuaikan tinggi panel menjadi `585px` agar 2 kartu penuh tampil utuh.
  - `scenes/main/game.tscn` & `scripts/ui/game_scene.gd` — Memasang `DivineUpgradePopup`, menyambungkan sinyal, dan memasukkannya ke guard modal/Esc.

## 4. Hasil Verifikasi (Godot 4.8.stable)
- **`check_godot_project.py`:** `0 errors, 0 warnings`.
- **`check_scripts_compile.gd`:** `scripts checked: 56, broken: 0`.
- **Seluruh 10 Smoke Test (`--headless --audio-driver Dummy`, semua `EXIT:0`, total `336 checks, 0 failures`):**
  - Layer 1 `38/38`, Layer 2 `65/65`, Layer 3 `47/47`, Layer 4 `34/34`, Layer 4.5 `31/31`, Layer 5 `30/30`, Layer 5.5 `21/21`, Layer 6 `22/22`, Layer 7 `17/17`
  - **Layer 8 (`tests/layer8_smoke_test.tscn`):** **`31 checks, 0 failures`** (`L8_LOG_CLEAN`) — seluruh 6 kekuatan bekerja nyata, biaya & pemblokiran energi teruji, `evo_spark` tidak merusak `last_evo_tick`, upgrade `Lv 1 → Lv 2` (`x1.25`) teruji, `Research` guidance memberi `+40%` knowledge nyata, `Pan` tetap read-only, burst ring & modal UI terverifikasi.
- **Audit Visual Windowed (`1280×720`, `GL Compatibility`):**
  - Memeriksa 4 tangkapan layar (`l8_bless_ring.png`, `l8_upgrades_tab.png`, `l8_divine_log.png`, `l8_civ_guidance.png`).
  - Temuan awal (kartu ke-6 tergulir di `Upgrades`, dropdown kartu ke-2 terpotong di `Civilizations`, serta label biaya `(-10 E)` belum tampil pada log guidance) sudah diperbaiki dan diverifikasi ulang. File capture sementara sudah dihapus.

## 5. Next Step
- **Layer 9 — Multiple Civilizations & Hybrid Civilizations:** 6 jalur peradaban ekstrem (*Magic*, *Cultivation*, *Martial Arts*, *Technology*, *Steampunk*, *Biology*) dan jalur *Hybrid* (*Magitech*, *Spiritual Evolution*, *Biomechanical*, *Cyber Martial Arts*, *Arcane Cultivation*) beserta mekanik & tampilan peta unik masing-masing.
