# Mini Game #2: **Kakekomi!** (駆け込み乗車): Rencana Detail

> Melodi keberangkatan sudah berbunyi. Larilah dari pintu masuk stasiun, lewati gerbang tiket, tangga, dan eskalator, lalu sampai ke pintu kereta **sebelum pintu tertutup**, tanpa menabrak orang.
> (Dan tentu saja, di dunia nyata: 駆け込み乗車はおやめください 😄. Pesan ini muncul sebagai lelucon di intro dan di layar hasil.)

---

## 0. Ringkasan Keputusan

| Hal | Keputusan | Alasan |
|---|---|---|
| Genre | **Runner 3 jalur** (lane runner) dengan kecepatan yang dikontrol pemain | Langsung dimengerti, cocok untuk portrait dan satu tangan |
| Kamera | 3D, dari belakang dan atas pemain (sama seperti Tsurikawa), sedikit lebih tinggi supaya rintangan di depan terlihat | Konsisten dengan game #1, dan semua aset 3D bisa dipakai ulang |
| Kontrol | **Satu jempol**: tahan = sprint, lepas = jalan, geser kiri/kanan = ganti jalur, swipe atas = lompat kecil | Berbeda dari game #1 (tilt). Ritme "tahan/lepas" menjadi inti keputusan pemain |
| Gagal | **Tidak ada mati.** Gagal = kereta berangkat tanpa kamu ("次の電車をお待ちください") | Ramah, lucu, cepat retry |
| Sopan santun | Menabrak orang tidak menggagalkan level, tapi memperlambat dan mengurangi bintang | Tema tetap "commuter yang baik", bukan kekerasan |
| Aset | Dipakai ulang: `Passenger`, `MeshKit`, tekstur, peron stasiun dari `Scenery`, gerbong dan pintu dari `TrainWorld` | Hemat waktu, gaya visual konsisten |
| Suara | Melodi keberangkatan **ciptaan sendiri** (bukan melodi stasiun asli), bel, "ピッ" gerbang IC, langkah kaki, pengumuman sintetis | Aman lisensi |
| Level | 5 stasiun fiktif yang di jalur lingkar Yamanote | Sama dengan game #1 |
| Slot HUB | Mengganti kotak terkunci `door` → `kakekomi` | Slot memang sudah disiapkan |

---

## 1. Layout Layar Portrait (satu tangan)

```
┌───────────────────────────┐
│ 発車まで 0:18  Departs in │  ← LED strip (gaya papan stasiun), berkedip merah < 5 detik
│ ●──●──●────■──────○ 🚃     │  ← progress: gerbang · tangga · peron · pintu
├───────────────────────────┤
│                           │
│     [view 3D: stasiun     │  ← kamera dari belakang dan atas pemain
│      di depan, 3 jalur,   │     jalur terlihat dari pola lantai / tile kuning
│      orang-orang]         │
│                           │
│         🧍 (pemain)       │
│                           │
├───────────────────────────┤
│  ◯ stamina ring           │  ← zona jempol (1/4 bawah layar)
│  [ tahan = LARI ]   ⏸     │     ring stamina mengelilingi titik jempol
└───────────────────────────┘
```

- **Zona jempol** sama posisinya dengan tombol HOLD STRAP di game #1, jadi tangan pemain sudah terbiasa.
- Tutorial di Lv1 memakai panah dan tangan ghost, mirip tips di Tsurikawa.

---

## 2. Kontrol

| Aksi | Touch | Keyboard (PC/test) | Catatan |
|---|---|---|---|
| Sprint | Tahan jempol di mana saja di layar | Spasi / Shift | Menguras stamina |
| Jalan | Lepas jempol | (lepas) | Stamina pulih |
| Ganti jalur | Geser jempol kiri/kanan ≥ 12% lebar layar (bisa sambil menahan) | A / D | Snap per jalur, 0.18 detik |
| Lompat kecil | Swipe ke atas | W / ↑ | Melewati genangan dan tas di lantai |

