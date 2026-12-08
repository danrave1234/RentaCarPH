import 'package:go_router/go_router.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/config/module_status.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/curved_crimson_header.dart';
import '../../../core/widgets/header_actions.dart';
import '../../../core/widgets/photo_lightbox.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/php_format.dart';
import '../../../core/widgets/skeletons.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/under_construction.dart';
import '../../../core/widgets/vehicle_card.dart';
import '../../../data/models/booked_date_range.dart';
import '../../../data/models/chat_model.dart';
import '../../../data/models/profile_model.dart';
import '../../../data/models/vehicle_model.dart';
import '../../../data/repositories/vehicle_repository.dart';
import '../../view_models/renter_view_models.dart';
import '../chat/chat_room_screen.dart';
import '../chat/vendor_avatar.dart';
import '../chat/vendor_profile_sheet.dart';
import '../map/map_linkage_screen.dart';

class VehicleDetailScreen extends StatefulWidget {
  final String id;
  const VehicleDetailScreen(this.id, {super.key});
  @override
  State<VehicleDetailScreen> createState() => _VehicleDetailScreenState();
}

class _VehicleDetailScreenState extends State<VehicleDetailScreen> {
  late Future<Vehicle> car;
  late Future<List<Json>> reviews;
  late Future<List<BookedDateRange>> availability;
  int page = 0;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context.watch<AccountViewModel>();
    load();
  }

  @override
  void didUpdateWidget(VehicleDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) {
      page = 0;
      load();
    }
  }

  void load() {
    final repo = context.read<VehicleRepository>();
    car = repo.detail(widget.id);
    reviews = repo.reviews(widget.id);
    reviews.ignore();
    availability = repo.bookedRanges(widget.id, allowOffline: false);
    availability.ignore();
  }

  Vehicle? _cachedVehicle() {
    final cache = context.read<VehicleRepository>().cache;
    final id = widget.id;
    return cache.peek<Vehicle>(VehicleRepository.detailKey(id)) ??
        cache.peek<Vehicle>('vehicle:$id');
  }

  @override
  Widget build(BuildContext context) => HeaderScaffold(
    header: const CurvedCrimsonHeader(
      'Vehicle Details',
      back: true,
      compact: true,
      actions: MainHeaderActions(),
    ),
    body: FutureBuilder(
      key: ValueKey(widget.id),
      future: car,
      initialData: _cachedVehicle(),
      builder: (context, s) => AsyncContent(
        s,
        (v) => ListView(
          padding: responsivePadding(context, base: EdgeInsets.zero),
          children: [
            Stack(
              children: [
                SizedBox(
                  height: 240,
                  child: PageView.builder(
                    itemCount: v.images.isEmpty ? 1 : v.images.length,
                    onPageChanged: (i) => setState(() => page = i),
                    itemBuilder: (_, i) {
                      if (v.images.isEmpty) {
                        return const VehiclePhoto(null, height: 240);
                      }
                      return Semantics(
                        button: true,
                        label: 'Open vehicle photo ${i + 1}',
                        child: GestureDetector(
                          onTap: () => showPhotoLightbox(
                            context,
                            v.images,
                            initialPage: i,
                          ),
                          child: VehiclePhoto(v.images[i], height: 240),
                        ),
                      );
                    },
                  ),
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  child: VehicleFavoriteButton(v.id),
                ),
                if (v.images.length > 1)
                  Positioned(
                    bottom: 8,
                    right: 12,
                    child: Chip(
                      label: Text('${page + 1} / ${v.images.length}'),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: inset,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: SectionTitle(v.title)),
                      StatusPill(v.status),
                    ],
                  ),
                  Text('${v.year} · ${v.category} · ${v.plate}'),
                  gap,
                  Text(
                    '${php(v.dailyRate, decimals: false)} / day',
                    style: const TextStyle(
                      color: red,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  gap,
                  FilledButton(
                    onPressed: () => context.push('/checkout/${v.id}'),
                    child: const Text('Continue to Booking Details'),
                  ),
                  gap,
                  _AvailabilityStrip(availability),
                  gap,
                  _RentalPartnerCard(v),
                  gap,
                  const SectionTitle('Specifications'),
                  Text(
                    '${v.seats} Seats   ·   ${v.transmission}   ·   ${v.fuel}',
                  ),
                  if (v.description.isNotEmpty) Text(v.description),
                  gap,
                  const SectionTitle('Cebu pickup point'),
                  Text(v.address),
                  gap,
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox(
                      height: 150,
                      child: PickupMap([v], selected: v, liteMode: true),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => directions(context, v),
                    icon: const Icon(TablerIcons.directions),
                    label: const Text('Get Directions'),
                  ),
                  gap,
                  if (ModuleStatus.reviewsUnderConstruction) ...[
                    const SectionTitle('Reviews'),
                    UnderConstructionCard(
                      title: 'Customer Reviews',
                      subtitle:
                          'Customer reviews and ratings will be available in '
                          'an upcoming milestone.',
                      onTap: () => GoRouter.maybeOf(context)?.push('/reviews'),
                    ),
                  ] else ...[
                    SectionTitle('Reviews (${v.reviewCount})'),
                    FutureBuilder(
                      future: reviews,
                      initialData: context
                          .read<VehicleRepository>()
                          .cache
                          .peek<List<Json>>('reviews:${widget.id}'),
                      builder: (_, snap) => AsyncContent(
                        snap,
                        (rows) => Column(
                          children: [
                            if (rows.isEmpty)
                              const FeedbackState(
                                'No written reviews available.',
                                icon: TablerIcons.star,
                              ),
                            for (final r in rows) _Review(r),
                          ],
                        ),
                        retry: () => setState(load),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        skeleton: const SkeletonList(VehicleDetailSkeleton(), count: 1),
        retry: () => setState(load),
      ),
    ),
  );
}

class _AvailabilityStrip extends StatelessWidget {
  const _AvailabilityStrip(this.availability);

  final Future<List<BookedDateRange>> availability;

  @override
  Widget build(BuildContext context) => Panel(
    color: const Color(0xfff6f3f2),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Availability',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        FutureBuilder(
          future: availability,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Text('Checking availability…');
            }
            if (snapshot.hasError) {
              return const Text('Availability is currently unavailable.');
            }
            final now = DateTime.now();
            final ranges = snapshot.data!
                .where((range) => range.end.isAfter(now))
                .take(3);
            if (ranges.isEmpty) {
              return const Text('Available for upcoming dates');
            }
            final format = DateFormat.MMMd();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Upcoming unavailable dates · Cebu time'),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final range in ranges)
                      Chip(
                        label: Text(
                          range.firstDay == range.lastDay
                              ? format.format(range.firstDay)
                              : '${format.format(range.firstDay)} – ${format.format(range.lastDay)}',
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    ),
  );
}

class _Review extends StatelessWidget {
  const _Review(this.review);

  final Json review;

  @override
  Widget build(BuildContext context) {
    final reply = (review['vendor_reply'] as String?)?.trim() ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            '★ ${review['rating']}  ·  ${review['profiles']?['full_name'] ?? 'Renter'}',
          ),
          subtitle: Text(review['comment'] ?? ''),
        ),
        if (reply.isNotEmpty)
          Panel(
            color: const Color(0xfff6f3f2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Vendor response',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(reply),
              ],
            ),
          ),
      ],
    );
  }
}

class _RentalPartnerCard extends StatelessWidget {
  const _RentalPartnerCard(this.vehicle);

  final Vehicle vehicle;

  @override
  Widget build(BuildContext context) {
    final vendor = vehicle.vendorProfile;
    final status = vendor.verificationStatus;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle('Rental Partner'),
          const SizedBox(height: 4),
          Material(
            color: Colors.transparent,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: VendorAvatar(
                logoUrl: vendor.logoUrl,
                ownerAvatarUrl: vendor.ownerAvatarUrl,
              ),
              title: Text(
                vendor.businessName,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: StatusPill(status, label: '${pretty(status)} Vendor'),
                ),
              ),
              trailing: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'View profile',
                    style: TextStyle(color: muted, fontSize: 12),
                  ),
                  Icon(TablerIcons.chevron_right, color: muted, size: 18),
                ],
              ),
              onTap: () {
                final repo = context.read<VehicleRepository>();
                showVendorProfile(
                  context,
                  load: () async =>
                      (await repo.detail(vehicle.id)).vendorProfile,
                );
              },
            ),
          ),
          TextButton.icon(
            onPressed: () => openChat(
              context,
              vehicle.vendorId,
              vehicleId: vehicle.id,
              vehicleContext: ChatVehicleContext(
                vehicleId: vehicle.id,
                title: vehicle.title,
                imageUrl: vehicle.images.firstOrNull,
                dailyRate: vehicle.dailyRate,
                plateNumber: vehicle.plate,
              ),
            ),
            icon: const Icon(TablerIcons.message_circle),
            label: const Text('Message Vendor'),
          ),
        ],
      ),
    );
  }
}
