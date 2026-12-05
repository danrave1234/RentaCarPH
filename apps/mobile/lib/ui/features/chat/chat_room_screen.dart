import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/cebu_time.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/curved_crimson_header.dart';
import '../../../core/widgets/header_actions.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/php_format.dart';
import '../../../core/widgets/skeletons.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/chat_model.dart';
import '../../../data/repositories/chat_notification_repository.dart';
import '../../../data/services/supabase_service.dart';
import 'vendor_avatar.dart';

Future<void> openChat(
  BuildContext context,
  String vendor, {
  String? bookingId,
}) async {
  try {
    final id = await context.read<ChatNotificationRepository>().open(
      vendor,
      bookingId: bookingId,
    );
    if (context.mounted) context.push('/messages/$id');
  } catch (e) {
    if (context.mounted) notice(context, friendly(e));
  }
}

class ChatRoomScreen extends StatefulWidget {
  final String id;
  final String? title;
  const ChatRoomScreen(this.id, this.title, {super.key});
  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final compose = TextEditingController();
  final scroll = ScrollController();
  late final profile = widget.title == null
      ? context.read<ChatNotificationRepository>().conversationProfile(
          widget.id,
        )
      : null;
  bool sending = false;
  @override
  void dispose() {
    compose.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> send() async {
    final text = compose.text;
    if (sending || text.trim().isEmpty) return;
    setState(() => sending = true);
    try {
      await context.read<ChatNotificationRepository>().send(widget.id, text);
      if (!mounted) return;
      if (compose.text == text) compose.clear();
      if (scroll.hasClients) scroll.jumpTo(scroll.position.minScrollExtent);
    } catch (e) {
      if (mounted) notice(context, friendly(e));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = context.read<SupabaseService>().uid,
        repo = context.read<ChatNotificationRepository>();
    return HeaderScaffold(
      header: FutureBuilder<ChatVendorProfile>(
        future: profile,
        builder: (_, snapshot) => CurvedCrimsonHeader(
          widget.title ?? snapshot.data?.businessName ?? 'Messages',
          back: true,
          compact: true,
          actions: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Vendor profile',
                color: Colors.white,
                icon: const Icon(Icons.storefront_outlined),
                onPressed: () {
                  FocusScope.of(context).unfocus();
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    showDragHandle: true,
                    builder: (_) => _VendorProfileSheet(
                      load: () => repo.conversationProfile(widget.id),
                    ),
                  );
                },
              ),
              const MainHeaderActions(),
            ],
          ),
        ),
      ),
      body: Builder(
        builder: (context) => Column(
          children: [
            Expanded(
              child: LiveSection<List<ChatMessage>>(
                load: () => repo.messages(widget.id),
                skeleton: const SkeletonList(ChatBubbleSkeleton(), count: 1),
                builder: (rows) => rows.isEmpty
                    ? const FeedbackState(
                        'Send a message to your rental partner.',
                        icon: Icons.chat_outlined,
                      )
                    : ListView.builder(
                        controller: scroll,
                        reverse: true,
                        padding: responsivePadding(context),
                        itemCount: rows.length,
                        itemBuilder: (_, i) {
                          final m = rows[i], mine = m.sender == uid;
                          return Align(
                            alignment: mine
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              constraints: BoxConstraints(
                                maxWidth:
                                    MediaQuery.sizeOf(context).width * .76,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                color: mine ? red : const Color(0xffe8ebef),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    m.body,
                                    style: TextStyle(
                                      color: mine ? Colors.white : ink,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    dateLabel(m.time),
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: mine ? Colors.white70 : muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),
            Padding(
              padding: responsivePadding(
                context,
                base: EdgeInsets.symmetric(
                  horizontal: inset.left,
                  vertical: 10,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: compose,
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        hintText: 'Write a message…',
                      ),
                    ),
                  ),
                  IconButton.filled(
                    tooltip: 'Send message',
                    onPressed: sending ? null : send,
                    icon: const Icon(Icons.send),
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

class _VendorProfileSheet extends StatefulWidget {
  final Future<ChatVendorProfile> Function() load;
  const _VendorProfileSheet({required this.load});

  @override
  State<_VendorProfileSheet> createState() => _VendorProfileSheetState();
}

class _VendorProfileSheetState extends State<_VendorProfileSheet> {
  late Future<ChatVendorProfile> profile = widget.load();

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
                ? const Icon(Icons.phone_outlined, semanticLabel: 'Call vendor')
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
