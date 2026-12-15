# yamanoze-line: Rencana Pengembangan

> Kumpulan mini games bertema kereta. Mini game pertama: **Tsurikawa!** (吊り革, pegangan tangan di kereta Jepang).
> Kamu berdiri di dalam kereta yang terus bergoyang. Miringkan HP untuk menjaga keseimbangan supaya tidak jatuh.

---

## 0. Ringkasan Keputusan

| Hal | Keputusan | Alasan |
|---|---|---|
| Engine | **Godot 4.3+**, bahasa **GDScript** | Gratis dan open source (MIT), export ke Android/iOS, punya akses sensor (`Input.get_gravity()` / `get_accelerometer()`), bisa dijalankan headless untuk CI dan testing otomatis |
| Renderer | **Mobile** (fallback ke **Compatibility** untuk HP low-end) | Performa di HP |
| Gaya visual | **3D low-poly** dengan kamera tetap dari belakang dan agak di atas pemain = "2.5D" | Aset CC0 3D low-poly sangat banyak, dan goyangan kereta jauh lebih meyakinkan dalam 3D asli |
| Orientasi layar | **Portrait** dikunci | Bisa dimainkan dengan **satu tangan**, seperti memegang HP sambil berdiri di kereta sungguhan. Tangan satunya bebas (pegangan tsurikawa 😄) |
| Bahasa | **日本語 + English**, dipilih saat login, bisa diganti di Settings | Sesuai tema Jepang, dan bisa dimainkan teman dari luar Jepang |
| Getaran | **Lembut** secara default (pendek + amplitudo rendah), bisa diatur | Getar keras terasa mengganggu dan bikin tangan goyang saat menjaga tilt |
| Platform awal | **Android** (APK/AAB), iOS menyusul | Testing dan rilis Android lebih murah dan cepat |
| Login | **Fase 1: profil lokal** (nickname + avatar, disimpan di HP). **Fase 2: Google Play Games / Firebase Auth** (opsional) | Login online butuh backend dan kebijakan privasi. Mulai dengan yang sederhana dulu, struktur kode tetap disiapkan |
| Aset | CC0 dulu (Kenney, Quaternius, Poly Haven), CC-BY kalau terpaksa (dengan kredit) | Aman untuk komersial |
| Suara | Disintesis sendiri (Python/sfxr), plus CC0 dari Freesound | Tidak ada masalah lisensi |

---

## 1. Struktur Aplikasi (Bundle Mini Games)

```
Boot/Splash ──► Login (pilih bahasa 日本語/English + profil lokal) ──► HUB: grid "kotak" mini games
                                            │
                                            ├─► [📦 Tsurikawa!] ──► Pilih Level (1–5) ──► Main ──► Hasil (⭐)
                                            ├─► [📦 ???  (terkunci)]
                                            └─► [⚙️ Settings]  [📜 Credits]
```

### 1.1 Layar Login & Pilihan Bahasa
```
┌───────────────────────┐
│     🚃 yamanoze-line     │
│                       │
│  言語 / Language       │
│ ┌─────────┐┌────────┐ │
│ │ 日本語  ││English │ │   ← tombol besar, yang dipilih menyala
│ └─────────┘└────────┘ │
│                       │
│  なまえ / Name         │
│ [ ____________ ]      │
│  Avatar: 🙂 🧑 👩 👔    │
│                       │
│   [ 乗車する / Board ]  │
└───────────────────────┘
```
- Default bahasa diambil dari bahasa HP (`OS.get_locale_language()`): `ja` → 日本語, selain itu → English. Pemain tetap bisa memilih.
- Saat tombol bahasa ditekan, **seluruh layar langsung berganti bahasa**, termasuk layar login itu sendiri.
- Pilihan disimpan di `user://save.cfg` dan bisa diganti kapan saja di **Settings**.
- Implementasi: sistem lokalisasi bawaan Godot (`TranslationServer` + file `translations/strings.csv` dengan kolom `keys,en,ja`). Semua teks di UI memakai key, misalnya `tr("HUB_TITLE")`, jadi tidak ada teks yang di-hardcode.
- Font: **M PLUS Rounded 1c / Noto Sans JP** sudah mencakup huruf Latin dan Jepang, jadi satu font untuk kedua bahasa.
- Nama stasiun ditampilkan sesuai bahasa: `渋谷` / `Shibuya`. Papan LED di kereta bergantian JP ⇄ EN seperti papan asli.
- Login online (Google, Fase 2) nanti ditaruh di layar yang sama sebagai tombol tambahan.

