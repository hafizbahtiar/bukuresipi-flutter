# Bukuresipi · Cadangan reka bentuk seluruh aplikasi

13 Disember 2026 · [Cuba prototaip](./2026-12-13-preview.html) · [Indeks peranti](./README.md)

**Mulakan dengan tiga perjalanan.** Cari resipi dan tambah bahan ke senarai. Buka tempat yang disimpan dan pilih cawangan. Semak baki bajet dan cari resit yang perlu disahkan. Ketiga-tiganya boleh dipendekkan dengan meletakkan tindakan yang kerap digunakan dekat dengan kandungan dan menjaga kedudukan semasa kembali.

## Apa yang disemak

Semakan pada `development` di `a939bd8` merangkumi **58 fail `*_page.dart` dalam 13 modul**, termasuk Home dan dua seksyen Resit, serta `ReceiptsTab`, paparan sistem, penyunting dan pemapar foto, laluan, tema, menu, sheet dan gerakan bersama. Setiap fail dipautkan dalam nota modul di bawah. Mod dalam kelas sama, terjemahan URL dan laluan yang membuka paparan sama dikira sekali.

Rujukan visual ialah [tangkapan kedai](../../store/screens/raw-generated/phone/ms/) dan sampel tablet yang sedia ada. [Skrip tangkapan](../../store/capture/capture_test.dart) membina paparan dengan data contoh dan shell sendiri. [Peta kedai](../../store/capture/map.html) ialah ilustrasi. Kod laluan sebenar diutamakan apabila rujukan berbeza. Ini semakan reka bentuk statik, tanpa ukuran prestasi Flutter, rakaman peranti sebenar atau kajian pengguna. Prototaip menggunakan contoh tempatan dan tidak menulis data akaun.

**Kemas kini semasa semakan akhir** · Pemerhatian dalam jadual dan nota modul merujuk kepada versi di atas. Perubahan tempatan yang belum dikomit sudah menetapkan `wide: false` pada laluan utama, mengekalkan pilihan tab melalui ID, serta menambah sokongan kurang gerakan untuk foto. Suapan, Simpanan dan aliran tambah bahan juga sedang berubah. Semak perubahan ini dahulu sebelum melaksanakan cadangan yang sama. Anggaran 228 dp di bawah ialah contoh daripada versi asal.

## Cuba prototaip

Buka [pratonton HTML](./2026-12-13-preview.html) dalam pelayar daripada checkout ini. Ia menggunakan fon dan foto tempatan. Pilih salah satu daripada 12 paparan, tukar saiz tetingkap contoh, dan bandingkan tema cerah, gelap serta kurang gerakan. Tujuh saiz itu menunjukkan ruang tersedia. Ia tidak mensimulasikan engsel, kedudukan kamera atau papan kekunci sebenar.

| Perjalanan | Apa yang boleh dicuba |
|---|---|
| Utama → Ayam masak merah → Belanja | Ubah bilangan orang, tambah bahan dan tandakan barang. Kembali untuk menyambung membaca. |
| Simpanan → Kedai Kopi Kita → Ampang | Perhatikan foto semasa membuka dan kembali. Pada tablet, pilih baris tanpa meninggalkan senarai. Bandingkan dengan tempat yang tiada foto. |
| Peta → Dekat saya | Tarik pemegang, sentuh pin dan tatal ke item terakhir. Tukar saiz ke tablet untuk melihat senarai di sisi. |
| Resit → Kalori | Bandingkan jumlah, baki, tempoh dan nilai garis sasaran. |
| Akaun → Tetapan atau Pemilik | Ubah nama contoh melalui pensel. Cuba tema, segmen penggunaan dan senarai tempat pemilik. |
| + → Pautan | Taip contoh, kembali satu langkah dan buka semula. Seret pemegang perlahan untuk melihat pengecilan lebar pada 40% terakhir. |

