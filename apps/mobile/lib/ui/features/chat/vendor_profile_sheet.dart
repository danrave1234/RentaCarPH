import 'package:intl/intl.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/cebu_time.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/php_format.dart';
import '../../../core/widgets/skeletons.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/chat_model.dart';
import 'vendor_avatar.dart';

Future<void> showVendorProfile(
  BuildContext context, {
  required Future<ChatVendorProfile> Function() load,
  Future<ChatVendorProfile>? initialLoad,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => _VendorProfileSheet(load: load, initialLoad: initialLoad),
);

class _VendorProfileSheet extends StatefulWidget {
  final Future<ChatVendorProfile> Function() load;
  final Future<ChatVendorProfile>? initialLoad;
  const _VendorProfileSheet({required this.load, this.initialLoad});

  @override
  State<_VendorProfileSheet> createState() => _VendorProfileSheetState();
}

class _VendorProfileSheetState extends State<_VendorProfileSheet> {
  late Future<ChatVendorProfile> profile = widget.initialLoad ?? widget.load();

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: inset,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('Vendor Profile'),
          gap,
          FutureBuilder<ChatVendorProfile>(
            future: profile,
            builder: (_, snapshot) => AsyncContent(
              snapshot,
              _details,
              skeleton: const ProfileCardSkeleton(),
              retry: () => setState(() => profile = widget.load()),
            ),
          ),
        ],
      ),
    ),
  );

  Future<void> _callVendor(String number) async {
    try {
      if (await launchUrl(
        Uri(scheme: 'tel', path: number),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (_) {
      // Devices without a dialer may throw instead of returning false.
    }
    if (mounted) notice(context, 'Could not open the phone dialer.');
  }

  Widget _details(ChatVendorProfile p) {
    final registered = p.registeredAt;
    final phone = p.businessPhone?.trim() ?? '';
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    final number = phone.startsWith('+') ? '+$digits' : digits;
    final fields = {
      'Business email': p.businessEmail,
      'Business phone': p.businessPhone,
      'Business address': p.businessAddress,
      'Business description': p.description,
      'Registered': registered == null
          ? null
          : DateFormat.yMMMd().format(cebuWallClock(registered)),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          color: rose,
          child: Column(
            children: [
              VendorAvatar(
                logoUrl: p.logoUrl,
                ownerAvatarUrl: p.ownerAvatarUrl,
                size: 76,
              ),
              gap,
              SectionTitle(p.businessName),
              if (p.ownerName case final owner?) Text('Owner · $owner'),
              const SizedBox(height: 8),
              StatusPill(
                p.verificationStatus,
                label: '${pretty(p.verificationStatus)} Vendor',
              ),
            ],
          ),
        ),
        for (final field in fields.entries)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(field.key),
            onTap: field.key == 'Business phone' && digits.isNotEmpty
                ? () => _callVendor(number)
                : null,
            trailing: field.key == 'Business phone' && digits.isNotEmpty
                ? const Icon(TablerIcons.phone, semanticLabel: 'Call vendor')
                : null,
            subtitle: Text(
              field.value?.trim().isNotEmpty == true
                  ? field.value!
                  : 'Not provided',
            ),
          ),
        if (p.bookingRef case final reference?) ...[
          const SectionTitle('Linked Booking'),
          gap,
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionTitle(reference),
                if (p.vehicleTitle case final vehicle?) Text(vehicle),
                if (p.plateNumber case final plate?) Text('Plate · $plate'),
                if (p.pickupAt case final pickup?)
                  Text('Pickup · ${dateLabel(pickup)}'),
                if (p.returnAt case final end?)
                  Text('Return · ${dateLabel(end)}'),
                if (p.bookingStatus case final status?) StatusPill(status),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
