# Resit dan kalori

13 Disember 2026 · [Cadangan utama](../2026-12-13-all-devices.md) · [Spesifikasi peranti](../README.md#receipts---receipts-and-calories)

**Jawab dua soalan dahulu.** Berapa sudah dibelanjakan bulan ini dan berapa kalori hari ini. Tempoh, nilai dan baki perlu boleh dibaca serentak.

| Halaman dan kod | Pemerhatian | Cadangan |
|---|---|---|
| [Perbelanjaan](../../../lib/features/receipts/presentation/pages/receipts_page.dart) | Jumlah 12 bulan dan lawatan muncul di atas bajet bulanan, diikuti carta, tempat teratas dan senarai resit. | Dahulukan jumlah bulan semasa, bajet dan baki atau lebihan. Asingkan ringkasan 12 bulan pada tajuk carta. Naikkan resit Perlu semak apabila ada. Beri tempat teratas satu baris ringkas yang boleh dibuka. |
| [Kalori](../../../lib/features/receipts/presentation/pages/calories_page.dart) | Sasaran hari ini, makronutrien, carta 7 / 30 hari dan senarai makanan berada pada halaman sama. | Jajarkan nilai dan sasaran dengan paparan Resit. Nyatakan hari pada ringkasan dan tempoh pada graf. Bezakan kalori belum diketahui daripada sifar. Kekalkan konteks anggaran dan akses hidangan. |
| [Satu resit](../../../lib/features/receipts/presentation/pages/receipt_page.dart) | Halaman mengurus bacaan foto, kegagalan, semakan, simpanan dan Kongsi bil. Butang Simpan berada di bawah ketika menyemak. | Paparkan kedai, masa dan jumlah dahulu. Nyatakan apa yang perlu dibetulkan dekat medan jika Simpan belum tersedia. Selepas simpan, kekalkan jumlah dan tarikh di lokasi yang sama. Letak e-invois dan item di bawah mengikut keperluan. |
| [Hidangan](../../../lib/features/receipts/presentation/pages/meal_page.dart) | Foto boleh menghasilkan banyak baris nama dan kuantiti. Mengubah nama membatalkan anggaran terdahulu. | Tunjuk jumlah terkini tanpa menyembunyikan medan aktif. Gunakan Perlu dikira semula untuk hidangan yang dinamakan semula. Susun kawalan setengah hidangan di bawah nama apabila sempit. Kekalkan masa ketika mencuba semula. |
| [Maklumat e-invois](../../../lib/features/receipts/presentation/pages/einvoice_details_page.dart) | Maklumat peribadi disimpan pada peranti dan disalin ketika mengisi borang kedai. Halaman dan laluan sama-sama menggunakan WidePage. | Gunakan satu lajur terhad dengan nota Pada peranti ini. Kumpulkan identiti dan hubungan, kekalkan tindakan simpan dalam jangkauan papan kekunci. Beri maklum balas Salin pada medan yang dipilih sahaja. |

## Tab, carta dan pecahan bil

- [ReceiptsTab](../../../lib/features/home/presentation/receipts_tab.dart) mengandungi Resit / Kalori. Resit / Kongsi bil berada pada laluan butiran berasingan. Bezakan aras dengan tajuk kedai dan butang kembali. Kekalkan pilihan dan skrol apabila kembali daripada butiran. Kedua-duanya tidak bersaing untuk sapuan pada skrin yang sama hari ini.
- [SpendChart](../../../lib/features/receipts/presentation/widgets/spend_chart.dart) dan [CalorieChart](../../../lib/features/receipts/presentation/widgets/calorie_chart.dart) sudah mempunyai garis putus kuning apabila ada sasaran. Kekalkan. Paparkan nilai dalam teks yang jelas dan sediakan ringkasan untuk pembaca skrin. Kekalkan semua bar, jarangkan label paksi pada ruang sempit. Tanpa sasaran, sediakan tindakan untuk menetapkannya.
- [Kongsi bil](../../../lib/features/receipts/presentation/widgets/split_bill.dart) memerlukan agihan, bahagian setiap orang dan status sudah bayar. Pada telefon, dahulukan baki belum diagih dan letak jumlah individu berdekatan namanya. Pada skrin lebar, gunakan item dan ringkasan individu bersebelahan. Paparkan ralat agihan secara setempat.
- Ketika menukar tempoh, kekalkan saiz plot dan ubah nilai sahaja. Kekalkan data lama semasa muat semula. Apabila bacaan gagal, pisahkan resit tidak sah daripada sambungan terputus agar pengguna tahu bila perlu memilih foto lain.

**Semakan reka bentuk** · Bandingkan tiada bajet, tepat had dan melebihi had. Cuba resit belum siap, harga lima digit, nama kedai dua baris, separuh hidangan serta bil beberapa orang. Pastikan jumlah bulanan dan jumlah 12 bulan tidak berkongsi label.