Pratonton memudahkan beberapa langkah, termasuk pilihan stok dan skop keluarga. Halaman sampingan tertentu menggunakan ringkasan. Tiada sambungan kamera, AI, peta langsung atau pelayan. Muat semula fail untuk mengembalikan data contoh.

## Keputusan utama

| Keutamaan | Apa yang berlaku sekarang | Perubahan yang dicadangkan | Bila ia berjaya |
|---|---|---|---|
| 1 · Ruang | [Router](../../lib/core/router/app_router.dart) membungkus `/` dengan `WidePage` secara lalai. `/map` memilih `wide: false`. [Home](../../lib/features/home/presentation/pages/home_page.dart) kemudian menolak ruang rail. | Ukur tetingkap sekali di luar shell. Beri Home dan Peta seluruh ruang. Hadkan bacaan di dalam panel yang memerlukannya. | Peta yang dibuka dari tab dan pautan pada saiz sama mempunyai ruang serta kawalan yang sama. |
| 1 · Kedudukan | [DetailTabs](../../lib/core/widgets/base/tabs.dart) menentukan pilihan melalui ID tetapi halaman melalui indeks. Harga boleh muncul sebelum Nota selepas permintaan selesai. Label tab yang panjang dikecilkan. | Kekalkan tab, skrol dan fokus melalui ID. Bila label tidak muat, benarkan bar tab menatal dan dedahkan tab aktif. | Buka Nota, mula menaip, kemudian terima Harga. Nota masih dipilih, teks dan kursor kekal. |
| 1 · Kandungan | Di [Utama](../../lib/features/home/presentation/pages/feed_page.dart), tajuk, carian, cip, Pasar dan kad dapur boleh mendahului semua foto. [Simpanan](../../lib/features/places/presentation/pages/places_list_page.dart) boleh memaparkan tiga baris penapis. | Tunjuk hasil pertama lebih awal. Kekalkan satu pemilih jenis, letakkan pilihan lain di Penapis dengan bilangan aktif. | Pada 390 × 844, foto dan tajuk pertama kelihatan bersama walaupun ada Pasar. Tiada hasil yang ditolak bawah oleh tiga baris cip. |
| 1 · Gerakan | [Hero](../../lib/core/router/app_router.dart) dan [pemapar foto](../../lib/core/widgets/photo_sheet.dart) menetapkan tempoh sendiri. Pilihan kurang gerakan sudah wujud pada nav, sheet terapung dan carta. | Satukan semakan kurang gerakan di tempat laluan dibina. Pastikan gambar tersedia pada bingkai pertama dan terakhir. | Kembali daripada foto tanpa kilat atau pertukaran ke huruf awal. Dengan kurang gerakan, kandungan terus bertukar dan fokus sampai ke destinasi. |
| 2 · Tindakan | [Resipi](../../lib/features/recipes/presentation/pages/recipe_detail_page.dart) menyimpan tindakan tambah belanja dalam ⋮. Pilihan senarai, bahan pilihan dan stok boleh muncul berturut-turut. | Beri tindakan berlabel dalam Bahan. Kumpulkan pilihan yang berkenaan dalam satu sheet dengan ringkasan sebelum mengesahkan. | Jika tiada pilihan tambahan, satu ketik cukup. Jika ada, pengguna boleh ubah pilihan tanpa membuka semula beberapa sheet. |
| 2 · Status | [Resit](../../lib/features/receipts/presentation/pages/receipts_page.dart) meletakkan jumlah 12 bulan, bajet sebulan dan carta di ruang yang sama. [Edit cawangan](../../lib/features/places/presentation/widgets/cover_picker_sheet.dart) pula mempunyai kesan simpan segera dan tertunda. | Paparkan tempoh di sisi nilai, dan nyatakan masa perubahan berkuat kuasa di sisi foto. | Baki bulan ini boleh dibaca tanpa mengira sendiri. Pemilik tahu foto mana sudah disimpan dan mana masih menunggu. |

## Bahasa visual

