import 'offline_queue.dart';

String monthKey(DateTime date) => date.toIso8601String().substring(0, 7);

String durationLabel(Duration d) =>
    '${d.inHours} jam ${d.inMinutes.remainder(60)} mnt';

Duration? worked(Entry row) {
  final start = DateTime.tryParse(row['check_in_at'] ?? '');
  final end = DateTime.tryParse(row['check_out_at'] ?? '');
  if (start == null || end == null || end.isBefore(start)) return null;
  return end.difference(start);
}

class MonthlyRecap {
  final DateTime month;
  final logs = <int, Entry>{};
  final pending = <int, List<Entry>>{};
  final List<Duration> weeks;
  final int days;
  int get offset => month.weekday - 1;
  Duration total = Duration.zero;
  int completed = 0;
  Duration get average => completed == 0 ? Duration.zero : total ~/ completed;
  int weekOf(int day) => (offset + day - 1) ~/ 7;

  MonthlyRecap(this.month, List<Entry> rows, List<Entry> events)
    : days = DateTime.utc(month.year, month.month + 1, 0).day,
      weeks = List.filled(
        ((month.weekday -
                    1 +
                    DateTime.utc(month.year, month.month + 1, 0).day) /
                7)
            .ceil(),
        Duration.zero,
      ) {
    final key = monthKey(month);
    int? dayOf(String? date) {
      if (date == null || !date.startsWith('$key-')) return null;
      final day = int.tryParse(date.substring(8));
      return day != null && day >= 1 && day <= days ? day : null;
    }

    for (final row in rows) {
      final day = dayOf(row['attendance_date']);
      if (day == null || row['check_in_at'] == null || logs.containsKey(day)) {
        continue;
      }
      logs[day] = row;
      final duration = worked(row);
      if (duration == null) continue;
      completed++;
      total += duration;
      weeks[weekOf(day)] += duration;
    }
    for (final event in events) {
      final day = dayOf(event['day']);
      if (day == null ||
          ![
            'waiting',
            'sending',
            'review',
            'failed',
          ].contains(event['state'])) {
        continue;
      }
      (pending[day] ??= []).add(event);
    }
  }
}
