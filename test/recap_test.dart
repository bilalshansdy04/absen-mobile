import 'dart:convert';

import 'package:absen_mobile/services/recap.dart';
import 'package:absen_mobile/services/api_service.dart';
import 'package:absen_mobile/screens/recap_screen.dart';
import 'package:absen_mobile/config/api_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  final logs = [
    {
      'attendance_date': '2024-02-05',
      'check_in_at': '2024-02-05T08:00:00+07:00',
    },
    {
      'attendance_date': '2024-02-04',
      'check_in_at': '2024-02-04T23:15:00+07:00',
      'check_out_at': '2024-02-05T02:00:00+07:00',
      'check_in_address': 'Kantor pusat',
      'check_in_tg_file_id': 'photo',
    },
    {
      'attendance_date': '2024-02-29',
      'check_in_at': '2024-02-29T07:00:00+07:00',
      'check_out_at': '2024-02-29T15:00:00+07:00',
    },
  ];
  final queue = [
    {
      'day': '2024-02-05',
      'action': 'check-out',
      'state': 'waiting',
      'captured': '2024-02-05T15:00:00+07:00',
    },
  ];
  test('Rekap mengecualikan durasi tertunda dan memakai tanggal mulai untuk shift malam', () {
    final stats = MonthlyRecap(DateTime.utc(2024, 2), [
      ...logs,
      {
        'attendance_date': '2024-03-01',
        'check_in_at': '2024-03-01T08:00:00+07:00',
      },
    ], queue);
    expect(stats.days, 29);
    expect(stats.logs.length, 3);
    expect(stats.completed, 2);
    expect(stats.total, const Duration(hours: 10, minutes: 45));
    expect(stats.average, const Duration(hours: 5, minutes: 22, seconds: 30));
    expect(stats.weeks.first, const Duration(hours: 2, minutes: 45));
    expect(stats.weeks.last, const Duration(hours: 8));
    expect(stats.pending.keys, [5]);
  });

  testWidgets('Rekap layar kecil, filter, detail foto, dan ganti bulan', (
    tester,
  ) async {
    await initializeDateFormatting('id_ID', null);
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    ApiConfig.baseUrlOverride = 'https://recap.invalid';
    ApiService.skipSecureStorage = true;
    ApiService.httpClient = MockClient((req) async {
      final month = req.url.queryParameters['month'];
      return http.Response(
        jsonEncode({
          'month': month,
          'history': month == '2024-02' ? logs : [],
          'missing': month == '2024-02' ? ['2024-02-06'] : [],
        }),
        200,
      );
    });
    String? opened;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RecapScreen(
            today: '2024-02-29',
            recent: logs,
            events: queue,
            offline: false,
            syncTile: null,
            refresh: () async {},
            onPhotos: (row) async {
              opened = row['attendance_date'];
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tanpa presensi'), findsOneWidget);
    expect(find.text('10 jam 45 mnt'), findsOneWidget);
    expect(find.text('Menunggu sinkronisasi'), findsOneWidget);
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(find.text('Selesai').last);
    expect(find.text('Menunggu sinkronisasi'), findsNothing);
    await tap(find.text('4'));
    expect(find.text('Kantor pusat'), findsOneWidget);
    await tap(find.text('Lihat bukti foto'));
    expect(opened, '2024-02-04');
    await tap(find.byTooltip('Bulan sebelumnya'));
    expect(find.text('Januari 2024'), findsOneWidget);
    expect(find.text('Kantor pusat'), findsNothing);
    expect(find.text('Belum ada presensi untuk pilihan ini.'), findsOneWidget);
  });
}
