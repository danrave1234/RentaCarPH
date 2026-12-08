import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/curved_crimson_header.dart';
import '../../../core/widgets/header_actions.dart';
import '../../../core/widgets/photo_lightbox.dart';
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
  String? vehicleId,
  ChatVehicleContext? vehicleContext,
}) async {
  try {
    final id = await context.read<ChatNotificationRepository>().open(
      vendor,
      bookingId: bookingId,
      vehicleId: vehicleId,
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
  late Stream<List<ChatMessage>> _messages;
  final _seenUnread = <String>{};
  Attachment? _photo;
  bool sending = false, _pickingPhoto = false;

  @override
  void initState() {
    super.initState();
    _openRoom();
  }

  void _openRoom() {
    final repo = context.read<ChatNotificationRepository>();
    _seenUnread.clear();
    _messages = repo.messages(widget.id);
    unawaited(_markRead(repo, widget.id));
  }

  Future<void> _markRead(ChatNotificationRepository repo, String room) async {
    try {
      await repo.markConversationRead(room);
    } on Exception {
      // Opening the room again will retry the read receipt.
    }
  }

  Future<ChatVendorProfile> _loadProfile(String id) =>
      context.read<ChatNotificationRepository>().conversationProfile(id);

  @override
  void didUpdateWidget(ChatRoomScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) {
      profile = _loadProfile(widget.id);
      _photo = null;
      compose.clear();
      _openRoom();
    }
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
    final photo = _photo;
    final room = widget.id;
    if (sending || (photo == null && text.trim().isEmpty)) return;
    setState(() => sending = true);
    try {
      final repo = context.read<ChatNotificationRepository>();
      if (photo == null) {
        await repo.send(room, text);
      } else {
        await repo.sendAttachment(room, photo, caption: text);
      }
      if (!mounted || widget.id != room) return;
      if (identical(_photo, photo)) setState(() => _photo = null);
      if (compose.text == text) compose.clear();
      if (scroll.hasClients) scroll.jumpTo(scroll.position.minScrollExtent);
    } catch (e) {
      if (mounted) notice(context, friendly(e));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> _pickPhoto() async {
    final room = widget.id;
    setState(() => _pickingPhoto = true);
    try {
      final photo = await Attachment.choose(imageSource: ImageSource.gallery);
      if (mounted && widget.id == room && photo != null) {
        setState(() => _photo = photo);
      }
    } catch (e) {
      if (mounted) notice(context, friendly(e));
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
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
                load: () => _messages,
                skeleton: const SkeletonList(ChatBubbleSkeleton(), count: 1),
                builder: (rows) {
                  final unread = {
                    for (final message in rows)
                      if (message.sender != uid && !message.isRead) message.id,
                  };
                  if (!_seenUnread.containsAll(unread)) {
                    _seenUnread.addAll(unread);
                    final room = widget.id;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted && widget.id == room) {
                        unawaited(_markRead(repo, room));
                      }
                    });
                  }
                  return rows.isEmpty
                      ? const FeedbackState(
                          'Send a message to your rental partner.',
                          icon: TablerIcons.message,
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
                                          if (m.attachmentUrl case final path?)
                                            _AttachmentPhoto(
                                              key: ValueKey(path),
                                              load: () =>
                                                  repo.signedChatAttachmentUrl(
                                                    path,
                                                  ),
                                            ),
                                          if (m.attachmentUrl == null ||
                                              m.body != 'Sent a photo')
                                            Text(
                                              m.body,
                                              style: TextStyle(
                                                color: mine
                                                    ? Colors.white
                                                    : ink,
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
                        );
                },
              ),
            ),
            if (_photo case final photo?)
              Padding(
                padding: responsivePadding(
                  context,
                  base: EdgeInsets.symmetric(horizontal: inset.left),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.memory(
                        photo.bytes,
                        width: 56,
                        height: 56,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        photo.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove photo',
                      onPressed: sending
                          ? null
                          : () => setState(() => _photo = null),
                      icon: const Icon(TablerIcons.x),
                    ),
                  ],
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
                  IconButton(
                    tooltip: 'Attach photo',
                    onPressed: sending || _pickingPhoto ? null : _pickPhoto,
                    icon: const Icon(TablerIcons.photo_plus),
                  ),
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
                    icon: const Icon(TablerIcons.send),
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

class _AttachmentPhoto extends StatefulWidget {
  const _AttachmentPhoto({super.key, required this.load});

  final Future<String> Function() load;

  @override
  State<_AttachmentPhoto> createState() => _AttachmentPhotoState();
}

class _AttachmentPhotoState extends State<_AttachmentPhoto> {
  late Future<String> _url = widget.load();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _url,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return TextButton(
          style: TextButton.styleFrom(backgroundColor: Colors.white),
          onPressed: () => setState(() => _url = widget.load()),
          child: const Text('Retry photo'),
        );
      }
      final url = snapshot.data;
      if (url == null) {
        return const SizedBox.square(
          dimension: 36,
          child: CircularProgressIndicator(),
        );
      }
      return Semantics(
        button: true,
        label: 'Open chat photo',
        child: GestureDetector(
          onTap: () async {
            try {
              final currentUrl = await widget.load();
              if (context.mounted) {
                await showPhotoLightbox(context, [currentUrl]);
              }
            } catch (e) {
              if (context.mounted) notice(context, friendly(e));
            }
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: CachedNetworkImage(
              imageUrl: url,
              width: 220,
              height: 160,
              fit: BoxFit.cover,
              errorWidget: (_, _, _) =>
                  const Icon(TablerIcons.photo_off, color: Colors.grey),
            ),
          ),
        ),
      );
    },
  );
}