### 1.2 Layar HUB (menu mini games)
- Grid kotak **2 kolom, scroll vertikal** (portrait), yang tampil seperti **kotak kardus / loker stasiun**. Tiap kotak punya ikon, nama, dan jumlah bintang yang sudah didapat.
- Kotak mini game yang belum ada ditampilkan "terkunci" (gembok + "Coming soon"). Ini memberi kesan bundle-nya akan terus bertambah.
- Tema: papan LED stasiun (font dot-matrix), warna hijau limau jalur Yamanote **yang terinspirasi**, bukan logo atau livery resmi (lihat §8 Legal).
- Data-driven: tiap mini game didaftarkan lewat file `MiniGameInfo.tres`, jadi menambah mini game baru tidak perlu mengubah kode HUB.

- Semua tombol penting ada di **2/3 bawah layar**, supaya terjangkau jempol saat memegang HP dengan satu tangan.

### 1.3 Struktur folder proyek Godot
```
yamanoze-line/
├── project.godot
├── autoload/
│   ├── GameState.gd        # profil, progress, bintang → user://save.cfg
│   ├── SceneRouter.gd      # pindah scene + transisi (efek pintu kereta menutup)
│   ├── AudioManager.gd     # BGM/SFX bus, volume
│   ├── Settings.gd         # bahasa, sensitivitas tilt, invert, kalibrasi, level getar
│   ├── Haptics.gd          # getaran lembut terpusat (amplitudo, batas frekuensi)
│   └── TiltInput.gd        # baca sensor + filter + kalibrasi + fallback keyboard/touch
├── translations/
│   └── strings.csv         # keys,en,ja → di-import Godot jadi .translation
├── core/
│   ├── MiniGameInfo.gd     # Resource: id, judul, ikon, scene, locked
│   └── ui/                 # tombol, panel, font, theme.tres
├── scenes/
│   ├── boot/  login/  hub/  settings/  credits/
├── minigames/
│   └── tsurikawa/
│       ├── TsurikawaGame.tscn / .gd     # game loop
│       ├── BalanceModel.gd              # fisika keseimbangan (murni matematika, bisa di-unit-test)
│       ├── TrainMotion.gd               # generator goyangan kereta
│       ├── levels/level_01..05.tres     # LevelData resource
│       ├── train_interior.tscn          # gerbong 3D
│       └── passenger.tscn               # karakter pemain + NPC
├── assets/
│   ├── models/ textures/ fonts/ audio/sfx audio/bgm
│   └── LICENSES.md          # daftar SEMUA aset + sumber + lisensi
├── tools/                   # script Python: generate suara, ikon, dsb
├── tests/                   # GUT (Godot Unit Test)
└── .github/workflows/       # CI: test + export APK otomatis
```

---

## 2. Mini Game #1: **Tsurikawa!** (Desain Detail)

### 2.1 Layout Layar Portrait (satu tangan)
```
┌─────────────────────────┐
│ ▓▓ VIEW REL DI DEPAN ▓▓ │  ← ±25% atas: rel dari kaca depan kabin masinis
│   ╲    ↱ tikungan     ╱  │     (si orang menghadap ke arah ini)
│    ╲  ═╪═ sambungan  ╱   │
│ ─────────────────────── │
│ [LED] 次は 駒沢大学 / Next│  ← papan LED tipis + progress rute
│                         │
│   ▯ ▯  tsurikawa  ▯ ▯   │
│ ║                     ║ │  ← ±55% tengah: punggung si orang,
│ ║        (o)          ║ │     lorong gerbong, kursi kiri-kanan
│ ║        /|\          ║ │
│ ║        / \          ║ │
│ ─────────────────────── │
│ [ meter seimbang ◀━●━▶ ] │  ← ±20% bawah: HUD + area jempol
│ [ ✋ TAHAN = pegangan  ]  │     (tahan untuk tsurikawa, ⏸ pause)
└─────────────────────────┘
```
- Semua yang perlu disentuh ada di **bawah**, dalam jangkauan jempol tangan yang memegang HP.
- Meter keseimbangan horizontal di bawah: titik ● bergeser sesuai θ, dan menjadi merah saat masuk zona bahaya.

