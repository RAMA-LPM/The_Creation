# Layer 4 — Time and Resource System

## 1. Tujuan
Membangun sistem simulasi waktu diskrit (`Pause`, `1x`, `2x`, `4x`), ekonomi **Primordial Energy** (bertambah, berkurang, batas maksimum, dan ledger riwayat transaksi), validasi biaya saat menciptakan dunia, serta sumber daya lokal per dunia (`food`, `water`, `minerals`, `biological`) yang terpisah dan terbatas oleh *carrying capacity*.

## 2. Arsitektur Layer 4
- **Time System (`scripts/systems/time_system.gd`, `class_name TimeSystem extends RefCounted`):**
  - Akumulator tick diskrit: `BASE_TICK_INTERVAL := 1.0`, `MAX_TICKS_PER_STEP := 4`, kecepatan valid `[1, 2, 4]`.
  - Mendukung `set_paused()`, `toggle_paused()`, `set_speed()`, `reset()`, dan `advance(delta)`.
- **Simulation Manager (`scripts/managers/simulation_manager.gd`, Autoload):**
  - Pemilik instance `TimeSystem`; hanya mengeksekusi tick ketika `simulation_active == true` (aktif saat berada di `GameScene` dan `PauseOverlay` tertutup).
  - Menangani pintasan keyboard: `P` (Pause/Play), `1` (`1x`), `2` (`2x`), `3` (`4x`). *(Menghindari `Space` agar tidak bertabrakan dengan `ui_accept` pada tombol yang sedang fokus.)*
  - Menyediakan `step_manual_ticks()` untuk pengujian deterministik serta memancarkan sinyal `tick_advanced` dan `time_state_changed`.
- **Resource Manager (`scripts/managers/resource_manager.gd`, Autoload):**
  - **Primordial Energy:** `STARTING_ENERGY := 250.0`, `MAX_ENERGY := 1000.0`, riwayat dibatasi `MAX_HISTORY_ENTRIES := 50`.
  - **API Ekonomi:** `can_afford()`, `add_energy()`, `spend_energy()`, `reset_economy()`, `get_energy_history()`.
  - **Sumber daya lokal per dunia (`food`, `water`, `minerals`, `biological`):** beregenerasi secara terbatas menuju batas *carrying capacity* berbasis atribut lingkungan (`get_world_resource_cap()`):
    - `food`: `max(80, fertility * 6)` (`regen 4.5%` headroom/tick)
    - `water`: `max(80, water_level * 8)` (`regen 5.0%` headroom/tick)
    - `minerals`: `max(80, preset.minerals * 6)` (`regen 3.0%` headroom/tick)
    - `biological`: `max(60, (fertility + water_level) * 3)` (`regen 3.5%` headroom/tick)
  - **Sumber energi sementara (Core Resonance):** setiap `5` tick menghasilkan `+1` Energy per dunia aktif (dibatasi maksimal `5` dunia → maks `+5` per siklus, dan tetap terpotong `MAX_ENERGY`). Ini merupakan sumber sementara sampai Layers 5–7 menghadirkan energi dari kematian makhluk, evolusi, dan peradaban.
- **Integrasi Data & Penciptaan Dunia:**
  - `scripts/data/world_data.gd` — Menambahkan `last_resource_deltas: Dictionary` untuk menampilkan perubahan tick terakhir (`(+delta)` / `(MAX)`).
  - `scripts/data/environment_presets.gd` — Menambahkan biaya penciptaan dunia (`creation_cost`): `Desert: 90`, `Frozen Land: 95`, `Grassland: 100`, `Forest: 100`, `Mountain: 110`, `Ocean: 120`. *(Diverifikasi dengan `economy_sim.py curve 90 95 100 110 120`, rata-rata geometrik `×1.075` sebagai pilihan flat sidegrade.)*
  - `scripts/managers/world_manager.gd` — Menghubungkan `validate_creation_cost()` ke `ResourceManager.can_afford()`, memotong biaya saat `create_world()`, dan menambahkan `advance_world_ages(years)`.
  - `scripts/managers/game_manager.gd` — Label layer diperbarui ke `"Layer 4 — Time & Resources"`.
