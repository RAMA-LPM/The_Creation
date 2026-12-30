# Layer 2 — Primordial Void and World Visualization

## 1. Tujuan & Analisis
Membangun tampilan utama permainan (**Primordial Void**) dengan lingkungan kosmik, Primordial Core, visualisasi planet preview, seleksi/inspeksi dunia, perpindahan ke tampilan dunia (`World View`), dan sistem kamera 2D. Fitur penciptaan dunia (`World Creation`), waktu, ekonomi, dan simulasi tetap ditahan untuk Layer 3–5 sesuai roadmap.

## 2. Arsitektur Layer 2
- **Data (`scripts/data/` & `resources/worlds/`):**
  - `world_data.gd` (`class_name WorldData extends Resource`) — Struktur data dunia modular yang siap diperluas pada Layer 3.
  - 4 dunia *preview* (`aurelia.tres`, `thalassa.tres`, `solisara.tres`, `borealis.tres`) dengan identitas visual dan statistik preview berbeda.
- **Shaders (`assets/shaders/`, `GL Compatibility` safe):**
  - `void_nebula.gdshader` — Latar belakang kosmik dengan nebula halus & parallax offset.
  - `planet_surface.gdshader` — Permukaan planet prosedural 2D dengan pencahayaan terarah dari Primordial Core dan rim atmosfer.
  - `primordial_core.gdshader` — Inti cahaya berdenyut di pusat Void.
- **Scenes & Systems:**
  - `scenes/primordial_void/primordial_void.tscn` & `scripts/world/primordial_void.gd` — Mengelola nebula, starfield deterministik (`starfield.gd`), panduan orbit (`orbit_guides.gd`), Primordial Core (`primordial_core.gd`), daftar planet, seleksi, klik-area-kosong untuk deselect, dan auto-shift kamera agar planet terpilih tidak tertutup `WorldPanel`.
  - `scripts/systems/void_camera.gd` — `Camera2D` dengan zoom `[0.45, 2.2]`, drag pan (`LMB`/`MMB`/`RMB` dengan threshold `6px`), keyboard pan (`WASD`/`Arrow`), exponential smoothing (`1 - exp(-rate * dt)`), clamp `VOID_BOUNDS`, `focus_on()`, dan `reset_view()`.
  - `scenes/world/planet.tscn` & `scripts/world/planet.gd` — Visual planet (glow atmosfer halus tanpa banding, ring opsional, reticle seleksi/hover, bobbing orbit, `Area2D` picker klik/double-click).
  - `scenes/world/world.tscn` & `scripts/world/world_view.gd` — Tampilan terfokus untuk dunia terpilih beserta statistik dan tombol `Return to Primordial Void`.
  - `scenes/ui/world_panel.tscn` & `scripts/ui/world_panel.gd` — Panel informasi dunia di sisi kanan HUD dengan warna semantik statistik, tombol `Focus Camera`, `Enter World View`, dan `Close`.
  - `scenes/main/game.tscn` & `scripts/ui/game_scene.gd` — Integrasi `PrimordialVoid` dengan `HUDLayer` (`CanvasLayer`) sehingga UI tetap menempel rapi di layar dan tidak mengganggu Layer 1 navigation/popups.

## 3. Input Actions Baru (`project.godot`)
- `camera_pan_left` (`A` / `Left`), `camera_pan_right` (`D` / `Right`), `camera_pan_up` (`W` / `Up`), `camera_pan_down` (`S` / `Down`)
- `camera_zoom_in` (`=` / `KP +`), `camera_zoom_out` (`-` / `KP -`)
- `camera_reset` (`R` / `Home`)

## 4. Hasil Pengujian (Godot 4.8.stable)
- **Reference Checker (`check_godot_project.py`):** `0 errors, 0 warnings`.
- **GDScript Compile Check (`check_scripts_compile.gd`):** `scripts checked: 20, broken: 0`.
- **Layer 1 Regression Test (`tests/layer1_smoke_test.tscn`):** `38 checks, 0 failures`.
- **Layer 2 Smoke Test (`tests/layer2_smoke_test.tscn`):** `65 checks, 0 failures` (3 shader dikompilasi tanpa `SHADER ERROR`, isolasi `WorldData.duplicate`, 4 planet unik, seleksi, zoom/bounds clamp, focus, `WorldView`, `PauseOverlay` input guard, dan close/deselect).
- **Audit Visual Windowed (`OpenGL Compatibility`):** Diperiksa pada `1280x720`, `960x540`, dan `1024x768`. Perbaikan yang diterapkan: glow atmosfer diperhalus menjadi 16 langkah radial, jarak label dinaikkan di bawah reticle seleksi, jumlah bintang ditingkatkan menjadi `620`, kamera bergeser otomatis saat planet tertutup `WorldPanel`, dan label `Water Level` diseragamkan.
