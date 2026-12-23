// Generează iconițele aplicației din logo-ul PulsUp.
//   flutter test tool/render_icons_test.dart
//   python3 tool/make_icons.py
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarcini/widgets/pulsup_logo.dart';

Future<void> _render(String path, int px, CustomPainter painter) async {
  final rec = ui.PictureRecorder();
  painter.paint(Canvas(rec), Size(px.toDouble(), px.toDouble()));
  final img = await rec.endRecording().toImage(px, px);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(data!.buffer.asUint8List());
}

class _Background extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) => PulsUpLogoPainter.paintBackground(
    canvas,
    Offset.zero & size,
    rounded: false,
  );

  @override
  bool shouldRepaint(_) => false;
}

void main() {
  test('render icons', () async {
    const out = 'tool/icons';
    await _render(
      '$out/pulsup_square.png',
      1024,
      const PulsUpLogoPainter(background: LogoBackground.square),
    );
    await _render(
      '$out/pulsup_rounded.png',
      1024,
      const PulsUpLogoPainter(background: LogoBackground.rounded),
    );
    // Android adaptiv: pulsul în zona sigură (66 din 108 dp).
    await _render(
      '$out/pulsup_foreground.png',
      1024,
      const PulsUpLogoPainter(background: LogoBackground.none, scale: 0.66),
    );
    await _render('$out/pulsup_background.png', 1024, _Background());
  });
}