### 2.2 View Rel di Depan (antisipasi arah kereta)
Si orang **menghadap ke depan kereta**. Di ujung atas layar terlihat **kaca depan kabin masinis** yang memperlihatkan **rel di depan**, jadi pemain tahu kereta akan bergerak ke mana.
- **Apa yang terlihat:** dua batang rel yang memanjang ke kejauhan dan **melengkung sebelum tikungan**, garis sambungan rel (= hentakan "katan-koton"), lampu sinyal, peron stasiun yang mendekat (= akan ngerem), dan kereta ekspres dari arah berlawanan.
- **Jujur terhadap gameplay:** rel digambar dari **timeline event level yang sama** (`LevelData.events`). Tikungan yang terlihat di rel = tikungan yang benar-benar akan mendorong pemain. Waktu lihat-duluan ±2–3 detik di level awal, makin pendek di level sulit (Level 5: ±1.2 detik).
- **Event yang tidak terlihat di rel** (penumpang menyenggol, rem darurat) tetap jadi kejutan, tapi diberi isyarat kecil (NPC menoleh / sinyal merah tiba-tiba) supaya terasa adil.
- **Implementasi:** `SubViewport` kedua dengan kamera rendah di depan kereta. Rel dibangun dari `Path3D` + `CSGPolygon3D`/mesh yang di-generate dari kurva, dan tanah/tiang listrik di-scroll. Hasilnya ditempel sebagai tekstur di "kaca depan" bagian atas layar. Untuk HP low-end, ada alternatif 2D (rel digambar dengan `Line2D` berperspektif) yang jauh lebih ringan.
- Visualnya dibungkus bingkai kabin masinis (kaca, wiper, sedikit pantulan), jadi terasa bagian dari kereta, bukan UI tempelan.

### 2.3 Kamera & Visual (2.5D)
- Kamera 3D **di belakang-atas** karakter (±1.4 m di belakang, ±0.8 m di atas kepala, menunduk ±20°). Karena layar portrait (tinggi), sudut menunduk sedikit lebih curam supaya badan si orang dari kepala sampai kaki muat. Pemain melihat punggung si "salaryman", lorong gerbong yang memanjang ke depan, kursi panjang di kiri-kanan, tiang, dan pegangan tangan (tsurikawa) yang berayun.
- Jendela samping: pemandangan luar dibuat dari **plane bertekstur yang di-scroll** (parallax 2–3 lapis: tiang listrik, gedung, langit). Lebih murah daripada membuat kota 3D sungguhan.
- **Seluruh gerbong** dirotasi/digeser sedikit (roll ±2–4°, offset lateral) dan **kamera ikut gerbong** dengan sedikit lag. Hasilnya dunia terasa "bergoyang".
- **Tsurikawa yang bergelantungan** dianimasikan sebagai pendulum kecil. Ini petunjuk visual yang sangat jelas ke arah mana kereta akan mendorong. Ini juga kunci keterbacaan game.
- Karakter memiringkan badan memakai rotasi tulang pinggang/tulang belakang (atau rotasi seluruh model di sekitar titik kaki kalau model tidak punya rig).

### 2.4 Inti Gameplay: Model Keseimbangan
Si orang punya **keseimbangan sendiri**: kalau tidak ada tikungan atau guncangan, dia goyang sedikit lalu kembali tegak sendiri (dia tidak sedang mabuk 😄). Tapi kekuatan kakinya **terbatas**. Tikungan, senggolan, rem, atau kereta lewat bisa lebih kuat dari kakinya, dan saat itulah pemain membantu dengan memiringkan HP.

```
θ   = sudut miring badan (0 = tegak),  ω = kecepatan sudut
a_k = dorongan kereta (goyangan, tikungan, sambungan rel, ...)
u   = input pemain dari kemiringan HP (−1..1)

α = G·sin(θ)            # gravitasi: makin miring makin ditarik jatuh
  − M·tanh(θ / W)       # KESEIMBANGAN SENDIRI: kaki menarik kembali tegak, maksimal sebesar M
  − D·ω                 # redaman
  + K·u                 # bantuan pemain
  + C·a_k               # dorongan kereta
  + noise(t)·S          # goyangan kecil badan

|θ| > θ_jatuh  →  JATUH
|θ| > 0.7·θ_jatuh → zona bahaya (vignette merah, detak jantung, getar lembut)
```
Nilai awal: `G≈1.0–1.45, M≈1.6–1.8, W=0.12, D=2.6, K=6, θ_jatuh 45°→39°` (Lv1→Lv5), semuanya di `Levels.gd`.

