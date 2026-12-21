import 'package:go_router/go_router.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/cache/query_cache.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/curved_crimson_header.dart';
import '../../../core/widgets/header_actions.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/php_format.dart';
import '../../../core/widgets/skeletons.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/vehicle_card.dart';
import '../../../data/models/booking_model.dart';
import '../../../data/models/profile_model.dart';
import '../../../data/models/vehicle_model.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/booking_repository.dart';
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

  void syncDates() {
    final browse = context.read<BrowseViewModel>();
    if (browse.pickup != pickup || browse.end != end) browse.dates(pickup, end);
  }

  @override
  Widget build(BuildContext context) {
    final uid = context.read<SessionViewModel>().userId;
    return StreamBuilder<Profile>(
      stream: context.read<AuthRepository>().profile(),
      initialData: context.read<QueryCache>().peekStream<Profile>(
        'profile:$uid',
      ),
      builder: (_, snapshot) {
        final profile = snapshot.data;
        final name = profile?.name.trim().split(RegExp(r'\s+')).first;
        return HeaderScaffold(
          header: CurvedCrimsonHeader(
            'Hello, ${name == null || name.isEmpty ? 'Renter' : name}',
            maxTextLines: 1,
            actions: const MainHeaderActions(),
          ),
          body: rentalList(profile),
        );
      },
    );
  }

  Widget rentalList(Profile? profile) => RefreshIndicator(
    onRefresh: () async {
      final repo = context.read<VehicleRepository>();
      repo.cache.invalidate(repo.searchKey(pickup, end));
      repo.cache.invalidate('bookings:${repo.db.uid}');
      repo.cache.invalidate('profile:${repo.db.uid}');
      repo.cache.invalidate('notifications:${repo.db.uid}');
      setState(load);
      await featured;
    },
    child: ResponsiveListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 4,
          children: [
            const SectionTitle('Plan your rental'),
            if (profile != null)
              StatusPill(
                profile.status,
                label: 'KYC · ${pretty(profile.status)}',
              ),
          ],
        ),
        const SizedBox(height: 8),
        RentalDates(
          pickup,
          end,
          (a, b) => setState(() {
            pickup = a;
            end = b;
            syncDates();
            load();
          }),
          compact: true,
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: () {
                      context.read<BrowseViewModel>().dates(pickup, end);
                      context.go('/browse');
                    },
                    icon: const Icon(TablerIcons.search, size: 18),
                    label: const Text('Find vehicles'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: () => context.push('/map'),
                    icon: const Icon(TablerIcons.map, size: 18),
                    label: const Text('Pickup map'),
                  ),
                ),
              ],
            ),
          ),
        ),
        gap,
        const SectionTitle('Featured Cebu vehicles'),
        const SizedBox(height: 8),
        FutureBuilder(
          key: ValueKey((pickup, end)),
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
                  icon: TablerIcons.car,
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
                          child: VehicleCard(
                            car,
                            beforeOpen: syncDates,
                            photoHeight: 125,
                          ),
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
        LiveSection<List<Booking>>(
          load: context.read<BookingRepository>().watchBookings,
          skeleton: const Padding(
            padding: EdgeInsets.only(top: 12),
            child: ShimmerBox(height: 52, radius: 14),
          ),
          builder: (rows) {
            final active = rows
                .where(
                  (b) =>
                      b.confirmed &&
                      (b.end.isAfter(DateTime.now()) || b.status == 'ongoing'),
                )
                .firstOrNull;
            if (active == null) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Panel(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Material(
                  color: Colors.transparent,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: const Icon(TablerIcons.key, color: red),
                    title: Text(active.vehicle?.title ?? active.reference),
                    subtitle: Text(
                      '${pretty(active.status)} · ${dateLabel(active.pickup)}',
                    ),
                    trailing: const Icon(TablerIcons.chevron_right),
                    onTap: () => context.go('/bookings'),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    ),
  );
}