| Kegunaan | Susunan |
|---|---|
| Menemui kandungan | **Utama** menggunakan kertas bersih. Satu foto lebar untuk hasil pertama dalam suapan campuran, diikuti pintasan dapur dan grid. Hasil carian terus menggunakan senarai atau grid biasa. |
| Menyimpan dan menanda | **Notebook** untuk Simpanan, senarai belanja, senarai tempat pemilik dan rekod ringkas. Garis merah berkembar pada x = 48, tanda di kiri, teks bermula di 66 dp, garis biru mengikut tinggi baris. Foto dilekatkan dengan pita hanya pada senarai bergambar. |
| Membaca dan bertindak | **Base UI** untuk resipi, tempat, cawangan, resit, profil, tetapan dan penyunting. Tajuk tulisan tangan, fakta ringkas, satu tindakan utama, kemudian bahagian. Gunakan permukaan berkelompok hanya untuk baris yang berkait. |
| Kerja pemilik | Satu baris bagi satu tempat. Bilangan dalam lajur tetap, status luar biasa dalam teks, tindakan lain di ⋮. Bezakan suntingan peribadi dan perubahan untuk semua sebelum pemilik menyimpan. |
| Identiti | Kekalkan [Caveat dan Familjen Grotesk serta warna dua tema](../../lib/core/theme/app_theme.dart). Caveat untuk tajuk dan nombor langkah. Angka harga dan kuantiti sejajar. Pandan untuk tindakan, kunyit untuk penanda, teks dakwat untuk nilai. Satu ejaan BM, **resipi**, termasuk carian dan jenis kad. |

Guna [skala sedia ada](../../lib/core/theme/app_theme_constant.dart) 4 / 8 / 16 / 24 dp. Kawasan sentuh minimum yang dicadangkan ialah 48 × 48 dp, termasuk butang visual 40 dp di atas foto. Setiap fungsi ada nama boleh dibaca dan fokus jelas. Label dan input boleh membesar. Jika ruang habis, turunkan kawalan ke baris kedua. Warna sahaja tidak menentukan sama ada sesuatu telah disimpan, melepasi bajet atau ditutup.

## Mengapa tablet perlu didahulukan

Di tetingkap 1280 dp tanpa takuk, laluan biasa hari ini boleh memberi Home hanya 720 dp melalui [WidePage](../../lib/core/widgets/wide_page.dart). [Rail](../../lib/features/home/presentation/widgets/floating_nav.dart) mengambil kira-kira 80 dp termasuk sela. Pada baki 640 dp, [Peta](../../lib/features/places/presentation/pages/places_map_page.dart) memilih panel 400 dp bermula 12 dp dari kiri. **Sekitar 228 dp peta kekal kelihatan di kanan** sebelum mengambil kira kawalan. Laluan terus `/map` pada tetingkap sama boleh meninggalkan 788 dp. Ini kiraan kekangan daripada kod, bukan ukuran peranti.

Cadangan untuk tetingkap sama ialah 80 dp rail, 400 dp panel dan 800 dp peta. Buang had pada shell dahulu. Gunakan saiz sebenar selepas inset, rail dan engsel untuk setiap anak. Terdapat juga halaman yang dibuka terus dengan `Navigator.push`, misalnya Pantry, penyunting resipi, cawangan dan hidangan. Pasang had bacaan pada kandungan semua laluan tersebut. Elakkan meletakkan dua had lebar bertindih.

