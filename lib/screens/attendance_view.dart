import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../orbit.dart';

class AttendanceView extends StatelessWidget {
  final String title, address;
  final double accuracy;
  final double? distance;
  final DateTime? capturedAt;
  final Widget picture;
  final bool busy;
  final VoidCallback onCapture, onRetake, onSend;
  const AttendanceView({
    super.key,
    required this.title,
    required this.address,
    required this.accuracy,
    this.distance,
    this.capturedAt,
    required this.picture,
    required this.busy,
    required this.onCapture,
    required this.onRetake,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    final preview = capturedAt != null;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final scheme = Theme.of(context).colorScheme;

    final controls = Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: .97),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                Icons.my_location_rounded,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'GPS ±${accuracy.ceil()} m${distance == null ? '' : '   •   ${distance!.ceil()} m dari lokasi kerja'}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              address,
              style: Theme.of(context).textTheme.bodySmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: 15),
          if (preview)
            Row(
              children: [
                IconButton.outlined(
                  tooltip: 'Ambil ulang',
                  onPressed: busy ? null : onRetake,
                  icon: const Icon(Icons.refresh_rounded),
                  constraints: const BoxConstraints.tightFor(
                    width: 54,
                    height: 54,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(0, 54),
                    ),
                    onPressed: busy ? null : onSend,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(busy ? 'Mengirim…' : 'Kirim $title'),
                    ),
                  ),
                ),
              ],
            )
          else
            Center(
              child: Semantics(
                button: true,
                label: 'Ambil foto',
                child: AnimatedScale(
                  scale: busy ? 0.87 : 1,
                  duration: Duration(milliseconds: reduced ? 0 : 160),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: scheme.onSurface, width: 2),
                    ),
                    child: IconButton.filled(
                      tooltip: 'Ambil foto',
                      onPressed: busy ? null : onCapture,
                      icon: busy
                          ? const _Progress()
                          : const Icon(Icons.camera_alt_rounded, size: 29),
                      constraints: const BoxConstraints.tightFor(
                        width: 62,
                        height: 62,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, bounds) {
        final landscape = bounds.maxWidth > bounds.maxHeight;
        return Stack(
          fit: StackFit.expand,
          children: [
            if (!preview) picture,
            if (!preview)
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xaa020819),
                      Colors.transparent,
                      Color(0x90020819),
                    ],
                  ),
                ),
              ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Flex(
                  direction: landscape ? Axis.horizontal : Axis.vertical,
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          Row(
                            children: [
                              IconButton.filled(
                                tooltip: 'Kembali',
                                style: IconButton.styleFrom(
                                  backgroundColor: Colors.black45,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: busy
                                    ? null
                                    : () => Navigator.maybePop(context),
                                icon: const Icon(Icons.arrow_back_rounded),
                              ),
                              Expanded(
                                child: Text(
                                  preview ? 'Periksa foto' : title,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 48),
                            ],
                          ),
                          Expanded(
                            child: preview
                                ? picture
                                : TweenAnimationBuilder<double>(
                                    tween: Tween(begin: 0, end: 1),
                                    curve: Curves.easeOutCubic,
                                    duration: Duration(
                                      milliseconds: reduced ? 0 : 700,
                                    ),
                                    builder: (_, v, _) => CustomPaint(
                                      size: Size.infinite,
                                      painter: _Guide(v),
                                    ),
                                  ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 15,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Text(
                              preview
                                  ? 'Foto diambil pukul ${wibTime(capturedAt!)}'
                                  : 'Posisikan wajah di dalam oval',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                      ),
                    ),
                    ConstrainedBox(
                      constraints: landscape
                          ? BoxConstraints(maxWidth: bounds.maxWidth * .43)
                          : BoxConstraints(maxHeight: bounds.maxHeight * .43),
                      child: SingleChildScrollView(child: controls),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

String wibTime(DateTime time) =>
    '${DateFormat('HH:mm:ss').format(time.toUtc().add(const Duration(hours: 7)))} WIB';

class _Progress extends StatelessWidget {
  const _Progress();
  @override
  Widget build(BuildContext context) => const SizedBox.square(
    dimension: 20,
    child: CircularProgressIndicator(strokeWidth: 2),
  );
}

class _Guide extends CustomPainter {
  final double progress;
  _Guide(this.progress);
  @override
  void paint(Canvas canvas, Size s) {
    final w = math.min(s.width * .80, s.height * .72);
    final oval = Rect.fromCenter(
      center: s.center(Offset.zero),
      width: w,
      height: w * 1.29,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = Colors.white54
      ..strokeWidth = 1.5;
    canvas.drawOval(oval.inflate(7), paint);
    paint
      ..color = Colors.white
      ..strokeWidth = 3;
    for (int i = 0; i < 4; i++) {
      canvas.drawArc(
        oval,
        math.pi * (.08 + i * .5),
        math.pi * .34 * progress,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Guide old) => old.progress != progress;
}

class AttendanceSuccess extends StatelessWidget {
  final String title;
  final DateTime recorded;
  final VoidCallback onClose;
  const AttendanceSuccess({
    super.key,
    required this.title,
    required this.recorded,
    required this.onClose,
  });
  @override
  Widget build(BuildContext context) => OrbitSky(
    child: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TweenAnimationBuilder<double>(
                duration: Duration(
                  milliseconds: MediaQuery.disableAnimationsOf(context)
                      ? 0
                      : 680,
                ),
                curve: Curves.easeOutBack,
                tween: Tween(begin: 0, end: 1),
                builder: (_, v, child) =>
                    Transform.scale(scale: v, child: child),
                child: CircleAvatar(
                  radius: 53,
                  backgroundColor: Colors.white,
                  child: Icon(
                    Icons.check_rounded,
                    size: 66,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(height: 32),
              Text(
                '$title berhasil',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Tercatat pukul ${wibTime(recorded)}',
                style: const TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 32),
              FilledButton.tonal(
                onPressed: onClose,
                child: const Text('Kembali ke beranda'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
