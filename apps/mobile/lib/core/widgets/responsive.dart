import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

const inset = EdgeInsets.fromLTRB(18, 14, 18, 26);

class ResponsiveContentWidth extends InheritedWidget {
  const ResponsiveContentWidth({
    super.key,
    required this.availableWidth,
    required this.maxWidth,
    required super.child,
  });

  final double availableWidth;
  final double maxWidth;

  @override
  bool updateShouldNotify(ResponsiveContentWidth oldWidget) =>
      availableWidth != oldWidget.availableWidth ||
      maxWidth != oldWidget.maxWidth;
}

/// Centers the content inside the scroll viewport using the scaffold's width.
EdgeInsets responsivePadding(BuildContext context, {EdgeInsets base = inset}) {
  final width = context
      .dependOnInheritedWidgetOfExactType<ResponsiveContentWidth>();
  if (width == null) return base;
  final gutter = math.max(0.0, (width.availableWidth - width.maxWidth) / 2);
  return base + EdgeInsets.symmetric(horizontal: gutter);
}

class ResponsiveListView extends StatelessWidget {
  const ResponsiveListView({super.key, required this.children, this.physics});

  final List<Widget> children;
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) => ListView(
    physics: physics,
    padding: responsivePadding(context),
    children: children,
  );
}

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
