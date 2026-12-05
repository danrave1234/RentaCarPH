import 'package:cached_network_image/cached_network_image.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/vehicle_model.dart';
import '../theme/app_theme.dart';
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
        Icons.directions_car_filled_rounded,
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
  const VehicleCard(this.vehicle, {super.key, this.beforeOpen});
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
                VehiclePhoto(v.images.firstOrNull),
                const Positioned(
                  right: 12,
                  top: 12,
                  child: Tooltip(
                    message: 'Available for the selected dates',
                    child: StatusPill('available'),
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
                      _spec(Icons.event_seat_outlined, '${v.seats} Seats'),
                      _spec(Icons.tune, v.transmission),
                      _spec(Icons.local_gas_station_outlined, v.fuel),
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
