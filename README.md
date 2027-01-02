# KIASA

Persiapan kontrol kehamilan yang disusun agen AI, disetujui Ibu, dan diverifikasi klinik.

Karya untuk GDGoC IPB Tech League 2026, cabang *Software Development*.

- **Aplikasi KIASA** (Flutter, Android dan web) untuk Ibu dan pendamping yang ia pilih.
- ***Care Monitor*** (web) untuk dokter dan operator verifikasi klinik.
- **Layanan** (Node.js), satu-satunya jalur untuk masuk, izin, dan penulisan data. Data disimpan di Cloud Firestore.

**Semua orang dan catatan di sini fiktif.** KIASA tidak memberi diagnosis, saran klinis, atau skor risiko, dan belum diperiksa untuk dipakai pada pasien sungguhan.

Pratinjau tanpa masuk: <https://kiasa-demo.vercel.app/preview/>

## Fitur utama

1. **Kirana menyusun persiapan kontrol.** Agen membaca tiga data dengan alat yang hanya bisa membaca: jadwal, izin, dan persiapan saat ini. Lalu ia memecah tujuan menjadi perjalanan, pendamping, dan pengingat.
2. **Ibu memegang keputusan.** Usulan diperiksa aturan tetap di server, lalu Ibu menyetujui usulan yang persis itu. Kalau datanya berubah, persetujuan batal. Persetujuan yang dikirim ulang tidak menulis apa pun.
3. **Rencana menyesuaikan kendala.** Kalau kendaraan batal atau waktunya bentrok, Kirana menyusun ulang dan tetap meminta persetujuan baru.
4. **Klinik memverifikasi sendiri.** Dokter mencatat kunjungan dan operator verifikasi klinik mencocokkan bukti serta memverifikasinya secara administratif. Kirana tidak punya alat untuk keduanya.
5. **Buku KIA yang bisa dibawa.** Ibu melihat riwayat, memilih catatan untuk PDF *Care Passport*, dan bisa menutup akses klinik kapan saja.
6. **Tumbuh minggu ini.** Ilustrasi dan catatan singkat untuk minggu 4 sampai 40, mengikuti umur kehamilan yang tercatat. Isinya dirangkum dari sumber yang disebut di layar dan **belum ditelaah tenaga kesehatan**.

Setiap usulan diberi label. "AI langsung" berarti disusun model Gemma atau Gemini. "Aturan tetap · tanpa AI" berarti disusun aturan karena model mati, tidak tersedia, atau usulannya ditolak pemeriksaan.

**Pertanyaan dan tanda bahaya.** Kolom tanya mencocokkan kata dengan aturan tetap di ponsel. Ketikan tidak dikirim ke model. Kata tanda bahaya dicocokkan lebih dulu, lalu KIASA mengutip Buku KIA 2024 beserta halamannya. **Daftar kata pemicunya belum diperiksa tenaga kesehatan.** Tombol 119 hanya simulasi dan tidak pernah menelepon.

Repositori ini salinan bersih dari repositori pengembangan privat tim, yang dimulai 14 Desember 2026. Commit-nya disusun ulang per bagian pada 31 Desember 2026, jadi tanggalnya bukan tanggal pengerjaan.

## Contoh penggunaan

