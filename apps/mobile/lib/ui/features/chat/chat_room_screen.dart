import 'package:flutter/services.dart';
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
import '../../../data/models/chat_model.dart';
import '../../../data/repositories/chat_notification_repository.dart';
import '../../../data/services/supabase_service.dart';
import 'chat_context_card.dart';
import 'vendor_avatar.dart';
import 'vendor_profile_sheet.dart';

Future<void> openChat(
  BuildContext context,
  String vendor, {
  String? bookingId,
  ChatVehicleContext? vehicleContext,
}) async {
  try {
    final id = await context.read<ChatNotificationRepository>().open(
      vendor,
      bookingId: bookingId,
    );
    if (context.mounted) context.push('/messages/$id', extra: vehicleContext);
  } catch (e) {
    if (context.mounted) notice(context, friendly(e));
  }
}

class ChatRoomScreen extends StatefulWidget {
  final String id;
  final String? title;
  final ChatVehicleContext? vehicleContext;
  const ChatRoomScreen(this.id, this.title, {super.key, this.vehicleContext});
  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final compose = TextEditingController();
  final scroll = ScrollController();
  late Future<ChatVendorProfile> profile = _loadProfile(widget.id);
  bool sending = false;

  Future<ChatVendorProfile> _loadProfile(String id) =>
      context.read<ChatNotificationRepository>().conversationProfile(id);

  @override
  void didUpdateWidget(ChatRoomScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) profile = _loadProfile(widget.id);
  }

  void _openProfile() {
    final id = widget.id;
    final repo = context.read<ChatNotificationRepository>();
    FocusScope.of(context).unfocus();
    showVendorProfile(
      context,
      initialLoad: profile,
      load: () {
        final retry = repo.conversationProfile(id);
        if (mounted && widget.id == id) setState(() => profile = retry);
        return retry;
      },
    );
  }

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
  Widget build(BuildContext context) => FutureBuilder<ChatVendorProfile>(
    key: ValueKey(widget.id),
    future: profile,
    builder: (context, snapshot) => _room(
      context,
      snapshot.data,
      profileLoading: snapshot.connectionState != ConnectionState.done,
    ),
  );

  Widget _room(
    BuildContext context,
    ChatVendorProfile? vendor, {
    required bool profileLoading,
  }) {
    final uid = context.read<SupabaseService>().uid,
        repo = context.read<ChatNotificationRepository>();
    return HeaderScaffold(
      header: CurvedCrimsonHeader(
        widget.title ?? vendor?.businessName ?? 'Messages',
        back: true,
        compact: true,
        actions: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Vendor profile',
              icon: VendorAvatar(
                logoUrl: vendor?.logoUrl,
                ownerAvatarUrl: vendor?.ownerAvatarUrl,
                size: 34,
              ),
              onPressed: _openProfile,
            ),
            const MainHeaderActions(),
          ],
        ),
      ),
      body: Builder(
        builder: (context) => Column(
          children: [
            if (vendor != null ||
                widget.vehicleContext != null ||
                !profileLoading)
              ChatContextCard(
                vendorName:
                    vendor?.businessName ??
                    widget.title ??
                    'your rental partner',
                profile: vendor,
                inquiry: widget.vehicleContext,
              ),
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
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              mainAxisAlignment: mine
                                  ? MainAxisAlignment.end
                                  : MainAxisAlignment.start,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                if (!mine)
                                  IconButton(
                                    tooltip: 'View vendor profile',
                                    icon: VendorAvatar(
                                      logoUrl: vendor?.logoUrl,
                                      ownerAvatarUrl: vendor?.ownerAvatarUrl,
                                      size: 28,
                                    ),
                                    onPressed: _openProfile,
                                  ),
                                Flexible(
                                  child: Container(
                                    constraints: BoxConstraints(
                                      maxWidth:
                                          MediaQuery.sizeOf(context).width *
                                          .76,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(16),
                                      color: mine
                                          ? red
                                          : const Color(0xffe8ebef),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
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
                                            color: mine
                                                ? Colors.white70
                                                : muted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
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
                    child: CallbackShortcuts(
                      bindings: {
                        const SingleActivator(LogicalKeyboardKey.enter): send,
                        const SingleActivator(LogicalKeyboardKey.numpadEnter):
                            send,
                      },
                      child: TextField(
                        controller: compose,
                        maxLines: 1,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => send(),
                        decoration: const InputDecoration(
                          hintText: 'Write a message…',
                        ),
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
