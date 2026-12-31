# Layer 11 — Polish, Save System, & Quality Assurance (Beta `v0.8.0`)

## 1. Tujuan
Menyelesaikan versi **Beta (`v0.8.0`)** dengan sistem **Save/Load JSON multi-slot aman & berversi**, **Autosave**, **audio prosedural ringan** (`Master`/`Music`/`SFX`), **pengaturan audio & kecepatan simulasi**, serta audit QA jangka panjang.

## 2. Save / Load System (`scripts/managers/save_manager.gd`)
- **Format:** JSON murni (`SAVE_VERSION = 1`), **tanpa serialisasi objek Godot** (`Node`/`Resource`/`var_to_str` tidak digunakan).
- **Slot:** `Slot 0` (**Autosave**, terpisah agar tidak menimpa slot manual) + **`Slot 1..3`** (`user://saves/slot_X.json`).
- **Atomic Write & Recovery:** menulis ke `.tmp`, merotasi file lama ke **`.bak`**, lalu rename `.tmp → target`. Saat load, mencoba file utama lalu fallback ke **`.bak`**, memakai parser `JSON` bervalidasi baris error, dan **menolak versi lebih baru** (`version > SAVE_VERSION`) tanpa merusak state aktif.
- **Data Tersimpan Lengkap:**
  - Waktu simulasi (`total_ticks`, `is_paused`, `speed_multiplier`)
  - Ekonomi (`primordial_energy`, `total_income`, `total_expense`, `last_energy_delta`, `energy_history`)
  - Kekuatan ilahi (`divine_levels`, `divine_log`)
  - Seluruh dunia (`world_id`, atribut, warna hex, `resources`, bencana aktif, `evolution_history`, `civ_history`, **peta piksel yang dipahat** dalam Base64 `terrain`/`height`/`moisture`/`props`)
  - Spesies & Fauna (`traits`, `evolution_level`, `food_efficiency`, `cursed_ticks`, `spawn_anchors`)
  - Peradaban (`era`, `civ_path`, `is_hybrid`, `parent_civ_ids`, `parent_paths`, `guidance`, `settlements`, `at_war_with`, `collapsed`)
  - Jaringan portal (`world_links`, `network_log`)
- **Autosave:** berjalan di batas aman setiap **`30` tahun simulasi** (cooldown minimum `45` detik).
- **Main Menu `Continue`:** kini memuat save valid terbaru langsung ke `GameScene` dan membangun ulang planet & link di `Primordial Void`.

## 3. Audio Prosedural (`default_bus_layout.tres` & `scripts/managers/audio_manager.gd`)
- **Bus Audio:** `Master`, `Music` (`-> Master`), `SFX` (`-> Master`), lolos **`check_audio_buses.gd`** (`unknown bus references: 0`).
- **Sintesis Ringan (`16-bit PCM`, `22050 Hz`):**
  - **Ambient Drone Kosmik** looping di bus `Music`.
  - **6 Efek Suara** polyphonic (`max_polyphony = 4`) di bus `SFX`: `ui_click`, `world_create`, `divine_power`, `disaster`, `milestone`, `save`.
- **Mute Aman:** volume `0%` memanggil `AudioServer.set_bus_mute(idx, true)` sehingga bebas `-inf dB` / NaN.
- **Cleanup Exit:** `_exit_tree()` menghentikan player & membersihkan cache WAV.

## 4. Settings & UI Polish
- `scripts/managers/settings_manager.gd` & `scenes/ui/settings_scene.{tscn,gd}`: menambah slider **`Music Volume`**, **`SFX Volume`**, dan **`Default Speed`** (`1x`/`2x`/`4x`), tetap kompatibel mundur dengan parameter lama.
- `scenes/ui/save_load_popup.{tscn,gd}`: modal **`Save / Load Galaxy`** terhubung ke **`TopBar`** (`Save / Load`) dan **`PauseOverlay`**.
- `scripts/managers/game_manager.gd` & `project.godot`: versi dinaikkan ke **`0.8.0`** (`Layer 11 — Beta (Save & Polish)`), `start_new_game()` mereset state dengan bersih dan menerapkan `default_speed`.

## 5. Hasil Verifikasi (Godot 4.8.stable)
- **`check_audio_buses.gd`:** `buses in layout: Master, Music, SFX; unknown bus references: 0`.
- **`check_godot_project.py`:** `0 errors, 0 warnings`.
- **`check_scripts_compile.gd`:** `scripts checked: 66, broken: 0`.
- **13 Smoke Test Headless (`--audio-driver Dummy`, seluruhnya `EXIT:0`, total `410 checks, 0 failures`):**
  - Layer 1 `38/38`, Layer 2 `65/65`, Layer 3 `47/47`, Layer 4 `34/34`, Layer 4.5 `31/31`, Layer 5 `30/30`, Layer 5.5 `21/21`, Layer 6 `22/22`, Layer 7 `17/17`, Layer 8 `31/31`, Layer 9 `29/29`, Layer 10 `22/22`
  - **Layer 11 (`tests/layer11_smoke_test.tscn`):** **`23 checks, 0 failures`** — round-trip JSON + Base64 terrain, fallback `.bak`, penolakan save versi `99`, verifikasi tanpa objek serialisasi, audio bus & mute aman, stabilitas jangka panjang (`60` tick across `4` worlds), serta integrasi UI `SaveLoadPopup` & `SettingsScene`.
- **Audit Visual Windowed (`1280×720`, `GL Compatibility`):**
  - 3 tangkapan layar diverifikasi (`l11_main_menu.png`, `l11_settings_scene.png`, `l11_save_load_popup.png`). File capture sementara sudah dihapus.

## 6. Next Step
- **Layer 12 — Final Release & Distribution (`v1.0.0`):** `README.md`, `LICENSE`, `CHANGELOG.md`, `export_presets.cfg`, ekspor Windows Desktop `.exe` + paket ZIP itch.io, dan pengujian build rilis akhir di luar editor Godot.
