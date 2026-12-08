import 'package:flutter/gestures.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rentacarph_mobile/core/cache/query_cache.dart';
import 'package:rentacarph_mobile/core/config/module_status.dart';
import 'package:rentacarph_mobile/core/widgets/under_construction.dart';
import 'package:rentacarph_mobile/data/models/booked_date_range.dart';
import 'package:rentacarph_mobile/data/models/booking_model.dart';
import 'package:rentacarph_mobile/data/models/profile_model.dart';
import 'package:rentacarph_mobile/data/models/vehicle_model.dart';
import 'package:rentacarph_mobile/data/repositories/booking_repository.dart';
import 'package:rentacarph_mobile/data/repositories/vehicle_repository.dart';
import 'package:rentacarph_mobile/data/services/google_maps_service.dart';
import 'package:rentacarph_mobile/ui/features/map/map_linkage_screen.dart';
import 'package:rentacarph_mobile/ui/features/browse/vehicle_detail_screen.dart';
import 'package:rentacarph_mobile/ui/features/chat/vendor_avatar.dart';
import 'package:rentacarph_mobile/ui/view_models/renter_view_models.dart';

import 'fixtures/header_actions.dart';
import 'fixtures/vehicle.dart';

class _TestMaps extends GoogleMapsFlutterPlatform {
  @override
  Widget buildViewWithConfiguration(
    int creationId,
    PlatformViewCreatedCallback onPlatformViewCreated, {
    required MapWidgetConfiguration widgetConfiguration,
    MapConfiguration mapConfiguration = const MapConfiguration(),
    MapObjects mapObjects = const MapObjects(),
  }) => const SizedBox.expand();
}

class _Controller extends Fake implements GoogleMapController {}

class _Geocoder extends Fake implements GoogleMapsService {
  @override
  Future<LatLng?> locate(String query) async {
    expect(query, 'Ayala Center');
    return const LatLng(10.32, 123.9);
  }
}

class _VehicleDetails extends Fake implements VehicleRepository {
  _VehicleDetails({
    this.vendor,
    this.images = const [],
    this.reviewRows = const [],
  });

  final Json? vendor;
  final List<String> images;
  final List<Json> reviewRows;

  @override
  final cache = QueryCache();
  @override
  Stream<List<Vehicle>> watchFleet() => cache.watch(
    'fleet:live',
    () => Stream.value([
      testVehicle('one'),
      Vehicle.fromJson({...testVehicleRow('two'), 'status': 'on_rental'}),
    ]),
  );
  @override
  Future<Vehicle> detail(String id) async => Vehicle.fromJson({
    ...testVehicleRow(id),
    'vendors': vendor,
    'images': images,
  });
  @override
  Future<List<Json>> reviews(String id) async => reviewRows;
  @override
  Future<List<BookedDateRange>> bookedRanges(
    String id, {
    bool allowOffline = true,
  }) async => [];
  @override
  Stream<Set<String>> watchFavoriteIds() => const Stream.empty();
}

class _RetryFleet extends Fake implements VehicleRepository {
  @override
  final cache = QueryCache();
  int attempts = 0;

  @override
  Stream<List<Vehicle>> watchFleet() => cache.watch('fleet:live', () async* {
    if (++attempts == 1) throw StateError('REST unavailable');
    yield <Vehicle>[];
  });
}

class _MapBookings extends Fake implements BookingRepository {
  @override
  Stream<List<Booking>> watchBookings() => Stream.value([
    Booking.fromJson({
      'id': 'rental-1',
      'booking_ref': 'RCP-1',
      'vehicle_id': 'two',
      'vendor_id': 'vendor',
      'status': 'ongoing',
      'pickup_at': '2026-12-08T01:00:00Z',
      'return_at': '2026-12-10T01:00:00Z',
      'pickup_address': 'Cebu',
      'return_address': 'Mactan',
      'daily_rate_snapshot': 1800,
      'total_amount': 3600,
    }),
  ]);
}

