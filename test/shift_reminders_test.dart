import 'package:absen_mobile/services/shift_reminders.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const day = '2026-12-22';
  const shift = {'day': day, 'start': '08:00', 'finish': '17:00'};
  const options = {'beforeIn': 15, 'beforeOut': 5};
  List<Map<String, dynamic>> plan({
    List<Map<String, dynamic>> agenda = const [shift],
    String status = 'NOT_CHECKED_IN',
    Map<String, dynamic>? settings = options,
    String now = '2026-12-22T04:00:00+07:00',
  }) => ShiftReminders.plan(
    agenda: agenda,
    today: day,
    status: status,
    settings: settings,
    now: DateTime.parse(now),
  );
  int at(String t) => DateTime.parse(t).millisecondsSinceEpoch;

  test('Waktu WIB dan perubahan konfigurasi', () {
    final items = plan();
    expect(items.first['at'], at('2026-12-22T07:45:00+07:00'));
    expect(items.last['at'], at('2026-12-22T16:55:00+07:00'));
    expect(
      plan(settings: {'beforeIn': 0, 'beforeOut': 0}).first['at'],
      at('2026-12-22T08:00:00+07:00'),
    );
    expect(plan(settings: null), isEmpty);
  });
  test('Lewati izin, cuti dan pengingat yang sudah lewat', () {
    for (final absence in ['Izin', 'Cuti']) {
      expect(
        plan(
          agenda: [
            {...shift, 'absence': absence},
          ],
        ),
        isEmpty,
      );
    }
    expect(plan(now: '2026-12-22T08:00:00+07:00').single['incoming'], false);
    expect(plan(now: '2026-12-22T17:00:00+07:00'), isEmpty);
  });
  test('Presensi hari ini tidak membatalkan shift berikutnya', () {
    expect(plan(status: 'CHECKED_IN').single['incoming'], false);
    expect(plan(status: 'COMPLETED'), isEmpty);
    expect(
      plan(
        status: 'COMPLETED',
        agenda: [
          shift,
          {...shift, 'day': '2026-12-23'},
        ],
      ),
      hasLength(2),
    );
  });
  test('Shift malam melewati tengah malam dan shift singkat', () {
    final night = plan(
      agenda: [
        {...shift, 'start': '19:00', 'finish': '02:00'},
      ],
    );
    expect(night.last['at'], at('2026-12-23T01:55:00+07:00'));
    expect(
      plan(
        agenda: [
          {...shift, 'finish': '08:04'},
        ],
      ).last['at'],
      at('2026-12-22T08:04:00+07:00'),
    );
  });
}
