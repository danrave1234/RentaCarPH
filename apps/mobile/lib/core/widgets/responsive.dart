import 'package:material_ui/material_ui.dart';

class ResponsiveFrame extends StatelessWidget {
  static const double generalWidth = 840;
  static const double formWidth = 520;

  const ResponsiveFrame({
    super.key,
    this.maxWidth = generalWidth,
    required this.child,
  });

  final double maxWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: SizedBox(width: double.infinity, child: child),
    ),
  );
}
