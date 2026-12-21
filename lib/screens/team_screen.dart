import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../orbit.dart';
import '../services/api_service.dart';

typedef _Member = Map<String, dynamic>;

String _status(_Member m) {
  if (m['check_out_at'] != null) return 'Pulang';
  if (m['check_in_at'] != null) return 'Hadir';
  return m['absence'] ?? 'Belum masuk';
}

String _clock(String value) =>
    DateFormat('HH:mm')
        .format(DateTime.parse(value).toUtc().add(const Duration(hours: 7)));

class TeamScreen extends StatefulWidget {
  const TeamScreen({super.key});

  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen> {
  List<_Member> members = [];
  String filter = 'Semua', query = '', stamp = '';
  String? error;
  bool loading = false;
  final search = TextEditingController();

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> load() async {
    if (loading) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final data = await ApiService.teamToday();
      if (!mounted) return;
      final day = DateFormat(
        'd MMM yyyy',
        'id_ID',
      ).format(DateTime.parse(data['day']));
      stamp = '$day · Diperbarui ${_clock(data["updated"])} WIB';
      members = (data['members'] as List).cast<_Member>();
      if (!members.any((m) => _status(m) == filter)) filter = 'Semua';
    } catch (e) {
      members = [];
      error = e is ApiException && [401, 403].contains(e.statusCode)
          ? 'Akses tim tidak tersedia. Muat ulang beranda.'
          : 'Data tim belum tersedia. Periksa koneksi internet.';
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final counts = {
      'Semua': members.length,
      'Hadir': 0,
      'Belum masuk': 0,
      'Pulang': 0,
    };
    for (final m in members) {
      counts.update(_status(m), (n) => n + 1, ifAbsent: () => 1);
    }
    final visible = members
        .where(
          (m) =>
              (filter == 'Semua' || _status(m) == filter) &&
              '${m["full_name"]} ${m["employee_code"]}'.toLowerCase().contains(
                query,
              ),
        )
        .toList();
    final total = members.length;
    final present = counts['Hadir']! + counts['Pulang']!;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tim Hari Ini'),
        actions: [
          IconButton(
            tooltip: 'Perbarui',
            onPressed: loading ? null : load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: load,
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: 1 + visible.length,
            itemBuilder: (context, index) {
              if (index > 0) return _row(visible[index - 1]);
              if (loading && total == 0) return const LinearProgressIndicator();
              if (total == 0) {
                return Column(
                  children: [
                    const SizedBox(height: 64),
                    Icon(
                      error == null
                          ? Icons.groups_outlined
                          : Icons.cloud_off_rounded,
                      size: 48,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      error ?? 'Belum ada anggota. Minta admin menambahkan anggota melalui Kelola Tim.',
                      textAlign: TextAlign.center,
                    ),
                    TextButton(
                      onPressed: load,
                      child: const Text('Muat ulang'),
                    ),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(26),
                    child: OrbitSky(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: DefaultTextStyle(
                          style: const TextStyle(
                            color: Colors.white,
                            fontFamily: 'Manrope',
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(stamp, style: const TextStyle(fontSize: 12)),
                              const SizedBox(height: 18),
                              Text(
                                '$present dari $total',
                                style: const TextStyle(
                                  fontSize: 32,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const Text('anggota sudah check-in'),
                              const SizedBox(height: 14),
                              TweenAnimationBuilder<double>(
                                tween: Tween(begin: 0, end: present / total),
                                duration:
                                    MediaQuery.disableAnimationsOf(context)
                                    ? Duration.zero
                                    : const Duration(milliseconds: 450),
                                builder: (_, v, _) => LinearProgressIndicator(
                                  value: v,
                                  color: Colors.white,
                                  backgroundColor: Colors.white24,
                                  minHeight: 7,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: search,
                    onChanged: (v) =>
                        setState(() => query = v.toLowerCase().trim()),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Cari nama atau ID',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final item in counts.entries)
                        ChoiceChip(
                          label: Text('${item.key} · ${item.value}'),
                          selected: filter == item.key,
                          showCheckmark: false,
                          onSelected: (_) => setState(() => filter = item.key),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (visible.isEmpty)
                    const Text('Tidak ada anggota yang cocok.'),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _row(_Member m) {
    final status = _status(m);
    final name = m['full_name'] as String;
    final details = [
      if (m['shift'] != null) '${m["shift"]} · ${m["start"]}–${m["finish"]}',
      if (m['check_in_at'] != null) 'Masuk ${_clock(m["check_in_at"])}',
      if (m['check_out_at'] != null) 'Pulang ${_clock(m["check_out_at"])}',
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              child: Text(name.characters.take(1).toString().toUpperCase()),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    m['employee_code'],
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        switch (status) {
                          'Hadir' => Icons.check_circle_outline,
                          'Pulang' => Icons.logout_rounded,
                          'Belum masuk' => Icons.schedule_rounded,
                          _ => Icons.event_available_rounded,
                        },
                        size: 18,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          status,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  for (final line in details)
                    Text(line, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
