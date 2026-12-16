# Mini Game #3: **Seat Hunter!** (席取り): Rencana Detail

> Kamu berdiri di depan deretan 7 kursi panjang (7人掛け). Amati penumpang yang duduk: siapa yang **turun di stasiun berikutnya**?
> Simpan HP, pakai jaket, lirik papan LCD, angkat tas... Pindah ke depan orang yang tepat sebelum pintu terbuka.
> Tebakan benar → kamu duduk 😌. Salah → kursinya diambil orang lain 😭.

Status: **RENCANA (S0)**. Belum ada kode. Semua angka di bawah adalah nilai awal yang nanti di-tuning dengan bot, sama seperti Tsurikawa dan Kakekomi.

---

## 0. Ringkasan Keputusan

| Hal | Keputusan | Alasan |
|---|---|---|
| Genre | **Observasi + deduksi** dengan tekanan waktu (real-time, bukan giliran) | Berbeda dari game #1 (refleks tilt) dan #2 (runner). Inti permainannya "membaca orang" |
| Kamera | 3D, pemain berdiri di lorong menghadap bangku. Kamera dari belakang bahu dan sedikit di atas, jadi ke-7 penumpang terlihat dari depan, dengan jendela dan pemandangan di belakang mereka | Wajah, tangan, dan tas penumpang harus jelas terlihat. Aset interior dari `TrainWorld` dipakai ulang |
| Kontrol | **Tap satu jempol**: tap posisi kursi = jalan ke depan kursi itu. Tombol kontekstual 「どうぞ」 untuk memberikan kursi | Sesuai ide. Satu tangan, portrait |
| Unit gerak | 7 posisi diskrit (satu per kursi) + 2 posisi pintu di ujung | Mudah dibaca, mudah diuji, tanpa physics |
| Gagal | **Tidak ada mati.** Kursi diambil orang = kesempatan hilang, lanjut ke stasiun berikutnya. Sampai tujuan tetap berdiri = gagal ("立ちっぱなし…") | Ramah dan lucu. Satu level berisi beberapa kesempatan |
| Sopan santun | Lansia / ibu hamil / orang cedera → **berikan kursi** = bintang Sopan 🙇 | Tema "commuter yang baik", sama dengan game #2 |
| Aset | Dipakai ulang: interior gerbong (`TrainWorld` → di-extract ke `shared/art/CarInterior.gd`), `Passenger`, `Scenery` di luar jendela, papan LCD, suara bel dan pintu | Hemat waktu, visual konsisten |
| Level | 5 perjalanan multi-stasiun di jalur lingkar Yamanote | Sama dengan game #1 dan #2 |
| Slot HUB | Mengganti kotak terkunci `seat` (sudah disiapkan di `GameState._register_minigames`) | Slot memang sudah ada dengan id `seat` |

---

## 1. Layout Layar Portrait (satu tangan)

```
┌───────────────────────────┐
│ 次は 恵比寿 / Next: Ebisu  │  ← LCD strip (gaya LCD pintu kereta), bergantian JP ⇄ EN
│ ●─●─◉─○─○─◎  🪑 0/1       │  ← progress stasiun (◉ = sekarang, ◎ = tujuanmu)
├───────────────────────────┤
│  [jendela + pemandangan]  │
│  ┌──┬──┬──┬──┬──┬──┬──┐   │  ← bangku 7 kursi + penumpang (view 3D)
│  │🧑│👩│🧓│👨│🧑│👩│🧔│   │     penumpang menghadap kamera
│  └──┴──┴──┴──┴──┴──┴──┘   │
│   ▲           🧍(rival)   │  ← posisi berdiri: pemain (▲ ditandai), rival terlihat
│  (kamu)                   │
├───────────────────────────┤
│ ① ② ③ ④ ⑤ ⑥ ⑦  [どうぞ]  │  ← zona jempol: 7 "tap pad" sejajar kursi (sepertiga bawah)
│                     ⏸     │     tap juga bisa langsung di penumpang / lantai
└───────────────────────────┘
```