**Mengapa pakai model sendiri, bukan RigidBody?** Hasilnya deterministik, mudah di-tuning, bisa di-unit-test, dan tidak ada "ragdoll chaos" saat sedang bermain. Animasi jatuh hanya dipakai **setelah** pemain gagal.

**Test yang menjaga ini:** tanpa event (hanya goyangan biasa + sambungan rel), dia harus selalu selamat sendiri di semua level. Bot "santai" (reaksi 0,4 detik, tangan goyang, tidak pakai pegangan) harus bisa menang Lv1–3.

### 2.5 Input Sensor (TiltInput.gd)
1. Baca `Input.get_gravity()` (Android/iOS). Untuk **portrait**, kiri-kanan (roll) = `atan2(g.x, −g.z)` dan maju-mundur (pitch, Level 4+) = `atan2(g.y, −g.z)`. Sumbunya akan diverifikasi di HP asli.
   - Gerakan satu tangan: cukup **memutar pergelangan** sedikit. Target: miring penuh = ±25° saja, supaya tidak pegal dan layar tetap terbaca.
2. **Kalibrasi**: hitung rata-rata 1 detik di layar "Siap?". Posisi HP saat itu menjadi titik netral, jadi pemain bisa main sambil rebahan.
3. **Low-pass filter** (`lerp` 0.15–0.25 per frame) untuk menghilangkan getaran tangan.
4. **Deadzone** ±2° dan **kurva respons** (sedikit eksponensial) supaya kontrol terasa halus di tengah dan kuat di pinggir.
5. Settings: sensitivitas (0.5×–2×), invert, tombol kalibrasi ulang.
6. **Fallback**: keyboard (←/→, A/D) untuk testing di PC, dan **mode sentuh** (geser jari / tombol kiri-kanan) untuk HP tanpa gyro/aksel atau untuk aksesibilitas.

### 2.6 Mekanik Tambahan (supaya tidak monoton)
| Mekanik | Deskripsi | Mulai Level |
|---|---|---|
| **Goyangan dasar** | Gabungan 2–3 gelombang sinus + noise | 1 |
| **Sambungan rel "katan-koton"** | Hentakan kecil berirama (ada suaranya, jadi bisa diantisipasi lewat suara!) | 1 |
| **Tikungan** | Dorongan lateral panjang. **Terlihat lebih dulu di view rel depan** (rel melengkung), plus ikon ↰/↱ di papan LED | 2 |
| **Tsurikawa (pegangan)** | Tahan jempol di tombol bawah layar = berpegangan. Badan jauh lebih stabil, tapi **stamina** terkuras. Lepas = stamina pulih | 2 |
| **Penumpang dorong** | NPC menyenggol dari samping (impuls mendadak) | 3 |
| **Berangkat / ngerem** | Sumbu maju-mundur (pitch) aktif: miringkan HP ke depan/belakang | 4 |
| **Kereta ekspres lewat** | Hembusan angin + goyang keras | 4 |
| **Rem darurat (緊急停止)** | Event besar di akhir level 5, peringatan 2 detik | 5 |

### 2.7 Alur Satu Level
1. Layar intro: papan LED **"渋谷 → 池尻大橋  各駅停車"** + tujuan level.
2. Kalibrasi tilt (1 detik) → "出発進行!" (berangkat!)
3. Main selama durasi tertentu. Progress bar berbentuk **peta jalur** dengan ikon kereta bergerak ke stasiun berikutnya.
4. Sampai stasiun: kereta mengerem pelan (masih harus seimbang!), lalu pintu terbuka → **CLEAR**.
5. Hasil: bintang, skor stabilitas, tombol ulang / lanjut.

**Skor & Bintang**
- ⭐ Sampai tanpa jatuh
- ⭐⭐ + rata-rata stabilitas ≥ 70% (stabilitas = 1 − |θ|/θ_jatuh)
- ⭐⭐⭐ + tidak pernah masuk zona bahaya **atau** stamina pegangan tidak pernah habis

**Saat Jatuh**: slow-motion 0.3 detik, karakter jatuh (animasi atau ragdoll sederhana), NPC kaget, teks "すみません!" muncul, tombol Retry.

