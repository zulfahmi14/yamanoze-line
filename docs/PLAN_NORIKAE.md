# Mini Game #4: **Norikae Dash!** (乗り換え): Rencana Detail

> Jam masuk kantor 8:50. Sekarang 8:14 dan kamu masih di peron Futako-tamagawa.
> Naik **Local** yang berhenti di semua stasiun, atau tunggu **Express**? Ganti di **Shibuya** atau lewat **Oimachi**?
> Gambar rutenya di peta jalur mini, pilih keretanya, berdiri di gerbong yang dekat tangga... lalu semoga tidak ada 「遅延」.

Status: **RENCANA (N0)**. Belum ada kode. Semua angka di bawah adalah nilai awal yang nanti di-tuning dengan solver dan bot, sama seperti tiga game sebelumnya.

---

## 0. Ringkasan Keputusan

| Hal | Keputusan | Alasan |
|---|---|---|
| Genre | **Puzzle rute + jadwal** dengan jam permainan. Waktu hanya berjalan saat kereta jalan atau saat kamu menunggu di peron. Merencanakan rute **tidak memakan waktu** di Lv1–3 | Sesuai ide: santai, bisa dimainkan sambil benar-benar naik kereta (berhenti kapan saja, tanpa refleks) |
| Tampilan | **2D**: peta jalur mini (gaya 路線図) + papan keberangkatan LED (発車標) + strip gerbong. 3D hanya dipakai sebagai hiasan kecil (opsional, lihat §6) | Peta harus jelas dan mudah dibaca di layar portrait. Ringan, tidak menguras baterai |
| Kontrol | **Tap & drag**: drag jari di sepanjang garis jalur untuk menggambar rute, tap kartu kereta di papan keberangkatan, drag orang kecil ke gerbong yang dekat tangga | Sesuai ide (puzzle tap & drag). Satu jempol, portrait |
| Gagal | **Tidak ada mati.** Tiba setelah jam masuk = 「遅刻」 (0 bintang) dengan berapa menit terlambat, lalu retry cepat. Kalau terlambat karena gangguan resmi, kamu dapat **遅延証明書** (surat keterangan terlambat) yang tetap memberi ⭐1 | Ramah, lucu, dan sangat "Jepang" |
| Sopan santun | Lari mengejar kereta yang pintunya menutup (駆け込み) bisa menghemat 1 menit, tapi bintang Sopan hilang | Tema "commuter yang baik", menyambung ke Kakekomi |
| Jalur | Jaringan **fiktif yang terinspirasi** jalur nyata di barat daya Tokyo (Shibuya, Futako-tamagawa, Oimachi, Jiyugaoka...). Nama stasiun asli (nama tempat), nama jalur dan warnanya buatan sendiri | Aturan legal `docs/PLAN.md` §8: nama tempat aman, logo/livery/nama resmi jangan dipakai |
| Level | 5 perjalanan pagi ke kantor, masing-masing **3 varian** (jam berangkat, gangguan, kereta penuh) | Sama dengan Seat Hunter: tidak cukup dihafal, tapi deterministik dan diuji |
| Slot HUB | Mengganti kotak terkunci `transfer` (sudah ada di `GameState._register_minigames`) | Slot memang sudah disiapkan dengan id `transfer` |

---

## 1. Layout Layar Portrait (satu tangan)

```
┌───────────────────────────┐
│ 8:14  ▶ 出社 8:50  あと36分 │  ← LED: jam permainan, jam masuk kantor, sisa waktu
│ 予想到着 8:47 ✓ (余裕3分)   │  ← perkiraan tiba dari rute yang sedang digambar
├───────────────────────────┤
│        [ PETA JALUR ]      │
│   渋谷●━━━━●━━━●━━●二子玉川 │  ← garis jalur berwarna, stasiun = lingkaran
│    ┃ (Loop)        ┃(River)│     rute yang dipilih = garis tebal menyala
│   恵比寿●          ●自由が丘 │     🧍 = posisimu, 🏢 = kantor, ⚠ = gangguan
│    ┃               ┃       │
│   目黒●            ●大井町━●品川🏢
├───────────────────────────┤
│ 発車標  1番線 渋谷方面       │  ← papan keberangkatan peron sekarang
│ 8:16 急行 Express 渋谷  [▶] │     tap kartu = pilih kereta ini
│ 8:18 各停 Local   渋谷      │
│ 8:22 準急 Semi-exp 渋谷     │
├───────────────────────────┤
│ 🚃[1][2][3][4🧍][5]..[10]  │  ← strip gerbong (Lv3+): drag 🧍 ke gerbong dekat tangga 🪜
│  ↶ Undo     💡     [ 出発 ]│  ← zona jempol: undo, hint, "Go"
└───────────────────────────┘
```

