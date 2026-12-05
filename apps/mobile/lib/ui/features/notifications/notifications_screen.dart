import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/config/cebu_time.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/curved_crimson_header.dart';
import '../../../core/widgets/php_format.dart';
import '../../../core/widgets/skeletons.dart';
import '../../../data/models/notification_model.dart';
import '../../../data/repositories/chat_notification_repository.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});
  IconData icon(RenterNotification n) {
    final value = '${n.icon} ${n.title}'.toLowerCase();
    if (value.contains('extension') || value.contains('calendar_plus')) {
      return Icons.more_time;
    }
    if (value.contains('payment') || value.contains('wallet')) {
      return Icons.account_balance_wallet_outlined;
    }
    if (value.contains('driver') || value.contains('car ')) {
      return Icons.directions_car;
    }
    if (value.contains('reminder')) return Icons.alarm;
    if (value.contains('confirmed') || value.contains('calendar_check')) {
      return Icons.event_available;
    }
    if (value.contains('message')) return Icons.chat_outlined;
    return Icons.notifications_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<ChatNotificationRepository>();
    return HeaderScaffold(
      header: const CurvedCrimsonHeader(
        'Notifications',
        back: true,
        compact: true,
      ),
      body: LiveSection<List<RenterNotification>>(
        load: repo.notifications,
        skeleton: const SkeletonList(NotificationTileSkeleton()),
        builder: (rows) {
          if (rows.isEmpty) {
            return const FeedbackState(
              'You’re all caught up.',
              icon: Icons.notifications_none,
            );
          }
          final today = DateUtils.dateOnly(cebuWallClock(DateTime.now())),
              yesterday = DateTime(today.year, today.month, today.day - 1);
          final groups = <String, List<RenterNotification>>{
            'Today': [],
            'Yesterday': [],
            'Earlier': [],
          };
          for (final n in rows) {
            final day = cebuWallClock(n.time);
            groups[DateUtils.isSameDay(day, today)
                    ? 'Today'
                    : DateUtils.isSameDay(day, yesterday)
                    ? 'Yesterday'
                    : 'Earlier']!
                .add(n);
          }
          return ListView(
            padding: inset,
            children: [
              for (final g in groups.entries)
                if (g.value.isNotEmpty) ...[
                  SectionTitle(g.key),
                  gap,
                  for (final n in g.value)
                    Card(
                      color: Colors.white,
                      child: ExpansionTile(
                        key: PageStorageKey(n.id),
                        leading: Badge(
                          isLabelVisible: !n.read,
                          child: CircleAvatar(
                            backgroundColor: rose,
                            child: Icon(icon(n), color: red),
                          ),
                        ),
                        title: Text(
                          n.title,
                          style: TextStyle(
                            fontWeight: n.read
                                ? FontWeight.w500
                                : FontWeight.w800,
                          ),
                        ),
                        subtitle: Text(dateLabel(n.time)),
                        onExpansionChanged: (open) async {
                          if (open && !n.read) {
                            try {
                              await repo.markRead(n.id);
                            } catch (e) {
                              if (context.mounted) notice(context, friendly(e));
                            }
                          }
                        },
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(n.body),
                            ),
                          ),
                        ],
                      ),
                    ),
                  gap,
                ],
            ],
          );
        },
      ),
    );
  }
}
