# absen_mobile

Rencana fitur berikutnya ada di [Pembaruan Mendatang](ROADMAP.md).
Perbandingan produk ada di [Referensi UI, UX, dan Fitur](REFERENSI_PRODUK.md).

Branding (nama, logo, warna utama, dan warna latar) dibaca dari endpoint `/api/v1/branding` di web. Konfigurasi terakhir disimpan sebagai cache agar aplikasi tetap dapat dibuka saat offline. Mobile mengirim foto ke API web; pemilihan Telegram/R2/S3 dilakukan oleh admin di web.

Saat membangun untuk deployment Vercel baru, tentukan URL API dengan `--dart-define=API_BASE_URL=https://alamat-web-anda`. Ikon launcher dan nama aplikasi di home screen HP hanya berubah setelah build dan distribusi aplikasi baru.

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
