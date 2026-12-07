import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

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
  late FutureOr<Object?> Function(http.Request request) respond;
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

  test(
    'chat profile loads booking details and the first vehicle image',
    () async {
      respond = (request) {
        expect(request.url.queryParameters['id'], 'eq.room');
        expect(
          request.url.queryParameters['select'],
          contains(
            'bookings(id,reference_code:booking_ref,pickup_at,return_at,status,'
            'vehicles(id,brand,model,plate_number,images,daily_rate))',
          ),
        );
        return {
          'id': 'room',
          'booking_id': 'booking-1',
          'vendors': {'id': 'vendor', 'business_name': 'Cebu Rentals'},
          'bookings': {
            'id': 'booking-1',
            'reference_code': 'RCP-42',
            'status': 'confirmed',
            'pickup_at': createdAt,
            'return_at': '2026-12-07T13:00:00Z',
            'vehicles': {
              'id': 'car',
              'brand': 'Toyota',
              'model': 'Vios',
              'plate_number': 'ABC 123',
              'images': ['https://example.test/car.png', 'second-image'],
              'daily_rate': 1800,
            },
          },
        };
      };

      final profile = await repo.conversationProfile('room');
      expect(profile.bookingId, 'booking-1');
      expect(profile.bookingRef, 'RCP-42');
      expect(profile.bookedVehicle?.vehicleId, 'car');
      expect(profile.bookedVehicle?.imageUrl, 'https://example.test/car.png');
      expect(profile.bookedVehicle?.dailyRate, 1800);
    },
  );

  test(
    'vehicle inquiries persist on creation and update an existing direct chat',
    () async {
      final inquiry = {'id': 'second-car', 'brand': 'Toyota', 'model': 'Vios'};
      var exists = false;
      respond = (request) {
        expect(request.url.path, '/rest/v1/conversations');
        switch (request.method) {
          case 'POST':
            expect(jsonDecode(request.body), {
              'renter_id': 'renter',
              'vendor_id': 'vendor',
              'booking_id': null,
              'inquired_vehicle_id': 'first-car',
            });
            exists = true;
            return {'id': 'room'};
          case 'PATCH':
            expect(request.url.queryParameters['id'], 'eq.room');
            expect(request.url.queryParameters['booking_id'], 'is.null');
            expect(jsonDecode(request.body), {
              'inquired_vehicle_id': 'second-car',
            });
            return null;
          default:
            if (request.url.queryParameters['select'] == 'id') {
              expect(request.url.queryParameters['booking_id'], 'is.null');
              return [
                if (exists) {'id': 'room'},
              ];
            }
            expect(
              request.url.queryParameters['select'],
              contains(
                'inquired_vehicle:vehicles!conversations_inquired_vehicle_id_fkey',
              ),
            );
            return {
              'vendors': {'id': 'vendor', 'business_name': 'Cebu Rentals'},
              'inquired_vehicle': inquiry,
            };
        }
      };
      expect(await repo.open('vendor', vehicleId: 'first-car'), 'room');
      cache.seed('conversationProfile:renter:room', 'stale');
      expect(await repo.open('vendor', vehicleId: 'second-car'), 'room');
      expect(
        (await repo.conversationProfile('room')).inquiredVehicle?.vehicleId,
        'second-car',
      );
    },
  );

  test('chat photos upload privately, store the path, and reuse a signed URL', () async {
    late String objectPath;
    respond = (request) {
      final path = request.url.path;
      if (path.startsWith('/storage/v1/object/chat-attachments/')) {
        objectPath = path.split('/chat-attachments/').last;
        expect(objectPath, matches(r'^renter/room/\d+_trip_photo.png$'));
        return {'Key': 'chat-attachments/$objectPath'};
      }
      if (path.startsWith('/storage/v1/object/sign/')) {
        expect(path, endsWith('/chat-attachments/$objectPath'));
        expect(jsonDecode(request.body), {'expiresIn': 3600});
        return {
          'signedURL': '/object/sign/chat-attachments/$objectPath?token=test',
        };
      }
      if (path.endsWith('/messages') && request.method == 'POST') {
        final row = jsonDecode(request.body) as Json;
        expect(row, {
          'conversation_id': 'room',
          'sender_id': 'renter',
          'body': 'Sent a photo',
          'attachment_url': objectPath,
        });
        return {...message, ...row};
      }
      if (path.endsWith('/messages')) {
        expect(request.url.queryParameters, {
          'conversation_id': 'eq.room',
          'sender_id': 'neq.renter',
          'is_read': 'eq.false',
        });
        expect(jsonDecode(request.body), {'is_read': true});
      } else {
        expect(path, '/rest/v1/conversations');
        expect(
          (jsonDecode(request.body) as Json)['last_message_text'],
          'Sent a photo',
        );
      }
      return null;
    };
    final photo = Attachment.fromBytes(
      name: 'trip photo.png',
      mime: 'image/png',
      bytes: Uint8List.fromList([1, 2, 3]),
    );
    await repo.sendAttachment('room', photo);
    final url = await repo.signedChatAttachmentUrl(objectPath);
    expect(
      url,
      'https://example.test/storage/v1/object/sign/chat-attachments/$objectPath?token=test',
    );
    expect(await repo.signedChatAttachmentUrl(objectPath), url);
    expect(await repo.signedChatAttachmentUrl(url), url);
    expect(
      requests.where((r) => r.url.path.contains('/object/sign/')),
      hasLength(1),
    );
    await repo.markConversationRead('room');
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
            row,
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
    expect(query['select'], contains('unread:messages(id)'));
    expect(query['unread.is_read'], 'eq.false');
    expect(query['unread.sender_id'], 'neq.renter');
    expect(query['unread.limit'], '1');
    expect(db.changes.hasListener, isFalse);
    firstRows.complete([row, row]);
    expect(await initial, isTrue);
    expect(events.current.single.name, 'Cebu Rentals');
    expect(events.current.single.hasUnread, isFalse);
    await Future<void>.delayed(Duration.zero);
    final next = events.moveNext();
    db.changes.addError(StateError('Realtime timed out'));
    db.changes.add([]);
    expect(await next, isTrue);
    expect(events.current.single.lastMessage, 'Reply');
  });

  test(
    'unread badge falls back to false after a conversation load error',
    () async {
      respond = (_) => {'code': '42501', 'message': 'Request failed'};
      expect(await repo.hasUnreadMessages().first, isFalse);
    },
  );

  test(
    'messages deduplicate REST and Realtime rows in newest-first order',
    () async {
      final newer = {
        ...message,
        'id': 'new',
        'created_at': '2026-12-05T14:00:00Z',
      };
      respond = (_) => [newer, message, newer, message];
      final events = StreamIterator(repo.messages('room'));
      addTearDown(events.cancel);
      expect(await events.moveNext(), isTrue);
      expect(events.current.map((m) => m.id), ['new', 'message']);

      await Future<void>.delayed(Duration.zero);
      final live = events.moveNext();
      db.changes.add([newer, newer]);
      expect(await live, isTrue);
      expect(events.current.single.id, 'new');
    },
  );

  test(
    'send shows one message before and after Realtime echoes the insert',
    () async {
      final sent = {
        ...message,
        'id': 'new',
        'body': 'Sent',
        'created_at': '2026-12-05T14:00:00Z',
      };
      respond = (request) {
        switch (request.method) {
          case 'POST':
            expect(request.url.path, '/rest/v1/messages');
            expect(jsonDecode(request.body), {
              'conversation_id': 'room',
              'sender_id': 'renter',
              'body': 'Sent',
            });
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
            return [message];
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
      cache.seed('conversations:renter', 'stale');
      final confirmed = events.moveNext();
      await repo.send('room', ' Sent ');
      expect(await confirmed, isTrue);
      expect(events.current.map((m) => m.id), ['new', 'message']);
      expect(events.current.first.body, 'Sent');

      final echoed = events.moveNext();
      db.changes.add([
        sent,
        sent,
        {...message, 'body': 'Updated'},
      ]);
      expect(await echoed, isTrue);
      expect(events.current.map((m) => m.id), ['new', 'message']);
      expect(cache.peek('conversations:renter'), isNull);
      expect(requests.where((r) => r.method == 'GET'), hasLength(1));
      expect(requests.where((r) => r.method == 'PATCH'), hasLength(1));
    },
  );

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

  test('notifications exclude chat categories before and after Realtime reconnects', () async {
    final row = {
      ...message,
      'id': 'reminder',
      'title': 'Booking reminder',
      'category': 'booking',
      'is_read': false,
    };
    final chatRows = [
      for (final category in ['message', 'MeSsAgE', 'messages', 'CHAT'])
        {...row, 'id': category, 'category': category},
    ];
    respond = (request) {
      expect(request.url.path, '/rest/v1/notifications');
      expect(request.url.queryParameters['user_id'], 'eq.renter');
      expect(request.url.queryParameters['category'], 'neq.message');
      expect(db.changes.hasListener, isFalse);
      return [...chatRows, row, row];
    };
    final events = StreamIterator(repo.notifications());
    addTearDown(events.cancel);
    expect(await events.moveNext(), isTrue);
    expect(events.current.single.id, 'reminder');
    expect(events.current.single.read, isFalse);
    await Future<void>.delayed(Duration.zero);
    final next = events.moveNext();
    db.changes.addError(StateError('Realtime timed out'));
    db.changes.add([
      ...chatRows,
      {...row, 'is_read': true},
      row,
    ]);
    expect(await next, isTrue);
    expect(events.current.single.id, 'reminder');
    expect(events.current.single.read, isTrue);
  });
}