- Deadzone geser 12% supaya tidak terjadi ganti jalur tanpa sengaja saat menahan sprint.
- *(Belum dibuat)* Opsi **"Tap mode"** di Settings untuk aksesibilitas: tap kiri/kanan = ganti jalur, sprint otomatis aktif ketika stamina > 50%.

---

## 3. Inti Gameplay

### 3.1 Gerak pemain
| Parameter | Nilai awal (di-tuning dengan bot) |
|---|---|
| Kecepatan jalan | 3.0 m/s |
| Kecepatan sprint | 5.5 m/s (akselerasi 0.4 detik) |
| Stamina | 0–1. Sprint menguras **0.25/s**, jalan memulihkan **0.18/s** |
| Kelelahan | Stamina 0 → "ハァハァ", terpaksa jalan sampai stamina pulih ke 0.35 (mirip Tsurikawa) |
| Ganti jalur | 0.18 detik, tidak bisa ganti jalur di tangga sempit (1 jalur ditandai) |

### 3.2 Tabrakan (sopan santun)
- Menabrak orang = **stagger 0.7 detik** (kecepatan turun ke 0, lalu pulih), muncul balon "すみません!", getar lembut (pola `push`).
- Menabrak **stroller / lansia / ibu hamil** = stagger 1.2 detik dan dihitung sebagai "pelanggaran besar" (tidak dapat bintang sopan).
- Lewat sangat dekat (near miss) tanpa menabrak = efek "whoosh" kecil, tanpa penalti. Ini memberi rasa jago.

### 3.3 Checkpoint stasiun (yang membuat game ini khas Jepang)
1. **Gerbang tiket IC (改札)**
   - Harus melewati gerbang dengan **kecepatan jalan** (jempol dilepas).
   - Kalau melewatinya sambil sprint → "ピンポーン!", palang menutup, pemain terpental dan kehilangan 1.0 detik.
   - Gerbang ✕ merah (tidak berfungsi) harus dihindari dengan pindah jalur.
   - Ini menjadi momen "lepas jempol" yang sangat terasa.
2. **Tangga (階段)**
   - Ada panah naik/turun di lantai. Jalur yang benar mengikuti panah.
   - Jalur yang salah berisi arus orang yang berlawanan arah (banyak tabrakan).
   - Kecepatan di tangga ×0.8.
3. **Eskalator (エスカレーター)**
   - Sisi **kiri** = berdiri (aman, otomatis 2.0 m/s, stamina pulih cepat).
   - Sisi **kanan** = jalan/lari (cepat, tapi kadang ada orang berdiri yang harus disalip).
   - Pilihannya strategis: pulihkan stamina atau kejar waktu. (Aturan Kanto: berdiri di kiri.)
4. **Peron (ホーム)**
   - Garis kuning (点字ブロック) di jalur paling pinggir: menginjaknya → pengumuman "黄色い線の内側までお下がりください" dan bintang Sopan hilang (tetap bisa lari, tidak diperlambat).
   - Kereta sudah menunggu di samping, dan pintu target diberi sorotan.
5. **Pintu kereta (finale)**
   - Saat timer 0, pintu mulai menutup selama **2.5 detik** (celah menyempit, terlihat jelas).
   - Masuk saat celah masih lebar → masuk mulus ✨.
   - Masuk saat celah sempit → **kejepit**: pintu membuka lagi, pemain masuk, lalu muncul pengumuman "駆け込み乗車は危険です". Dihitung *lulus*, tapi tanpa bintang ke-3.
   - Celah tertutup → kereta berangkat tanpa kamu. *Gagal.*

