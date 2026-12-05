import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class LocalNotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  final SupabaseClient client;
  LocalNotificationService(this.client);
  RealtimeChannel? _channel;
  String? _uid;
  final _shown = <String>{};

  Future<void> initialize() async {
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
    final old = _channel;
    if (old != null) unawaited(client.removeChannel(old));
    _channel = null;
    if (uid == null) return;
    unawaited(
      _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission(),
    );
    _channel = client
        .channel('renter-alerts-$uid')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: uid,
          ),
          callback: (payload) {
            final row = payload.newRecord;
            if (_uid != uid || row['user_id'] != uid) return;
            final booking = row['booking_id'];
            final key =
                booking != null &&
                    row['title'].toString().toLowerCase().contains(
                      'booking confirmed',
                    )
                ? 'confirmed-$booking'
                : row['id'].toString();
            unawaited(show(key, row['title'], row['body']));
          },
        )
        .subscribe();
  }

  Future<void> show(String key, String title, String body) async {
    if (!_shown.add(key)) return;
    try {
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
