import 'dart:async';
import 'dart:io';

import 'package:workmanager/workmanager.dart';

import 'services/offline_queue.dart';

import 'orbit.dart';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'config/branding.dart';
import 'config/app_theme.dart';
import 'screens/change_password_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'services/api_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);
  unawaited(Branding.instance.initialize());
  if (Platform.isAndroid) {
    try {
      await Workmanager().initialize(attendanceWorker);
    } catch (_) {
      debugPrint('Sinkronisasi latar belakang tidak tersedia.');
    }
  }
  runApp(const PresensiApp());
}

class PresensiApp extends StatelessWidget {
  const PresensiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Branding.instance,
      builder: (context, _) => MaterialApp(
        title: Branding.instance.name,
        debugShowCheckedModeBanner: false,
        initialRoute: '/',
        theme: AppTheme.light(),
        darkTheme: AppTheme.light(dark: true),
        home: const _BootstrapScreen(),
      ),
    );
  }
}

class _BootstrapScreen extends StatefulWidget {
  const _BootstrapScreen();

  @override
  State<_BootstrapScreen> createState() => _BootstrapScreenState();
}

class _BootstrapScreenState extends State<_BootstrapScreen> {
  Future<void> _checkSession() async {
    if (kDebugMode &&
        WidgetsBinding.instance.platformDispatcher.defaultRouteName ==
            '/preview-login') {
      _goTo(const LoginScreen());
      return;
    }
    final token = await ApiService.getToken();
    if (token == null) {
      _goTo(const LoginScreen());
      return;
    }

    try {
      final data = await ApiService.getMe().timeout(const Duration(seconds: 6));
      final user = data['user'] as Map<String, dynamic>;
      if (user['is_first_login'] == true) {
        _goTo(ChangePasswordScreen(user: user, isForced: true));
      } else {
        _goTo(HomeScreen(user: user));
      }
    } on ApiException catch (e) {
      if (e.statusCode == 401) await ApiService.clearToken();
      if ((e.statusCode ?? 0) >= 500) {
        await _offline();
        return;
      }
      _goTo(const LoginScreen());
    } catch (_) {
      await _offline();
    }
  }

  Future<void> _offline() async {
    try {
      final q = await OfflineQueue.current();
      final data = await q?.cached();
      if (data != null) {
        _goTo(HomeScreen(user: data['user']));
        return;
      }
    } catch (_) {}
    _goTo(const LoginScreen());
  }

  void _goTo(Widget screen) {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      screen is LoginScreen
          ? PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => screen,
              transitionDuration: Duration.zero,
            )
          : portal(context, screen),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: OrbitSky(
      child: Center(
        child: TweenAnimationBuilder<double>(
          onEnd: _checkSession,
          duration: Duration(
            milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 900,
          ),
          tween: Tween(begin: 0, end: 1),
          builder: (_, t, child) => Transform.translate(
            offset: Offset(0, -170 * (1 - Curves.bounceOut.transform(t))),
            child: Transform.scale(scale: .55 + .45 * t, child: child),
          ),
          child: const ClipOval(child: BrandLogo(size: 82)),
        ),
      ),
    ),
  );
}
