# Panduan Aset yamanoze-line (Asset Guide)

Standar aset bersama untuk **semua** mini game di yamanoze-line: Tsurikawa!, Kakekomi!, dan game berikutnya.
Tujuannya agar semua game terlihat seperti satu produk: skala, warna, material, papan petunjuk, iklan, dan
properti stasiun yang sama.

> Kode standar ini ada di `shared/art/`:
> - `ArtStyle.gd`: warna, ukuran standar, preset material, teks.
> - `StationProps.gd`: properti stasiun siap pakai.
> - `MeshKit.gd`: alat mesh dan material dasar.
> - `Passenger.gd`: manusia.
>
> Tekstur dibuat oleh `tools/gen_textures.py`, suara oleh `tools/gen_audio.py`.
> Kalau panduan ini dan kode berbeda, **kode di `shared/art/` yang benar**. Perbarui dokumen ini bersamaan dengan kodenya.

---

## 1. Prinsip

1. **Gaya "stylized realistic".** Proporsi dan ukuran nyata (orang 1,7 m, pintu kereta 1,3 m), bentuk
   low-poly yang bersih, dan tekstur sederhana yang dibuat dengan kode. Tidak cartoon, tidak foto.
2. **Terbaca di HP 6" portrait.** Detail penting (tanda, panah, pintu target) harus jelas dari jarak 10–20 m
   di layar 720×1280. Teks di dunia 3D minimal ±0,07 m tinggi hurufnya.
3. **Semua orisinal.** Tidak ada logo, livery, nomor stasiun, maskot, atau melodi milik perusahaan kereta asli.
   Nama tempat atau stasiun nyata boleh, karena itu nama geografis. Semua merek di iklan fiktif.
4. **Semua dibuat dengan kode.** Mesh dari primitive atau `MeshKit`, tekstur dari `gen_textures.py`, suara dari
   `gen_audio.py`. Tidak ada file aset dari luar kecuali font OFL yang sudah terdaftar.
5. **Ringan untuk HP.** Lihat anggaran performa di §10.

## 2. Satuan, sumbu, dan orientasi

| Hal | Standar |
|---|---|
| Satuan | 1 unit = **1 meter** |
| Atas | +Y |
| Arah "depan" properti | **+Z**. Muka properti (teks, layar, iklan) menghadap +Z. |
| Titik asal properti lantai/dinding | Di lantai, di tengah sisi **belakang** (punggung menempel ke dinding di z = 0) |
| Titik asal properti gantung | Di titik gantung di **plafon**. Properti menggantung ke −Y. |
| Pasang di dinding kiri / kanan | `rotation.y = PI/2` (menghadap +X) / `-PI/2` (menghadap −X) |
| Passenger | Pivot di kaki, menghadap −Z (bawaan `Passenger.gd`) |
| Kakekomi | Maju = −Z, jalur x = lane × 1,3, lantai y = `level.height_at(s)` |
| Tsurikawa | Posisi lewat `Scenery._frame(s, x, y, yaw)`. Properti yang menghadap rel memakai `yaw = -side·PI/2`. |

## 3. Ukuran standar (meter)

Konstanta ada di `ArtStyle`.

| Benda | Ukuran | Konstanta |
|---|---|---|
| Tinggi orang dewasa | 1,55–1,8 (skala Passenger 0,94–1,06) | `PERSON_H = 1.7` |
| Plafon koridor/concourse | 3,1 | `CEILING_H` |
| Lebar badan kereta | 2,9 | `CAR_W` |
| Pintu kereta (lebar) / jarak antar pintu | 1,3 / 5,0 | `CAR_DOOR_W`, `CAR_DOOR_PITCH` |
| Pusat poster/iklan dari lantai | 1,55 | `POSTER_Y` |
| Tepi bawah papan gantung | ≥ 2,4 (kamera lewat di bawahnya ±2,3) | `SIGN_Y` |
| Panel dinding bawah (wainscot) | 1,1 | `WAINSCOT_H` |
| Pita warna stasiun | 0,08 tinggi, tepat di atas wainscot | `BAND_H` |
| Pegangan tangan (handrail) | 0,85 | `HANDRAIL_Y` |
| Iklan backlit dinding | 1,6 × 0,8 | `StationProps.lightbox_ad` |
| Poster cetak | 0,7 × 1,05 | `StationProps.poster` |
| Peta jalur / jadwal | 2,0 × 1,0 / 0,6 × 0,9 | `route_map()`, `timetable()` |
| Mesin minuman | 0,95 × 1,83 × 0,72 | `vending_machine()` |
| Mesin tiket | 0,74 × 1,5 × 0,6 per unit | `ticket_machines(n)` |
| Loker koin | 1,84 × 1,9 × 0,55 | `lockers()` |
| Bangku | 1,8 × 0,45 tinggi duduk | `bench()` |
| Tiang listrik jalan | 9,0 | `utility_pole()` |

