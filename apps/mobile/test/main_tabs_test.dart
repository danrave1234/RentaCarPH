import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rentacarph_mobile/core/cache/query_cache.dart';
import 'package:rentacarph_mobile/core/config/cebu_time.dart';
import 'package:rentacarph_mobile/core/widgets/common.dart';
import 'package:rentacarph_mobile/core/widgets/curved_crimson_header.dart';
import 'package:rentacarph_mobile/core/widgets/header_actions.dart';
import 'package:rentacarph_mobile/core/widgets/payment_method_logo.dart';
import 'package:rentacarph_mobile/core/widgets/php_format.dart';
import 'package:rentacarph_mobile/core/widgets/vehicle_card.dart';
import 'package:rentacarph_mobile/data/models/booked_date_range.dart';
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
import 'package:supabase_flutter/supabase_flutter.dart';

import 'fixtures/vehicle.dart';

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
  @override
  bool get cachedHasUnreadMessages => false;
  @override
  Stream<bool> hasUnreadMessages() => const Stream.empty();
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
  _Auth({this.status = 'verified', this.docs = const []});
  final String status;
  final List<VerificationDocument> docs;
  @override
  Stream<List<VerificationDocument>> documents() => Stream.value(docs);
  @override
  Stream<Profile> profile() => Stream.value(
    Profile.fromJson({
      'id': 'renter',
      'full_name': 'Alex Cruz',
      'email': 'alex@example.com',
      'kyc_status': status,
    }),
  );
}

class _Db extends Fake implements SupabaseService {}

class _ChatDb extends SupabaseService {
  _ChatDb(super.client);

  final conversationChanges = StreamController<List<Json>>.broadcast();

  @override
  String get uid => 'renter';

  @override
  Stream<List<Json>> watch(
    String table,
    String column,
    String value, {
    String order = 'created_at',
  }) => table == 'conversations'
      ? conversationChanges.stream
      : const Stream.empty();
}

class _Vehicles extends VehicleRepository {
  Object? searchError;
  _Vehicles(QueryCache cache, this.ranges, {this.count = 3})
    : super(_Db(), cache);
  final int count;
  final List<BookedDateRange> ranges;
  @override
  Future<List<BookedDateRange>> bookedRanges(
    String id, {
    bool allowOffline = true,
  }) async => ranges;
  @override
  Future<Vehicle> detail(String id) async => testVehicle(id);
  @override
  Future<List<Json>> reviews(String id) async => [];
  @override
  Future<List<Vehicle>> search(
    DateTime? pickup,
    DateTime? end, {
    String? category,
    String text = '',
    SearchFilters filters = anyFilters,
  }) async => [
    if (searchError case final Object error) throw error,
    if (filters == anyFilters)
      for (var i = 0; i < count; i++) testVehicle('$i', featured: i == 0),
    if (filters.transmission == 'Manual' && filters.fuel == 'Diesel')
      Vehicle.fromJson({
        ...testVehicleRow('hiace'),
        'model': 'Hiace',
        'category': 'Van',
        'transmission': 'Manual',
        'fuel_type': 'Diesel',
      }),
  ];

  @override
  Stream<Set<String>> watchFavoriteIds() => cache.watch(
    'favorites:test',
    () => Stream.value(cache.peek<Set<String>>('saved') ?? const {}),
  );

  @override
  Future<void> toggleFavorite(String vehicleId) async {
    final ids = {...?cache.peek<Set<String>>('saved')};
    if (!ids.remove(vehicleId)) ids.add(vehicleId);
    cache.seed('saved', ids);
    cache.invalidate('favorites:test');
  }
}

class _Bookings extends Fake implements BookingRepository {
  final cancelled = <String, String>{};

  @override
  Future<Json> cancelBooking(String bookingId, String reason) async {
    cancelled[bookingId] = reason;
    return {'refund_requested': true};
  }

