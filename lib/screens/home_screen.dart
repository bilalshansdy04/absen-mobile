import 'package:flutter/services.dart';

import '../orbit.dart';
import '../services/offline_queue.dart';
import 'sync_screen.dart';
import 'recap_screen.dart';
import 'work_screen.dart';
import 'team_screen.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../config/app_theme.dart';
import '../config/api_config.dart';
import '../services/api_service.dart';
import '../services/shift_reminders.dart';

import 'dart:io' show Platform;

import 'camera_attendance_screen.dart';
import 'change_password_screen.dart';
import 'login_screen.dart';
import 'notifications_screen.dart';

class HomeScreen extends StatefulWidget {
  final Map<String, dynamic> user;

  const HomeScreen({super.key, required this.user});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  OfflineQueue? _queue;
  bool _offline = false;
  bool _refreshing = false;
  bool _repeatRefresh = false;
  List<Entry> _agenda = [];
  List<Entry> _events = [];
  Timer? _poll;
  int _currentIndex = 0;
  Map<String, dynamic> _features = {};
  bool _receivedFeatures = false;
  bool _canViewTeam = false;
  bool? _reminderAccess;
  List<Entry> _reminders = [];

  String? get _nextReminder {
    final now = _nowServer.millisecondsSinceEpoch;
    final next = _reminders.where((item) => item['at'] > now).firstOrNull;
    if (next == null) return null;
    final time = DateTime.fromMillisecondsSinceEpoch(
      next['at'],
      isUtc: true,
    ).add(const Duration(hours: 7));
    final label = next['incoming'] ? 'Masuk' : 'Pulang';
    return '$label · ${DateFormat("d MMM, HH:mm", "id_ID").format(time)} WIB';
  }

  late final AppLifecycleListener _lifecycle;

  Future<void> _restoreFeatures() async {
    final cached = await ApiService.cachedFeatures(
      widget.user['id'].toString(),
    );
    if (mounted && !_receivedFeatures) setState(() => _features = cached);
  }

  bool _loading = true;
  String? _error;

  String _displayName = '';
  int _unreadCount = 0;
  List<Map<String, dynamic>> _nameRequests = [];

  String _status = 'NOT_CHECKED_IN';
  Map<String, dynamic>? _todayLog;
  List<Map<String, dynamic>> _history = [];

