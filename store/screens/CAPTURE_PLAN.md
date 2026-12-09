# Store screenshots — capture plan

**Dikemas kini:** 2026-12-09  
**Status:** Konsep banner dan paparan contoh sudah dijana semula selepas kemas kini navigasi. Capture akhir daripada app pada peranti belum dirakam.

## Keadaan sekarang

Set screenshot sedia ada masih menunjukkan navigasi lama (`Buku`, `Resipi`, `Peta`, `Belanja`, `Akaun`). Kebanyakan fail raw bernombor cuma 485 px lebar kerana pernah dihantar melalui WhatsApp. Ia tidak menggambarkan app semasa dan jangan digunakan semula sebagai screenshot kedai. Kekalkan sebagai arkib sehingga capture baharu tersedia.

Set konsep dalam [`preview.html`](preview.html) kini menunjukkan susunan Utama, Peta, tambah, Resit dan Akaun. Paparan Simpanan tiada tab bar, manakala konsep Peta menunjukkan Peta sebagai tab aktif bersama pintasan Simpanan.

Paparan resipi, Simpanan, Home, tempat, pantry, belanja dan resit dijana daripada widget Flutter dengan repositori dan data contoh. Rangka navigasi dan tema disediakan khusus untuk preview. Peta pula dilukis dalam HTML berdasarkan kod; nama lokasi, gambar makanan dan gambar kedai ialah contoh. Gambar contoh dijana dengan AI. Oleh itu set ini **untuk semakan konsep**, bukan tangkapan terus daripada peranti dan belum sedia dimuat naik sebagai screenshot listing.

Sumber boleh dijana semula dengan `./store/capture/render.sh` dari root repo; perlu Flutter dan Brave/Chromium (`BROWSER` boleh mengatasi laluan default). Skrip menghasilkan `raw-generated/<phone|tablet>/<ms|en>/`, lapan banner peranti dan dua feature graphic di `concepts/`. Ia tidak menggunakan akaun atau API produksi. Teks pada paksi carta dalam preview widget tab resit mungkin berupa blok kerana font lalai Flutter test; banner resit menggunakan paparan detail resit sebagai ganti.

## Sasaran peranti dan bahasa

| Set | Saiz capture yang disyorkan | Kegunaan |
|---|---:|---|
| Telefon, portrait | 1080 × 2400 px raw; banner akhir 1080 × 1920 px | Listing telefon Google Play |
| Tablet, landscape | sekurang-kurangnya 1920 × 1080 px | Listing tablet dan paparan lebar |
| Semakan responsif kecil | 320 × 800 px dan 393 × 852 px | Semak phone sempit dan phone biasa |
| Semakan tablet app | 1280 × 800 px | Rail, grid, peta dan lebar bacaan |

Rakam UI sebenar secara berasingan dalam Bahasa Melayu dan Inggeris. Jangan terjemah teks app dengan menindih teks pada screenshot. Jangan hantar capture melalui WhatsApp; pindahkan fail asal terus daripada emulator/peranti. Simpan setiap capture tanpa nombor akaun, emel, notifikasi peribadi atau data pengguna lain.

