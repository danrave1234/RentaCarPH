import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'rentacar_logo.dart';

class CurvedCrimsonHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? actions, footer;
  final bool back, centerLogo, compact;
  final double? logoHeight;
  final int? maxTextLines;
  const CurvedCrimsonHeader(
    this.title, {
    super.key,
    this.subtitle,
    this.actions,
    this.footer,
    this.back = false,
    this.centerLogo = false,
    this.compact = false,
    this.logoHeight,
    this.maxTextLines,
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
          padding: EdgeInsets.fromLTRB(
            20,
            compact ? 4 : 16,
            20,
            compact ? 20 : 34,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (centerLogo)
                Stack(
                  alignment: Alignment.center,
                  children: [
                    Center(child: RentaCarLogo(height: logoHeight ?? 54)),
                    if (back)
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: BackButton(color: Colors.white),
                      ),
                    if (actions != null)
                      Align(alignment: Alignment.centerRight, child: actions!),
                  ],
                )
              else
                Row(
                  children: [
                    if (back) BackButton(color: Colors.white),
                    const Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: RentaCarLogo(),
                      ),
                    ),
                    ?actions,
                  ],
                ),
              SizedBox(height: compact ? 4 : 20),
              Text(
                title,
                maxLines: maxTextLines,
                overflow: maxTextLines == null ? null : TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 22 : 29,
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
                    maxLines: maxTextLines,
                    overflow: maxTextLines == null
                        ? null
                        : TextOverflow.ellipsis,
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

class HeaderScaffold extends StatelessWidget {
  final Widget header;
  final Widget body;
  const HeaderScaffold({super.key, required this.header, required this.body});
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        header,
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: body,
          ),
        ),
      ],
    ),
  );
}