- **Peta** mengisi sepertiga tengah. Setiap level hanya menampilkan bagian jaringan yang relevan (8–20 stasiun), jadi tidak perlu zoom atau scroll. Lv5 boleh sedikit di-pan (drag dengan dua jari, atau drag di area kosong).
- **Papan keberangkatan** selalu menunjukkan 3 kereta berikutnya dari peron tempat kamu berdiri, dengan gaya LED oranye/hijau yang sama dengan Kakekomi.
- Semua yang penting ada di **sepertiga bawah** (papan, gerbong, tombol). Peta di tengah cukup dilihat. Menggambar rute juga bisa dilakukan dengan tap stasiun satu per satu (lihat §2), jadi jempol tidak perlu menjangkau jauh.
- Tidak butuh suara untuk bermain: semua informasi tampil sebagai teks/ikon (penting kalau dimainkan di kereta sungguhan).

---

## 2. Kontrol

| Aksi | Touch | Keyboard (PC/test) | Catatan |
|---|---|---|---|
| Menggambar rute | **Drag** dari posisimu di sepanjang garis jalur. Lepas jari di stasiun = turun di situ | — | Rute "snap" ke garis dan stasiun. Getar `ui` kecil di setiap stasiun yang dilewati |
| Menggambar rute (alternatif) | **Tap** stasiun tujuan di jalur yang sama → segmen otomatis | Klik | Lebih mudah untuk satu tangan |
| Ganti jalur (transfer) | Lanjutkan drag dari stasiun turun ke garis jalur lain | — | Ikon 🚶 + menit jalan kaki muncul di stasiun transfer |
| Pilih kereta | **Tap** kartu di papan keberangkatan | `↑`/`↓` + `Enter` | Hanya kereta yang **berhenti** di stasiun turunmu yang bisa dipilih (yang lain abu-abu, dengan label 「通過」) |
| Pilih gerbong | **Drag** 🧍 di strip gerbong | `←`/`→` | Lv3+. Gerbong dekat tangga transfer = jalan kaki lebih cepat |
| Undo | ↶ | `Backspace` | Menghapus segmen terakhir |
| Hint | 💡 | `H` | Menunjukkan **langkah berikutnya** dari solver. Bintang Pintar hilang (§5) |
| Berangkat / lanjut | 出発 | `Spasi` | Menjalankan rencana sampai keputusan berikutnya |
| Lari (駆け込み) | **Tahan** tombol 🏃 yang muncul saat transfer mepet | `Shift` | Jalan kaki 40% lebih cepat, tapi bintang Sopan hilang |
| Jeda | ⏸ | `Esc` | Aman kapan saja (lihat §3.7) |

- Rute bisa diubah kapan saja saat kamu **di peron**. Saat **di dalam kereta**, kamu bisa menekan 「次で降りる」 (turun di stasiun berikutnya) untuk mengubah rencana di tengah jalan.
- Perkiraan tiba (予想到着) dihitung ulang setiap kali rute berubah, jadi pemain langsung tahu akibat pilihannya. Inilah inti puzzle-nya: mencoba-coba itu gratis.

---

## 3. Inti Gameplay

### 3.1 Siklus satu level
```
INTRO: kartu "pagi ini" (rumah → kantor, jam masuk, berita gangguan kalau ada)
 → RENCANA di peron (jam BERHENTI di Lv1–3; berjalan pelan di Lv4–5, lihat §3.6)
     gambar rute, pilih kereta, pilih gerbong → 出発
 → MENUNGGU kereta (time-lapse cepat: 1 menit permainan ≈ 0.6 dtk)
 → NAIK: kereta jalan di peta (1 menit permainan ≈ 1.2 dtk), LED 「次は○○」
     ↳ kejadian di tengah jalan (gangguan, kereta penuh, pengumuman) → boleh ubah rencana
 → TURUN / TRANSFER: orang kecil berjalan di stasiun (menit jalan kaki), papan keberangkatan baru
 → ... ulangi sampai stasiun kantor
 → TIBA: berjalan ke kantor (menit tetap per level) → cap jam masuk (タイムカード) → HASIL
```
Satu level memakan **2–4 menit** waktu nyata.

### 3.2 Model waktu dan jadwal
- **Waktu permainan dalam menit** (bilangan bulat untuk jadwal, desimal untuk jalan kaki). Semua jadwal ditulis seperti jadwal sungguhan: `8:16 急行 渋谷行`.
- Setiap jalur punya **pola berhenti** per jenis kereta:
  - 各停 **Local**: berhenti di semua stasiun.
  - 準急 **Semi-express**: melewati beberapa stasiun di bagian luar kota.
  - 急行 **Express**: hanya berhenti di stasiun besar.
