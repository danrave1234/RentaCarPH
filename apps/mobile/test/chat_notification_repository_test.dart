import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rentacarph_mobile/core/cache/query_cache.dart';
import 'package:rentacarph_mobile/data/models/profile_model.dart';
import 'package:rentacarph_mobile/data/repositories/chat_notification_repository.dart';
import 'package:rentacarph_mobile/data/services/app_update_service.dart';
import 'package:rentacarph_mobile/data/services/supabase_service.dart';
import 'package:rentacarph_mobile/ui/features/chat/conversations_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Db extends SupabaseService {
  _Db(super.client);

  final changes = StreamController<List<Json>>.broadcast();

  @override
  String get uid => 'renter';

  @override
  Stream<List<Json>> watch(
    String table,
    String column,
    String value, {
    String order = 'created_at',
  }) => changes.stream;
}

void main() {
  late _Db db;
  late QueryCache cache;
  late ChatNotificationRepository repo;
  final requests = <http.Request>[];
  late FutureOr<Object> Function(http.Request request) respond;
  const createdAt = '2026-12-05T13:00:00Z';
  final message = {
    'id': 'message',
    'sender_id': 'renter',
    'created_at': createdAt,
    'body': 'Hello',
  };

  setUp(() {
    requests.clear();
    db = _Db(
      SupabaseClient(
        'https://example.test',
        'test-key',
        httpClient: MockClient((request) async {
          requests.add(request);
          final result = await respond(request);
          return http.Response(
            jsonEncode(result),
            result is Map && result['code'] == '42501' ? 403 : 200,
            request: request,
          );
        }),
      ),
    );
    cache = QueryCache();
    repo = ChatNotificationRepository(db, cache);
  });

  tearDown(() async {
    cache.clear();
    await db.changes.close();
    await db.client.dispose();
  });

  test('conversations load joined rows before subscribing and recover after live errors', () async {
    final firstRows = Completer<Object>();
    final row = {
      'id': 'room',
      'vendors': {'business_name': 'Cebu Rentals'},
    };
    respond = (_) => requests.length == 1
        ? firstRows.future
        : [
            {...row, 'last_message_text': 'Reply'},
          ];
    final events = StreamIterator(repo.conversations());
    addTearDown(events.cancel);
    final initial = events.moveNext();
    await Future<void>.delayed(Duration.zero);
    expect(requests.single.url.path, '/rest/v1/conversations');
    final query = requests.single.url.queryParameters;
    expect(query['renter_id'], 'eq.renter');
    expect(query['order'], startsWith('last_message_at.desc'));
    expect(query['select'], contains('vendors('));
    expect(db.changes.hasListener, isFalse);
    firstRows.complete([row]);
    expect(await initial, isTrue);
    expect(events.current.single.name, 'Cebu Rentals');
    await Future<void>.delayed(Duration.zero);
    final next = events.moveNext();
    db.changes.addError(StateError('Realtime timed out'));
    db.changes.add([]);
    expect(await next, isTrue);
    expect(events.current.single.lastMessage, 'Reply');
  });

  test('messages load newest first and a committed send refreshes the same listener offline', () async {
    var inserted = false;
    final sent = {
      ...message,
      'id': 'new',
      'body': 'Sent',
      'created_at': '2026-12-05T14:00:00Z',
    };
    final reload = Completer<Object>();
    respond = (request) {
      switch (request.method) {
        case 'POST':
          expect(request.url.path, '/rest/v1/messages');
          expect(jsonDecode(request.body), {
            'conversation_id': 'room',
            'sender_id': 'renter',
            'body': 'Sent',
          });
          inserted = true;
          return sent;
        case 'PATCH':
          expect(jsonDecode(request.body), {
            'last_message_at': sent['created_at'],
            'last_message_text': 'Sent',
          });
          return {'code': '42501', 'message': 'Denied'};
        default:
          expect(request.url.path, '/rest/v1/messages');
          expect(request.url.queryParameters['conversation_id'], 'eq.room');
          expect(
            request.url.queryParameters['order'],
            startsWith('created_at.desc'),
          );
          return inserted ? reload.future : [message];
      }
    };
    final events = StreamIterator(repo.messages('room'));
    addTearDown(events.cancel);
    expect(await events.moveNext(), isTrue);
    expect(events.current.single.body, 'Hello');
    await Future<void>.delayed(Duration.zero);
    final live = events.moveNext();
    db.changes.addError(StateError('Disconnected'));
    db.changes.add([
      {...message, 'body': 'Updated'},
    ]);
    expect(await live, isTrue);
    expect(events.current.single.body, 'Updated');
    await db.changes.close();
    cache.seed('conversations:renter', 'stale');
    final confirmed = events.moveNext();
    await repo.send('room', ' Sent ');
    expect(await confirmed, isTrue);
    expect(events.current.map((m) => m.body), ['Sent', 'Updated']);
    reload.complete([sent, message]);
    expect(await events.moveNext(), isTrue);
    expect(events.current.map((m) => m.body), ['Sent', 'Hello']);
    expect(cache.peek('conversations:renter'), isNull);
    expect(requests.where((r) => r.method == 'PATCH'), hasLength(1));
  });

  testWidgets(
    'inbox retries an initial REST failure and pulls to refresh an empty list',
    (tester) async {
      var loads = 0;
      respond = (request) {
        if (request.url.path.endsWith('/notifications')) return [];
        loads++;
        return switch (loads) {
          1 => {'code': '42501', 'message': 'Request failed'},
          2 => [],
          _ => [
            {
              'id': 'room',
              'vendors': {'business_name': 'Cebu Rentals'},
            },
          ],
        };
      };
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ChatNotificationRepository>.value(value: repo),
            Provider<AppUpdateService>(
              create: (_) => AppUpdateService(),
              dispose: (_, service) => service.dispose(),
            ),
          ],
          child: const MaterialApp(home: ConversationsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.textContaining('start a conversation'), findsOneWidget);
      await tester.timedDrag(
        find.byType(SingleChildScrollView),
        const Offset(0, 400),
        const Duration(milliseconds: 500),
      );
      await tester.pumpAndSettle();
      expect(loads, 3);
      // Let the subscription created by the test fixture finish cancellation.
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(find.text('Cebu Rentals'), findsOneWidget);
    },
  );

  test(
    'notifications load before Realtime and retain updates after a timeout',
    () async {
      final row = {...message, 'title': 'New message', 'is_read': false};
      respond = (request) {
        expect(request.url.path, '/rest/v1/notifications');
        expect(request.url.queryParameters['user_id'], 'eq.renter');
        expect(db.changes.hasListener, isFalse);
        return [row];
      };
      final events = StreamIterator(repo.notifications());
      addTearDown(events.cancel);
      expect(await events.moveNext(), isTrue);
      expect(events.current.single.read, isFalse);
      await Future<void>.delayed(Duration.zero);
      final next = events.moveNext();
      db.changes.addError(StateError('Realtime timed out'));
      db.changes.add([
        {...row, 'is_read': true},
      ]);
      expect(await next, isTrue);
      expect(events.current.single.read, isTrue);
    },
  );
}
