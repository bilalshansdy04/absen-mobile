# Changelog

## [v1.2.2]

- Beranda admin memakai tema Orbit, ringkasan kehadiran dan pencarian yang tetap aktif saat data dimuat.
- Filter pengajuan menampilkan Menunggu, Disetujui dan Ditolak. Buka karcis melalui Detail.
- Tombol Tolak dan Setujui berukuran seimbang dan hanya muncul untuk pengajuan menunggu.

## [v1.2.1] — 2026-12-22

### Perbaikan final UI presensi
- Foto bukti admin mobile dimuat dengan header sesi aktif dan tidak lagi memakai URL gambar anonim.
- Detail foto menampilkan loading/error yang aman dan tetap mendukung zoom.
- Tab riwayat pengajuan memakai filter status dari server.
- Filter kehadiran admin mendukung pencarian, rentang tanggal, Belum pulang, dan Ada foto.
- API pengajuan admin menghormati status Menunggu, Disetujui, dan Ditolak.
- Alamat panjang dipertahankan pada sinkronisasi dan watermark foto.

### Validasi
- Seluruh test Flutter lulus.
- `flutter analyze --no-pub` lulus.
- TypeScript web lulus.
- Test regresi records web lulus.

## [Unreleased] — attendance UI plan

### Admin mobile
- Added server-side request history tabs for Menunggu, Disetujui, and Ditolak.
- Added attendance search by employee name or ID.
- Added quick filters for Semua, Belum pulang, and Ada foto.
- Added custom date-range filtering for attendance logs.
- Added attendance evidence detail with Masuk/Pulang times, full addresses, photos, and zoom view.
- Added approval ticket access for approved requests.

### Web
- Improved responsive attendance log layouts for wide, compact, and narrow content areas.
- Preserved full attendance addresses in lists and evidence views.
- Added incomplete-attendance filtering to the admin logs API.

### Validation
- `flutter analyze --no-pub` passes.
- Mobile widget and request-flow tests pass.
- Web TypeScript validation passes.
