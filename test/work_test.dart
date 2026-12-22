import 'dart:convert';

import 'package:absen_mobile/config/api_config.dart';
import 'package:absen_mobile/screens/work_screen.dart';
import 'package:absen_mobile/services/api_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  testWidgets('Buka shift, kirim cuti dan lihat status di layar kecil', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await initializeDateFormatting('id_ID', null);
    ApiConfig.baseUrlOverride = 'https://work.invalid';
    ApiService.skipSecureStorage = true;
    final requests = <Map<String, dynamic>>[];
    ApiService.httpClient = MockClient((req) async {
      expect(req.url.path, '/api/v1/attendance/requests');
      if (req.method == 'POST') {
        final data = jsonDecode(req.body);
        expect(data['kind'], 'Cuti');
        expect(data['first'], '2026-12-24');
        expect(data['last'], data['first']);
        requests.add({
          ...data,
          'first_day': data['first'],
          'last_day': data['last'],
          'status': 'Menunggu',
        });
        return http.Response('{"ok":true}', 200);
      }
      return http.Response(jsonEncode({'requests': requests}), 200);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WorkLinks(
            agenda: const [
              {
                'day': '2026-12-24',
                'name': 'Pagi',
                'start': '08:00',
                'finish': '17:00',
                'site': 'Cabang Surabaya',
                'grace': 10,
              },
            ],
            today: '2026-12-24',
            shifts: true,
            requests: true,
            offline: false,
            refresh: () async {},
          ),
        ),
      ),
    );
    Future<void> tap(String label) async {
      final f = find.text(label);
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await tap('Jadwal Saya');
    expect(find.textContaining('Cabang Surabaya'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap('Pengajuan');
    await tap('Buat pengajuan');
    await tap('Cuti');
    await tap('Kirim pengajuan');
    expect(requests, isEmpty);
    await tester.enterText(find.byType(TextField), 'Acara keluarga');
    await tap('Kirim pengajuan');
    expect(find.text('Menunggu'), findsNWidgets(2));
    expect(find.text('Disetujui'), findsOneWidget);
    expect(find.text('Ditolak'), findsOneWidget);
    expect(find.text('Acara keluarga'), findsOneWidget);
    expect(requests.length, 1);
  });
}