  @override
  final cache = QueryCache();
  @override
  Future<Booking> booking(String id, {bool force = false}) async =>
      (await watchBookings().first).singleWhere((b) => b.id == id);
  @override
  Future<Payment> payment(String id, {bool force = false}) async =>
      (await payments().first).singleWhere((p) => p.bookingId == id);
  @override
  Stream<List<Booking>> watchBookings() => Stream.value(
    List.generate(
      8,
      (i) => Booking.fromJson({
        'id': '$i',
        'booking_ref': 'B$i',
        'status': i == 1 ? 'pending' : 'confirmed',
        'pickup_at': i == 0 ? '2099-12-01' : '2026-12-01',
        'return_at': i == 0 ? '2099-12-02' : '2026-12-02',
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
        'status': i == 1 || i == 2 ? 'pending' : 'paid',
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

  Future<GoRouter> pumpTabs(
    WidgetTester tester, {
    _Auth? auth,
    ChatNotificationRepository? chatRepository,
    int vehicleCount = 3,
    List<BookedDateRange> ranges = const [],
  }) async {
    final session = _Session(),
        cache = QueryCache(),
        vehicles = _Vehicles(cache, ranges, count: vehicleCount);
    final router = renterRouter(session, clock: tester.binding.clock.now);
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
          Provider<AuthRepository>.value(value: auth ?? _Auth()),
          Provider<BookingRepository>.value(value: _Bookings()),
          Provider<ChatNotificationRepository>.value(
            value: chatRepository ?? chat,
          ),
          Provider<AppUpdateService>.value(value: updates),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets(
    'all five tabs minimize their sticky header and keep actions accessible',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 580));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final router = await pumpTabs(tester);
      final header = find.byType(CurvedCrimsonHeader);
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
        final expanded = tester.getRect(header);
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
        final collapsed = tester.getRect(header);
        expect(collapsed.top, expanded.top);
        expect(collapsed.height, lessThan(expanded.height), reason: tab);
        if (tab == 'Bookings') {
          expect(
            find.text('Completed & Cancelled').hitTestable(),
            findsOneWidget,
          );
        }
      }
      Badge badge([String tooltip = 'Notifications']) => tester.widget<Badge>(
        find.descendant(
          of: find.byTooltip(tooltip),
          matching: find.byType(Badge),
        ),
      );
      expect(badge().isLabelVisible, isFalse);
      chat.events.add([_unread]);
      await tester.pumpAndSettle();
      expect(badge().isLabelVisible, isTrue);
      expect(badge('Messages').isLabelVisible, isFalse);
      chat.events.add([
        RenterNotification.fromJson({
          'id': 'message-alert',
          'title': 'New message',
          'body': 'Vendor replied',
          'category': 'message',
          'is_read': false,
          'created_at': '2026-12-01T00:00:00Z',
        }),
      ]);
      await tester.pumpAndSettle();
      expect(badge().isLabelVisible, isFalse);
      expect(badge('Messages').isLabelVisible, isFalse);
      updates.latestResult.value = _available;
      chat.events.add([]);
      await tester.pumpAndSettle();
      expect(badge().isLabelVisible, isTrue);
      expect(badge('Messages').isLabelVisible, isFalse);
      updates.latestResult.value = _current;
      await tester.pumpAndSettle();
      expect(badge().isLabelVisible, isFalse);
      for (final label in ['Notifications', 'Messages', 'Settings']) {
        await tester.tap(find.byTooltip(label));
        await tester.pump();
        chat.events.add([]);
        await tester.pumpAndSettle();
        expect(router.state.uri.path, '/${label.toLowerCase()}');
        expect(find.byType(BottomNavigationBar), findsNothing);
        await tester.tap(find.byTooltip(label));
        await tester.pumpAndSettle();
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
    'incoming unread messages only badge Messages and the unread conversation',
    (tester) async {
      var unread = false;
      final reload = Completer<void>();
      var holdReload = false;
      final cache = QueryCache();
      late final SupabaseClient client;
      late http.Request readRequest;
      await tester.runAsync(() async {
        client = SupabaseClient(
          'https://example.test',
          'test-key',
          httpClient: MockClient((request) async {
            switch (request.url.path) {
              case '/rest/v1/notifications':
                return http.Response('[]', 200, request: request);
              case '/rest/v1/conversations':
                if (holdReload) await reload.future;
                return http.Response(
                  jsonEncode([
                    {
                      'id': 'room',
                      'vendors': {'business_name': 'Cebu Rentals'},
                      'last_message_text': 'The car is ready',
                      'unread': [
                        if (unread) {'id': 'incoming-message'},
                      ],
                    },
                  ]),
                  200,
                  request: request,
                );
              case '/rest/v1/messages':
                readRequest = request;
                unread = false;
                holdReload = true;
                return http.Response('', 204, request: request);
              default:
                fail('Unexpected request to ${request.url}');
            }
          }),
        );
      });
      final db = _ChatDb(client);
      final repo = ChatNotificationRepository(db, cache);
      addTearDown(() async {
        cache.clear();
        await db.conversationChanges.close();
        await client.dispose();
      });
      await pumpTabs(tester, chatRepository: repo);

      Badge badge(Finder parent) => tester.widget<Badge>(
        find.descendant(of: parent, matching: find.byType(Badge)),
      );
      final messages = find.byTooltip('Messages');
      final notifications = find.byTooltip('Notifications');
      expect(badge(messages).isLabelVisible, isFalse);
      expect(db.conversationChanges.hasListener, isTrue);
      unread = true;
      db.conversationChanges.add([]);
      await tester.pumpAndSettle();
      expect(badge(messages).isLabelVisible, isTrue);
      expect(badge(notifications).isLabelVisible, isFalse);

      await tester.tap(messages);
      await tester.pumpAndSettle();
      final name = find.text('Cebu Rentals');
      final preview = find.text('The car is ready');
      final tile = find.ancestor(of: name, matching: find.byType(ListTile));
      expect(badge(tile).isLabelVisible, isTrue);
      expect(tester.widget<Text>(name).style?.fontWeight, FontWeight.bold);
      expect(tester.widget<Text>(preview).style?.fontWeight, FontWeight.bold);

      final markRead = repo.markConversationRead('room');
      await tester.pumpAndSettle();
      await markRead;
      expect(readRequest.method, 'PATCH');
      expect(readRequest.url.queryParameters, {
        'conversation_id': 'eq.room',
        'sender_id': 'neq.renter',
        'is_read': 'eq.false',
      });
      expect(jsonDecode(readRequest.body), {'is_read': true});
      expect(badge(messages).isLabelVisible, isFalse);
      expect(badge(notifications).isLabelVisible, isFalse);
      expect(badge(tile).isLabelVisible, isFalse);
      expect(tester.widget<Text>(name).style?.fontWeight, isNull);
      expect(tester.widget<Text>(preview).style?.fontWeight, isNull);
      reload.complete();
      await tester.pumpAndSettle();
    },
  );

  testWidgets('tab bar consumes the bottom system inset once', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    tester.view.viewPadding = const FakeViewPadding(bottom: 32);
    tester.view.padding = const FakeViewPadding(bottom: 32);
    addTearDown(tester.view.reset);
    await pumpTabs(tester);
    final bar = find.byType(BottomNavigationBar);
    expect(tester.getRect(bar).bottom, 768);
    expect(MediaQuery.viewPaddingOf(tester.element(bar)).bottom, 0);
    final list = find.byType(ListView).hitTestable().first;
    expect(tester.getRect(list).bottom, tester.getRect(bar).top);
  });

  testWidgets('Home keeps the same centered icon when selected', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    addTearDown(tester.view.reset);
    await pumpTabs(tester);

    final bar = find.byType(BottomNavigationBar);
    final home = find.descendant(
      of: bar,
      matching: find.byIcon(TablerIcons.home),
    );
    final selectedCenter = tester.getCenter(home);
    await tester.tap(find.descendant(of: bar, matching: find.text('Browse')));
    await tester.pumpAndSettle();
    expect(tester.getCenter(home), selectedCenter);
    await tester.tap(home);
    await tester.pumpAndSettle();
    expect(tester.widget<BottomNavigationBar>(bar).currentIndex, 0);
    expect(tester.getCenter(home), selectedCenter);
  });

  testWidgets('tabs adapt at 720 and 1000 and keep the current branch', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(719, 1024);
    addTearDown(tester.view.reset);
    await pumpTabs(tester);
    final bar = find.byType(BottomNavigationBar);
    final rail = find.byType(NavigationRail);
    expect(bar, findsOneWidget);
    expect(rail, findsNothing);
    await tester.tap(find.descendant(of: bar, matching: find.text('Browse')));
    await tester.pumpAndSettle();
    for (final width in [720.0, 999.0, 1000.0]) {
      tester.view.physicalSize = Size(width, width == 720 ? 1024 : 500);
      await tester.pumpAndSettle();
      expect(bar, findsNothing);
      expect(tester.widget<NavigationRail>(rail).extended, width >= 1000);
      expect(tester.widget<NavigationRail>(rail).selectedIndex, 1);
      expect(find.text('Browse vehicles'), findsOneWidget);
    }
    await tester.tap(
      find.descendant(of: rail, matching: find.text('Payments')),
    );
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(719, 1024);
    await tester.pumpAndSettle();
    expect(rail, findsNothing);
    expect(tester.widget<BottomNavigationBar>(bar).currentIndex, 3);
  });

