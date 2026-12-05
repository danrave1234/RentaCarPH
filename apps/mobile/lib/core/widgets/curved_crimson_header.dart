import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'rentacar_logo.dart';

class CurvedCrimsonHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? actions, footer;
  final bool back;
  const CurvedCrimsonHeader(
    this.title, {
    super.key,
    this.subtitle,
    this.actions,
    this.footer,
    this.back = false,
  });
  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: _Wave(),
    child: Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff8b0000), red, brightRed],
          stops: [0, .65, 1],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (back) BackButton(color: Colors.white),
                  const RentaCarLogo(),
                  const Spacer(),
                  ?actions,
                ],
              ),
              const SizedBox(height: 24),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 29,
                  height: 1.16,
                  letterSpacing: -.9,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    subtitle!,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                  ),
                ),
              if (footer != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: footer!,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Wave extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => Path()
    ..lineTo(0, size.height - 19)
    ..quadraticBezierTo(
      size.width * .28,
      size.height + 6,
      size.width * .58,
      size.height - 6,
    )
    ..quadraticBezierTo(
      size.width * .88,
      size.height - 19,
      size.width,
      size.height - 9,
    )
    ..lineTo(size.width, 0)
    ..close();
  @override
  bool shouldReclip(_Wave oldClipper) => false;
}
