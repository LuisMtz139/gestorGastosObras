import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Fondo gris con ilustraciones lineales de obra/arquitectura
/// y el isotipo central 3D (edificio + compás), fiel al mockup de login.
class DoodleBackground extends StatelessWidget {
  const DoodleBackground({
    super.key,
    this.logoVerticalAlignment = 0.295,
  });

  /// Posición vertical relativa del isotipo central dentro del lienzo (0.0 a 1.0).
  final double logoVerticalAlignment;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.loginBackdrop,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final logoSize = (constraints.maxWidth * 0.24).clamp(84.0, 112.0);
          return Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(
                painter: _ConstructionDoodlePainter(
                  logoVerticalAlignment: logoVerticalAlignment,
                ),
                child: const SizedBox.expand(),
              ),
              Positioned(
                left: (constraints.maxWidth - logoSize) / 2,
                top: constraints.maxHeight * logoVerticalAlignment - logoSize / 2,
                child: Container(
                  width: logoSize,
                  height: logoSize,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(logoSize * 0.24),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x40000000),
                        blurRadius: 20,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.asset(
                    'assets/images/app_logo.png',
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ConstructionDoodlePainter extends CustomPainter {
  const _ConstructionDoodlePainter({
    required this.logoVerticalAlignment,
  });

  final double logoVerticalAlignment;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = AppColors.doodleStroke
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.65
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final thinStroke = Paint()
      ..color = AppColors.doodleStroke
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final w = size.width;
    final h = size.height;

    // --- Franja superior (zona barra de estado / cámara) ---
    _drawRuler(canvas, Offset(w * 0.14, h * 0.085), 30, -0.35, stroke, thinStroke);
    _drawPencil(canvas, Offset(w * 0.34, h * 0.075), 26, 0.55, stroke);
    _drawMiniBuilding(canvas, Offset(w * 0.60, h * 0.08), 26, stroke, thinStroke);
    _drawSparkles(canvas, Offset(w * 0.74, h * 0.095), thinStroke);
    _drawSpiralAccent(canvas, Offset(w * 0.89, h * 0.09), 14, stroke);

    // --- Franja media-alta ---
    _drawSun(canvas, Offset(w * 0.04, h * 0.19), 18, stroke);
    _drawBlueprint(canvas, Offset(w * 0.20, h * 0.155), 34, stroke, thinStroke);
    _drawSetSquare(canvas, Offset(w * 0.44, h * 0.14), 32, stroke, thinStroke);
    _drawHardHat(canvas, Offset(w * 0.68, h * 0.15), 34, stroke);
    _drawClipboard(canvas, Offset(w * 0.87, h * 0.18), 30, stroke, thinStroke);

    // --- Franja alrededor del cubo central (sin traslapar el logo) ---
    _drawUserBadge(canvas, Offset(w * 0.30, h * 0.22), 19, stroke);
    _drawClipboard(canvas, Offset(w * 0.68, h * 0.225), 26, stroke, thinStroke);
    _drawUserBadge(canvas, Offset(w * 0.02, h * 0.29), 20, stroke);
    _drawReceipt(
      canvas,
      Offset(w * 0.19, h * 0.29),
      28,
      stroke,
      thinStroke,
      withDollar: true,
    );
    _drawReceipt(
      canvas,
      Offset(w * 0.78, h * 0.29),
      26,
      stroke,
      thinStroke,
      withDollar: false,
    );
    _drawEditBox(canvas, Offset(w * 0.935, h * 0.255), 24, stroke);

    // --- Franja media-baja ---
    _drawCamera(canvas, Offset(w * 0.105, h * 0.375), 28, stroke);
    _drawSparkles(canvas, Offset(w * 0.27, h * 0.368), thinStroke);
    _drawCalculator(canvas, Offset(w * 0.35, h * 0.425), 26, stroke, thinStroke);
    _drawCompass(canvas, Offset(w * 0.70, h * 0.40), 26, stroke);
    _drawGrid(canvas, Offset(w * 0.89, h * 0.36), 28, stroke);

    // --- Franja inferior sobre el bottom sheet ---
    _drawFolder(canvas, Offset(w * 0.09, h * 0.465), 28, stroke, thinStroke);
    _drawHammer(canvas, Offset(w * 0.23, h * 0.49), 26, stroke);
    _drawMiniBuilding(canvas, Offset(w * 0.515, h * 0.45), 28, stroke, thinStroke);
    _drawCoinStack(canvas, Offset(w * 0.615, h * 0.495), 24, stroke, thinStroke);
    _drawRuler(canvas, Offset(w * 0.81, h * 0.475), 28, 0.42, stroke, thinStroke);
    _drawSun(canvas, Offset(w * 0.96, h * 0.46), 17, stroke);

    // --- Franja de remate (visible en pantallas altas) ---
    _drawBlueprint(canvas, Offset(w * 0.13, h * 0.545), 30, stroke, thinStroke);
    _drawSparkles(canvas, Offset(w * 0.31, h * 0.535), thinStroke);
    _drawHardHat(canvas, Offset(w * 0.44, h * 0.54), 30, stroke);
    _drawReceipt(
      canvas,
      Offset(w * 0.72, h * 0.54),
      26,
      stroke,
      thinStroke,
      withDollar: true,
    );
    _drawEditBox(canvas, Offset(w * 0.90, h * 0.545), 22, stroke);

    // El nuevo logo principal se renderiza como imagen en DoodleBackground.
  }

  void _drawBlueprint(
    Canvas canvas,
    Offset center,
    double size,
    Paint stroke,
    Paint thin,
  ) {
    final left = center.dx - size * 0.65;
    final top = center.dy - size * 0.45;
    final rollW = size * 0.28;
    final sheetW = size * 0.92;
    final sheetH = size * 0.78;

    final rollRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(left, top - size * 0.08, rollW, sheetH + size * 0.16),
      Radius.circular(rollW * 0.45),
    );
    canvas.drawRRect(rollRect, stroke);

    final sheetRect = Rect.fromLTWH(left + rollW, top, sheetW, sheetH);
    canvas.drawRect(sheetRect, stroke);

    final inner = sheetRect.deflate(size * 0.14);
    canvas.drawRect(inner, thin);
    canvas.drawLine(
      Offset(inner.center.dx, inner.top),
      Offset(inner.center.dx, inner.center.dy),
      thin,
    );
    canvas.drawLine(
      Offset(inner.left, inner.center.dy),
      Offset(inner.right - size * 0.12, inner.center.dy),
      thin,
    );
  }

  void _drawSetSquare(
    Canvas canvas,
    Offset center,
    double size,
    Paint stroke,
    Paint thin,
  ) {
    final p1 = Offset(center.dx - size * 0.45, center.dy - size * 0.55);
    final p2 = Offset(center.dx - size * 0.45, center.dy + size * 0.55);
    final p3 = Offset(center.dx + size * 0.55, center.dy + size * 0.55);

    final outer = Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p3.dx, p3.dy)
      ..close();
    canvas.drawPath(outer, stroke);

    final inner = Path()
      ..moveTo(p1.dx + size * 0.18, p1.dy + size * 0.34)
      ..lineTo(p2.dx + size * 0.18, p2.dy - size * 0.16)
      ..lineTo(p3.dx - size * 0.32, p3.dy - size * 0.16)
      ..close();
    canvas.drawPath(inner, thin);

    for (int i = 1; i <= 5; i++) {
      final y = p1.dy + (p2.dy - p1.dy) * (i / 6);
      canvas.drawLine(
        Offset(p1.dx, y),
        Offset(p1.dx + (i.isEven ? 5.5 : 3.5), y),
        thin,
      );
    }
  }

