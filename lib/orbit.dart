import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'config/branding.dart';

class OrbitSky extends StatelessWidget {
  final Widget child;
  const OrbitSky({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    final p = Branding.instance.primary;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(p, const Color(0xff728aff), .45)!,
            p,
            Color.lerp(p, const Color(0xff060c24), .76)!,
          ],
        ),
      ),
      child: CustomPaint(painter: _Rings(), child: child),
    );
  }
}

class _Rings extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final center = Offset(s.width * .76, s.height * .23);
    for (int i = 0; i < 6; i++) {
      final radius = s.width * (.23 + .14 * i);
      c.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = Colors.white.withValues(alpha: .14),
      );
      final a = i * 2.3;
      c.drawCircle(
        center + Offset(math.cos(a), math.sin(a)) * radius,
        i.isEven ? 4 : 2,
        Paint()..color = Colors.white54,
      );
    }
  }

  @override
  bool shouldRepaint(_Rings old) => false;
}

Route<void> portal(BuildContext context, Widget destination, {Offset? origin}) {
  final reduced = MediaQuery.disableAnimationsOf(context);
  return PageRouteBuilder<void>(
    transitionDuration: Duration(milliseconds: reduced ? 0 : 650),
    pageBuilder: (_, _, _) => destination,
    transitionsBuilder: (_, a, _, child) => ClipPath(
      clipper: _Reveal(origin, Curves.easeInOutCubic.transform(a.value)),
      child: child,
    ),
  );
}

class _Reveal extends CustomClipper<Path> {
  final Offset? origin;
  final double t;
  _Reveal(this.origin, this.t);
  @override
  Path getClip(Size size) => Path()
    ..addOval(
      Rect.fromCircle(
        center: origin ?? size.center(Offset.zero),
        radius: 32 + size.longestSide * 1.5 * t,
      ),
    );
  @override
  bool shouldReclip(_Reveal old) => old.t != t || old.origin != origin;
}
