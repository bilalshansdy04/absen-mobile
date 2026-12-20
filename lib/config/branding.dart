import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../services/api_service.dart';
import 'api_config.dart';

class Branding extends ChangeNotifier with WidgetsBindingObserver {
  Branding._();
  static final instance = Branding._();
  static const _storage = FlutterSecureStorage();
  static const _cacheKey = 'presensi_branding';

  String name = 'CN Presensi';
  Color primary = const Color(0xFF047857);
  Color background = const Color(0xFFF8FAFC);
  String? logoUrl;
  String? updatedAt;

  Future<void> initialize() async {
    WidgetsBinding.instance.addObserver(this);
    try {
      final cached = await _storage.read(key: _cacheKey);
      if (cached != null) _apply(jsonDecode(cached) as Map<String, dynamic>);
    } catch (_) {}
    await refresh().timeout(const Duration(seconds: 4), onTimeout: () {});
  }

  Future<void> refresh() async {
    try {
      final base = await ApiConfig.getBaseUrl();
      final response = await ApiService.httpClient.get(
        Uri.parse('$base/api/v1/branding'),
      );
      if (response.statusCode != 200) return;
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      _apply(data);
      try {
        await _storage.write(key: _cacheKey, value: jsonEncode(data));
      } catch (_) {}
    } catch (_) {}
  }

  void _apply(Map<String, dynamic> data) {
    final nextName = data['app_name']?.toString().trim() ?? '';
    final nextColor = data['primary_color']?.toString() ?? '';
    if (nextName.isNotEmpty) name = nextName;
    if (RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(nextColor)) {
      primary = Color(int.parse('FF${nextColor.substring(1)}', radix: 16));
    }
    final nextBackground = data['background_color']?.toString() ?? '';
    if (RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(nextBackground)) {
      background = Color(
        int.parse('FF${nextBackground.substring(1)}', radix: 16),
      );
    }
    logoUrl = data['logo_url']?.toString();
    updatedAt = data['updated_at']?.toString();
    notifyListeners();
  }

  Future<String?> getLogoUrl() async {
    if (logoUrl == null || logoUrl!.isEmpty) return null;
    final base = await ApiConfig.getBaseUrl();
    return '$base$logoUrl?v=${Uri.encodeQueryComponent(updatedAt ?? '')}';
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }
}

class BrandLogo extends StatelessWidget {
  final double size;
  const BrandLogo({super.key, this.size = 72});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Branding.instance,
      builder: (context, _) => FutureBuilder<String?>(
        future: Branding.instance.getLogoUrl(),
        builder: (context, snapshot) {
          final fallback = Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(size / 5),
            ),
            child: Icon(
              Icons.where_to_vote_rounded,
              size: size * 0.58,
              color: Branding.instance.primary,
            ),
          );
          final url = snapshot.data;
          if (url == null) {
            return ClipRRect(
              borderRadius: BorderRadius.circular(size / 5),
              child: fallback,
            );
          }
          return ClipRRect(
            borderRadius: BorderRadius.circular(size / 5),
            child: Image.network(
              url,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback,
            ),
          );
        },
      ),
    );
  }
}

class BrandName extends StatelessWidget {
  final TextStyle? style;
  final TextAlign? textAlign;
  const BrandName({super.key, this.style, this.textAlign});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Branding.instance,
    builder: (context, _) =>
        Text(Branding.instance.name, style: style, textAlign: textAlign),
  );
}