- **Tap pad** di bawah sejajar dengan kursi, jadi jempol tidak perlu menjangkau ke tengah layar. Tap langsung pada penumpang 3D juga diterima (raycast ke kolom kursi).
- Tombol 「どうぞ / Offer seat」 hanya muncul saat kamu duduk **dan** ada penumpang prioritas di dekatmu.
- Tutorial Lv1: tangan ghost menunjuk penumpang yang memberi tanda pertama, plus balon ikon kecil di atas kepala (lihat §3.3).

---

## 2. Kontrol

| Aksi | Touch | Keyboard (PC/test) | Catatan |
|---|---|---|---|
| Pindah ke depan kursi N | Tap pad N / tap penumpang | `1`–`7`, atau `A`/`D` geser satu kursi | Jalan **0.45 dtk per kursi** (lebih lambat saat penuh, lihat §3.4) |
| Berikan kursi | Tombol 「どうぞ」 | `Spasi` | Hanya saat duduk dan ada penumpang prioritas |
| Jeda | ⏸ | `Esc` | |

- Tap kedua di tujuan yang sama tidak berpengaruh (tidak ada double-move tanpa sengaja).
- Pindah bisa dibatalkan di tengah jalan dengan tap tujuan lain. Pemain berbalik dari posisi saat itu.
- Saat **pintu terbuka** (fase rebutan) pemain tetap boleh bergerak, tapi pindah lebih dari 1 kursi biasanya sudah terlambat. Itulah inti "harus menebak sebelum pintu terbuka".

---

## 3. Inti Gameplay

### 3.1 Siklus satu stasiun
```
JALAN (10–16 dtk)  → tanda-tanda muncul, pemain mengamati dan pindah posisi
 → PENGUMUMAN 「まもなく○○」 (T-6 dtk): LCD berganti, tanda terakhir yang paling jelas
 → MENGEREM (2 dtk): goyangan kecil, semua yang berdiri bergoyang
 → PINTU TERBUKA (3 dtk): yang turun berdiri → kursi kosong → RESOLUSI REBUTAN
 → NAIK: penumpang baru masuk dari pintu ujung (bisa jadi rival / penumpang prioritas)
 → PINTU TERTUTUP → JALAN lagi ke stasiun berikutnya
```

### 3.2 Aturan rebutan kursi (resolusi)
Saat penumpang turun berdiri, kursinya kosong setelah **0.6 dtk** (dia melangkah keluar). Pada saat itu:
1. Siapa pun yang berdiri **tepat di depan** kursi itu (jarak 0) mendapatkannya. Kalau pemain dan rival sama-sama jarak 0, yang **lebih dulu sampai** di posisi itu menang.
2. Kalau tidak ada yang berjarak 0: orang berjarak **≤ 1 kursi** yang mulai bergerak paling cepat (rival punya waktu reaksi sendiri, lihat §3.5). Pemain di jarak 1 hanya menang kalau langsung tap dan tidak ada rival yang lebih dekat.
3. Kursi di **ujung bangku** (端の席, paling diincar) juga bisa diambil penumpang yang **baru naik** dari pintu sebelahnya.
4. Kalau tidak ada yang mengambil dalam 1.5 dtk, kursi tetap kosong, dan pemain boleh berjalan ke sana kapan saja (jarang terjadi, hadiah kecil di Lv1).

Kesempatan yang hilang tidak menggagalkan level. Kamu lanjut ke stasiun berikutnya.

### 3.3 Tanda-tanda (cue) mau turun
Setiap penumpang yang duduk punya skrip: `turun_di` (stasiun ke-k, atau "tidak turun") dan daftar cue dengan waktu relatif terhadap pintu terbuka.

| Cue | Animasi | Lead time default | Kekuatan |
|---|---|---|---|
| 📱 Menyimpan HP | Tangan dari pose `phone` → masuk saku/tas, HP disembunyikan | T-14 dtk | sedang |
| 🧥 Memakai jaket | Jaket di pangkuan → lengan masuk, jaket menutup badan | T-12 dtk | kuat |
| 📺 Melihat LCD | Kepala menoleh dan mendongak ke LCD di atas pintu, 1–2 detik | T-10 dtk (berulang) | lemah |
| 👜 Mengangkat tas | Tas dari lantai/samping → dipeluk di pangkuan, tangan di tali | T-7 dtk | kuat |
| 🎧 Melepas earphone | Tangan ke telinga, earphone masuk kotak | T-9 dtk | sedang |
| 📖 Menutup buku | Pose `read` → buku ditutup dan disimpan | T-11 dtk | sedang |
| 🪟 Melirik keluar jendela | Kepala menoleh ke belakang (papan nama stasiun) | T-4 dtk | lemah |
| 😴 Bangun mendadak | Pose `sleep` → kaget 「はっ!」 → langsung berdiri | T-1.5 dtk | sangat terlambat |
| 🧍 Berdiri | Seated → standing (transisi 0.5 dtk) | T+0.0 | pasti |

