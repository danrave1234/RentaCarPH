import 'package:go_router/go_router.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/config/module_status.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/attachment_picker.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/curved_crimson_header.dart';
import '../../../core/widgets/header_actions.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/php_format.dart';
import '../../../core/widgets/skeletons.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/booking_model.dart';
import '../../../data/repositories/booking_repository.dart';
import '../../../data/services/supabase_service.dart';
import '../../view_models/renter_view_models.dart';
import '../chat/chat_room_screen.dart';
import '../map/map_linkage_screen.dart';
import 'handover_checklist.dart';
import 'pickup_pass_and_agreement.dart';
import 'simulated_gcash_sheet.dart';

class BookingsScreen extends StatelessWidget {
  const BookingsScreen({super.key});
  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: HeaderScaffold(
      header: const CurvedCrimsonHeader(
        'My Bookings',
        subtitle: 'Track upcoming, active, and past Cebu rentals.',
        maxTextLines: 1,
        actions: MainHeaderActions(),
        footer: Material(
          color: Colors.white,
          borderRadius: BorderRadius.all(Radius.circular(24)),
          child: TabBar(
            labelColor: crimson,
            unselectedLabelColor: muted,
            dividerColor: Colors.transparent,
            indicatorSize: TabBarIndicatorSize.tab,
            indicator: BoxDecoration(
              color: roseTint,
              borderRadius: BorderRadius.all(Radius.circular(24)),
            ),
            tabs: [
              Tab(
                child: Text('Upcoming & Active', textAlign: TextAlign.center),
              ),
              Tab(
                child: Text(
                  'Completed & Cancelled',
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
      body: LiveSection<List<Booking>>(
        load: context.read<BookingRepository>().watchBookings,
        skeleton: const SkeletonList(BookingCardSkeleton()),
        builder: (rows) => TabBarView(
          children: [
            for (final closed in [false, true])
              Builder(
                builder: (context) {
                  final items = rows.where((b) => b.closed == closed).toList();
                  if (closed) {
                    items.sort((a, b) => b.end.compareTo(a.end));
                  }
                  return HeaderScrollPage(
                    child: RefreshIndicator(
                      onRefresh: () async {
                        final repo = context.read<BookingRepository>();
                        repo.cache.invalidate('bookings:${repo.db.uid}');
                      },
                      child: items.isEmpty
                          ? FeedbackState(
                              closed
                                  ? 'No past bookings yet.'
                                  : 'Your upcoming rentals will appear here.',
                              icon: TablerIcons.calendar_check,
                            )
                          : ListView.builder(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: responsivePadding(context),
                              itemCount: items.length,
                              itemBuilder: (_, i) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _BookingCard(items[i]),
                              ),
                            ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    ),
  );
}

class _BookingCard extends StatelessWidget {
  final Booking b;
  const _BookingCard(this.b);

  Future<void> cancel(BuildContext context) async {
    final repo = context.read<BookingRepository>();
    final account = context.read<AccountViewModel?>();
    final messenger = ScaffoldMessenger.of(context);
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => SafeArea(
        top: false,
        child: _CancellationSheet((reason) async {
          final result = await repo.cancelBooking(b.id, reason);
          account?.refresh();
          if (messenger.mounted) {
            messenger.showSnackBar(
              SnackBar(
                content: Text(
                  result['refund_requested'] == true
                      ? 'Booking cancelled. Your refund request is under review.'
                      : 'Booking cancelled.',
                ),
              ),
            );
          }
        }),
      ),
    );
  }

  Future<void> action(BuildContext context, String type) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => SafeArea(top: false, child: _BookingAction(b, type)),
    );
    if (saved == true && context.mounted) {
      context.read<AccountViewModel>().refresh();
      notice(context, switch (type) {
        'Request Extension' => 'Extension request submitted.',
        'Report Incident' => 'Incident reported.',
        _ => 'Review saved.',
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final vehicle = b.vehicle;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(b.reference, style: const TextStyle(color: muted)),
              StatusPill(b.status),
            ],
          ),
          SectionTitle(vehicle?.title ?? 'Rental'),
          Text('Pickup · ${dateLabel(b.pickup)}'),
          Text('Return · ${dateLabel(b.end)}'),
          Text(b.address),
          const Divider(),
          if (const {
            'confirmed',
            'ongoing',
            'completed',
          }.contains(b.status)) ...[
            OutlinedButton.icon(
              onPressed: () => showHandoverChecklist(
                context,
                context.read<BookingRepository>(),
                b,
              ),
              icon: const Icon(TablerIcons.list_check),
              label: const Text('Handover Checklist'),
            ),
            OutlinedButton.icon(
              onPressed: () => showQrPickupPassSheet(context, b),
              icon: const Icon(TablerIcons.qrcode),
              label: const Text('QR Pickup Pass'),
            ),
            ActionButton(
              'Rental Agreement PDF',
              TablerIcons.file_type_pdf,
              () => RentalAgreementPdfService.open(
                context,
                context.read<BookingRepository>(),
                b,
              ),
            ),
          ],
          if (b.pendingPayment)
            ActionButton(
              'Resume payment',
              TablerIcons.credit_card,
              () => resumePayment(context, b.id),
            ),
          Wrap(
            spacing: 6,
            children: [
              if (vehicle != null)
                TextButton.icon(
                  onPressed: () => directions(context, vehicle),
                  icon: const Icon(TablerIcons.directions),
                  label: const Text('Get Directions'),
                ),
              TextButton.icon(
                onPressed: () => openChat(context, b.vendorId, bookingId: b.id),
                icon: const Icon(TablerIcons.message),
                label: const Text('Message Vendor'),
              ),
              if (b.confirmed)
                OutlinedButton(
                  onPressed: () => action(context, 'Request Extension'),
                  child: const Text('Request Extension'),
                ),
              if (b.status == 'pending' ||
                  (b.status == 'confirmed' && b.pickup.isAfter(DateTime.now())))
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                    side: BorderSide(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  onPressed: () => cancel(context),
                  child: const Text('Cancel Booking'),
                ),
              OutlinedButton(
                onPressed: () {
                  if (ModuleStatus.incidentsUnderConstruction) {
                    context.push('/incidents');
                  } else {
                    action(context, 'Report Incident');
                  }
                },
                child: const Text('Report Incident'),
              ),
              if (b.status == 'completed')
                OutlinedButton(
                  onPressed: () {
                    if (ModuleStatus.reviewsUnderConstruction) {
                      context.push('/reviews');
                    } else {
                      action(context, 'Write Review');
                    }
                  },
                  child: const Text('Write Review'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CancellationSheet extends StatefulWidget {
  const _CancellationSheet(this.cancel);

  final Future<void> Function(String) cancel;

  @override
  State<_CancellationSheet> createState() => _CancellationSheetState();
}

class _CancellationSheetState extends State<_CancellationSheet> {
  String? _reason;
  String _note = '';

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      18,
      0,
      18,
      24 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Cancel Booking'),
        const Text('Why are you cancelling this booking?'),
        gap,
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final reason in const [
              'Change of travel plans',
              'Picked wrong dates',
              'Switching to another vehicle',
              'Other',
            ])
              ChoiceChip(
                label: Text(reason),
                selected: reason == _reason,
                onSelected: (selected) =>
                    setState(() => _reason = selected ? reason : null),
              ),
          ],
        ),
        gap,
        TextField(
          decoration: const InputDecoration(labelText: 'Optional note'),
          maxLines: 2,
          maxLength: 240,
          onChanged: (value) => _note = value,
        ),
        gap,
        ActionButton(
          'Confirm Cancellation',
          TablerIcons.calendar_x,
          _reason == null
              ? null
              : () async {
                  final reason = [
                    _reason!,
                    if (_note.trim().isNotEmpty) _note.trim(),
                  ].join(' — ');
                  await widget.cancel(reason);
                  if (context.mounted) Navigator.pop(context);
                },
        ),
      ],
    ),
  );
}

class _BookingAction extends StatefulWidget {
  final Booking booking;
  final String type;
  const _BookingAction(this.booking, this.type);
  @override
  State<_BookingAction> createState() => _BookingActionState();
}

class _BookingActionState extends State<_BookingAction> {
  late DateTime end;
  String title = '', details = '', incidentType = 'damaged_vehicle';
  int rating = 5;
  Attachment? evidence;
  @override
  void initState() {
    super.initState();
    end = widget.booking.end.add(const Duration(days: 1));
  }

  Future<void> save() async {
    final repo = context.read<BookingRepository>();
    final b = widget.booking;
    switch (widget.type) {
      case 'Request Extension':
        await repo.extend(b, end);
      case 'Report Incident':
        if (title.trim().isEmpty || details.trim().isEmpty) {
          throw const FormatException(
            'Enter a title and describe the incident.',
          );
        }
        await repo.incident(b, incidentType, title, details, evidence);
      default:
        if (await repo.existingReview(b.id) != null) {
          throw const FormatException('You already reviewed this rental.');
        }
        await repo.review(b, rating, details);
    }
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      18,
      0,
      18,
      24 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(widget.type),
        Text(widget.booking.reference),
        gap,
        if (widget.type == 'Request Extension') ...[
          Text('Current return · ${dateLabel(widget.booking.end)}'),
          DateSelector(
            label: 'Requested return',
            value: end,
            earliest: widget.booking.end.add(const Duration(minutes: 1)),
            onChanged: (value) => setState(() => end = value),
          ),
          Text(
            'Additional rental · ${php(RentalQuote.calculate(widget.booking.rate, 0, widget.booking.end, end).total)}',
          ),
        ] else if (widget.type == 'Report Incident') ...[
          DropdownButtonFormField<String>(
            initialValue: incidentType,
            decoration: const InputDecoration(labelText: 'Incident type'),
            items: [
              for (final t in [
                'damaged_vehicle',
                'stolen_vehicle',
                'late_return',
                'car_update',
              ])
                DropdownMenuItem(value: t, child: Text(pretty(t))),
            ],
            onChanged: (v) => setState(() => incidentType = v!),
          ),
          gap,
          TextField(
            onChanged: (s) => title = s,
            decoration: const InputDecoration(labelText: 'Title'),
          ),
          gap,
          TextField(
            onChanged: (s) => details = s,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Incident details'),
          ),
          gap,
          ActionButton(
            evidence?.name ?? 'Attach photo or PDF',
            TablerIcons.paperclip,
            () async {
              final f = await pickAttachment(context);
              if (f != null && mounted) setState(() => evidence = f);
            },
          ),
        ] else ...[
          Wrap(
            children: [
              for (var star = 1; star <= 5; star++)
                IconButton(
                  tooltip: '$star stars',
                  onPressed: () => setState(() => rating = star),
                  icon: Icon(
                    star <= rating ? TablerIcons.star_filled : TablerIcons.star,
                    color: Colors.amber.shade800,
                  ),
                ),
            ],
          ),
          TextField(
            onChanged: (s) => details = s,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Your review'),
          ),
        ],
        gap,
        ActionButton('Submit', TablerIcons.check, save),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}
