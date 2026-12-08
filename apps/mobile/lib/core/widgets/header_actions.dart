import 'package:go_router/go_router.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/models/notification_model.dart';
import '../../data/repositories/chat_notification_repository.dart';
import '../../data/services/app_update_service.dart';
import '../cache/query_cache.dart';

class MainHeaderActions extends StatelessWidget {
  const MainHeaderActions({super.key});

  void _open(BuildContext context, String path) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.state.uri.path != path) router.push(path);
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<ChatNotificationRepository>();
    final notifications = repo.notifications();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Notifications',
          onPressed: () => _open(context, '/notifications'),
          icon: StreamBuilder<List<RenterNotification>>(
            stream: notifications,
            initialData: notifications is ReplayQuery<List<RenterNotification>>
                ? notifications.latest
                : null,
            builder: (context, snapshot) => ValueListenableBuilder(
              valueListenable: context.read<AppUpdateService>().latestResult,
              builder: (_, result, child) => Badge(
                isLabelVisible:
                    result?.hasUpdate == true ||
                    (snapshot.data?.any(
                          (n) => !n.read && n.category != 'message',
                        ) ??
                        false),
                backgroundColor: Colors.amber,
                child: child,
              ),
              child: const Icon(TablerIcons.bell, color: Colors.white),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Messages',
          icon: StreamBuilder<bool>(
            stream: repo.hasUnreadMessages(),
            initialData: repo.cachedHasUnreadMessages,
            builder: (_, snapshot) => Badge(
              isLabelVisible: snapshot.data ?? false,
              backgroundColor: Colors.amber,
              child: const Icon(TablerIcons.message_circle, color: Colors.white),
            ),
          ),
          onPressed: () => _open(context, '/messages'),
        ),
        IconButton(
          tooltip: 'Settings',
          icon: const Icon(TablerIcons.settings, color: Colors.white),
          onPressed: () => _open(context, '/settings'),
        ),
      ],
    );
  }
}