**Kekuatan cue** = seberapa jelas animasinya (amplitudo, durasi, dan apakah ada balon ikon). Ini tuas kesulitan utama:
- **Lv1**: balon ikon besar di atas kepala (📱🧥👜) + animasi tegas + lead time panjang.
- **Lv2**: balon kecil dan sebentar.
- **Lv3+**: tanpa balon, animasi lebih kecil dan cepat, lead time lebih pendek, dan lebih banyak "noise".

### 3.4 Noise dan penipu (yang membuat permainan seru)
| Tipe | Perilaku | Muncul mulai |
|---|---|---|
| **Fidget** | Penumpang biasa sesekali membetulkan tas, menggeser HP, menguap. Gerakan mirip cue tapi tidak lengkap | Lv2 |
| **Pelirik LCD** | Melihat LCD (cue lemah) tapi tidak turun, cuma mengecek | Lv2 |
| **Penipu 「立つだけ」** | Berdiri saat pintu terbuka... lalu **duduk lagi** (memberi jalan, menaruh tas di rak, atau peregangan) | Lv3 |
| **Tidur** | Tidak memberi tanda sama sekali, lalu tiba-tiba bangun dan turun | Lv3 |
| **Pasangan/teman** | Dua orang bersebelahan, yang satu turun dan **temannya bergeser** mengambil kursi itu. Kursi kosong justru muncul di sebelahnya | Lv4 |
| **Penumpang terminal** | Banyak yang turun sekaligus di stasiun besar (Ueno, Shibuya), lalu yang naik juga banyak | Lv4 |
| **Pakai jaket karena dingin** | Memakai jaket karena AC dingin, bukan untuk turun (ada efek visual hembusan AC 🥶 yang bisa diperhatikan) | Lv5 |

### 3.5 Rival (penumpang berdiri lain)
- 1–4 rival berdiri di depan bangku, terlihat jelas. Mereka juga "membaca" cue.
- Parameter tiap rival: `reaction` (0.6–2.0 dtk setelah cue terlihat), `read_skill` (cue terlemah yang bisa dia baca), `greed` (mau berjalan berapa kursi), dan `fooled` (peluang tertipu penipu).
- Tampilan: rival yang "mengincar" seseorang perlahan menoleh atau berjalan ke arah orang itu. Pemain yang jeli bisa **membaca rival juga** (tanda sekunder).
- Lv1: 1 rival malas (reaksi lambat, tidak pernah pindah > 1 kursi). Lv5: 3–4 rival, satu di antaranya "veteran" yang cepat.
- Etika: rival yang terlalu agresif kadang "menabrak" penumpang lain → 「ちっ」, jadi bahan lelucon, bukan hukuman untuk pemain.

### 3.6 Prioritas: lansia, ibu hamil (マタニティマーク), orang cedera
- Muncul sebagai **penumpang naik** di stasiun tertentu, lalu berdiri di dekat pemain.
- Kalau kamu **sedang duduk** dan dia berdiri dalam jarak ≤ 1 kursi → muncul tombol 「どうぞ」 selama 6 dtk.
  - Tekan → kamu berdiri, dia duduk, balon 「ありがとう😊」, **徳 +1** (bintang Sopan tetap aman).
  - Diabaikan → dia tetap berdiri, ada tatapan dari penumpang lain 😑, bintang Sopan hilang.
- Kalau ada kursi kosong muncul di depanmu saat penumpang prioritas berdiri tepat di sebelahmu → mengambilnya tanpa memberikan = pelanggaran.
- **Aturan adil:** kursi yang kamu berikan **tetap dihitung** untuk syarat bintang Cepat (§5), dan setiap level **dijamin** punya minimal 1 kesempatan lagi setelah setiap event prioritas (dicek oleh tes data).
- Kursi 優先席 di ujung gerbong (kain oranye yang sudah ada, `priority_fabric.png`) dipakai di Lv3+. Duduk di sana boleh, tapi kamu wajib memberikannya kalau ada penumpang prioritas.

