import 'dart:convert';

import 'package:absen_mobile/config/api_config.dart';
import 'package:absen_mobile/config/app_theme.dart';
import 'package:absen_mobile/screens/account_home.dart';
import 'package:absen_mobile/services/api_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  testWidgets('Admin dapat mencari dan hanya memutuskan pengajuan menunggu', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await initializeDateFormatting('id_ID', null);
    ApiConfig.baseUrlOverride = 'https://admin.invalid';
    ApiService.skipSecureStorage = true;
    ApiService.httpClient = MockClient((req) async {
      final status = req.url.queryParameters['status'];
      final person = {'full_name': 'Indah Permata', 'employee_code': '123'};
      return http.Response(
        jsonEncode({
          if (status == null) ...{
            'today': '2026-12-22',
            'metrics': {'total_active_members': 2, 'checked_in_today': 1},
            'logs': [person],
          } else
            'requests': [
              {
                ...person,
                'kind': 'Izin',
                'first_day': '2026-12-24',
                'last_day': '2026-12-24',
                'status': status,
                'reason': 'Acara keluarga',
              },
            ],
        }),
        200,
      );
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const AdminHome(user: {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('50%'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Indah');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Indah'), findsOneWidget);
    await tester.tap(find.text('Pengajuan'));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.widgetWithText(OutlinedButton, 'Tolak')),
      tester.getSize(find.widgetWithText(FilledButton, 'Setujui')),
    );
    for (final status in ['Disetujui', 'Ditolak']) {
      await tester.tap(find.text(status));
      await tester.pumpAndSettle();
      expect(find.text('Acara keluarga'), findsOneWidget);
      expect(find.text('Setujui'), findsNothing);
      expect(find.text('Tolak'), findsNothing);
    }
  });
}
