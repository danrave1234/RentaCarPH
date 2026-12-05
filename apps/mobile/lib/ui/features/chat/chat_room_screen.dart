import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/curved_crimson_header.dart';
import '../../../core/widgets/php_format.dart';
import '../../../core/widgets/skeletons.dart';
import '../../../data/models/chat_model.dart';
import '../../../data/repositories/chat_notification_repository.dart';
import '../../../data/services/supabase_service.dart';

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
  final String id, title;
  const ChatRoomScreen(this.id, this.title, {super.key});
  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final compose = TextEditingController();
  bool sending = false;
  @override
  void dispose() {
    compose.dispose();
    super.dispose();
  }

  Future<void> send() async {
    final text = compose.text;
    if (sending || text.trim().isEmpty) return;
    setState(() => sending = true);
    try {
      await context.read<ChatNotificationRepository>().send(widget.id, text);
      if (mounted && compose.text == text) compose.clear();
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
      header: CurvedCrimsonHeader(widget.title, back: true, compact: true),
      body: SafeArea(
        child: Column(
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
                        reverse: true,
                        padding: inset,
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
              padding: const EdgeInsets.all(10),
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
