import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/categories.dart';

class BrandLogo extends StatelessWidget {
  final Color accent;
  final double size;
  final bool showWordmark;

  const BrandLogo({
    super.key,
    required this.accent,
    this.size = 34,
    this.showWordmark = false,
  });

  @override
  Widget build(BuildContext context) {
    final badge = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppPalette.onyxSurface,
        border: Border.all(
          color: AppPalette.electricIndigo,
          width: size > 40 ? 2.6 : 1.8,
        ),
        boxShadow: [
          BoxShadow(
            color: AppPalette.electricIndigo.withValues(alpha: 0.45),
            blurRadius: size > 40 ? 24 : 12,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: CustomPaint(
        painter: _IfMarkPainter(),
      ),
    );

    if (!showWordmark) return badge;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        badge,
        SizedBox(width: size * 0.28),
        RichText(
          text: TextSpan(
            style: GoogleFonts.nunito(
              fontSize: size * 0.52,
              fontWeight: FontWeight.w800,
              fontStyle: FontStyle.italic,
              letterSpacing: -0.3,
              height: 1.0,
            ),
            children: const [
              TextSpan(
                text: 'influence ',
                style: TextStyle(color: Colors.white),
              ),
              TextSpan(
                text: 'Feed',
                style: TextStyle(color: AppPalette.tropicalMint),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _IfMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final speedPaint = Paint()
      ..color = AppPalette.tropicalMint.withValues(alpha: 0.88)
      ..strokeWidth = w * 0.085
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
      Offset(w * 0.21, h * 0.41),
      Offset(w * 0.36, h * 0.41),
      speedPaint,
    );
    canvas.drawLine(
      Offset(w * 0.20, h * 0.54),
      Offset(w * 0.35, h * 0.54),
      speedPaint,
    );
    canvas.drawLine(
      Offset(w * 0.48, h * 0.42),
      Offset(w * 0.59, h * 0.27),
      speedPaint,
    );

    final letterPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = w * 0.115
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
      Offset(w * 0.39, h * 0.37),
      Offset(w * 0.405, h * 0.34),
      letterPaint,
    );
    canvas.drawLine(
      Offset(w * 0.305, h * 0.70),
      Offset(w * 0.365, h * 0.51),
      letterPaint,
    );

    canvas.drawLine(
      Offset(w * 0.43, h * 0.70),
      Offset(w * 0.515, h * 0.42),
      letterPaint,
    );
    canvas.drawLine(
      Offset(w * 0.515, h * 0.42),
      Offset(w * 0.73, h * 0.42),
      letterPaint,
    );
    canvas.drawLine(
      Offset(w * 0.475, h * 0.555),
      Offset(w * 0.635, h * 0.555),
      letterPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
