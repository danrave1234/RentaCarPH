import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/notification_model.dart';
import '../repositories/chat_notification_repository.dart';

class LocalNotificationService {
  static const _background = MethodChannel(
    'ph.rentacar.rentacarph_mobile/bg_sync',
  );
  static bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  final _plugin = FlutterLocalNotificationsPlugin();
  final ChatNotificationRepository repository;
  LocalNotificationService(this.repository);
  StreamSubscription<List<RenterNotification>>? _subscription;
  late final Future<void> _initialized = _initialize();
  Future<void> _pending = Future.value();
  String? _uid;
  Object _binding = Object();
  final _shown = <String>{};

  Future<void> _initialize() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_rental_notification'),
      ),
    );
  }

  static String _cursorKey(String uid) => 'rentacarph.last_notified_iso.$uid';

  Future<bool> syncBackgroundCredentials({
    required String supabaseUrl,
    required String anonKey,
    required String accessToken,
    required String? refreshToken,
    required String userId,
  }) async {
    if (!_android) return false;
    try {
      await _background.invokeMethod<void>('syncCredentials', {
        'supabaseUrl': supabaseUrl,
        'anonKey': anonKey,
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'userId': userId,
      });
      final prefs = await SharedPreferences.getInstance();
      final iso = prefs.getString(_cursorKey(userId));
      if (iso != null) await _advanceNative(userId, iso);
      return true;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (error) {
      debugPrint('Background notification sync unavailable: ${error.code}');
      return false;
    }
  }

  Future<void> clearBackgroundCredentials() async {
    if (!_android) return;
    await _backgroundCall<void>('clearCredentials');
  }

  Future<T?> _backgroundCall<T>(String method, [Object? arguments]) async {
    if (!_android) return null;
    try {
      return await _background.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (error) {
      debugPrint('Background notification sync unavailable: ${error.code}');
      return null;
    }
  }

  Future<void> _advanceNative(String uid, String iso) => _backgroundCall<void>(
    'advanceNotificationCursor',
    {'userId': uid, 'iso': iso},
  );

  void bind(String? uid) {
    if (_uid == uid) return;
    _uid = uid;
    final binding = _binding = Object();
    _shown.clear();
    unawaited(_subscription?.cancel());
    _subscription = null;
    if (uid == null || !_android) return;
    _pending = _pending.then((_) => _requestPermission());
    _subscription = repository.notifications().listen((rows) {
      _pending = _pending
          .then((_) => _catchUp(uid, binding, rows))
          .catchError(
            (Object error) => debugPrint('Notification catch-up: $error'),
          );
    }, onError: (Object error) => debugPrint('Notification stream: $error'));
  }

  void resume() {
    if (_android && _uid != null) {
      repository.cache.invalidate('notifications:$_uid');
    }
  }

  Future<void> _catchUp(
    String uid,
    Object binding,
    List<RenterNotification> rows,
  ) async {
    if (_binding != binding) return;
    final prefs = await SharedPreferences.getInstance();
    final saved = DateTime.tryParse(prefs.getString(_cursorKey(uid)) ?? '');
    final native = await _backgroundCall<Map<Object?, Object?>>(
      'notificationCursor',
      {'userId': uid},
    );
    final nativeTime = DateTime.tryParse(native?['iso'] as String? ?? '');
    final nativeId = native?['id'] as String?;
    final unread =
        rows.where((row) {
          if (row.read || (saved != null && !row.time.isAfter(saved))) {
            return false;
          }
          if (nativeTime == null || row.time.isAfter(nativeTime)) return true;
          return row.time.isAtSameMomentAs(nativeTime) &&
              nativeId != null &&
              row.id.compareTo(nativeId) > 0;
        }).toList()..sort((a, b) {
          final order = a.time.compareTo(b.time);
          return order == 0 ? a.id.compareTo(b.id) : order;
        });

    for (var index = 0; index < unread.length; index++) {
      if (_binding != binding) return;
      final row = unread[index];
      final booking = row.bookingId;
      final key =
          booking != null &&
              row.title.toLowerCase().contains('booking confirmed')
          ? 'confirmed-$booking'
          : row.id;
      if (!await _deliver(key, row.title, row.body) || _binding != binding) {
        return;
      }
      // Commit the timestamp once all rows sharing it have been delivered.
      if (index + 1 == unread.length ||
          !unread[index + 1].time.isAtSameMomentAs(row.time)) {
        final iso = row.time.toUtc().toIso8601String();
        await prefs.setString(_cursorKey(uid), iso);
        if (_binding != binding) return;
        await _advanceNative(uid, iso);
      }
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _androidPlugin => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  Future<void> _requestPermission() async {
    try {
      await _initialized;
      await _androidPlugin?.requestNotificationsPermission();
    } catch (error) {
      debugPrint('Native notification permission unavailable: $error');
    }
  }

  Future<void> show(String key, String title, String body) async {
    await _deliver(key, title, body);
  }

  Future<bool> _deliver(String key, String title, String body) async {
    if (!_shown.add(key)) return true;
    try {
      await _initialized;
      if (await _androidPlugin?.areNotificationsEnabled() == false) {
        _shown.remove(key);
        return false;
      }
      // Match Android's String.hashCode so both delivery paths use the same ID.
      var id = 0;
      for (final unit in key.codeUnits) {
        id = (31 * id + unit) & 0x7fffffff;
      }
      await _plugin.show(
        id: id,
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
      return true;
    } catch (error) {
      _shown.remove(key);
      debugPrint('Native notification unavailable: $error');
      return false;
    }
  }
}
