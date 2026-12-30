# Layer 1 — Project Foundation

## 1. Tujuan & Analisis
Membangun fondasi project Godot 4.x untuk **Primordial: The Void Architect** yang dapat dibuka, dinavigasikan, dan memiliki komponen UI dasar tanpa fitur Layer 2 (tanpa Primordial Void visual, planet, atau simulasi dunia).

### Keputusan Teknis
- **Renderer:** `GL Compatibility` agar berjalan stabil pada berbagai perangkat Windows PC.
- **Resolusi Dasar:** `1280x720` (`resizable=true`, ukuran minimal `960x540`, `stretch/mode="canvas_items"`, `stretch/aspect="expand"`).
- **Kompatibilitas:** `config_version=5`, `config/features=PackedStringArray("4.2", "GL Compatibility")`, tanpa API khusus Godot 4.4+ sehingga kompatibel lintas Godot 4.x.
- **Input Actions:** `toggle_pause_menu` (`Esc`) dan `fullscreen_toggle` (`F11`).
- **Struktur Folder:** Hanya folder yang berisi file nyata yang dibuat, sesuai aturan roadmap (*"Jangan membuat file kosong hanya untuk memenuhi struktur folder."*).

## 2. Arsitektur Layer 1
- `project.godot` — Konfigurasi utama, window, input, dan autoload.
- `scripts/managers/settings_manager.gd` — Konfigurasi resolusi, mode layar, VSync, dan volume `Master` dengan penyimpanan `ConfigFile` (`user://settings.cfg`).
- `scripts/managers/scene_manager.gd` — Perpindahan scene terpusat (`main_menu`, `game`, `settings`) dengan validasi `ResourceLoader.exists`, pelacakan `previous_scene_path`, dan sinyal error.
- `scripts/managers/game_manager.gd` — Metadata aplikasi (`v0.1.0`), pengecekan keberadaan save di `user://saves/`, batas ukuran window minimal, serta shortcut `F11`.
- `scripts/ui/` & `scenes/ui/` — Komponen reusable `info_popup` dan `confirm_popup`, serta `settings_scene`.
- `scenes/main/main_menu.tscn` — Menu utama (`New Game`, `Continue`, `Settings`, `Credits`, `Exit`).
- `scenes/main/game.tscn` — Game Scene kosong dengan top bar dan Game Menu overlay (`Esc`).
- `resources/themes/base_theme.tres` — Tema UI minimal terpusat untuk Panel, Button, dan Label.
- `assets/icons/icon.svg` — Ikon placeholder minimal untuk aplikasi.
- `tests/layer1_smoke_test.tscn` & `tests/layer1_smoke_test.gd` — Automated smoke test terintegrasi untuk memverifikasi autoload, pengaturan, validasi scene gagal, popup, dan seluruh perpindahan scene.

## 3. Catatan Perilaku Tombol `Continue`
Fitur Save/Load penuh dijadwalkan pada **Layer 11**. Pada Layer 1, tombol `Continue` menjalankan pemeriksaan nyata melalui `GameManager.has_save_data()` terhadap folder `user://saves/`:
- Jika belum ada file save, popup informatif ditampilkan.
- Jika file save terdeteksi, popup menjelaskan bahwa deserialisasi penuh akan aktif pada Layer 11.

## 4. Cara Pengujian
### Uji Manual di Godot 4
1. Buka folder project di Godot 4.x dan jalankan (`F5`).
2. Pastikan Main Menu tampil rapi pada resolusi `1280x720` dan saat window diperkecil/diperbesar.
3. Uji `Credits` (tutup dengan Close atau `Esc`), `Continue`, `Exit` (Cancel lalu uji Exit).
4. Uji `Settings` dari Main Menu: ubah volume, mode layar (pastikan `Resolution` nonaktif saat Fullscreen), `Apply`, `Reset Defaults`, dan `Back`.
5. Klik `New Game` untuk masuk ke Game Scene; uji `Menu` / `Esc`, `Resume`, `Settings` → `Back` (kembali ke Game Scene), dan `Main Menu` (konfirmasi).
6. Uji `F11` untuk beralih Fullscreen / Windowed.

### Uji Otomatis (Headless)
```powershell
<path-to-godot-console.exe> --headless --audio-driver Dummy --path . res://tests/layer1_smoke_test.tscn
```
Exit code `0` menandakan seluruh pemeriksaan lulus tanpa kegagalan.

## 5. Hasil Pengujian Terverifikasi (Godot 4.8.stable)
- **Kompilasi Script (`check_scripts_compile.gd`):** `scripts checked: 9, broken: 0` (exit code `0`).
- **Validasi Referensi Project (`check_godot_project.py`):** `0 errors, 0 warnings`.
- **Smoke Run Main Scene (`--quit-after 120`):** exit code `0`, `0` error/warning.
- **Integration Smoke Test (`tests/layer1_smoke_test.tscn`):** `38 checks, 0 failures` (exit code `0`, mencakup autoload, simpan/muat `SettingsManager` terisolasi, penolakan scene hilang, seluruh tombol & popup Main Menu, navigasi `MainMenu ↔ GameScene ↔ SettingsScene`, `PauseOverlay`, dan konfirmasi kembali).
- **Audit Visual Windowed (`1280x720`, `960x540`, `1024x768`):** Semua layar & popup bebas overlap, bebas clipping, dan tanpa bleed-through setelah penyesuaian ukuran panel modal & opacity background.

