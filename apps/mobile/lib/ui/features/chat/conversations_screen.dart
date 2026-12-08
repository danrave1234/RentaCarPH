import 'package:go_router/go_router.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/common.dart';
import '../../../core/widgets/curved_crimson_header.dart';
import '../../../core/widgets/header_actions.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/skeletons.dart';
import '../../../data/models/chat_model.dart';
import '../../../data/repositories/chat_notification_repository.dart';
import 'vendor_avatar.dart';

class ConversationsScreen extends StatelessWidget {
  const ConversationsScreen({super.key});
  @override
  Widget build(BuildContext context) => HeaderScaffold(
    header: const CurvedCrimsonHeader(
      'Messages',
      back: true,
      compact: true,
      actions: MainHeaderActions(),
    ),
    body: Builder(builder: _conversations),
  );

  Widget _conversations(BuildContext context) => RefreshIndicator(
    onRefresh: () async {
      try {
        await context.read<ChatNotificationRepository>().refreshConversations();
      } catch (error) {
        if (context.mounted) notice(context, friendly(error));
      }
    },
    child: LiveSection<List<Conversation>>(
      load: context.read<ChatNotificationRepository>().conversations,
      skeleton: const SkeletonList(ConversationTileSkeleton()),
      builder: (rows) => rows.isEmpty
          ? const FeedbackState(
              'Open a vehicle and choose Message Vendor to start a conversation.',
              icon: TablerIcons.messages,
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: responsivePadding(context),
              itemCount: rows.length,
              separatorBuilder: (_, _) => const Divider(),
              itemBuilder: (_, i) {
                final room = rows[i];
                final unreadStyle = room.hasUnread
                    ? const TextStyle(fontWeight: FontWeight.bold)
                    : null;
                return ListTile(
                  leading: Semantics(
                    label: room.hasUnread ? 'Unread conversation' : null,
                    child: Badge(
                      isLabelVisible: room.hasUnread,
                      child: VendorAvatar(
                        logoUrl: room.logoUrl,
                        ownerAvatarUrl: room.ownerAvatarUrl,
                      ),
                    ),
                  ),
                  title: Text(room.name, style: unreadStyle),
                  subtitle: Text(
                    room.lastMessage,
                    style: unreadStyle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(TablerIcons.chevron_right),
                  onTap: () =>
                      context.push('/messages/${room.id}', extra: room.name),
                );
              },
            ),
    ),
  );
}
