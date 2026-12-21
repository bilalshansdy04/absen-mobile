import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/offline_queue.dart';

class SyncScreen extends StatefulWidget {
  final OfflineQueue queue;
  final int? hours;
  const SyncScreen({super.key, required this.queue, this.hours});
  @override
  State<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends State<SyncScreen> {
  List<Entry> rows = [];
  bool busy = false;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    reload();
    timer = Timer.periodic(const Duration(seconds: 2), (_) => reload());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> reload() async {
    final next = await widget.queue.entries();
    if (mounted) setState(() => rows = next);
  }

  Future<void> retry() async {
    setState(() => busy = true);
    try {
      final sent = await widget.queue.send(retry: true);
      await reload();
      if (mounted && !sent) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Belum selesai. Antrean akan dicoba lagi.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Sinkronisasi')),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        if (widget.hours != null)
          Text(
            'Foto yang belum terkirim disimpan di HP. Setelah ${widget.hours} jam, admin perlu meninjau presensi.',
          ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: busy ? null : retry,
          icon: const Icon(Icons.sync_rounded),
          label: Text(busy ? 'Menyinkronkan…' : 'Coba lagi'),
        ),
        const SizedBox(height: 18),
        if (rows.isEmpty) const Center(child: Text('Belum ada antrean.')),
        for (final r in rows)
          Card(
            child: ListTile(
              leading: Icon(switch (r['state']) {
                'synced' => Icons.cloud_done_outlined,
                'sending' => Icons.sync,
                'rejected' || 'failed' => Icons.error_outline,
                'review' => Icons.assignment_ind_outlined,
                _ => Icons.cloud_upload_outlined,
              }),
              title: Text(
                '${r["action"] == "check-in" ? "Masuk" : "Pulang"} · ${DateFormat("dd/MM HH:mm").format(DateTime.parse(r["captured"]).toUtc().add(const Duration(hours: 7)))} WIB',
              ),
              subtitle: Text(
                [
                  switch (r['state']) {
                    'synced' => 'Tersinkronisasi',
                    'review' => 'Menunggu tinjauan admin',
                    'sending' => 'Mengirim…',
                    'failed' => 'Perlu tindakan',
                    'rejected' => 'Ditolak admin',
                    _ => 'Menunggu sinkronisasi',
                  },
                  if (r['reason'] != null && r['state'] != 'synced')
                    r['reason'],
                ].join('\n'),
              ),
            ),
          ),
      ],
    ),
  );
}
