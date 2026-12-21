import 'package:absen_mobile/screens/attendance_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Foto perlu konfirmasi dan tidak bisa dikirim lagi saat unggah', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var sends = 0;
    var captures = 0;
    var retakes = 0;
    final stamp = DateTime.utc(2026, 12, 20, 22, 23, 45);
    Widget view({bool preview = false, bool busy = false}) => MaterialApp(
      home: Scaffold(
        body: AttendanceView(
          title: 'Check-In',
          address: 'Kantor cabang',
          accuracy: 5.3,
          distance: 32.1,
          capturedAt: preview ? stamp : null,
          picture: const ColoredBox(color: Colors.black),
          busy: busy,
          onCapture: () => captures++,
          onRetake: () => retakes++,
          onSend: () => sends++,
        ),
      ),
    );
    await tester.pumpWidget(view());
    await tester.tap(find.byIcon(Icons.camera_alt_rounded));
    expect(captures, 1);
    expect(sends, 0);
    await tester.pumpWidget(view(preview: true));
    expect(find.textContaining('05:23:45 WIB'), findsOneWidget);
    await tester.tap(find.byTooltip('Ambil ulang'));
    expect(retakes, 1);
    await tester.tap(find.text('Kirim Check-In'));
    await tester.pumpWidget(view(preview: true, busy: true));
    await tester.tap(find.text('Mengirim…'));
    expect(sends, 1);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AttendanceSuccess(
            title: 'Check-In',
            recorded: stamp.add(const Duration(seconds: 8)),
            onClose: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tercatat pukul 05:23:53 WIB'), findsOneWidget);
  });
}
