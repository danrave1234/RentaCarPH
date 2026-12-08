import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../core/widgets/under_construction.dart';
import '../core/widgets/update_dialog.dart';
import '../data/models/booking_model.dart';
import '../data/models/chat_model.dart';
import '../data/services/app_update_service.dart';
import '../ui/features/auth/sign_in_screen.dart';
import '../ui/features/auth/sign_up_screen.dart';
import '../ui/features/booking/booking_confirmed_screen.dart';
import '../ui/features/booking/bookings_screen.dart';
import '../ui/features/booking/checkout_screen.dart';
import '../ui/features/browse/browse_screen.dart';
import '../ui/features/browse/vehicle_detail_screen.dart';
import '../ui/features/chat/chat_room_screen.dart';
import '../ui/features/chat/conversations_screen.dart';
import '../ui/features/home/home_screen.dart';
import '../ui/features/map/map_linkage_screen.dart';
import '../ui/features/notifications/notifications_screen.dart';
import '../ui/features/onboarding/onboarding_screen.dart';
import '../ui/features/payments/payments_screen.dart';
import '../ui/features/profile/kyc_verification_screen.dart';
import '../ui/features/profile/profile_screen.dart';
import '../ui/features/settings/settings_screen.dart';
import '../ui/view_models/renter_view_models.dart';

