# Pembaruan Mendatang

Daftar ini adalah rencana produk, belum menjadi fitur aplikasi. Urutan dapat berubah setelah kebutuhan pelanggan pertama diketahui.

## Prioritas berikutnya

1. **Rekap Saya** — kalender presensi bulanan, total hari dan jam, detail lokasi, serta bukti foto. Memakai data presensi yang sudah tersedia; perlu rancangan API ringkasan agar pemuatan tetap ringan.
2. **Jadwal Saya** — shift, jam kerja, lokasi tugas, dan agenda mendatang. Membutuhkan pengelolaan jadwal di web admin, tabel database, dan API mobile.
3. **Pengajuan** — izin, cuti, dan koreksi presensi dengan alasan serta status persetujuan. Membutuhkan alur keputusan dan notifikasi di web admin.
4. **Tim Hari Ini** — ringkasan hadir/belum hadir/pulang untuk koordinator, dengan pembatasan akses berdasarkan peran.
5. **Presensi saat offline atau jaringan buruk** — foto dan data check-in/check-out disimpan sementara di HP, lalu disinkronkan otomatis ke API ketika koneksi kembali stabil. Pengguna melihat status menunggu, mengirim, berhasil, atau perlu dicoba lagi.

### Rincian presensi offline

- Simpan foto, aksi presensi, waktu pengambilan, dan lokasi di antrean lokal yang terlindungi; data tetap ada saat aplikasi ditutup atau HP restart.
- Coba unggah otomatis saat koneksi pulih, termasuk melalui pekerjaan latar belakang ketika sistem operasi mengizinkan; lanjutkan percobaan saat aplikasi dibuka kembali.
- API menerima ID unik per aksi agar percobaan ulang tidak membuat presensi ganda. Server mencatat waktu terima dan membedakannya dari waktu pengambilan di perangkat.
- Tampilkan **Menunggu sinkronisasi** sampai server mengonfirmasi. Jika ada benturan dengan data yang sudah tersimpan, tampilkan status perlu ditinjau dan sediakan penyelesaian di admin web.
- Ikuti pola status Jibble: penanda jelas saat mode offline, jumlah entri yang belum terkirim, ikon pada entri yang dibuat offline, dan halaman masalah unggah bila sinkronisasi gagal.
- Aturan penggunaan offline, batas waktu pengiriman, dan syarat lokasi/foto dikonfigurasi admin sebelum fitur diaktifkan untuk pelanggan.

## Kandidat setelah prioritas utama

- **Pengingat check-out** yang dapat diatur per organisasi dan mengikuti jadwal kerja.
- **Lokasi kerja** dengan panduan jarak dan aturan geofence yang dikonfigurasi admin.
- **Pusat bantuan** berisi cara presensi, pemeriksaan izin kamera/lokasi, dan laporan kendala.

## Arah UI berikutnya

Pelajari pola dashboard dan navigasi aplikasi Jibble sebagai referensi: status presensi yang langsung terlihat, akses cepat ke aksi utama, jadwal, rekap, dan tampilan tim. Buat komposisi, ikon, ilustrasi, serta identitas visual sendiri agar tetap sesuai sistem branding pelanggan di AbsenKu.

Perbandingan produk lain dicatat di [Referensi Produk](REFERENSI_PRODUK.md).
