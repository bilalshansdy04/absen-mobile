import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../services/api_service.dart';
import 'change_password_screen.dart';
import 'home_screen.dart';
import 'login_screen.dart';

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
  final int _section = 0;
  bool _saving = false;
  String _requestStatus = 'Menunggu';
  String _search = '';
  String _quickFilter = 'Semua';
  DateTimeRange? _dateRange;
  late Future<Map<String, dynamic>> _data = ApiService.getAdminAttendance(1);

  Future<void> _load({int? tab, int? page}) async {
    setState(() {
      _tab = tab ?? _tab;
      _page = page ?? _page;
      _data = _tab == 0
          ? ApiService.getAdminAttendance(
              _page,
              query: _search,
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

  Widget _attendance(Map<String, dynamic> data) {
    final metrics = data['metrics'] as Map? ?? {};
    final rows = data['logs'] as List? ?? [];
    final pagination = data['pagination'] as Map? ?? {};
    final pages = (pagination['total_pages'] as num?)?.toInt() ?? 1;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Kehadiran hari ini',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        Text(data['today']?.toString() ?? ''),
        TextField(
          decoration: const InputDecoration(
            labelText: 'Cari nama atau ID',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (value) {
            _search = value;
            _load(page: 1);
          },
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final filter in ['Semua', 'Belum pulang', 'Ada foto'])
              ChoiceChip(
                label: Text(filter),
                selected: _quickFilter == filter,
                onSelected: (_) {
                  _quickFilter = filter;
                  _load(page: 1);
                },
              ),
            ActionChip(
              label: Text(
                _dateRange == null
                    ? 'Pilih tanggal'
                    : '${_dateRange!.start.toString().substring(0, 10)} – ${_dateRange!.end.toString().substring(0, 10)}',
              ),
              onPressed: () async {
                final selected = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                  initialDateRange: _dateRange,
                );
                if (selected != null) {
                  _dateRange = selected;
                  _load(page: 1);
                }
              },
            ),
          ],
        ),
        if (_section == 0) ...[
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: (metrics['total_active_members'] as num?)?.toDouble() == 0
                ? 0
                : ((metrics['checked_in_today'] as num?)?.toDouble() ?? 0) /
                      ((metrics['total_active_members'] as num?)?.toDouble() ??
                          1),
            minHeight: 10,
            borderRadius: BorderRadius.circular(8),
          ),
        ],
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Chip(label: Text('Aktif ${metrics['total_active_members'] ?? 0}')),
            Chip(label: Text('Masuk ${metrics['checked_in_today'] ?? 0}')),
            Chip(
              label: Text(
                'Belum masuk ${metrics['not_checked_in_today'] ?? 0}',
              ),
            ),
            Chip(label: Text('Pulang ${metrics['checked_out_today'] ?? 0}')),
          ],
        ),
        const SizedBox(height: 12),
        if (rows.isEmpty)
          const ListTile(title: Text('Belum ada presensi hari ini.')),
        for (final row in rows)
          Card(
            child: ListTile(
              leading: const Icon(Icons.badge_outlined),
              title: Text(row['full_name'].toString()),
              subtitle: Text(
                "${row['employee_code']} · ${_time(row['check_in_at'])} – ${_time(row['check_out_at'])} WIB",
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showEvidence(Map<String, dynamic>.from(row as Map)),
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

  Widget _requests(Map<String, dynamic> data) {
    final rows = data['requests'] as List? ?? [];
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Pengajuan pekerja',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 12),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'Menunggu', label: Text('Menunggu')),
            ButtonSegment(value: 'Disetujui', label: Text('Disetujui')),
            ButtonSegment(value: 'Ditolak', label: Text('Ditolak')),
          ],
          selected: {_requestStatus},
          onSelectionChanged: (value) {
            setState(() => _requestStatus = value.first);
            _load(tab: 1, page: 1);
          },
        ),
        if (rows.isEmpty)
          ListTile(
            title: Text(
              data['enabled'] == false
                  ? 'Fitur pengajuan dinonaktifkan.'
                  : 'Belum ada pengajuan menunggu.',
            ),
          ),
        for (final item in rows)
          Builder(
            builder: (context) {
              final row = Map<String, dynamic>.from(item as Map);
              final first = row['first_day'];
              final last = row['last_day'];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "${row['full_name']} · ${row['employee_code']}",
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        "${row['kind']} · ${first == last ? first : '$first – $last'}",
                      ),
                      if (row['kind'] == 'Koreksi') ...[
                        Text(
                          "Semula ${_time(row['original_in'])} – ${_time(row['original_out'])} WIB",
                        ),
                        Text(
                          "Usulan ${_time(row['proposed_in'])} – ${_time(row['proposed_out'])} WIB",
                        ),
                      ],
                      const SizedBox(height: 8),
                      Text(row['reason'].toString()),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton(
                            onPressed: _saving
                                ? null
                                : () => _review(row, true),
                            child: const Text('Setujui'),
                          ),
                          OutlinedButton(
                            onPressed: _saving
                                ? null
                                : () => _review(row, false),
                            child: const Text('Tolak'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.user['role_label']?.toString() ?? 'Admin'),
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
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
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
                  child: _tab == 0 ? _attendance(data) : _requests(data),
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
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
