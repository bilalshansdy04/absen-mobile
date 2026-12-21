# Uji AbsenKu di HP dan web · Fase 0–9

Gunakan satu APK fase 9 untuk seluruh pengujian. Centang hanya jika hasilnya sesuai. Fase 0–4 dikelompokkan kembali berdasarkan fungsi yang ada karena catatan lama tidak merinci batas tiap fase. Fase 5–9 mengikuti ROADMAP.md.

## Persiapan

- [ ] Gunakan lingkungan uji. Server lokal bisa terhubung ke database dan penyimpanan bersama. Pastikan tujuan koneksinya sebelum mengubah pengaturan global atau mengirim foto. Catat pengaturan awal untuk dipulihkan.
- [ ] Buka http://localhost:3000 di laptop. Jika portal proyek ini sudah aktif, gunakan server itu. Jika belum, buka PowerShell dan jalankan perintah berikut. Biarkan terminal terbuka.

```powershell
Set-Location D:\Projects\absen\general\absen-web
npm run dev
```

- [ ] Aktifkan USB debugging, sambungkan kabel data dan izinkan laptop di HP. Buka PowerShell kedua.

```powershell
Set-Location D:\Projects\absen\general\absen-mobile
D:/Android/sdk/platform-tools/adb.exe -d devices
D:/Android/sdk/platform-tools/adb.exe -d install -r build/app/outputs/flutter-apk/app-debug.apk
D:/Android/sdk/platform-tools/adb.exe -d reverse tcp:3000 tcp:3000
```

- [ ] Pastikan HP berstatus device dan instalasi menghasilkan Success. Ulangi perintah reverse setelah setiap sambung ulang USB. Jika aplikasi tidak bisa masuk, cek portal laptop dan buka http://127.0.0.1:3000 di browser HP.
- [ ] Di Manajemen Akun, siapkan dua akun Operasional / Checker (A untuk online, B untuk offline) dan dua Admin Operasional (K1 dan K2 untuk cek batas akses). Gunakan Super Admin di web. Gunakan akun baru tanpa log hari ini. Aktifkan lokasi, jam otomatis, kamera dan jaringan.
- [ ] Pastikan penyimpanan foto yang aktif berfungsi. Untuk tes pertama cukup gunakan Telegram. Hari presensi berganti pukul 04.00 WIB. Jangan ubah jam HP untuk menyimulasikan hari lain.

## 0 · Konfigurasi bersama

- [ ] Di Pengaturan → Tampilan aplikasi, ubah nama menjadi AbsenKu Uji, pilih warna berbeda dan unggah logo uji. Simpan, muat ulang web dan buka ulang aplikasi. Nama, warna dan logo di dalam aplikasi mengikuti web. Ikon dan label di layar utama Android tetap seperti saat APK dibuat.
- [ ] Nonaktifkan Pengajuan pekerja, simpan dan segarkan beranda HP. Pintasan hilang. Aktifkan kembali dan pastikan muncul.
- [ ] Opsional bila tersedia penyimpanan uji kedua. Setelah fase 4, uji koneksi R2 atau S3, aktifkan, unggah foto baru dengan akun lain, lalu buka foto lama dan baru di galeri. Keduanya harus terbaca. Pulihkan penyedia awal dan pertahankan akses ke penyedia lama.

## 1 · Pembukaan aplikasi dan login

- [ ] Dalam kondisi logout, tutup lalu buka aplikasi. Amati splash, animasi lingkaran dan kemunculan formulir. Tidak ada layar kosong berkepanjangan atau tombol tertutup keyboard. Animasi bisa dipersingkat bila perangkat mengurangi gerakan.
- [ ] Masukkan sandi salah. Ada pesan kesalahan dan pengguna tetap di login. Masuk sebagai A dengan data benar. Jika diminta ganti sandi, selesaikan dan gunakan sandi baru untuk login berikutnya.

## 2 · Transisi dan beranda

- [ ] Amati transisi portal ke beranda. Nama, ID, tanggal dan status sesuai A. Sebelum presensi, aksi utama adalah check-in.
- [ ] Tutup dan buka kembali saat sesi masih aktif. Akun tetap sama. Tarik untuk memperbarui, periksa waktu dan pastikan halaman selesai memuat.

## 3 · Navigasi dan interaksi

- [ ] Pindah antara beranda, riwayat dan profil. Coba tombol kembali dan ukuran font lebih besar. Teks penting, tombol dan menu tetap dapat digunakan.
- [ ] Aktifkan pemberitahuan, kirim pesan uji dari web hanya ke A. Segarkan HP, buka lonceng dan baca pesan. Jumlah belum dibaca berkurang. Periksa akun B tidak menerima pesan tersebut.
- [ ] Jika pengajuan nama aktif, ajukan nama uji dari profil A dan cek di Pengajuan Nama pada web. Tolak untuk mempertahankan nama semula, lalu cek status di HP.

## 4 · Presensi online

- [ ] Sebelum mengirim, tolak izin kamera atau lokasi. Aplikasi memberi petunjuk dan tidak membuat log. Beri izin kembali di Android. Jika batas lokasi aktif, coba radius yang tidak mencakup HP pada lingkungan uji lalu pulihkan. Presensi di luar radius harus ditolak.
- [ ] A mengambil foto, memeriksa pratinjau, mengulang foto lalu mengirim. Ketuk kirim dua kali. Hanya satu check-in tercatat di Log Kehadiran, foto dapat dibuka dan aksi berganti menjadi check-out.
- [ ] Lakukan check-out dengan foto baru. Periksa layar keberhasilan, jam masuk dan pulang, foto serta lokasi di web. Keduanya harus berada dalam satu log tanggal kerja yang sama.