GoRouter renterRouter(
  SessionViewModel session, {
  DateTime Function() clock = DateTime.now,
}) {
  final signedInNavigator = GlobalKey<NavigatorState>();
  return GoRouter(
    initialLocation: '/home',
    refreshListenable: session,
    redirect: (_, state) {
      final path = state.uri.path;
      final auth = path == '/sign-in' || path == '/sign-up';
      if (session.userId == null) {
        if (auth || path == '/onboarding') return null;
        return session.hasSeenOnboarding ? '/sign-in' : '/onboarding';
      }
      if (session.recovering) return path == '/recovery' ? null : '/recovery';
      if (path == '/onboarding' && state.extra == true) return null;
      if (auth || path == '/onboarding' || path == '/recovery' || path == '/') {
        return '/home';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/onboarding',
        builder: (_, _) =>
            _DoubleBackToExit(clock: clock, child: const OnboardingScreen()),
      ),
      GoRoute(
        path: '/sign-in',
        builder: (_, _) =>
            _DoubleBackToExit(clock: clock, child: const SignInScreen()),
      ),
      GoRoute(path: '/sign-up', builder: (_, _) => const SignUpScreen()),
      GoRoute(path: '/recovery', builder: (_, _) => const RecoveryScreen()),
      ShellRoute(
        navigatorKey: signedInNavigator,
        builder: (_, state, child) =>
            _SignedInShell(uri: state.uri, child: child),
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (_, _, shell) => _DoubleBackToExit(
              clock: clock,
              onBack: shell.currentIndex == 0 ? null : () => shell.goBranch(0),
              child: _Tabs(shell),
            ),
            branches: [
              StatefulShellBranch(
                routes: [
                  GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/browse',
                    builder: (_, _) => const BrowseScreen(),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/bookings',
                    builder: (_, _) => const BookingsScreen(),
                    routes: [
                      GoRoute(
                        parentNavigatorKey: signedInNavigator,
                        path: ':id/confirmed',
                        builder: (_, s) => BookingConfirmedScreen(
                          s.pathParameters['id']!,
                          s.extra is Confirmation
                              ? s.extra as Confirmation
                              : null,
                          key: ValueKey(s.pathParameters['id']),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/payments',
                    builder: (_, _) => const PaymentsScreen(),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/profile',
                    builder: (_, _) => const ProfileScreen(),
                    routes: [
                      GoRoute(
                        parentNavigatorKey: signedInNavigator,
                        path: 'kyc',
                        builder: (_, _) => const KycVerificationScreen(),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          GoRoute(path: '/map', builder: (_, _) => const MapLinkageScreen()),
          GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
          GoRoute(
            path: '/reports',
            builder: (_, _) =>
                const UnderConstructionScreen(title: 'Reports & Analytics'),
          ),
          GoRoute(
            path: '/incidents',
            builder: (_, _) =>
                const UnderConstructionScreen(title: 'Incident Reports'),
          ),
          GoRoute(
            path: '/reviews',
            builder: (_, _) =>
                const UnderConstructionScreen(title: 'Customer Reviews'),
          ),
          GoRoute(
            path: '/vehicles/:id',
            builder: (_, s) => VehicleDetailScreen(
              s.pathParameters['id']!,
              key: ValueKey(s.pathParameters['id']),
            ),
          ),
          GoRoute(
            path: '/checkout/:id',
            builder: (_, s) => CheckoutScreen(
              s.pathParameters['id']!,
              key: ValueKey(s.pathParameters['id']),
            ),
          ),
          GoRoute(
            path: '/notifications',
            builder: (_, _) => const NotificationsScreen(),
          ),
          GoRoute(
            path: '/messages',
            builder: (_, _) => const ConversationsScreen(),
            routes: [
              GoRoute(
                path: ':id',
                builder: (_, s) => ChatRoomScreen(
                  s.pathParameters['id']!,
                  s.extra is String ? s.extra as String : null,
                  vehicleContext: s.extra is ChatVehicleContext
                      ? s.extra as ChatVehicleContext
                      : null,
                  key: ValueKey(s.pathParameters['id']),
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

class _Tabs extends StatefulWidget {
  final StatefulNavigationShell shell;
  const _Tabs(this.shell);
  @override
  State<_Tabs> createState() => _TabsState();
}

class _TabsState extends State<_Tabs> {
  static bool _checkedThisSession = false;

  @override
  void initState() {
    super.initState();
    if (AppUpdateService.supported && !_checkedThisSession) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkForUpdate());
    }
  }

  Future<void> _checkForUpdate() async {
    if (!mounted || _checkedThisSession) return;
    _checkedThisSession = true;
    try {
      final result = await context.read<AppUpdateService>().checkForUpdate();
      if (!mounted ||
          !result.hasUpdate ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      await showAppUpdateSheet(context, result.latest!, result.currentVersion);
    } catch (_) {
      // Startup checks are best effort. Settings offers a fresh check.
    }
  }

  void _selectBranch(int index) => widget.shell.goBranch(
    index,
    initialLocation: index == widget.shell.currentIndex,
  );

  @override
  Widget build(BuildContext context) {
    if (context.dependOnInheritedWidgetOfExactType<_RailScope>() != null) {
      return widget.shell;
    }
    return Scaffold(
      body: widget.shell,
      bottomNavigationBar: ColoredBox(
        color: Colors.white,
        child: SafeArea(
          top: false,
          child: BottomNavigationBar(
            type: BottomNavigationBarType.fixed,
            currentIndex: widget.shell.currentIndex,
            selectedItemColor: red,
            unselectedItemColor: muted,
            selectedFontSize: 12,
            unselectedFontSize: 12,
            onTap: _selectBranch,
            items: _items,
          ),
        ),
      ),
    );
  }
}

const _tabletWidth = 720.0;
const _tabPaths = ['/home', '/browse', '/bookings', '/payments', '/profile'];
const _items = [
  BottomNavigationBarItem(
    icon: Icon(TablerIcons.home),
    activeIcon: Icon(TablerIcons.home_filled),
    label: 'Home',
  ),
  BottomNavigationBarItem(
    icon: Icon(TablerIcons.car),
    activeIcon: Icon(TablerIcons.car),
    label: 'Browse',
  ),
  BottomNavigationBarItem(
    icon: Icon(TablerIcons.calendar_event),
    label: 'Bookings',
  ),
  BottomNavigationBarItem(
    icon: Icon(TablerIcons.wallet),
    label: 'Payments',
  ),
  BottomNavigationBarItem(
    icon: Icon(TablerIcons.user),
    activeIcon: Icon(TablerIcons.user_filled),
    label: 'Profile',
  ),
];

class _SignedInShell extends StatelessWidget {
  const _SignedInShell({required this.uri, required this.child});

  final Uri uri;
  final Widget child;

  int get selectedIndex => switch (uri.pathSegments.firstOrNull) {
    'browse' || 'vehicles' || 'checkout' => 1,
    'bookings' => 2,
    'payments' => 3,
    'profile' || 'settings' => 4,
    _ => 0,
  };

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < _tabletWidth) return child;
      final extended = constraints.maxWidth >= 1000;
      return Scaffold(
        body: Row(
          children: [
            SafeArea(
              right: false,
              child: NavigationRail(
                extended: extended,
                minExtendedWidth: 192,
                labelType: extended
                    ? NavigationRailLabelType.none
                    : NavigationRailLabelType.all,
                scrollable: true,
                selectedIndex: selectedIndex,
                onDestinationSelected: (index) => context.go(_tabPaths[index]),
                indicatorColor: roseTint,
                selectedIconTheme: const IconThemeData(color: crimson),
                selectedLabelTextStyle: const TextStyle(
                  color: crimson,
                  fontWeight: FontWeight.w700,
                ),
                destinations: [
                  for (final item in _items)
                    NavigationRailDestination(
                      icon: item.icon,
                      selectedIcon: item.activeIcon,
                      label: Text(item.label!),
                    ),
                ],
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(child: _RailScope(child: child)),
          ],
        ),
      );
    },
  );
}

// Tabs follow the outer shell's breakpoint, even after the rail narrows them.
class _RailScope extends InheritedWidget {
  const _RailScope({required super.child});

  @override
  bool updateShouldNotify(_RailScope oldWidget) => false;
}

class _DoubleBackToExit extends StatefulWidget {
  const _DoubleBackToExit({
    required this.child,
    required this.clock,
    this.onBack,
  });

  final Widget child;
  final VoidCallback? onBack;
  final DateTime Function() clock;

  @override
  State<_DoubleBackToExit> createState() => _DoubleBackToExitState();
}

class _DoubleBackToExitState extends State<_DoubleBackToExit> {
  static const window = Duration(seconds: 2);
  DateTime? _lastBackPressed;

  @override
  void didUpdateWidget(_DoubleBackToExit oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onBack != null) _lastBackPressed = null;
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android ||
        ModalRoute.isFirstOf(context) != true) {
      return widget.child;
    }
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final onBack = widget.onBack;
        if (onBack != null) {
          onBack();
          return;
        }
        final now = widget.clock();
        final last = _lastBackPressed;
        if (last != null && now.difference(last) <= window) {
          _lastBackPressed = null;
          SystemNavigator.pop();
          return;
        }
        _lastBackPressed = now;
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(
              content: Text('Press back again to exit RentaCarPH'),
              duration: window,
            ),
          );
      },
      child: widget.child,
    );
  }
}
