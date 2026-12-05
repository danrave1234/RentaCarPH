import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rentacarph_mobile/core/cache/query_cache.dart';
import 'package:rentacarph_mobile/core/widgets/curved_crimson_header.dart';
import 'package:rentacarph_mobile/core/widgets/header_actions.dart';
import 'package:rentacarph_mobile/data/models/booking_model.dart';
import 'package:rentacarph_mobile/data/models/chat_model.dart';
import 'package:rentacarph_mobile/data/models/notification_model.dart';
import 'package:rentacarph_mobile/data/models/payment_model.dart';
import 'package:rentacarph_mobile/data/models/profile_model.dart';
import 'package:rentacarph_mobile/data/models/vehicle_model.dart';
import 'package:rentacarph_mobile/data/repositories/auth_repository.dart';
import 'package:rentacarph_mobile/data/repositories/booking_repository.dart';
import 'package:rentacarph_mobile/data/repositories/chat_notification_repository.dart';
import 'package:rentacarph_mobile/data/repositories/vehicle_repository.dart';
import 'package:rentacarph_mobile/data/services/app_update_service.dart';
import 'package:rentacarph_mobile/data/services/supabase_service.dart';
import 'package:rentacarph_mobile/router/app_router.dart';
import 'package:rentacarph_mobile/ui/features/notifications/notifications_screen.dart';
import 'package:rentacarph_mobile/ui/features/settings/settings_screen.dart';
import 'package:rentacarph_mobile/ui/view_models/renter_view_models.dart';

const _current = AppUpdateCheckResult('1.0.3', null);
const _available = AppUpdateCheckResult(
  '1.0.3',
  AppUpdateInfo(
    version: '1.0.4',
    tagName: 'v1.0.4',
    title: 'December update',
    notes: 'Improved booking confirmations.',
    downloadUrl: 'https://example.com/update.apk',
    sizeBytes: 1024,
    publishedAt: null,
  ),
);

class _Updates extends AppUpdateService {
  var next = _current;
  bool? lastForce;
  @override
  Future<String> currentVersion() async => _current.currentVersion;
  @override
  Future<AppUpdateCheckResult> checkForUpdate({bool force = false}) async {
    lastForce = force;
    return latestResult.value = next;
  }
}

class _Chat extends Fake implements ChatNotificationRepository {
  final events = StreamController<List<RenterNotification>>.broadcast();
  @override
  Stream<List<RenterNotification>> notifications() => events.stream;
  @override
  Stream<List<Conversation>> conversations() => Stream.value([]);
}

RenterNotification get _unread => RenterNotification.fromJson({
  'id': '1',
  'title': 'Booking reminder',
  'body': 'Your rental starts tomorrow.',
  'is_read': false,
  'created_at': '2026-12-01T00:00:00Z',
});

class _Session extends Fake with ChangeNotifier implements SessionViewModel {
  @override
  String get userId => 'renter';
  @override
  bool get recovering => false;
}

class _Auth extends Fake implements AuthRepository {
  @override
  Stream<Profile> profile() => Stream.value(
    Profile.fromJson({
      'id': 'renter',
      'full_name': 'Alex Cruz',
      'email': 'alex@example.com',
      'kyc_status': 'approved',
    }),
  );
}

class _Db extends Fake implements SupabaseService {}

class _Vehicles extends VehicleRepository {
  _Vehicles(QueryCache cache) : super(_Db(), cache);
  @override
  Future<List<Vehicle>> search(
    DateTime pickup,
    DateTime end, {
    String? category,
    String text = '',
    SearchFilters filters = anyFilters,
  }) async => [];
}

class _Bookings extends Fake implements BookingRepository {
  @override
  Stream<List<Booking>> watchBookings() => Stream.value(
    List.generate(
      8,
      (i) => Booking.fromJson({
        'id': '$i',
        'booking_ref': 'B$i',
        'status': 'confirmed',
        'pickup_at': '2026-12-01',
        'return_at': '2026-12-02',
        'pickup_address': 'Cebu',
        'daily_rate_snapshot': 1000,
        'total_amount': 1000,
        'vendor_id': 'vendor',
        'vehicle_id': 'vehicle',
      }),
    ),
  );
  @override
  Stream<List<Payment>> payments() => Stream.value(
    List.generate(
      8,
      (i) => Payment.fromJson({
        'id': '$i',
        'booking_id': '$i',
        'payment_ref': 'P$i',
        'method': 'gcash',
        'status': 'paid',
        'amount': 1000,
        'created_at': '2026-12-01',
      }),
    ),
  );
}

