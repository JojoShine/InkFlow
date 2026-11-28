import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Run with: flutter test tool/generate_app_icons.dart
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('render the balanced If monogram as desktop app icons', () async {
    const candidates = [
      '/System/Library/Fonts/Supplemental/Georgia Bold Italic.ttf',
      '/System/Library/Fonts/Supplemental/Times New Roman Bold Italic.ttf',
      '/System/Library/Fonts/NewYorkItalic.ttf',
    ];
    final fontPath = candidates.firstWhere(
      (path) => File(path).existsSync(),
      orElse: () =>
          throw StateError('No serif bold italic font found for icon rendering'),
    );
    final fontBytes = await File(fontPath).readAsBytes();
    final font = FontLoader('InkBrandSerif')
      ..addFont(Future.value(ByteData.sublistView(fontBytes)));
    await font.load();

    final pngs = <int, Uint8List>{};
    for (final size in [16, 32, 48, 64, 128, 256, 512, 1024]) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..scale(size / 1024);

      const bounds = Rect.fromLTWH(80, 80, 864, 864);
      final squircle = RRect.fromRectAndRadius(
        bounds,
        const Radius.circular(194),
      );

      // Clean Apple luminous white-paper gradient surface.
      canvas.drawRRect(
        squircle,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xffffffff), Color(0xfff4f4f6)],
          ).createShader(bounds),
      );

      // Subtle hairline inner rim for crisp separation on light and dark docks.
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          bounds.deflate(2),
          const Radius.circular(192),
        ),
        Paint()
          ..color = const Color(0xff1d1d1f).withValues(alpha: .12)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      );

      // Fuller, wider editorial serif "If" monogram in pure ink black.
      final monogram = TextPainter(
        text: const TextSpan(
          text: 'If',
          style: TextStyle(
            fontFamily: 'InkBrandSerif',
            fontSize: 410,
            fontWeight: FontWeight.w700,
            fontStyle: FontStyle.italic,
            letterSpacing: 16,
            height: 1.0,
            color: Color(0xff1d1d1f),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      // Optical horizontal centering including the right ink dot.
      const dotRadius = 31.0;
      const dotGap = 32.0;
      const scaleX = 1.08;
      final scaledTextWidth = monogram.width * scaleX;
      final visualWidth = scaledTextWidth + dotGap + dotRadius * 2;
      final left = (1024 - visualWidth) / 2 - 14;
      final top = (1024 - monogram.height) / 2 - 18;

      canvas.save();
      canvas.translate(left, top);
      canvas.scale(scaleX, 0.94);
      monogram.paint(canvas, Offset.zero);
      canvas.restore();

      // Refined ink-black dot accent aligned near the baseline right of "f".
      final dotCenter = Offset(
        left + scaledTextWidth + dotGap + dotRadius - 8,
        top + monogram.height * .66,
      );
      canvas.drawCircle(
        dotCenter,
        dotRadius,
        Paint()..color = const Color(0xff3a3a3c),
      );

      // Clean horizontal flowing ink stroke underneath to ground the wide stance.
      final flowPath = Path()
        ..moveTo(244, 742)
        ..cubicTo(395, 764, 590, 718, 780, 738);
      canvas.drawPath(
        flowPath,
        Paint()
          ..shader = const LinearGradient(
            colors: [
              Color(0x001d1d1f),
              Color(0x881d1d1f),
              Color(0xb03a3a3c),
              Color(0x003a3a3c),
            ],
            stops: [0.0, 0.24, 0.78, 1.0],
          ).createShader(const Rect.fromLTWH(244, 716, 536, 52))
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 14,
      );

      final picture = recorder.endRecording();
      final image = await picture.toImage(size, size);
      pngs[size] = (await image.toByteData(
        format: ui.ImageByteFormat.png,
      ))!.buffer.asUint8List();
      if (size != 48) {
        await File(
          'macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_$size.png',
        ).writeAsBytes(pngs[size]!);
      }
      monogram.dispose();
      image.dispose();
      picture.dispose();
    }

    final sizes = [16, 32, 48, 64, 128, 256];
    final header = ByteData(6 + sizes.length * 16)
      ..setUint16(2, 1, Endian.little)
      ..setUint16(4, sizes.length, Endian.little);
    var offset = header.lengthInBytes;
    for (var i = 0; i < sizes.length; i++) {
      final size = sizes[i];
      final at = 6 + i * 16;
      header
        ..setUint8(at, size == 256 ? 0 : size)
        ..setUint8(at + 1, size == 256 ? 0 : size)
        ..setUint16(at + 4, 1, Endian.little)
        ..setUint16(at + 6, 32, Endian.little)
        ..setUint32(at + 8, pngs[size]!.length, Endian.little)
        ..setUint32(at + 12, offset, Endian.little);
      offset += pngs[size]!.length;
    }
    await File('windows/runner/resources/app_icon.ico').writeAsBytes([
      ...header.buffer.asUint8List(),
      for (final size in sizes) ...pngs[size]!,
    ]);
  });
}
