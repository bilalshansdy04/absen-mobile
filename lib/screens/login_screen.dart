import 'package:flutter/material.dart';

import '../orbit.dart';

import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../config/branding.dart';
import '../services/api_service.dart';
import 'change_password_screen.dart';
import 'home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _codeCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _button = GlobalKey();
  bool _success = false;
  bool _obscure = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _codeCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_loading) return;
    FocusScope.of(context).unfocus();
    if (_codeCtrl.text.trim().isEmpty || _passCtrl.text.isEmpty) {
      setState(
        () => _error = 'Username atau ID Karyawan dan kata sandi wajib diisi.',
      );
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ApiService.login(_codeCtrl.text, _passCtrl.text);
      final user = data['user'] as Map<String, dynamic>;
      if (!mounted) return;
      setState(() => _success = true);
      HapticFeedback.lightImpact();
      if (!MediaQuery.disableAnimationsOf(context)) {
        await Future<void>.delayed(const Duration(milliseconds: 380));
      }
      if (!mounted) return;
      final box = _button.currentContext?.findRenderObject() as RenderBox?;
      Navigator.of(context).pushReplacement(
        portal(
          context,
          user['is_first_login'] == true
              ? ChangePasswordScreen(user: user, isForced: true)
              : HomeScreen(user: user),
          origin: box?.localToGlobal(box.size.center(Offset.zero)),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
          _success = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduced = MediaQuery.disableAnimationsOf(context);
    final duration = Duration(milliseconds: reduced ? 0 : 800);
    return Scaffold(
      body: OrbitSky(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (_, bounds) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: bounds.maxHeight),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 28,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: TweenAnimationBuilder<double>(
                        duration: duration,
                        tween: Tween(begin: 0, end: 1),
                        curve: Curves.easeOutCubic,
                        builder: (_, t, form) => ClipRRect(
                          borderRadius: BorderRadius.circular(
                            40 + 160 * (1 - t),
                          ),
                          child: Align(
                            widthFactor: .21 + .79 * t,
                            heightFactor: .16 + .84 * t,
                            child: Container(
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surface,
                                borderRadius: BorderRadius.circular(36),
                              ),
                              padding: const EdgeInsets.fromLTRB(
                                26,
                                32,
                                26,
                                30,
                              ),
                              child: Transform.translate(
                                offset: Offset(0, 22 * (1 - t)),
                                child: Opacity(
                                  opacity: ((t - .4) / .6).clamp(0, 1),
                                  child: form,
                                ),
                              ),
                            ),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                const BrandLogo(size: 46),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: BrandName(
                                    style: theme.textTheme.titleLarge,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 34),
                            Text(
                              'Selamat datang',
                              style: theme.textTheme.headlineLarge,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Masuk untuk memulai hari kerja Anda.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 30),
                            _Enter(
                              delay: .32,
                              child: AutofillGroup(
                                child: Column(
                                  children: [
                                    TextField(
                                      controller: _codeCtrl,
                                      autofillHints: const [
                                        AutofillHints.username,
                                      ],
                                      textInputAction: TextInputAction.next,
                                      decoration: const InputDecoration(
                                        labelText: 'Username atau ID Karyawan',
                                        prefixIcon: Icon(Icons.badge_outlined),
                                      ),
                                    ),
                                    const SizedBox(height: 18),
                                    TextField(
                                      controller: _passCtrl,
                                      obscureText: _obscure,
                                      autofillHints: const [
                                        AutofillHints.password,
                                      ],
                                      onSubmitted: (_) => _login(),
                                      decoration: InputDecoration(
                                        labelText: 'Kata sandi',
                                        prefixIcon: const Icon(
                                          Icons.lock_outline_rounded,
                                        ),
                                        suffixIcon: IconButton(
                                          tooltip: _obscure
                                              ? 'Tampilkan kata sandi'
                                              : 'Sembunyikan kata sandi',
                                          onPressed: () => setState(
                                            () => _obscure = !_obscure,
                                          ),
                                          icon: Icon(
                                            _obscure
                                                ? Icons.visibility_outlined
                                                : Icons.visibility_off_outlined,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (_error != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: TweenAnimationBuilder<double>(
                                  key: ValueKey(_error),
                                  duration: Duration(
                                    milliseconds: reduced ? 0 : 350,
                                  ),
                                  tween: Tween(begin: 0, end: 1),
                                  builder: (_, v, child) => Transform.translate(
                                    offset: Offset(
                                      math.sin(v * math.pi * 6) * 6 * (1 - v),
                                      0,
                                    ),
                                    child: child,
                                  ),
                                  child: Text(
                                    _error!,
                                    style: TextStyle(
                                      color: theme.colorScheme.error,
                                    ),
                                  ),
                                ),
                              ),
                            const SizedBox(height: 26),
                            LayoutBuilder(
                              builder: (_, b) => Center(
                                child: AnimatedContainer(
                                  key: _button,
                                  duration: Duration(
                                    milliseconds: reduced ? 0 : 270,
                                  ),
                                  curve: Curves.easeInOutCubic,
                                  width: _loading ? 56 : b.maxWidth,
                                  height: 56,
                                  child: FilledButton(
                                    style: FilledButton.styleFrom(
                                      shape: const StadiumBorder(),
                                      padding: EdgeInsets.zero,
                                    ),
                                    onPressed: _login,
                                    child: _success
                                        ? const Icon(Icons.check_rounded)
                                        : _loading
                                        ? const SizedBox.square(
                                            dimension: 22,
                                            child: CircularProgressIndicator(
                                              color: Colors.white,
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Text('Masuk'),
                                              SizedBox(width: 10),
                                              Icon(
                                                Icons.arrow_forward_rounded,
                                                size: 20,
                                              ),
                                            ],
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
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Enter extends StatelessWidget {
  const _Enter({required this.delay, required this.child});
  final double delay;
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    duration: Duration(
      milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 920,
    ),
    tween: Tween(begin: 0, end: 1),
    curve: Interval(delay, 1, curve: Curves.easeOutCubic),
    child: child,
    builder: (_, v, form) => Opacity(
      opacity: v,
      child: Transform.translate(offset: Offset(0, 32 * (1 - v)), child: form),
    ),
  );
}