  void _drawHardHat(Canvas canvas, Offset center, double size, Paint stroke) {
    final domeRect = Rect.fromCenter(
      center: Offset(center.dx, center.dy + size * 0.08),
      width: size * 0.95,
      height: size * 0.85,
    );
    canvas.drawArc(domeRect, math.pi, math.pi, false, stroke);

    final brim = Path()
      ..moveTo(center.dx - size * 0.58, center.dy + size * 0.1)
      ..quadraticBezierTo(
        center.dx,
        center.dy + size * 0.24,
        center.dx + size * 0.58,
        center.dy + size * 0.1,
      )
      ..quadraticBezierTo(
        center.dx,
        center.dy + size * 0.36,
        center.dx - size * 0.58,
        center.dy + size * 0.1,
      );
    canvas.drawPath(brim, stroke);

    canvas.drawLine(
      Offset(center.dx - size * 0.08, center.dy - size * 0.34),
      Offset(center.dx - size * 0.12, center.dy + size * 0.06),
      stroke,
    );
    canvas.drawLine(
      Offset(center.dx + size * 0.08, center.dy - size * 0.34),
      Offset(center.dx + size * 0.12, center.dy + size * 0.06),
      stroke,
    );
  }

  void _drawClipboard(
    Canvas canvas,
    Offset center,
    double size,
    Paint stroke,
    Paint thin,
  ) {
    final board = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: center,
        width: size * 0.88,
        height: size * 1.12,
      ),
      const Radius.circular(3.5),
    );
    canvas.drawRRect(board, stroke);

    final clip = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy - size * 0.56),
        width: size * 0.42,
        height: size * 0.2,
      ),
      const Radius.circular(2.5),
    );
    canvas.drawRRect(clip, stroke);

    for (int i = 0; i < 3; i++) {
      final y = center.dy - size * 0.24 + i * size * 0.27;
      final boxRect = Rect.fromLTWH(center.dx - size * 0.28, y - 3, 6, 6);
      canvas.drawRect(boxRect, thin);
      canvas.drawLine(
        Offset(center.dx - size * 0.08, y),
        Offset(center.dx + size * 0.28, y),
        thin,
      );
    }
  }

  void _drawUserBadge(Canvas canvas, Offset center, double radius, Paint stroke) {
    canvas.drawCircle(center, radius, stroke);
    canvas.drawCircle(
      Offset(center.dx, center.dy - radius * 0.22),
      radius * 0.32,
      stroke,
    );
    final shoulders = Path()
      ..moveTo(center.dx - radius * 0.62, center.dy + radius * 0.72)
      ..quadraticBezierTo(
        center.dx,
        center.dy + radius * 0.18,
        center.dx + radius * 0.62,
        center.dy + radius * 0.72,
      );
    canvas.drawPath(shoulders, stroke);
  }

  void _drawReceipt(
    Canvas canvas,
    Offset center,
    double size,
    Paint stroke,
    Paint thin, {
    required bool withDollar,
  }) {
    final left = center.dx - size * 0.42;
    final right = center.dx + size * 0.42;
    final top = center.dy - size * 0.56;
    final bottom = center.dy + size * 0.52;

    final path = Path()
      ..moveTo(left, top)
      ..lineTo(right, top)
      ..lineTo(right, bottom);

    const teeth = 4;
    final step = (right - left) / teeth;
    for (int i = 0; i < teeth; i++) {
      final xMid = right - step * (i + 0.5);
      final xEnd = right - step * (i + 1);
      path
        ..lineTo(xMid, bottom - 4)
        ..lineTo(xEnd, bottom);
    }
    path.close();
    canvas.drawPath(path, stroke);

    for (int i = 0; i < 3; i++) {
      final y = top + size * (0.24 + i * 0.22);
      canvas.drawLine(
        Offset(left + 5, y),
        Offset(right - (withDollar && i == 2 ? 11 : 5), y),
        thin,
      );
    }

    if (withDollar) {
      final tp = TextPainter(
        text: const TextSpan(
          text: r'$',
          style: TextStyle(
            color: AppColors.doodleStroke,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(right - 10, bottom - 17));
    }
  }

  void _drawCamera(Canvas canvas, Offset center, double size, Paint stroke) {
    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: size * 1.15, height: size * 0.82),
      const Radius.circular(4),
    );
    canvas.drawRRect(body, stroke);

    final topBump = Rect.fromCenter(
      center: Offset(center.dx, center.dy - size * 0.48),
      width: size * 0.42,
      height: size * 0.16,
    );
    canvas.drawRect(topBump, stroke);

    canvas.drawCircle(center, size * 0.22, stroke);
    canvas.drawCircle(
      Offset(center.dx + size * 0.36, center.dy - size * 0.22),
      2,
      stroke,
    );
  }

  void _drawCompass(Canvas canvas, Offset center, double size, Paint stroke) {
    canvas.drawCircle(
      Offset(center.dx, center.dy - size * 0.52),
      size * 0.12,
      stroke,
    );
    canvas.drawLine(
      Offset(center.dx - size * 0.04, center.dy - size * 0.4),
      Offset(center.dx - size * 0.36, center.dy + size * 0.55),
      stroke,
    );
    canvas.drawLine(
      Offset(center.dx + size * 0.04, center.dy - size * 0.4),
      Offset(center.dx + size * 0.36, center.dy + size * 0.55),
      stroke,
    );
    final arcRect = Rect.fromCenter(
      center: Offset(center.dx, center.dy + size * 0.02),
      width: size * 0.58,
      height: size * 0.36,
    );
    canvas.drawArc(arcRect, 0.2, math.pi - 0.4, false, stroke);
  }

  void _drawGrid(Canvas canvas, Offset center, double size, Paint stroke) {
    final half = size * 0.52;
    const lines = 4;
    final step = (half * 2) / (lines - 1);
    for (int i = 0; i < lines; i++) {
      final offset = -half + i * step;
      canvas.drawLine(
        Offset(center.dx + offset, center.dy - half - 4),
        Offset(center.dx + offset, center.dy + half + 4),
        stroke,
      );
      canvas.drawLine(
        Offset(center.dx - half - 4, center.dy + offset),
        Offset(center.dx + half + 4, center.dy + offset),
        stroke,
      );
    }
  }

  void _drawEditBox(Canvas canvas, Offset center, double size, Paint stroke) {
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: size, height: size),
      const Radius.circular(4),
    );
    canvas.drawRRect(rect, stroke);
    canvas.drawLine(
      Offset(center.dx - size * 0.1, center.dy + size * 0.1),
      Offset(center.dx + size * 0.48, center.dy - size * 0.48),
      stroke,
    );
  }

  void _drawRuler(
    Canvas canvas,
    Offset center,
    double size,
    double angle,
    Paint stroke,
    Paint thin,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);

    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: size * 1.45, height: size * 0.42),
      const Radius.circular(2.5),
    );
    canvas.drawRRect(rect, stroke);

    for (int i = -3; i <= 3; i++) {
      final x = i * size * 0.18;
      final tickH = i.isEven ? size * 0.18 : size * 0.11;
      canvas.drawLine(
        Offset(x, -size * 0.21),
        Offset(x, -size * 0.21 + tickH),
        thin,
      );
    }

    canvas.restore();
  }

  void _drawCalculator(
    Canvas canvas,
    Offset center,
    double size,
    Paint stroke,
    Paint thin,
  ) {
    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: size * 0.9, height: size * 1.15),
      const Radius.circular(4),
    );
    canvas.drawRRect(body, stroke);

    final screen = Rect.fromCenter(
      center: Offset(center.dx, center.dy - size * 0.3),
      width: size * 0.62,
      height: size * 0.24,
    );
    canvas.drawRect(screen, thin);

    for (int r = 0; r < 2; r++) {
      for (int c = 0; c < 3; c++) {
        final bx = center.dx - size * 0.24 + c * size * 0.24;
        final by = center.dy + size * 0.06 + r * size * 0.25;
        canvas.drawCircle(Offset(bx, by), 2.1, thin);
      }
    }
  }

  void _drawHammer(Canvas canvas, Offset center, double size, Paint stroke) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-0.6);

    // Mango
    final handle = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(0, size * 0.16), width: size * 0.2, height: size * 0.95),
      const Radius.circular(3),
    );
    canvas.drawRRect(handle, stroke);

    // Cabeza de martillo
    final head = Path()
      ..moveTo(-size * 0.42, -size * 0.42)
      ..lineTo(size * 0.28, -size * 0.42)
      ..quadraticBezierTo(size * 0.48, -size * 0.42, size * 0.5, -size * 0.2)
      ..lineTo(size * 0.22, -size * 0.2)
      ..lineTo(-size * 0.42, -size * 0.2)
      ..close();
    canvas.drawPath(head, stroke);

    canvas.restore();
  }

  void _drawFolder(
    Canvas canvas,
    Offset center,
    double size,
    Paint stroke,
    Paint thin,
  ) {
    final left = center.dx - size * 0.55;
    final right = center.dx + size * 0.55;
    final top = center.dy - size * 0.36;
    final bottom = center.dy + size * 0.4;

    final path = Path()
      ..moveTo(left, bottom)
      ..lineTo(left, top - size * 0.12)
      ..lineTo(left + size * 0.42, top - size * 0.12)
      ..lineTo(left + size * 0.54, top)
      ..lineTo(right, top)
      ..lineTo(right, bottom)
      ..close();
    canvas.drawPath(path, stroke);

    canvas.drawLine(
      Offset(left + size * 0.14, center.dy + size * 0.06),
      Offset(right - size * 0.14, center.dy + size * 0.06),
      thin,
    );
  }

  void _drawCoinStack(
    Canvas canvas,
    Offset center,
    double size,
    Paint stroke,
    Paint thin,
  ) {
    final rx = size * 0.46;
    final ry = size * 0.18;
    for (int i = 0; i < 3; i++) {
      final y = center.dy - size * 0.22 + i * size * 0.24;
      final rect = Rect.fromCenter(center: Offset(center.dx, y), width: rx * 2, height: ry * 2);
      if (i == 0) {
        canvas.drawOval(rect, stroke);
      } else {
        canvas.drawArc(rect, 0, math.pi, false, stroke);
      }
    }
    canvas.drawLine(
      Offset(center.dx - rx, center.dy - size * 0.22),
      Offset(center.dx - rx, center.dy + size * 0.26),
      thin,
    );
    canvas.drawLine(
      Offset(center.dx + rx, center.dy - size * 0.22),
      Offset(center.dx + rx, center.dy + size * 0.26),
      thin,
    );
  }

  void _drawMiniBuilding(
    Canvas canvas,
    Offset center,
    double size,
    Paint stroke,
    Paint thin,
  ) {
    final left = center.dx - size * 0.45;
    final bottom = center.dy + size * 0.45;
    final mainRect = Rect.fromLTWH(left, center.dy - size * 0.48, size * 0.56, size * 0.93);
    final sideRect = Rect.fromLTWH(left + size * 0.56, center.dy - size * 0.16, size * 0.34, size * 0.61);

    canvas.drawRect(mainRect, stroke);
    canvas.drawRect(sideRect, stroke);

    for (int i = 0; i < 3; i++) {
      final wy = mainRect.top + size * (0.18 + i * 0.24);
      canvas.drawLine(
        Offset(mainRect.left + size * 0.12, wy),
        Offset(mainRect.right - size * 0.12, wy),
        thin,
      );
    }
    canvas.drawLine(
      Offset(left - size * 0.1, bottom),
      Offset(sideRect.right + size * 0.1, bottom),
      stroke,
    );
  }

  void _drawPencil(
    Canvas canvas,
    Offset center,
    double size,
    double angle,
    Paint stroke,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);

    final body = Rect.fromCenter(center: Offset.zero, width: size * 0.24, height: size * 0.95);
    canvas.drawRect(body, stroke);

    final tip = Path()
      ..moveTo(body.left, body.bottom)
      ..lineTo(0, body.bottom + size * 0.28)
      ..lineTo(body.right, body.bottom)
      ..close();
    canvas.drawPath(tip, stroke);

    canvas.restore();
  }

  void _drawSun(Canvas canvas, Offset center, double radius, Paint stroke) {
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.58),
      0,
      math.pi,
      false,
      stroke,
    );
    for (int i = 0; i < 5; i++) {
      final angle = 0.25 + i * (math.pi - 0.5) / 4;
      final start = Offset(
        center.dx + math.cos(angle) * radius * 0.85,
        center.dy + math.sin(angle) * radius * 0.85,
      );
      final end = Offset(
        center.dx + math.cos(angle) * radius * 1.18,
        center.dy + math.sin(angle) * radius * 1.18,
      );
      canvas.drawLine(start, end, stroke);
    }
  }

  void _drawSparkles(Canvas canvas, Offset center, Paint stroke) {
    void star(Offset c, double r) {
      canvas.drawLine(Offset(c.dx - r, c.dy), Offset(c.dx + r, c.dy), stroke);
      canvas.drawLine(Offset(c.dx, c.dy - r), Offset(c.dx, c.dy + r), stroke);
      canvas.drawLine(
        Offset(c.dx - r * 0.65, c.dy - r * 0.65),
        Offset(c.dx + r * 0.65, c.dy + r * 0.65),
        stroke,
      );
      canvas.drawLine(
        Offset(c.dx + r * 0.65, c.dy - r * 0.65),
        Offset(c.dx - r * 0.65, c.dy + r * 0.65),
        stroke,
      );
    }

    star(center, 5.5);
    star(Offset(center.dx + 16, center.dy - 10), 4.5);
  }

  void _drawSpiralAccent(
    Canvas canvas,
    Offset center,
    double r,
    Paint stroke,
  ) {
    final path = Path()
      ..moveTo(center.dx - r, center.dy + r * 0.6)
      ..cubicTo(
        center.dx - r * 0.2,
        center.dy - r * 1.1,
        center.dx + r * 1.1,
        center.dy - r * 0.6,
        center.dx + r * 0.2,
        center.dy + r * 0.4,
      )
      ..cubicTo(
        center.dx - r * 0.4,
        center.dy + r * 0.9,
        center.dx + r * 0.7,
        center.dy + r * 1.0,
        center.dx + r,
        center.dy + r * 0.2,
      );
    canvas.drawPath(path, stroke);
  }

  /// Isotipo 3D central: cubo isométrico con silueta de edificio y compás.
  void _drawCenterCubeLogo(Canvas canvas, Offset center, double size) {
    final strokePaint = Paint()
      ..color = AppColors.logoFill
      ..style = PaintingStyle.stroke
      ..strokeWidth = size * 0.065
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fillPaint = Paint()
      ..color = AppColors.logoFill
      ..style = PaintingStyle.fill;

    final half = size * 0.46;
    final depthX = size * 0.16;
    final depthY = size * 0.13;

    final frontRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(center.dx + depthX * 0.38, center.dy + depthY * 0.42),
        width: half * 1.75,
        height: half * 1.75,
      ),
      Radius.circular(size * 0.08),
    );

    final topLeftFront = Offset(frontRect.left + 4, frontRect.top + 1);
    final topRightFront = Offset(frontRect.right - 4, frontRect.top + 1);
    final bottomLeftFront = Offset(frontRect.left + 1, frontRect.bottom - 4);

    final topLeftBack = Offset(topLeftFront.dx - depthX, topLeftFront.dy - depthY);
    final topRightBack = Offset(topRightFront.dx - depthX, topRightFront.dy - depthY);
    final bottomLeftBack = Offset(bottomLeftFront.dx - depthX, bottomLeftFront.dy - depthY);

    final cubeDepthPath = Path()
      ..moveTo(bottomLeftFront.dx, bottomLeftFront.dy)
      ..lineTo(bottomLeftBack.dx, bottomLeftBack.dy)
      ..lineTo(topLeftBack.dx, topLeftBack.dy)
      ..lineTo(topRightBack.dx, topRightBack.dy)
      ..lineTo(topRightFront.dx, topRightFront.dy);

    canvas.drawPath(cubeDepthPath, strokePaint);
    canvas.drawLine(topLeftBack, topLeftFront, strokePaint);
    canvas.drawRRect(frontRect, strokePaint);

    final inner = frontRect.outerRect.deflate(size * 0.11);

    final bLeft = inner.left + inner.width * 0.04;
    final bBottom = inner.bottom - inner.height * 0.04;
    final bWidth = inner.width * 0.28;
    final bTop = inner.top + inner.height * 0.06;

    final tallBuilding = Path()
      ..moveTo(bLeft, bBottom)
      ..lineTo(bLeft, bTop + inner.height * 0.12)
      ..lineTo(bLeft + bWidth, bTop)
      ..lineTo(bLeft + bWidth, bBottom)
      ..close();
    canvas.drawPath(tallBuilding, fillPaint);

    final smallLeft = bLeft + bWidth + inner.width * 0.04;
    final smallW = inner.width * 0.17;
    final smallTop = inner.top + inner.height * 0.34;
    canvas.drawRect(
      Rect.fromLTRB(smallLeft, smallTop, smallLeft + smallW, bBottom),
      fillPaint,
    );

    final windowPaint = Paint()
      ..color = AppColors.loginBackdrop
      ..style = PaintingStyle.fill;

    for (int row = 0; row < 4; row++) {
      final wy = bTop + inner.height * (0.2 + row * 0.16);
      canvas.drawRect(
        Rect.fromLTWH(bLeft + bWidth * 0.2, wy, bWidth * 0.24, inner.height * 0.07),
        windowPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(bLeft + bWidth * 0.56, wy, bWidth * 0.24, inner.height * 0.07),
        windowPaint,
      );
    }

    final cTop = Offset(inner.left + inner.width * 0.74, inner.top + inner.height * 0.14);
    final compassStroke = Paint()
      ..color = AppColors.logoFill
      ..style = PaintingStyle.stroke
      ..strokeWidth = size * 0.042
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(cTop, size * 0.045, compassStroke);
    canvas.drawLine(
      Offset(cTop.dx - size * 0.02, cTop.dy + size * 0.05),
      Offset(inner.left + inner.width * 0.56, bBottom),
      compassStroke,
    );
    canvas.drawLine(
      Offset(cTop.dx + size * 0.02, cTop.dy + size * 0.05),
      Offset(inner.right - inner.width * 0.04, bBottom),
      compassStroke,
    );
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(cTop.dx, inner.center.dy + inner.height * 0.08),
        width: inner.width * 0.36,
        height: inner.height * 0.22,
      ),
      0.15,
      math.pi - 0.3,
      false,
      compassStroke,
    );
  }

  @override
  bool shouldRepaint(covariant _ConstructionDoodlePainter oldDelegate) {
    return oldDelegate.logoVerticalAlignment != logoVerticalAlignment;
  }
}
