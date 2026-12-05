import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../models/notification_model.dart';
import '../repositories/chat_notification_repository.dart';

class LocalNotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  final ChatNotificationRepository repository;
  LocalNotificationService(this.repository);
  StreamSubscription<List<RenterNotification>>? _subscription;
  late final Future<void> _initialized = _initialize();
  String? _uid;
  final _shown = <String>{};

  Future<void> _initialize() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_rental_notification'),
      ),
    );
  }

  void bind(String? uid) {
    if (_uid == uid) return;
    _uid = uid;
    _shown.clear();
    unawaited(_subscription?.cancel());
    _subscription = null;
    if (uid == null) return;
    unawaited(_requestPermission());
    Set<String>? previous;
    final boundAt = DateTime.now();
    _subscription = repository.notifications().listen((rows) {
      if (_uid != uid) return;
      final known = previous;
      previous = rows.map((row) => row.id).toSet();
      for (final row in rows) {
        if (known?.contains(row.id) ?? row.time.isBefore(boundAt)) continue;
        final booking = row.bookingId;
        final key =
            booking != null &&
                row.title.toLowerCase().contains('booking confirmed')
            ? 'confirmed-$booking'
            : row.id;
        unawaited(show(key, row.title, row.body));
      }
    }, onError: (Object error) => debugPrint('Notification stream: $error'));
  }

  Future<void> _requestPermission() async {
    try {
      await _initialized;
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
    } catch (error) {
      debugPrint('Native notification permission unavailable: $error');
    }
  }

  Future<void> show(String key, String title, String body) async {
    if (!_shown.add(key)) return;
    try {
      await _initialized;
      await _plugin.show(
        id: key.hashCode & 0x7fffffff,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'renter_updates',
            'Rental updates',
            importance: Importance.high,
            priority: Priority.high,
            onlyAlertOnce: true,
          ),
        ),
      );
    } catch (e) {
      _shown.remove(key);
      debugPrint('Native notification unavailable: $e');
    }
  }
}
