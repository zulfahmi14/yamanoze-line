# yamanoze-line 🚃

Kumpulan mini games bertema kereta, terinspirasi dari perjalanan naik kereta Yamanote (jalur lingkar Tokyo).

- Engine: **Godot 4.6 (GDScript)**, target **Android** dulu, lalu iOS
- **Portrait**, bisa dimainkan satu tangan; bahasa **日本語 / English**
- Aset: open source (font OFL); model 3D, ikon, dan **semua suara dibuat sendiri** (lihat `assets/LICENSES.md`)

Rencana lengkap ada di [`docs/PLAN.md`](docs/PLAN.md), [`docs/PLAN_KAKEKOMI.md`](docs/PLAN_KAKEKOMI.md), [`docs/PLAN_SEAT_HUNTER.md`](docs/PLAN_SEAT_HUNTER.md), dan [`docs/PLAN_NORIKAE.md`](docs/PLAN_NORIKAE.md).
Standar aset untuk semua game (skala, warna, material, iklan, properti stasiun): [`docs/ASSET_GUIDE.md`](docs/ASSET_GUIDE.md), kodenya di `shared/art/`.

## Mini games
| # | Nama | Status |
|---|------|--------|
| 1 | **Tsurikawa! (つり革！)**: jaga keseimbangan di kereta yang bergoyang (sensor tilt), 5 level | ✅ Bisa dimainkan (perlu tuning rasa di HP asli) |
| 2 | **Kakekomi! (かけこみ！)**: lari dari pintu masuk stasiun ke pintu kereta sebelum pintu tertutup (satu jempol), 5 level | ✅ Bisa dimainkan (perlu tuning rasa di HP asli) |
| 3 | **Seat Hunter! (せきとり！)**: tebak penumpang mana yang turun duluan, lalu dapatkan kursinya (tap), 5 level | ✅ Bisa dimainkan (perlu tuning rasa di HP asli) |
| 4 | **Norikae Dash! (のりかえダッシュ！)**: pilih rute transfer tercepat (Local/Express, ganti jalur) sebelum jam masuk kantor (tap & drag), 5 level | ✅ Bisa dimainkan ([`docs/PLAN_NORIKAE.md`](docs/PLAN_NORIKAE.md)) |

## Menjalankan

Buka folder ini di **Godot 4.6** lalu tekan ▶ (F5). Di PC, kontrol tilt pakai keyboard: **A/D** atau **←/→** untuk miring kiri/kanan, **W/S** untuk maju/mundur (Lv4+), **Spasi** untuk berpegangan.
Kakekomi! di PC: **Spasi/Shift** tahan = lari, **A/D** atau **←/→** = pindah jalur, **W/↑** = lompat.
Seat Hunter! di PC: klik kursi atau **1–7** = pindah ke depan kursi itu, **A/D** atau **←/→** = geser satu kursi, **Spasi/Enter** = どうぞ (beri kursi).
Norikae Dash! di PC: klik / drag stasiun di peta = gambar rute, klik baris papan atau **1–4** = pilih kereta, **←/→** = pilih gerbong (Lv3+), **Spasi/Enter** = 出発, **Backspace/Z** = もどす, **H** = hint.

### Test
```bash
godot --headless --import
```
```bash
godot --headless -s tests/run_tests.gd
```
```bash
godot --headless -s tests/smoke.gd
```
`run_tests.gd` berisi unit test, **bot player** (pemain bagus harus bisa menang di setiap level, pemain yang diam harus jatuh), cek terjemahan JP/EN, dan cek getaran lembut. `smoke.gd` membuka semua layar, memainkan 3 level Tsurikawa, dan memainkan semua level Kakekomi, Seat Hunter dan Norikae Dash dengan bot (`SMOKE_ONLY=kk|seat|norikae` untuk satu game saja).

### Build APK (Android)
Butuh export templates Godot 4.6.2, Android SDK (platform-tools, build-tools 35, platform 35), dan debug keystore yang diatur di Editor Settings → Export → Android.
```bash
godot --headless --export-debug "Android" export/yamanoze-line.apk
```
```bash
adb install -r export/yamanoze-line.apk
```

### Suara
Semua suara dibuat dari nol oleh script (butuh `numpy`, `scipy`, `ffmpeg`):
```bash
python3 tools/gen_audio.py
```

## Struktur
```
autoload/    GameState (profil, bahasa, progress), TiltInput (sensor + kalibrasi),
             Haptics (getar lembut), AudioManager, SceneRouter (transisi pintu kereta)
core/        UI (tema & komponen), DrawIcon (ikon vektor), MiniGameInfo
scenes/      boot, login (bahasa + profil), hub (kotak mini games), settings, credits
minigames/tsurikawa/
             Levels.gd (5 level), BalanceModel (fisika), TrainMotion (goyangan kereta),
             TsurikawaSim (aturan 1 perjalanan), TrackView (view rel di depan),
             TrainWorld (interior kereta 3D), TsurikawaGame (HUD & alur), LevelSelect
shared/art/  standar aset bersama (docs/ASSET_GUIDE.md): ArtStyle (warna, ukuran, material),
             StationProps (mesin tiket, loker, iklan backlit, jam, papan, bangku...),
             Passenger (orang 3D bersendi), MeshKit
minigames/tsurikawa/art/
             TrackPath (rute rel 3D dari kurva level),
             Scenery (rel, stasiun, gedung, rumah, sungai, tiang listrik)
minigames/kakekomi/
             KakekomiLevels (5 stasiun), KakekomiSim (aturan: lari, stamina, tabrakan, gerbang,
             pintu), KakekomiBot (pemain komputer untuk tes), KakekomiStation (stasiun 3D),
             KakekomiWorld (orang, kamera), KakekomiGame (HUD, kontrol satu jempol), LevelSelect
minigames/seat/
             SeatLevels (5 rute × 3 varian), SeatSim (aturan: cue, rival, rebutan kursi, penipu,
             penumpang prioritas, どうぞ), SeatBot (pemain komputer untuk tes), SeatWorld (gerbong
             3D cutaway, penumpang), SeatGame (HUD, tap kursi), LevelSelect
minigames/transfer/
             NorikaeNetwork (jalur, stasiun, transfer), NorikaeTimetable (jadwal + delay), NorikaeLevels
             (5 pagi × 3 varian), NorikaeSim (aturan: rencana, naik/turun, pengumuman, bintang),
             NorikaeSolver (rute tercepat), NorikaeBot (pemain komputer untuk tes), NorikaeMap (peta 路線図),
             NorikaeBoard (papan LED), NorikaeCars (乗車位置), NorikaeGame (HUD & alur), LevelSelect
translations/strings.csv   semua teks en + ja
tests/       run_tests.gd, smoke.gd, kk_tune.gd / seat_tune.gd / norikae_tune.gd (tabel tuning)
tools/       gen_audio.py, gen_textures.py (iklan, peta jalur, dinding, plafon, kain kursi, fasad, dll.)
```