### 3.7 Kondisi menang/kalah
- **Menang**: kamu duduk (atau sudah memberikan kursi lalu duduk lagi) sebelum kereta tiba di **stasiun tujuanmu** ◎.
- Begitu duduk, sisa perjalanan dipercepat (time-lapse 3×, pemandangan melaju, pemain tertidur 😪) supaya tidak membosankan. Tapi event prioritas tetap bisa muncul.
- **Kalah**: tiba di tujuan masih berdiri → 「終点まで立ちっぱなし…」 / "Standing all the way. Your legs! 🦵", lalu retry cepat.

---

## 4. Lima Level

Satu level = satu perjalanan multi-stasiun. Waktu antar stasiun dipadatkan menjadi 10–16 dtk gameplay.

| Lv | Rute (Yamanote) | Stasiun | Kepadatan | Elemen baru | Tema visual |
|---|---|---|---|---|---|
| 1 | **田町 Tamachi → 東京 Tokyo**: "Siang yang santai" | 4 | Sepi, 1 rival malas | Cue dasar (📱🧥👜) dengan balon ikon besar, tutorial | Siang cerah, gedung kantor |
| 2 | **日暮里 Nippori → 池袋 Ikebukuro**: "Siapa yang melirik LCD?" | 6 | Sedang, 2 rival | Pelirik LCD, fidget, 📖🎧, balon kecil | Pagi, kawasan perumahan dan kuil |
| 3 | **品川 Shinagawa → 渋谷 Shibuya**: "Jangan tertipu" | 6 | Sedang, 2–3 rival | Tanpa balon, penipu 「立つだけ」, penumpang tidur, 優先席 + lansia pertama | Sore, sungai Meguro (pakai ulang tema river) |
| 4 | **秋葉原 Akihabara → 日暮里 Nippori**: "Hujan di Ueno" | 5 | Padat, 3 rival | Pasangan bergeser, terminal Ueno (banyak turun/naik), ibu hamil, payung basah | Hujan, jendela berembun |
| 5 | **新宿 Shinjuku → 品川 Shinagawa**: "Jam sibuk" | 9 | Rush hour, 4 rival (1 veteran) | Semua elemen, cue paling halus, jaket karena AC dingin, Shibuya: banyak yang turun | Sore oranye (sama dengan Lv5 game lain) |

- Tiap level punya **3 varian skrip** (siapa turun di mana) yang dipilih acak tiap main. Jadi tidak cukup dihafal, tapi tetap deterministik dan diuji bot untuk setiap varian.
- Sekitar 15% variasi kecil (baju, rambut, tas) berbeda tiap main, sama dengan Kakekomi.

**Target kesulitan** (diukur dengan bot):
- Lv1: bot `reader_casual` menang 5/5. Bot `idle` (diam di tengah) menang ≤ 1/5.
- Lv3: `reader_casual` menang ≥ 4/5. `chaser` (mengejar setiap cue, termasuk penipu) ≤ 3/5.
- Lv5: `reader_casual` menang 2–3/5. `reader_good` menang 5/5 dengan 3 bintang di semua varian.
- `random` ≤ 30% di Lv2+.

### Alur satu level
```
Intro (kartu level: rute, jumlah stasiun, 「席を譲りあいましょう 🙇」)
 → Pintu tertutup, kereta berangkat
 → [siklus stasiun §3.1] × N
 → Duduk ✨ (time-lapse) / Tiba di tujuan masih berdiri 🦵
 → Hasil (bintang, stasiun saat duduk, 徳, kesempatan yang terlewat + "replay cue": siapa sebenarnya yang turun)
```
**Replay cue** di layar hasil: tampilkan ulang 3 detik sebelum pintu terbuka dengan cue yang disorot. Fungsinya mengajari pemain, bukan menghukum.

---

## 5. Bintang ⭐⭐⭐