  Duration _serverOffset = Duration.zero;
  DateTime _nowServer = DateTime.now();
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (mounted && !_loading && ModalRoute.of(context)?.isCurrent == true) {
          _fetchStatus();
        }
      },
    );
    _restoreFeatures();
    _poll = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted &&
          ModalRoute.of(context)?.isCurrent == true &&
          (_offline ||
              _events.any(
                (r) => ['waiting', 'sending', 'review'].contains(r['state']),
              ) ||
              (_queue != null && workday(DateTime.now()) != _day))) {
        _fetchStatus(silent: true);
      }
    });
    _displayName = widget.user['full_name']?.toString() ?? 'Anggota';
    _fetchStatus();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      _nowServer = DateTime.now().add(_serverOffset);
      if (_currentIndex == 0) setState(() {});
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _poll?.cancel();
    _clockTimer?.cancel();
    super.dispose();
  }

  String? _day;
  Future<void> _fetchStatus({bool silent = false}) async {
    if (!mounted) return;
    if (_refreshing) {
      if (!silent) _repeatRefresh = true;
      return;
    }
    _refreshing = true;
    setState(() {
      _loading = !silent;
      _error = null;
    });
    try {
      final q = await OfflineQueue.current();
      var offline = false;
      Entry data;
      try {
        data = await ApiService.getAttendanceStatus(days: 30)
            .timeout(const Duration(seconds: 5));
      } catch (e) {
        if (e is ApiException && (e.statusCode ?? 0) < 500) rethrow;
        final cached = await q?.cached();
        if (cached == null) {
          throw ApiException(
            'Server tidak terhubung. Sambungkan internet untuk memuat pengaturan.',
          );
        }
        data = cached;
        offline = true;
      }
      List<Entry> events = [];
      if (q != null && q.user == data['user']?['id']) {
        if (!offline) await q.remember(data);
        events = await q.entries();
        final pending = events.where(
          (r) => ['waiting', 'sending'].contains(r['state']),
        );
        if (pending.isNotEmpty) {
          await q.schedule(pending.first['id']);
          if (!offline) {
            unawaited(
              q
                  .send()
                  .then((completed) {
                    if (completed && mounted) _fetchStatus();
                  })
                  .catchError((Object _) {}),
            );
          }
        }
      }
      if (!mounted) return;
      _queue = q;
      _events = events;
      _offline = offline;
      _day = offline
          ? workday(DateTime.now())
          : data['today_date'] ?? workday(DateTime.now());
      final serverIso = data['server_time_wib']?.toString();
      if (!offline && serverIso != null) {
        final serverDt = DateTime.parse(serverIso).toLocal();
        _serverOffset = serverDt.difference(DateTime.now());
      }

      final rawHistory = (data['history'] as List<dynamic>? ?? [])
          .cast<Map<String, dynamic>>();
      final userObj = data['user'] as Map<String, dynamic>?;
      final unread = (data['unread_notifications_count'] as num?)?.toInt() ?? 0;

      // Muat status pengajuan perubahan nama terbaru (opsional, non-blocking)
      List<Map<String, dynamic>> nameReqs = _nameRequests;
      final features = data['features'] as Map<String, dynamic>? ?? {};
      _receivedFeatures = true;
      unawaited(
        ApiService.cacheFeatures(widget.user['id'].toString(), features),
      );
      if (!offline && features['nameRequests'] != false) {
        try {
          nameReqs = await ApiService.getNameRequests().timeout(
            const Duration(seconds: 3),
          );
        } catch (_) {}
      } else {
        nameReqs = [];
      }
      if (!mounted) return;

      setState(() {
        _features = features;
        _canViewTeam =
            features['teamAccess'] == true ||
            (features['teamAccess'] == null &&
                userObj?['role_code'] == 'fld_coord' &&
                features['team'] == true);
        _agenda = (data['agenda'] as List? ?? [])
            .cast<Entry>()
            .where((item) => item['day'].toString().compareTo(_day!) >= 0)
            .toList();
        _status = data['status']?.toString() ?? 'NOT_CHECKED_IN';
        _todayLog = data['today_log'] as Map<String, dynamic>?;
        if (offline && data['today_date'] != _day) {
          _todayLog = null;
          _status = 'NOT_CHECKED_IN';
        }
        for (final r in events.reversed) {
          if (r['day'] != _day ||
              ![
                'waiting',
                'sending',
                'review',
                if (offline) 'synced',
              ].contains(r['state'])) {
            continue;
          }
          _todayLog ??= {};
          final incoming = r['action'] == 'check-in';
          _todayLog![incoming ? 'check_in_at' : 'check_out_at'] ??=
              r['captured'];
          if (!incoming) {
            _status = 'COMPLETED';
          } else if (_status == 'NOT_CHECKED_IN') {
            _status = 'CHECKED_IN';
          }
        }
        _history = rawHistory;
        _unreadCount = unread;
        _nameRequests = nameReqs;
        if (userObj != null && userObj['full_name'] != null) {
          _displayName = userObj['full_name'].toString();
        }
        _nowServer = DateTime.now().add(_serverOffset);
      });
      if (Platform.isAndroid) {
        final plan = ShiftReminders.plan(
          agenda: _agenda,
          today: _day!,
          status: _status,
          settings: features['reminders'],
          now: _nowServer,
        );
        final access = await ShiftReminders.sync(plan);
        if (mounted) {
          setState(() {
            _reminderAccess = access;
            _reminders = plan;
          });
        }
      }
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await ApiService.clearToken();
        if (mounted) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const LoginScreen()),
          );
        }
        return;
      }
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      _refreshing = false;
      if (_repeatRefresh && mounted) {
        _repeatRefresh = false;
        unawaited(_fetchStatus());
      } else if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  String _extractWibTime(String? iso) {
    if (iso == null) return '-';
    final m = RegExp(r'T(\d{2}:\d{2}:\d{2})').firstMatch(iso);
    return m != null ? '${m.group(1)} WIB' : iso;
  }

  String _computeDuration(String? inIso, String? outIso) {
    if (inIso == null || outIso == null) return '-';
    try {
      final tIn = DateTime.parse(inIso);
      final tOut = DateTime.parse(outIso);
      final diff = tOut.difference(tIn);
      final hours = diff.inHours;
      final mins = diff.inMinutes.remainder(60);
      return '$hours jam $mins menit';
    } catch (_) {
      return '-';
    }
  }

  Map<String, dynamic> _computeWorkSummary() {
    int totalDays = 0;
    int completedDays = 0;
    Duration totalDuration = Duration.zero;

    for (final item in _history) {
      final inIso = item['check_in_at']?.toString();
      final outIso = item['check_out_at']?.toString();
      if (inIso != null) {
        totalDays++;
        if (outIso != null) {
          completedDays++;
          try {
            final diff = DateTime.parse(outIso)
                .difference(DateTime.parse(inIso));
            if (!diff.isNegative) {
              totalDuration += diff;
            }
          } catch (_) {}
        }
      }
    }

    return {
      'totalDays': totalDays,
      'completedDays': completedDays,
      'totalHours': totalDuration.inHours,
      'totalMinutes': totalDuration.inMinutes.remainder(60),
    };
  }

  Future<void> _openAttendanceFlow(String action) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CameraAttendanceScreen(
          action: action,
          queue: _features['offline'] != null ? _queue : null,
          offline: _offline,
          geofence: _features['geofence'] as Map<String, dynamic>?,
        ),
      ),
    );
    if (result == true) {
      _fetchStatus();
    }
  }

  Future<void> _showPhotoChoiceSheet(Map<String, dynamic> item) async {
    final date = item['attendance_date']?.toString() ?? '-';
    final inFileId = item['check_in_tg_file_id']?.toString();
    final outFileId = item['check_out_tg_file_id']?.toString();

    if ((inFileId == null || inFileId.isEmpty) &&
        (outFileId == null || outFileId.isEmpty)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak ada bukti foto untuk tanggal ini.'),
        ),
      );
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Bukti Foto Presensi ($date)',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Pilih foto masuk atau pulang.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 16),
              if (inFileId != null && inFileId.isNotEmpty)
                FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _openPhotoViewer(
                      fileId: inFileId,
                      title: 'Foto Check-In • $date',
                    );
                  },
                  icon: const Icon(Icons.login_rounded),
                  label: const Text('Lihat Foto Check-In (In)'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF16A34A),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              if (inFileId != null &&
                  inFileId.isNotEmpty &&
                  outFileId != null &&
                  outFileId.isNotEmpty)
                const SizedBox(height: 10),
              if (outFileId != null && outFileId.isNotEmpty)
                FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _openPhotoViewer(
                      fileId: outFileId,
                      title: 'Foto Check-Out • $date',
                    );
                  },
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('Lihat Foto Check-Out (Out)'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFF97316),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openPhotoViewer({
    required String fileId,
    required String title,
  }) async {
    final baseUrl = await ApiConfig.getBaseUrl();
    final token = await ApiService.getToken();
    if (!mounted) return;

    final photoUrl =
        '$baseUrl/api/v1/attendance/photos/${Uri.encodeComponent(fileId)}';

    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: const Color(0xFF0F172A),
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.65,
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(16),
                ),
                child: InteractiveViewer(
                  child: Image.network(
                    photoUrl,
                    headers: {
                      if (token != null) 'Authorization': 'Bearer $token',
                    },
                    fit: BoxFit.contain,
                    frameBuilder: (_, child, frame, wasSynchronouslyLoaded) {
                      if (wasSynchronouslyLoaded || frame != null) {
                        return child;
                      }
                      return const SizedBox(
                        height: 260,
                        width: double.infinity,
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(color: Colors.white),
                              SizedBox(height: 12),
                              Text(
                                'Memuat foto...',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                    errorBuilder: (_, _, _) => const SizedBox(
                      height: 200,
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text(
                            'Gagal memuat foto presensi.',
                            style: TextStyle(color: Colors.white70),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fullName = _displayName.isNotEmpty
        ? _displayName
        : (widget.user['full_name']?.toString() ?? 'Anggota');
    final empCode = widget.user['employee_code']?.toString() ?? '';

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        title: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              child: Text(
                fullName.isEmpty ? 'A' : fullName.substring(0, 1).toUpperCase(),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(empCode, style: const TextStyle(fontSize: 11)),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang',
            onPressed: _fetchStatus,
          ),
          if (_features['notifications'] != false)
            IconButton(
              tooltip: 'Notifikasi',
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const NotificationsScreen(),
                  ),
                );
                _fetchStatus();
              },
              icon: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Icon(Icons.notifications_outlined),
                  if (_unreadCount > 0)
                    Positioned(
                      right: -4,
                      top: -4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDC2626),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        constraints: const BoxConstraints(minWidth: 18),
                        child: Text(
                          _unreadCount > 99 ? '99+' : '$_unreadCount',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
      body: AnimatedSwitcher(
        duration: Duration(
          milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 260,
        ),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, anim) {
          final slide = Tween<Offset>(
            begin: const Offset(0, 0.03),
            end: Offset.zero,
          ).animate(anim);
          return FadeTransition(
            opacity: anim,
            child: SlideTransition(position: slide, child: child),
          );
        },
        child: _buildActiveTab(),
      ),
      bottomNavigationBar: NavigationBar(
        elevation: 0,
        backgroundColor: Theme.of(context).colorScheme.surface,
        selectedIndex: _currentIndex,
        height: 74,
        animationDuration: Duration(
          milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 320,
        ),
        onDestinationSelected: (i) {
          HapticFeedback.selectionClick();
          setState(() => _currentIndex = i);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_rounded),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_rounded),
            label: 'Riwayat',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_rounded),
            label: 'Profil',
          ),
        ],
      ),
    );
  }

  Widget _buildActiveTab() {
    switch (_currentIndex) {
      case 0:
        return _buildHomeTab();
      case 1:
        return _buildHistoryTab();
      case 2:
      default:
        return _buildProfileTab();
    }
  }

  Widget _syncTile() {
    final pending = _events
        .where((e) => ['waiting', 'sending'].contains(e['state']))
        .length;
    final attention = _events
        .where((e) => ['review', 'failed', 'rejected'].contains(e['state']))
        .length;
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: ListTile(
        leading: Icon(
          _offline
              ? Icons.cloud_off_rounded
              : pending > 0
              ? Icons.cloud_upload_outlined
              : Icons.cloud_done_outlined,
        ),
        title: Text(
          _offline
              ? 'Mode offline'
              : pending > 0
              ? '$pending menunggu sinkronisasi'
              : 'Sinkronisasi',
        ),
        subtitle: Text(
          [
            if (_offline) '$pending menunggu sinkronisasi',
            if (attention > 0) '$attention perlu ditinjau',
            if (!_offline && pending == 0 && attention == 0)
              'Semua foto terkirim',
          ].join(' • '),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => SyncScreen(
                queue: _queue!,
                hours: _features['offline']?['hours'],
              ),
            ),
          );
          if (mounted) _fetchStatus();
        },
      ),
    );
  }

  bool get _showSync =>
      _queue != null && (_features['offline'] != null || _events.isNotEmpty);

  Widget _buildHomeTab() {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final before = _status == 'NOT_CHECKED_IN';
    final working = _status == 'CHECKED_IN';
    final done = !before && !working;
    final restricted = _features[before ? 'checkIn' : 'checkOut'] == false;
    final start = _todayLog?['check_in_at']?.toString();
    final end = _todayLog?['check_out_at']?.toString();
    final wib = _nowServer.toUtc().add(const Duration(hours: 7));
    final summary = _computeWorkSummary();
    final reduced = MediaQuery.disableAnimationsOf(context);
    final paused = _loading || _error != null;
    final greeting = wib.hour < 11
        ? 'Selamat pagi'
        : wib.hour < 15
        ? 'Selamat siang'
        : wib.hour < 18
        ? 'Selamat sore'
        : 'Selamat malam';
    final startTime = DateTime.tryParse(start ?? '');
    final elapsed = startTime == null
        ? 0
        : _nowServer.difference(startTime).inSeconds;
    Widget metric(String title, String value) => Expanded(
      child: Column(
        children: [
          Text(title, style: theme.textTheme.bodySmall),
          const SizedBox(height: 6),
          FittedBox(child: Text(value, style: theme.textTheme.titleLarge)),
        ],
      ),
    );
    String clock(String? time) => time == null
        ? '—'
        : DateFormat(
            'HH:mm',
          ).format(DateTime.parse(time).toUtc().add(const Duration(hours: 7)));
    return RefreshIndicator(
      key: const ValueKey('tab-home'),
      onRefresh: _fetchStatus,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 26, 20, 24),
        children: [
          if (_showSync &&
              (_offline || _events.any((r) => r['state'] != 'synced')))
            _syncTile(),
          Text(
            greeting,
            style: theme.textTheme.headlineLarge?.copyWith(
              fontSize: 29,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(wib),
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          if (Platform.isAndroid &&
              _features['reminders'] != null &&
              _agenda.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: Icon(
                    _reminderAccess == true
                        ? Icons.notifications_active_outlined
                        : Icons.notifications_off_outlined,
                    color: scheme.primary,
                  ),
                  title: Text(
                    _reminderAccess == true
                        ? 'Pengingat shift'
                        : _reminderAccess == false
                        ? 'Aktifkan pengingat shift'
                        : 'Pengingat belum tersedia',
                  ),
                  subtitle: Text(
                    _reminderAccess == true
                        ? _nextReminder ?? 'Tidak ada pengingat mendatang'
                        : _reminderAccess == false
                        ? 'Ketuk untuk mengizinkan notifikasi Android'
                        : 'Muat ulang untuk mencoba lagi',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    try {
                      await ShiftReminders.allow();
                    } on PlatformException {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Buka pengaturan notifikasi Android untuk aplikasi ini.',
                            ),
                          ),
                        );
                      }
                    }
                  },
                ),
              ),
            ),
          if (_canViewTeam)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: FilledButton.tonalIcon(
                icon: const Icon(Icons.groups_rounded),
                label: const Text('Tim Hari Ini'),
                onPressed: () async {
                  await Navigator.push(
                    context,
                    portal(context, const TeamScreen()),
                  );
                  if (mounted) await _fetchStatus();
                },
              ),
            ),
          if (_features['shifts'] == true || _features['requests'] == true)
            WorkLinks(
              agenda: _agenda,
              today: _day ?? workday(_nowServer),
              shifts: _features['shifts'] == true,
              requests: _features['requests'] == true,
              offline: _offline,
              refresh: _fetchStatus,
            ),
          const SizedBox(height: 18),
          ClipRRect(
            borderRadius: BorderRadius.circular(34),
            child: OrbitSky(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 24,
                  horizontal: 14,
                ),
                child: Column(
                  children: [
                    Text(
                      paused
                          ? (_loading
                                ? 'Memeriksa presensi…'
                                : 'Status belum tersedia')
                          : done
                          ? (_events.any(
                                  (r) =>
                                      r['day'] == _day &&
                                      [
                                        'waiting',
                                        'sending',
                                        'review',
                                      ].contains(r['state']),
                                )
                                ? 'Menunggu konfirmasi'
                                : 'Kerja bagus hari ini')
                          : working
                          ? 'Sedang bekerja'
                          : 'Siap memulai hari?',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 20),
                    TweenAnimationBuilder<double>(
                      duration: Duration(milliseconds: reduced ? 0 : 850),
                      curve: Curves.easeOutBack,
                      tween: Tween(begin: .72, end: 1),
                      builder: (_, t, child) =>
                          Transform.scale(scale: t, child: child),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 224),
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              AnimatedScale(
                                scale:
                                    !reduced &&
                                        before &&
                                        !paused &&
                                        wib.second.isEven
                                    ? 1.055
                                    : 1,
                                duration: Duration(
                                  milliseconds: reduced ? 0 : 920,
                                ),
                                curve: Curves.easeInOut,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white12,
                                    border: Border.all(color: Colors.white30),
                                  ),
                                ),
                              ),
                              if (!paused)
                                CircularProgressIndicator(
                                  value: done
                                      ? 1
                                      : working
                                      ? (elapsed % 3600) / 3600
                                      : 0,
                                  strokeCap: StrokeCap.round,
                                  color: Colors.white,
                                  strokeWidth: 4,
                                ),
                              Padding(
                                padding: const EdgeInsets.all(13),
                                child: Material(
                                  color: scheme.surface,
                                  shape: const CircleBorder(),
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    onTap: paused || done || restricted
                                        ? null
                                        : () {
                                            HapticFeedback.mediumImpact();
                                            _openAttendanceFlow(
                                              before ? 'check-in' : 'check-out',
                                            );
                                          },
                                    child: Padding(
                                      padding: const EdgeInsets.all(18),
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              paused
                                                  ? Icons.schedule_rounded
                                                  : done
                                                  ? Icons.verified_rounded
                                                  : working
                                                  ? Icons.logout_rounded
                                                  : Icons.fingerprint_rounded,
                                              size: 39,
                                              color:
                                                  scheme.brightness ==
                                                      Brightness.dark
                                                  ? scheme.secondary
                                                  : scheme.primary,
                                            ),
                                            const SizedBox(height: 10),
                                            Text(
                                              DateFormat('HH:mm:ss')
                                                  .format(wib),
                                              style: theme
                                                  .textTheme
                                                  .headlineLarge
                                                  ?.copyWith(
                                                    fontFeatures: const [
                                                      FontFeature.tabularFigures(),
                                                    ],
                                                  ),
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              paused
                                                  ? 'WIB'
                                                  : done
                                                  ? 'Selesai'
                                                  : restricted
                                                  ? 'Akses terbatas'
                                                  : before
                                                  ? 'Mulai Check-In'
                                                  : 'Lakukan Check-Out',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      paused
                          ? 'Waktu Indonesia Barat'
                          : done
                          ? 'Durasi kerja ${_computeDuration(start, end)}'
                          : restricted
                          ? 'Hubungi admin untuk akses presensi'
                          : working
                          ? 'Durasi kerja ${_computeDuration(start, _nowServer.toIso8601String())}'
                          : _features['geofence'] != null
                          ? 'Batas lokasi ${_features["geofence"]["radius"]} m'
                          : 'Foto dan lokasi diperlukan',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_error != null)
            ListTile(
              title: Text(_error!),
              trailing: const Icon(Icons.refresh),
              onTap: _fetchStatus,
            ),
          const SizedBox(height: 14),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Row(
                children: [
                  metric('Masuk', clock(start)),
                  metric('Pulang', clock(end)),
                  metric('Hari hadir', '${summary["totalDays"]} / 30'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.insights_rounded),
            title: const Text('30 hari terakhir'),
            subtitle: Text(
              '${summary["totalHours"]} jam ${summary["totalMinutes"]} menit tercatat',
            ),
            trailing: const Icon(Icons.arrow_forward_rounded),
            onTap: () => setState(() => _currentIndex = 1),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryTab() {
    if (_features['recap'] == true) {
      return RecapScreen(
        key: const ValueKey('recap'),
        today: _day ?? workday(_nowServer),
        recent: _history,
        events: _events,
        offline: _offline,
        syncTile: _showSync ? _syncTile() : null,
        refresh: _fetchStatus,
        onPhotos: _showPhotoChoiceSheet,
      );
    }
    final summary = _computeWorkSummary();

    return RefreshIndicator(
      key: const ValueKey('tab-history'),
      onRefresh: _fetchStatus,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        children: [
          if (_showSync) _syncTile(),
          Text(
            'RIWAYAT PRESENSI',
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Jejak kehadiran',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          const Text(
            'Aktivitas dan bukti foto 30 hari terakhir',
            style: TextStyle(color: AppTheme.muted, fontSize: 13),
          ),
          const SizedBox(height: 18),
          if (!_loading)
            Container(
              margin: const EdgeInsets.only(bottom: 18),
              padding: const EdgeInsets.all(19),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Total Hari Masuk',
                          style: TextStyle(fontSize: 11, color: Colors.white70),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${summary['totalDays']} Hari (${summary['completedDays']} Selesai)',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text(
                        'Akumulasi Jam',
                        style: TextStyle(fontSize: 11, color: Colors.white70),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${summary['totalHours']} jam ${summary['totalMinutes']} mnt',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_history.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  'Belum ada riwayat presensi.',
                  style: TextStyle(color: Color(0xFF64748B)),
                ),
              ),
            )
          else
            ..._history.map((item) {
              final inIso = item['check_in_at']?.toString();
              final outIso = item['check_out_at']?.toString();
              final inAddr = item['check_in_address']?.toString();
              final outAddr = item['check_out_address']?.toString();
              final hasPhoto =
                  (item['check_in_tg_file_id'] != null) ||
                  (item['check_out_tg_file_id'] != null);
              final isCompleted = outIso != null;

              return InkWell(
                onTap: hasPhoto ? () => _showPhotoChoiceSheet(item) : null,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            item['attendance_date']?.toString() ?? '-',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isCompleted
                                  ? const Color(0xFFE0F2FE)
                                  : const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              isCompleted
                                  ? 'Selesai • ${_computeDuration(inIso, outIso)}'
                                  : 'Belum Check-Out',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: isCompleted
                                    ? const Color(0xFF0369A1)
                                    : const Color(0xFFB45309),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Masuk: ${_extractWibTime(inIso)}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      if (inAddr != null && inAddr.isNotEmpty)
                        Text(
                          inAddr,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      const SizedBox(height: 4),
                      Text(
                        'Pulang: ${_extractWibTime(outIso)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFEA580C),
                        ),
                      ),
                      if (outAddr != null && outAddr.isNotEmpty)
                        Text(
                          outAddr,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      if (hasPhoto) ...[
                        const SizedBox(height: 8),
                        const Row(
                          children: [
                            Icon(
                              Icons.photo_library_outlined,
                              size: 14,
                              color: Color(0xFF0284C7),
                            ),
                            SizedBox(width: 4),
                            Text(
                              'Ketuk untuk lihat foto In / Out',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF0284C7),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Future<void> _openNameChangeForm() async {
    final nameCtrl = TextEditingController(text: _displayName);
    final reasonCtrl = TextEditingController();
    bool submitting = false;
    String? formError;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Ajukan Perubahan Nama',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              const Text(
                'Perubahan nama akan diterapkan setelah disetujui (ACC) oleh Admin.',
                style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 16),
              if (formError != null) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Text(
                    formError!,
                    style: const TextStyle(
                      color: Color(0xFFB91C1C),
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: 'Nama Baru',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                decoration: InputDecoration(
                  labelText: 'Alasan (Opsional)',
                  hintText: 'Contoh: Perbaikan ejaan nama',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: submitting
                    ? null
                    : () async {
                        final newName = nameCtrl.text.trim();
                        if (newName.length < 2) {
                          setModalState(
                            () => formError = 'Nama baru minimal 2 karakter.',
                          );
                          return;
                        }
                        setModalState(() {
                          submitting = true;
                          formError = null;
                        });
                        try {
                          await ApiService.submitNameRequest(
                            requestedName: newName,
                            reason: reasonCtrl.text,
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Pengajuan perubahan nama dikirim ke admin.',
                                ),
                              ),
                            );
                            _fetchStatus();
                          }
                        } catch (e) {
                          setModalState(() {
                            submitting = false;
                            formError = e.toString();
                          });
                        }
                      },
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  submitting ? 'Mengirim...' : 'Kirim Pengajuan',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileTab() {
    final fullName = _displayName.isNotEmpty
        ? _displayName
        : (widget.user['full_name']?.toString() ?? 'Anggota');
    final empCode = widget.user['employee_code']?.toString() ?? '-';
    final roleLabel = widget.user['role_label']?.toString() ?? 'Operasional';
    final latestReq = _nameRequests.isNotEmpty ? _nameRequests.first : null;
    final hasPending = latestReq?['status'] == 'PENDING';

    return ListView(
      key: const ValueKey('tab-profile'),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
      children: [
        Text(
          'PROFIL',
          style: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 5),
        Text('Akun saya', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 17),
        Card(
          color: Theme.of(context).colorScheme.primary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 36,
                  backgroundColor: Colors.white.withValues(alpha: 0.16),
                  child: Text(
                    fullName.isNotEmpty ? fullName[0].toUpperCase() : 'A',
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 15),
                Text(
                  fullName,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$empCode • $roleLabel',
                  style: const TextStyle(fontSize: 12, color: Colors.white70),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Column(
            children: [
              if (_features['nameRequests'] != false) ...[
                ListTile(
                  leading: Icon(
                    Icons.edit_note_rounded,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  title: const Text(
                    'Ajukan Perubahan Nama',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  subtitle: latestReq == null
                      ? null
                      : Text(
                          latestReq['status'] == 'PENDING'
                              ? 'Menunggu ACC: "${latestReq['requested_name']}"'
                              : latestReq['status'] == 'APPROVED'
                              ? 'Disetujui: "${latestReq['requested_name']}"'
                              : 'Ditolak${latestReq['admin_note'] != null ? ' (${latestReq['admin_note']})' : ''}',
                          style: TextStyle(
                            fontSize: 12,
                            color: latestReq['status'] == 'PENDING'
                                ? const Color(0xFFD97706)
                                : latestReq['status'] == 'APPROVED'
                                ? const Color(0xFF059669)
                                : const Color(0xFFDC2626),
                          ),
                        ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  enabled: !hasPending,
                  onTap: hasPending ? null : _openNameChangeForm,
                ),
                const Divider(height: 1),
              ],
              ListTile(
                leading: Icon(
                  Icons.lock_reset_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: const Text(
                  'Ubah Kata Sandi',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ChangePasswordScreen(
                        user: widget.user,
                        isForced: false,
                      ),
                    ),
                  );
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(
                  Icons.logout_rounded,
                  color: Color(0xFFDC2626),
                ),
                title: const Text(
                  'Keluar dari Akun',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: Color(0xFFDC2626),
                  ),
                ),
                onTap: () async {
                  await ApiService.clearToken();
                  if (!mounted) return;
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