- **Waktu tempuh** per segmen: Local 2 menit per stasiun (termasuk berhenti), Express lebih cepat karena melewati stasiun. Kereta lambat bisa **disusul** oleh express di stasiun tertentu (待避, ditandai 🔀 di peta). Di situ ganti dari Local ke Express di **peron yang sama** = 0 menit jalan kaki.
- **Frekuensi**: Local setiap 4–6 menit, Express setiap 8–10 menit (jam sibuk lebih rapat).
- Jadwal dibuat dari **pola** (keberangkatan pertama + interval + jenis bergantian), bukan diketik satu per satu. Jadi bisa dites dan diubah dengan mudah.

### 3.3 Transfer dan posisi gerbong
- Setiap stasiun transfer punya **waktu jalan kaki** antar jalur, misalnya:

| Stasiun | Transfer | Jalan kaki | Catatan |
|---|---|---|---|
| Sangen-jaya | Local ↔ Express (jalur sama) | 0 | Peron seberang (対面乗り換え), hanya kalau express menyusul di sini |
| Futako-tamagawa | Garden ↔ River | 1 | Peron bersebelahan |
| Jiyugaoka | Harbor ↔ River | 2 | |
| Oimachi | River ↔ Bay | 3 | |
| Shibuya | Garden ↔ Loop | 5 | Stasiun labirin (lelucon tentang Shibuya) |

- **Posisi gerbong (乗車位置)**, mulai Lv3: strip 10 gerbong, dengan ikon 🪜 di gerbong yang paling dekat tangga ke jalur transfer. Naik di gerbong yang tepat **mengurangi waktu jalan kaki** (misalnya Shibuya 5 → 3 menit). Gerbong yang jauh menambah +1. Ini adalah kebiasaan nyata para commuter Tokyo, dan membuat pilihan kecil terasa pintar.
- **Kereta terhubung (接続待ち)**, Lv2+: kadang kereta transfer **menunggu** kereta datang yang terlambat ("Connecting train will wait"). Ini ditampilkan di papan sebagai 「接続」.

### 3.4 Kejadian (yang membuat puzzle berubah di tengah jalan)
| Kejadian | Efek | Muncul mulai |
|---|---|---|
| **Kereta penuh (満員)** | Express di jam sibuk kadang tidak bisa dinaiki dari stasiun tertentu → kamu harus menunggu kereta berikutnya. Ditandai 「混雑」 di papan **sebelumnya** (bisa dibaca dan dihindari) | Lv3 |
| **Penundaan sinyal (信号確認)** | Satu jalur terlambat +3–8 menit. Diumumkan lewat LED 「遅延」 dan ⚠ di peta **sebelum** atau **saat** kamu naik | Lv4 |
| **Gangguan berhenti total (運転見合わせ)** | Satu segmen jalur berhenti selama N menit → wajib memutar lewat jalur lain (振替輸送) | Lv5 |
| **Kereta lewat (通過)** | Kereta yang tidak berhenti di stasiunmu. Pemula sering salah pilih → papan menampilkan 「通過」 dengan jelas | Lv1 (pelajaran pertama) |
| **Pergantian peron (番線変更)** | Kereta berangkat dari peron lain → +1 menit jalan kaki kalau tidak memperhatikan pengumuman | Lv4 |
| **Express terakhir (最終急行)** | Setelah jam tertentu tidak ada lagi express | Lv5 |

**Aturan adil:** setiap kejadian **diumumkan** (LED, ikon ⚠, papan) paling lambat saat kamu masih bisa memilih alternatif. Solver (§9) memastikan selalu ada rute yang tiba tepat waktu **dengan informasi yang sudah diumumkan**, untuk setiap varian.

### 3.5 Rute "jebakan" yang terlihat bagus
Inti puzzle: rute yang **kelihatannya** tercepat sering tidak tercepat.
- Express kelihatan cepat, tapi berangkat 6 menit lagi, sedangkan Local berangkat sekarang dan disusul Express di Sangen-jaya → **naik Local, lalu pindah ke Express di peron seberang**.
- Lewat Shibuya terlihat paling pendek di peta, tapi transfer Shibuya 5 menit + Loop penuh. Lewat Oimachi lebih jauh, tapi transfernya cepat.
- Express penuh di jam sibuk → Semi-express yang lebih kosong justru tiba lebih dulu.

