import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/cache/query_cache.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/curved_crimson_header.dart';
import '../../../core/widgets/php_format.dart';
import '../../../core/widgets/skeletons.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/vehicle_card.dart';
import '../../../data/models/booking_model.dart';
import '../../../data/models/notification_model.dart';
import '../../../data/models/profile_model.dart';
import '../../../data/models/vehicle_model.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/booking_repository.dart';
import '../../../data/repositories/chat_notification_repository.dart';
import '../../../data/repositories/vehicle_repository.dart';
import '../../view_models/renter_view_models.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<List<Vehicle>> featured;
  late DateTime pickup, end;
  @override
  void initState() {
    super.initState();
    final search = context.read<BrowseViewModel>();
    pickup = search.pickup;
    end = search.end;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context.watch<AccountViewModel>();
    load();
  }

  void load() {
    featured = context.read<VehicleRepository>().search(pickup, end);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: RefreshIndicator(
      onRefresh: () async {
        final repo = context.read<VehicleRepository>();
        repo.cache.invalidate(repo.searchKey(pickup, end));
        repo.cache.invalidate('bookings:${repo.db.uid}');
        repo.cache.invalidate('profile:${repo.db.uid}');
        repo.cache.invalidate('notifications:${repo.db.uid}');
        setState(load);
        await featured;
      },
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          const _HomeHeader(),
          Padding(
            padding: inset,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionTitle('Plan your rental'),
                gap,
                RentalDates(
                  pickup,
                  end,
                  (a, b) => setState(() {
                    pickup = a;
                    end = b;
                    load();
                  }),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: () {
                    context.read<BrowseViewModel>().dates(pickup, end);
                    context.go('/browse');
                  },
                  icon: const Icon(Icons.search),
                  label: const Text('Find available vehicles'),
                ),
                gap,
                InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => context.push('/map'),
                  child: const Panel(
                    color: rose,
                    child: Row(
                      children: [
                        Icon(Icons.map_outlined, size: 35, color: red),
                        SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SectionTitle('Cebu Map Linkage'),
                              Text('Track & locate Cebu pickup points on map'),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right, color: red),
                      ],
                    ),
                  ),
                ),
                gap,
                LiveSection<List<Booking>>(
                  load: context.read<BookingRepository>().watchBookings,
                  skeleton: const BookingCardSkeleton(),
                  builder: (rows) {
                    final active = rows
                        .where(
                          (b) =>
                              b.confirmed &&
                              (b.end.isAfter(DateTime.now()) ||
                                  b.status == 'ongoing'),
                        )
                        .firstOrNull;
                    if (active == null) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Panel(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.key, color: red),
                          title: Text(
                            active.vehicle?.title ?? active.reference,
                          ),
                          subtitle: Text(
                            '${pretty(active.status)} · ${dateLabel(active.pickup)}',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.go('/bookings'),
                        ),
                      ),
                    );
                  },
                ),
                const SectionTitle('Featured Cebu vehicles'),
                gap,
                FutureBuilder(
                  future: featured,
                  initialData: context.read<QueryCache>().peek<List<Vehicle>>(
                    context.read<VehicleRepository>().searchKey(pickup, end),
                  ),
                  builder: (_, s) => AsyncContent(
                    s,
                    (rows) {
                      final cars = rows.where((v) => v.featured).toList();
                      if (cars.isEmpty) {
                        return const FeedbackState(
                          'No featured vehicles for these dates.',
                          icon: Icons.directions_car_outlined,
                        );
                      }
                      return SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final car in cars)
                              Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: SizedBox(
                                  width: 265,
                                  child: VehicleCard(car),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                    skeleton: const Align(
                      alignment: Alignment.centerLeft,
                      child: SizedBox(width: 265, child: VehicleCardSkeleton()),
                    ),
                    retry: () => setState(load),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader();

  @override
  Widget build(BuildContext context) {
    final cache = context.read<QueryCache>();
    final uid = context.read<SessionViewModel>().userId;
    return StreamBuilder<Profile>(
      stream: context.read<AuthRepository>().profile(),
      initialData: cache.peekStream<Profile>('profile:$uid'),
      builder: (_, snapshot) {
        final p = snapshot.data ?? cache.peekStream<Profile>('profile:$uid');
        final name = p?.name.trim().split(RegExp(r'\s+')).first;
        return CurvedCrimsonHeader(
          'Hello, ${name == null || name.isEmpty ? 'Renter' : name}',
          subtitle: 'Where will you drive in Cebu?',
          footer: p != null
              ? StatusPill(p.status, label: 'KYC · ${pretty(p.status)}')
              : snapshot.hasError
              ? const SizedBox.shrink()
              : const Opacity(
                  opacity: .35,
                  child: ShimmerBox(width: 104, height: 24, radius: 12),
                ),
          actions: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              StreamBuilder<List<RenterNotification>>(
                stream: context
                    .read<ChatNotificationRepository>()
                    .notifications(),
                initialData: cache.peekStream<List<RenterNotification>>(
                  'notifications:$uid',
                ),
                builder: (_, s) {
                  final unread =
                      (s.data ??
                              cache.peekStream<List<RenterNotification>>(
                                'notifications:$uid',
                              ))
                          ?.where((n) => !n.read)
                          .length ??
                      0;
                  return IconButton(
                    tooltip: 'Notifications',
                    onPressed: () => context.push('/notifications'),
                    icon: Badge(
                      isLabelVisible: unread > 0,
                      backgroundColor: Colors.amber,
                      child: const Icon(
                        Icons.notifications_none,
                        color: Colors.white,
                      ),
                    ),
                  );
                },
              ),
              IconButton(
                tooltip: 'Messages',
                onPressed: () => context.push('/messages'),
                icon: const Icon(
                  Icons.chat_bubble_outline,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
