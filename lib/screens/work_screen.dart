import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../orbit.dart';
import '../config/branding.dart';
import '../services/api_service.dart';
import '../services/offline_queue.dart';

String _date(String value) =>
    DateFormat('EEE, d MMM yyyy', 'id_ID').format(DateTime.parse(value));
String _time(String? iso) => iso?.substring(11, 16) ?? '—';

class WorkLinks extends StatelessWidget {
  final List<Entry> agenda;
  final String today;
  final bool shifts, requests, offline;
  final Future<void> Function() refresh;
  const WorkLinks({
    super.key,
    required this.agenda,
    required this.today,
    required this.shifts,
    required this.requests,
    required this.offline,
    required this.refresh,
  });

  @override
  Widget build(BuildContext context) {
    final next = agenda.firstOrNull;
    Widget link(IconData icon, String label, String caption, Widget page) =>
        Expanded(
          child: Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => page),
                );
                if (context.mounted) await refresh();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 14,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(icon, size: 19),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            label,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Row(
        children: [
          if (shifts)
            link(
              Icons.calendar_month_rounded,
              'Jadwal Saya',
              next == null
                  ? 'Belum ada shift'
                  : next['day'] == today
                  ? next['absence'] ?? '${next["start"]} – ${next["finish"]}'
                  : 'Berikutnya · ${_date(next["day"])}',
              _Schedule(agenda, today, offline),
            ),
          if (shifts && requests) const SizedBox(width: 10),
          if (requests)
            link(
              Icons.post_add_rounded,
              'Pengajuan',
              'Izin, cuti, koreksi',
              RequestsScreen(today: today),
            ),
        ],
      ),
    );
  }
}

class _Schedule extends StatelessWidget {
  final List<Entry> agenda;
  final String today;
  final bool offline;
  const _Schedule(this.agenda, this.today, this.offline);
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Jadwal Saya')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          if (offline)
            const ListTile(
              leading: Icon(Icons.cloud_off_outlined),
              title: Text('Jadwal terakhir yang tersimpan'),
            ),
          if (agenda.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(30),
                child: Text('Belum ada shift yang dijadwalkan.'),
              ),
            ),
          for (final s in agenda)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Builder(
                  builder: (_) {
                    final active = s['day'] == today;
                    final content = Padding(
                      padding: const EdgeInsets.all(20),
                      child: DefaultTextStyle(
                        style: theme.textTheme.bodyMedium!.copyWith(
                          color: active
                              ? Colors.white
                              : theme.colorScheme.onSurface,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${active ? "Hari ini · " : ""}${_date(s["day"])}',
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${s["start"]} – ${s["finish"]} WIB',
                              style: const TextStyle(
                                fontSize: 23,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '${s["name"]} · Toleransi ${s["grace"]} menit',
                            ),
                            if (s['site'] != '')
                              Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: Text('Lokasi tugas · ${s["site"]}'),
                              ),
                            if (s['absence'] != null)
                              Text(
                                '${s["absence"]} disetujui',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                    return active
                        ? OrbitSky(child: content)
                        : ColoredBox(
                            color: theme.colorScheme.surface,
                            child: content,
                          );
                  },
                ),
              ),
            ),
          if (agenda.isNotEmpty)
            Text(
              'Menampilkan hingga 31 shift berikutnya. Jam sebelum 04.00 WIB termasuk hari kerja sebelumnya.',
              style: theme.textTheme.bodySmall,
            ),
        ],
      ),
    );
  }
}

