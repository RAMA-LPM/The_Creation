# Layer 5.5 — Mythic Starter Races & World-Creation Race Picker

## 1. Tujuan
Menambahkan kemampuan memilih **ras awal penghuni dunia** (seperti `Human`, `Orc`, `Elf`, `Dwarf`, `Demon`, dan `Dragon`) langsung di modal `Create New World` sejak hari pertama — dengan **biaya Primordial Energy berjenjang** agar pilihan ras mitis seperti `Dragon` terasa bernilai dan seimbang secara ekonomi.

## 2. Perubahan Utama
- **6 Arketipe Ras Mitis (`scripts/data/species_data.gd`):**
  | Ras | Bioma Utama | Biaya Energi | Pop Awal | Karakteristik |
  |---|---|---:|---:|---|
  | `Human` | Grassland | `25 E` | `12` | Seimbang, pembangun cepat |
  | `Orc` | Desert | `35 E` | `14` | Kuat & cepat berkembang biak |
  | `Elf` | Forest | `45 E` | `10` | Cerdas, umur panjang (`95 yr`) |
  | `Dwarf` | Mountain | `45 E` | `10` | Tangguh, `Health 98`, `Strength 46` |
  | `Demon` | Desert | `85 E` | `8` | Kekuatan tinggi (`68`), tahan iklim ekstrem |
  | `Dragon` | Mountain | `140 E` | `4` | Ras mitis puncak (`Str 90`, `Int 65`, `Life 180 yr`, `Rarity 2.2`) |
  - 5 preset bioma sebelumnya (`Verdan`, `Sylvan`, `Emberling`, `Frostkin`, `Aquari`) tetap dipertahankan agar kompatibilitas Layer 5 utuh.
  - Biaya kustom di `create_from_archetype()` kini dihitung relatif terhadap `preset_trait_sum` sehingga biaya dasar setiap ras persis sesuai tabel saat dipakai tanpa ubah slider.
  - Menambahkan flag `is_sentient_race: bool = true` serta parameter opsional `health_override` dan `lifespan_override` sebagai fondasi pemisahan `Race` vs `Fauna` (Layer 6).
- **Siluet Piksel Khas (`scripts/world/creature_overlay.gd`):**
  - **`Dragon`**: siluet bersayap lebih lebar dengan jambul emas di kepala.
  - **`Demon`**: sepasang tanduk kecil gelap di atas kepala.
- **Validasi Atomik Biaya Dunia + Ras (`scripts/managers/world_manager.gd`):**
  - `create_world(..., starter_races: Array[String] = [])` memeriksa total `biaya dunia + seluruh ras terpilih` **sebelum** memotong energi atau membuat dunia (tidak pernah terjadi dunia setengah terbayar).
  - Setiap ras terpilih langsung dibuat pada `Year 0` dan dunia berstatus `Living`.
- **UI `CreateWorldPopup` (`scenes/ui/create_world_popup.{tscn,gd}`):**
  - Grid `3×2` multi-toggle **`Starter Races (optional — requires Primordial Energy)`** lengkap dengan swatch warna, biaya energi, dan tooltip statistik/populasi awal.
  - Rincian biaya live: `World: X E + Races: Y E = Total Energy • Balance: Z` dan menonaktifkan tombol `Create World` dengan pesan merah jika energi tidak mencukupi.

## 3. Hasil Verifikasi (Godot 4.8.stable)
- **`check_godot_project.py`:** `Summary: 0 errors, 0 warnings in 122 files checked`.
- **`check_scripts_compile.gd`:** `scripts checked: 44, broken: 0`.
- **Smoke Tests (`--headless --audio-driver Dummy`):**
  - Layer 3: `47 checks, 0 failures`
  - Layer 4: `34 checks, 0 failures`
  - Layer 5: `30 checks, 0 failures`
  - Layer 5.5 (`tests/layer5_5_smoke_test.tscn`): `21 checks, 0 failures` — urutan harga `Human < Demon < Dragon`, blokir atomik kombinasi melebihi saldo, pembuatan `Mountain (110) + Dragon (140) = 250 E` tepat habis, multi-toggle di `CreateWorldPopup`, disable otomatis saat `310 > 250`, dan spawn sprite di `CreatureOverlay`.
- **Audit Visual Windowed (`1280×720`, `GL Compatibility`):**
  - `CreateWorldPopup` (mode cukup `240/250` & over-budget `325/250`), serta `World View` `Valyria` (`Human + Demon + Dragon`, termasuk zoom `200%` yang menampilkan naga bersayap emas dan iblis bertanduk merah) bersih tanpa tumpang tindih. File capture sementara sudah dihapus.

## 4. Next Step
**Layer 6 — Evolution, Fauna, Disasters & Curses** (memisahkan `Fauna`/hewan liar dari `Race`, menambah fitur edit statistik ras yang sudah hidup, bencana/kutukan, serta evolusi otomatis & riwayat evolusi).