### 3.6 Jam saat merencanakan
| Level | Jam saat di peron |
|---|---|
| Lv1–3 | **Berhenti** selama kamu merencanakan (puzzle murni, santai) |
| Lv4–5 | Berjalan **pelan**: 1 menit permainan setiap 8 dtk nyata. Kereta yang ada di papan bisa berangkat tanpa kamu |

Opsi Settings **"Mode santai"** membuat jam selalu berhenti saat merencanakan di semua level (bintang tetap bisa didapat). Sesuai ide: bisa dimainkan sambil naik kereta sungguhan, berhenti di tengah, lalu lanjut.

### 3.7 Kondisi menang/kalah
- **Menang**: cap jam masuk (タイムカード) **≤ jam masuk kantor**.
- **遅延証明書**: kalau terlambat **dan** kamu naik kereta yang terkena penundaan resmi ≥ 5 menit, kamu mendapat surat keterangan terlambat → tetap ⭐1 (tapi tidak ⭐2). Lucu, dan mengajarkan budaya nyata.
- **Kalah**: terlambat tanpa surat → 「遅刻…」 + "X menit terlambat", lalu tombol retry. Layar hasil menunjukkan **rute terbaik** dari solver sebagai pelajaran (seperti replay cue di Seat Hunter).
- Jeda kapan saja. Kalau aplikasi ditutup di tengah level, keadaan Sim disimpan dan bisa dilanjutkan (Sim kecil dan bisa diserialisasi). Cocok untuk dimainkan di kereta yang sebentar lagi tiba di stasiunmu.

---

## 4. Lima Level

Jaringan (fiktif, terinspirasi barat daya Tokyo; nama stasiun asli, nama jalur buatan sendiri):

| Jalur | Warna | Stasiun (yang dipakai) | Jenis kereta |
|---|---|---|---|
| **Garden Line** (G) | Hijau toska | 渋谷 Shibuya · 池尻大橋 Ikejiri-Ohashi · 三軒茶屋 Sangen-jaya · 駒沢大学 Komazawa-daigaku · 桜新町 Sakura-shimmachi · 用賀 Yoga · 二子玉川 Futako-tamagawa · 溝の口 Mizonokuchi · 鷺沼 Saginuma | Local, Semi-express, Express |
| **River Line** (R) | Oranye | 溝の口 Mizonokuchi · 二子玉川 Futako-tamagawa · 自由が丘 Jiyugaoka · 旗の台 Hatanodai · 大井町 Oimachi | Local, Express |
| **Bay Line** (B) | Biru muda | 大井町 Oimachi · 品川 Shinagawa · 田町 Tamachi · 新橋 Shimbashi | Local, Rapid (melewati Tamachi) |
| **Harbor Line** (H) | Merah | 渋谷 Shibuya · 中目黒 Naka-meguro · 学芸大学 Gakugei-daigaku · 自由が丘 Jiyugaoka · 武蔵小杉 Musashi-kosugi | Local, Express, Limited express |
| **Yamanoze Loop** (Y) | Hijau (warna game) | 渋谷 Shibuya · 恵比寿 Ebisu · 目黒 Meguro · 五反田 Gotanda · 大崎 Osaki · 品川 Shinagawa · 田町 Tamachi · 新橋 Shimbashi | Local (jalur lingkar game ini) |

| Lv | Rute pagi | Jam masuk | Jalur | Elemen baru | Tema |
|---|---|---|---|---|---|
| 1 | **駒沢大学 → 渋谷**: "Local atau Express?" | 8:45 | G | Papan keberangkatan, 「通過」, ganti Local → Express di peron seberang Sangen-jaya. Tutorial drag rute | Pagi cerah |
| 2 | **用賀 → 恵比寿**: "Transfer pertama" | 8:45 | G, Y | Transfer di Shibuya (jalan kaki 5 menit), 接続 (kereta menunggu) | Pagi |
| 3 | **溝の口 → 品川**: "Dua jalan ke kantor" | 8:50 | G, R, B, Y | Dua rute yang sama-sama masuk akal (lewat Shibuya vs lewat Oimachi), **posisi gerbong**, kereta penuh 「混雑」 | Pagi, sungai Tama (pakai ulang tema river) |
| 4 | **鷺沼 → 五反田**: "Hujan dan sinyal" | 8:50 | G, R, B, Y | **Jam berjalan** di peron, 信号確認 +5 menit di Garden Line, 番線変更 | Hujan |
| 5 | **武蔵小杉 → 新橋**: "Jam sibuk, jalur berhenti" | 8:55 | Semua | 運転見合わせ di satu segmen (wajib memutar), express terakhir, transfer mepet (godaan 駆け込み) | Pagi oranye, jam sibuk |

