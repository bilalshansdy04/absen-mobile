# Uji aplikasi di Android

APK debug di `build/app/outputs/flutter-apk/app-debug.apk` memakai API lokal melalui USB. Build ulang dengan `flutter build apk --debug --dart-define=API_BASE_URL=http://127.0.0.1:3000`. Untuk pengujian tanpa kabel, gunakan URL HTTPS server yang sudah menjalankan versi web yang sama saat build.

1. Jalankan `npm run dev` dari folder absen-web jika port 3000 belum aktif. Pastikan penyimpanan foto Telegram, R2, atau S3 sudah berfungsi.
2. Di web, buka Pengaturan → Fitur web dan mobile → Presensi offline. Pilih Aktif, tentukan batas unggah dan simpan. Gunakan akun uji. Presensi yang dikirim ke server akan masuk ke log sebenarnya.
3. Hubungkan HP dengan USB debugging aktif dan izinkan laptop ini. Jalankan dari PowerShell di folder absen-mobile.

```powershell
D:/Android/sdk/platform-tools/adb.exe -d install -r build/app/outputs/flutter-apk/app-debug.apk
D:/Android/sdk/platform-tools/adb.exe -d reverse tcp:3000 tcp:3000
```

4. Masuk saat server terhubung dan muat ulang beranda. Pastikan menu Sinkronisasi muncul di Riwayat. Sesi dan pengaturan harus sudah tersimpan sebelum koneksi putus.
5. Cabut USB untuk memutus akses ke server. Muat ulang beranda. Biarkan GPS aktif dan ambil foto. Konfirmasi kirim. Cek status menunggu di Riwayat → Sinkronisasi. Tutup lalu buka aplikasi dan pastikan antrean masih ada. Check-out bisa dilakukan setelah check-in lokal.
6. Sambungkan USB kembali dan ulangi perintah `adb.exe -d reverse tcp:3000 tcp:3000` dengan lokasi adb di atas. Aktifkan jaringan agar Android mengizinkan pekerjaan latar belakang. Sistem dapat menunda pekerjaan ketika baterai dibatasi. Buka kembali aplikasi atau gunakan Coba lagi untuk menyinkronkan segera.
7. Pastikan hanya satu log dibuat dan foto bisa dibuka. Jika perlu persetujuan, buka Tinjauan offline di admin. Setujui masuk sebelum pulang. Untuk duplikat, tolak kiriman kedua. Keputusan muncul setelah beranda diperbarui.

Sesi kedaluwarsa memerlukan login ulang dengan akun yang sama. Menghapus data aplikasi atau mencopot aplikasi menghilangkan antrean yang belum terkirim. Waktu pengambilan bersumber dari perangkat dan dapat berbeda dari waktu diterima server. Hari kerja berganti pukul 04.00 WIB.

## Uji pengingat shift Phase 9

1. Hubungkan HP ke API lokal lewat USB sesuai langkah di atas. Di Pengaturan → Fitur web dan mobile, aktifkan Jadwal dan shift serta Pengingat shift. Bawaan pengingat masuk 15 menit dan pulang 5 menit sebelum waktunya. Masing-masing menerima 0–120 menit. Nol berarti tepat pada jam jadwal.
2. Buat shift uji untuk pekerja yang belum presensi. Atur jam mulai 20 menit dari sekarang dengan pengingat 15 menit sebelumnya. Muat ulang beranda di HP, ketuk Aktifkan pengingat shift, lalu izinkan notifikasi. Periksa waktu pengingat berikutnya dalam WIB.
3. Tutup aplikasi tanpa paksa berhenti dan putuskan koneksi. Periksa notifikasi lokal dan ketuk untuk membuka aplikasi. Android bisa menunda pengiriman, terutama saat penghemat baterai aktif. Ulangi pengujian dengan memulai ulang HP lalu buka kunci sebelum jadwal pengingat.
4. Uji check-in lebih awal. Setelah beranda diperbarui, hanya pengingat pulang yang tersisa untuk hari itu. Check-out, izin atau cuti yang disetujui meniadakan pengingat hari itu. Jika pengingat pulang jatuh sebelum atau saat mulai shift, aplikasi memakai waktu selesai shift.
5. Uji penonaktifan fitur lalu muat ulang beranda saat terhubung. Pastikan kartu hilang. Keluar akun juga menghapus pengingat. Perubahan di web baru berlaku di HP setelah beranda mengambil data server. Maksimal 31 shift terdekat disimpan.

## Uji Tim Hari Ini Phase 8

1. Gunakan server lokal, instal APK dan jalankan adb reverse seperti di atas. Presensi offline tidak wajib diaktifkan untuk uji tim.
2. Di web, buka Pengaturan → Fitur web dan mobile dan pastikan Tim Hari Ini aktif. Di Kelola Tim, pilih satu Admin Operasional untuk setiap akun Operasional / Checker yang akan diuji. Klik Simpan per baris.
3. Masuk di HP sebagai Admin Operasional. Buka Tim Hari Ini dari beranda. Cari anggota dengan nama atau ID, lalu uji filter. Hadir berarti sudah masuk dan belum pulang. Ringkasan sudah check-in mencakup Hadir dan Pulang.
4. Pindahkan anggota ke koordinator lain di web. Tarik layar tim ke bawah untuk memperbarui. Anggota itu harus hilang dari tim lama. Pastikan akun Checker tidak memiliki pintasan tim.
5. Hanya presensi yang sudah sampai di server yang terlihat. Belum masuk tidak berarti absen. Periksa waktu pembaruan, shift dan status sinkronisasi pekerja. Jam memakai WIB dengan pergantian hari kerja pukul 04.00.

## Uji Rekap Saya

Gunakan web dan APK terbaru. Masuk lalu buka Riwayat. Geser kalender untuk berganti bulan, ketuk tanggal untuk melihat detail, lalu pilih Lihat bukti foto. Bandingkan hari hadir, durasi dan grafik dengan log di admin. Minggu dimulai hari Senin. Shift lintas tengah malam dihitung pada tanggal kerja ketika check-in tercatat.

Saat koneksi terputus, data parsial diberi penanda dan angka bulanan disembunyikan. Entri antrean baru masuk ke total setelah server mencatatnya. Di web, buka Pengaturan → Fitur web dan mobile → Rekap Saya, lalu pilih Nonaktif untuk mengembalikan daftar 30 hari. Muat ulang beranda setelah menyimpan.

## Uji jadwal dan pengajuan Phase 7

1. Gunakan koneksi USB dan perintah adb reverse di atas. Masuk ke web sebagai admin dan ke HP sebagai pekerja yang berbeda. Pastikan fitur jadwal dan pengajuan aktif.
2. Di web, buka /shifts dan buat shift untuk pekerja tersebut. Satu hari kerja berlangsung dari pukul 04.00 sampai 03.59 WIB dan memuat satu shift. Muat ulang beranda HP lalu buka Jadwal Saya.
3. Di HP, buka Pengajuan → Buat pengajuan. Kirim cuti dan periksa statusnya. Buka /requests di web, lalu setujui. Perbarui data HP untuk memeriksa keputusan dan notifikasi jika diaktifkan.
4. Coba koreksi jam masuk pada hari lain. Periksa log sebelum dan sesudah persetujuan. Untuk shift pukul 08.00 dengan toleransi 10 menit, masuk pukul 08.15 dihitung terlambat 5 menit.
5. Cek Riwayat untuk bulan terkait. Hari terjadwal tanpa presensi hanya dihitung setelah hari kerja berakhir. Izin dan cuti yang disetujui serta antrean lokal yang masih menunggu tidak masuk hitungan tersebut.
