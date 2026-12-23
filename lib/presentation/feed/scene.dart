import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Paisagens desenhadas para o fundo da Palavra. O desenho fica embaixo,
/// longe do texto, e muda de cartão para cartão.
enum Scene { dawn, night, sea, field, rays }

extension SceneColors on Scene {
  List<Color> get colors => switch (this) {
        Scene.dawn => const [
            Color(0xFF14183A), Color(0xFF3D315C), Color(0xFF8E5663), //
            Color(0xFFC98A5C),
          ],
        Scene.night => const [
            Color(0xFF070C1C), Color(0xFF111B3A), Color(0xFF24305C), //
            Color(0xFF3B3F70),
          ],
        Scene.sea => const [
            Color(0xFF08161F), Color(0xFF0F2C39), Color(0xFF1D4C59), //
            Color(0xFF4A8084),
          ],
        Scene.field => const [
            Color(0xFF0B1B1A), Color(0xFF14332D), Color(0xFF2B5642), //
            Color(0xFF8A9A5B),
          ],
        Scene.rays => const [
            Color(0xFF17100C), Color(0xFF38241A), Color(0xFF6B4527), //
            Color(0xFFA9793F),
          ],
      };
}

class ScenePainter extends CustomPainter {
  final Scene scene;
  final int seed;
  const ScenePainter(this.scene, this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(seed);
    final w = size.width, h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: scene.colors,
          stops: const [0, .42, .78, 1],
        ).createShader(Offset.zero & size),
    );

    void glow(Offset c, double r, Color color) => canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(colors: [color, color.withOpacity(0)])
              .createShader(Rect.fromCircle(center: c, radius: r)));

    void stars(int count, double until) {
      for (var i = 0; i < count; i++) {
        canvas.drawCircle(
          Offset(rnd.nextDouble() * w, rnd.nextDouble() * h * until),
          .6 + rnd.nextDouble() * 1.1,
          Paint()..color = Colors.white.withOpacity(.15 + rnd.nextDouble() * .4),
        );
      }
    }

    void hill(double base, double height, Color color) {
      final a = rnd.nextDouble() * math.pi * 2;
      final f = 1.1 + rnd.nextDouble() * .9;
      final path = Path()..moveTo(0, h);
      for (var x = 0.0; x <= w + 8; x += 8) {
        final t = x / w * math.pi * f + a;
        path.lineTo(
            x, h * base - (math.sin(t) + .35 * math.sin(t * 2.3)) * h * height);
      }
      canvas.drawPath(
          path
            ..lineTo(w, h)
            ..close(),
          Paint()..color = color);
    }

    switch (scene) {
      case Scene.dawn:
        stars(24, .24);
        glow(Offset(w * (.3 + rnd.nextDouble() * .4), h * .86), w * .75,
            const Color(0x88FFD9A0));
        hill(.86, .022, const Color(0x99402E4E));
        hill(.915, .02, const Color(0xCC271F3B));
        hill(.965, .014, const Color(0xFF15142A));
      case Scene.night:
        stars(60, .34);
        final moon = Offset(w * (.72 + rnd.nextDouble() * .12), h * .13);
        glow(moon, w * .34, const Color(0x44DCE6FF));
        canvas.drawCircle(moon, w * .045, Paint()..color = const Color(0xFFE9EDFA));
        hill(.9, .026, const Color(0xCC141B38));
        hill(.955, .018, const Color(0xFF0B1024));
      case Scene.sea:
        glow(Offset(w * .5, h * .8), w * .8, const Color(0x55CDEBE4));
        for (var i = 0; i < 5; i++) {
          hill(.84 + i * .036, .007,
              Color.lerp(const Color(0x553C7C82), const Color(0xEE0A2430), i / 4)!);
        }
      case Scene.field:
        glow(Offset(w * (.2 + rnd.nextDouble() * .6), h * .85), w * .7,
            const Color(0x66F3E2A0));
        hill(.89, .02, const Color(0xAA2A4B36));
        hill(.94, .014, const Color(0xFF12291F));
        final stem = Paint()
          ..color = const Color(0x990C1D16)
          ..strokeWidth = 1.6
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round;
        for (var i = 0; i < 26; i++) {
          final x = rnd.nextDouble() * w;
          final tall = h * (.004 + rnd.nextDouble() * .02);
          final lean = (rnd.nextDouble() - .5) * 16;
          final top = Offset(x + lean, h * .97 - tall);
          canvas.drawPath(
              Path()
                ..moveTo(x, h)
                ..quadraticBezierTo(x, h - tall * .7, top.dx, top.dy),
              stem);
          canvas.drawOval(
              Rect.fromCenter(center: top, width: 3.4, height: 9),
              Paint()..color = const Color(0x990C1D16));
        }
      case Scene.rays:
        final source = Offset(w * (.15 + rnd.nextDouble() * .7), -h * .05);
        for (var i = 0; i < 7; i++) {
          final x = w * (-.3 + i * .27);
          canvas.drawPath(
            Path()
              ..moveTo(source.dx, source.dy)
              ..lineTo(x, h)
              ..lineTo(x + w * .11, h)
              ..close(),
            Paint()..color = const Color(0xFFFFE3AE).withOpacity(.035),
          );
        }
        glow(source, w * .9, const Color(0x55FFE3AE));
        hill(.94, .016, const Color(0xCC21140D));
    }
  }

  @override
  bool shouldRepaint(ScenePainter old) =>
      old.scene != scene || old.seed != seed;
}
