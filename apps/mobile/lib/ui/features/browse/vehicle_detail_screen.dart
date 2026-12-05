import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/curved_crimson_header.dart';
import '../../../core/widgets/header_actions.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/php_format.dart';
import '../../../core/widgets/skeletons.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/vehicle_card.dart';
import '../../../data/models/profile_model.dart';
import '../../../data/models/vehicle_model.dart';
import '../../../data/repositories/vehicle_repository.dart';
import '../../view_models/renter_view_models.dart';
import '../chat/chat_room_screen.dart';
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
  int page = 0;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context.watch<AccountViewModel>();
    load();
  }

  void load() {
    final repo = context.read<VehicleRepository>();
    car = repo.detail(widget.id);
    reviews = repo.reviews(widget.id);
    reviews.ignore();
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
      future: car,
      initialData: context.read<VehicleRepository>().cache.peek<Vehicle>(
        'vehicle:${widget.id}',
      ),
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
                    itemBuilder: (_, i) => VehiclePhoto(
                      v.images.isEmpty ? null : v.images[i],
                      height: 240,
                    ),
                  ),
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
                  Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          v.vendor,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        if (v.verified) const StatusPill('Verified Vendor'),
                        TextButton.icon(
                          onPressed: () => openChat(context, v.vendorId),
                          icon: const Icon(Icons.chat_bubble_outline),
                          label: const Text('Message Vendor'),
                        ),
                      ],
                    ),
                  ),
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
                    icon: const Icon(Icons.directions),
                    label: const Text('Get Directions'),
                  ),
                  gap,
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
                              icon: Icons.star_border,
                            ),
                          for (final r in rows)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                '★ ${r['rating']}  ·  ${r['profiles']?['full_name'] ?? 'Renter'}',
                              ),
                              subtitle: Text(r['comment'] ?? ''),
                            ),
                        ],
                      ),
                      retry: () => setState(load),
                    ),
                  ),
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
