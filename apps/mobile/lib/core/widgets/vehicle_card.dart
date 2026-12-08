import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/models/vehicle_model.dart';
import '../../data/repositories/vehicle_repository.dart';
import '../cache/query_cache.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'php_format.dart';
import 'skeletons.dart';
import 'status_pill.dart';

class VehiclePhoto extends StatelessWidget {
  final String? url;
  final double height;
  final BoxFit fit;
  const VehiclePhoto(
    this.url, {
    super.key,
    this.height = 180,
    this.fit = BoxFit.contain,
  });
  @override
  Widget build(BuildContext context) {
    final fallback = Center(
      child: Icon(
        TablerIcons.car_filled,
        size: (height * .44).clamp(22, 76),
        color: const Color(0xff9a7070),
      ),
    );
    return Container(
      width: double.infinity,
      height: height,
      color: const Color(0xFFF6F3F2),
      child: url == null || url!.isEmpty
          ? fallback
          : CachedNetworkImage(
              imageUrl: url!,
              fit: fit,
              errorWidget: (_, _, _) => fallback,
              placeholder: (_, _) => ShimmerBox(height: height, radius: 0),
            ),
    );
  }
}

class VehicleCard extends StatelessWidget {
  final Vehicle vehicle;
  final VoidCallback? beforeOpen;
  final bool filteredByDates;
  final double photoHeight;
  const VehicleCard(
    this.vehicle, {
    super.key,
    this.beforeOpen,
    this.filteredByDates = true,
    this.photoHeight = 180,
  });
  @override
  Widget build(BuildContext context) {
    final v = vehicle;
    void open() {
      beforeOpen?.call();
      context.push('/vehicles/${v.id}');
    }

    return Material(
      clipBehavior: Clip.antiAlias,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: line),
      ),
      child: InkWell(
        onTap: open,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              children: [
                VehiclePhoto(v.images.firstOrNull, height: photoHeight),
                Positioned(
                  left: 12,
                  top: 12,
                  child: VehicleFavoriteButton(v.id),
                ),
                Positioned(
                  right: 12,
                  top: 12,
                  child: Tooltip(
                    message: filteredByDates
                        ? 'Available for the selected dates'
                        : pretty(v.status),
                    child: StatusPill(filteredByDates ? 'available' : v.status),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    v.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 20,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    children: [
                      _spec(TablerIcons.armchair, '${v.seats} Seats'),
                      _spec(TablerIcons.adjustments_horizontal, v.transmission),
                      _spec(TablerIcons.gas_station, v.fuel),
                    ],
                  ),
                  const Divider(height: 22),
                  Row(
                    children: [
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: php(v.dailyRate, decimals: false),
                                style: const TextStyle(
                                  color: red,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 18,
                                ),
                              ),
                              const TextSpan(
                                text: ' / day',
                                style: TextStyle(color: muted, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ),
                      FilledButton(
                        onPressed: open,
                        child: const Text('View car'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _spec(IconData icon, String value) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 14, color: muted),
      const SizedBox(width: 3),
      Text(value, style: const TextStyle(color: muted, fontSize: 12)),
    ],
  );
}

class VehicleFavoriteButton extends StatelessWidget {
  const VehicleFavoriteButton(this.vehicleId, {super.key});

  final String vehicleId;

  @override
  Widget build(BuildContext context) {
    final repo = Provider.of<VehicleRepository?>(context);
    if (repo == null) return const SizedBox.shrink();
    final favorites = repo.watchFavoriteIds();
    return StreamBuilder<Set<String>>(
      stream: favorites,
      initialData: favorites is ReplayQuery<Set<String>>
          ? favorites.latest
          : null,
      builder: (context, snapshot) {
        final saved = snapshot.data?.contains(vehicleId) ?? false;
        return IconButton.filled(
          tooltip: saved ? 'Remove from saved vehicles' : 'Save vehicle',
          style: IconButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: red,
          ),
          onPressed: () async {
            try {
              await repo.toggleFavorite(vehicleId);
            } catch (e) {
              if (context.mounted) notice(context, friendly(e));
            }
          },
          icon: Icon(saved ? TablerIcons.heart_filled : TablerIcons.heart),
        );
      },
    );
  }
}
