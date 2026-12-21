import 'dart:async';

import 'package:flutter/services.dart';

import 'attendance_view.dart';
import '../orbit.dart';

import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:path_provider/path_provider.dart';

import '../services/api_service.dart';
import '../services/offline_queue.dart';

class CameraAttendanceScreen extends StatefulWidget {
  final String action; // 'check-in' or 'check-out'

  final Map<String, dynamic>? geofence;
  final OfflineQueue? queue;
  final bool offline;
  const CameraAttendanceScreen({
    super.key,
    required this.action,
    this.geofence,
    this.queue,
    this.offline = false,
  });

  @override
  State<CameraAttendanceScreen> createState() => _CameraAttendanceScreenState();
}

class _CameraAttendanceScreenState extends State<CameraAttendanceScreen> {
  CameraController? _cameraController;
  bool _initializing = true;
  bool _capturing = false;
  bool _submitting = false;
  String? _blockingError;

  Position? _position;
  DateTime? _capturedAt;
  DateTime? _recorded;
  double? _distance;
  Timer? _returnTimer;
  String get _title => widget.action == 'check-in' ? 'Check-In' : 'Check-Out';
  Future<void> _discard(File? file) async {
    if (file == null) return;
    try {
      await file.delete();
    } on FileSystemException {
      return;
    }
  }

  String _address = 'Mengambil alamat...';
  File? _capturedFile;

  @override
  void initState() {
    super.initState();
    _prepareLocationAndCamera();
  }

  @override
  void dispose() {
    _returnTimer?.cancel();
    _discard(_capturedFile);
    _cameraController?.dispose();
    super.dispose();
  }

