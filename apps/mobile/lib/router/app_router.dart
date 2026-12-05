import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../core/widgets/update_dialog.dart';
import '../data/models/booking_model.dart';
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

GoRouter renterRouter(SessionViewModel session) {
  final root = GlobalKey<NavigatorState>();
  return GoRouter(
    navigatorKey: root,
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
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
      GoRoute(path: '/sign-in', builder: (_, _) => const SignInScreen()),
      GoRoute(path: '/sign-up', builder: (_, _) => const SignUpScreen()),
      GoRoute(path: '/recovery', builder: (_, _) => const RecoveryScreen()),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => _Tabs(shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/browse', builder: (_, _) => const BrowseScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/bookings',
                builder: (_, _) => const BookingsScreen(),
                routes: [
                  GoRoute(
                    parentNavigatorKey: root,
                    path: ':id/confirmed',
                    builder: (_, s) => BookingConfirmedScreen(
                      s.pathParameters['id']!,
                      s.extra is Confirmation ? s.extra as Confirmation : null,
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
                    parentNavigatorKey: root,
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
              s.extra is String ? s.extra as String : 'Vendor chat',
              key: ValueKey(s.pathParameters['id']),
            ),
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

  @override
  Widget build(BuildContext context) => Scaffold(
    body: widget.shell,
    bottomNavigationBar: BottomNavigationBar(
      type: BottomNavigationBarType.fixed,
      currentIndex: widget.shell.currentIndex,
      selectedItemColor: red,
      unselectedItemColor: muted,
      selectedFontSize: 12,
      unselectedFontSize: 12,
      onTap: (i) {
        widget.shell.goBranch(
          i,
          initialLocation: i == widget.shell.currentIndex,
        );
      },
      items: const [
        BottomNavigationBarItem(
          icon: Icon(Icons.home_outlined),
          activeIcon: Icon(Icons.home),
          label: 'Home',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.directions_car_outlined),
          activeIcon: Icon(Icons.directions_car),
          label: 'Browse',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.event_note_outlined),
          label: 'Bookings',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.account_balance_wallet_outlined),
          label: 'Payments',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.person_outline),
          activeIcon: Icon(Icons.person),
          label: 'Profile',
        ),
      ],
    ),
  );
}
