import 'package:material_ui/material_ui.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:provider/provider.dart';

import '../../../core/cache/query_cache.dart';
import '../../../core/config/cebu_time.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/curved_crimson_header.dart';
import '../../../core/widgets/header_actions.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/php_format.dart';
import '../../../core/widgets/skeletons.dart';
import '../../../core/widgets/update_dialog.dart';
import '../../../data/models/notification_model.dart';
import '../../../data/repositories/chat_notification_repository.dart';
import '../../../data/services/app_update_service.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});
  IconData icon(RenterNotification n) {
    final value = '${n.icon} ${n.title}'.toLowerCase();
    if (value.contains('extension') || value.contains('calendar_plus')) {
      return TablerIcons.clock_plus;
    }
    if (value.contains('payment') || value.contains('wallet')) {
      return TablerIcons.wallet;
    }
    if (value.contains('driver') || value.contains('car ')) {
      return TablerIcons.car;
    }
    if (value.contains('reminder')) return TablerIcons.alarm;
    if (value.contains('confirmed') || value.contains('calendar_check')) {
      return TablerIcons.calendar_check;
    }
    if (value.contains('message')) return TablerIcons.message;
    return TablerIcons.bell;
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<ChatNotificationRepository>();
    final stream = repo.notifications();
    final replay = stream is ReplayQuery<List<RenterNotification>>
        ? stream
        : null;
    return HeaderScaffold(
      header: const CurvedCrimsonHeader(
        'Notifications',
        back: true,
        compact: true,
        actions: MainHeaderActions(),
      ),
      body: StreamBuilder<List<RenterNotification>>(
        stream: stream,
        initialData: replay?.latest,
        builder: (_, snapshot) => ValueListenableBuilder(
          valueListenable: context.read<AppUpdateService>().latestResult,
          builder: (context, result, _) {
            final rows = snapshot.data ?? const <RenterNotification>[];
            final hasUpdate = result != null && result.hasUpdate;
            final feedback = snapshot.hasError
                ? FeedbackState(
                    friendly(snapshot.error!),
                    retry: replay?.refresh,
                  )
                : const FeedbackState(
                    'You’re all caught up.',
                    icon: TablerIcons.bell,
                  );
            if (rows.isEmpty && !hasUpdate) {
              if (snapshot.hasData || snapshot.hasError) return feedback;
              return const SkeletonList(NotificationTileSkeleton());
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
              padding: responsivePadding(context),
              children: [
                if (hasUpdate) ...[_UpdateCard(result), gap],
                if (snapshot.hasError) feedback,
                if (!snapshot.hasData && !snapshot.hasError)
                  const NotificationTileSkeleton(),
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
                                if (context.mounted) {
                                  notice(context, friendly(e));
                                }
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
      ),
    );
  }
}

class _UpdateCard extends StatelessWidget {
  const _UpdateCard(this.result);

  final AppUpdateCheckResult result;

  @override
  Widget build(BuildContext context) {
    final release = result.latest!;
    return Card(
      color: rose,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionTitle('App Update Available'),
            Text('RentaCarPH v${release.version}'),
            if (release.notes.trim().isNotEmpty)
              Text(
                release.notes.trim(),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            gap,
            FilledButton.icon(
              onPressed: () =>
                  showAppUpdateSheet(context, release, result.currentVersion),
              icon: const Icon(TablerIcons.download),
              label: const Text('Update'),
            ),
          ],
        ),
      ),
    );
  }
}