**Kamera Kakekomi** ada di ketinggian ±2,3 dan x ≤ 0,72. Benda gantung di tengah koridor harus berada
di atas 2,4. Kalau lebih rendah, letakkan di dekat dinding (|x| ≥ 1,7).

## 4. Palet warna

Semua warna ada di `ArtStyle` dan `UI`. **Jangan menulis kode warna baru langsung di game.** Tambahkan
dulu ke `ArtStyle` bila memang perlu warna baru.

### 4.1 Jalur fiktif kita: "やまのぜ線 Yamanoze Line" (jalur lingkar, plesetan Yamanote)

| Peran | Warna | Konstanta |
|---|---|---|
| Warna jalur (garis kereta, papan nama, peta) | `#7cc242` hijau limau | `LINE_GREEN` |
| Garis aksen kereta, kuning | `#f2c230` | `LINE_YELLOW` |
| 外回り Outer Loop | `#ffa630` oranye | `EXPRESS` |
| 内回り Inner Loop (LED) | `#5df29b` hijau muda | `LOCAL` |

### 4.2 Pita warna stasiun

Setiap stasiun punya warna sendiri di dinding, lewat `ArtStyle.station_band(n)` yang berputar urut:
biru `#2f9be0`, oranye `#e8743b`, hijau `#1b9a5a`, ungu `#8e5bb8`, merah `#d94a4a`, kuning `#f2c230`.

### 4.3 Signage (gaya stasiun Jepang)

| Jenis | Latar | Teks | Contoh |
|---|---|---|---|
| Petunjuk arah (gantung) | `SIGN_DARK #1f2933` | putih | 改札口 Ticket Gates |
| Keluar (出口) | `SIGN_EXIT #f2c230` kuning | `#1f2933` | 出口 A1 Exit A1 → |
| Papan LED | `LED_BG #15191d` | oranye `#ffa630` / hijau `#5df29b` | 外回り 渋谷 |
| Darurat / api | `FIRE_RED #d83a2e` | putih | 消火器, 非常停止 |
| Papan nama stasiun (駅名標) | putih | tinta `#1f2933` + garis `LINE_GREEN` | 渋谷 / Shibuya |

### 4.4 Permukaan

| Permukaan | Warna dasar | Tekstur |
|---|---|---|
| Dinding keramik | `#f6f4ee` | `wall_tile` (1,2 m per ulangan) |
| Wainscot enamel | `#f2f2ef` | `wall_panel` (1,2 m) |
| Plafon akustik | putih | `ceiling_panel` (1,2 m) |
| Lantai concourse | putih | `station_tiles` (2,4 m) |
| Lantai peron | `#c8c6c0` | `concrete` (2,5 m) |
| Garis kuning taktil | putih × tekstur | `tactile` |
| Stainless | `#c3c8cd` | tanpa tekstur |
| Cat baja | `#6b737a` | tanpa tekstur |
| Kaca | `#1b2630` **opak** | tanpa tekstur |

## 5. Tekstur

- **Sumber.** Hanya dari `tools/gen_textures.py` (Pillow dan font OFL proyek). Seed acak tetap supaya hasilnya
  sama setiap kali dijalankan. **Fungsi baru ditambahkan di akhir `main()`** agar tekstur lama tidak berubah.
- **Ukuran.** Pangkat dua, maksimal **512 px**: material 128–256 px, iklan 512×256, poster 256×384.
- **Densitas.** ±100–200 px per meter untuk permukaan yang dekat kamera. Tulis ukuran fisiknya di docstring
  fungsi, misalnya "256 px = 1,2 m".
- **Tileable.** Tekstur permukaan harus bisa diulang tanpa sambungan. Pakai `ArtStyle.surface(nama, warna, meter_per_ulangan)`,
  yang memakai triplanar world-space sehingga tidak perlu UV.
- **Penamaan:**

  | Awalan | Isi | Contoh |
  |---|---|---|
  | *(tanpa awalan)* | material permukaan | `wall_tile`, `concrete`, `ballast` |
  | `ad_` / `adw_` | iklan di dalam kereta (samping / atas jendela) | `ad_coffee` |
  | `adl_` | iklan **backlit** besar di stasiun (512×256) | `adl_soda` |
  | `poster_` | poster cetak portrait | `poster_manners` |
  | `facade_` | fasad gedung | `facade_office` |
  | lain-lain | papan informasi dan muka mesin | `route_map`, `timetable`, `fare_chart`, `ticket_machine`, `vending_front`, `lockers`, `shop_front` |

