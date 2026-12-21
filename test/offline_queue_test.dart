import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:absen_mobile/config/api_config.dart';
import 'package:absen_mobile/services/api_service.dart';
import 'package:absen_mobile/services/offline_queue.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqlite3/open.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Antrean terlindungi, pulih setelah restart, dan terkirim berurutan tanpa duplikat', () async {
    if (Platform.isWindows) {
      open.overrideFor(
        OperatingSystem.windows,
        () => DynamicLibrary.open('winsqlite3.dll'),
      );
    }
    databaseFactory = databaseFactoryFfiNoIsolate;
    final dir = await Directory.systemTemp.createTemp('absen-test-');
    await databaseFactory.setDatabasesPath(dir.path);
    FlutterSecureStorage.setMockInitialValues({});
    ApiConfig.baseUrlOverride = 'https://attendance.invalid';
    Future<OfflineQueue> session(String id) async {
      final claims = base64Url.encode(
        utf8.encode(jsonEncode({'sub': id, 'exp': 4102444800})),
      );
      ApiService.inMemoryTokenOverride = 'test.$claims.test';
      return (await OfflineQueue.current())!;
    }

    final q = await session('alice');
    addTearDown(() async {
      await (await q.db).close();
      await dir.delete(recursive: true);
    });
    final file = await File('${dir.path}/a.jpg').writeAsString('foto-pribadi');
    final captured = DateTime.parse('2026-12-21T03:59:00+07:00');
    Future<String> add(String action) => q.enqueue(
      action: action,
      file: file,
      captured: captured,
      lat: -7,
      lng: 112,
      address: 'Lokasi-rumah',
      offline: true,
    );
    final first = await add('check-in');
    await expectLater(add('check-in'), throwsA(isA<ApiException>()));
    final last = await add('check-out');
    expect(workday(captured), '2026-12-20');
    expect(workday(captured.add(const Duration(minutes: 1))), '2026-12-21');
    ApiService.httpClient = MockClient((_) async => http.Response('busy', 503));
    expect(await q.send(), false);
    final db = await q.db;
    final blob = (await db.query('queue')).first['payload'] as List<int>;
    expect(latin1.decode(blob), isNot(contains('foto-pribadi')));
    expect(latin1.decode(blob), isNot(contains('Lokasi-rumah')));
    await db.close();
    expect(await (await session('bob')).entries(), isEmpty);
    final reopened = await session('alice');
    final ids = [first, last];
    var calls = 0;
    ApiService.httpClient = MockClient((r) async {
      final id = ids[calls++];
      expect(r.body, contains(id));
      expect(r.body, contains('foto-pribadi'));
      return http.Response(
        jsonEncode({'ok': true, 'id': id, 'state': 'synced'}),
        200,
      );
    });
    await Future.wait([reopened.send(), reopened.send()]);
    expect(calls, 2);
    expect(
      (await reopened.entries()).every((r) => r['state'] == 'synced'),
      true,
    );
    expect(
      (await (await reopened.db).query('queue'))
          .every((r) => r['payload'] == null),
      true,
    );
  });
}