- Tiap level punya **3 varian** (jam berangkat ±3 menit, kereta mana yang penuh, segmen mana yang terganggu) yang dipilih acak tiap main.
- **Contoh Lv1** (angka awal): kamu di Komazawa-daigaku jam 8:20. Local 8:21 tiba di Shibuya 8:29. Express tidak berhenti di Komazawa-daigaku (「通過」). Tapi Local 8:21 **disusul** Express di Sangen-jaya: turun di Sangen-jaya 8:23, pindah ke Express 8:24 di peron seberang, tiba di Shibuya 8:27. Jalan ke kantor 6 menit, jadi cap jam masuk 8:35 (Local saja) atau 8:33 (pindah ke Express). Jam masuk 8:45: kedua cara tepat waktu (⭐1), tapi hanya cara kedua yang optimal (⭐2).

**Target kesulitan** (diukur dengan bot, lihat §9):
- Lv1: bot `naive` (selalu naik kereta pertama, rute terpendek di peta) tepat waktu 3/3 varian.
- Lv3: `naive` tepat waktu ≤ 1/3. `greedy_express` (selalu menunggu express) ≤ 2/3.
- Lv5: hanya `solver` dan `planner` (membaca pengumuman dan merencanakan ulang) yang tepat waktu di semua varian. `planner` mendapat ⭐2 di ≥ 2/3 varian.
- Selisih antara rute optimal dan jam masuk: Lv1 ≥ 8 menit, Lv5 ≤ 3 menit.

---

## 5. Bintang ⭐⭐⭐

| Bintang | Syarat |
|---|---|
| ⭐ | **Tepat waktu**: cap jam masuk ≤ jam masuk kantor (atau terlambat dengan 遅延証明書) |
| ⭐ | **Pintar**: tiba paling lambat **1 menit** setelah rute terbaik yang mungkin dengan informasi yang diumumkan (dihitung solver, §9), **tanpa memakai hint** 💡 |
| ⭐ | **Sopan**: tidak pernah lari mengejar pintu yang menutup (駆け込み) |

Level berikutnya terbuka dengan 1 bintang (`GameState.is_level_unlocked`, sama dengan game lain). Layar hasil juga menampilkan statistik lucu: menit tersisa, jumlah transfer, langkah kaki (🚶 menit × 100).

---

## 6. Visual

- **Peta jalur** digambar dengan kode (`_draw()` di Control, tanpa gambar), gaya 路線図: garis tebal berwarna, sudut 45°/90°, lingkaran stasiun putih, stasiun transfer berbentuk kapsul, label JA (besar) + EN (kecil). Rute pilihanmu menyala dan beranimasi seperti "semut berjalan".
- **Kereta di peta**: kapsul kecil dengan warna jalur, bergerak halus di sepanjang garis. Kereta lain (yang bukan milikmu) juga terlihat redup, jadi pemain bisa melihat express menyusul local.
- **Papan keberangkatan**: font LED `DotGothic16` yang sudah ada, oranye = jam, hijau = jenis kereta, bergantian JA ⇄ EN (sama dengan LED Kakekomi dan Seat Hunter).
- **Strip gerbong**: 10 kotak dengan nomor, 🪜 di gerbong dekat tangga, 🧍 avatar dengan warna baju dari profil (`GameState.avatar_colors()`).
- **Transfer**: animasi kecil 2D orang berjalan di "denah stasiun" yang disederhanakan (garis peron + panah tangga), lama sesuai menit jalan kaki (dipercepat).
- **Hiasan 3D opsional (N6)**: saat naik kereta, jendela kecil di pojok menampilkan `TrainWorld` (cutaway, tanpa orang) dengan `Scenery` yang lewat. Bisa dimatikan untuk hemat baterai. Bukan bagian inti.
- **Tema** per level hanya mengubah warna latar, cuaca (titik hujan 2D di Lv4), dan langit pagi.
- **Ikon HUB**: `DrawIcon` kind baru `"transfer"` (dua garis jalur bersilangan + panah).

---

## 7. Suara (dibuat dari nol di `tools/gen_audio.py`)

| Suara | Catatan |
|---|---|
| Snap rute ke stasiun | "pi" pendek dan lembut (baru: `snap()`), pitch naik per stasiun |
| Pilih kereta | Pakai ulang `click` |
| Bel keberangkatan / pintu | Pakai ulang `depart`, `door`, `door_close` |
| Pengumuman 「まもなく」 / 遅延 | Pakai ulang `chime` (遅延: nada lebih rendah) |
| Cap jam masuk (タイムカード) | "ka-chunk" mekanis (baru: `stamp()`) |
| 遅延証明書 | Stamp + kertas (baru: `paper()`) |
| Langkah saat transfer | Pakai ulang `step` |
| Ambience | `station_loop` (di peron), `train_loop` (di kereta), `rain_loop` (Lv4) |
| Musik | Tidak ada selama bermain (santai, bisa dimainkan tanpa suara). Menu tetap `bgm_menu` |