### 3.4 Rintangan (orang & benda)
| Rintangan | Perilaku | Muncul mulai |
|---|---|---|
| Pejalan biasa | Searah, lebih lambat dari pemain | Lv1 |
| Arus berlawanan | Berjalan ke arah pemain | Lv2 |
| 歩きスマホ (jalan sambil HP) | Sesekali pindah jalur secara acak (ada tanda 📱 di atas kepala, 0.6 detik sebelum pindah) | Lv2 |
| Grup 3 orang | Menutup 2 jalur sekaligus | Lv3 |
| Koper | Diam / pelan, bisa dilompati kalau kecil | Lv3 |
| Stroller / lansia | Pelan, penalti besar kalau ditabrak | Lv3 |
| Petugas dengan troli | Menyeberang jalur secara horizontal | Lv4 |
| Genangan air hujan | Lantai licin: ganti jalur jadi 0.3 detik. Harus dilompati | Lv4 |
| Payung terbuka | Hitbox lebih lebar | Lv4 |
| Kerumunan rush hour | Kepadatan tinggi, celah-celah sempit | Lv5 |
| Papan LED cabang | Pilih peron yang benar (急行 / 各停) di persimpangan | Lv5 |

- Semua rintangan **deterministik per level** (seed tetap), jadi bisa dihafal, adil, dan bisa diuji bot.
- Sekitar 15% variasi kecil (warna baju, gaya rambut) berbeda tiap main supaya tidak terasa sama persis.

---

## 4. Lima Level

| Lv | Stasiun (fiktif) | Waktu | Panjang rute | Elemen baru | Tema visual |
|---|---|---|---|---|---|
| 1 | **Harajuku**: "Pagi pertama" | 40 detik | ~120 m | Gerbang IC (tutorial lepas jempol), sedikit pejalan searah | Pagi cerah, stasiun kecil |
| 2 | **Shinjuku**: "Tangga yang salah" | 38 detik | ~140 m | Tangga dengan panah, arus berlawanan, 歩きスマホ | Pagi, stasiun bawah tanah |
| 3 | **Kanda**: "Pindah jalur di peron" | 40 detik | ~160 m | Eskalator kiri/kanan, grup, koper, stroller | Siang, peron di atas sungai (dipakai ulang dari tema river) |
| 4 | **Ikebukuro**: "Hari hujan" | 42 detik | ~170 m | Genangan + lantai licin, payung, troli petugas | Hujan, langit abu-abu, pantulan lantai |
| 5 | **Shibuya**: "Jam sibuk" | 45 detik | ~200 m | Kerumunan padat, pilih peron 外回り/内回り, petugas 押し屋 di pintu | Sore oranye (sama dengan Lv5 Tsurikawa) |