| Bintang | Syarat |
|---|---|
| ⭐ | Duduk sebelum stasiun tujuan |
| ⭐ | **Cepat**: mendapat kursi (termasuk yang kemudian diberikan) paling lambat di stasiun *par* level (misal Lv3: stasiun ke-3 dari 6) |
| ⭐ | **Sopan**: memberikan kursi setiap kali penumpang prioritas berdiri di dekatmu, dan tidak mengambil kursi tepat di depan penumpang prioritas. Di level tanpa event prioritas (Lv1–2): **tidak "tertipu" lebih dari 1 kali** (pindah ke penipu/pelirik) |

Level berikutnya terbuka dengan 1 bintang (`GameState.is_level_unlocked`, sama dengan game lain). 徳 (toku) total ditampilkan di kotak HUB sebagai statistik lucu.

---

## 6. Kamera & Visual

- Kamera: tinggi 1.75 m, 1.1 m di belakang pemain, sedikit ke samping (over-the-shoulder), pitch −12°, fov 62. Bangku terlihat penuh 7 kursi di layar portrait. Saat pemain jalan, kamera ikut ke samping dengan smoothing.
- Saat pintu terbuka: zoom pelan (+5%) ke kursi yang kosong supaya momen rebutan dramatis.
- **Interior**: extract `_build_shell/_build_windows_and_doors/_build_seats/_build_ceiling/_build_ads/_build_straps_and_racks` dari `TrainWorld` menjadi `shared/art/CarInterior.gd` dengan opsi `seats_per_bench` (Seat Hunter memakai **7**, sesuai gerbong E235-like, sedangkan Tsurikawa tetap seperti sekarang). Hasil visual Tsurikawa harus identik (dicek dengan screenshot smoke).
- Pemandangan di luar jendela memakai `TrackPath` + `Scenery` yang sudah ada. Di tiap stasiun, peron dan papan nama stasiun terlihat lewat jendela.
- **Passenger.gd: tambahan yang dibutuhkan** (dipakai bersama, tidak mengubah perilaku lama):
  - `set_seated(on: bool, dur := 0.5)`: transisi duduk ↔ berdiri yang dianimasikan (sekarang `seated` hanya ditentukan saat `build`).
  - `play_action(name: String, dur: float, strength: float)`: `pocket_phone`, `jacket_on`, `look_lcd`, `lift_bag`, `earphones_off`, `close_book`, `look_window`, `wake_up`, `fidget`, `yawn`.
  - Props baru di `opts`: `jacket` (di pangkuan/dipakai), `lap_bag`, `earphones`, `maternity_badge` (gantungan pink), `sling` (lengan cedera), `priority_tag`.
  - Pose yang sekarang ditentukan sekali di `_apply_pose()` dibuat bisa berganti runtime dengan tween per sendi.
- Balon ikon (Lv1–2): `Label3D` / sprite billboard di atas kepala dengan `DrawIcon` baru (phone, jacket, bag, lcd).
- Ikon HUB: `DrawIcon` kind baru `"seat"` (kursi + orang duduk).

---

## 7. Suara (dibuat dari nol di `tools/gen_audio.py`)

| Suara | Catatan |
|---|---|
| Chime 「まもなく」 | Pakai ulang `chime()` dengan nada lebih tinggi |
| Bel dan pintu | Pakai ulang `door()` / `door_close()` |
| Duduk 「ふぅ」 | Bunyi bantalan "thump" lembut + nada lega naik (baru: `sit()`) |
| Kursi diambil | Sting pendek turun 2 nada (baru: `seat_lost()`) |
| Tertipu | "boing" kecil (baru: `fooled()`) |
| どうぞ / ありがとう | Chime hangat 3 nada (baru: `kind()`) |
| Ambience dalam kereta | Pakai ulang `train_loop()` (dengung rel), ditambah murmur kerumunan untuk Lv4–5 |
| Hujan | Pakai ulang `rain_loop()` (Lv4) |
| Teks 「すみません」「ちっ」「はっ!」 | Hanya balon teks, tanpa voice acting (sama dengan Kakekomi) |

---

## 8. Getaran (pakai `Haptics` yang sudah ada)

| Kejadian | Pola |
|---|---|
| Pintu terbuka (momen rebutan) | `joint` |
| Berhasil duduk | `ui` ×2 |
| Kursi diambil rival | `push` |
| Tertipu penipu | `danger` |

