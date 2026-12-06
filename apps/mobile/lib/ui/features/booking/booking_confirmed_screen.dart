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
import '../../../data/models/booking_model.dart';
import '../../../data/models/payment_model.dart';
import '../../../data/repositories/booking_repository.dart';
import '../../view_models/renter_view_models.dart';
import '../chat/chat_room_screen.dart';
import '../map/map_linkage_screen.dart';
import 'pickup_pass_and_agreement.dart';

class BookingConfirmedScreen extends StatefulWidget {
  final String id;
  final Confirmation? confirmation;
  const BookingConfirmedScreen(this.id, this.confirmation, {super.key});
  @override
  State<BookingConfirmedScreen> createState() => _BookingConfirmedScreenState();
}

class _BookingConfirmedScreenState extends State<BookingConfirmedScreen> {
  late Future<(Booking, Payment)> receipt;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context.watch<AccountViewModel>();
    load();
  }

  (Booking, Payment)? get cachedReceipt {
    final cache = context.read<BookingRepository>().cache;
    final b = cache.peek<Booking>('booking:${widget.id}');
    final p = cache.peek<Payment>('payment:${widget.id}');
    return b == null || p == null ? null : (b, p);
  }

  void load() {
    final repo = context.read<BookingRepository>();
    receipt = (repo.booking(widget.id), repo.payment(widget.id)).wait;
  }

  @override
  Widget build(BuildContext context) => HeaderScaffold(
    header: const CurvedCrimsonHeader(
      'Booking receipt',
      back: true,
      compact: true,
      actions: MainHeaderActions(),
    ),
    body: FutureBuilder(
      future: receipt,
      initialData: cachedReceipt,
      builder: (_, s) => AsyncContent(
        s,
        (data) {
          final (b, p) = data;
          final v = b.vehicle;
          return ResponsiveListView(
            children: [
              Icon(
                p.status == 'paid' ? Icons.check_circle : Icons.receipt_long,
                color: p.status == 'paid' ? Colors.green : muted,
                size: 60,
              ),
              gap,
              Center(
                child: SectionTitle(
                  p.status == 'paid' ? 'Booking Confirmed!' : pretty(p.status),
                ),
              ),
              Center(child: Text(b.reference)),
              gap,
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionTitle(v?.title ?? 'Rental'),
                    gap,
                    Text('Pickup · ${dateLabel(b.pickup)}'),
                    Text('Return · ${dateLabel(b.end)}'),
                    gap,
                    Text(b.address),
                    const Divider(),
                    Text('Payment reference · ${p.reference}'),
                    Text('${methodLabel(p.method)} · ${pretty(p.status)}'),
                    SectionTitle(php(p.amount)),
                  ],
                ),
              ),
              gap,
              OutlinedButton.icon(
                onPressed: () => showQrPickupPassSheet(context, b),
                icon: const Icon(Icons.qr_code),
                label: const Text('QR Pickup Pass'),
              ),
              ActionButton(
                'Rental Agreement PDF',
                Icons.picture_as_pdf_outlined,
                () => RentalAgreementPdfService.open(
                  context,
                  context.read<BookingRepository>(),
                  b,
                  payment: p,
                ),
              ),
              if (v != null)
                FilledButton.icon(
                  onPressed: () => directions(context, v),
                  icon: const Icon(Icons.directions),
                  label: const Text('Get Directions'),
                ),
              OutlinedButton.icon(
                onPressed: () {
                  final room = widget.confirmation?.conversationId;
                  if (room != null) {
                    context.push('/messages/$room');
                  } else {
                    openChat(context, b.vendorId, bookingId: b.id);
                  }
                },
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text('Message Vendor'),
              ),
              TextButton(
                onPressed: () => context.go('/bookings'),
                child: const Text('View bookings'),
              ),
            ],
          );
        },
        skeleton: const SkeletonList(PaymentCardSkeleton(), count: 1),
        retry: () => setState(load),
      ),
    ),
  );
}