void main() {
  late _Updates updates;
  late _Chat chat;
  setUp(() {
    updates = _Updates();
    chat = _Chat();
  });
  tearDown(() async {
    updates.dispose();
    await chat.events.close();
  });

  testWidgets(
    'all five tabs keep the same header and actions above scrolling content',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 580));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final session = _Session(),
          cache = QueryCache(),
          vehicles = _Vehicles(cache);
      final router = renterRouter(session);
      addTearDown(() {
        router.dispose();
        session.dispose();
        cache.clear();
      });
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SessionViewModel>.value(value: session),
            Provider.value(value: cache),
            Provider<VehicleRepository>.value(value: vehicles),
            ChangeNotifierProvider(create: (_) => AccountViewModel()),
            ChangeNotifierProvider(create: (_) => BrowseViewModel(vehicles)),
            Provider<AuthRepository>.value(value: _Auth()),
            Provider<BookingRepository>.value(value: _Bookings()),
            Provider<ChatNotificationRepository>.value(value: chat),
            Provider<AppUpdateService>.value(value: updates),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      final header = find.byType(CurvedCrimsonHeader);
      final bounds = tester.getRect(header);
      final actions = find.byType(MainHeaderActions);
      final actionsBounds = tester.getRect(actions);
      for (final tab in ['Home', 'Browse', 'Bookings', 'Payments', 'Profile']) {
        await tester.tap(
          find.descendant(
            of: find.byType(BottomNavigationBar),
            matching: find.text(tab),
          ),
        );
        await tester.pumpAndSettle();
        expect(router.state.uri.path, '/${tab.toLowerCase()}');
        expect(tester.getRect(header), bounds, reason: tab);
        expect(tester.getRect(actions), actionsBounds, reason: tab);
        for (final label in ['Notifications', 'Messages', 'Settings']) {
          expect(find.byTooltip(label).hitTestable(), findsOneWidget);
        }
        final list = find.byType(ListView).hitTestable().first;
        final scroll = tester.state<ScrollableState>(
          find.descendant(of: list, matching: find.byType(Scrollable)).first,
        );
        final before = scroll.position.pixels;
        await tester.drag(list, const Offset(0, -200));
        await tester.pumpAndSettle();
        expect(scroll.position.pixels, greaterThan(before), reason: tab);
        expect(tester.getRect(header), bounds);
      }
      Badge badge() => tester.widget<Badge>(
        find.descendant(of: actions, matching: find.byType(Badge)),
      );
      expect(badge().isLabelVisible, isFalse);
      chat.events.add([_unread]);
      await tester.pumpAndSettle();
      expect(badge().isLabelVisible, isTrue);
      updates.latestResult.value = _available;
      chat.events.add([]);
      await tester.pumpAndSettle();
      expect(badge().isLabelVisible, isTrue);
      updates.latestResult.value = _current;
      await tester.pumpAndSettle();
      expect(badge().isLabelVisible, isFalse);
      for (final label in ['Notifications', 'Messages', 'Settings']) {
        await tester.tap(find.byTooltip(label));
        await tester.pump();
        chat.events.add([]);
        await tester.pumpAndSettle();
        expect(router.state.uri.path, '/${label.toLowerCase()}');
        if (label == 'Settings') {
          final intro = find.text('View App Introduction');
          await tester.ensureVisible(intro);
          await tester.tap(intro);
          await tester.pumpAndSettle();
          expect(router.state.uri.path, '/onboarding');
          await tester.tap(find.text('Skip'));
          await tester.pumpAndSettle();
          expect(router.state.uri.path, '/settings');
        }
        router.pop();
        await tester.pumpAndSettle();
        expect(router.state.uri.path, '/profile');
      }
    },
  );

  testWidgets(
    'Settings shows installed and available versions and handles forced checks',
    (tester) async {
      updates.latestResult.value = _current;
      await tester.pumpWidget(
        Provider<AppUpdateService>.value(
          value: updates,
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('RentaCarPH v1.0.3'), findsOneWidget);
      expect(find.text('Up to date'), findsOneWidget);
      await tester.tap(find.text('Check for Updates'));
      await tester.pumpAndSettle();
      expect(updates.lastForce, isTrue);
      expect(
        find.text("You're on the latest version (v1.0.3)."),
        findsOneWidget,
      );
      updates.next = _available;
      await tester.tap(find.text('Check for Updates'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Download & Install'), findsOneWidget);
      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
      expect(find.text('Update available: v1.0.4'), findsOneWidget);
      await tester.tap(find.text('Update to v1.0.4'));
      await tester.pumpAndSettle();
      expect(find.text('Download & Install'), findsOneWidget);
      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Notifications puts a pending update before backend rows, including an empty inbox',
    (tester) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ChatNotificationRepository>.value(value: chat),
            Provider<AppUpdateService>.value(value: updates),
          ],
          child: const MaterialApp(home: NotificationsScreen()),
        ),
      );
      chat.events.add([]);
      await tester.pumpAndSettle();
      expect(find.text('You’re all caught up.'), findsOneWidget);
      updates.latestResult.value = _available;
      await tester.pumpAndSettle();
      expect(find.text('You’re all caught up.'), findsNothing);
      final card = find.text('App Update Available');
      expect(card, findsOneWidget);
      expect(find.text('RentaCarPH v1.0.4'), findsOneWidget);
      expect(find.text(_available.latest!.notes), findsOneWidget);
      chat.events.add([_unread]);
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(card).dy,
        lessThan(tester.getTopLeft(find.text('Booking reminder')).dy),
      );
      await tester.tap(find.text('Update'));
      await tester.pumpAndSettle();
      expect(find.text('Download & Install'), findsOneWidget);
      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
      updates.latestResult.value = _current;
      await tester.pumpAndSettle();
      expect(card, findsNothing);
      expect(find.text('Booking reminder'), findsOneWidget);
    },
  );
}