---

## 8. Getaran (pakai `Haptics` yang sudah ada)

| Kejadian | Pola |
|---|---|
| Rute snap ke stasiun | `ui` (sangat ringan) |
| Pengumuman gangguan | `danger` |
| Pintu menutup tepat di depanmu (tertinggal kereta) | `push` |
| Cap jam masuk | `joint` |

Batas kelembutan yang sudah ada tetap berlaku.

---

## 9. Arsitektur Kode

```
minigames/transfer/
  NorikaeNetwork.gd   # jalur, stasiun (id, nama ja/en, posisi di peta), segmen, waktu tempuh, transfer (menit jalan kaki, gerbong 🪜)
  NorikaeTimetable.gd # membuat daftar keberangkatan dari pola (jenis, interval, pola berhenti, susulan 待避)
  NorikaeLevel.gd     # Resource: rumah, kantor, jam mulai, jam masuk, jalan ke kantor, jalur aktif, kejadian[], varian[], clock_mode
  NorikaeLevels.gd    # 5 level × 3 varian (class NorikaeLevels)
  NorikaeSim.gd       # LOGIKA MURNI: jam, posisi pemain (peron / di kereta / jalan kaki), rencana, naik/turun, kejadian, bintang, events[]
  NorikaeSolver.gd    # rute tercepat: Dijkstra di graf waktu (time-expanded) dengan informasi yang sudah diumumkan
  NorikaeBot.gd       # pemain komputer untuk tes: solver / planner / greedy_express / naive / idle
  MapView.gd          # peta 2D: gambar jalur, input drag/tap, rute, kereta bergerak
  DepartureBoard.gd   # papan LED 3 keberangkatan
  CarStrip.gd         # strip 10 gerbong + drag avatar
  NorikaeGame.gd/.tscn  # HUD, alur intro → rencana → naik → hasil, simpan/lanjut
  LevelSelect.gd/.tscn  # pola LevelSelect yang sama
```

- **Sim dipisah dari grafis** (pola `SeatSim` / `KakekomiSim`). API: `plan_route(legs)`, `choose_train(train_id)`, `choose_car(n)`, `go()`, `alight_next()`, `hold_run(on)`, `use_hint()`, `step(dt_real)` → `events` (`board`, `depart`, `arrive`, `announce`, `delay`, `full`, `platform_change`, `missed`, `transfer_start`, `transfer_end`, `office`, `finish`).
- **Solver** dipakai di tiga tempat: (1) menghitung **par** untuk bintang Pintar, (2) tombol hint 💡, (3) tes data (setiap varian harus bisa tepat waktu). Graf waktu: simpul = (stasiun, jalur, waktu), sisi = naik kereta / tunggu / jalan kaki. Ukurannya kecil (±20 stasiun × ±60 menit), jadi cepat.
- **Kejujuran solver**: kejadian baru "diketahui" solver setelah diumumkan, sama dengan pemain. Par = hasil terbaik untuk pemain yang **bereaksi dengan sempurna** terhadap pengumuman, bukan yang bisa melihat masa depan.
- Semua deterministik per (level, varian).
- Pendaftaran HUB di `GameState._register_minigames()`:
  `MiniGameInfo.create("transfer", "GAME_NORIKAE", "GAME_NORIKAE_DESC", "res://minigames/transfer/LevelSelect.tscn", Color("8b5cd6"), false, 5, "transfer")`.
- Terjemahan: semua key baru berawalan `NK_` di `translations/strings.csv` (en + ja).
- Format jam: `8:05` (24 jam, tanpa AM/PM) di kedua bahasa, seperti papan sungguhan.

---

## 10. Testing

- `tests/run_tests.gd` ditambah `test_norikae()`:
  - **Data jaringan**: setiap segmen punya waktu tempuh > 0, setiap jenis kereta berhenti di stasiun awal dan akhirnya, setiap stasiun transfer punya menit jalan kaki, nama stasiun ja + en.
  - **Jadwal**: keberangkatan berurutan, express tidak pernah berhenti di stasiun 「通過」, susulan 待避 benar-benar terjadi (express tiba setelah local di stasiun susulan dan berangkat lebih dulu).
  - **Solver**: rute tercepat untuk contoh kecil yang dihitung manual (termasuk contoh Lv1 di §4).
  - **Setiap varian adil**: solver tepat waktu dengan informasi yang diumumkan. Ada minimal 2 rute berbeda yang tepat waktu di Lv3+ (puzzle, bukan satu jawaban).
  - **Target kesulitan bot** (§4): `planner` tepat waktu di semua varian, `naive` gagal di Lv3+, `idle` selalu terlambat.
  - **Aturan**: 駆け込み menghilangkan bintang Sopan, hint menghilangkan bintang Pintar, 遅延証明書 hanya kalau keretamu benar-benar terlambat ≥ 5 menit, jam berhenti saat merencanakan di Lv1–3.
  - **Simpan/lanjut**: serialisasi Sim di tengah level lalu dilanjutkan memberi hasil yang sama.