  testWidgets('tablet rail and header actions work on pushed screens', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(720, 1024);
    addTearDown(tester.view.reset);
    final router = await pumpTabs(tester);
    final rail = find.byType(NavigationRail);
    for (final (path, title, index) in [
      ('/vehicles/0', 'Vehicle Details', 1),
      ('/checkout/0', 'Secure Payment and Booking', 1),
      ('/bookings/0/confirmed', 'Booking receipt', 2),
      ('/settings', 'Settings', 4),
      ('/notifications', 'Notifications', 0),
    ]) {
      unawaited(router.push<void>(path));
      await tester.pump();
      chat.events.add([]);
      await tester.pumpAndSettle();
      expect(router.state.uri.path, path);
      expect(tester.widget<NavigationRail>(rail).selectedIndex, index);
      expect(find.byType(BottomNavigationBar), findsNothing);
      final header = find.widgetWithText(CurvedCrimsonHeader, title);
      final actions = find.descendant(
        of: header,
        matching: find.byType(MainHeaderActions),
      );
      for (final label in ['Notifications', 'Messages', 'Settings']) {
        expect(
          find
              .descendant(of: actions, matching: find.byTooltip(label))
              .hitTestable(),
          findsOneWidget,
        );
      }
      await tester.tap(
        find.descendant(of: rail, matching: find.text('Payments')),
      );
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/payments');
      expect(tester.widget<NavigationRail>(rail).selectedIndex, 3);
    }
  });

  testWidgets('Home shows trip controls and featured cars on a short phone', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 580));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpTabs(tester);

    final pickup = find.widgetWithText(DateSelector, 'Pickup');
    final end = find.widgetWithText(DateSelector, 'Return');
    expect(tester.getTopLeft(pickup).dy, tester.getTopLeft(end).dy);
    expect(
      tester.getCenter(find.text('Find vehicles')).dy,
      tester.getCenter(find.text('Pickup map')).dy,
    );
    expect(find.text('Featured Cebu vehicles').hitTestable(), findsOneWidget);
    expect(
      find.byType(VehicleCard).hitTestable(at: const Alignment(0, -.75)),
      findsWidgets,
    );
  });

  for (final tapButton in [true, false]) {
    testWidgets(
      'Home dates reach Checkout through the featured ${tapButton ? "button" : "card"}',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(600, 1600));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final router = await pumpTabs(tester);
        final homeDates = tester.widget<RentalDates>(find.byType(RentalDates));
        final pickup = homeDates.pickup.add(
          const Duration(days: 4, minutes: 37),
        );
        final end = pickup.add(const Duration(days: 3, hours: 5));
        homeDates.changed(pickup, end);
        await tester.pumpAndSettle();
        final target = find.text(tapButton ? 'View car' : 'Toyota Vios 0');
        final browse = tester.element(target).read<BrowseViewModel>();
        expect((browse.pickup, browse.end), (pickup, end));
        await tester.tap(target);
        await tester.pumpAndSettle();
        expect(router.state.uri.path, '/vehicles/0');
        await tester.tap(find.text('Continue to Booking Details'));
        await tester.pumpAndSettle();
        expect(router.state.uri.path, '/checkout/0');
        final dates = tester.widget<RentalDates>(find.byType(RentalDates));
        expect((dates.pickup, dates.end), (pickup, end));
        expect(find.text('Continue to payment'), findsOneWidget);
        if (tapButton) {
          for (final (label, asset) in [
            ('GCash', 'payment-gcash.png'),
            ('Maya', 'payment-maya.png'),
            ('QR Ph', 'payment-qrph.png'),
          ]) {
            final option = find.widgetWithText(ListTile, label);
            await tester.ensureVisible(option);
            await tester.pumpAndSettle();
            final image = tester.widget<Image>(
              find.descendant(of: option, matching: find.byType(Image)),
            );
            expect((image.image as AssetImage).assetName, endsWith(asset));
          }
        }
      },
    );
  }

  testWidgets('checkout shifts defaults and blocks dates spanning a booking', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(600, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final nextMonth = cebuWallClock(DateTime.now());
    final pickup = cebuInstant(nextMonth.year, nextMonth.month + 1, 10, 9);
    DateTime day(int offset) => pickup.add(Duration(days: offset));
    final router = await pumpTabs(
      tester,
      ranges: [
        BookedDateRange(day(0), day(1)),
        BookedDateRange(day(4), day(5)),
      ],
    );
    tester
        .widget<RentalDates>(find.byType(RentalDates))
        .changed(pickup, day(1));
    unawaited(router.push<void>('/checkout/0'));
    await tester.pumpAndSettle();

    expect(find.text('Availability'), findsOneWidget);
    expect(find.text('Available'), findsOneWidget);
    expect(find.text('Booked'), findsOneWidget);
    expect(find.textContaining('Booked: '), findsNWidgets(2));
    final dates = tester.widget<RentalDates>(find.byType(RentalDates));
    expect((dates.pickup, dates.end), (day(2), day(3)));

    for (final label in ['Pickup', 'Return']) {
      await tester.tap(find.widgetWithText(DateSelector, label));
      await tester.pumpAndSettle();
      final picker = tester.widget<DatePickerDialog>(
        find.byType(DatePickerDialog),
      );
      expect(picker.selectableDayPredicate!(cebuWallClock(day(4))), isFalse);
      expect(picker.selectableDayPredicate!(cebuWallClock(day(6))), isTrue);
      if (label == 'Pickup') {
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
      }
    }
    await tester.tap(find.text('16'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.text(dateLabel(day(6))), findsOneWidget);
    expect(
      find.textContaining('Your rental includes booked dates'),
      findsOneWidget,
    );
    final pay = find.ancestor(
      of: find.text('Continue to payment'),
      matching: find.byWidgetPredicate((widget) => widget is FilledButton),
    );
    expect(tester.widget<FilledButton>(pay).onPressed, isNull);
    dates.changed(day(2), day(3));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(pay).onPressed, isNotNull);
  });

  for (final (idStatus, label) in [
    (null, 'Verify identity to book'),
    ('rejected', 'Verify identity to book'),
    ('pending', 'View verification status'),
  ]) {
    testWidgets(
      'Checkout opens KYC and retains dates for ID status $idStatus',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(600, 1800);
        addTearDown(tester.view.reset);
        VerificationDocument doc(String type, String status) =>
            VerificationDocument.fromJson({
              'file_name': '$type.jpg',
              'file_path': type,
              'doc_type': type,
              'status': status,
            });
        final router = await pumpTabs(
          tester,
          auth: _Auth(
            status: 'pending',
            docs: [
              doc('drivers_license', 'pending'),
              if (idStatus != null) doc('valid_id', idStatus),
            ],
          ),
        );
        unawaited(router.push<void>('/checkout/0'));
        await tester.pumpAndSettle();
        final before = tester.widget<RentalDates>(find.byType(RentalDates));
        final end = before.end.add(const Duration(hours: 6));
        before.changed(before.pickup, end);
        await tester.pumpAndSettle();
        expect(find.text('Continue to payment'), findsNothing);
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(router.state.uri.path, '/profile/kyc');
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(router.state.uri.path, '/checkout/0');
        final after = tester.widget<RentalDates>(find.byType(RentalDates));
        expect((after.pickup, after.end), (before.pickup, end));
      },
    );
  }

  test(
    'shared feedback hides network details but keeps validation messages',
    () {
      expect(
        friendly(
          const PostgrestException(message: 'Failed host lookup: db.test'),
        ),
        friendly(const FormatException('uri=https://db.test/rest')),
      );
      expect(friendly(const FormatException('Select dates')), 'Select dates');
    },
  );

  testWidgets('Browse hides DNS details and retries with the selected dates', (
    tester,
  ) async {
    final router = await pumpTabs(tester);
    router.go('/browse');
    await tester.pumpAndSettle();
    final vm = tester.element(find.byType(RentalDates)).read<BrowseViewModel>();
    final vehicles = vm.repository as _Vehicles;
    vehicles.searchError = const PostgrestException(
      message:
          'Failed host lookup: backend.example.test, '
          'uri=https://backend.example.test/rest/v1/rpc/search_available_vehicles',
    );
    vm.dates(DateTime(2026, 12, 13), DateTime(2026, 12, 14));
    final query = vm.queryKey;
    await tester.pumpAndSettle();
    expect(find.textContaining('backend.example.test'), findsNothing);
    expect(find.textContaining('Could not load vehicles'), findsOneWidget);
    vehicles.searchError = null;
    await tester.ensureVisible(find.text('Try again'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(vm.queryKey, query);
    expect(find.text('3 Vehicles Found'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('one manual diesel van uses the singular Browse label', (
    tester,
  ) async {
    final router = await pumpTabs(tester);
    router.go('/browse');
    await tester.pumpAndSettle();
    final browse = tester
        .element(find.byType(RentalDates))
        .read<BrowseViewModel>();
    browse.dates(DateTime(2026, 12, 13), DateTime(2026, 12, 14));
    browse.apply((
      min: null,
      max: null,
      seats: null,
      transmission: 'Manual',
      fuel: 'Diesel',
    ));
    await tester.pumpAndSettle();
    expect(find.text('1 Vehicle Found'), findsOneWidget);
    expect(find.text('Toyota Hiace'), findsOneWidget);
  });

  testWidgets('empty Browse clears only the advanced filters', (tester) async {
    final router = await pumpTabs(tester);
    router.go('/browse');
    await tester.pumpAndSettle();
    final browse = tester
        .element(find.byType(RentalDates))
        .read<BrowseViewModel>();
    final pickup = browse.pickup.add(const Duration(days: 5));
    final end = pickup.add(const Duration(days: 2));
    browse.dates(pickup, end);
    browse.select('Sedan');
    await tester.enterText(find.byType(TextFormField), 'Toyota');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    browse.apply((
      min: null,
      max: 500,
      seats: null,
      transmission: null,
      fuel: null,
    ));
    await tester.pumpAndSettle();
    final count = find.text('0 Vehicles Found');
    final scrollable = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(count, 100, scrollable: scrollable);
    expect(count, findsOneWidget);
    final clear = find.text('Clear filters');
    await tester.ensureVisible(clear);
    await tester.pumpAndSettle();
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect((browse.pickup, browse.end), (pickup, end));
    expect(
      (browse.text, browse.category, browse.filters),
      ('Toyota', 'Sedan', anyFilters),
    );
    expect(find.text('3 Vehicles Found'), findsOneWidget);
    expect(clear, findsNothing);
  });

  testWidgets('pending payments resume only for an eligible booking', (
    tester,
  ) async {
    final router = await pumpTabs(tester);
    router.go('/payments');
    await tester.pumpAndSettle();
    await tester.tap(find.text('P1'));
    await tester.pumpAndSettle();
    expect(find.text('Payment pending'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(PaymentMethodLogo),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Resume payment'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm payment'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('P2'));
    await tester.tap(find.text('P2'));
    await tester.pumpAndSettle();
    expect(find.text('Digital receipt'), findsOneWidget);
    expect(find.text('Resume payment'), findsNothing);
  });

  testWidgets('Browse offers the expanded vehicle categories', (tester) async {
    final router = await pumpTabs(tester);
    router.go('/browse');
    await tester.pumpAndSettle();

    for (final (label, icon) in [
      ('Hatchback', TablerIcons.car),
      ('MPV', TablerIcons.caravan),
      ('Motorcycle', TablerIcons.motorbike),
    ]) {
      final chip = find.widgetWithText(ChoiceChip, label);
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(chip).selected, isTrue, reason: label);
      expect((tester.widget<ChoiceChip>(chip).avatar as Icon).icon, icon);
    }
  });

  testWidgets('Browse hides previous availability while new dates load', (
    tester,
  ) async {
    final router = await pumpTabs(tester);
    router.go('/browse');
    await tester.pumpAndSettle();
    final vm = tester.element(find.byType(RentalDates)).read<BrowseViewModel>();
    expect(find.text('3 Vehicles Found'), findsOneWidget);
    final pending = Completer<List<Vehicle>>();
    vm.dates(vm.end, vm.end.add(const Duration(days: 1)));
    vm.results = pending.future;
    await tester.pump();
    expect(find.text('3 Vehicles Found'), findsNothing);
    expect(find.byType(VehicleCard), findsNothing);
    pending.complete([]);
    await tester.pumpAndSettle();
    expect(find.text('0 Vehicles Found'), findsOneWidget);
  });

  testWidgets('Browse toggles trip dates and filters to saved cars', (
    tester,
  ) async {
    final router = await pumpTabs(tester);
    router.go('/browse');
    await tester.pumpAndSettle();
    final vm = tester.element(find.byType(RentalDates)).read<BrowseViewModel>();
    final datedKey = vm.queryKey;
    expect(find.text('Available Vehicles'), findsOneWidget);
    expect(find.text('1 day'), findsOneWidget);
    await tester.tap(find.text('Any dates'));
    await tester.pumpAndSettle();
    expect(vm.filterByDates, isFalse);
    expect(find.text('All Vehicles'), findsOneWidget);
    expect(find.text('Available Vehicles'), findsNothing);
    expect(vm.queryKey, isNot(datedKey));
    expect(find.byType(RentalDates), findsNothing);

    final save = find.byTooltip('Save vehicle').first;
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    final chip = find.widgetWithText(FilterChip, 'Saved');
    final scrollable = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(chip, -100, scrollable: scrollable);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.text('1 Vehicle Found'), findsOneWidget);
    expect(find.text('1 Vehicles Found'), findsNothing);
    expect(find.byTooltip('Remove from saved vehicles'), findsOneWidget);
    vm.dates(vm.pickup, vm.end);
    await tester.pumpAndSettle();
    expect(vm.filterByDates, isTrue);
    expect(find.text('Available Vehicles'), findsOneWidget);
    expect(vm.queryKey, datedKey);
  });

  testWidgets(
    'upcoming booking cancellation submits a selected reason and optional note',
    (tester) async {
      final router = await pumpTabs(tester);
      router.go('/bookings');
      await tester.pumpAndSettle();
      final cancel = find
          .widgetWithText(OutlinedButton, 'Cancel Booking')
          .first;
      final repo =
          tester.element(cancel).read<BookingRepository>() as _Bookings;
      await tester.ensureVisible(cancel);
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      final confirm = find.widgetWithText(FilledButton, 'Confirm Cancellation');
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await tester.tap(find.text('Picked wrong dates'));
      await tester.enterText(find.byType(TextField), '  Flight moved  ');
      await tester.ensureVisible(confirm);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(repo.cancelled, {'0': 'Picked wrong dates. Flight moved'});
      expect(
        find.text('Booking cancelled. Your refund request is under review.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('Browse builds a small window of a 100 vehicle fleet', (
    tester,
  ) async {
    final router = await pumpTabs(tester, vehicleCount: 100);
    router.go('/browse');
    await tester.pumpAndSettle();
    expect(find.text('100 Vehicles Found'), findsOneWidget);
    final cards = find.byType(VehicleCard);
    expect(cards.evaluate().length, inInclusiveRange(1, 15));
    final list = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('16')),
      500,
      scrollable: list,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('16')), findsOneWidget);
    expect(cards.evaluate().length, lessThan(20));
  });

  testWidgets('Browse lays out one, two, or three vehicles per row', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = await pumpTabs(tester);
    router.go('/browse');
    tester.view.physicalSize = const Size(1300, 1400);
    await tester.pumpAndSettle();
    final railSpace = tester.getSize(find.byType(NavigationRail)).width + 1;
    for (final (width, columns) in [
      (599.0, 1),
      (600.0, 2),
      (959.0, 2),
      (960.0, 3),
    ]) {
      tester.view.physicalSize = Size(
        width + (width < 720 ? 0 : railSpace),
        1400,
      );
      await tester.pumpAndSettle();
      final cards = find.byType(VehicleCard);
      expect(cards, findsNWidgets(3));
      final firstRow = tester.getTopLeft(cards.first).dy;
      for (var i = 0; i < 3; i++) {
        expect(
          tester.getTopLeft(cards.at(i)).dy == firstRow,
          i < columns,
          reason: 'width $width, card $i',
        );
      }
    }
  });

  testWidgets(
    'Android back returns to Home, prompts, and exits within two seconds',
    (tester) async {
      var exits = 0;
      await tester.binding.setSurfaceSize(const Size(390, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemNavigator.pop') exits++;
          return null;
        },
      );
      final router = await pumpTabs(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(BottomNavigationBar),
          matching: find.text('Browse'),
        ),
      );
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/browse');

      Future<void> back() async {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }

      final prompt = find.text('Press back again to exit RentaCarPH');
      await back();
      expect(router.state.uri.path, '/home');
      expect(prompt, findsNothing);
      expect(exits, 0);
      await back();
      expect(prompt, findsOneWidget);
      expect(exits, 0);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(prompt, findsNothing);
      await back();
      expect(prompt, findsOneWidget);
      expect(exits, 0);
      await back();
      expect(exits, 1);
    },
  );

  testWidgets(
    'Settings shows installed and available versions and handles forced checks',
    (tester) async {
      updates.latestResult.value = _current;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ChatNotificationRepository>.value(value: chat),
            Provider<AppUpdateService>.value(value: updates),
          ],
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
