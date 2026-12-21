# Pembaruan Mendatang

Prioritas berikutnya dapat berubah setelah uji di perangkat fisik.

## Phase 9 — siap diuji di Android

Pengingat shift memakai notifikasi lokal Android. Admin mengatur menit sebelum masuk dan pulang. Aplikasi memperbarui hingga 31 shift saat memuat beranda, mengecualikan izin atau cuti yang disetujui, dan menghapus pengingat saat keluar akun. Uji izin notifikasi, penghematan baterai dan mulai ulang HP mengikuti [panduan uji HP](UJI-ANDROID.md).

## Phase 8 — siap diuji di Android

**Tim Hari Ini** menampilkan presensi anggota aktif yang ditugaskan ke Admin Operasional melalui Kelola Tim. Pencarian nama dan ID, filter status, shift serta waktu masuk dan pulang tersedia saat terhubung ke server. Lihat [panduan uji HP](UJI-ANDROID.md).

## Phase 7 — siap diuji di Android

Admin dapat mengatur shift per orang dan rentang tanggal, lalu meninjau izin, cuti, serta koreksi. Di beranda mobile, buka Jadwal Saya atau Pengajuan. Rekap menghitung keterlambatan setelah toleransi dan hari terjadwal yang sudah lewat tanpa presensi. Lihat [panduan uji HP](UJI-ANDROID.md).

## Phase 6 — siap diuji di Android

Rekap Saya tersedia di tab Riwayat. Navigasi bulan, detail tanggal, grafik jam kerja per minggu, filter status, lokasi dan bukti foto memakai data akun yang masuk. Total dan rata-rata durasi hanya mencakup presensi lengkap. Entri lokal ditandai terpisah.

## Phase 5 — siap diuji di Android

Presensi offline menggunakan antrean SQLite, foto dan lokasi terenkripsi, serta pengiriman ulang melalui Android WorkManager. Web menyediakan batas waktu, persetujuan dan halaman tinjauan konflik. Mode ini nonaktif secara bawaan. Foto dan GPS tetap wajib. Lihat [panduan uji HP](UJI-ANDROID.md). Uji unggahan ke penyimpanan asli dan penjadwalan saat aplikasi ditutup masih diperlukan di HP.

## Kandidat setelah prioritas utama

- **Lokasi kerja** dengan panduan jarak dan aturan geofence yang dikonfigurasi admin.
- **Pusat bantuan** berisi cara presensi, pemeriksaan izin kamera/lokasi, dan laporan kendala.

## Arah UI berikutnya

Pelajari pola dashboard dan navigasi aplikasi Jibble sebagai referensi: status presensi yang langsung terlihat, akses cepat ke aksi utama, jadwal, rekap, dan tampilan tim. Buat komposisi, ikon, ilustrasi, serta identitas visual sendiri agar tetap sesuai sistem branding pelanggan di AbsenKu.

Perbandingan produk lain dicatat di [Referensi Produk](REFERENSI_PRODUK.md).