Batas kelembutan yang sudah ada tetap berlaku.

---

## 9. Arsitektur Kode

```
shared/art/
  CarInterior.gd     # BARU: interior gerbong (di-extract dari TrainWorld, dipakai Tsurikawa + Seat Hunter)
  Passenger.gd       # + set_seated(), play_action(), props baru (§6)
minigames/seat/
  SeatLevel.gd       # Resource: rute, stasiun, par, kepadatan, rival[], varian[] (skrip penumpang + cue + event prioritas)
  SeatLevels.gd      # 5 level × 3 varian (class SeatLevels)
  SeatSim.gd         # LOGIKA MURNI: timeline stasiun, fase, cue terjadwal, posisi pemain & rival, resolusi rebutan, prioritas, bintang, events[]
  SeatRivalAI.gd     # perilaku rival (reaction, read_skill, greed, fooled), dipakai Sim
  SeatBot.gd         # pemain komputer untuk tes: reader_good / reader_casual / chaser / random / idle
  SeatWorld.gd       # 3D: CarInterior + 7 penumpang duduk + rival + pemain + kamera; menerjemahkan events Sim → animasi
  SeatGame.gd/.tscn  # HUD (LCD strip, progress stasiun, tap pad, どうぞ, balon, replay cue), alur intro → main → hasil
  LevelSelect.gd/.tscn  # pola LevelSelect yang sama
```

- **Sim dipisah dari grafis** (pola `TsurikawaSim` / `KakekomiSim`). `SeatSim.step(dt)` menerima input `request_move(seat_index)` dan `request_offer()`, lalu menghasilkan `events` (`cue`, `stand`, `seat_free`, `seat_taken{by}`, `sat`, `fooled`, `priority_near`, `offered`, `arrive`, `finish`).
- **Model cue untuk bot dan rival**: tiap cue punya `strength` 0..1. Pembaca dengan `read_skill = s` hanya "melihat" cue dengan `strength ≥ 1 - s`. Bot dan rival tidak pernah membaca skrip `turun_di` secara langsung, jadi tes jujur.
- Semua deterministik per (level, varian, seed).
- Performa: maksimal ±20 `Passenger` aktif (7 duduk + rival + yang naik/turun + bangku seberang statis berkualitas rendah). Bangku seberang di belakang kamera tidak dirender.
- Pendaftaran HUB di `GameState._register_minigames()`:
  `MiniGameInfo.create("seat", "GAME_SEAT", "GAME_SEAT_DESC", "res://minigames/seat/LevelSelect.tscn", Color("2f8fdc"), false, 5, "seat")`.
  Slot `transfer` tetap terkunci.
- Terjemahan: semua key baru berawalan `SEAT_` di `translations/strings.csv` (en + ja).

---

## 10. Testing

- `tests/run_tests.gd` ditambah `test_seat()`:
  - Bot `reader_good` menang di **semua** level × varian dengan 3 bintang.
  - Bot `idle` dan `random` di bawah batas (§4). Tidak ada level yang bisa dimenangkan hanya dengan diam.
  - `chaser` lebih buruk dari `reader_casual` di Lv3+ (membuktikan penipu berpengaruh).
- **Cek data level** (`test_seat_data`):
  - Setiap cue "jujur" punya lead time ≥ waktu jalan dari posisi terjauh yang masuk akal (fair).
  - Setelah setiap event prioritas, masih ada minimal 1 kesempatan jujur sebelum tujuan.
  - Tidak ada dua penumpang turun di kursi bersebelahan di stasiun yang sama pada Lv1–2.
  - Semua `turun_di` < jumlah stasiun, dan par ≤ jumlah stasiun.
- Tes unit `SeatSim`: aturan rebutan (jarak 0, seri, jarak 1, ujung bangku vs penumpang naik), penipu duduk lagi, transisi どうぞ.
- `tests/seat_tune.gd`: tabel tuning (win rate per bot × level × varian), seperti `kk_tune.gd`.
- `tests/smoke.gd`: buka Seat Hunter, mainkan 1 level dengan bot, screenshot intro, cue, pintu terbuka, duduk, hasil. Ditambah screenshot Tsurikawa sebelum/sesudah extract `CarInterior` (tidak boleh berubah).
- Terjemahan: semua key `SEAT_*` ada di en + ja (tes yang sudah ada otomatis mengecek).
- CI (`.github/workflows/tests.yml`) tidak perlu diubah, karena tes baru masuk ke script yang sama.

