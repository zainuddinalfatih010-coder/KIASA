# Bahan pihak ketiga

Bahan di bawah ini bukan milik tim. Pemberitahuan di [LICENSE](LICENSE) tidak berlaku untuknya.

## Disertakan di repositori ini

| Bahan | Tempat | Pemilik | Ketentuan |
|---|---|---|---|
| *Font* Outfit | `app/assets/type/outfit-*.ttf` | The Outfit Project Authors | SIL Open Font License 1.1, [teks](app/assets/type/outfit_license.txt) |
| *Font* Roboto | `app/assets/type/roboto-regular.ttf` | Google | Apache License 2.0, [teks](app/assets/type/roboto_license.txt) |
| Garis ikon Material Symbols | `fixtures/tumbuh-ikon.json`, `app/lib/growth_data.dart` | Google | Apache License 2.0, [teks yang sama](app/assets/type/roboto_license.txt). Garisnya diubah menjadi data gambar |
| Bentuk ibu dan bayi pada logo | `design/logo`, ikon aplikasi dan web, `app/assets/kelopak/wordmark.webp` | Belum terkonfirmasi | Diberikan pemilik proyek sebagai gambar. Asalnya belum diverifikasi, dan tim tidak mengklaim haknya sampai jelas |
| Berkas awal proyek Flutter | sebagian `app/android`, `app/web` | The Flutter Authors | BSD 3-Clause, teks di bawah |
| Struktur catatan, nama isian, dan kutipan tanda bahaya Buku KIA 2024 | `fixtures/catalog.json`, `platform/registers.cjs`, `app/lib/ask.dart` | Kementerian Kesehatan RI | Lihat bagian Buku KIA |

## Diunduh saat membangun, tidak disertakan di sini

| Paket | Lisensi |
|---|---|
| Flutter dan Dart, paket `http`, `material_ui`, `flutter_lints` | BSD 3-Clause |
| `pdf-lib`, `@pdf-lib/fontkit`, `@pdf-lib/standard-fonts`, `@pdf-lib/upng` | MIT |
| `pako` | MIT dan Zlib |
| `tslib` | 0BSD |

Aplikasi memuat teks lisensi paketnya di halaman **Lisensi**.

Tidak ada kode atau alat berlisensi AGPL di repositori ini. PyMuPDF pernah dipakai tim di komputer sendiri untuk membaca PDF sumber, dan tidak disertakan maupun dibutuhkan.

## Buku KIA 2024

Kementerian Kesehatan RI, *Buku Kesehatan Ibu dan Anak*, cetakan 2024, ISBN 978-623-301-149-5. [Sumber resmi](https://kesprimkom.kemkes.go.id/assets/uploads/contents/others/Buku_KIA_2024.pdf).

- Tim tidak menemukan pernyataan izin pemakaian ulang di buku itu, dan tidak mengklaim hak atasnya.
- PDF, gambar halaman, dan teks bacaan buku **tidak disertakan**.
- 106 pertanyaan perkembangan anak diganti dengan nomor butir dan halamannya. Situs demo menampilkan kalimat aslinya, jadi bagian itu terlihat berbeda.
- Kalimat tanda bahaya dikutip pendek beserta halamannya, karena mengubah kata-katanya bisa mengubah maknanya.

KIASA tidak berafiliasi dengan Kementerian Kesehatan dan tidak didukung olehnya.

## Catatan "Tumbuh minggu ini"

Ringkasan fakta dari NHS, Mayo Clinic, Cleveland Clinic, MedlinePlus, MSD Manual, UNSW Embryology, dan Perinatology.com. Alamatnya ada di [data catatan](fixtures/tumbuh-data.json). Gambar mereka tidak dipakai. Mereka tidak memeriksa atau mendukung KIASA.

## Layanan

Firebase, Vercel, dan Cloudflare Workers AI dipakai lewat akun tim menurut ketentuan masing-masing. Bobot model Gemma dan Gemini tidak disertakan. Nama dan merek milik pemiliknya.

## Teks BSD 3-Clause untuk Flutter

```text
Copyright 2014 The Flutter Authors. All rights reserved.

Redistribution and use in source and binary forms, with or without modification,
are permitted provided that the following conditions are met:

    * Redistributions of source code must retain the above copyright
      notice, this list of conditions and the following disclaimer.
    * Redistributions in binary form must reproduce the above
      copyright notice, this list of conditions and the following
      disclaimer in the documentation and/or other materials provided
      with the distribution.
    * Neither the name of Google Inc. nor the names of its
      contributors may be used to endorse or promote products derived
      from this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT OWNER OR CONTRIBUTORS BE LIABLE FOR
ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
(INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON
ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```
