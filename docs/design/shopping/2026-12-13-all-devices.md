# Belanja dan jenama

13 Disember 2026 · [Cadangan utama](../2026-12-13-all-devices.md) · [Spesifikasi peranti](../README.md#shopping---shopping-list-and-brands)

**Jadikan senarai mudah digunakan dengan sebelah tangan di kedai.** Kekalkan garis buku, kuantiti yang mudah diimbas dan tanda semak yang tepat pada baris.

| Halaman dan kod | Pemerhatian | Cadangan |
|---|---|---|
| [Senarai belanja](../../../lib/features/shopping/presentation/pages/shopping_page.dart) | Setiap baris boleh mengandungi tanda semak, teks, sumber resipi, pilihan produk, gambar dan butang buang. Item selesai dikumpulkan semula. | Kekalkan kotak semak di ruang tanda kiri. Beri baris pertama kepada kuantiti dan bahan. Tunjuk satu pilihan produk ringkas di bawah. Kekalkan akses Semua produk. Asingkan Buang daripada tap sasaran tanda semak. |
| [Jenama](../../../lib/features/shopping/presentation/pages/brands_page.dart) | Suis utamakan jenama Malaysia, pilihan setiap bahan dan senarai dielak menggunakan corak notebook yang sama. | Kekalkan suis global di atas. Bezakan pilihan bahan, jenama dan keseluruhan pengeluar dengan label yang tepat. Letakkan tindakan batal pilihan pada baris dan sebut item terlibat sebelum mengesahkan. |

## Semasa membeli

- Tunjuk skop Saya / Keluarga jika berkaitan, kemudian medan tambah. Apabila skop bertukar, kemas kini tajuk dan baris khusus untuk skop itu. Jangan biarkan butang kosongkan merujuk senarai yang lalu.
- Tukar rupa tanda semak serta-merta. Kekalkan ruang baris ketika permintaan belum selesai. Gunakan animasi saiz sedia ada apabila sesuai dan pulihkan baris apabila gagal. [Kod senarai](../../../lib/features/shopping/presentation/pages/shopping_page.dart) menunggu 220 ms untuk animasi sebelum membuang. Langkau masa menunggu kosmetik apabila gerakan dikurangkan.
- [Pilihan produk](../../../lib/features/shopping/presentation/widgets/products_sheet.dart) ialah sheet terapung. [Tambah jenama](../../../lib/features/shopping/presentation/widgets/brand_add_sheet.dart) ialah borang. Pada tablet, kekalkan senarai di sebelah pemilih jika ruang cukup. Pada skrin luar, utamakan tanda semak dan kuantiti.

**Semakan reka bentuk** · Tanda dua item berturutan, batalkan satu, simulasikan baris gagal dan tukar skop. Pastikan item seterusnya tidak terketik semasa baris berpindah dan teks panjang tidak menindih garis merah.