Google Play membenarkan 2–8 screenshot telefon dan sehingga 8 bagi setiap jenis peranti. Untuk tablet/Chromebook, Google mengesyorkan sekurang-kurangnya 4 screenshot beresolusi 1080 px ke atas. Semua gambar mesti menunjukkan pengalaman app sebenar; gunakan kapsyen sesedikit yang perlu. [Keperluan preview assets](https://support.google.com/googleplay/android-developer/answer/9866151) · [Amalan screenshot listing](https://support.google.com/googleplay/android-developer/answer/13393723)

## Lapan screenshot telefon untuk listing

Susun tiga nilai utama dahulu—simpan, cari, guna semula—kemudian tunjuk ciri sokongan.

| # | Capture | Kandungan yang perlu nampak | Kapsyen ringkas (MS / EN) |
|---:|---|---|---|
| 1 | `01-home` | Home feed: resipi komuniti dan tempat makan berdekatan; nav baharu | `Idea masak dan tempat makan` / `Recipes and places to try` |
| 2 | `02-saved` | Halaman Simpanan dengan resipi dan tempat dalam satu senarai; filter jelas | `Simpan, senang cari semula` / `Save it. Find it later.` |
| 3 | `03-peta` | Peta dengan pin simpanan dan sheet tempat, tanpa dialog permission | `Tempat simpanan di peta` / `Your saved places on a map` |
| 4 | `04-resipi` | Detail resipi dengan bahan, sukatan dan pautan sumber | `Resipi dengan bahan dan sumber` / `Recipes with ingredients and sources` |
| 5 | `05-pantry` | Cari hidangan berdasarkan bahan yang ada dan tunjuk bahan yang kurang | `Masak ikut bahan di dapur` / `Cook with what you have` |
| 6 | `06-senarai-belanja` | Senarai belanja daripada resipi; jika sesuai, tunjuk konteks keluarga | `Bahan terus ke senarai belanja` / `Ingredients to your shopping list` |
| 7 | `07-tempat` | Detail tempat/cawangan dengan nota, rating atau ulasan | `Simpan tempat untuk dicuba` / `Keep places you want to try` |
| 8 | `08-resit` | Rekod lawatan/perbelanjaan atau catatan makanan; anggaran kalori dilabel sebagai anggaran | `Jejak makan dan perbelanjaan` / `Keep meal and spending records` |

Screenshot mesti menggambarkan fungsi dalam imej. Jangan tulis claim yang tidak kelihatan atau belum tepat; khususnya bacaan resipi belum tentu lengkap dan kalori ialah anggaran.

## Liputan semua tab dan aliran utama

Set listing di atas tidak perlu memuatkan setiap halaman. Simpan satu capture dalaman bagi setiap skrin penting untuk semakan liputan, dalam kedua-dua saiz phone dan tablet:

| Kumpulan | Skrin/aliran yang perlu dirakam |
|---|---|
| Tab utama | Utama, Peta, Resit/Makanan, Akaun; Simpanan sebagai destinasi bersama |
| Simpan dan cari | Senarai Simpanan, carian/filter, resipi, tempat, keluarga |
| Resipi | Detail bahan/langkah, sunting/cipta, draf carian web, pantry |
| Tempat | Detail cawangan, ulasan, lokasi tanpa pin, info sumber halal |
| Belanja dan keluarga | Senarai sendiri, senarai keluarga, pilih produk/jenama, tanda barang sedia ada |
| Tambah/kongsi | Helaian `+`, status kongsian sedang dibaca, hasil berjaya/gagal |
| Rekod | Resit/perbelanjaan, catatan makanan/kalori, notifikasi |

Untuk tablet, rakam susun atur sebenar dengan navigation rail, bukan screenshot telefon yang dibesarkan. Pastikan Home menggunakan ruang lebar dengan kemas, halaman senarai kekal mudah dibaca, dan Peta mendapat ruang penuh. Semak juga phone 320 px, mod landscape, papan kekunci terbuka, loading, kosong dan error sebelum jadikan screenshot itu bahan listing.

## Folder capture yang disasarkan

Apabila tangkapan app sebenar tersedia, susun sumber begini:

```text
store/screens/raw/phone/ms/01-home.png
store/screens/raw/phone/en/01-home.png
store/screens/raw/tablet/ms/01-home.png
store/screens/raw/tablet/en/01-home.png
```

Ulang untuk setiap ID di atas. Kekalkan output listing mengikut bahasa dan peranti; jangan campurkan capture tablet dalam set phone. Sesuaikan sumber imej dalam template banner dengan capture sebenar dan semak semula reka bentuk serta kandungan sebelum upload. Gunakan tangkapan skrin tablet sebenar tanpa teks tambahan jika mengikuti saranan Google untuk paparan besar.
