# itch.io Release Page Draft — The Creation

Copy the sections below directly into your itch.io **Edit game** page.

## Basic Metadata
- **Title:** The Creation
- **Project URL slug (suggested):** `the-creation`
- **Creator:** Aporla Studio (`RAMA-LPM`)
- **Kind of project:** Downloadable
- **Pricing:** Free / Pay-what-you-want (your choice)
- **Release status:** Released (`v1.0.0`)
- **Genre:** Simulation / Strategy
- **Tags:** `god-game`, `sandbox`, `pixel-art`, `civilization`, `godot`, `singleplayer`, `2d`, `fantasy`, `sci-fi`
- **Platforms:** Windows (tick Linux only after exporting and testing on Linux)
- **AI Generation Disclosure:** **No generative AI assets shipped.** All sprites, logos, UI plaques, terrain rendering, and procedural audio were built deterministically in-repo via Python/GDScript (`tools/bake_*.py`). The font is `Pixelify Sans` (SIL OFL-1.1).

## Short Tagline
> A 2D pixel-art god game and civilization sandbox — sculpt worlds, seed life, and guide realms from stone camps to cosmic citadels.

## Description
**The Creation** is a single-player god game and civilization sandbox built in Godot 4.

Begin inside the **Primordial Void** orbiting the Core. Create multiple worlds across 6 biomes, sculpt pixel-art continents, seed 6 sentient races (`Human`, `Orc`, `Elf`, `Dwarf`, `Demon`, `Dragon`) with customizable stats, and watch 24 biome-tiered wild fauna emerge on their own.

There is no player avatar. Shape history with blessings, disasters, interworld portals, and Divine Power (`Lv 1–5`) as kingdoms trade, ally, wage total war, evolve across **6 base paths + 5 hybrids**, and climb through **7 Eras** from Stone Age campfires to Cosmic star-citadels — or collapse into mossy smoking ruins.

### Key Highlights
- Multi-world Primordial Void with interworld links (Trade, Migration, Conflict, Alliance, Knowledge Exchange, Resonance).
- Crisp `896×544` pixel-art World View (`100%–400%` integer zoom) with animated surf foam, birds, drifting cloud shadows, and terrain brushes.
- 30 animated 4-frame `16×16` creature & race sprite sheets, 13 `1:1` nature props, and 16 distinct Era 1–7 capital/settlement/ruin sprites.
- Atomic versioned JSON Save/Load with `.bak` recovery and procedural audio (`Master`/`Music`/`SFX`).

## Controls
- **Pan:** Left-drag (Pan mode), Right/Middle-drag, or `WASD`
- **Zoom:** Mouse Wheel or `-` / `+`
- **Edit / Seed / Cast:** Left-click in World View with a tool selected
- **Pause / Menu:** `Esc`
- **Fullscreen:** `F11`

## System Requirements
- Windows 10/11 (64-bit)
- OpenGL 3.3 compatible GPU
- 2 GB RAM, ~100 MB disk space

## Known Issues (v1.0.0)
- `ObjectDB` exit leak warnings (2–4 instances) may print in console logs when closing the app; gameplay and saves are unaffected.
- In extreme total-war sessions, rival kingdoms can wipe each other out before late hybrid fusions occur automatically; players can seed additional races or toggle blessings to guide hybrids.
- No formal Victory/Ending modal — sandbox play continues indefinitely after reaching `Era 7`.

## Support & Contact
- Source & Issue Tracker: https://github.com/RAMA-LPM/The_Creation
- Developer: Rama Alfira (Aporla Studio)

## Publishing Steps (Local Windows Build + butler)
1. **Install matching export template:** Open Godot `4.8.stable` → **Editor → Manage Export Templates** → Download and install **`4.8.stable`** (only `4.6.1`/`4.6.2` are currently installed on this machine).
2. **Export release build:**
   ```powershell
   mkdir builds\windows
   & 'C:\Users\User\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe' --headless --path . --export-release "Windows Desktop" builds\windows\TheCreation.exe
   ```
   *(Keep `TheCreation.exe` and `TheCreation.pck` together in `builds\windows\`.)*
3. **Create the itch.io page** at https://itch.io/game/new as **Downloadable** (Draft first until tested).
4. **Install `butler`**, log in, dry-run, and push:
   ```powershell
   butler login
   butler validate builds\windows
   butler push builds\windows <your-itch-user>/the-creation:windows --dry-run
   butler push builds\windows <your-itch-user>/the-creation:windows --userversion 1.0.0
   butler status <your-itch-user>/the-creation
   ```
5. Open your itch.io page logged out / incognito, download the Windows zip, extract it, launch `TheCreation.exe`, create a test save, quit, and reload it to confirm it works without Godot installed.