| Ruang tersedia | Susunan yang dicadangkan |
|---|---|
| Lebar tetingkap di bawah 600 dp | Nav bawah terapung. Di bawah 360 dp atau apabila teks besar tidak muat, suapan menjadi satu lajur dengan foto sisi. Kekalkan pusat + dan kawasan ketik walaupun nav mengecil. |
| Tetingkap 600–839 dp | Rail 80 dp. Satu ruang utama. Peta terus menggunakan sheet bawah. Letak dua atau tiga kad mengikut lebar sebenar selepas rail. |
| Tetingkap 840 dp ke atas | Panel peta hanya jika ruang utama sekurang-kurangnya 760 dp, cukup untuk panel 320 dan peta 440 dp. Lebar panel = 36% ruang utama, dihadkan 320–400 dp. Senarai dan butiran bersama hanya apabila setiap sisi cukup lebar. |
| Tetingkap 1200 dp ke atas | Dua panel stabil untuk Simpanan, Resit dan kerja pemilik. Hadkan teks bacaan setiap panel kepada 720 dp. Panel ketiga hanya jika ada tugas ketiga yang jelas dan ruang minimum selepas engsel. |
| Tinggi boleh guna di bawah 480 dp | Tajuk ringkas, foto dipendekkan atau disembunyikan, tindakan utama kekal boleh dicapai. Ukur ruang semula selepas papan kekunci terbuka. Jangan bina semula peta sewaktu papan kekunci bergerak. |
| Lipatan dan engsel | Baca `MediaQuery.displayFeatures` sebelum mengehadkan lebar. Bahagi pada engsel yang memisahkan ruang. Elak butang di atas engsel atau takuk. Kekalkan item terpilih, input, fokus, skrol dan koordinat apabila dibuka atau dilipat. Jika ruang terpisah terlalu kecil, gunakan satu panel yang selamat. |

Titik pemisah ini ialah cadangan. Jadikan saiz tetingkap penentu nav dan saiz panel penentu kandungan. Kongsi satu keputusan susun atur antara kedudukan carian, inset kamera dan [MapSheet](../../lib/features/places/presentation/widgets/map_sheet.dart). Pose buku menggunakan ruang kiri dan kanan. Pose meja menempatkan foto atau peta di atas dan tindakan di bawah. Pada skrin luar flip, utamakan tugas ringkas seperti menanda belian atau membaca satu langkah.

## Gerakan yang dicadangkan

Kekalkan [bahasa gerakan sedia ada](../motion.md). Bezakan kelancaran yang boleh dirancang daripada prestasi bingkai yang hanya boleh disahkan pada peranti.

| Interaksi | Perlakuan |
|---|---|
| Tukar tab utama | Simpan `IndexedStack`, muat peta apabila pertama kali dibuka dan kekalkan skrol. Biarkan penanda nav bergerak sendiri. Jangan tayangkan satu lagi animasi masuk untuk setiap kad. Pada skrin kecil, kecilkan rupa nav sahaja agar saiz sentuhan kekal. |
| Memilih penapis atau bahagian | Respons sentuh serta-merta. Cuba 160–200 ms untuk perubahan kecil dan kekalkan 260 ms bagi gerakan halaman segmen. Sewaktu menyeret, ikut jari terus. Batal gerakan terdahulu apabila sasaran berubah. |
| Membuka butiran | Kekalkan fade-forwards standard dan flip untuk keluarga skrin akses sahaja. Jika gambar sama dan kedua-dua hujung tersedia, gunakan Hero sedia ada 480 ms masuk dan 420 ms kembali. Jika imej berbeza, gunakan peralihan standard. Elakkan dua gambar bertindih. |
| Menu terapung | Kekalkan [anchored mask reveal](../../lib/core/widgets/base/sheets.dart) 340 ms, jarak 12 dp dan had 640 dp. Ambil p = tinggi kelihatan / tinggi terbuka, termasuk seretan. Faktor lebar = min(1, p / 0.40). Pada 70%, lebar penuh. Pada 20%, separuh. Kandungan diklip di tengah bawah tanpa menyusun semula teks. |
| Langkah Tambah dan borang | Kekalkan pertukaran langkah dalam satu sheet, saiz 300 ms dan langkah 350 ms. Untuk borang taip dan simpan, gunakan sheet standard yang naik bersama papan kekunci. Pulangkan fokus ke baris pembuka apabila ditutup. |
| Data tiba atau gagal | Tempah ruang gambar dan fakta penting. Gunakan rangka muatan pada muatan pertama, kekalkan data lama semasa segar semula dan tunjuk ralat berhampiran tindakan. Cuba semula hanya bahagian yang gagal. |
| Kurangkan gerakan | Turuti tetapan sistem. Abaikan perjalanan Hero, parallax, zoom, flip, sapuan cahaya dan jeda kosmetik. Guna kedudukan akhir untuk kamera programatik dan penunjuk statik berlabel. Seretan yang dikawal pengguna, status, Back dan fokus masih berfungsi. |

