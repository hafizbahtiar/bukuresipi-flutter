# Utama, navigasi dan sistem

13 Disember 2026 · [Cadangan utama](../2026-12-13-all-devices.md) · [Spesifikasi peranti](../README.md#home---home-shell-feed-add-start-up-screens)

**Letak makanan dalam pandangan pertama.** Pengguna boleh memilih resipi atau kedai sebelum menatal. Akses kepada Simpanan, belanja, peti masuk dan butang + kekal di tempat yang biasa.

| Halaman dan kod | Pemerhatian | Cadangan |
|---|---|---|
| [Navigasi](../../../lib/features/home/presentation/pages/home_page.dart) | Empat tab menggunakan IndexedStack. Rail bermula pada 600 dp, tetapi laluan akar mengehadkan ruang kepada 720 dp dahulu. | Beri shell lebar sebenar seperti laluan peta. Kekalkan Utama, Peta, +, Resit, Akaun. Simpan skrol dan pilihan setiap tab ketika bertukar antara bar dan rail. |
| [Suapan](../../../lib/features/home/presentation/pages/feed_page.dart) | Toolbar 76 dp menerima tiga ikon dan cip kemas kini bersyarat. Carian, penapis, Pasar dan promosi dapur mendahului grid. Grid sekurang-kurangnya dua lajur dan tinggi teks kad ditetapkan. | Sediakan ruang khas bagi notis kemas kini pilihan supaya tidak menolak tajuk. Gunakan Semua, Resipi, Restoran dengan penapis tambahan di hujung carian. Jadikan hasil pertama suapan campuran foto lebar, kemudian pintasan dapur satu baris dan pasangan foto. Ketika mencari, tunjuk hasil terus. |

## Perincian aliran

- Pasar hanya muncul jika layak. Gunakan satu baris waktu dan jarak di bawah hasil pertama, boleh dibuka ke peta. Jangan alih item yang sedang dibaca jika data lokasi tiba lewat. Kekalkan tertib kandungan, pengenalan iklan dan syarat penempatannya. Jangan jadikan iklan sebagai foto utama.
- Pada 320 dp, dua lajur asal tinggal (320 − 32 − 8) / 2 = **140 dp** setiap satu. Gunakan senarai foto sisi pada ruang ini. Pada tablet, kira bilangan kad daripada ruang sebenar termasuk sela. Dalam [FeedCard](../../../lib/features/home/presentation/widgets/feed_card.dart), rapatkan fakta pada tajuk dan tempah nisbah foto yang sama semasa memuat.
- [Tambah](../../../lib/features/home/presentation/add_sheet.dart) mempunyai lima pilihan termasuk Tulis resipi. Kekalkan urutan. Label utama cukup bagi pilihan mudah. Pautan, Resit dan Makanan bergerak ke langkah seterusnya di dalam sheet yang sama. Bezakan kembali satu langkah daripada tutup semua. Simpan teks pautan jika pengguna kembali untuk menyemak pilihan.
- Jika carian tiada hasil, tunjuk kata kunci dan butang padam carian. Jika penapis menyembunyikan hasil, tunjuk cara menetap semula. Jika lokasi tiada, beri tindakan lokasi di bahagian kedai sambil kekalkan resipi.
- [Nav terapung](../../../lib/features/home/presentation/widgets/floating_nav.dart) menggunakan skala 0.88 selepas 24 dp skrol dan pulih selepas 500 ms. Kekalkan spring penanda, termasuk ketika arah berubah. Pisahkan kawasan sentuh daripada skala visual. Pada skrin pendek, hentikan pengecilan jika ikon semakin sukar disentuh.

## Paparan bersama

| Paparan | Cadangan khusus |
|---|---|
| [SplashPage](../../../lib/core/widgets/system_pages.dart) | Kekalkan latar pandan yang sama dengan pelancaran asal. Tambah tanda buku statik semasa memulihkan sesi dan beri status pembaca skrin. Tiada tempoh minimum tambahan. |
| [UpdateRequiredPage](../../../lib/core/widgets/system_pages.dart) | Kandungan kini dalam Column berpusat dengan padding 32. Jadikan kandungan boleh ditatal pada skrin pendek, tindakan Android sentiasa boleh dicapai. Apabila platform tiada butang kedai, nyatakan langkah yang tersedia. |
| [PhotoEditorPage](../../../lib/core/widgets/photo_editor_page.dart) | Kekalkan kanvas gelap. Bezakan pangkas, putar dan sahkan. Letak nisbah pada baris boleh tatal dan pindahkan alat ke sisi pada landskap agar pratonton tidak tersepit. |
| [Pemapar foto](../../../lib/core/widgets/photo_sheet.dart) | Gunakan imej yang telah dinyahkod sepanjang buka dan tutup. Semasa zoom, utamakan pan foto. Pada skala asal, tarik untuk tutup dan pulangkan fokus ke gambar asal. Sediakan butang tutup selain gerak isyarat. |

**Semakan reka bentuk** · Muatkan Utama dengan notis, lokasi dan Pasar serentak, skrol jauh, buka tab lain, kembali dan ubah saiz tetingkap. Item asal perlu kekal terlihat. Ketik semula Utama untuk naik ke atas.