  Future<void> _prepareLocationAndCamera() async {
    setState(() {
      _initializing = true;
      _blockingError = null;
    });

    try {
      await _cameraController?.dispose();
      _cameraController = null;
      // 1. Validasi layanan lokasi & izin GPS
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!mounted) return;
        setState(() {
          _blockingError =
              'Layanan GPS nonaktif. Aktifkan lokasi terlebih dahulu.';
          _initializing = false;
        });
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        setState(() {
          _blockingError = 'Izin lokasi ditolak. Aplikasi wajib mengakses GPS untuk presensi.';
          _initializing = false;
        });
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 18),
        ),
      );

      // 2. Anti-Fake GPS check (position.isMocked)
      if (pos.isMocked) {
        if (!mounted) return;
        setState(() {
          _blockingError = 'Terdeteksi penggunaan Lokasi Palsu (Fake GPS). Proses presensi diblokir.';
          _initializing = false;
        });
        return;
      }

      final site = widget.geofence;
      if (site != null) {
        final meters = Geolocator.distanceBetween(
          pos.latitude,
          pos.longitude,
          (site['lat'] as num).toDouble(),
          (site['lng'] as num).toDouble(),
        );
        _distance = meters;
        final radius = site['radius'] as num;
        if (meters > radius) {
          if (!mounted) return;
          setState(() {
            _blockingError =
                'Di luar area presensi. Jarak Anda ${meters.ceil()} m, batas $radius m. Dekati lokasi lalu coba lagi.';
            _initializing = false;
          });
          return;
        }
      }
      if (!mounted) return;
      _position = pos;
      _address =
          '${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}';

      // 3. Reverse geocoding di perangkat mobile
      try {
        final placemarks = await Geocoding()
            .placemarkFromCoordinates(pos.latitude, pos.longitude)
            .timeout(const Duration(seconds: 4));
        if (placemarks.isNotEmpty) {
          final p = placemarks.first;
          final parts = [
            p.street,
            p.subLocality,
            p.locality ?? p.subAdministrativeArea,
          ].where((s) => s != null && s.trim().isNotEmpty).toList();
          _address = parts.isNotEmpty
              ? parts.join(', ')
              : '${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}';
        }
      } catch (_) {
        _address =
            '${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}';
      }

      // 4. Inisialisasi kamera depan in-app
      if (!mounted) return;
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (!mounted) return;
        setState(() {
          _blockingError = 'Kamera tidak ditemukan pada perangkat.';
          _initializing = false;
        });
        return;
      }

      final frontCam = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      final controller = CameraController(
        frontCam,
        ResolutionPreset.high,
        enableAudio: false,
      );
      try {
        await controller.initialize();
      } catch (_) {
        await controller.dispose();
        rethrow;
      }

      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _cameraController = controller;
        _initializing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _blockingError = e is TimeoutException
            ? 'GPS belum mendapat posisi. Coba di tempat yang lebih terbuka.'
            : 'Kamera atau lokasi belum tersedia. Periksa izin di pengaturan perangkat.';
        _initializing = false;
      });
    }
  }

  Future<void> _capturePhoto() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;

    if (_capturing) return;
    HapticFeedback.mediumImpact();
    setState(() => _capturing = true);
    File? raw;
    File? pending;

    try {
      if (DateTime.now().difference(_position!.timestamp).inSeconds > 60) {
        await _prepareLocationAndCamera();
        if (mounted && _blockingError == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Lokasi diperbarui. Silakan ambil foto.'),
            ),
          );
        }
        return;
      }
      final taken = DateTime.now();
      final rawFile = await controller.takePicture();
      raw = File(rawFile.path);
      final tempDir = await getTemporaryDirectory();
      final targetPath =
          '${tempDir.path}/presensi_${DateTime.now().millisecondsSinceEpoch}.jpg';

      // Kompresi ke max 1080x1440, kualitas JPEG 80%
      final compressed = await FlutterImageCompress.compressAndGetFile(
        rawFile.path,
        targetPath,
        minWidth: 1080,
        minHeight: 1440,
        quality: 80,
        format: CompressFormat.jpeg,
      );

      if (compressed == null) {
        throw Exception('Gagal mengompres foto.');
      }

      final file = File(compressed.path);
      pending = file;
      final bytes = await file.length();
      // Tolak di frontend jika masih > 1.5 MB (mitigasi limit 4.5 MB Vercel)
      if (bytes > 1536 * 1024) {
        throw Exception(
          'Ukuran foto (${(bytes / 1024).round()} KB) melebihi batas 1.5 MB.',
        );
      }

      if (!mounted) return;
      setState(() {
        _capturedAt = taken;
        _capturedFile = file;
      });
      pending = null;
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFB91C1C),
          content: Text(e.toString()),
        ),
      );
    } finally {
      _discard(raw);
      _discard(pending);
      if (mounted) setState(() => _capturing = false);
    }
  }

  Future<void> _uploadPhoto() async {
    final file = _capturedFile;
    final pos = _position;
    if (_submitting || file == null || pos == null) return;

    setState(() => _submitting = true);

    try {
      final queue = widget.queue;
      if (queue != null) {
        final time = _capturedAt!;
        String id;
        try {
          id = await queue.enqueue(
            action: widget.action,
            file: file,
            captured: time,
            lat: pos.latitude,
            lng: pos.longitude,
            address: _address,
            offline: widget.offline,
          );
        } on ApiException {
          rethrow;
        } catch (_) {
          throw ApiException(
            'Foto belum tersimpan. Periksa ruang penyimpanan HP lalu coba lagi.',
          );
        }
        var message = 'Tersimpan di HP · Menunggu sinkronisasi';
        try {
          if (!widget.offline) {
            await queue.send().timeout(const Duration(seconds: 7));
          }
          final row = (await queue.entries()).firstWhere((r) => r['id'] == id);
          if (row['state'] == 'synced') {
            if (!mounted) return;
            HapticFeedback.lightImpact();
            setState(() => _recorded = time);
            _returnTimer = Timer(const Duration(seconds: 3), _finish);
            return;
          }
          if (row['state'] == 'review') {
            message = 'Foto diterima · Menunggu tinjauan admin';
          }
          if (row['state'] == 'failed') message = row['reason'];
        } catch (_) {}
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
        _finish();
        return;
      }
      final result = await ApiService.submitAttendance(
        action: widget.action,
        photoFile: file,
        lat: pos.latitude,
        lng: pos.longitude,
        address: _address,
      ).timeout(const Duration(seconds: 45));

      if (!mounted) return;
      final stamp =
          result[widget.action == 'check-in' ? 'check_in_at' : 'check_out_at'];
      final time = DateTime.tryParse(stamp?.toString() ?? '');
      if (result['ok'] != true || time == null) throw const FormatException();
      HapticFeedback.lightImpact();
      setState(() => _recorded = time);
      _returnTimer = Timer(const Duration(seconds: 3), _finish);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is ApiException ? e.message : 'Belum ada konfirmasi. Periksa riwayat sebelum mengirim ulang.',
          ),
        ),
      );
    }
  }

  void _finish() {
    _returnTimer?.cancel();
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final file = _capturedFile;
    final busy = _submitting || _capturing;
    return PopScope<bool>(
      canPop: !busy,
      child: Scaffold(
        backgroundColor: const Color(0xff0c1221),
        body: _recorded != null
            ? AttendanceSuccess(
                title: _title,
                recorded: _recorded!,
                onClose: _finish,
              )
            : _initializing || _blockingError != null
            ? _status(context)
            : AttendanceView(
                title: _title,
                address: _address,
                accuracy: _position!.accuracy,
                distance: _distance,
                capturedAt: _capturedAt,
                busy: busy,
                onCapture: _capturePhoto,
                onSend: _uploadPhoto,
                onRetake: () {
                  setState(() {
                    _capturedFile = null;
                    _capturedAt = null;
                  });
                  _discard(file);
                },
                picture: file == null
                    ? _liveCamera(context)
                    : Image.file(file, fit: BoxFit.contain),
              ),
      ),
    );
  }

  Widget _liveCamera(BuildContext context) {
    final controller = _cameraController!;
    final size = controller.value.previewSize!;
    final portrait = MediaQuery.orientationOf(context) == Orientation.portrait;
    return FittedBox(
      fit: BoxFit.cover,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(
        width: portrait ? size.height : size.width,
        height: portrait ? size.width : size.height,
        child: CameraPreview(controller),
      ),
    );
  }

  Widget _status(BuildContext context) => OrbitSky(
    child: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_initializing)
                const CircularProgressIndicator(color: Colors.white)
              else
                const Icon(
                  Icons.location_off_outlined,
                  color: Colors.white,
                  size: 54,
                ),
              const SizedBox(height: 24),
              Text(
                _blockingError ?? 'Memeriksa lokasi dan kamera…',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 22),
              if (!_initializing)
                FilledButton.tonal(
                  onPressed: _prepareLocationAndCamera,
                  child: const Text('Coba lagi'),
                ),
              TextButton(
                onPressed: () => Navigator.maybePop(context),
                child: const Text(
                  'Kembali',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
