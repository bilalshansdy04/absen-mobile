import 'dart:async';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../config/api_config.dart';
import '../orbit.dart';
import '../services/api_service.dart';
import 'change_password_screen.dart';
import 'home_screen.dart';
import 'login_screen.dart';
import 'status_filter.dart';

Widget accountHome(Map<String, dynamic> user) {
  final role = user['role_code'];
  if (role == 'web_admin' || role == 'sys_custodian') {
    return AdminHome(user: user);
  }
  return HomeScreen(user: user);
}

class AdminHome extends StatefulWidget {
  const AdminHome({super.key, required this.user});
  final Map<String, dynamic> user;

  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  int _page = 1;
  int _tab = 0;

  bool _saving = false;
  String _requestStatus = 'Menunggu';
  final _search = TextEditingController();
  Timer? _debounce;
  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  String _quickFilter = 'Semua';
  DateTimeRange? _dateRange;
  late Future<Map<String, dynamic>> _data = ApiService.getAdminAttendance(1);

  Future<void> _load({int? tab, int? page}) async {
    _debounce?.cancel();
    setState(() {
      _tab = tab ?? _tab;
      _page = page ?? _page;
      _data = _tab == 0
          ? ApiService.getAdminAttendance(
              _page,
              query: _search.text,
              startDate: _dateRange?.start.toIso8601String().substring(0, 10),
              endDate: _dateRange?.end.toIso8601String().substring(0, 10),
              photosOnly: _quickFilter == 'Ada foto',
              incompleteOnly: _quickFilter == 'Belum pulang',
            )
          : ApiService.getAdminRequests(status: _requestStatus);
    });
    try {
      await _data;
    } catch (_) {
      // FutureBuilder menampilkan kegagalan dan tombol coba lagi.
    }
  }

  String _time(Object? stamp) {
    final value = stamp?.toString() ?? '';
    return value.length >= 16 ? value.substring(11, 16) : '—';
  }

