import 'dart:convert';

import 'package:absen_mobile/config/api_config.dart';
import 'package:absen_mobile/screens/team_screen.dart';
import 'package:absen_mobile/services/api_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  testWidgets('Tim di layar kecil, filter, pencarian dan pencabutan akses', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await initializeDateFormatting('id_ID', null);
    ApiConfig.baseUrlOverride = 'https://team.invalid';
    ApiService.skipSecureStorage = true;
    var revoked = false;
    ApiService.httpClient = MockClient((req) async {
      expect(req.url.path, '/api/v1/attendance/team');
      if (revoked) return http.Response('{"error":"Akses ditolak"}', 403);
      return http.Response(
        jsonEncode({
          'day': '2026-12-22',
          'updated': '2026-12-22T12:00:00+07:00',
          'members': [
            {
              'full_name': 'Ayu',
              'employee_code': 'M01',
              'check_in_at': '2026-12-22T00:15:00Z',
            },
            {'full_name': 'Deni', 'employee_code': 'M02', 'absence': 'Cuti'},
            {'full_name': 'Sari', 'employee_code': 'M03'},
            {
              'full_name': 'Rani',
              'employee_code': 'M04',
              'check_in_at': '2026-12-22T00:15:00Z',
              'check_out_at': '2026-12-22T04:15:00Z',
            },
          ],
        }),
        200,
      );
    });
    await tester.pumpWidget(const MaterialApp(home: TeamScreen()));
    await tester.pumpAndSettle();
    expect(find.text('2 dari 4'), findsOneWidget);
    expect(find.text('Belum masuk · 1'), findsOneWidget);
    await tester.tap(find.text('Cuti · 1'));
    await tester.pumpAndSettle();
    expect(find.text('Deni'), findsOneWidget);
    expect(find.text('Ayu'), findsNothing);
    await tester.tap(find.text('Semua · 4'));
    await tester.enterText(find.byType(TextField), 'm01');
    await tester.pumpAndSettle();
    expect(find.text('Masuk 07:15'), findsOneWidget);
    revoked = true;
    await tester.tap(find.byTooltip('Perbarui'));
    await tester.pumpAndSettle();
    expect(find.text('Ayu'), findsNothing);
    expect(find.textContaining('Akses tim'), findsOneWidget);
  });
}
