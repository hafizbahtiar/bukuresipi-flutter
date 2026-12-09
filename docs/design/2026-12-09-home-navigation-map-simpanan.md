# Navigasi Home: Peta tab kedua, Simpanan boleh dicapai dari mana-mana

**Tarikh:** 2026-12-09  
**Status:** Dilaksanakan pada 2026-12-09.

## Keputusan yang dicadangkan

Jadikan **Peta** destinasi kedua di navigation bar telefon. Halaman yang sekarang dipanggil **Buku saya** kekal sebagai tempat resipi dan tempat tersimpan, tetapi namakan semula kepada **Simpanan** dan buka melalui satu butang simpanan yang konsisten pada beberapa halaman.

Susunan telefon:

```text
Utama   Peta   +   Resit   Akaun
```

`+` kekal sebagai tindakan tambah, bukan halaman. Bar ini mengekalkan empat destinasi tetap bersama tindakan tambah, supaya tidak terlalu padat pada phone sempit.

## Keadaan sekarang

- Bottom nav ialah Utama, Buku, Resit dan Akaun; `+` di tengah.
- Peta dibuka sebagai route dari ikon di Home dan Buku.
- Halaman Buku sudah menggabungkan resipi dan tempat tersimpan, tetapi tajuknya “Buku saya”. Ia juga memaparkan tempat berdekatan yang belum tentu disimpan.
- Shopping dibuka dari ikon pada Home dan daripada resipi.

## Struktur yang dicadangkan

### 1. Peta jadi tab sebenar

- Letakkan Peta sejurus selepas Utama dalam bottom nav dan navigation rail.
- Kekalkan kamera, carian, pin, pasar dan sheet tempat pada halaman Peta yang sama.
- Buang ikon Peta pendua daripada app bar Home dan halaman Simpanan. Pengguna boleh terus ketik tab Peta.
- Apabila route dari cawangan atau pasar meminta koordinat tertentu, buka tab Peta pada lokasi tersebut dan terus paparkan sheet yang diminta.

### 2. “Buku saya” menjadi halaman **Simpanan**

Gunakan nama **Simpanan** (`Saved` dalam English). Halaman ini mengandungi perkara yang pengguna atau keluarganya simpan, bukan senarai cadangan berdekatan.

- Carian di bahagian atas.
- Penapis mudah: `Semua`, `Resipi`, `Tempat`.
- Penapis keluarga/privasi digunakan apabila relevan; jangan himpunkan semua chip dalam satu baris pada skrin 320 px.
- Resipi dan tempat kekal dalam susunan terbaru apabila `Semua` dipilih.
- Pindahkan tempat berdekatan yang belum disimpan ke Home dan Peta supaya Simpanan tidak mencampurkan koleksi dengan cadangan.

### 3. Satu pintu masuk Simpanan dari beberapa halaman

Letakkan ikon bookmark dengan label aksesibiliti **Simpanan** pada:

- app bar Utama;
- app bar Peta;
- halaman detail resipi dan tempat;
- hasil kongsian yang sudah siap, sebagai tindakan `Buka Simpanan`.

Semua pintu masuk membuka route Simpanan yang sama. Jika pengguna datang dari Home atau Peta, butang kembali membawa mereka ke halaman asal. Selepas perkongsian diterima, `Buka Simpanan` membuka koleksi yang sama; item baharu akan muncul di bahagian atas apabila bacaan selesai.

## Aliran ringkas

```text
Utama ── ikon Simpanan ──┐
Peta ─── ikon Simpanan ───┤
Resipi/tempat ─ ikon ─────┼──> Simpanan
Kongsian siap ─ Buka ────┘

Bottom nav: Utama | Peta | + | Resit | Akaun
```

## Responsif dan aksesibiliti

- **Phone hingga 599 px:** bottom nav dengan empat destinasi dan `+`. Ikon Simpanan tersedia pada app bar; beri tooltip dan label pembaca skrin yang jelas.
- **600 px ke atas:** kekalkan navigation rail dan turutan Utama → Peta → Resit → Akaun. Simpanan kekal boleh dicapai melalui ikon app bar; halaman senarainya menggunakan lebar bacaan yang selesa.
- **320 px:** pastikan carian dan tiga penapis Simpanan tidak memaksa satu baris melimpah. Benarkan penapis meleret mendatar atau pindahkan penapis tambahan ke helaian.
- **Peta:** guna ruang kandungan penuh pada skrin lebar; jangan letakkan Simpanan sebagai overlay yang menutup peta.
- Gunakan label MS/EN yang pendek dan uji tooltip, fokus papan kekunci serta target sentuh.

## Perubahan struktur yang dilaksanakan

1. Peta ialah tab kedua pada bottom nav dan navigation rail. Widget peta hanya dicipta apabila tab pertama kali dibuka, kemudian state kamera kekal apabila tab bertukar.
2. `PlacesMapPage.active` ikut tab yang kelihatan. Permintaan lokasi awal dan kemas kini foreground hanya berjalan pada tab Peta.
3. Senarai resipi dan tempat dibuka melalui route `/saved` dengan tajuk Simpanan, carian, penapis Semua/Resipi/Tempat, serta penapis keluarga dan lawatan pada baris berasingan. Cadangan berdekatan tidak dipaparkan dalam route ini.
4. `SavedButton` dikongsi oleh Home, Peta dan detail resipi/tempat. Selepas perkongsian selesai, tindakan “Buka simpanan” membuka route yang sama.
5. Route `/map?lat=&lng=&market=` membuka Home pada tab Peta dan mengekalkan fokus lokasi serta helaian pasar. Pautan peta lama dari detail dan kad pasar kekal berfungsi.
6. Susunan indeks tab dan pembukaan side Calories pada Resit dikemas kini: Utama 0, Peta 1, Resit 2, Akaun 3.
7. Store concepts yang ada masih memaparkan navigasi terdahulu. Rakam semula selepas perubahan ini sebelum digunakan untuk review listing. Lihat [`store/screens/CAPTURE_PLAN.md`](../../store/screens/CAPTURE_PLAN.md).

## Kenapa susunan ini

Peta ialah tindakan utama untuk mencari dan membuka tempat, jadi tab kedua menjadikannya sentiasa nampak. Simpanan pula penting tetapi tidak perlu mengambil satu lagi slot bottom bar: ikon yang sama pada Home, Peta, detail dan selepas kongsian menjadikannya mudah dicapai tanpa mengecilkan semua slot pada phone sempit.
