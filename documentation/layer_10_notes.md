# Layer 10 — Multiple Worlds & World Connection

## 1. Tujuan
Menghubungkan berbagai dunia di dalam **Primordial Void** melalui jaringan portal kosmik yang memiliki **syarat energi & perkembangan**, menjalankan **6 interaksi lintas-dunia nyata** setiap tick, dan menyediakan antarmuka perbandingan & pengelolaan multi-dunia tanpa menghilangkan independensi data tiap planet.

## 2. Syarat Koneksi Portal (`scripts/systems/world_connection_system.gd`)
- **Biaya Energi:** **`80 E`** (`CONNECT_COST = 80.0`).
- **Syarat Perkembangan:** minimal salah satu dunia memiliki **peradaban aktif Era 3+ (Bronze Age+)**.
- **Batas & Validasi:** tidak boleh menghubungkan dunia ke dirinya sendiri, tidak boleh menduplikasi koneksi terbalik (`A↔B` == `B↔A`), maks `4` koneksi per dunia.

## 3. Enam Interaksi Lintas-Dunia Nyata
Berjalan otomatis setiap tick simulasi dengan guard anti-duplikat `last_tick`:

| Interaksi | Warna Portal | Efek Nyata di Dunia |
|---|---|---|
| **Trade** | Emas (`#f5d76e`) | Menyalurkan surplus `food`/`water`/`minerals`/`biological` ke dunia defisit (maks `12/tick`, dibatasi kapasitas) |
| **Knowledge** | Sian (`#54c8ff`) | Dunia lebih maju berbagi `knowledge` ke kerajaan dunia tujuan |
| **Technology** | Biru (`#64a4ff`) | Transfer kemajuan `technology` (maks `5/tick`) & mencatat `Portal Tech Exchange` |
| **Migration** | Hijau (`#6ee89e`) | Populasi nyata (`1–3` orang) berpindah dari dunia lebih padat ke dunia lebih longgar (membuat spesies baru jika belum ada) |
| **Culture** | Ungu (`#c48cff`) | Festival budaya lintas-dunia (`+2.5 Culture`, `+1.0 Stability`) |
| **Conflict** | Merah (`#ff5c54`) | Bentrokan lintas-dunia nyata dengan korban populasi di kedua sisi & percikan `Primordial Energy` |

- Mode yang dapat diarahkan pemain pada tiap portal: **`Auto`**, **`Trade`**, **`Knowledge`**, **`Migration`**, **`Conflict`**.

## 4. Arsitektur & File Layer 10
- **Baru:**
  - `scripts/systems/world_connection_system.gd` (`class_name WorldConnectionSystem`)
  - `scripts/world/world_links_overlay.gd` (`class_name WorldLinksOverlay`) — kurva Bezier bercahaya & dua butir pulsa bolak-balik di `Primordial Void`
  - `scenes/ui/world_network_popup.tscn` & `scripts/ui/world_network_popup.gd` — modal **`Multi-World Network`** (`Connections` | `Compare Worlds` | `Network Log`)
  - `tests/layer10_smoke_test.{gd,tscn}` (`22` checks)
- **Diperbarui:**
  - `scripts/managers/world_manager.gd` (`world_links`, `network_log`, `links_changed`, `connect_worlds()`, `disconnect_worlds()`, `set_link_mode()`, `log_network_event()`)
  - `scripts/managers/resource_manager.gd` (menjalankan `WorldConnectionSystem.process_all_links()` per tick)
  - `scripts/managers/game_manager.gd` (`Layer 10 — Multi-World Network`)
  - `scenes/primordial_void/primordial_void.tscn` & `scripts/world/primordial_void.gd` (memasang `WorldLinksOverlay` + `refresh_planet_statuses()` agar label `Era X` / `Cosmic` tampil live di bawah planet!)
  - `scenes/ui/world_list_panel.{tscn,gd}` (tombol **`Links / Compare`**)
  - `scenes/main/game.tscn` & `scripts/ui/game_scene.gd` (memasang `WorldNetworkPopup`, sinkronisasi tick & guard modal/Esc, refresh status planet di Void)

## 5. Hasil Verifikasi (Godot 4.8.stable)
- **`check_godot_project.py`:** `0 errors, 0 warnings`.
- **`check_scripts_compile.gd`:** `scripts checked: 62, broken: 0`.
- **12 Smoke Test Headless (`--audio-driver Dummy`, seluruhnya `EXIT:0`, total `387 checks, 0 failures`):**
  - Layer 1 `38/38`, Layer 2 `65/65`, Layer 3 `47/47`, Layer 4 `34/34`, Layer 4.5 `31/31`, Layer 5 `30/30`, Layer 5.5 `21/21`, Layer 6 `22/22`, Layer 7 `17/17`, Layer 8 `31/31`, Layer 9 `29/29`
  - **Layer 10 (`tests/layer10_smoke_test.tscn`):** **`22 checks, 0 failures`**, log bersih (`L10_LOG_CLEAN`).
- **Audit Visual Windowed (`1280×720`, `GL Compatibility`):**
  - 4 tangkapan layar diverifikasi (`l10_void_portals.png`, `l10_connections_tab.png`, `l10_compare_tab.png`, `l10_network_log.png`). Ditambahkan `refresh_planet_statuses()` sehingga planet di `Primordial Void` langsung menampilkan `Era 4`, `Era 2`, `Era 3`, `Dormant` secara akurat, serta kolom tabel `Compare Worlds` dirapikan rata penuh. File capture sementara sudah dihapus.

## 6. Next Step
- **Layer 11 — Polish, Save System, & Quality Assurance:** Save/Load multi-slot JSON + Autosave + versioning (menyimpan energi, seluruh dunia, peta/spesies/populasi/evolusi/kerajaan/jalur/hybrid/divine upgrades/portal links/waktu), audio dasar (SFX/ambient), pengaturan audio/display/VSync, dan audit QA menyeluruh.
