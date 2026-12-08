import 'package:go_router/go_router.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/curved_crimson_header.dart';
import '../../../core/widgets/header_actions.dart';
import '../../../core/widgets/payment_method_logo.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/php_format.dart';
import '../../../core/widgets/skeletons.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/vehicle_card.dart';
import '../../../data/models/booked_date_range.dart';
import '../../../data/models/booking_model.dart';
import '../../../data/models/payment_model.dart';
import '../../../data/models/profile_model.dart';
import '../../../data/models/vehicle_model.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/booking_repository.dart';
import '../../../data/repositories/vehicle_repository.dart';
import '../../view_models/checkout_view_model.dart';
import '../../view_models/renter_view_models.dart';
import '../profile/kyc_verification_screen.dart';
import 'simulated_gcash_sheet.dart';

class CheckoutScreen extends StatelessWidget {
  final String vehicleId;
  const CheckoutScreen(this.vehicleId, {super.key});
  @override
  Widget build(BuildContext context) {
    final search = context.read<BrowseViewModel>();
    return ChangeNotifierProvider(
      create: (_) => CheckoutViewModel(
        vehicleId,
        context.read<VehicleRepository>(),
        context.read<BookingRepository>(),
        context.read<AuthRepository>(),
        search.pickup,
        search.end,
        context.read<AccountViewModel>(),
      ),
      child: const _CheckoutForm(),
    );
  }
}