- `tests/norikae_tune.gd`: tabel bot × level × varian (menit tersisa, transfer, bintang), seperti `seat_tune.gd`.
- `tests/smoke.gd`: buka Norikae, mainkan 5 level dengan bot `solver` sampai layar hasil, screenshot peta, papan, transfer, dan hasil.
- Terjemahan: key `NK_*` di en + ja (tes yang sudah ada otomatis mengecek).
- CI tidak perlu diubah.

---

## 11. Milestone

| # | Isi | Hasil yang bisa dicek |
|---|---|---|
| N0 | Rencana ini disetujui + jawaban pertanyaan terbuka | — |
| N1 | `NorikaeNetwork`, `NorikaeTimetable`, `NorikaeSolver` + tes data dan solver | Tes lulus, contoh Lv1 dihitung benar |
| N2 | `NorikaeSim` (jam, naik/turun, transfer, kejadian, bintang) + `NorikaeBot` + tabel tuning | Tabel bot |
| N3 | `MapView` (gambar peta, drag/tap rute, perkiraan tiba) + `DepartureBoard` | Bisa merencanakan Lv1 di PC |
| N4 | `NorikaeGame`: alur lengkap Lv1–2, intro/hasil (rute terbaik ditampilkan), slot HUB, LevelSelect, ikon `transfer`, terjemahan | Lv1–2 bisa dimainkan |
| N5 | Lv3–5 + varian, `CarStrip`, kejadian (penuh, 遅延, 番線変更, 見合わせ), jam berjalan Lv4–5, mode santai, simpan/lanjut | Alur lengkap 5 level |
| N6 | Suara baru, getaran, juice (kereta lain bergerak di peta, cap 遅延証明書, jendela 3D opsional) | APK test |
| N7 | Tuning dengan bot dan feedback dari HP asli, update README / docs / LICENSES, rilis APK | Link APK baru |

---

## 12. Pertanyaan Terbuka (punya default, jadi tidak menghalangi mulai)

1. **Nama**: "Norikae Dash!" (EN) / 「のりかえダッシュ！」 (JA)? *Default: ya, sejajar dengan "Tsurikawa!" dan "Kakekomi!".*
2. **Jalur**: idenya menyebut Shibuya dan Futako-tamagawa (jalur nyata Den-en-toshi). Rencana ini memakai **nama stasiun asli** tapi **nama jalur fiktif** (Garden, River, Harbor, Bay) supaya aman secara legal. *Default: fiktif seperti di atas.*
3. **Jam saat merencanakan**: berhenti di Lv1–3 dan berjalan pelan di Lv4–5 (rencana ini), atau selalu berhenti? *Default: seperti rencana, plus "Mode santai" di Settings.*
4. **3D**: cukup 2D (peta + papan), atau tambahkan jendela 3D kecil saat naik kereta? *Default: 2D dulu, jendela 3D opsional di N6.*
5. **Tarif (運賃)**: tambahkan biaya IC sebagai pertimbangan (misalnya bintang hemat)? *Default: tidak di v1, supaya puzzle tetap fokus ke waktu.*
6. **Endless mode** "Senin sampai Jumat": 5 pagi berturut-turut dengan gangguan acak, skor = total menit tersisa? *Default: nanti, setelah 5 level.*

---

## 13. Ide Cadangan (di luar scope v1)

- **Commuter pass (定期券)**: rute yang dicakup pass "gratis", rute lain bayar. Puzzle biaya vs waktu.
- **Teman sekantor**: dua avatar dengan rumah berbeda harus tiba bersamaan di stasiun pertemuan.
- **Kereta pertama (始発)**: menunggu satu kereta untuk dapat kursi (menyambung ke Seat Hunter).
- **Kartu stasiun**: kumpulkan cap (駅スタンプ) dari setiap stasiun transfer yang dipakai.

---

## 14. Status Implementasi

N1–N5 sudah dibuat (versi 0.4.0). Yang berbeda dari rencana di atas:

