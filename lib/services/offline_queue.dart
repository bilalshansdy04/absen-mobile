import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import 'package:workmanager/workmanager.dart';

import '../config/api_config.dart';
import 'api_service.dart';

typedef Entry = Map<String, dynamic>;

String workday(DateTime t) =>
    t.toUtc().add(const Duration(hours: 3)).toIso8601String().substring(0, 10);

@pragma('vm:entry-point')
void attendanceWorker() {
  Workmanager().executeTask((_, _) async {
    try {
      final q = await OfflineQueue.current();
      return q == null || await q.send();
    } catch (_) {
      return false;
    }
  });
}

class OfflineQueue {
  static const _storage = FlutterSecureStorage();
  static final _cipher = AesGcm.with256bits();
  final String base, user, token;
  String get scope => '$base|$user';
  OfflineQueue._(this.base, this.user, this.token);

  static Future<OfflineQueue?> current() async {
    if (ApiService.skipSecureStorage) return null;
    final token = await ApiService.getToken();
    if (token == null) return null;
    try {
      final payload = token.split('.')[1];
      final claims = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(payload))),
      );
      if (claims['exp'] * 1000 <= DateTime.now().millisecondsSinceEpoch) {
        return null;
      }
      return OfflineQueue._(await ApiConfig.getBaseUrl(), claims['sub'], token);
    } catch (_) {
      return null;
    }
  }

  Future<Database> get db async => openDatabase(
    '${await getDatabasesPath()}/attendance.db',
    version: 1,
    onCreate: (db, _) => db.execute(
      'CREATE TABLE queue(id TEXT PRIMARY KEY,scope TEXT,day TEXT,action TEXT,captured TEXT,state TEXT,reason TEXT,lease INTEGER DEFAULT 0,payload BLOB)',
    ),
  );

  Future<void> remember(Entry data) async {
    if (data['user']?['id'] != user) return;
    final cacheKey = 'attendance:$scope';
    if (data['features']?['offline'] == null) {
      await _storage.delete(key: cacheKey);
    } else {
      await _storage.write(key: cacheKey, value: jsonEncode(data));
    }
    final database = await db;
    final batch = database.batch();
    for (final receipt in data['receipts'] ?? []) {
      batch.update(
        'queue',
        {
          'state': receipt['state'],
          'reason': receipt['reason'],
          'payload': null,
        },
        where: 'scope=? AND id=? AND state=?',
        whereArgs: [scope, receipt['id'], 'review'],
      );
    }
    batch.delete(
      'queue',
      where: "scope=? AND state IN ('synced','rejected') AND day<?",
      whereArgs: [
        scope,
        workday(DateTime.now().subtract(const Duration(days: 30))),
      ],
    );
    await batch.commit(noResult: true);
  }

  Future<Entry?> cached() async {
    final raw = await _storage.read(key: 'attendance:$scope');
    if (raw == null) return null;
    final data = jsonDecode(raw) as Entry;
    if (data['user']?['id'] != user || data['features']?['offline'] == null) {
      return null;
    }
    return data;
  }

  Future<SecretKey> _key({bool create = false}) async {
    const name = 'attendance.encryption.v1';
    final raw = await _storage.read(key: name);
    if (raw != null) return SecretKey(base64Decode(raw));
    if (!create) throw StateError('Kunci perangkat tidak tersedia.');
    final key = await _cipher.newSecretKey();
    await _storage.write(
      key: name,
      value: base64Encode(await key.extractBytes()),
    );
    return key;
  }

  Future<List<Entry>> entries() async => (await db).rawQuery(
    'SELECT id,day,action,captured,state,reason,lease FROM queue WHERE scope=? ORDER BY rowid DESC',
    [scope],
  );

  Future<String> enqueue({
    required String action,
    required File file,
    required DateTime captured,
    required double lat,
    required double lng,
    required String address,
    required bool offline,
  }) async {
    final id = const Uuid().v4();
    final time = captured.toUtc().toIso8601String();
    final header = utf8.encode(
      jsonEncode({
        'lat': '$lat',
        'lng': '$lng',
        'address': address,

        'offline': '$offline',
      }),
    );
    // Keep the encrypted row below Android's cursor window, even for a 1.5 MB JPEG.
    final data = BytesBuilder(copy: false)
      ..add(header)
      ..addByte(0)
      ..add(await file.readAsBytes());
    final encrypted = await _cipher.encrypt(
      data.takeBytes(),
      secretKey: await _key(create: true),
      aad: utf8.encode('$scope|$id|$action|$time'),
    );
    final database = await db;
    await database.transaction((tx) async {
      final day = workday(captured);
      final duplicate = await tx.query(
        'queue',
        columns: ['id'],
        where: "scope=? AND day=? AND action=? AND state IN ('waiting','sending','review')",
        whereArgs: [scope, day, action],
      );
      if (duplicate.isNotEmpty) {
        throw ApiException('Presensi sudah masuk antrean.');
      }
      await tx.insert('queue', {
        'id': id,
        'scope': scope,
        'day': day,
        'action': action,
        'captured': time,
        'state': 'waiting',
        'payload': Uint8List.fromList(encrypted.concatenation()),
      });
    });
    await schedule(id);
    return id;
  }

  Future<void> schedule(String id) async {
    if (!Platform.isAndroid) return;
    try {
      await Workmanager().registerOneOffTask(
        'upload-$id',
        'attendance-sync',
        existingWorkPolicy: ExistingWorkPolicy.keep,
        initialDelay: const Duration(seconds: 15),
        constraints: Constraints(networkType: NetworkType.connected),
      );
    } catch (_) {
      /* Foreground and resume retries remain available. */
    }
  }

  Future<Entry> _upload(Entry row) async {
    final id = row['id'];
    final box = SecretBox.fromConcatenation(
      row['payload'] as Uint8List,
      nonceLength: 12,
      macLength: 16,
    );
    final bytes = await _cipher.decrypt(
      box,
      secretKey: await _key(),
      aad: utf8.encode('$scope|$id|${row["action"]}|${row["captured"]}'),
    );
    final separator = bytes.indexOf(0);
    final fields =
        jsonDecode(utf8.decode(bytes.sublist(0, separator))) as Entry;
    final photo = bytes.sublist(separator + 1);
    if (row['reason'] != null) fields['offline'] = 'true';
    final request =
        http.MultipartRequest('POST', Uri.parse('$base/api/v1/attendance/sync'))
          ..headers['Authorization'] = 'Bearer $token'
          ..fields.addAll(fields.cast<String, String>())
          ..fields.addAll({
            'id': id,
            'action': row['action'],
            'captured': row['captured'],
            'user': user,
          })
          ..files.add(
            http.MultipartFile.fromBytes('photo', photo, filename: '$id.jpg'),
          );
    final response = await http.Response.fromStream(
      await ApiService.httpClient.send(request),
    );
    if (response.statusCode >= 500 ||
        [408, 429].contains(response.statusCode)) {
      throw const SocketException('Coba lagi');
    }
    final body = jsonDecode(response.body);
    if (response.statusCode != 200) {
      throw ApiException(
        body['error'] ?? 'Unggahan ditolak',
        statusCode: response.statusCode,
      );
    }
    if (body['ok'] != true ||
        body['id'] != id ||
        !['synced', 'rejected', 'review'].contains(body['state'])) {
      throw const FormatException();
    }
    return body;
  }

  Future<bool> send({bool retry = false}) async {
    final database = await db;
    if (retry) {
      await database.rawUpdate(
        "UPDATE queue SET state='waiting' WHERE scope=? AND state='failed'",
        [scope],
      );
    }
    while (true) {
      if (await ApiService.getToken() != token ||
          await ApiConfig.getBaseUrl() != base) {
        return false;
      }
      final now = DateTime.now().millisecondsSinceEpoch;
      final rows = await database.rawQuery(
        "SELECT * FROM queue WHERE scope=? AND state IN ('waiting','sending') ORDER BY rowid LIMIT 1",
        [scope],
      );
      if (rows.isEmpty) return true;
      final row = rows.first;
      final id = row['id'] as String;
      final lease = now + 90000;
      final changed = await database.rawUpdate(
        "UPDATE queue SET state='sending',lease=? WHERE id=? AND state IN ('waiting','sending') AND lease<?",
        [lease, id, now],
      );
      if (changed == 0) return false;
      final update = <String, dynamic>{
        'state': 'waiting',
        'reason': 'Belum terhubung ke server',
        'lease': 0,
      };
      try {
        final response = await _upload(row)
            .timeout(const Duration(seconds: 60));
        update.addAll({
          'state': response['state'],
          'reason': response['reason'],
          'payload': null,
        });
      } on ApiException catch (e) {
        update['reason'] = e.message;
        if (e.statusCode != 401) update['state'] = 'failed';
      } on SecretBoxAuthenticationError {
        update.addAll({
          'state': 'failed',
          'reason': 'Foto tersimpan tidak dapat dibuka. Hubungi admin.',
        });
      } catch (_) {
        /* Keep encrypted payload until the server acknowledges it. */
      }
      await database.update(
        'queue',
        update,
        where: 'id=? AND lease=?',
        whereArgs: [id, lease],
      );
      if (update['state'] == 'waiting') {
        if (retry) await schedule(id);
        return false;
      }
    }
  }
}
