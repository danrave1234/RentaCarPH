import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:rentacarph_mobile/data/models/notification_model.dart';
import 'package:rentacarph_mobile/data/repositories/chat_notification_repository.dart';
import 'package:rentacarph_mobile/data/services/app_update_service.dart';

class EmptyInbox extends Fake implements ChatNotificationRepository {
  @override
  Stream<List<RenterNotification>> notifications() => const Stream.empty();

  @override
  bool get cachedHasUnreadMessages => false;

  @override
  Stream<bool> hasUnreadMessages() => const Stream.empty();
}

List<SingleChildWidget> headerActionProviders({EmptyInbox? chat}) => [
  Provider<ChatNotificationRepository>(create: (_) => chat ?? EmptyInbox()),
  Provider<AppUpdateService>(
    create: (_) => AppUpdateService(),
    dispose: (_, service) => service.dispose(),
  ),
];