- **Jaringan**: semua jalur hanya berjalan ke arah kota (inbound), jadi tidak pernah perlu kembali. Karena itu kantor Lv4 dipindah dari Gotanda ke **Tamachi** (Gotanda hanya bisa dicapai dari Shibuya). River Line juga berhenti di Kaminoge dan Togoshi-koen, Harbor Line di Den-en-chofu. Jenis kereta: Local, Semi-express (G), Express (G, R, H), Rapid (B). Tidak ada Limited express.
- **Nama file**: `NorikaeMap.gd` (peta), `NorikaeBoard.gd` (papan LED, 4 baris), `NorikaeCars.gd` (strip gerbong). Semua digambar dengan `_draw()`.
- **Solver**: Connection Scan (semua kereta diurutkan menurut jam berangkat), bukan graf Dijkstra. Hasilnya sama, kodenya lebih pendek. **Par** = waktu tiba bot `planner` (memakai solver setiap kali ada pengumuman, tidak pernah lari), jadi par tidak bisa melihat masa depan.
- **Bot**: `planner`, `greedy` (rute terpendek di peta + kereta tercepat di rute itu), `naive` (kereta pertama yang lewat), `idle`. Tidak ada bot `solver` terpisah.
- **Kejadian**: `delay` (kereta yang berangkat dari stasiun X dalam rentang jam tertunda N menit), `suspend` (kereta berhenti di stasiun X, tidak lanjut), `full` (kereta jenis tertentu penuh di stasiun X, selalu diketahui, papan menulis 満員). Pengumuman muncul di LED, peta (⚠ +N) dan papan.
- **Jam**: berhenti saat merencanakan di Lv1–3. Di Lv4–5 tetap berjalan (1 menit game per 6 detik). Opsi Settings baru **"Norikae Dash!: hentikan jam saat merencanakan"** (`GameState.settings.norikae_relax`). Saat berjalan ke peron / menunggu: 0.45 dtk per menit, saat di kereta: 0.9 dtk per menit (time-lapse).
- **Kontrol**: tap atau drag dari stasiun ke stasiun di peta (tap stasiun yang sudah dilewati rute = memendekkan rute), tap baris papan = pilih kereta, tap gerbong = 乗車位置, tombol もどす / ヒント / 出発！ / II. Saat di kereta, tap stasiun berikutnya di peta = turun di sana. Saat menunggu, もどす berubah jadi やめる (kembali merencanakan).
- **駆け込み**: kereta yang hanya bisa dikejar dengan lari diberi tag 「走れば」 di papan. Kalau dipilih, tombol jadi 「走る！」, jalan kaki ×0.6, dan bintang Sopan hilang.
- **遅延証明書**: kalau terlambat tetapi pernah naik kereta yang terlambat ≥ 5 menit, hasilnya "遅延証明書で セーフ" (⭐ pertama tetap dapat, ⭐ Pintar tidak).
- **Layar hasil**: jam tiba, menit sisa / terlambat, jumlah transfer, menit jalan kaki, bintang, dan **rute terbaik pagi itu** (rute bot planner).
- **Suara baru (sintetis)**: `snap` (rute snap ke stasiun), `stamp` (遅延証明書), `paper` (pengumuman), fungsi `norikae()` di `tools/gen_audio.py`.
- **Tuning** (`tests/norikae_tune.gd`, menit sisa rute terbaik per varian / hasil bot greedy):

  | Lv | Rute | Jam masuk | Sisa (v0/v1/v2) | Greedy |
  |---|---|---|---|---|
  | 1 | 駒沢大学 → 渋谷 | 8:45 | 9 / 9 / 9 | tepat waktu, ⭐2 (tidak pindah ke Express) |
  | 2 | 用賀 → 恵比寿 | 8:45 | 7 / 7 / 7 | ⭐3 |
  | 3 | 溝の口 → 品川 | 8:50 | 6 / 6 / 6 | ⭐2 |
  | 4 | 鷺沼 → 田町 | 8:50 | 4 / 9 / 8 | ⭐3 / ⭐2 / ⭐2 |
  | 5 | 武蔵小杉 → 新橋 | 8:55 | 3 / 2 / 10 | terlambat / 遅延証明書 / ⭐2 |

  `run_tests.gd` mengecek: setiap varian tepat waktu ⭐3 untuk planner, varian tersulit tiap level 2–10 menit dan tidak lebih mudah dari level sebelumnya, greedy kehilangan bintang di ≥ 2/3 varian Lv3–5, dan diam tidak pernah tepat waktu.
- **Belum**: 接続 (kereta menunggu transfer), 番線変更, simpan/lanjut di tengah level, animasi denah transfer, jendela 3D saat naik kereta (N6), titik hujan 2D, tombol tahan untuk mempercepat waktu.