## Nota setiap modul

| Modul | Fail | Fokus |
|---|---:|---|
| [Utama, navigasi dan sistem](./home/2026-12-13-all-devices.md) | 2 | Carian, Tambah, akses pantas, foto dan permulaan |
| [Simpanan, peta dan tempat](./places/2026-12-13-all-devices.md) | 8 | Penapis, cawangan, ulasan, suntingan dan AI foto |
| [Resipi dan dapur](./recipes/2026-12-13-all-devices.md) | 3 | Bahan, langkah dan padanan stok |
| [Belanja dan jenama](./shopping/2026-12-13-all-devices.md) | 2 | Senarai, barangan dan pilihan pengguna |
| [Resit dan kalori](./receipts/2026-12-13-all-devices.md) | 5 | Bajet, pecahan bil, hidangan dan e-invois |
| [Akaun dan akses](./account/2026-12-13-all-devices.md) | 13 | Profil, tetapan, keselamatan dan log masuk |
| [Keluarga](./family/2026-12-13-all-devices.md) | 2 | Ahli dan jemputan |
| [Perkongsian](./shares/2026-12-13-all-devices.md) | 1 | Penerimaan, pemprosesan dan pemulihan |
| [Peti masuk](./notifications/2026-12-13-all-devices.md) | 1 | Pengelompokan dan destinasi |
| [Lencana](./achievements/2026-12-13-all-devices.md) | 1 | Kemajuan dan tahap |
| [Pemilik](./owner/2026-12-13-all-devices.md) | 18 | Semua alat, rekod, tindakan dan moderasi |
| [Tentang aplikasi](./about/2026-12-13-all-devices.md) | 1 | Cara guna dan sumber bantuan |
| [Penghargaan](./credits/2026-12-13-all-devices.md) | 1 | Sumber dan lesen |

## Urutan pelaksanaan jika dipilih

1. **Asas.** Seragamkan pembungkus laluan, ukuran selepas rail, ruang selamat dan ID tab. Selaraskan pilihan kurang gerakan, saiz sentuh dan pemulangan fokus pada komponen bersama.
2. **Perjalanan harian.** Utama → resipi → belanja, Simpanan → tempat → cawangan dan Peta → senarai. Gunakan kandungan serta syarat akses sedia ada. Pantau bilangan langkah dan kedudukan semasa kembali.
3. **Halaman lain.** Selaraskan Resit dan Kalori, profil, keselamatan, keluarga, perkongsian, peti masuk dan alat pemilik. Mulakan dengan keadaan menunggu, gagal dan tindakan yang sukar dibatalkan.
4. **Semakan sebelum keluaran.** Pada 320 × 640, 390 × 844, 800 × 360, 720 × 840 dan 1280 × 800, periksa BM dan Inggeris, dua tema, teks 100% dan 200%, papan kekunci, data kosong, lambat dan gagal. Cuba lipat ketika menyunting, sentuh pantas, seret dan batalkan, kembali dari pautan luar serta baca melalui TalkBack atau VoiceOver. Gunakan Flutter dalam mod profil pada peranti sebenar. Bandingkan bingkai UI dan raster untuk skrol, peta dan Hero pada muatan pertama serta ulangan dengan bajet 16.7 ms pada 60 Hz atau 8.3 ms pada 120 Hz. Ini kriteria semakan akan datang.

Prototaip memperlihatkan aliran terpilih. Peta ialah ilustrasi dan semua nama, jumlah serta aktiviti dalamnya ialah contoh. Tempoh animasi pelayar memberi gambaran interaksi sahaja.
