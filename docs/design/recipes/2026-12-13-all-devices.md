# Resipi dan dapur

13 Disember 2026 · [Cadangan utama](../2026-12-13-all-devices.md) · [Spesifikasi peranti](../README.md#recipes---recipes-detail-editor-what-can-i-cook)

**Beri keutamaan kepada apa yang diperlukan semasa memasak.** Pengguna boleh membaca bahan, menukar hidangan, membeli bahan dan kembali ke langkah yang sama.

| Halaman dan kod | Pemerhatian | Cadangan |
|---|---|---|
| [Resipi](../../../lib/features/recipes/presentation/pages/recipe_detail_page.dart) | Tindakan tambah belanja berada di ⋮. Bahagian bergantung pada bahan, langkah, sumber dan alergen. Butang penanda buku membuka Simpanan. | Tunjuk nama, pengarang atau sumber dan status kekurangan tepat di bawah foto. Letak kawalan bilangan orang berhampiran bahan dan tindakan Tambah ke senarai belanja dalam bahagian itu. Kekalkan ikon Simpanan sebagai pintasan dengan nama akses yang jelas. |
| [Cipta dan edit](../../../lib/features/recipes/presentation/pages/recipe_edit_page.dart) | Tiga seksyen, kiraan, seret susun, tampalan berbilang baris, pilihan produk serta draf AI bersaing dalam ruang kecil. | Kekalkan Butiran / Bahan / Langkah. Guna label pendek dengan kiraan apabila muat. Pada telefon sempit, nama bahan di atas, kuantiti dan unit di bawah. Tunjuk kesilapan pada baris berkenaan serta bawa fokus ke ralat pertama selepas Simpan. |
| [Nak masak apa?](../../../lib/features/recipes/presentation/pages/pantry_page.dart) | Bahan dipilih dan cadangan membentuk beberapa baris cip sebelum hasil carian. Senarai panjang menolak hasil jauh ke bawah. | Selepas mencari, ringkaskan bahan kepada ringkasan boleh sunting. Bezakan Boleh masak, Kurang bahan dan Perlu semak. Namakan bahan yang kurang sebelum tindakan tambah belanja. Biarkan pengguna membetulkan bahan yang tidak dikenali. |

## Satu perjalanan ke senarai belanja

1. Pengguna memilih bilangan orang. Kekalkan kedudukan baris pertama dan ubah kuantiti yang boleh dikira sahaja.
2. Tekan **Tambah ke senarai belanja**. Jika pengguna perlu memilih, satukan senarai Saya / Keluarga, bahan pilihan dan stok sedia ada dalam satu sheet. Sembunyikan soalan yang tidak terpakai. Kekalkan pilihan lalai dan logik pengiraan sedia ada.
3. Nyatakan bilangan bahan yang akan ditambah. Jika tiada, jelaskan sebab dan beri jalan untuk mengubah pilihan. Tunjuk **Buka senarai** selepas berjaya. Jika gagal, simpan tetapan untuk cubaan semula.
4. Kembali ke resipi dengan hidangan dan skrol asal. Pautan sumber kekal jelas apabila langkah hanya tersedia di sumber asal. Jangan cipta langkah hilang. Jika kandungan mengandungi alergen, dedahkan petunjuk dekat tajuk dan bawa ke butiran berkaitan.

**Ruang dan gerakan** · Pada skrin pendek, mulakan foto dalam keadaan ringkas. Pada tablet yang cukup lebar, benarkan bahan dan langkah dibaca bersebelahan. Pada lipatan meja, letak langkah aktif di atas dan kawalan di bawah. Semasa menampal baris atau mengubah urutan, fokus mengikut identiti baris, bukan kedudukan lama.

**Semakan reka bentuk** · Cuba resipi tanpa foto, resipi katalog tanpa langkah, 20 bahan termasuk pilihan dan alergen, serta teks berganda. Pastikan tindakan membeli hanya muncul jika bahan wujud.