Alur berikut berlaku untuk [demo web KIASA](https://kiasa-demo.vercel.app/preview/) terbaru. APK dan kode sumber di repositori ini masih dapat berbeda versinya.

1. Buka **[Aplikasi Ibu](https://kiasa-demo.vercel.app/mobile/)**, pilih **Pasien**, **Coba data contoh**, lalu **Sari, ibu**. Setiap pengunjung mendapat salinan data sendiri.
2. Di **Kirana**, buka usulan persiapan kontrol, periksa tugas dan pengingatnya, lalu setujui.
3. Di Profil, buka **Pindah ke halaman Dimas**. Dimas hanya melihat tugas yang telah disetujui Sari. Laporkan tugasnya, lalu kembali ke Sari.
4. Jika ada kendala, misalnya kendaraan batal, laporkan melalui Kirana. Tinjau dan setujui kembali rencana penggantinya; jadwal kontrol dari klinik tidak diubah oleh Kirana.
5. Laporkan kehadiran saat kontrol. Di **Profil**, pastikan izin Puskesmas Melati aktif, kemudian salin **Kode keluarga**.
6. Buka **[Care Monitor](https://kiasa-demo.vercel.app/)**. Masuk sebagai **dr. Ratih, Sp.OG**, tekan **Tambah pasien**, masukkan kode keluarga, lalu buka data pasien dan catat kunjungannya. Masuk kembali melalui akun **Mira, Operator Verifikasi Klinik**, tambahkan keluarga dengan kode yang sama, dan verifikasi bukti kunjungan tersebut.
7. Kembali ke aplikasi. Kunjungan terverifikasi muncul di linimasa dan dapat dipilih untuk *Care Passport*. Matikan izin Puskesmas di Profil; akses berikutnya oleh petugas ditolak.

## Akun demo

| Peran | Tempat masuk | Kata sandi |
|---|---|---|
| Sari, salinan milik pengunjung | Aplikasi, **Coba data contoh** lalu **Sari, ibu** | Tidak perlu |
| Dimas, di salinan yang sama | Aplikasi, **Coba data contoh** lalu **Dimas, keluarga** | Tidak perlu |
| Ibu baru, mulai dari kosong | Aplikasi, **Coba data contoh** lalu **Ibu baru** | Tidak perlu |
| Sari, akun bersama | Aplikasi, nama akun `sari` | Dilampirkan tim |
| Dimas, akun bersama | Aplikasi, nama akun `dimas` | Dilampirkan tim |
| dr. Ratih, Sp.OG | *Care Monitor* | Dilampirkan tim |
| Mira, Operator Verifikasi Klinik | *Care Monitor* | Dilampirkan tim |

**Kewenangan petugas.** dr. Ratih mencatat kunjungan dan data pemeriksaan. Mira mencocokkan bukti dan melakukan verifikasi administratif tanpa mengubah hasil atau memberi penilaian klinis. Mira dapat melihat status akun klinik, tetapi tidak dapat mengubah akun, peran, atau kata sandi. Keduanya hanya dapat mengakses keluarga yang telah memberikan izin.

**Menambah pasien kedua.** Pilih **Ibu baru** di aplikasi dan isi data contoh. Buka Profil, aktifkan izin Puskesmas Melati, lalu salin kode keluarga. Di *Care Monitor*, masuk sebagai dr. Ratih, tekan **Tambah pasien**, masukkan kode tersebut, dan buka pasien baru. Ratih dapat mencatat jadwal kontrol awal pada contoh ibu baru; Kirana kemudian menyiapkan usulan untuk disetujui. Pendaftaran akun ibu permanen belum diaktifkan pada demo web.

## Teknologi

| Bagian | Teknologi |
|---|---|
| Aplikasi | Flutter 3.50.3, Dart 3.14.3, paket `http` dan `material_ui` |
| *Care Monitor* | HTML, CSS, dan JavaScript tanpa *framework* |
| Layanan | Node.js 24, `pdf-lib` 1.17.1, `@pdf-lib/fontkit` 1.1.1 |
| Identitas dan data | Firebase Authentication, Cloud Firestore |
| Agen AI | Cloudflare Workers AI `gemma-4-26b-a4b-it`, atau Gemini API `gemini-3.5-flash-lite`, dengan *function calling* |
| *Hosting* | Vercel Hobby |

```mermaid
flowchart LR
  Ibu[Aplikasi KIASA] --> L[Layanan Node.js]
  Klinik[Care Monitor] --> L
  L -->|baca dan tulis atomik| F[(Firestore)]
  L -->|tiga alat baca, satu alat usul| K[Kirana · Gemma]
  K -->|usulan| P{Pemeriksaan aturan}
  P -->|lolos| S[Persetujuan Ibu]
  P -->|ditolak atau model mati| A[Aturan tetap]
  A --> S
  S -->|disetujui| L
```

Aplikasi tidak pernah mengakses basis data secara langsung. Model tidak menerima nama, nomor rekam medis, atau hasil pengukuran, dan tidak punya jalur untuk menulis.

## Prasyarat

- Windows 10 atau 11 dengan PowerShell
- Node.js 24
- Java 21, untuk emulator Firebase dan Android
- Google Chrome, untuk pengujian antarmuka
- Python 3 dengan paket `websocket-client`, untuk skrip pengemasan dan pengujian antarmuka
- Android SDK, hanya untuk membangun APK

## Variabel lingkungan

Isi di pengaturan *hosting*, jangan pernah di repositori. Untuk menjalankan secara lokal tidak ada yang perlu diisi.

| Variabel | Nilai |
|---|---|
| `KIASA_PROJECT` | ID proyek Firebase |
| `KIASA_WEB_API_KEY` | Kunci API web Firebase |
| `KIASA_SERVICE_ACCOUNT` | JSON akun layanan dengan peran Cloud Datastore User saja |
| `KIASA_STORE` | `hosted` |
| `NODEJS_HELPERS` | `0` |
| `KIASA_ORIGIN` | Hanya untuk domain sendiri |
| `KIASA_DEMO_RESET` | `1` agar contoh bisa dimulai ulang |
| `GEMINI_API_KEY` | Kunci Gemini, hanya di server |
| `KIASA_CF_TOKEN`, `KIASA_CF_ACCOUNT` | Token dan ID akun Cloudflare Workers AI. Kalau keduanya terisi, Kirana memakai Gemma 4 26B sebagai pengganti Gemini |
| `KIASA_AI_CALLS` | Batas panggilan model per hari |
| `KIASA_AI_TOTAL` | Batas panggilan model seumur pemasangan |
| `KIASA_JUDGE_CODE` | Opsional, 16 sampai 64 huruf atau angka. Pengunjung dari tautan `/mobile/#juri=KODE` boleh memakai model. Kosong berarti semua pengunjung tanpa sandi memakai aturan tetap |
| `KIASA_SPACE` | Hanya untuk pemasangan kedua, memisahkan datanya |

Model hanya dipanggil kalau kunci dan kedua batas terisi. Selain itu Kirana memakai aturan tetap dengan label yang sesuai.

## Memulai

```powershell
npm ci
```
```powershell
scripts/bootstrap-flutter.ps1
```
```powershell
scripts/bootstrap-firebase.ps1
```
```powershell
cd app; ../scripts/flutter.cmd pub get; cd ..
```
```powershell
scripts/integrated.ps1 -Build
```

Tentukan empat kata sandi demo saat diminta. Lalu buka `http://127.0.0.1:18761/mobile/` untuk aplikasi dan `http://127.0.0.1:18761/` untuk *Care Monitor*.

**Memasang APK.** Unduh APK dari halaman *Releases*, buka di ponsel Android 7 ke atas (64-bit), lalu izinkan pemasangan dari sumber tersebut saat diminta.

**Memasang di server.** `python scripts/bundle.py` menulis paket Vercel ke `.local/release/service`. `scripts/hosted.ps1 -Setup` memeriksa izin akun layanan dan membuat akun demo.

**Membangun APK.**

```powershell
cd app; ../scripts/flutter.cmd build apk --release --target-platform android-arm64 --dart-define=KIASA_ORIGIN=https://alamat-server
```

### Pengujian

| Perintah | Cakupan |
|---|---|
| `scripts/integrated.ps1 -Check` | Regresi penuh: HTTP, kedua antarmuka di Chrome, konkurensi, mulai ulang. 711 pemeriksaan |
| `scripts/integrated.ps1 -Kirana` | Alur agen dan semua penolakannya, dengan model tiruan. 180 pemeriksaan |
| `scripts/integrated.ps1 -Household` | Data keluarga, pengunjung terpisah, kode keluarga, dan jadwal kontrol Ibu baru. 231 pemeriksaan |
| `../scripts/flutter.cmd test` di folder `app` | 154 uji aplikasi, termasuk tampilan pada lebar 320 sampai 412 dp. Jalankan setelah `scripts/integrated.ps1`, yang menyiapkan katalognya. Tanpa berkas Buku KIA 2024, uji kutipan buku dilewati |
| `scripts/hosted.ps1 -Ai -Origin https://alamat-uji` | Delapan skenario dengan model sungguhan di pemasangan uji |

Rekaman uji Gemma 4 26B, 28 Desember 2026, di pemasangan uji yang terpisah: 9 dari 11 usulan disusun model pada [uji pertama](evidence/release/hosted-live-2026-12-28T071647.json), lalu 11 dari 11 pada [uji ulang](evidence/release/hosted-live-2026-12-28T073412.json) setelah Kirana boleh memperbaiki satu usulan dan mengulang satu panggilan. Tidak ada perubahan tanpa persetujuan di keduanya.

Di situs demo, Gemma aktif lewat tautan khusus juri. Pengunjung lain tanpa sandi, termasuk di APK, memakai aturan tetap. Satu usulan contoh di sana [lulus](evidence/release/demo-live-20261228T105813.json) pada 28 Desember 2026: 3 panggilan, 14,4 detik, satu panggilan macet lalu diulang.

Rekaman uji Gemini 28 Desember 2026, di pemasangan uji yang terpisah: 8 dari 8 skenario sesuai harapan, 11 dari 11 usulan disusun model, 22 panggilan, dan tidak ada perubahan tanpa persetujuan. [Hasil lengkap](evidence/release/hosted-live-2026-12-28T052556.json). Percobaan pertama berhenti karena kesalahan skrip uji, dan [catatannya](evidence/release/hosted-live.json) tetap disimpan.

## Lisensi dan atribusi

Hak cipta © 2026 Tim WaRaSuKo. **Semua hak dilindungi. Repositori ini bukan *open source*.**

- Repositori ini publik supaya dewan juri dan panitia GDGoC IPB Tech League bisa memeriksa, membangun, dan menguji karya ini.
- Penggunaan lain, termasuk menyalin ke karya lain dan penggunaan komersial, memerlukan izin tertulis dari tim. Rinciannya di [LICENSE](LICENSE).
- Pengguna GitHub tetap punya hak terbatas menurut [Ketentuan Layanan GitHub](https://docs.github.com/en/site-policy/github-terms/github-terms-of-service), termasuk melihat dan membuat *fork*.
- Bahan pihak ketiga tetap milik pemiliknya dan mengikuti lisensinya sendiri. Daftarnya ada di [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

**Atribusi.**

- *Font* Outfit di bawah SIL Open Font License 1.1. *Font* Roboto dan Material Symbols di bawah Apache License 2.0. Flutter di bawah BSD 3-Clause. `pdf-lib` dan `@pdf-lib/fontkit` di bawah MIT.
- Struktur catatan dan kutipan pendek mengacu pada [Buku KIA 2024](https://kesprimkom.kemkes.go.id/assets/uploads/contents/others/Buku_KIA_2024.pdf), Kementerian Kesehatan RI. Halaman bukunya tidak disertakan. Tiap topik di aplikasi menautkan ke lembar yang sama di PDF resmi Kemenkes dan ke halaman Ayo Sehat. Di repositori ini, 106 pertanyaan perkembangan anak diganti dengan nomor butir dan halamannya, sedangkan situs demo dan APK menampilkan kalimat aslinya.
- Catatan Tumbuh dirangkum dari NHS, Mayo Clinic, Cleveland Clinic, MedlinePlus, MSD Manual, UNSW Embryology, dan Perinatology.com. Alamatnya ada di [data catatan](fixtures/tumbuh-data.json).
- Logo ibu dan bayi digambar ulang menjadi vektor dari gambar yang diberikan pemilik proyek. Pembuat gambar asalnya belum terkonfirmasi, jadi tim belum mengklaim hak atas bentuknya.
- Gambar bayi, anak, ibu, Dimas, buku, kalender, dan bunga dibuat dengan kode untuk KIASA. Sumber sembilan gambar terbaru ada di [scripts/gambar](scripts/gambar). Gambar itu ilustrasi, bukan acuan medis.

**Alat bantu AI.** OpenAI Codex dan Anthropic Claude Code dipakai untuk riset, implementasi, pengujian, *debugging*, dan dokumentasi. Gemma 4 26B dan Gemini 3.5 Flash-Lite dipakai sebagai agen di dalam aplikasi. Tim bertanggung jawab atas keputusan produk, pemeriksaan kode, dan keasliannya.

**Batasan.** Belum diuji dengan pasien atau tenaga kesehatan. Tidak semua bagian Buku KIA tercakup.
