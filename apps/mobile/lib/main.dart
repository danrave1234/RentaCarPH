import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter_android/google_maps_flutter_android.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/cache/query_cache.dart';
import 'core/config/supabase_config.dart';
import 'core/theme/app_theme.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/booking_repository.dart';
import 'data/repositories/chat_notification_repository.dart';
import 'data/repositories/vehicle_repository.dart';
import 'data/services/app_update_service.dart';
import 'data/services/local_notification_service.dart';
import 'data/services/supabase_service.dart';
import 'router/app_router.dart';
import 'ui/view_models/renter_view_models.dart';

bool isRecoveryUri(Uri uri) =>
    uri.scheme == 'rentacarph' &&
    uri.host == 'auth' &&
    uri.path == '/recovery' &&
    uri.queryParameters.containsKey('code') &&
    !uri.fragment.contains('access_token') &&
    !uri.queryParameters.containsKey('access_token');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    try {
      final mapsImplementation = GoogleMapsFlutterPlatform.instance;
      if (mapsImplementation is GoogleMapsFlutterAndroid) {
        mapsImplementation.useAndroidViewSurface = true;
        await mapsImplementation.initializeWithRenderer(
          AndroidMapRenderer.latest,
        );
      }
    } catch (error) {
      debugPrint('Google Maps renderer initialization failed: $error');
    }
  }
  final storage = RenterSessionStorage();
  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.anonKey,
    authOptions: FlutterAuthClientOptions(
      localStorage: storage,
      detectSessionInUriPredicate: isRecoveryUri,
    ),
  );
  final db = SupabaseService(Supabase.instance.client);
  final preferences = await SharedPreferences.getInstance();
  final onboarded =
      preferences.getBool(SessionViewModel.onboardingKey) ?? false;
  runApp(
    MultiProvider(
      providers: [
        Provider(
          create: (_) => QueryCache(),
          dispose: (_, cache) => cache.clear(),
        ),
        Provider.value(value: db),
        Provider(
          create: (_) => AppUpdateService(),
          dispose: (_, service) => service.dispose(),
        ),
        Provider(
          create: (c) => AuthRepository(db, storage, c.read<QueryCache>()),
        ),
        Provider(create: (c) => BookingRepository(db, c.read<QueryCache>())),
        Provider(create: (c) => VehicleRepository(db, c.read<QueryCache>())),
        Provider(
          create: (c) => ChatNotificationRepository(db, c.read<QueryCache>()),
        ),
        Provider(
          create: (c) =>
              LocalNotificationService(c.read<ChatNotificationRepository>()),
        ),
        ChangeNotifierProvider(
          create: (c) => SessionViewModel(
            db.client,
            c.read<LocalNotificationService>(),
            c.read<QueryCache>(),
            hasSeenOnboarding: onboarded,
            sessionStorage: storage,
          ),
        ),
        ChangeNotifierProvider(create: (_) => AccountViewModel()),
      ],
      child: const RentaCarApp(),
    ),
  );
}

class RentaCarApp extends StatefulWidget {
  const RentaCarApp({super.key});
  @override
  State<RentaCarApp> createState() => _RentaCarAppState();
}

class _RentaCarAppState extends State<RentaCarApp> with WidgetsBindingObserver {
  late final GoRouter router;
  DateTime? pausedAt;
  @override
  void initState() {
    super.initState();
    router = renterRouter(context.read<SessionViewModel>());
    WidgetsBinding.instance.addObserver(this);
    unawaited(context.read<SessionViewModel>().resumeNotifications());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      pausedAt ??= DateTime.now();
      context.read<SessionViewModel>().pauseNotifications();
    }
    if (state == AppLifecycleState.resumed) {
      unawaited(context.read<SessionViewModel>().resumeNotifications());
      final start = pausedAt;
      pausedAt = null;
      if (start != null &&
          DateTime.now().difference(start) > const Duration(seconds: 60)) {
        context.read<QueryCache>().refreshStaleStreams();
        context.read<AccountViewModel>().refresh();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final uid = context.select((SessionViewModel s) => s.userId);
    return MaterialApp.router(
      title: 'RentaCarPH',
      debugShowCheckedModeBanner: false,
      theme: renterTheme(),
      routerConfig: router,
      builder: (context, child) => ChangeNotifierProvider(
        key: ValueKey(uid),
        create: (_) => BrowseViewModel(
          context.read<VehicleRepository>(),
          context.read<AccountViewModel>(),
        ),
        child: child!,
      ),
    );
  }
}
