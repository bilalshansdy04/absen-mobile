import 'package:absen_mobile/config/api_config.dart';
import 'package:absen_mobile/config/branding.dart';
import 'package:absen_mobile/services/api_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'branding follows the shared API and keeps its last value offline',
    () async {
      expect(Branding.instance.primary, const Color(0xFF047857));
      ApiConfig.baseUrlOverride = 'https://example.test';
      ApiService.httpClient = MockClient((request) async {
        expect(request.url.path, '/api/v1/branding');
        return http.Response(
          '{"app_name":"Presensi Umum","primary_color":"#125478","background_color":"#F0F4F8","logo_url":"/api/v1/branding/logo","updated_at":"v1"}',
          200,
        );
      });
      await Branding.instance.refresh();
      expect(Branding.instance.name, 'Presensi Umum');
      expect(Branding.instance.primary, const Color(0xFF125478));
      expect(Branding.instance.background, const Color(0xFFF0F4F8));
      expect(
        await Branding.instance.getLogoUrl(),
        'https://example.test/api/v1/branding/logo?v=v1',
      );

      ApiService.httpClient = MockClient(
        (_) async => throw Exception('offline'),
      );
      await Branding.instance.refresh();
      expect(Branding.instance.name, 'Presensi Umum');
      expect(Branding.instance.primary, const Color(0xFF125478));
    },
  );
}