## 5 · Presensi offline dan sinkronisasi

- [ ] Aktifkan Presensi offline di web. Masuk sebagai B saat online dan segarkan beranda. Pastikan menu Riwayat → Sinkronisasi muncul. Cabut USB, biarkan GPS aktif. Segarkan lalu lakukan check-in dengan foto. Status menunggu muncul dan tetap ada setelah aplikasi dibuka kembali.
- [ ] Lakukan check-out lokal. Tutup aplikasi tanpa paksa berhenti. Sambung USB, ulangi reverse dan pastikan internet aktif. Cek Log Kehadiran dari web sebelum membuka aplikasi. Catat apakah sinkronisasi latar belakang berjalan sendiri.
- [ ] Jika belum terkirim, buka aplikasi dan pilih Coba lagi. Catat hasil manual terpisah. Jika peninjauan aktif, setujui masuk lalu pulang di Tinjauan offline. Pastikan satu log lengkap, kedua foto terbaca dan antrean tidak menggandakan data. Jangan hapus data aplikasi saat antrean masih ada.

## 6 · Rekap Saya

- [ ] Kembali ke akun A, buka Riwayat, pilih tanggal fase 4 dan bandingkan jam, durasi, lokasi dan bukti foto dengan web. Periksa grafik mingguan, filter, bulan sebelumnya dan bulan tanpa data.
- [ ] Putuskan koneksi saat data lokal tersedia. Rekap parsial diberi tanda dan total bulanan tidak disajikan sebagai data lengkap. Sambungkan kembali dan ulangi reverse.

## 7 · Shift dan pengajuan

- [ ] Di Jadwal & Shift buat shift A untuk beberapa tanggal. Segarkan Jadwal Saya. Cocokkan nama shift, lokasi, tanggal dan jam. Coba shift malam 19.00–02.00 pada tanggal terpisah.
- [ ] Ajukan cuti untuk satu shift mendatang. Coba izin pada tanggal yang tumpang tindih, lalu ajukan izin pada tanggal lain. Tumpang tindih harus ditolak. Setujui cuti dan tolak izin dengan catatan di Pengajuan Pekerja. Cek status, catatan dan pemberitahuan pemohon.
- [ ] Untuk tanggal kerja lampau yang kosong, buat shift 08.00–17.00 dengan toleransi 10 menit. Ajukan koreksi masuk 08.15 dan pulang 17.00. Log belum berubah sebelum disetujui. Setelah persetujuan, cek Rekap Saya menampilkan terlambat 5 menit. Hari terjadwal lain yang sudah lewat tanpa log atau izin seharusnya masuk hitungan tanpa presensi.

## 8 · Tim Hari Ini

- [ ] Di Kelola Tim, tugaskan A ke K1 dan B ke K2. Masuk sebagai K1. Tim Hari Ini hanya berisi A. Uji filter, pencarian nama dan ID, serta jam masuk dan pulang. Anggota yang pulang tetap masuk jumlah sudah check-in.
- [ ] Pindahkan A ke K2. Segarkan daftar K1, lalu login K2. A hilang dari K1 dan muncul di K2. Akun A dan B tidak memiliki menu tim. Presensi offline baru terlihat setelah tersinkron.

## 9 · Pengingat shift Android

- [ ] Gunakan akun yang belum presensi hari ini, misalnya K1, atau pekerja uji baru. Aktifkan Jadwal dan shift serta Pengingat shift. Pilih 15 menit sebelum masuk dan 5 menit sebelum pulang. Buat shift mulai 20 menit dari sekarang dan berakhir 45 menit dari sekarang dalam hari kerja yang sama.
- [ ] Segarkan beranda, ketuk Aktifkan pengingat shift dan izinkan notifikasi. Kartu seharusnya menunjukkan pengingat masuk sekitar 5 menit lagi. Tutup aplikasi tanpa paksa berhenti dan cabut USB. Catat waktu notifikasi sebenarnya. Android dapat menunda alarm.
- [ ] Sambungkan USB dan ulangi reverse. Ketuk notifikasi, lakukan check-in lalu periksa kartu pengingat pulang. Pada pengujian pertama tunggu pengingat pulang. Pada shift lain coba check-out lebih awal dan pastikan pengingat pulang dibatalkan setelah beranda diperbarui.
- [ ] Uji satu perubahan per percobaan pada jadwal berikutnya. Cuti disetujui, fitur dimatikan atau logout harus membatalkan pengingat terkait. Perubahan web memerlukan pembaruan beranda online. Uji juga mulai ulang HP dan buka kunci sebelum waktunya.

## Catatan dan pemulihan

- [ ] Pastikan antrean kosong, pulihkan konfigurasi awal, logout dan matikan server dengan Ctrl+C jika kamu yang menjalankannya.

Untuk setiap kendala, catat fase, model HP, versi Android, peran akun, waktu WIB, langkah terakhir, hasil yang diharapkan dan aktual. Lampirkan tangkapan layar tanpa sandi, token atau data pribadi. Tandai tes yang belum dijalankan secara terpisah dari yang gagal.
