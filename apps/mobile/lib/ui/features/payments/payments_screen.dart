import 'package:material_ui/material_ui.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/curved_crimson_header.dart';
import '../../../core/widgets/header_actions.dart';
import '../../../core/widgets/payment_method_logo.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/php_format.dart';
import '../../../core/widgets/refund_details.dart';
import '../../../core/widgets/skeletons.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/payment_model.dart';
import '../../../data/repositories/booking_repository.dart';
import '../booking/simulated_gcash_sheet.dart';

class PaymentsScreen extends StatelessWidget {
  const PaymentsScreen({super.key});
  Future<void> receipt(BuildContext context, Payment p) async {
    final b = await context.read<BookingRepository>().booking(
      p.bookingId,
      force: p.status == 'pending',
    );
    final canResume = p.status == 'pending' && b.pendingPayment;
    if (!context.mounted) return;
    final resume = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: canResume || p.isRefunded,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: inset,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(canResume ? 'Payment pending' : 'Digital receipt'),
              Text(p.reference),
              gap,
              Panel(
                color: rose,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (p.isRefunded) const Text('Original payment'),
                    SectionTitle(php(p.amount)),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          PaymentMethodLogo(p.method),
                          const SizedBox(width: 8),
                          Expanded(child: Text(methodLabel(p.method))),
                        ],
                      ),
                    ),
                    StatusPill(p.status),
                  ],
                ),
              ),
              gap,
              Text('Reservation · ${b.reference}'),
              Text(b.vehicle?.title ?? 'Rental'),
              Text('Pickup · ${b.address}'),
              Text('Issued · ${dateLabel(p.created)}'),
              if (p.paid != null) Text('Paid · ${dateLabel(p.paid!)}'),
              RefundDetails(p),
              gap,
              if (canResume)
                FilledButton(
                  onPressed: () => Navigator.pop(sheet, true),
                  child: const Text('Resume payment'),
                ),
              OutlinedButton(
                onPressed: () => Navigator.pop(sheet),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      ),
    );
    if (resume == true && context.mounted) await resumePayment(context, b.id);
  }

  @override
  Widget build(BuildContext context) => HeaderScaffold(
    header: const CurvedCrimsonHeader(
      'Payments',
      maxTextLines: 1,
      actions: MainHeaderActions(),
      subtitle: 'View rental receipts and payment history.',
    ),
    body: Builder(builder: _payments),
  );

  Widget _payments(BuildContext context) => LiveSection<List<Payment>>(
    load: context.read<BookingRepository>().payments,
    skeleton: const SkeletonList(PaymentCardSkeleton()),
    builder: (rows) => rows.isEmpty
        ? const FeedbackState(
            'Your rental payments will appear here.',
            icon: TablerIcons.wallet,
          )
        : ListView.separated(
            padding: responsivePadding(context),
            itemCount: rows.length,
            separatorBuilder: (_, _) => gap,
            itemBuilder: (_, i) {
              final p = rows[i];
              return InkWell(
                onTap: () async {
                  try {
                    await receipt(context, p);
                  } catch (e) {
                    if (context.mounted) notice(context, friendly(e));
                  }
                },
                child: Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: SectionTitle(php(p.amount))),
                          StatusPill(p.status),
                        ],
                      ),
                      Text(p.reference),
                      Row(
                        children: [
                          PaymentMethodLogo(p.method),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${methodLabel(p.method)} · ${dateLabel(p.created)}',
                              style: const TextStyle(color: muted),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
  );
}
