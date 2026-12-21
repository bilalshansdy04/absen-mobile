import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../orbit.dart';
import '../services/api_service.dart';
import '../services/offline_queue.dart';
import '../services/recap.dart';

class RecapScreen extends StatefulWidget {
  final String today;
  final List<Entry> recent, events;
  final bool offline;
  final Widget? syncTile;
  final Future<void> Function() refresh;
  final Future<void> Function(Entry) onPhotos;
  const RecapScreen({
    super.key,
    required this.today,
    required this.recent,
    required this.events,
    required this.offline,
    required this.syncTile,
    required this.refresh,
    required this.onPhotos,
  });
  @override
  State<RecapScreen> createState() => _RecapScreenState();
}

class _RecapScreenState extends State<RecapScreen> {
  late DateTime month;
  DateTime get current => DateTime.utc(
    int.parse(widget.today.substring(0, 4)),
    int.parse(widget.today.substring(5, 7)),
  );
  List<Entry> rows = [];
  bool loading = true, partial = false, denied = false;
  int request = 0;
  int? selection;
  List<int> missing = [];
  String filter = 'Semua';
  String get label => DateFormat('MMMM yyyy', 'id_ID').format(month);
  final detailKey = GlobalKey();
  final scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    month = current;
    load();
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(RecapScreen old) {
    super.didUpdateWidget(old);
    if (old.today != widget.today &&
        monthKey(month) == old.today.substring(0, 7)) {
      month = current;
      if (monthKey(month) != old.today.substring(0, 7)) selection = null;
    }
    if (old.recent != widget.recent ||
        old.offline != widget.offline ||
        old.today != widget.today) {
      load();
    }
  }

  Future<void> load() async {
    final serial = ++request;
    setState(() {
      loading = true;
      denied = false;
    });
    try {
      if (widget.offline) throw const FormatException();
      final data = await ApiService.getRecap(monthKey(month));
      if (!mounted || serial != request) return;
      setState(() {
        rows = data.history;
        missing = data.missing.map((date) => DateTime.parse(date).day).toList();
        partial = false;
      });
    } catch (e) {
      if (!mounted || serial != request) return;
      setState(() {
        denied = e is ApiException && [401, 403].contains(e.statusCode);
        rows = denied ? [] : widget.recent;
        missing = [];
        partial = true;
      });
    } finally {
      if (mounted && serial == request) setState(() => loading = false);
    }
  }

  void change(int delta) {
    final target = DateTime.utc(month.year, month.month + delta);
    if (target.isAfter(current) || target.year < 1) return;
    month = target;
    selection = null;
    filter = 'Semua';
    rows = [];
    load();
  }

  void select(int? day) {
    setState(() {
      selection = day;
      filter = 'Semua';
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = detailKey.currentContext;
      if (target != null) {
        Scrollable.ensureVisible(
          target,
          duration: Duration(
            milliseconds: MediaQuery.disableAnimationsOf(target) ? 0 : 280,
          ),
          alignment: .1,
        );
      }
    });
  }