**Target kesulitan** (diukur dengan bot, seperti game #1):
- Lv1: bot "casual" lulus 5/5.
- Lv3: bot "casual" lulus ≥ 4/5.
- Lv5: bot "casual" lulus 2–3/5, bot "good" lulus 5/5 dengan 3 bintang.
- Ada margin waktu supaya pemain yang menabrak 1–2 kali masih bisa sampai.

### Alur satu level
```
Intro (kartu level + "駆け込み乗車はおやめください 🙏" sebagai lelucon)
 → Hitung mundur 3·2·1 sambil melodi keberangkatan mulai
 → Lari (melodi berulang, tempo naik di 10 detik terakhir)
 → "ドアが閉まります" → pintu menutup 2.5 detik
 → Masuk ✨ / Kejepit 😅 / Tertinggal 🚃💨
 → Hasil (bintang, waktu tersisa, jumlah tabrakan)
```

---

## 5. Bintang ⭐⭐⭐

| Bintang | Syarat |
|---|---|
| ⭐ | Berhasil naik kereta (termasuk kejepit) |
| ⭐ | **Sopan**: tabrakan ≤ 1, tidak ada pelanggaran besar (stroller/lansia), tidak menginjak garis kuning |
| ⭐ | **Santai**: masuk tanpa kejepit, dan sampai di pintu sebelum pintu mulai menutup |

Level berikutnya terbuka dengan 1 bintang (aturan sama dengan Tsurikawa: `is_level_unlocked`).

---

## 6. Kamera & Visual

- Kamera mengikuti dari belakang (tinggi 3.2 m, jarak 4.5 m, pitch −25°, fov 70). Kamera sedikit menunduk di tangga turun.
- Lari diberi **head bob** halus. Sprint menambah sedikit FOV (+6°) dan speed lines tipis di pinggir layar.
- Stasiun dibangun secara prosedural dari potongan modul:
  - koridor
  - deretan gerbang IC
  - tangga
  - eskalator
  - peron
  - kereta dengan pintu
- Tekstur baru:
  - lantai keramik stasiun
  - tile kuning tactile
  - papan petunjuk (piktogram + JA/EN)
  - poster
- **Pemain** = `Passenger` yang sama dengan Tsurikawa (warna jas dari avatar profil), ditambah animasi lari (ayunan lengan dan kaki dari sendi yang sudah ada), lompat, stagger, dan "ハァハァ".

---

## 7. Suara (dibuat dari nol di `tools/gen_audio.py`)

| Suara | Catatan |
|---|---|
| Melodi keberangkatan (発車メロディ) | **Komposisi orisinal** 8 bar, ~8 detik, di-loop. Ada versi cepat untuk 10 detik terakhir |
| Bel pintu menutup | Nada "ding-dong" pendek |
| ピッ gerbang IC / ピンポーン error | |
| Langkah kaki | Jalan dan lari (beda tempo), di tangga sedikit beda nada |
| "すみません" | Hanya teks balon, tanpa suara, untuk menghindari voice acting |
| Ambience stasiun | Gemuruh kerumunan (noise terfilter), pengumuman berupa "dengung" tanpa kata |
| Hujan | Untuk Lv4 |

---

## 8. Getaran (pakai `Haptics` yang sudah ada)

| Kejadian | Pola |
|---|---|
| Tabrakan | `push` |
| Gerbang ピンポーン | `danger` |
| Pintu mulai menutup | `joint` ×2 |
| Kejepit | `fall` |

Batas kelembutan yang sudah ada (amp ≤ 0.4, ≤ 60 ms, interval ≥ 300 ms) tetap berlaku.

---

## 9. Arsitektur Kode

```
minigames/kakekomi/
  CourseData.gd       # Resource: panjang, waktu, segmen (gate/stairs/escalator/platform/door), spawn list
  Levels.gd           # 5 level (class KakekomiLevels)
  KakekomiSim.gd      # LOGIKA MURNI tanpa grafis: posisi, jalur, stamina, tabrakan, timer, pintu, bintang
  RunnerInput.gd      # touch hold/geser/swipe + keyboard → {sprint, lane_delta, hop}
  StationBuilder.gd   # bangun 3D stasiun dari CourseData (memakai MeshKit, Passenger, tekstur)
  KakekomiWorld.gd    # 3D: pemain, NPC, kamera, pintu kereta; membaca state dari Sim
  KakekomiGame.gd/.tscn  # HUD (LED timer, progress, stamina ring), alur intro → main → hasil
  LevelSelect.gd/.tscn   # pakai ulang pola LevelSelect Tsurikawa
```

- **Sim dipisah dari grafis** (pola yang sama dengan `TsurikawaSim`), jadi bisa diuji headless dengan bot dan di-tuning cepat.
- Tabrakan memakai hitbox 2D sederhana (jalur × posisi z), tanpa physics engine. Ringan untuk HP.
- NPC 3D memakai pooling. Hanya ±25 orang aktif dalam radius 40 m (penting untuk performa).
- Komponen bersama dari Tsurikawa dipindah ke tempat umum bila perlu: `art/` → `core/art/`, juga RouteBar dan LED strip.

---

## 10. Testing

- `tests/run_tests.gd` ditambah:
  - Bot **good**: sprint optimal, lepas jempol di gerbang, memilih jalur kosong.
  - Bot **casual**: reaksi telat 0.35 detik, kadang salah jalur.
  - Bot **sloppy**: sprint terus, tidak pernah melepas jempol di gerbang.
  - Bot **idle**: selalu tertinggal kereta.
- Cek data level:
  - tiap level bisa dilewati, artinya selalu ada minimal 1 jalur bebas di setiap titik
  - tidak ada rintangan yang muncul tiba-tiba di depan pemain (jarak muncul ≥ 1.2 detik)
- `tests/smoke.gd`: buka game, main tiap level dengan bot, lalu screenshot intro, main, pintu menutup, dan hasil.
- Terjemahan: semua key baru ada di en + ja.

---

## 11. Milestone

| # | Isi | Hasil yang bisa dicek |
|---|---|---|
| K0 | Rencana ini disetujui, plus jawaban pertanyaan terbuka | — |
| K1 | `CourseData`, `Levels`, `KakekomiSim`, bot, dan tes | Tes lulus, difficulty table bot |
| K2 | `StationBuilder`: koridor, gerbang, tangga, eskalator, peron, kereta | Screenshot stasiun |
| K3 | Pemain dan NPC 3D, animasi lari, kamera, `RunnerInput` | Bisa dimainkan di PC (keyboard) |
| K4 | HUD, intro, pintu menutup, hasil, bintang, LevelSelect, slot HUB, terjemahan | Alur lengkap 5 level |
| K5 | Suara (melodi orisinal), getaran, juice (FOV sprint, balon すみません) | APK test |
| K6 | Tuning dengan bot dan feedback kamu dari HP, update docs dan LICENSES, rilis APK | Link APK baru |

---

## 12. Pertanyaan Terbuka (punya default, jadi tidak menghalangi mulai)

1. **Lompat (swipe atas)**: dipakai, atau cukup ganti jalur saja supaya lebih simpel? *Default: dipakai, mulai Lv3.*
2. **Aturan eskalator**: Kanto (berdiri kiri) atau Kansai (berdiri kanan)? *Default: Kanto, sesuai Yamanote.*
3. **Endless mode** setelah 5 level (stasiun acak, skor jarak)? *Default: nanti saja, setelah 5 level.*
4. **Nama**: "Kakekomi!" / 「かけこみ！」. *Default: dipakai.*

---

## 13. Status Implementasi

K1–K6 sudah dibuat (versi 0.2.0):

- **Logika**: `KakekomiSim` (lari/jalan, stamina, 3 jalur, lompat, tabrakan, gerbang IC, tangga, eskalator, cabang peron, garis kuning, pintu menutup 2.5 detik, bintang).
- **Level**: `KakekomiLevels` berisi 5 stasiun. Batas waktu: Lv1 32 dtk (96 m), Lv2 34 dtk (108 m), Lv3 37 dtk (120 m), Lv4 38 dtk (124 m), Lv5 40 dtk (136 m).
- **Bot**: `KakekomiBot` (good / casual / novice / sloppy / idle) dipakai di `tests/run_tests.gd`. Semua bot yang bermain bisa naik kereta, dan bot idle selalu tertinggal.
- **3D**:
  - `KakekomiStation`: jalan dengan hujan, koridor dengan poster, gerbang IC dengan palang, tangga dengan panah, eskalator dengan anak tangga bergerak, dinding cabang, peron dengan garis kuning, papan nama stasiun, dan kereta dengan pintu bergeser.
  - `KakekomiWorld`: orang berjalan/berlari, payung, stroller, lansia dengan tongkat, petugas dengan troli, dan kamera kejar.
- **Suara baru (sintetis)**: melodi keberangkatan orisinal, "pi" IC, "pinpon" gerbang, bel pintu menutup, langkah, lompat, keramaian stasiun, hujan.
- **Belum**: Tap mode, endless mode.