### 2.8 Lima Level Awal (rute di jalur lingkar Yamanote)
Nama stasiun adalah nama tempat umum, jadi boleh dipakai. Logo dan livery resmi **tidak** dipakai.

| Lv | Rute | Durasi | Jenis | Yang baru | θ_jatuh | Kesulitan |
|---|---|---|---|---|---|---|
| 1 | Shibuya → Harajuku | 40 dtk | Putar dalam | Tutorial: goyangan dasar, sambungan rel, **cara membaca view rel depan**. Teks panduan "Miringkan HP!" | 40° | ★☆☆☆☆ |
| 2 | Takadanobaba → Mejiro | 55 dtk | Putar dalam (内回り) | Tikungan (terlihat di rel depan) + peringatan LED, **pegangan tsurikawa** | 37° | ★★☆☆☆ |
| 3 | Akihabara → Kanda | 65 dtk | Putar dalam | Di atas **jembatan Sungai Kanda** (pemandangan cantik!), angin samping, penumpang menyenggol | 35° | ★★★☆☆ |
| 4 | Ikebukuro → Otsuka | 80 dtk | **Putar luar (外回り)** | Sumbu **maju-mundur** aktif (akselerasi/rem), kereta lain lewat | 33° | ★★★★☆ |
| 5 | Shinagawa → Shibuya, **jam sibuk pagi** | 100 dtk | Layanan jam sibuk | Semua mekanik, gerbong penuh, **rem darurat**. "Perjalanan ke kantor" | 30° | ★★★★★ |

Setiap level = 1 file `LevelData.tres`:
```gdscript
class_name LevelData extends Resource
@export var title: String
@export var from_station: String
@export var to_station: String
@export var duration: float
@export var fall_angle_deg: float
@export var sway_waves: Array[Vector3]   # (amplitude, frequency, phase)
@export var noise_strength: float
@export var pitch_enabled: bool
@export var strap_enabled: bool
@export var track_preview_sec: float     # berapa detik ke depan rel terlihat (3.0 → 1.2)
@export var events: Array[TrainEvent]    # time, type(CURVE/PUSH/BRAKE/EXPRESS/EMERGENCY), strength, duration
@export var bgm: AudioStream
```

### 2.9 Juice (yang bikin game ini terasa enak)
- **Getaran lembut** lewat `Haptics.gd` (semua getaran wajib lewat sini):
  - Pakai `Input.vibrate_handheld(durasi_ms, amplitudo)` (amplitudo 0..1 didukung Godot 4.3+ di Android 8+).
  - Default **Lembut**: sambungan rel 12 ms @ 0.15, zona bahaya 20 ms @ 0.25 (pulsa pelan seperti detak jantung), jatuh 40 ms @ 0.35. **Tidak pernah** di atas 0.4 atau lebih dari 60 ms.
  - Dibatasi maksimal **1 getaran per 300 ms**, supaya tidak "berdengung" dan tidak mengganggu tangan yang sedang menjaga tilt.
  - HP tanpa kontrol amplitudo (Android lama / iOS): durasi diperpendek lagi (≤ 10 ms) supaya tetap terasa halus.
  - Settings: **Mati / Lembut (default) / Normal**. Ada tombol "coba getar" untuk merasakan sebelum memilih.
- Screen shake kecil, vignette merah, suara detak jantung saat hampir jatuh
- Pengumuman stasiun ala Jepang (teks JP/EN sesuai bahasa + chime buatan sendiri)
- Pemandangan luar yang berubah per level: kota, sungai, perumahan, pagi hari

---

## 3. Aset Visual (Open Source)

| Kebutuhan | Sumber | Lisensi |
|---|---|---|
| Karakter low-poly + animasi (idle, berdiri, jatuh) | **Quaternius**: Ultimate Animated Characters / Modular Men | CC0 |
| Karakter alternatif / NPC | **Kenney**: Mini Characters / Animated Characters | CC0 |
| Interior kereta (kursi, tiang, pegangan, jendela, kabin masinis + rel) | **Dibuat sendiri** di Blender dari primitif (mudah, bisa di-script Python oleh Claude). Kenney Train Kit untuk bagian luar | CC0 / milik sendiri |
| Gedung & kota untuk pemandangan | Kenney City Kit, Quaternius buildings | CC0 |
| Tekstur (lantai, logam, kain kursi), HDRI langit | **Poly Haven**, ambientCG | CC0 |
| UI (tombol, panel, ikon) | Kenney UI Pack, Kenney Game Icons | CC0 |
| Font Jepang + Latin | **M PLUS Rounded 1c**, **Noto Sans JP**, **DotGothic16** (papan LED) dari Google Fonts | SIL OFL |
| Ikon aplikasi & ikon kotak mini game | Dibuat sendiri (SVG oleh Claude) | Milik sendiri |

