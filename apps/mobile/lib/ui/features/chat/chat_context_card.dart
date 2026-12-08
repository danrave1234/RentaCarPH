import 'package:go_router/go_router.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/php_format.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/vehicle_card.dart';
import '../../../data/models/chat_model.dart';

class ChatContextCard extends StatelessWidget {
  final String vendorName;
  final ChatVendorProfile? profile;
  final ChatVehicleContext? inquiry;

  const ChatContextCard({
    super.key,
    required this.vendorName,
    this.profile,
    this.inquiry,
  });

  @override
  Widget build(BuildContext context) {
    final booking = profile?.bookingId == null ? null : profile;
    final vehicle =
        profile?.bookedVehicle ?? inquiry ?? profile?.inquiredVehicle;
    return Padding(
      padding: responsivePadding(
        context,
        base: EdgeInsets.symmetric(horizontal: inset.left, vertical: 8),
      ),
      child: booking == null && vehicle == null
          ? Panel(
              color: roseTint,
              child: Row(
                children: [
                  const Icon(TablerIcons.messages, color: crimson, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Direct chat with $vendorName · Ask about Cebu car availability, pickup, or bookings.',
                      style: const TextStyle(color: ink, fontSize: 13),
                    ),
                  ),
                ],
              ),
            )
          : Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (booking != null) ...[
                        const StatusPill('booked', label: 'Booked vehicle'),
                        if (booking.bookingStatus case final status?)
                          StatusPill(status),
                      ] else
                        const StatusPill(
                          'inquiry',
                          label: 'Inquiring about this vehicle',
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      SizedBox(
                        width: 52,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: VehiclePhoto(
                            vehicle?.imageUrl,
                            height: 48,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              vehicle?.title ?? 'Rental vehicle',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: ink,
                              ),
                            ),
                            if (booking != null)
                              Text(
                                [
                                  ?vehicle?.plateNumber,
                                  ?booking.bookingRef,
                                ].join(' · '),
                                style: const TextStyle(
                                  color: muted,
                                  fontSize: 12,
                                ),
                              )
                            else if (vehicle?.dailyRate case final rate?)
                              Text(
                                '${php(rate, decimals: rate % 1 != 0)}/day',
                                style: const TextStyle(
                                  color: crimson,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (booking == null && vehicle != null)
                        TextButton(
                          onPressed: () => context.push<void>(
                            '/vehicles/${vehicle.vehicleId}',
                          ),
                          child: const Text('View car'),
                        ),
                    ],
                  ),
                  if ((booking?.pickupAt, booking?.returnAt) case (
                    final pickup?,
                    final end?,
                  ))
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        '${dateLabel(pickup)} – ${dateLabel(end)}',
                        style: const TextStyle(color: muted, fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}