class _CheckoutForm extends StatelessWidget {
  const _CheckoutForm();
  Future<void> checkout(BuildContext context) async {
    try {
      final payment = await context.read<CheckoutViewModel>().prepare();
      if (!context.mounted || payment == null) return;
      await showCheckoutSheet(
        context,
        payment.draft,
        payment.method,
        payment.phone,
      );
    } on PostgrestException catch (e) {
      if (!context.mounted) return;
      final kyc = e.message.contains('KYC_REQUIRED');
      if (!kyc &&
          !e.message.contains('BOOKING_CONFLICT') &&
          e.code != '23P01') {
        rethrow;
      }
      final jump = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(
            kyc
                ? 'Document verification required'
                : 'These dates are already booked',
          ),
          content: Text(
            kyc
                ? 'Upload your driver’s license and valid ID. You can book once your documents are verified.'
                : 'Another rental overlaps your dates. Choose new dates or browse other vehicles.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Close'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(kyc ? 'Upload documents' : 'Browse vehicles'),
            ),
          ],
        ),
      );
      if (jump == true && context.mounted) {
        if (kyc) {
          await context.push<void>('/profile/kyc');
        } else {
          context.read<BrowseViewModel>().reload();
          context.go('/browse');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<CheckoutViewModel>();
    final pickup = vm.pickup,
        end = vm.end,
        draft = vm.draft,
        method = vm.method;
    return HeaderScaffold(
      maxBodyWidth: ResponsiveFrame.formWidth,
      header: const CurvedCrimsonHeader(
        'Secure Payment and Booking',
        back: true,
        compact: true,
        actions: MainHeaderActions(),
      ),
      body: FutureBuilder(
        future: vm.vehicle,
        initialData:
            vm.vehicles.cache.peek<Vehicle>(
              VehicleRepository.detailKey(vm.vehicleId),
            ) ??
            vm.vehicles.cache.peek<Vehicle>('vehicle:${vm.vehicleId}'),
        builder: (context, s) => AsyncContent(
          s,
          (v) {
            final q = RentalQuote.calculate(
              v.dailyRate,
              v.cdwRate,
              pickup,
              end,
            );
            return ListView(
              padding: responsivePadding(context),
              children: [
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionTitle('Booking Summary'),
                      gap,
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: VehiclePhoto(v.images.firstOrNull, height: 130),
                      ),
                      gap,
                      Text(
                        v.title,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text('${v.seats} Seats   ·   ${v.transmission}'),
                      Text(v.address),
                    ],
                  ),
                ),
                gap,
                if (draft == null) ...[
                  _Availability(
                    ranges: vm.bookedRanges,
                    loading: vm.checkingAvailability,
                  ),
                  gap,
                  if (!vm.checkingAvailability)
                    IgnorePointer(
                      ignoring: vm.preparing,
                      child: RentalDates(
                        pickup,
                        end,
                        vm.changeDates,
                        selectableDayPredicate: (day) => !vm.bookedRanges.any(
                          (range) => range.containsDay(day),
                        ),
                      ),
                    ),
                  if (vm.datesBooked)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Semantics(
                        liveRegion: true,
                        child: const Text(
                          'Your rental includes booked dates. Choose a pickup and return with no booked days in between.',
                          style: TextStyle(color: crimson),
                        ),
                      ),
                    ),
                ] else
                  Panel(
                    child: Text(
                      '${dateLabel(pickup)} → ${dateLabel(end)}\nUnpaid draft ${draft.reference}',
                    ),
                  ),
                gap,
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SectionTitle('Rental Fees Breakdown'),
                      gap,
                      _fee(
                        'Rental Rate (${q.days} ${q.days == 1 ? 'day' : 'days'})',
                        q.subtotal,
                      ),
                      _fee(
                        'Additional Charges: Collision Damage Waiver (CDW)',
                        q.cdw,
                      ),
                      gap,
                      Panel(
                        color: rose,
                        child: _fee(
                          'Total Amount Payable',
                          draft?.amount ?? q.total,
                        ),
                      ),
                    ],
                  ),
                ),
                gap,
                const SectionTitle('Select Payment Method'),
                gap,
                for (final item in paymentMethods.entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Material(
                      color: method == item.key ? rose : Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: method == item.key ? red : line,
                        ),
                      ),
                      child: ListTile(
                        onTap: vm.preparing
                            ? null
                            : () => vm.selectMethod(item.key),
                        selected: method == item.key,
                        selectedColor: ink,
                        leading: PaymentMethodLogo(item.key),
                        trailing: Icon(
                          method == item.key
                              ? TablerIcons.circle_dot
                              : TablerIcons.circle,
                          color: red,
                        ),
                        title: Text(item.value),
                        subtitle: item.key == 'gcash'
                            ? const Text('Recommended')
                            : null,
                      ),
                    ),
                  ),
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(TablerIcons.lock, color: red),
                  title: Text('Secure simulated payment'),
                  subtitle: Text(
                    'Your reservation is confirmed after payment verification.',
                  ),
                ),
                LiveSection<Profile>(
                  load: vm.auth.profile,
                  builder: (profile) {
                    if (profile.status == 'verified') {
                      return ActionButton(
                        draft == null
                            ? 'Continue to payment'
                            : 'Resume payment',
                        TablerIcons.lock_filled,
                        vm.canPrepare ? () => checkout(context) : null,
                      );
                    }
                    return LiveSection<List<VerificationDocument>>(
                      load: vm.auth.documents,
                      builder: (docs) {
                        // The repository returns newest first, including resubmissions.
                        final submitted =
                            profile.status != 'rejected' &&
                            KycVerificationScreen.types.keys.every((type) {
                              final latest = docs
                                  .where((d) => d.type == type)
                                  .firstOrNull;
                              return latest != null &&
                                  latest.status != 'rejected';
                            });
                        return ActionButton(
                          submitted
                              ? 'View verification status'
                              : 'Verify identity to book',
                          TablerIcons.id_badge_2,
                          () => context.push<void>('/profile/kyc'),
                        );
                      },
                    );
                  },
                ),
              ],
            );
          },
          skeleton: const SkeletonList(CheckoutSkeleton(), count: 1),
          retry: vm.reload,
        ),
      ),
    );
  }

  Widget _fee(String title, num amount) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(child: Text(title)),
        const SizedBox(width: 10),
        Text(
          php(amount),
          style: const TextStyle(fontWeight: FontWeight.w800, color: crimson),
        ),
      ],
    ),
  );
}

class _Availability extends StatelessWidget {
  final List<BookedDateRange> ranges;
  final bool loading;

  const _Availability({required this.ranges, required this.loading});

  @override
  Widget build(BuildContext context) {
    final today = BookedDateRange.dayInCebu(DateTime.now());
    final upcoming = ranges.where((range) => !range.lastDay.isBefore(today));
    final date = DateFormat('MMM d');
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle('Availability'),
          const SizedBox(height: 8),
          const Wrap(
            spacing: 8,
            children: [StatusPill('available'), StatusPill('booked')],
          ),
          const SizedBox(height: 8),
          if (loading)
            const Text('Checking availability…')
          else if (upcoming.isEmpty)
            const Text('All upcoming dates available')
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final range in upcoming)
                  StatusPill(
                    'booked',
                    label: range.firstDay == range.lastDay
                        ? 'Booked: ${date.format(range.firstDay)}'
                        : 'Booked: ${date.format(range.firstDay)} – ${date.format(range.lastDay)}',
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