> ⚠️ **Jangan** pakai Mixamo (gratis tapi bukan open source; lisensinya milik Adobe) atau model dari Sketchfab tanpa mengecek lisensinya. Setiap aset yang masuk **wajib** dicatat di `assets/LICENSES.md`.

## 4. Suara (Open Source / Buatan Sendiri)

| Suara | Cara |
|---|---|
| Ambience kereta (dengung motor, angin) | Disintesis: brown noise + filter + LFO (Python/numpy → .ogg) |
| "Katan-koton" sambungan rel | Disintesis: impuls + resonansi logam, atau Freesound CC0 |
| Chime pintu & chime stasiun | **Dikomposisi sendiri** (melodi pendek 2–4 detik). Melodi stasiun asli Jepang punya hak cipta, jadi jangan disalin |
| UI klik, bintang, jatuh, "whoosh" | **jsfxr / sfxr** (generator retro), Kenney Interface Sounds (CC0) |
| Detak jantung (zona bahaya) | Disintesis (sine + envelope) |
| BGM menu & hasil | Dikomposisi di **LMMS** atau **BeepBox**, atau CC0 dari OpenGameArt |
| Pengumuman suara (opsional) | Teks saja dulu. Kalau mau suara: rekam sendiri, atau VOICEVOX (gratis, **wajib kredit** sesuai syarat karakter) |

Format: **.ogg** (Vorbis) untuk BGM dan ambience loop, **.wav** pendek untuk SFX.

---

## 5. Roadmap / Milestone

| # | Milestone | Isi | Hasil yang bisa dicek |
|---|---|---|---|
| **M0** | Setup | Proyek Godot, struktur folder, autoload, GUT test, GitHub Actions (test + export APK debug) | APK kosong ter-build otomatis di setiap push |
| **M1** | Kerangka App | Boot → Login (pilih bahasa 日本語/English + profil lokal) → HUB grid kotak (portrait) → masuk mini game placeholder → kembali. Save/load progress, sistem terjemahan, `Haptics` lembut | Bisa navigasi semua layar di HP dalam 2 bahasa |
| **M2** | **Prototipe Keseimbangan** (paling penting!) | `BalanceModel` + `TrainMotion` + `TiltInput`, visual "grey box" (kotak + garis) **termasuk view rel depan versi 2D sederhana**, debug overlay angka θ/input | **Kamu tes di HP**: apakah seru? Tuning konstanta |
| **M3** | Dunia 2.5D | Gerbong 3D, karakter, kamera, tsurikawa berayun, jendela parallax, **view rel depan 3D** di kaca kabin masinis | Terlihat seperti game sungguhan |
| **M4** | Sistem Level | `LevelData`, 5 level, event (tikungan/dorong/rem), pegangan + stamina, layar intro/hasil/bintang, buka level berikutnya | 5 level bisa dimainkan sampai tamat |
| **M5** | Audio & Juice | Semua suara, BGM, getar, shake, slow-mo jatuh, pengumuman stasiun | Terasa "hidup" |
| **M6** | Polish & Rilis Uji | Settings (bahasa, sensitivitas, kalibrasi, volume, level getar), cek semua teks JP/EN, credits & lisensi, ikon app, optimasi performa, AAB untuk Google Play **Internal Testing** | Teman bisa install dari Play Store (internal) |
| M7+ | Berikutnya | Login online (opsional), mini game #2, leaderboard | — |

**Prinsip:** M2 harus dibuat **seru dulu dalam bentuk kotak-kotak abu-abu** sebelum menghabiskan waktu untuk grafis. Kalau balancing-nya tidak enak, grafis secantik apa pun tidak akan menolong.

### Pembagian Peran
| Tugas | Claude | Kamu |
|---|---|---|
| Menulis semua kode GDScript, scene, resource | ✅ | review |
| Unit test fisika & logika level | ✅ | — |
| Generate suara (Python), ikon (SVG), model interior (Blender script) | ✅ | kasih feedback rasa/estetika |
| Download & integrasi aset CC0 + catat lisensi | ✅ | — |
| Build APK via CI | ✅ | — |
| **Tes sensor tilt di HP asli & tuning rasa** | ❌ (tidak bisa memegang HP) | ✅ **sangat penting** |
| Akun Google Play Console, keystore rilis | — | ✅ |

