import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/curved_crimson_header.dart';
import '../../../core/widgets/skeletons.dart';
import '../../../data/models/chat_model.dart';
import '../../../data/repositories/chat_notification_repository.dart';

class ConversationsScreen extends StatelessWidget {
  const ConversationsScreen({super.key});
  @override
  Widget build(BuildContext context) => HeaderScaffold(
    header: const CurvedCrimsonHeader('Messages', back: true, compact: true),
    body: LiveSection<List<Conversation>>(
      load: context.read<ChatNotificationRepository>().conversations,
      skeleton: const SkeletonList(ConversationTileSkeleton()),
      builder: (rows) => rows.isEmpty
          ? const FeedbackState(
              'Open a vehicle and choose Message Vendor to start a conversation.',
              icon: Icons.forum_outlined,
            )
          : ListView.separated(
              padding: inset,
              itemCount: rows.length,
              separatorBuilder: (_, _) => const Divider(),
              itemBuilder: (_, i) {
                final room = rows[i];
                return ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: rose,
                    child: Icon(Icons.storefront, color: red),
                  ),
                  title: Text(room.name),
                  subtitle: Text(
                    room.lastMessage,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      context.push('/messages/${room.id}', extra: room.name),
                );
              },
            ),
    ),
  );
}
