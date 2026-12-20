import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../config/app_theme.dart';
import '../config/api_config.dart';
import '../services/api_service.dart';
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
  int _currentIndex = 0;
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
    _displayName = widget.user['full_name']?.toString() ?? 'Anggota';
    _fetchStatus();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _nowServer = DateTime.now().add(_serverOffset);
        });
      }
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  Future<void> _fetchStatus() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ApiService.getAttendanceStatus(days: 30);
      final serverIso = data['server_time_wib']?.toString();
      if (serverIso != null) {
        final serverDt = DateTime.parse(serverIso).toLocal();
        _serverOffset = serverDt.difference(DateTime.now());
      }

      final rawHistory = (data['history'] as List<dynamic>? ?? [])
          .cast<Map<String, dynamic>>();
      final userObj = data['user'] as Map<String, dynamic>?;
      final unread = (data['unread_notifications_count'] as num?)?.toInt() ?? 0;

      // Muat status pengajuan perubahan nama terbaru (opsional, non-blocking)
      List<Map<String, dynamic>> nameReqs = _nameRequests;
      try {
        nameReqs = await ApiService.getNameRequests();
      } catch (_) {}

      setState(() {
        _status = data['status']?.toString() ?? 'NOT_CHECKED_IN';
        _todayLog = data['today_log'] as Map<String, dynamic>?;
        _history = rawHistory;
        _unreadCount = unread;
        _nameRequests = nameReqs;
        if (userObj != null && userObj['full_name'] != null) {
          _displayName = userObj['full_name'].toString();
        }
        _nowServer = DateTime.now().add(_serverOffset);
      });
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
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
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
      MaterialPageRoute(builder: (_) => CameraAttendanceScreen(action: action)),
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
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Pilih foto Check-In (In) atau Check-Out (Out)',
                style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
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
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: Theme.of(context).colorScheme.primary
                  .withValues(alpha: 0.1),
              child: Text(
                fullName.isEmpty ? 'A' : fullName.substring(0, 1).toUpperCase(),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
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
                      color: AppTheme.ink,
                    ),
                  ),
                  Text(
                    empCode,
                    style: const TextStyle(fontSize: 11, color: AppTheme.muted),
                  ),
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
          IconButton(
            tooltip: 'Notifikasi',
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const NotificationsScreen()),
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
        duration: const Duration(milliseconds: 260),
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
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(28),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x280F172A),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavItem(
                  index: 0,
                  icon: Icons.home_rounded,
                  label: 'Beranda',
                ),
                _buildNavItem(
                  index: 1,
                  icon: Icons.history_rounded,
                  label: 'Riwayat',
                ),
                _buildNavItem(
                  index: 2,
                  icon: Icons.person_rounded,
                  label: 'Profil',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final isSelected = _currentIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _currentIndex = index),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.symmetric(
          horizontal: isSelected ? 18 : 14,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? Theme.of(context).colorScheme.primary
              : Colors.transparent,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedScale(
              scale: isSelected ? 1.1 : 1.0,
              duration: const Duration(milliseconds: 200),
              child: Icon(
                icon,
                size: 20,
                color: isSelected ? Colors.white : const Color(0xFF94A3B8),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: isSelected
                  ? Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Text(
                        label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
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

  Widget _buildHomeTab() {
    final dateText = DateFormat(
      'EEEE, d MMMM yyyy',
      'id_ID',
    ).format(_nowServer);
    final timeText = DateFormat('HH:mm:ss').format(_nowServer);
    final summary = _computeWorkSummary();

    return RefreshIndicator(
      key: const ValueKey('tab-home'),
      onRefresh: _fetchStatus,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        children: [
          Text(
            'HARI INI',
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.6,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Waktunya hadir',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 17),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary,
              borderRadius: BorderRadius.circular(26),
            ),
            child: Stack(
              children: [
                Positioned(
                  right: -48,
                  top: -94,
                  child: Container(
                    width: 190,
                    height: 190,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.12),
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.calendar_today_outlined,
                          color: Colors.white.withValues(alpha: 0.78),
                          size: 16,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            dateText,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.86),
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 23),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        timeText,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 45,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.5,
                          height: 1,
                        ),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      'WAKTU SERVER  •  WIB',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.72),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.4,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(50),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.circle,
                            color: Colors.white,
                            size: 7,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _status == 'NOT_CHECKED_IN'
                                ? 'Belum check-in'
                                : _status == 'CHECKED_IN'
                                ? 'Sedang bekerja'
                                : 'Presensi selesai',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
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
          const SizedBox(height: 16),
          if (_error != null)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Text(
                _error!,
                style: const TextStyle(color: Color(0xFFB91C1C)),
              ),
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(21),
              child: _loading
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  : _buildActionCardContent(),
            ),
          ),
          const SizedBox(height: 16),
          if (!_loading)
            InkWell(
              onTap: () => setState(() => _currentIndex = 1),
              borderRadius: BorderRadius.circular(22),
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary
                      .withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.primary
                        .withValues(alpha: 0.1),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.insights_rounded,
                        color: Theme.of(context).colorScheme.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '30 HARI TERAKHIR',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppTheme.muted,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${summary['totalDays']} hari hadir  ·  ${summary['totalHours']} jam kerja',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 15,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHistoryTab() {
    final summary = _computeWorkSummary();

    return RefreshIndicator(
      key: const ValueKey('tab-history'),
      onRefresh: _fetchStatus,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        children: [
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
                    color: Colors.white,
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
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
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
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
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

  Widget _buildActionCardContent() {
    final inIso = _todayLog?['check_in_at']?.toString();
    final outIso = _todayLog?['check_out_at']?.toString();
    final isBefore = _status == 'NOT_CHECKED_IN';
    final isWorking = _status == 'CHECKED_IN';
    final primary = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'ALUR HARI INI',
          style: TextStyle(
            color: primary,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          isBefore
              ? 'Siap memulai hari?'
              : isWorking
              ? 'Hari kerja sedang berjalan'
              : 'Kerja bagus hari ini',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 19),
        Row(
          children: [
            _timelineStep(
              icon: Icons.login_rounded,
              label: 'Masuk',
              value: isBefore ? 'Belum' : _extractWibTime(inIso),
              complete: !isBefore,
            ),
            Expanded(
              child: Container(
                height: 1,
                margin: const EdgeInsets.fromLTRB(8, 0, 8, 25),
                color: AppTheme.line,
              ),
            ),
            _timelineStep(
              icon: Icons.logout_rounded,
              label: 'Pulang',
              value: !isBefore && !isWorking
                  ? _extractWibTime(outIso)
                  : 'Belum',
              complete: !isBefore && !isWorking,
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (isBefore || isWorking)
          FilledButton.icon(
            onPressed: () =>
                _openAttendanceFlow(isBefore ? 'check-in' : 'check-out'),
            icon: Icon(
              isBefore ? Icons.camera_alt_outlined : Icons.logout_rounded,
            ),
            label: Text(isBefore ? 'Mulai Check-In' : 'Lakukan Check-Out'),
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(Icons.verified_rounded, color: primary, size: 19),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'Durasi kerja ${_computeDuration(inIso, outIso)}',
                    style: TextStyle(
                      color: primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _timelineStep({
    required IconData icon,
    required String label,
    required String value,
    required bool complete,
  }) {
    final primary = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: complete ? primary : primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: complete ? Colors.white : primary, size: 19),
        ),
        const SizedBox(height: 9),
        Text(
          label,
          style: const TextStyle(
            color: AppTheme.muted,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            color: AppTheme.ink,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