---

## 6. Tools yang Dibutuhkan (mohon disiapkan 🙏)

### 6.A Di environment cloud Claude (session ini)
Agar Claude bisa build, test, dan export sendiri:

| Tool | Untuk apa | Catatan setup |
|---|---|---|
| **Godot 4.3+ (Linux, headless)** + **export templates** | Import proyek, jalankan test, export APK | Unduh dari GitHub releases godotengine. Butuh akses host `github.com` dan `objects.githubusercontent.com` |
| **OpenJDK 17** + **Android SDK** (cmdline-tools, platform-tools, build-tools 34, platform android-34) | Export APK/AAB | Butuh host `dl.google.com` |
| **Blender 4.x** (headless) | Membuat interior kereta lewat Python, konversi model ke .glb | apt / download blender.org |
| **Python 3 + numpy + scipy + soundfile** | Sintesis semua efek suara dan ambience | pip (biasanya sudah diizinkan) |
| **ffmpeg**, **sox** | Konversi ke .ogg, normalisasi volume | apt |
| **ImageMagick / Inkscape (CLI)** | SVG → PNG untuk ikon app & ikon kotak | apt |
| **GUT** (Godot Unit Test) addon | Unit test GDScript | Dari Asset Library / GitHub |
| Akses download aset | Kenney, Quaternius, Poly Haven, ambientCG, Google Fonts | Host: `kenney.nl`, `quaternius.com`, `polyhaven.com`, `ambientcg.com`, `fonts.google.com`, `github.com` |
| (opsional) **API key Freesound** | Mengambil SFX CC0 | Bisa lewat form kredensial yang aman, **jangan** tempel di chat |

> Tip: semua ini bisa disimpan sebagai **setup script environment**, jadi setiap sesi baru langsung siap. Claude bisa menyusunnya setelah kamu setuju.

### 6.B Di sisi kamu (PC & HP)
| Tool | Untuk apa |
|---|---|
| **HP Android** dengan accelerometer, **USB debugging** aktif | Wajib, untuk tes rasa tilt |
| **Godot 4.3+ Editor** di PC/Mac | Membuka proyek, melihat scene, one-click deploy ke HP |
| **Android SDK Platform-Tools (adb)** | Install APK dan lihat log (`adb logcat`) |
| **Git** + clone repo ini | Sinkron dengan kode Claude |
| (opsional) **Claude Desktop + Remote Control** | Supaya Claude bisa langsung `adb install` ke HP yang terhubung ke PC-mu dan membaca log |
| (opsional) **Godot MCP server** (komunitas) di Claude Desktop | Claude bisa menjalankan editor/scene di PC-mu. Belum wajib |
| **Akun Google Play Console** (US$25 sekali bayar) | Di M6, untuk rilis internal testing |
| (nanti) Mac + Xcode + Apple Developer (US$99/tahun) | Kalau mau iOS |
| (nanti) Proyek Firebase | Kalau mau login online |

---

## 7. Testing & Kualitas
- **Unit test** (GUT): `BalanceModel` (tanpa input harus jatuh; dengan input ideal harus bertahan), `TrainMotion` (deterministik dengan seed), parser level, save/load.
- **Test konsistensi view rel**: setiap tikungan/sambungan di `LevelData.events` harus muncul di view rel depan tepat `track_preview_sec` sebelum dorongannya terjadi.
- **Test terjemahan**: setiap key di `strings.csv` wajib punya teks `en` dan `ja` (CI gagal kalau ada yang kosong).
- **Test getaran**: tidak ada pemanggilan getar di luar `Haptics.gd`, dan amplitudo/durasi tidak melebihi batas lembut.
- **Bot test otomatis**: "pemain AI" PD-controller memainkan tiap level secara headless di CI. Level harus **bisa dimenangkan** oleh bot yang bagus, dan **kalah** oleh bot yang diam saja. Ini menjaga tingkat kesulitan tetap masuk akal.
- **Playtest manual** (kamu): checklist per level: seru? terlalu sulit? mual? 😅
- Target performa: 60 FPS di HP Android kelas menengah, ukuran APK < 80 MB.

