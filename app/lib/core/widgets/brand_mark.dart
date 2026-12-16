import 'package:material_ui/material_ui.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFFFF), Color(0xFFEAF7F0)],
        ),
        border: Border.all(
          color: const Color(0xFF0B7A4B).withValues(alpha: 0.10),
          width: size * 0.02,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0A6B45).withValues(alpha: 0.16),
            blurRadius: size * 0.16,
            offset: Offset(0, size * 0.05),
          ),
        ],
      ),
      child: CustomPaint(painter: _PlayMarkPainter()),
    );
  }
}

class _PlayMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final tri = Path()
      ..moveTo(w * 0.363, h * 0.336)
      ..lineTo(w * 0.637, h * 0.477)
      ..quadraticBezierTo(w * 0.680, h * 0.500, w * 0.637, h * 0.523)
      ..lineTo(w * 0.363, h * 0.664)
      ..quadraticBezierTo(w * 0.320, h * 0.688, w * 0.320, h * 0.643)
      ..lineTo(w * 0.320, h * 0.357)
      ..quadraticBezierTo(w * 0.320, h * 0.312, w * 0.363, h * 0.336)
      ..close();

    canvas.save();
    canvas.clipPath(tri);

    void facet(List<Offset> points, Color color) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final point in points.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      path.close();
      canvas.drawPath(path, Paint()..color = color);
    }

    final a = Offset(w * 0.320, h * 0.3125);
    final b = Offset(w * 0.680, h * 0.500);
    final c = Offset(w * 0.320, h * 0.6875);
    final m = Offset(w * 0.465, h * 0.500);
    final l = Offset(w * 0.320, h * 0.500);

    facet([a, m, l], const Color(0xFF34A853));
    facet([a, b, m], const Color(0xFF4285F4));
    facet([l, m, c], const Color(0xFFFBBC05));
    facet([m, b, c], const Color(0xFFEA4335));

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