## 6. Iklan dan poster

- **Merek fiktif saja**, misalnya NAMI 9, くもソーダ, ひかり塾, YAMA MART, Cafe Komorebi, PIXEL TRAIN.
  Jangan ada kemiripan dengan logo atau merek nyata.
- **Isi ramah keluarga.** Tidak ada alkohol, rokok, judi, politik, atau orang dan karakter nyata.
- **Dua bahasa.** Judul besar bahasa Jepang, sub-judul kecil bahasa Inggris (atau sebaliknya).
- **Komposisi iklan backlit (512×256):** ilustrasi sederhana di satu sisi, judul besar 48–64 px, sub-judul 20–26 px,
  satu aksen (harga "burst", logo bulat, atau QR palsu).
- **Kategori yang ada:** gawai, minuman, museum, wisata, sekolah, roti, game, properti.
  Rotasi lewat `StationProps.ADS`.
- **Poster cetak** (`POSTERS`) untuk manner (かけこみ乗車はおやめください), wisata, dan festival.
- **Material:** iklan backlit memakai `ArtStyle.backlit()`, yaitu **unshaded**, supaya warnanya tidak pucat.
  Poster cetak memakai `ArtStyle.printed()`.

## 7. Material: aturan teknis

| Aturan | Alasan |
|---|---|
| Selalu pakai `MeshKit.mat()` / preset `ArtStyle` (di-cache) | Satu warna = satu material, jadi lebih sedikit state change di HP |
| **Metallic ≤ 0,3 di dalam ruangan** | Tidak ada reflection probe. Metallic tinggi dirender hitam. |
| **Jangan pakai kaca transparan besar.** Pakai `glass_dark()` yang opak. | Transparansi besar salah urut di renderer Mobile dan muncul sebagai "baji" hitam |
| Benda tipis bentuk kerucut/terbuka (payung) | `duplicate()` material lalu `cull_mode = CULL_DISABLED`. Jangan ubah material cache. |
| Lampu plafon `light()` (energi 2,2), LED `led()` (1,6) | Level terang konsisten antar game |
| Iklan/layar menyala memakai `backlit()` (unshaded, 1,0) | Warna cetakan tetap akurat |
| Quad datar (poster, stiker): `cast_shadow = OFF` | Bayangan tidak berguna dan mahal |
| Teks 3D lewat `ArtStyle.label()` / `label_h()` | Font M PLUS Rounded, `double_sided = false`, tidak di-shade |

## 8. Pencahayaan per tema

| Tema | Latar | Ambient | Matahari | Kabut |
|---|---|---|---|---|
| Pagi / sungai (luar) | ProceduralSky biru | COLOR `#eef2f6` 0,7 | 0,9, `#fff1dd` | 0,004 |
| Hujan | Sky kelabu | COLOR `#dde3ea` 0,75 | 0,35 | 0,018, `#9aa2aa` |
| Bawah tanah | Color `#20242a` | COLOR `#eef3ff` 0,75 | 0,3 | – |
| Jam sibuk (rush) | Color `#20242a` | COLOR `#fff6e8` 0,75 (hangat) | 0,3 | – |
| Dalam kereta (Tsurikawa) | Sky | SKY 0,45 | 1,0 + bayangan 40 m | 0,0025 |

Tone mapping untuk semua: **Filmic, exposure 0,9–0,95, white 3,0**.
Di dalam ruangan **wajib memakai `AMBIENT_SOURCE_COLOR`**, karena ambient dari sky membuat plafon kehijauan.

## 9. Manusia (Passenger)

- Selalu memakai `shared/art/Passenger.gd`, dengan `build(opts)`. Pilihan: `body`, `suit`, `shirt`, `tie`, `skin`,
  `hair`, `hair_style`, `seated`, `pose`, `backpack`, `bag_color`, `height`, `umbrella`, `cap`, `cane`, `stoop`.
- Penumpang acak memakai `Scenery._random_commuter(rng)`: setelan gelap, kemeja terang, sesekali ransel.
- Animasi jalan atau lari lewat `walk_cycle(phase, amount, run)`.
- NPC yang duduk atau menunggu menghadap ke arah yang masuk akal: ke lorong kereta atau ke rel. **Jangan menghadap tembok atau jendela.**

## 10. Anggaran performa (HP kelas menengah)

