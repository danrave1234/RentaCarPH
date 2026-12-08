import 'dart:math';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/common.dart';
import '../../../core/widgets/payment_method_logo.dart';
import '../../../core/widgets/php_format.dart';
import '../../../core/widgets/skeletons.dart';
import '../../../data/models/booking_model.dart';
import '../../../data/models/payment_model.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/booking_repository.dart';
import '../../../data/services/local_notification_service.dart';
import '../../view_models/renter_view_models.dart';

Future<void> resumePayment(BuildContext context, String bookingId) async {
  final repo = context.read<BookingRepository>();
  final (booking, payment, profile) = await (
    repo.booking(bookingId, force: true),
    repo.payment(bookingId, force: true),
    context.read<AuthRepository>().profile().first,
  ).wait;
  if (!context.mounted) return;
  if (!booking.pendingPayment || payment.status != 'pending') {
    notice(context, 'This payment is no longer pending.');
    return;
  }
  await showCheckoutSheet(
    context,
    PaymentDraft.resume(booking, payment.reference),
    payment.method,
    profile.phone,
  );
}

Future<void> showCheckoutSheet(
  BuildContext context,
  PaymentDraft draft,
  String method,
  String phone,
) async {
  final result = await showModalBottomSheet<Confirmation>(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    useSafeArea: true,
    builder: (_) =>
        SafeArea(top: false, child: SimulatedGCashSheet(draft, method, phone)),
  );
  if (!context.mounted) return;
  context.read<AccountViewModel>().refresh();
  if (result != null) {
    final alerts = context.read<LocalNotificationService>();
    await alerts.show(
      'confirmed-${result.bookingId}',
      'Booking Confirmed!',
      'Reservation ${result.reference} is ready.',
    );
    if (context.mounted) {
      context.go('/bookings/${result.bookingId}/confirmed', extra: result);
    }
  }
}

class SimulatedGCashSheet extends StatefulWidget {
  final PaymentDraft draft;
  final String method, phone;
  const SimulatedGCashSheet(this.draft, this.method, this.phone, {super.key});
  @override
  State<SimulatedGCashSheet> createState() => _SimulatedGCashSheetState();
}

class _SimulatedGCashSheetState extends State<SimulatedGCashSheet> {
  int stage = -1;
  String? error;
  Future<void> pay() async {
    if (stage >= 0) return;
    final repo = context.read<BookingRepository>();
    final total = Random().nextInt(2000) + 2500;
    setState(() {
      error = null;
      stage = 0;
    });
    try {
      for (var i = 0; i < 3; i++) {
        if (i != 0) setState(() => stage = i);
        await Future<void>.delayed(
          Duration(
            milliseconds: i == 2 ? total - 2 * (total ~/ 3) : total ~/ 3,
          ),
        );
        if (!mounted) return;
      }
      final confirmation = await repo.complete(
        widget.draft.bookingId,
        widget.method,
      );
      if (mounted) Navigator.pop(context, confirmation);
    } catch (e) {
      if (mounted) {
        setState(() {
          error = friendly(e);
          stage = -1;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final brand = switch (widget.method) {
      'gcash' => const Color(0xff0756cc),
      'maya' => const Color(0xff09684f),
      'card' => const Color(0xff24324a),
      _ => const Color(0xff42398d),
    };
    final name = methodLabel(widget.method);
    return PopScope(
      canPop: stage < 0,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: brand,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      PaymentMethodLogo(widget.method),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 24,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Text(
                    'Simulated checkout',
                    style: TextStyle(color: Colors.white),
                  ),
                  const Divider(color: Colors.white38),
                  const Text(
                    'Demo payment amount',
                    style: TextStyle(color: Colors.white),
                  ),
                  Text(
                    php(widget.draft.amount),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 31,
                    ),
                  ),
                  Text(
                    widget.draft.reference,
                    style: const TextStyle(color: Colors.white),
                  ),
                ],
              ),
            ),
            gap,
            if (stage < 0) ...[
              Center(
                child: CustomPaint(
                  size: const Size.square(98),
                  painter: _PaymentQr(widget.draft.reference),
                ),
              ),
              const Text('Demo QR', textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(
                widget.phone.isEmpty
                    ? 'Mobile number unavailable'
                    : widget.phone,
                textAlign: TextAlign.center,
              ),
              const Text(
                'No money will be transferred',
                textAlign: TextAlign.center,
              ),
              gap,
              if (error != null) FeedbackState(error!),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: brand),
                onPressed: pay,
                child: const Text('Confirm payment'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
            ] else
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const ShimmerBox(width: 160, height: 8, radius: 4),
                    gap,
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Text(
                        [
                          'Connecting to payment gateway...',
                          'Verifying $name transfer...',
                          'Confirming reservation...',
                        ][stage],
                        key: ValueKey(stage),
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
}

class _PaymentQr extends CustomPainter {
  final String reference;
  _PaymentQr(this.reference);
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xff172332);
    final random = Random(reference.hashCode);
    final cell = size.width / 25;
    for (int y = 0; y < 21; y++) {
      for (int x = 0; x < 21; x++) {
        final left = x < 7, top = y < 7;
        final finder = (left && top) || (x >= 14 && top) || (left && y >= 14);
        final a = x % 7, b = y % 7;
        final dark = finder
            ? (a == 0 ||
                  b == 0 ||
                  a == 6 ||
                  b == 6 ||
                  (a >= 2 && a <= 4 && b >= 2 && b <= 4))
            : random.nextBool();
        if (dark) {
          canvas.drawRect(
            Rect.fromLTWH(
              (x + 2) * cell,
              (y + 2) * cell,
              cell + .12,
              cell + .12,
            ),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_PaymentQr oldDelegate) =>
      reference != oldDelegate.reference;
}
