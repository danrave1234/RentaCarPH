import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rentacarph_mobile/core/cache/query_cache.dart';
import 'package:rentacarph_mobile/data/models/notification_model.dart';
import 'package:rentacarph_mobile/data/repositories/chat_notification_repository.dart';
import 'package:rentacarph_mobile/data/services/local_notification_service.dart';
import 'package:rentacarph_mobile/data/services/supabase_service.dart';
import 'package:rentacarph_mobile/ui/view_models/renter_view_models.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Auth extends Fake implements GoTrueClient {
  final events = StreamController<AuthState>.broadcast();
  @override
  User? get currentUser => null;
  @override
  Stream<AuthState> get onAuthStateChange => events.stream;
}

class _Client extends Fake implements SupabaseClient {
  _Client(this.restClient);
  final SupabaseClient restClient;
  @override
  final _Auth auth = _Auth();
  @override
  SupabaseQueryBuilder from(String table) => restClient.from(table);
}

class _Notifications extends ChatNotificationRepository {
  _Notifications(SupabaseClient client)
    : super(SupabaseService(client), QueryCache());
  final rows = StreamController<List<RenterNotification>>.broadcast();

  @override
  Stream<List<RenterNotification>> notifications() => rows.stream;
}

RenterNotification _row(String id, String iso, {bool read = false}) =>
    RenterNotification.fromJson({
      'id': id,
      'title': id,
      'body': 'An update about your rental',
      'created_at': iso,
      'is_read': read,
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const background = MethodChannel('ph.rentacar.rentacarph_mobile/bg_sync');
  const plugin = MethodChannel('dexterous.com/flutter/local_notifications');
  const key = 'rentacarph.last_notified_iso.renter';
  final calls = <MethodCall>[];
  final shown = <String>[];
  final registrations = <http.Request>[];
  Map<String, String>? nativeCursor;
  late SupabaseClient restClient;
  late _Client client;
  late _Notifications repository;
  late LocalNotificationService service;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    calls.clear();
    shown.clear();
    registrations.clear();
    nativeCursor = null;
    SharedPreferences.setMockInitialValues({});
    messenger.setMockMethodCallHandler(background, (call) async {
      calls.add(call);
      return call.method == 'notificationCursor' ? nativeCursor : null;
    });
    messenger.setMockMethodCallHandler(plugin, (call) async {
      if (call.method == 'show') shown.add(call.arguments['title'] as String);
      return call.method == 'show' ? null : true;
    });
    restClient = SupabaseClient(
      'https://example.test',
      'test-key',
      httpClient: MockClient((request) async {
        registrations.add(request);
        return http.Response('', 204, request: request);
      }),
    );
    client = _Client(restClient);
    repository = _Notifications(client);
    service = LocalNotificationService(repository);
  });

  tearDown(() async {
    service.bind(null);
    await repository.rows.close();
    await client.auth.events.close();
    await restClient.dispose();
    messenger.setMockMethodCallHandler(background, null);
    messenger.setMockMethodCallHandler(plugin, null);
  });

  testWidgets(
    'restores the per-renter checkpoint and catches up unread offline rows',
    (tester) async {
      SharedPreferences.setMockInitialValues({key: '2026-11-01T00:00:00.000Z'});
      service = LocalNotificationService(repository);
      nativeCursor = {'iso': '2026-11-02T00:00:00.000Z', 'id': 'a-native'};
      service.bind('renter');
      final rows = [
        _row('later', '2026-11-03T00:00:00Z'),
        _row('old', '2026-10-01T00:00:00Z'),
        _row('z-same-time', '2026-11-02T00:00:00Z'),
        _row('a-native', '2026-11-02T00:00:00Z'),
        _row('already read', '2026-11-04T00:00:00Z', read: true),
      ];
      repository.rows.add(rows);
      await tester.pumpAndSettle();
      expect(shown, ['z-same-time', 'later']);
      expect(
        (await SharedPreferences.getInstance()).getString(key),
        '2026-11-03T00:00:00.000Z',
      );
      expect(calls.last.method, 'advanceNotificationCursor');

      service.bind(null);
      service = LocalNotificationService(repository)..bind('renter');
      repository.rows.add(rows);
      await tester.pumpAndSettle();
      expect(shown, ['z-same-time', 'later']);
    },
  );

  testWidgets(
    'sign-in and refresh sync Android credentials and sign-out clears them',
    (tester) async {
      const user = User(
        id: 'renter',
        appMetadata: {},
        userMetadata: null,
        aud: 'authenticated',
        createdAt: '2026-12-07T00:00:00Z',
      );
      final session = SessionViewModel(
        client,
        service,
        repository.cache,
        hasSeenOnboarding: true,
      );
      addTearDown(session.dispose);
      await tester.pumpAndSettle();
      calls.clear();
      for (final (event, token) in [
        (AuthChangeEvent.signedIn, 'first'),
        (AuthChangeEvent.tokenRefreshed, 'second'),
      ]) {
        client.auth.events.add(
          AuthState(
            event,
            Session(
              accessToken: token,
              refreshToken: 'refresh-$token',
              tokenType: 'bearer',
              user: user,
            ),
          ),
        );
        await tester.pumpAndSettle();
      }
      client.auth.events.add(const AuthState(AuthChangeEvent.signedOut, null));
      await tester.pumpAndSettle();

      expect(calls.map((call) => call.method), [
        'syncCredentials',
        'syncCredentials',
        'clearCredentials',
      ]);
      expect(calls[0].arguments, containsPair('userId', 'renter'));
      expect(calls[0].arguments, containsPair('accessToken', 'first'));
      expect(calls[1].arguments, containsPair('accessToken', 'second'));
      expect(
        calls[1].arguments,
        containsPair('refreshToken', 'refresh-second'),
      );
      expect(registrations, hasLength(2));
      expect(registrations.last.url.path, '/rest/v1/push_subscriptions');
      expect(
        registrations.last.url.queryParameters['on_conflict'],
        'user_id,endpoint',
      );
      expect(jsonDecode(registrations.last.body), {
        'platform': 'android_bg',
        'endpoint': 'android-bg:renter',
        'user_id': 'renter',
      });
    },
  );
}
