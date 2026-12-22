# Changelog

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
