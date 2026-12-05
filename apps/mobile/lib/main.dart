import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/supabase_config.dart';
import 'core/theme/app_theme.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/booking_repository.dart';
import 'data/repositories/chat_notification_repository.dart';
import 'data/repositories/vehicle_repository.dart';
import 'data/services/local_notification_service.dart';
import 'data/services/supabase_service.dart';
import 'router/app_router.dart';
import 'ui/view_models/renter_view_models.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = RenterSessionStorage();
  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.anonKey,
    authOptions: FlutterAuthClientOptions(localStorage: storage),
  );
  final db = SupabaseService(Supabase.instance.client);
  final alerts = LocalNotificationService(db.client);
  await alerts.initialize();
  runApp(
    MultiProvider(
      providers: [
        Provider.value(value: db),
        Provider.value(value: alerts),
        Provider(create: (_) => AuthRepository(db, storage)),
        Provider(create: (_) => BookingRepository(db)),
        Provider(create: (_) => VehicleRepository(db)),
        Provider(create: (_) => ChatNotificationRepository(db)),
        ChangeNotifierProvider(
          create: (_) => SessionViewModel(db.client, alerts),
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
  @override
  void initState() {
    super.initState();
    router = renterRouter(context.read<SessionViewModel>());
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<AccountViewModel>().refresh();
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
        create: (_) => BrowseViewModel(context.read<VehicleRepository>()),
        child: child!,
      ),
    );
  }
}
