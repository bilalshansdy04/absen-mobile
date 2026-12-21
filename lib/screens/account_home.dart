import 'package:flutter/material.dart';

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
  bool _saving = false;
  late Future<Map<String, dynamic>> _data = ApiService.getAdminAttendance(1);

  Future<void> _load({int? tab, int? page}) async {
    setState(() {
      _tab = tab ?? _tab;
      _page = page ?? _page;
      _data = _tab == 0
          ? ApiService.getAdminAttendance(_page)
          : ApiService.getAdminRequests();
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
