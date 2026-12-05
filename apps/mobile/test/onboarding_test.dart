import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rentacarph_mobile/core/cache/query_cache.dart';
import 'package:rentacarph_mobile/core/widgets/common.dart';
import 'package:rentacarph_mobile/core/widgets/rentacar_logo.dart';
import 'package:rentacarph_mobile/data/repositories/chat_notification_repository.dart';
import 'package:rentacarph_mobile/data/services/local_notification_service.dart';
import 'package:rentacarph_mobile/data/services/supabase_service.dart';
import 'package:rentacarph_mobile/router/app_router.dart';
import 'package:rentacarph_mobile/ui/view_models/renter_view_models.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Auth extends Fake implements GoTrueClient {
  @override
  User? get currentUser => null;
  @override
  Stream<AuthState> get onAuthStateChange => const Stream.empty();
}

class _Client extends Fake implements SupabaseClient {
  @override
  final GoTrueClient auth = _Auth();
}

Future<(GoRouter, SessionViewModel)> pumpEntry(
  WidgetTester tester, {
  bool hasSeenOnboarding = false,
}) async {
  SharedPreferences.setMockInitialValues({});
  final client = _Client();
  final cache = QueryCache();
  final session = SessionViewModel(
    client,
    LocalNotificationService(
      ChatNotificationRepository(SupabaseService(client), cache),
    ),
    cache,
    hasSeenOnboarding: hasSeenOnboarding,
  );
  final router = renterRouter(session, clock: tester.binding.clock.now);
  addTearDown(() {
    router.dispose();
    session.dispose();
  });
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: session,
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return (router, session);
}

void main() {
  testWidgets(
    'first launch, slide navigation, completion and introduction replay',
    (tester) async {
      final (router, session) = await pumpEntry(tester);
      final logo = find.byType(RentaCarLogo);
      expect(tester.widget<RentaCarLogo>(logo).height, 58);
      final image = tester.widget<Image>(
        find.descendant(of: logo, matching: find.byType(Image)),
      );
      expect(
        (image.image as AssetImage).assetName,
        'assets/images/logo-white.png',
      );
      expect(find.text('Verified Cebu Fleet').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(
        find.text('Google Map Pickup Linkage').hitTestable(),
        findsOneWidget,
      );
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(
        find.text('Instant GCash Checkout & Live Chat').hitTestable(),
        findsOneWidget,
      );
      await tester.tap(find.text('Get Started'));
      await tester.pumpAndSettle();
      expect(session.hasSeenOnboarding, isTrue);
      expect(
        (await SharedPreferences.getInstance()).getBool(
          'rentacarph.onboarded_v1',
        ),
        isTrue,
      );
      expect(router.state.uri.path, '/sign-in');
      await tester.drag(find.byType(ListView), const Offset(0, -360));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View App Introduction'));
      await tester.pumpAndSettle();
      expect(find.text('Verified Cebu Fleet').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/sign-in');
    },
  );

  for (final onboarded in [false, true]) {
    final path = onboarded ? '/sign-in' : '/onboarding';
    testWidgets('Android back prompts before exiting from $path', (
      tester,
    ) async {
      var exits = 0;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemNavigator.pop') exits++;
          return null;
        },
      );
      final (router, _) = await pumpEntry(tester, hasSeenOnboarding: onboarded);
      if (onboarded) {
        router.push<void>('/onboarding');
        await tester.pumpAndSettle();
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(SnackBar), findsNothing);
      }
      expect(router.state.uri.path, path);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Press back again to exit RentaCarPH'), findsOneWidget);
      expect(exits, 0);
      await tester.binding.handlePopRoute();
      expect(exits, 1);
    });
  }

  testWidgets(
    'empty state centers its icon and text in the available viewport',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: FeedbackState('No bookings'))),
      );
      final viewport = tester.getRect(find.byType(FeedbackState));
      final icon = tester.getRect(find.byType(CircleAvatar));
      final message = tester.getRect(find.text('No bookings'));
      expect(icon.center.dx, closeTo(viewport.center.dx, 1));
      expect(message.center.dx, closeTo(viewport.center.dx, 1));
      expect((icon.top + message.bottom) / 2, closeTo(viewport.center.dy, 1));
      expect(
        tester.widget<Text>(find.text('No bookings')).textAlign,
        TextAlign.center,
      );
    },
  );

  testWidgets('waiting with cached data keeps the rendered content', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AsyncContent(
          const AsyncSnapshot.withData(ConnectionState.waiting, 'Cached'),
          (value) => Text(value),
          skeleton: const Text('Loading'),
        ),
      ),
    );
    expect(find.text('Cached'), findsOneWidget);
    expect(find.text('Loading'), findsNothing);
  });
}