---

## 11. Milestone

| # | Isi | Hasil yang bisa dicek |
|---|---|---|
| S0 | Rencana ini disetujui + jawaban pertanyaan terbuka | — |
| S1 | `SeatLevel`, `SeatLevels` (Lv1–2 dulu), `SeatSim`, `SeatRivalAI`, `SeatBot`, tes unit + data | Tes lulus, tabel bot |
| S2 | Extract `CarInterior` dari `TrainWorld` (opsi 7 kursi), screenshot Tsurikawa tidak berubah | Screenshot sebelum/sesudah |
| S3 | `Passenger`: `set_seated`, `play_action` (semua cue §3.3), props baru | Scene demo yang memutar semua cue |
| S4 | `SeatWorld` + `SeatGame` (tap pad, kamera, LCD, rebutan, どうぞ) | Bisa dimainkan di PC (keyboard 1–7) |
| S5 | Lv3–5 + varian, penipu, pasangan, prioritas, intro/hasil + replay cue, LevelSelect, slot HUB, terjemahan, ikon `seat` | Alur lengkap 5 level |
| S6 | Suara baru, getaran, juice (zoom rebutan, time-lapse duduk, balon) | APK test |
| S7 | Tuning dengan bot dan feedback dari HP asli, update README / docs / LICENSES, rilis APK | Link APK baru |

---

## 12. Pertanyaan Terbuka (punya default, jadi tidak menghalangi mulai)

1. **Nama**: "Seat Hunter!" (EN) / 「せきとり！」 (JA)? Atau "Sekitori!" di kedua bahasa supaya sejajar dengan "Tsurikawa!" / "Kakekomi!"? *Default: EN "Seat Hunter!", JA 「せきとり！」.*
2. **Kesempatan**: kursi diambil orang = lanjut ke stasiun berikutnya (rencana ini), atau langsung gagal satu kali salah? *Default: lanjut. Level berisi beberapa kesempatan, dan gagal kalau sampai tujuan masih berdiri.*
3. **Varian acak**: 3 skrip per level dipilih acak, atau 1 skrip tetap (bisa dihafal)? *Default: 3 varian acak.*
4. **Balon ikon**: hanya Lv1–2, atau bisa dinyalakan sebagai opsi aksesibilitas di Settings untuk semua level? *Default: Lv1–2, plus opsi "Hint cue" di Settings (tidak memengaruhi bintang).*
5. **Tema jalur**: idenya menyebut Den-en-toshi, tapi repo ini sudah memakai tema **Yamanote**. *Default: Yamanote (stasiun di §4). Interior tetap gerbong commuter generik tanpa livery resmi (lihat aturan legal di `docs/PLAN.md` §8).*
6. **Endless mode** (perjalanan acak keliling jalur lingkar, skor = berapa cepat duduk)? *Default: nanti, setelah 5 level.*

---

## 13. Ide Cadangan (di luar scope v1)

- 「詰めてください」: tap penumpang yang duduk terlalu lebar (manspreading) untuk "meminta geser". Kadang muncul ruang untuk orang ke-8.
- Bangku seberang di belakang kamera: swipe untuk berbalik dan memantau 2 bangku sekaligus.
- Tanda "bacaan wajah": penumpang yang matanya mengikuti papan nama stasiun di luar jendela.
- Statistik 徳 global di profil, dengan gelar lucu (「席ゆずりマスター」).

---

## 14. Status Implementasi

S1–S6 sudah dibuat (versi 0.3.0). Yang berbeda dari rencana di atas:

- **Logika**: `SeatSim` (timeline stasiun, cue terjadwal, rival, rebutan kursi, penipu, pasangan yang bergeser, penumpang prioritas, どうぞ, bintang). Perilaku rival langsung ada di `SeatSim` (`RIVALS`: lazy / normal / sharp / veteran / boarder), jadi tidak ada `SeatRivalAI.gd` terpisah.
- **Penumpang yang naik** mengisi kursi kosong yang tidak dituju siapa pun (`FILL_AT`), dan rival yang naik menunggu di dekat pintu, bukan di depan kursi. Jadi diam = tidak pernah duduk.
- **Prioritas**: kalau kamu duduk, penumpang prioritas datang ke depanmu dan ada 6 detik untuk どうぞ. Kalau kamu berdiri, penumpang lain yang memberi kursi. Setelah setiap event prioritas masih ada minimal 2 penumpang yang turun (dicek `SeatLevels.check_variant`).
- **Bintang**: ⭐ duduk di akhir, ⭐ duduk paling lambat di stasiun *par*, ⭐ sopan = tidak ada pelanggaran どうぞ **dan** tertipu maksimal 1 kali (aturan yang sama untuk semua level).
- **Tertipu** hanya dihitung kalau kamu sengaja pindah ke penipu selama perjalanan itu (bukan kalau kebetulan sudah berdiri di depannya).
- **Interior**: bukan extract `CarInterior`, tetapi opsi baru di `TrainWorld` (`doors_z`, `cutaway`, `with_people`, `set_route()`). Default-nya sama persis untuk Tsurikawa (semua tes dan smoke Tsurikawa tetap lulus). Kamera melihat bangku dari atas sisi dekat (tanpa atap dan dinding dekat), jadi orang yang berdiri tidak menutupi tangan dan pangkuan penumpang yang duduk.
- **Kursi prioritas** di ujung bangku belum dipakai di v1.
- **Balon**: Lv1 semua cue, Lv2 hanya cue yang jelas (kecil dan singkat), Lv3+ tanpa balon. Opsi Settings "Hint cue" belum dibuat.
- **Tuning** (`tests/seat_tune.gd`, 5 seed × 3 varian): bot good 100% di semua level, casual 93–100%, chaser 80–100%, random 26–66%, idle 0%.
- **Suara baru (sintetis)**: `sit`, `seat_lost`, `fooled`, `kind` (`tools/gen_audio.py`, fungsi `seat_hunter()`).
- **Antrean (0.3.1)**: kalau beberapa orang berdiri di depan kursi yang sama, mereka tidak lagi bertumpuk. Yang datang duluan berdiri tepat di depan kursi (dia yang dapat kursi), yang berikutnya berdiri setengah langkah di belakangnya (ke arah lorong) dan sedikit ke tengah bangku (`SeatWorld._layout_rows`, hanya visual, aturan Sim tidak berubah). Pad kursi menampilkan titik oranye untuk setiap orang yang sudah menunggu di kursi itu.
- **Stamina kaki (0.3.1)**: berdiri menguras stamina, jalan ke kursi lain menguras lebih cepat, guncangan saat rem mengurangi sedikit, dan duduk mengisi ulang. Di bawah 30% kamu jalan lebih lambat (×0.65), bar berkedip merah, dan ada suara detak jantung di bawah 18%. Kalau habis, perjalanan selesai ("ヘトヘト…", 0 bintang). Parameter per level di `SeatLevel`:

  | Level | Kapasitas | Kuras berdiri /dtk | Tambahan saat jalan /dtk | Rem | Isi ulang duduk /dtk | Tahan berdiri |
  |---|---|---|---|---|---|---|
  | 1 | 100 | 1.0 | 1.0 | 0 | 6.0 | ±100 dtk |
  | 2 | 100 | 1.2 | 1.2 | 1 | 5.0 | ±83 dtk |
  | 3 | 90 | 1.2 | 1.2 | 2 | 4.0 | ±75 dtk |
  | 4 | 80 | 1.3 | 1.3 | 2 | 3.5 | ±61 dtk |
  | 5 | 100 | 1.0 | 1.3 | 2.5 | 3.0 | ±100 dtk (rute 2× lebih panjang) |

  Panjang bar di HUD = kapasitas. Isi ulang penting setelah memberi kursi (どうぞ): kamu berdiri lagi dengan stamina yang tersisa. Hasil tuning: bot good tetap 100% di semua level, casual 93–100%, chaser 40–100%, random 6–53%, idle 0% (Lv2–5 kehabisan stamina).
- **Belum**: replay cue di layar hasil, opsi Settings "Hint cue", endless mode, statistik 徳 di HUB.