  String date(int d) => DateFormat(
    'EEEE, d MMM',
    'id_ID',
  ).format(DateTime.utc(month.year, month.month, d));
  String clock(String iso) =>
      DateFormat('HH:mm')
          .format(DateTime.parse(iso).toUtc().add(const Duration(hours: 7)));
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stats = MonthlyRecap(month, rows, widget.events);
    final days = {...stats.logs.keys, ...stats.pending.keys}.where((day) {
      if (selection != null) return day == selection;
      final row = stats.logs[day];
      return switch (filter) {
        'Selesai' => row != null && worked(row) != null,
        'Belum pulang' => row != null && row['check_out_at'] == null,
        'Antrean' => stats.pending.containsKey(day),
        _ => true,
      };
    }).toList()..sort((a, b) => b.compareTo(a));
    return RefreshIndicator(
      onRefresh: () async {
        final serial = request;
        await widget.refresh();
        if (mounted && serial == request) await load();
      },
      child: SingleChildScrollView(
        controller: scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.syncTile != null) widget.syncTile!,
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Rekap Saya',
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
                if (month != current)
                  TextButton(
                    onPressed: () => change(
                      (current.year - month.year) * 12 +
                          current.month -
                          month.month,
                    ),
                    child: const Text('Bulan ini'),
                  ),
              ],
            ),
            Row(
              children: [
                IconButton(
                  tooltip: 'Bulan sebelumnya',
                  onPressed: () => change(-1),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Bulan berikutnya',
                  onPressed: month.isBefore(current) ? () => change(1) : null,
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            if (loading)
              const Padding(
                padding: EdgeInsets.all(30),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (denied)
              const Text(
                'Rekap tidak tersedia untuk sesi ini. Muat ulang beranda.',
              )
            else ...[
              if (partial)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.cloud_off_outlined),
                    title: const Text('Data bulanan belum lengkap'),
                    subtitle: const Text(
                      'Hanya catatan terakhir di perangkat yang ditampilkan.',
                    ),
                    trailing: IconButton(
                      tooltip: 'Coba lagi',
                      onPressed: widget.refresh,
                      icon: const Icon(Icons.refresh),
                    ),
                  ),
                ),
              if (!partial) _summary(stats),
              const SizedBox(height: 12),
              GestureDetector(
                onHorizontalDragEnd: (d) {
                  final v = d.primaryVelocity ?? 0;
                  if (v.abs() > 130) change(v < 0 ? 1 : -1);
                },
                child: _calendar(stats),
              ),
              const SizedBox(height: 14),
              if (!partial && stats.completed > 0) _chart(stats),
              const SizedBox(height: 14),
              Row(
                key: detailKey,
                children: [
                  Expanded(
                    child: Text(
                      selection == null ? 'Aktivitas' : date(selection!),
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  if (selection != null)
                    TextButton(
                      onPressed: () => setState(() => selection = null),
                      child: const Text('Semua tanggal'),
                    ),
                ],
              ),
              if (selection == null)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final title in [
                        'Semua',
                        'Selesai',
                        'Belum pulang',
                        if (stats.pending.isNotEmpty) 'Antrean',
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 7),
                          child: ChoiceChip(
                            label: Text(title),
                            showCheckmark: false,
                            selected: filter == title,
                            onSelected: (_) => setState(() => filter = title),
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              if (days.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    partial
                        ? 'Tidak ada data tersimpan untuk pilihan ini.'
                        : 'Belum ada presensi untuk pilihan ini.',
                    textAlign: TextAlign.center,
                  ),
                ),
              for (final day in days) _day(stats, day),
              const SizedBox(height: 12),
              Text(
                'Semua waktu dalam WIB. Hari presensi berganti pukul 04.00. Total jam hanya menghitung presensi yang sudah lengkap.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _summary(MonthlyRecap s) {
    final gaps = missing.where((day) => !s.pending.containsKey(day)).toList();
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: OrbitSky(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: DefaultTextStyle(
            style: const TextStyle(fontFamily: 'Manrope', color: Colors.white),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Total waktu kerja'),
                const SizedBox(height: 4),
                Text(
                  durationLabel(s.total),
                  style: const TextStyle(
                    fontSize: 29,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                const Divider(color: Colors.white30, height: 1),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 20,
                  runSpacing: 10,
                  children: [
                    for (final pair in [
                      ('Hadir', '${s.logs.length} hari'),
                      if (gaps.isNotEmpty)
                        ('Tanpa presensi', '${gaps.length} hari'),
                      if (s.logs.values.any(
                        (row) => row['late_minutes'] != null,
                      ))
                        (
                          'Terlambat',
                          '${s.logs.values.where((row) => (row["late_minutes"] ?? 0) > 0).length} hari',
                        ),
                      ('Selesai', '${s.completed} hari'),
                      (
                        'Rata-rata',
                        s.completed == 0 ? '—' : durationLabel(s.average),
                      ),
                    ])
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pair.$1,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.white70,
                            ),
                          ),
                          Text(
                            pair.$2,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _calendar(MonthlyRecap s) {
    final scheme = Theme.of(context).colorScheme;
    final finished = scheme.brightness == Brightness.dark
        ? const Color(0xff60e6bc)
        : const Color(0xff047857);
    final open = scheme.brightness == Brightness.dark
        ? Colors.amber
        : const Color(0xffb45309);
    final queued = scheme.brightness == Brightness.dark
        ? Colors.lightBlueAccent
        : const Color(0xff0369a1);
    Widget dot(Color c) => Container(
      height: 6,
      width: 6,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(shape: BoxShape.circle, color: c),
    );
    Widget cell(int d) {
      if (d < 1 || d > s.days) return const SizedBox.shrink();
      final row = s.logs[d];
      final selected = selection == d;
      final today =
          month == current && int.parse(widget.today.substring(8)) == d;
      final pending = s.pending.containsKey(d);
      final future =
          month == current && d > int.parse(widget.today.substring(8));
      final complete = row != null && worked(row) != null;
      final status = [
        if (row != null) complete ? 'Selesai' : 'Belum pulang',
        if (pending) 'Antrean',
      ].join(', ');
      return Semantics(
        label: '${date(d)} $status',
        selected: selected,
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: future ? null : () => select(selected ? null : d),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? scheme.primaryContainer : null,
              borderRadius: BorderRadius.circular(14),
              border: today ? Border.all(color: scheme.outline) : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$d',
                  style: TextStyle(
                    fontWeight: today || selected
                        ? FontWeight.w800
                        : FontWeight.w500,
                    color: future
                        ? scheme.outline
                        : selected
                        ? scheme.onPrimaryContainer
                        : scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  height: 6,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (row != null) dot(complete ? finished : open),
                      if (pending) dot(queued),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 16, 8, 14),
        child: Column(
          children: [
            Row(
              children: [
                for (final name in [
                  'Sen',
                  'Sel',
                  'Rab',
                  'Kam',
                  'Jum',
                  'Sab',
                  'Min',
                ])
                  Expanded(
                    child: Center(
                      child: Text(
                        name,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            for (int i = 0; i < s.weeks.length; i++)
              SizedBox(
                height: math.max(
                  46,
                  MediaQuery.textScalerOf(context).scale(16) + 22,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (int j = 0; j < 7; j++)
                      Expanded(child: cell(i * 7 + j + 1 - s.offset)),
                  ],
                ),
              ),
            const Divider(),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                for (final pair in [
                  (finished, 'Selesai'),
                  (open, 'Belum pulang'),
                  if (s.pending.isNotEmpty) (queued, 'Antrean'),
                ])
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      dot(pair.$1),
                      const SizedBox(width: 4),
                      Text(
                        pair.$2,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _chart(MonthlyRecap s) {
    final theme = Theme.of(context);
    final maxSeconds = s.weeks.fold<int>(1, (v, d) => math.max(v, d.inSeconds));
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Jam kerja per minggu', style: theme.textTheme.titleLarge),
            for (int i = 0; i < s.weeks.length; i++)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  children: [
                    SizedBox(
                      width: 56,
                      child: Text(
                        '${math.max(1, i * 7 - s.offset + 1)}–${math.min(s.days, (i + 1) * 7 - s.offset)}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    Expanded(
                      child: TweenAnimationBuilder<double>(
                        duration: Duration(
                          milliseconds: MediaQuery.disableAnimationsOf(context)
                              ? 0
                              : 480,
                        ),
                        curve: Curves.easeOutCubic,
                        tween: Tween(
                          begin: 0,
                          end: s.weeks[i].inSeconds / maxSeconds,
                        ),
                        builder: (_, value, _) => LinearProgressIndicator(
                          value: value,
                          minHeight: 9,
                          borderRadius: BorderRadius.circular(9),
                          color: theme.brightness == Brightness.dark
                              ? theme.colorScheme.primaryFixedDim
                              : theme.colorScheme.primary,
                          backgroundColor:
                              theme.colorScheme.surfaceContainerHighest,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      durationLabel(s.weeks[i]),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _day(MonthlyRecap s, int d) {
    final row = s.logs[d];
    final duration = row == null ? null : worked(row);
    final theme = Theme.of(context);
    final hasPhoto =
        row != null &&
        (row['check_in_tg_file_id'] != null ||
            row['check_out_tg_file_id'] != null);
    Widget stamp(String key, String name) {
      final time = row?['check_${key}_at'];
      final address = row?['check_${key}_address'];
      final lat = row?['check_${key}_lat'], lng = row?['check_${key}_lng'];
      return ListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        leading: Icon(key == 'in' ? Icons.login_rounded : Icons.logout_rounded),
        title: Text(
          '$name   ${time == null ? '—' : clock(time)}',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: address != null && address.toString().isNotEmpty
            ? Text(address)
            : lat != null && lng != null
            ? Text('$lat, $lng')
            : null,
      );
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: [
                Text(
                  date(d),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                if (row != null)
                  Text(
                    duration == null ? 'Belum pulang' : durationLabel(duration),
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
            if (row?['late_minutes'] != null)
              Text(
                row!['late_minutes'] == 0
                    ? 'Tepat waktu'
                    : 'Terlambat ${row["late_minutes"]} menit di luar toleransi',
                style: theme.textTheme.bodySmall,
              ),
            if (row != null) ...[stamp('in', 'Masuk'), stamp('out', 'Pulang')],
            for (final event in s.pending[d] ?? <Entry>[])
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.cloud_upload_outlined),
                title: Text(
                  '${event["action"] == "check-in" ? "Masuk" : "Pulang"}   ${clock(event["captured"])}',
                ),
                subtitle: Text(switch (event['state']) {
                  'failed' => 'Perlu tindakan',
                  'review' => 'Menunggu tinjauan admin',
                  'sending' => 'Mengirim…',
                  _ => 'Menunggu sinkronisasi',
                }),
              ),
            if (hasPhoto)
              OutlinedButton.icon(
                onPressed: () => widget.onPhotos(row),
                icon: const Icon(Icons.photo_library_outlined, size: 18),
                label: const Text('Lihat bukti foto'),
              ),
          ],
        ),
      ),
    );
  }
}