- **UI & Visualisasi:**
  - `scenes/main/game.tscn` & `scripts/ui/game_scene.gd` — `SimBar` di kanan bawah (`Year N`, `Pause`/`Play`, `1x`, `2x`, `4x`, `Energy: X`, delta berwarna semantik, tombol `Ledger`).
  - `scenes/ui/resource_history_popup.tscn` & `scripts/ui/resource_history_popup.gd` — Modal **Primordial Energy Ledger** (Balance, Income, Spent, serta daftar transaksi BBCode live).
  - `scenes/ui/create_world_popup.tscn` & `scripts/ui/create_world_popup.gd` — Menampilkan `Cost: X Energy • Balance: Y` secara live (terhubung ke `ResourceManager.energy_changed`), menonaktifkan `Create World`, dan menampilkan pesan merah saat energi tidak cukup.
  - `scenes/ui/world_panel.tscn` & `scripts/ui/world_panel.gd` — Menampilkan `ResourceGrid` (`Food`, `Water Stock`, `Minerals`, `Biological`) dan memperbarui angka live setiap tick; tombol aksi ditata ke grid `2×2` (`Focus`, `Enter World`, `Rename`, `Close`) agar tetap lega di atas `SimBar` pada `1280×720`.
  - `scenes/world/world.tscn` & `scripts/world/world_view.gd` — Menampilkan `ResourceGrid` di `InfoCard` yang ikut diperbarui per tick, dan memberi margin bawah `MapViewport` agar seluruh peta `56×34` tidak tertutup `MapControls`.

## 3. Input Actions Baru (`project.godot`)
| Action | Key | Physical Keycode |
|---|---|---|
| `time_toggle_pause` | `P` | `80` |
| `time_speed_1` | `1` | `49` |
| `time_speed_2` | `2` | `50` |
| `time_speed_4` | `3` | `51` |

*(Catatan: `tests/layer3_smoke_test.gd` disesuaikan agar memanggil `ResourceManager.reset_economy(false)` dan menambahkan budget uji `500` Energy sehingga penciptaan 3 dunia uji tetap lolos dengan aturan ekonomi Layer 4.)*

## 4. Hasil Verifikasi (Godot 4.8.stable)
- **`check_godot_project.py`:** `Summary: 0 errors, 0 warnings in 96 files checked`.
- **`check_scripts_compile.gd`:** `scripts checked: 33, broken: 0`.
- **Layer 1 Smoke Test:** `38 checks, 0 failures` (`EXIT:0`).
- **Layer 2 Smoke Test:** `65 checks, 0 failures` (`EXIT:0`).
- **Layer 3 Smoke Test:** `47 checks, 0 failures` (`EXIT:0`).
- **Layer 4 Smoke Test (`tests/layer4_smoke_test.tscn`):** `34 checks, 0 failures` (`EXIT:0`) — memverifikasi laju tick `1x`/`2x`/`4x`/`Pause`, penolakan overspend, cap `MAX_ENERGY`, ledger transaksi, pemblokiran pembuatan dunia saat energi kurang, pengurangan energi eksak (`250 - 90 - 120 = 40`), pertumbuhan umur dunia, isolasi sumber daya antar dunia, *carrying capacity* cap, Core Resonance di tick `5` & `10`, interaksi `SimBar`, modal Ledger, dan disable tombol `Create World`.
- **`system_map.py`:** `0` variabel `⚠` (contested) — semua mutasi state `ResourceManager` terpusat di pemiliknya.
- **`shader_audit.py`:** `0 problems · 0 notes`.
- **Audit Visual Windowed (`godot-ui-audit`, `OpenGL Compatibility`, `1280×720` & `1024×768`):**
  - *Ditemukan & diperbaiki:* Pada capture awal `1280×720`, `WorldPanel` turun menutupi sisi kanan `SimBar` (`4x`, `Energy`, `Ledger`), dan bagian bawah `MapViewport` sedikit tertutup `MapControls`. Diperbaiki dengan mengubah `ButtonColumn` di `WorldPanel` menjadi grid `2×2` + merapikan ukuran font/margin, serta menambahkan `offset_bottom = -74.0` pada `MapViewport`.
  - *Hasil ulang:* Semua 6 tangkapan layar (`Void + SimBar + WorldPanel` di `1280×720` & `1024×768`, `CreateWorldPopup` cukup & tidak cukup energi, `Energy Ledger`, dan `World View`) bersih tanpa tumpang tindih atau teks terpotong.
  - File capture sementara `tests/_tmp_capture_l4.*` telah dihapus setelah verifikasi.

## 5. Keterbatasan Saat Ini
- `Core Resonance` masih bersifat sementara; sumber energi berbasis kehidupan, kematian makhluk, evolusi, dan peradaban akan ditambahkan bertahap pada Layers 5–7.
- Belum ada reset ekonomi/waktu otomatis saat menekan `New Game` berulang kali dari `Main Menu` — akan dirapikan saat sistem Save/Load & New Run penuh hadir.