  Future<void> _showEvidence(Map<String, dynamic> row) async {
    final baseUrl = await ApiConfig.getBaseUrl();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                row['full_name']?.toString() ?? 'Bukti presensi',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(
                '${row['employee_code'] ?? ''} · ${row['attendance_date'] ?? ''}',
              ),
              const SizedBox(height: 16),
              _evidencePart(
                context,
                baseUrl,
                row,
                'Masuk',
                'check_in_at',
                'check_in_address',
                'check_in_tg_file_id',
              ),
              const SizedBox(height: 16),
              _evidencePart(
                context,
                baseUrl,
                row,
                'Pulang',
                'check_out_at',
                'check_out_address',
                'check_out_tg_file_id',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _evidencePart(
    BuildContext context,
    String baseUrl,
    Map<String, dynamic> row,
    String label,
    String timeKey,
    String addressKey,
    String photoKey,
  ) {
    final fileId = row[photoKey]?.toString();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$label · ${_time(row[timeKey])} WIB',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              row[addressKey]?.toString().trim().isNotEmpty == true
                  ? row[addressKey].toString()
                  : 'Lokasi tidak tercatat',
            ),
            if (fileId != null && fileId.isNotEmpty) ...[
              const SizedBox(height: 10),
              GestureDetector(
                child: FutureBuilder<http.Response>(
                  future: ApiService.getAuthenticatedImage(
                    '$baseUrl/api/v1/admin/photos/${Uri.encodeComponent(fileId)}',
                  ),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const SizedBox(
                        height: 180,
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    if (!snapshot.hasData || snapshot.data!.statusCode != 200) {
                      return const SizedBox(
                        height: 180,
                        child: Center(child: Text('Foto tidak tersedia')),
                      );
                    }
                    final bytes = snapshot.data!.bodyBytes;
                    return GestureDetector(
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (_) => Dialog(
                          child: InteractiveViewer(
                            child: Image.memory(bytes, fit: BoxFit.contain),
                          ),
                        ),
                      ),
                      child: Image.memory(
                        bytes,
                        height: 180,
                        width: double.infinity,
                        fit: BoxFit.contain,
                      ),
                    );
                  },
                ),
              ),
            ] else
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Foto tidak tersedia'),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _review(Map<String, dynamic> row, bool accept) async {
    if (_saving) return;
    var note = '';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(accept ? 'Setujui pengajuan?' : 'Tolak pengajuan?'),
        content: accept
            ? Text(
                row['kind'] == 'Koreksi'
                    ? 'Persetujuan akan memperbarui jam presensi.'
                    : 'Pengajuan akan ditandai disetujui.',
              )
            : TextField(
                maxLength: 500,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Alasan penolakan',
                ),
                onChanged: (value) => note = value,
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(92, 48)),
            onPressed: () => Navigator.pop(context, true),
            child: Text(accept ? 'Setujui' : 'Tolak'),
          ),
        ],
      ),
    );
    if (!mounted || confirm != true) return;
    if (!accept && note.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Isi alasan penolakan.')));
      return;
    }
    setState(() => _saving = true);
    try {
      await ApiService.decideAdminRequest(
        row['id'].toString(),
        accept,
        note.trim(),
      );
      if (mounted) await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is ApiException
                  ? error.message
                  : 'Keputusan belum terkonfirmasi.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _day(Object? raw) {
    final d = DateTime.tryParse(raw.toString());
    return d == null ? '' : DateFormat('d MMM yyyy', 'id_ID').format(d);
  }

  Widget _summary(Map data) {
    final metrics = data['metrics'] as Map? ?? {};
    final active = metrics['total_active_members'] as int? ?? 0;
    final present = metrics['checked_in_today'] as int? ?? 0;
    final fraction = active > 0 ? (present / active).clamp(0.0, 1.0) : 0.0;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: OrbitSky(
        child: DefaultTextStyle(
          style: const TextStyle(
            fontFamily: 'Manrope',
            color: Colors.white,
            fontSize: 14,
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Masuk hari ini',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            children: [
                              Text(
                                '$present',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 38,
                                  height: 1.15,
                                ),
                              ),
                              Text('dari $active aktif'),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _day(data['today']),
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox.square(
                      dimension: 84,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: fraction),
                            duration: Duration(milliseconds: reduced ? 0 : 520),
                            curve: Curves.easeOutCubic,
                            builder: (_, v, _) => CircularProgressIndicator(
                              value: v,
                              strokeWidth: 7,
                              strokeCap: StrokeCap.round,
                              backgroundColor: Colors.white24,
                              color: const Color(0xffaaf7dd),
                            ),
                          ),
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.all(7),
                              child: FittedBox(
                                child: Text(
                                  active == 0
                                      ? '—'
                                      : '${(fraction * 100).round()}%',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 20,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Divider(height: 1, color: Colors.white24),
                const SizedBox(height: 14),
                Row(
                  children: [
                    for (final entry in {
                      'Belum masuk': metrics['not_checked_in_today'],
                      'Sudah pulang': metrics['checked_out_today'],
                    }.entries)
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              '${entry.value ?? 0}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 20,
                              ),
                            ),
                            Text(
                              entry.key,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ],
                        ),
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

  Future<void> _dates() async {
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: _dateRange,
    );
    if (!mounted || selected == null) return;
    _dateRange = selected;
    await _load(page: 1);
  }

  Widget _identity(Map row, {String? subtitle, Widget? trailing}) {
    final theme = Theme.of(context);
    final name = row['full_name']?.toString().trim() ?? '';
    return Row(
      children: [
        CircleAvatar(
          radius: 21,
          backgroundColor: theme.colorScheme.primaryContainer,
          foregroundColor: theme.colorScheme.onPrimaryContainer,
          child: Text(
            name
                .split(RegExp(r'\s+'))
                .where((v) => v.isNotEmpty)
                .take(2)
                .map((v) => v.characters.first)
                .join()
                .toUpperCase(),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                subtitle ?? row['employee_code'].toString(),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }

  Widget _empty(String message, IconData icon) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
          child: Column(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: theme.colorScheme.primaryContainer,
                child: Icon(
                  icon,
                  size: 28,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _attendance(Map<String, dynamic> data, bool busy) {
    final rows = data['logs'] as List? ?? [];
    final pages = (data['pagination']?['total_pages'] as num?)?.toInt() ?? 1;
    final theme = Theme.of(context);
    return ListView(
      key: const PageStorageKey('logs'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 22),
      children: [
        _summary(data),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Text('Log kehadiran', style: theme.textTheme.titleLarge),
            ),
            TextButton.icon(
              onPressed: _dates,
              icon: const Icon(Icons.calendar_today_rounded, size: 17),
              label: Text(_dateRange == null ? 'Hari ini' : 'Tanggal'),
            ),
          ],
        ),
        if (_dateRange != null)
          Align(
            alignment: Alignment.centerLeft,
            child: InputChip(
              label: Text(
                '${_day(_dateRange!.start)} – ${_day(_dateRange!.end)}',
              ),
              onDeleted: () {
                _dateRange = null;
                _load(page: 1);
              },
            ),
          ),
        TextField(
          controller: _search,
          decoration: InputDecoration(
            hintText: 'Cari nama atau ID',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Hapus pencarian',
                    onPressed: () {
                      _search.clear();
                      _load(page: 1);
                    },
                    icon: const Icon(Icons.close),
                  ),
          ),
          onChanged: (_) {
            setState(() {});
            _debounce?.cancel();
            _debounce = Timer(
              const Duration(milliseconds: 320),
              () => _load(page: 1),
            );
          },
        ),
        const SizedBox(height: 10),
        StatusFilter(
          value: _quickFilter,
          options: const ['Semua', 'Belum pulang', 'Ada foto'],
          onChanged: (v) {
            _quickFilter = v;
            _load(page: 1);
          },
        ),
        const SizedBox(height: 12),
        if (busy)
          const LinearProgressIndicator()
        else if (rows.isEmpty)
          _empty(
            'Tidak ada presensi untuk pilihan ini.',
            Icons.event_available_rounded,
          )
        else
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final row in rows) ...[
                  if (row != rows.first)
                    const Divider(height: 1, indent: 16, endIndent: 16),
                  InkWell(
                    onTap: () => _showEvidence(Map<String, dynamic>.from(row)),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          _identity(
                            row,
                            subtitle: [
                              row['employee_code'],
                              if (_dateRange != null)
                                _day(row['attendance_date']),
                            ].join(' · '),
                            trailing: const Icon(Icons.chevron_right_rounded),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              for (final incoming in [true, false])
                                Expanded(
                                  child: Row(
                                    children: [
                                      Icon(
                                        incoming
                                            ? Icons.login_rounded
                                            : Icons.logout_rounded,
                                        size: 17,
                                        color: incoming
                                            ? const Color(0xff129878)
                                            : const Color(0xffd37b37),
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          '${incoming ? "Masuk" : "Pulang"} ${_time(row[incoming ? "check_in_at" : "check_out_at"])}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        if (pages > 1)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                tooltip: 'Halaman sebelumnya',
                onPressed: _page > 1 ? () => _load(page: _page - 1) : null,
                icon: const Icon(Icons.chevron_left),
              ),
              Text('$_page / $pages'),
              IconButton(
                tooltip: 'Halaman berikutnya',
                onPressed: _page < pages ? () => _load(page: _page + 1) : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
      ],
    );
  }

  Widget _requests(Map<String, dynamic> data, bool busy) {
    final rows = data['requests'] as List? ?? [];
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ListView(
      key: const PageStorageKey('requests'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: OrbitSky(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pengajuan',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Izin, cuti dan koreksi jam',
                          style: TextStyle(color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                  const CircleAvatar(
                    radius: 27,
                    backgroundColor: Colors.white24,
                    child: Icon(
                      Icons.fact_check_outlined,
                      size: 28,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        StatusFilter(
          value: _requestStatus,
          onChanged: (v) {
            if (_saving) return;
            _requestStatus = v;
            _load(page: 1);
          },
        ),
        if (busy)
          const LinearProgressIndicator()
        else if (rows.isEmpty)
          _empty(
            data['enabled'] == false
                ? 'Fitur pengajuan dinonaktifkan.'
                : switch (_requestStatus) {
                    'Menunggu' => 'Semua pengajuan sudah ditinjau.',
                    'Disetujui' => 'Belum ada pengajuan yang disetujui.',
                    _ => 'Belum ada pengajuan yang ditolak.',
                  },
            Icons.task_alt_rounded,
          )
        else
          for (final row in rows)
            Card(
              margin: const EdgeInsets.only(top: 14),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _identity(row),
                    const Divider(height: 28),
                    Text(
                      row['kind'].toString(),
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        _day(row['first_day']),
                        if (row['first_day'] != row['last_day'])
                          _day(row['last_day']),
                      ].join(' – '),
                      style: theme.textTheme.bodyMedium,
                    ),
                    if (row['kind'] == 'Koreksi') ...[
                      Text(
                        "Semula ${_time(row['original_in'])} – ${_time(row['original_out'])} WIB",
                      ),
                      Text(
                        "Usulan ${_time(row['proposed_in'])} – ${_time(row['proposed_out'])} WIB",
                      ),
                    ],
                    const SizedBox(height: 10),
                    Text(row['reason'].toString()),
                    if (_requestStatus == 'Menunggu' &&
                        row['status'] == 'Menunggu') ...[
                      const SizedBox(height: 18),
                      LayoutBuilder(
                        builder: (context, box) {
                          final stack =
                              MediaQuery.textScalerOf(context).scale(15) >
                              box.maxWidth / 14;
                          final actions = [
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 54),
                                padding: EdgeInsets.zero,
                                foregroundColor: scheme.error,
                                side: BorderSide(
                                  color: scheme.error.withValues(alpha: .55),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              onPressed: _saving
                                  ? null
                                  : () => _review(row, false),
                              child: const Text('Tolak'),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 54),
                                padding: EdgeInsets.zero,
                              ),
                              onPressed: _saving
                                  ? null
                                  : () => _review(row, true),
                              child: const Text('Setujui'),
                            ),
                          ];
                          return stack
                              ? Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  spacing: 10,
                                  children: actions,
                                )
                              : Row(
                                  spacing: 12,
                                  children: [
                                    for (final a in actions) Expanded(child: a),
                                  ],
                                );
                        },
                      ),
                    ] else if ((row['note'] ?? '').toString().isNotEmpty) ...[
                      const Divider(height: 26),
                      Text("Catatan admin · ${row['note']}"),
                    ],
                  ],
                ),
              ),
            ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: Padding(
          padding: const EdgeInsets.all(9),
          child: CircleAvatar(
            backgroundColor: Theme.of(context).colorScheme.primaryContainer,
            child: const Icon(Icons.shield_outlined, size: 21),
          ),
        ),
        titleSpacing: 4,
        title: Text(
          widget.user['role_label']?.toString() ?? 'Admin',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (action) async {
              if (action == 'password') {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ChangePasswordScreen(user: widget.user),
                  ),
                );
              } else {
                await ApiService.clearToken();
                if (context.mounted) {
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute<void>(
                      builder: (_) => const LoginScreen(),
                    ),
                    (_) => false,
                  );
                }
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'password', child: Text('Ganti kata sandi')),
              PopupMenuItem(value: 'logout', child: Text('Keluar')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          if (_saving) const LinearProgressIndicator(),
          Expanded(
            child: FutureBuilder<Map<String, dynamic>>(
              future: _data,
              key: ValueKey(_tab),
              builder: (context, snapshot) {
                final busy = snapshot.connectionState != ConnectionState.done;
                if (busy && !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            snapshot.error is ApiException
                                ? snapshot.error.toString()
                                : 'Data admin gagal dimuat.',
                          ),
                          TextButton(
                            onPressed: _load,
                            child: const Text('Coba lagi'),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                final data = snapshot.data ?? {};
                return RefreshIndicator(
                  onRefresh: _load,
                  child: _tab == 0
                      ? _attendance(data, busy)
                      : _requests(data, busy),
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        indicatorColor: Theme.of(context).colorScheme.primaryContainer,
        selectedIndex: _tab,
        onDestinationSelected: _saving
            ? null
            : (tab) => _load(tab: tab, page: 1),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            label: 'Kehadiran',
          ),
          NavigationDestination(
            icon: Icon(Icons.fact_check_outlined),
            label: 'Pengajuan',
          ),
        ],
      ),
    );
  }
}
