# Layer 11.5 — Anti-Slop Polish Pass (Identity, Living Menu, Game Feel & Weather FX)

## 1. Tujuan
Menghapus kesan "template UI gelap / datar" dan menambahkan identitas visual khas **Void Architect (Observatorium Astral obsidian & kuningan)**, *Main Menu* hidup, cuaca partikel nyata, *game feel* proporsional, serta kurva volume audio yang terasa alami sebelum memasuki **Layer 12 (`v1.0.0`)**.

## 2. Catatan Orisinalitas (`documentation/ORIGINALITY.md`)
Dikelola lewat `gd-originality/scripts/moves_log.py`:
- **Defaults yang ditinggalkan:** kotak SaaS biru-abu bulat tipis (`#template-ui`), loop sinus datar 4 detik (`#flat-audio`), overlay tint tunggal tanpa partikel/feedback melayang (`#flat-feedback`).
- **Arah identitas baru:**
  - **Obsidian-and-Brass Astral Observatory (`#observatory-frame`):** sudut chamfer tegas (`corner_radius = 2–3`), garis mahkota kuningan bintang (`border_width_top = 2`), ground obsidian dalam, tombol fokus emas.
  - **Tactile World (`#tactile-world`):** guncangan trauma real-time, cuaca partikel native resolution, dan teks event melayang berbayangan anti-tumpuk.

## 3. Perubahan Utama
- **Living Main Menu & Signature Theme:**
  - [astrolabe_backdrop.gd](file:///c:/Users/User/Documents/ahoy/g1/scripts/ui/astrolabe_backdrop.gd) — bintang berkelap-kelip + cincin astrolabe kuningan berputar lambat & penanda derajat.
  - [main_menu.tscn](file:///c:/Users/User/Documents/ahoy/g1/scenes/main/main_menu.tscn) & [main_menu.gd](file:///c:/Users/User/Documents/ahoy/g1/scripts/ui/main_menu.gd) — memakai `void_nebula.gdshader`, `primordial_core.gdshader`, panel obsidian-kuningan, tombol emas **`Begin Creation`**, dan animasi masuk `TRANS_BACK`.
  - [base_theme.tres](file:///c:/Users/User/Documents/ahoy/g1/resources/themes/base_theme.tres) — tema global obsidian & kuningan yang otomatis memperbarui seluruh HUD/popup.
- **Game Feel & Cuaca Partikel Nyata:**
  - [world_fx_overlay.gd](file:///c:/Users/User/Documents/ahoy/g1/scripts/world/world_fx_overlay.gd) — hujan miring sian (`rain_bless`/`Flood`), bara api naik (`Volcano`), salju melayang (`Cold Snap`/`Frozen Land`), spora ungu (`Plague`/`Curse`), dan debu cahaya hangat saat damai; ditambah **floating event text pops** native resolution dengan stagger anti-tumpuk.
  - [world.tscn](file:///c:/Users/User/Documents/ahoy/g1/scenes/world/world.tscn) & [world_view.gd](file:///c:/Users/User/Documents/ahoy/g1/scripts/world/world_view.gd) — trauma screen shake real-time (`Time.get_ticks_usec()`), `add_shake()` proporsional (`0.55` Volcano/Flood, `0.24` Blessing, `0.28` **Era Up**), serta float text untuk spawn/bencana/berkah/naik Era.
- **Audio & Aksesibilitas:**
  - [audio_manager.gd](file:///c:/Users/User/Documents/ahoy/g1/scripts/managers/audio_manager.gd) — upgrade ambient drone ke **8 detik harmonik fifth/ninth berlapis dengan shimmer**, ditambah jitter volume & pitch ringan tiap SFX.
  - [settings_manager.gd](file:///c:/Users/User/Documents/ahoy/g1/scripts/managers/settings_manager.gd) & [settings_scene.{tscn,gd}](file:///c:/Users/User/Documents/ahoy/g1/scenes/ui/settings_scene.tscn) — kurva slider kuadrat **`gain * gain`** (`audio-design`) + toggle aksesibilitas **`Reduce Shake`** yang menenangkan guncangan kamera & kepadatan partikel.

## 4. Hasil Verifikasi (Godot 4.8.stable)
- **`check_audio_buses.gd`:** `Master, Music, SFX; unknown bus references: 0`.
- **`check_godot_project.py`:** `0 errors, 0 warnings`.
- **`check_scripts_compile.gd`:** `scripts checked: 68, broken: 0`.
- **13 Smoke Test Headless (`EXIT:0`, total `412 checks, 0 failures`):** seluruh Layer 1–11 lulus tanpa regresi.
- **Audit Visual Windowed (`1280×720`, `GL Compatibility`):** 4 tangkapan layar diverifikasi (`l11_5_main_menu.png`, `l11_5_settings.png`, `l11_5_world_volcano_fx.png`, `l11_5_world_rain_fx.png`). Ditambahkan stagger vertikal otomatis pada `spawn_float_text()` agar teks pop beruntun tidak bertumpuk. File capture sementara sudah dihapus.