void main() {
  setUp(() {
    final original = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = _TestMaps();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = original);
  });

  testWidgets(
    'vehicle pin selection preserves the searched address and directions',
    (tester) async {
      final repo = _VehicleDetails();
      addTearDown(repo.cache.clear);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<VehicleRepository>.value(value: repo),
            ...headerActionProviders(),
          ],
          child: MaterialApp(home: MapLinkageScreen(geocoder: _Geocoder())),
        ),
      );
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'Ayala Center');
      await tester.pump();
      await tester.tap(find.byTooltip('Find location'));
      await tester.pump();
      await tester.pump();
      Set<Marker> markers() =>
          tester.widget<GoogleMap>(find.byType(GoogleMap)).markers;
      Marker vehiclePin(String id) =>
          markers().singleWhere((marker) => marker.markerId.value == id);
      expect(
        (vehiclePin('one').icon as AssetMapBitmap).assetName,
        endsWith('map-vehicle-available.png'),
      );
      expect(
        (vehiclePin('two').icon as AssetMapBitmap).assetName,
        endsWith('map-vehicle-on-rental.png'),
      );
      markers().singleWhere((m) => m.markerId.value == 'two').onTap!();
      await tester.pump();
      expect(
        markers().map((m) => m.markerId.value),
        unorderedEquals(['one', 'two', 'address-search']),
      );
      expect(
        tester.widget<PickupMap>(find.byType(PickupMap)).selected?.id,
        'two',
      );
      expect(find.text('Ayala Center'), findsOneWidget);
      expect(
        (vehiclePin('two').icon as AssetMapBitmap).assetName,
        endsWith('map-vehicle-selected.png'),
      );
      expect(find.text('Fleet locations'), findsOneWidget);
      expect(find.text('Pickup location'), findsOneWidget);
      expect(find.text('Get Directions'), findsOneWidget);
      expect(find.textContaining('Your rental period'), findsNothing);
    },
  );

  testWidgets(
    'shows booking dates and return directions for the renter’s car',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 800);
      addTearDown(tester.view.reset);
      final repo = _VehicleDetails();
      addTearDown(repo.cache.clear);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<VehicleRepository>.value(value: repo),
            Provider<BookingRepository>.value(value: _MapBookings()),
            ...headerActionProviders(),
          ],
          child: const MaterialApp(home: MapLinkageScreen()),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('ABC-one · Toyota Vios one'));
      await tester.pump();
      expect(find.textContaining('Your rental period'), findsNothing);

      final fleet = find.byWidgetPredicate(
        (widget) =>
            widget is ListView && widget.scrollDirection == Axis.horizontal,
      );
      await tester.drag(fleet, const Offset(-280, 0));
      await tester.pump(const Duration(milliseconds: 350));
      final rentedVehicle = find.widgetWithText(
        OutlinedButton,
        'ABC-two · Toyota Vios two',
      );
      expect(rentedVehicle.hitTestable(), findsOneWidget);
      await tester.tap(rentedVehicle);
      await tester.pump();
      await tester.pump();
      expect(find.text('Your rental period (Cebu time)'), findsOneWidget);
      expect(find.textContaining('Dec 8, 2026'), findsOneWidget);
      final returnDirections = find.text('Return directions');
      await tester.ensureVisible(returnDirections);
      await tester.tap(returnDirections);
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Mactan'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('retry reloads both fleet caches and keeps the created map', (
    tester,
  ) async {
    final repo = _RetryFleet();
    addTearDown(repo.cache.clear);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<VehicleRepository>.value(value: repo),
          ...headerActionProviders(),
        ],
        child: const MaterialApp(home: MapLinkageScreen()),
      ),
    );
    await tester.pump();
    final map = find.byType(GoogleMap);
    final state = tester.state(map);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    tester.widget<GoogleMap>(map).onMapCreated!(_Controller());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(LinearProgressIndicator), findsNothing);

    repo.cache.seed('fleet', <Vehicle>[]);
    await tester.tap(find.text('Fleet unavailable. Try again'));
    await tester.pump();
    await tester.pump();
    expect(repo.cache.peek<List<Vehicle>>('fleet'), isNull);
    expect(repo.attempts, 2);
    expect(find.text('No vehicles to display.'), findsOneWidget);
    expect(tester.state(map), same(state));
  });

  testWidgets('vehicle details offer a clear next step to booking details', (
    tester,
  ) async {
    final repo = _VehicleDetails();
    addTearDown(repo.cache.clear);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<VehicleRepository>.value(value: repo),
          ChangeNotifierProvider(create: (_) => AccountViewModel()),
          ...headerActionProviders(),
        ],
        child: const MaterialApp(home: VehicleDetailScreen('car')),
      ),
    );
    await tester.pumpAndSettle();
    final button = find.widgetWithText(
      FilledButton,
      'Continue to Booking Details',
    );
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    expect(button.hitTestable(), findsOneWidget);
    expect(
      find.textContaining(RegExp('book this vehicle', caseSensitive: false)),
      findsNothing,
    );
  });

  testWidgets('vehicle rental partner card opens the vendor profile', (
    tester,
  ) async {
    const ownerAvatar = 'https://example.test/owner.png';
    final repo = _VehicleDetails(
      vendor: {
        'id': 'vendor',
        'business_name': 'Cebu Rentals',
        'verification_status': 'verified',
        'business_phone': '+63 (917) 555-0123',
        'business_email': 'office@example.com',
        'business_address': 'Lahug, Cebu',
        'description': 'Family-run car rentals',
        'registered_at': '2025-03-10T18:00:00Z',
        'owner': {'full_name': 'Alex Cruz', 'avatar_url': ownerAvatar},
      },
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<VehicleRepository>.value(value: repo),
          ChangeNotifierProvider(create: (_) => AccountViewModel()),
          ...headerActionProviders(),
        ],
        child: const MaterialApp(home: VehicleDetailScreen('car')),
      ),
    );
    await tester.pumpAndSettle();
    final card = find.widgetWithText(ListTile, 'View profile');
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    expect(find.text('Rental Partner'), findsOneWidget);
    expect(find.text('Verified Vendor'), findsOneWidget);
    final avatar = find.descendant(
      of: card,
      matching: find.byType(VendorAvatar),
    );
    expect(tester.widget<VendorAvatar>(avatar).ownerAvatarUrl, ownerAvatar);

    await tester.tap(avatar);
    await tester.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    for (final value in [
      'Vendor Profile',
      'Cebu Rentals',
      'Verified Vendor',
      'Owner · Alex Cruz',
      'office@example.com',
      '+63 (917) 555-0123',
      'Lahug, Cebu',
      'Family-run car rentals',
      'Mar 11, 2025',
    ]) {
      expect(
        find.descendant(of: sheet, matching: find.text(value)),
        findsOneWidget,
      );
    }
    final phone = find.widgetWithText(ListTile, 'Business phone');
    expect(tester.widget<ListTile>(phone).onTap, isNotNull);
  });

  testWidgets(
    'vehicle photos open a swipeable zoom viewer and reviews show vendor replies',
    (tester) async {
      ModuleStatus.reviewsUnderConstruction = false;
      addTearDown(() => ModuleStatus.reviewsUnderConstruction = true);
      final repo = _VehicleDetails(
        images: [
          'https://example.test/car-front.jpg',
          'https://example.test/car-back.jpg',
        ],
        reviewRows: [
          {
            'rating': 5,
            'comment': 'Clean car',
            'vendor_reply': 'Thanks for renting!',
          },
          {'rating': 4, 'comment': 'Easy pickup', 'vendor_reply': '   '},
        ],
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<VehicleRepository>.value(value: repo),
            ChangeNotifierProvider(create: (_) => AccountViewModel()),
            ...headerActionProviders(),
          ],
          child: const MaterialApp(home: VehicleDetailScreen('car')),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.bySemanticsLabel('Open vehicle photo 1'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final dialog = find.byType(Dialog);
      expect(dialog, findsOneWidget);
      final zoom = find.descendant(
        of: dialog,
        matching: find.byType(InteractiveViewer),
      );
      expect(tester.widget<InteractiveViewer>(zoom.first).maxScale, 4);
      expect(
        find.descendant(of: dialog, matching: find.text('1 / 2')),
        findsOneWidget,
      );
      final pages = find.descendant(
        of: dialog,
        matching: find.byType(PageView),
      );
      await tester.fling(pages, const Offset(-550, 0), 1400);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1200));
      expect(
        find.descendant(of: dialog, matching: find.text('2 / 2')),
        findsOneWidget,
      );
      final viewer = tester
          .widgetList<InteractiveViewer>(zoom)
          .singleWhere((viewer) => viewer.transformationController != null);
      final center = tester.getCenter(pages);
      final left = await tester.startGesture(center - const Offset(30, 0));
      final right = await tester.startGesture(center + const Offset(30, 0));
      await tester.pump();
      await left.moveBy(const Offset(-25, 0));
      await right.moveBy(const Offset(25, 0));
      await left.moveBy(const Offset(-40, 0));
      await right.moveBy(const Offset(40, 0));
      await tester.pump();
      await left.up();
      await right.up();
      await tester.pump();
      expect(
        viewer.transformationController!.value.getMaxScaleOnAxis(),
        greaterThan(1),
      );
      await tester.tap(find.byTooltip('Close photo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final scroll = find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.text('Vendor response'),
        300,
        scrollable: scroll.last,
      );
      expect(find.text('Vendor response'), findsOneWidget);
      expect(find.text('Thanks for renting!'), findsOneWidget);
    },
  );

  testWidgets('vehicle reviews open the under construction screen', (
    tester,
  ) async {
    expect(ModuleStatus.reportsUnderConstruction, isTrue);
    expect(ModuleStatus.incidentsUnderConstruction, isTrue);
    expect(ModuleStatus.reviewsUnderConstruction, isTrue);

    final router = GoRouter(
      initialLocation: '/vehicle',
      routes: [
        GoRoute(
          path: '/vehicle',
          builder: (_, _) => const VehicleDetailScreen('car'),
        ),
        GoRoute(
          path: '/reviews',
          builder: (_, _) =>
              const UnderConstructionScreen(title: 'Customer Reviews'),
        ),
        GoRoute(
          path: '/home',
          builder: (_, _) => const Scaffold(body: Text('Home')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<VehicleRepository>.value(value: _VehicleDetails()),
          ChangeNotifierProvider(create: (_) => AccountViewModel()),
          ...headerActionProviders(),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    final card = find.byType(UnderConstructionCard);
    await tester.scrollUntilVisible(
      card,
      300,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .last,
    );
    await tester.pumpAndSettle();
    expect(find.text('Reviews'), findsOneWidget);
    expect(find.text('Under Construction'), findsOneWidget);
    expect(find.byIcon(TablerIcons.barrier_block), findsOneWidget);
    await tester.tap(find.text('Customer Reviews'));
    await tester.pumpAndSettle();

    expect(find.byType(UnderConstructionScreen), findsOneWidget);
    expect(find.text('Customer Reviews'), findsOneWidget);
    expect(find.text('Under Construction'), findsOneWidget);
    expect(find.byIcon(TablerIcons.barrier_block), findsOneWidget);
    await tester.tap(find.text('Go Back'));
    await tester.pumpAndSettle();
    expect(card, findsOneWidget);

    router.go('/reviews');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Go Back'));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
  });

  for (final lite in [false, true]) {
    testWidgets('PickupMap configures touch and zoom for liteMode=$lite', (
      tester,
    ) async {
      await tester.pumpWidget(PickupMap(const [], liteMode: lite));
      final map = tester.widget<GoogleMap>(find.byType(GoogleMap));
      expect(map.scrollGesturesEnabled, !lite);
      expect(map.zoomGesturesEnabled, !lite);
      expect(map.rotateGesturesEnabled, !lite);
      expect(map.tiltGesturesEnabled, !lite);
      expect(map.zoomControlsEnabled, !lite);
      if (lite) {
        expect(map.gestureRecognizers, isEmpty);
      } else {
        final recognizer = map.gestureRecognizers.single.constructor();
        expect(recognizer, isA<EagerGestureRecognizer>());
        recognizer.dispose();
      }
    });
  }
}
