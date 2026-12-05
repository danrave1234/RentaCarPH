import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class RentaCarLogo extends StatelessWidget {
  const RentaCarLogo({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'RentaCarPH',
    excludeSemantics: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(size: const Size(125, 18), painter: _CarRoof()),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'RentaCar',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontStyle: FontStyle.italic,
                fontSize: 24,
                height: 1,
              ),
            ),
            Container(
              margin: const EdgeInsets.only(left: 3),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                'PH',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                  color: crimson,
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _CarRoof extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final body = Path()
      ..moveTo(1, 17)
      ..quadraticBezierTo(9, 12, 27, 10)
      ..cubicTo(41, -1, 66, -2, 85, 8)
      ..quadraticBezierTo(109, 9, 123, 16)
      ..quadraticBezierTo(106, 12, 84, 11)
      ..cubicTo(65, 2, 45, 3, 29, 13)
      ..close();
    canvas.drawPath(body, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_CarRoof oldDelegate) => false;
}