class RequestsScreen extends StatefulWidget {
  final String today;
  const RequestsScreen({super.key, required this.today});
  @override
  State<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends State<RequestsScreen> {
  List<Entry> rows = [];
  bool loading = true;
  int tab = 0;
  static const statuses = ['Menunggu', 'Disetujui', 'Ditolak'];
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  int generation = 0;
  Future<void> load() async {
    final current = ++generation;
    setState(() {
      rows = [];
      loading = true;
      error = null;
    });
    try {
      final data = await ApiService.getMyRequests(status: statuses[tab]);
      if (mounted && generation == current) {
        setState(() => rows = (data['requests'] as List).cast<Entry>());
      }
    } catch (e) {
      if (mounted && generation == current) {
        setState(
          () => error = e is ApiException
              ? e.message
              : 'Hubungkan internet untuk memuat pengajuan.',
        );
      }
    } finally {
      if (mounted && generation == current) setState(() => loading = false);
    }
  }

  Future<void> create() async {
    final sent = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => _RequestForm(widget.today)),
    );
    if (mounted && sent == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pengajuan dikirim untuk ditinjau admin.'),
        ),
      );
      tab = 0;
      await load();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Pengajuan'),
      actions: [
        IconButton(
          tooltip: 'Muat ulang',
          onPressed: loading ? null : load,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(18),
        children: [
          FilledButton.icon(
            onPressed: create,
            icon: const Icon(Icons.add),
            label: const Text('Buat pengajuan'),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            children: List.generate(
              statuses.length,
              (index) => Tooltip(
                message: statuses[index],
                child: ChoiceChip(
                  avatar: Icon(
                    const [
                      Icons.schedule,
                      Icons.check_circle_outline,
                      Icons.cancel_outlined,
                    ][index],
                    size: 18,
                  ),
                  label: Text('${index + 1}'),
                  selected: tab == index,
                  onSelected: (_) {
                    if (tab != index) {
                      tab = index;
                      load();
                    }
                  },
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          if (loading)
            const LinearProgressIndicator()
          else if (error != null)
            Column(
              children: [
                Text(error!),
                TextButton(onPressed: load, child: const Text('Coba lagi')),
              ],
            )
          else if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Belum ada pengajuan yang ${statuses[tab].toLowerCase()}.',
                textAlign: TextAlign.center,
              ),
            ),
          for (final r in rows.where((r) => r['status'] == statuses[tab]))
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            r['kind'],
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        Icon(switch (r['status']) {
                          'Disetujui' => Icons.check_circle_outline,
                          'Ditolak' => Icons.cancel_outlined,
                          _ => Icons.schedule_rounded,
                        }, size: 18),
                        const SizedBox(width: 5),
                        Text(r['status']),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      [
                        _date(r['first_day']),
                        if (r['last_day'] != r['first_day'])
                          _date(r['last_day']),
                      ].join(' – '),
                    ),
                    if (r['kind'] == 'Koreksi')
                      Text(
                        '${_time(r["proposed_in"])} – ${_time(r["proposed_out"])} WIB',
                      ),
                    const SizedBox(height: 6),
                    Text(r['reason']),
                    if ((r['note'] ?? '').isNotEmpty) ...[
                      const Divider(),
                      Text('Catatan admin · ${r["note"]}'),
                    ],
                    if (r['status'] == 'Disetujui') ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () => showModalBottomSheet<void>(
                          context: context,
                          showDragHandle: true,
                          builder: (_) => _ApprovalTicket(request: r),
                        ),
                        icon: const Icon(Icons.confirmation_number_outlined),
                        label: const Text('Lihat karcis persetujuan'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _ApprovalTicket extends StatelessWidget {
  final Entry request;
  const _ApprovalTicket({required this.request});

  @override
  Widget build(BuildContext context) {
    final brand = Branding.instance;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                color: brand.primary,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      brand.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Icon(Icons.verified, color: Colors.white, size: 30),
                    const SizedBox(height: 6),
                    const Text(
                      'Disetujui',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      request['kind'],
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      [
                        _date(request['first_day']),
                        if (request['last_day'] != request['first_day'])
                          _date(request['last_day']),
                      ].join(' – '),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const Divider(height: 28),
                    Text('Diajukan: ${request['created_at'] ?? '—'} WIB'),
                    Text('Referensi: ${request['id'] ?? '—'}'),
                    if ((request['note'] ?? '').isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text('Catatan admin: ${request['note']}'),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RequestForm extends StatefulWidget {
  final String today;
  const _RequestForm(this.today);
  @override
  State<_RequestForm> createState() => _RequestFormState();
}

class _RequestFormState extends State<_RequestForm> {
  late String first = widget.today, last = widget.today;
  String kind = 'Izin', start = '', finish = '';
  String? error;
  bool busy = false;
  final reason = TextEditingController();
  bool get correction => kind == 'Koreksi';
  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }

  Future<void> pickDay(bool from) async {
    final result = await showDatePicker(
      context: context,
      initialDate: DateTime.parse(from ? first : last),
      firstDate: from ? DateTime(2000) : DateTime.parse(first),
      lastDate: correction ? DateTime.parse(widget.today) : DateTime(2100),
    );
    if (!mounted || result == null) return;
    final day = DateFormat('yyyy-MM-dd').format(result);
    setState(() {
      if (from) {
        if (first == last || day.compareTo(last) > 0 || correction) last = day;
        first = day;
      } else {
        last = day;
      }
    });
  }

  Future<void> pickTime(bool incoming) async {
    final result = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: incoming ? 8 : 17, minute: 0),
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (!mounted || result == null) return;
    final value =
        '${result.hour.toString().padLeft(2, "0")}:${result.minute.toString().padLeft(2, "0")}';
    setState(() {
      if (incoming) {
        start = value;
      } else {
        finish = value;
      }
    });
  }

  Future<void> submit() async {
    if (reason.text.trim().length < 3 || (correction && start.isEmpty)) {
      setState(
        () => error =
            'Lengkapi jam yang diperlukan dan alasan minimal 3 karakter.',
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ApiService.requestAttendance({
        'kind': kind,
        'first': first,
        'last': correction ? first : last,
        'reason': reason.text.trim(),
        if (correction) 'start': start,
        if (correction) 'finish': finish,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = e is ApiException ? e.message : 'Belum ada konfirmasi. Periksa daftar pengajuan sebelum mencoba lagi.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget field(String label, String value, VoidCallback action) => ListTile(
      title: Text(label),
      subtitle: Text(value),
      trailing: const Icon(Icons.chevron_right),
      onTap: action,
    );
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Buat pengajuan')),
        body: AbsorbPointer(
          absorbing: busy,
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Wrap(
                spacing: 8,
                children: [
                  for (final k in ['Izin', 'Cuti', 'Koreksi'])
                    ChoiceChip(
                      showCheckmark: false,
                      label: Text(k),
                      selected: kind == k,
                      onSelected: (_) => setState(() {
                        kind = k;
                        error = null;
                        if (correction) {
                          if (first.compareTo(widget.today) > 0) {
                            first = widget.today;
                          }
                          last = first;
                        }
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Card(
                child: Column(
                  children: [
                    field(
                      correction ? 'Tanggal kerja' : 'Mulai',
                      _date(first),
                      () => pickDay(true),
                    ),
                    const Divider(height: 1),
                    if (!correction)
                      field('Sampai', _date(last), () => pickDay(false))
                    else ...[
                      field(
                        'Masuk (WIB)',
                        start.isEmpty ? 'Pilih jam' : start,
                        () => pickTime(true),
                      ),
                      field(
                        'Pulang (WIB)',
                        finish.isEmpty ? 'Belum pulang' : finish,
                        () => pickTime(false),
                      ),
                      if (finish.isNotEmpty)
                        TextButton(
                          onPressed: () => setState(() => finish = ''),
                          child: const Text('Kosongkan jam pulang'),
                        ),
                    ],
                  ],
                ),
              ),
              if (correction)
                const Padding(
                  padding: EdgeInsets.all(10),
                  child: Text(
                    'Isi jam masuk dan pulang yang benar. Jam sebelum 04.00 WIB dihitung pada hari kalender berikutnya.',
                  ),
                ),
              const SizedBox(height: 16),
              TextField(
                controller: reason,
                maxLength: 500,
                minLines: 3,
                maxLines: 6,
                decoration: const InputDecoration(
                  labelText: 'Alasan',
                  alignLabelWithHint: true,
                ),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              FilledButton(
                onPressed: busy ? null : submit,
                child: Text(busy ? 'Mengirim…' : 'Kirim pengajuan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