| Hal | Batas |
|---|---|
| Properti kecil | `ArtStyle.finish_prop()`: tidak digambar lewat **48 m** (`PROP_RANGE`) |
| Ukuran tekstur | ≤ 512 px. Total tekstur baru per game ≤ 8 MB VRAM. |
| Partikel | ≤ 500 (hujan Kakekomi: 420) |
| Bayangan | Hanya satu DirectionalLight. Matikan untuk quad dan benda kecil. |
| Benda berulang (tiang, pohon, bantalan rel) | `MultiMesh` (lihat `Scenery._put`) |
| NPC | Disembunyikan di luar jendela pandang (Kakekomi: s−10 … s+46) |
| Transparansi | Hanya untuk benda kecil (hujan, efek). Bukan dinding atau kaca besar. |

## 11. Katalog `StationProps`

| Fungsi | Isi |
|---|---|
| `lightbox_ad(tex, w, h, y)` | Iklan backlit berbingkai stainless |
| `poster(tex, w, h, y)` | Poster cetak berbingkai |
| `route_map()` / `timetable()` | Peta jalur lingkar Yamanoze / jadwal keberangkatan |
| `extinguisher()` / `aed()` | Kotak pemadam merah dengan lampu alarm / kotak AED |
| `lockers()` | Loker koin 4×4 dengan judul |
| `ticket_machines(n)` | Mesin tiket dengan layar menyala, tabel tarif backlit, dan judul きっぷうりば |
| `vending_machine(warna)` | Mesin minuman dengan muka menyala dan tempat sampah kaleng |
| `bins()` | Tempat sampah 3 jenis (もえるゴミ / びん・かん / ペットボトル) |
| `bench(len, warna)` | Bangku dengan bilah dan kaki stainless |
| `emergency_button()` | Tombol 非常停止 untuk peron |
| `pillar(w, h, ad)` | Pilar keramik dengan pelindung sudut, opsional dibalut iklan |
| `hanging_sign(teks…)` / `exit_sign(teks)` | Papan gantung gelap / papan keluar kuning |
| `clock()` | Jam gantung dua muka (menunjukkan 8:12, jam sibuk pagi) |
| `cctv()` / `speaker()` | Kamera plafon / pengeras suara |
| `platform_number(n)` | Papan bulat nomor peron |
| `shop_front(w)` | Deretan toko fiktif dengan kanopi |
| `utility_pole(h)` | Tiang listrik beton dengan trafo dan pelindung kuning-hitam |

### Aturan penataan stasiun

- **Dinding koridor:** setiap ±3,4 m isi iklan backlit (±50%), poster, tempat sampah, pemadam, peta, AED,
  atau mesin minuman. Sisakan area kosong untuk properti khusus (lihat `KakekomiStation._reserve_walls`).
- **Sebelum gerbang tiket:** mesin tiket dengan tabel tarif di kanan, loker dan peta jalur di kiri, jam, dan jendela staf.
- **Plafon:** speaker setiap ±10 m, CCTV setiap ±17 m, satu papan 出口 kuning di koridor panjang.
- **Peron:** papan nama stasiun, nomor peron, jam, bangku dengan tempat sampah, mesin minuman berpasangan,
  jadwal, tombol darurat, dan iklan backlit di dinding atau pagar.
- **Jalan:** toko di lantai dasar gedung, tiang listrik dengan kabel, mesin minuman di trotoar, dan lampu jalan.

## 12. Audio (ringkas)

- SFX `.wav` dan loop `.ogg`, semuanya disintesis oleh `tools/gen_audio.py`. **Melodi orisinal**, bukan melodi stasiun asli.
- Volume dasar: SFX −6 sampai −10 dB, loop ambience −12 sampai −18 dB.
  Loop memakai kanal `AudioManager` (`main`, `amb`, `rain`).

## 13. Checklist aset baru

1. [ ] Ukuran nyata sesuai §3. Orientasi dan titik asal sesuai §2.
2. [ ] Warna dari `ArtStyle` dan material dari preset. Metallic ≤ 0,3 dan tidak ada kaca transparan besar.
3. [ ] Tekstur dibuat di `gen_textures.py` (ditambahkan di akhir `main()`), ≤ 512 px, ukuran fisiknya ditulis.
4. [ ] Teks dua bahasa dan merek fiktif. Tidak ada logo atau melodi asli.
5. [ ] Properti kecil memakai `finish_prop()`, quad datar tanpa bayangan.
6. [ ] Bisa dipakai game lain? Kalau ya, taruh di `shared/art/StationProps.gd`, bukan di folder game.
7. [ ] `assets/LICENSES.md` dan layar Credits diperbarui.
8. [ ] `godot --headless -s tests/run_tests.gd` lolos (termasuk cek semua skrip ter-parse) dan smoke test OK.