## 8. Legal & Penamaan
- "Yamanote Line" adalah nama jalur milik JR East. Nama **yamanoze-line** sebagai plesetan cukup aman untuk proyek pribadi, tapi **jangan** pakai logo JR East, desain livery yang identik, atau desain kereta resmi. Pakai desain kereta **orisinal yang terinspirasi**. Sebelum rilis komersial, pertimbangkan cek merek dagang.
- Nama stasiun (nama tempat) aman dipakai.
- Semua aset dan suara tercatat di `assets/LICENSES.md` dan tampil di layar **Credits**.
- Kebijakan privasi sederhana diperlukan di Play Store (bahkan untuk profil lokal). Claude bisa menyiapkan draft-nya.

## 9. Pertanyaan Terbuka (jawab kapan saja)
1. **Login**: profil lokal dulu sudah cukup? Atau langsung mau Google login?
2. **Karakter**: salaryman berjas (sesuai kisahmu ke kantor 👔)? Mau bisa ganti kostum?
3. **Bahasa**: 日本語 + English sudah ditetapkan. Perlu bahasa Indonesia juga nanti?
4. **HP tes**: merek/model apa? (untuk mengecek orientasi sensor dan performa)
5. **Monetisasi**: gratis tanpa iklan, atau nanti ada iklan / IAP?

---

## 10. Langkah Berikutnya (sesi depan)
1. Kamu siapkan tools di §6.A (atau izinkan Claude mengusulkan setup environment).
2. Claude mengerjakan **M0 + M1**: proyek Godot, HUB kotak-kotak, profil lokal, CI APK.
3. Claude mengerjakan **M2**: prototipe keseimbangan grey-box, lalu kirim APK.
4. **Kamu tes di HP** → feedback → tuning → lanjut ke grafis 3D.

---

## 11. Status Implementasi (update terakhir)

| Milestone | Status | Catatan |
|---|---|---|
| M0 Setup | ✅ | Godot 4.6.2, struktur folder, test headless, GitHub Actions (`.github/workflows/tests.yml`), preset export Android |
| M1 Kerangka App | ✅ | Boot → Login (日本語/English + nama + avatar) → HUB kotak 2 kolom → Settings/Credits. Save di `user://save.cfg` |
| M2 Prototipe Keseimbangan | ✅ | `BalanceModel` + `TrainMotion` + `TsurikawaSim` + `TiltInput`, di-tuning dengan bot |
| M3 Dunia 2.5D | ✅ (versi 1) | Gerbong 3D dari primitif, stick man, tsurikawa berayun, pemandangan bergerak, **view rel depan versi 2D** di kaca kabin masinis |
| M4 Sistem Level | ✅ | 5 level, event (tikungan, angin, senggolan, ekspres, rem, rem darurat), pegangan + stamina, bintang, unlock |
| M5 Audio & Juice | ✅ (versi 1) | 14 suara disintesis sendiri, getar lembut, vignette merah, slow-mo saat jatuh, papan LED JP⇄EN |
| M6 Polish & Rilis | ⏳ | APK debug sudah bisa dibuat. Berikutnya: **tes rasa di HP asli**, ikon launcher PNG, keystore rilis, AAB |

**Penyesuaian dari rencana:**
- Level didefinisikan di `Levels.gd` (kode), bukan file `.tres`, supaya lebih mudah di-tuning dan dibaca.
- Test memakai runner sendiri (`tests/run_tests.gd`), bukan addon GUT, supaya tidak ada dependensi tambahan.
- Bintang ke-3 = "tidak pernah masuk zona bahaya" (lebih jelas untuk pemain).

**Hasil bot (5 seed per level), setelah revisi "punya keseimbangan sendiri":**
pemain bagus, sedang, dan asal-asalan menang di semua level; pemain santai (reaksi lambat + tangan goyang + tanpa pegangan) menang 5/5 di Lv1–4 dan 2/5 di Lv5; pemain diam selalu jatuh (harus ikut membantu di tikungan).

**Perlu dicek di HP asli:**
1. Arah tilt: kalau miring kanan malah membuat badan ke kiri, aktifkan **Settings → Invert left/right** (lalu kabari supaya default-nya diganti).
2. Sensitivitas dan sudut ±25° untuk miring penuh: apakah nyaman dengan satu tangan?
3. Getaran mode "Soft": apakah masih terasa, atau terlalu lemah?
4. Tingkat kesulitan Lv3–Lv5.
