import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'rentacar_logo.dart';
import 'responsive.dart';

const _duration = Duration(milliseconds: 180);
const _curve = Curves.easeOutCubic;

class HeaderCollapseScope extends InheritedWidget {
  const HeaderCollapseScope({
    super.key,
    required this.collapsed,
    required super.child,
  });

  final bool collapsed;

  static bool? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<HeaderCollapseScope>()
      ?.collapsed;

  @override
  bool updateShouldNotify(HeaderCollapseScope oldWidget) =>
      collapsed != oldWidget.collapsed;
}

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
  Widget build(BuildContext context) {
    final scopeCollapsed =
        (HeaderCollapseScope.maybeOf(context) ?? false) ||
        MediaQuery.sizeOf(context).height < 520;
    final isCollapsed = compact || scopeCollapsed;
    final logo = TweenAnimationBuilder<double>(
      tween: Tween(end: isCollapsed ? 24 : logoHeight ?? 32),
      duration: _duration,
      curve: _curve,
      builder: (_, height, _) => RentaCarLogo(height: height),
    );
    return ClipPath(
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
          child: AnimatedContainer(
            duration: _duration,
            curve: _curve,
            padding: EdgeInsets.fromLTRB(
              20,
              isCollapsed ? 2 : 8,
              20,
              isCollapsed ? 14 : 24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (centerLogo)
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Center(child: logo),
                      if (back)
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: BackButton(color: Colors.white),
                        ),
                      if (actions != null)
                        Align(
                          alignment: Alignment.centerRight,
                          child: actions!,
                        ),
                    ],
                  )
                else
                  Row(
                    children: [
                      if (back) BackButton(color: Colors.white),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: logo,
                        ),
                      ),
                      ?actions,
                    ],
                  ),
                AnimatedContainer(
                  duration: _duration,
                  curve: _curve,
                  height: isCollapsed ? 2 : 10,
                ),
                AnimatedDefaultTextStyle(
                  duration: _duration,
                  curve: _curve,
                  style: DefaultTextStyle.of(context).style.copyWith(
                    fontSize: isCollapsed ? 19 : 26,
                    height: 1.16,
                    letterSpacing: -.9,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                  child: Text(
                    title,
                    maxLines: maxTextLines,
                    overflow: maxTextLines == null
                        ? null
                        : TextOverflow.ellipsis,
                  ),
                ),
                if (subtitle != null)
                  ClipRect(
                    child: AnimatedAlign(
                      alignment: Alignment.topLeft,
                      heightFactor: scopeCollapsed ? 0 : 1,
                      duration: _duration,
                      curve: _curve,
                      child: AnimatedOpacity(
                        opacity: scopeCollapsed ? 0 : 1,
                        duration: _duration,
                        curve: _curve,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            subtitle!,
                            maxLines: maxTextLines,
                            overflow: maxTextLines == null
                                ? null
                                : TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (footer != null)
                  AnimatedPadding(
                    curve: _curve,
                    duration: _duration,
                    padding: EdgeInsets.only(top: isCollapsed ? 6 : 12),
                    child: footer!,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Wave extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => Path()
    ..lineTo(0, size.height - 14)
    ..quadraticBezierTo(
      size.width * .28,
      size.height + 6,
      size.width * .58,
      size.height - 6,
    )
    ..quadraticBezierTo(
      size.width * .88,
      size.height - 14,
      size.width,
      size.height - 9,
    )
    ..lineTo(size.width, 0)
    ..close();
  @override
  bool shouldReclip(_Wave oldClipper) => false;
}

class HeaderScaffold extends StatefulWidget {
  final Widget header;
  final Widget body;
  final double maxBodyWidth;
  const HeaderScaffold({
    super.key,
    required this.header,
    required this.body,
    this.maxBodyWidth = ResponsiveFrame.generalWidth,
  });
  @override
  State<HeaderScaffold> createState() => _HeaderScaffoldState();
}

class _HeaderScaffoldState extends State<HeaderScaffold> {
  bool collapsed = false;

  bool _handleScroll(ScrollNotification notification) {
    if (notification.depth == 0 && notification.metrics.axis == Axis.vertical) {
      final pixels = notification.metrics.pixels;
      if ((!collapsed && pixels > 24) || (collapsed && pixels <= 8)) {
        setState(() => collapsed = pixels > 24);
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        HeaderCollapseScope(collapsed: collapsed, child: widget.header),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: SafeArea(
              top: false,
              child: LayoutBuilder(
                builder: (_, constraints) => ResponsiveContentWidth(
                  availableWidth: constraints.maxWidth,
                  maxWidth: widget.maxBodyWidth,
                  child: HeaderScrollPage(child: widget.body),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Listens at the primary vertical viewport, including pages inside a TabBarView.
class HeaderScrollPage extends StatelessWidget {
  const HeaderScrollPage({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollNotification>(
        onNotification: context
            .findAncestorStateOfType<_HeaderScaffoldState>()
            ?._handleScroll,
        child: child,
      );
}
