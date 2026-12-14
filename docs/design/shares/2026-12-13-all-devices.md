# Perkongsian

13 Disember 2026 · [Cadangan utama](../2026-12-13-all-devices.md) · [Spesifikasi peranti](../README.md#shares---shares-share-intake-and-progress)

**Bezakan pautan yang diterima daripada hasil yang sudah boleh dibuka.**

| Halaman dan kod | Pemerhatian | Cadangan |
|---|---|---|
| [Kongsi ke Bukuresipi](../../../lib/features/shares/presentation/share_page.dart) | Pautan dan tangkapan skrin dihantar melalui paparan khas. Sapuan penanda berulang 1800 ms. Pengguna boleh keluar selepas penghantaran. | Paparkan sumber ringkas dan satu baris status. Selepas diterima, tulis “Diterima. Semak hasil di Simpanan.” Jika gagal, kekalkan input dengan Cuba lagi dan Tutup. Tunjuk pilihan tangkapan skrin apabila sumber sukar dibaca. |

## Kembali ke aplikasi asal

Selepas penerimaan, jangan tunggu animasi untuk membenarkan pengguna keluar. Gunakan penunjuk statik apabila kurang gerakan aktif dan umumkan perubahan status sekali. Pada skrin luar flip, utamakan status dan tindakan tutup. Pada tablet, hadkan panjang teks pautan dan kekalkan butang berdekatan.

**Semakan reka bentuk** · URL panjang, imej, gagal dan cuba lagi, ketik berganda, kembali ke aplikasi asal, kemudian buka Simpanan sebelum dan selepas pemprosesan.
