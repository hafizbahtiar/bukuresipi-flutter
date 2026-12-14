# Store screenshots — capture plan

**Dikemas kini pada 14 Disember 2026**

Buka [galeri](preview.html) untuk melihat lapan banner bagi setiap gabungan telefon, tablet, Bahasa Melayu dan Inggeris. Fail telefon berada di `ms/` dan `en/`. Fail tablet berada di `concepts/tablet/ms/` dan `concepts/tablet/en/`. Folder `raw/` menyimpan arkib lama.

Jalankan `./store/screens.sh` dari root projek Flutter dengan Brave atau Chromium yang ditetapkan melalui `BROWSER`. Skrip menyediakan latar jalan, menjalankan ujian tangkapan Flutter, kemudian menjana banner dan grafik utama. Fail tanpa kapsyen di `raw-generated/` menggunakan saiz 1170 × 2532 untuk telefon dan 1920 × 1200 untuk tablet.

Semua halaman menggunakan widget Flutter dengan tema pratonton, data tempatan serta gambar contoh yang dijana dengan AI. Peta menggunakan GPS, jalan dan pin simulasi. Flutter melukis bar carian, kawalan, senarai berdekatan dan navigasi. Set ini belum dirakam pada peranti fizikal.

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
| 1 | `01-home` | Home feed: resipi komuniti dan tempat makan berdekatan; nav baharu | `Hari ini, nak makan apa?` / `What’s on the menu?` |
| 2 | `02-saved` | Halaman Simpanan dengan resipi dan tempat dalam satu senarai; filter jelas | `Simpan sekali, cari bila perlu` / `Save it now, find it later` |
| 3 | `08-map` | Peta dengan pin simpanan dan sheet tempat, tanpa dialog permission | `Sedap di mana pula?` / `Hungry? Look nearby` |
| 4 | `03-recipe` | Detail resipi dengan bahan, sukatan dan bilangan hidangan | `Masak untuk berapa orang?` / `Cooking for two or four?` |
| 5 | `04-pantry` | Cari hidangan berdasarkan bahan yang ada dan tunjuk bahan yang kurang | `Apa yang ada di dapur?` / `What’s in the kitchen?` |
| 6 | `05-shopping` | Senarai belanja daripada resipi; jika sesuai, tunjuk konteks keluarga | `Dari resipi ke senarai belanja` / `From recipe to shopping list` |
| 7 | `06-place` | Detail tempat/cawangan dengan nota, rating atau ulasan | `Kedai pilihan, senang dicari` / `Find your favourite spot` |
| 8 | `07-receipts` | Bajet bulanan, graf perbelanjaan dan resit terkini | `Berapa belanja makan bulan ini?` / `How much did you spend?` |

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
