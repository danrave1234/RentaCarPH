import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rentacarph_mobile/core/widgets/vehicle_card.dart';
import 'package:rentacarph_mobile/data/models/chat_model.dart';
import 'package:rentacarph_mobile/data/services/supabase_service.dart';
import 'package:rentacarph_mobile/ui/features/chat/chat_room_screen.dart';
import 'package:rentacarph_mobile/ui/features/chat/vendor_avatar.dart';

import 'fixtures/header_actions.dart';

class _Db extends Fake implements SupabaseService {
  @override
  String get uid => 'renter';
}

class _Chat extends EmptyInbox {
  final bool linked;
  final String? logoUrl;
  int profileLoads = 0;
  final sent = <String>[];
  _Chat(this.linked, {this.logoUrl});

  @override
  Stream<List<ChatMessage>> messages(String room) => Stream.value([]);

  @override
  Future<String> open(
    String vendor, {
    String? bookingId,
    String? vehicleId,
  }) async {
    expect(vendor, 'vendor-1');
    expect(bookingId, isNull);
    return 'room-1';
  }

  int readReceipts = 0;
  @override
  Future<void> markConversationRead(String room) async {
    expect(room, 'room-1');
    readReceipts++;
  }

  @override
  Future<void> send(String room, String text) async => sent.add(text);

  @override
  Future<ChatVendorProfile> conversationProfile(String conversationId) async {
    expect(conversationId, 'room-1');
    profileLoads++;
    return ChatVendorProfile.fromJson({
      'vendors': {
        'id': 'vendor-1',
        'business_name': 'Cebu Rentals',
        'logo_url': logoUrl,
        'verification_status': 'verified',
        'owner': {'full_name': 'Alex Cruz'},
        'business_email': 'office@example.com',
        'business_phone': linked ? '+63 (917) 555-0123' : null,
        'business_address': 'Lahug, Cebu',
        'registered_at': '2025-03-10T18:00:00Z',
        'description': 'Family-run car rentals',
      },
      'bookings': linked
          ? {
              'id': 'booking-1',
              'reference_code': 'RCP-42',
              'status': 'confirmed',
              'vehicles': {
                'id': 'car-1',
                'brand': 'Toyota',
                'model': 'Vios',
                'plate_number': 'ABC 123',
              },
              'pickup_at': '2026-12-10T00:00:00Z',
              'return_at': '2026-12-12T00:00:00Z',
            }
          : null,
    });
  }
}

class _RoomChat extends _Chat {
  _RoomChat({super.logoUrl}) : super(true);

  final committed = Completer<void>();
  final messagesController = StreamController<List<ChatMessage>>.broadcast();
  late final roomMessages = messagesController.stream;
  int sends = 0;

  @override
  Future<String> open(
    String vendor, {
    String? bookingId,
    String? vehicleId,
  }) async {
    expect(vendor, 'vendor-1');
    expect(bookingId, 'booking-1');
    return 'room-1';
  }

  @override
  Stream<List<ChatMessage>> messages(String room) => roomMessages;

  final history = List.generate(
    30,
    (i) => ChatMessage.fromJson({
      'id': 'm$i',
      'sender_id': 'vendor',
      'body': 'Older message $i',
      'created_at': '2026-11-01T00:00:00Z',
    }),
  );

  @override
  Future<void> send(String room, String text) async {
    expect(room, 'room-1');
    sends++;
    await committed.future;
    messagesController.add([
      ChatMessage.fromJson({
        'id': 'sent',
        'sender_id': 'renter',
        'body': text,
        'created_at': '2026-12-05T00:00:00Z',
      }),
      ...history,
    ]);
  }
}

void main() {
  testWidgets('shows vendor avatars in the header and beside incoming chat', (
    tester,
  ) async {
    const logo = 'https://example.test/vendor-logo.png';
    final chat = _RoomChat(logoUrl: logo);
    addTearDown(chat.messagesController.close);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<SupabaseService>.value(value: _Db()),
          ...headerActionProviders(chat: chat),
        ],
        child: const MaterialApp(
          home: ChatRoomScreen('room-1', 'Cebu Rentals'),
        ),
      ),
    );
    chat.messagesController.add([
      ChatMessage.fromJson({
        'id': 'sent',
        'sender_id': 'renter',
        'body': 'Thanks!',
        'created_at': '2026-11-01T00:01:00Z',
      }),
      chat.history.first,
    ]);
    await tester.pumpAndSettle();

    expect(chat.readReceipts, 2);
    Finder avatarIn(Finder parent) =>
        find.descendant(of: parent, matching: find.byType(VendorAvatar));
    final header = avatarIn(find.byTooltip('Vendor profile'));
    final incoming = avatarIn(
      find.ancestor(
        of: find.text('Older message 0'),
        matching: find.byType(Row),
      ),
    );
    final outgoing = avatarIn(
      find.ancestor(of: find.text('Thanks!'), matching: find.byType(Row)),
    );
    expect(tester.widget<VendorAvatar>(header).size, 34);
    expect(tester.widget<VendorAvatar>(header).logoUrl, logo);
    expect(tester.getSize(incoming), const Size.square(28));
    expect(tester.widget<VendorAvatar>(incoming).logoUrl, logo);
    expect(outgoing, findsNothing);

    await tester.tap(incoming);
    await tester.pumpAndSettle();
    expect(find.text('Vendor Profile'), findsOneWidget);
    expect(find.text('office@example.com'), findsOneWidget);
    expect(chat.profileLoads, 1);
  });

  testWidgets(
    'booking chat resolves its vendor, sends once, and shows the newest bubble',
    (tester) async {
      final chat = _RoomChat();
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, _) => Scaffold(
              body: TextButton(
                onPressed: () =>
                    openChat(context, 'vendor-1', bookingId: 'booking-1'),
                child: const Text('Message vendor'),
              ),
            ),
          ),
          GoRoute(
            path: '/messages/:id',
            builder: (_, state) => ChatRoomScreen(
              state.pathParameters['id']!,
              state.extra as String?,
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      addTearDown(chat.messagesController.close);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<SupabaseService>.value(value: _Db()),
            ...headerActionProviders(chat: chat),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.tap(find.text('Message vendor'));
      await tester.pump();
      await tester.pump();
      chat.messagesController.add(chat.history);
      await tester.pumpAndSettle();
      expect(find.text('Cebu Rentals'), findsOneWidget);
      expect(find.text('Booked vehicle'), findsOneWidget);
      expect(find.text('Confirmed'), findsOneWidget);
      expect(find.text('Toyota Vios'), findsOneWidget);
      expect(find.text('ABC 123 · RCP-42'), findsOneWidget);
      expect(find.textContaining('Dec 10, 2026'), findsOneWidget);
      expect(find.textContaining('Dec 12, 2026'), findsOneWidget);
      expect(find.byIcon(TablerIcons.car_filled), findsOneWidget);
      final list = tester.widget<ListView>(find.byType(ListView));
      list.controller!.jumpTo(600);
      await tester.pumpAndSettle();
      final send = find.widgetWithIcon(IconButton, TablerIcons.send);
      await tester.enterText(find.byType(TextField), 'See you soon');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(tester.widget<IconButton>(send).onPressed, isNull);
      await tester.tap(send);
      expect(chat.sends, 1);
      chat.committed.complete();
      await tester.pumpAndSettle();
      expect(find.text('See you soon').hitTestable(), findsOneWidget);
      expect(list.controller!.offset, 0);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      expect(tester.widget<IconButton>(send).onPressed, isNotNull);
    },
  );

  testWidgets('vehicle inquiry passes context to chat and opens the car', (
    tester,
  ) async {
    final chat = _Chat(false);
    const inquiry = ChatVehicleContext(
      vehicleId: 'car-1',
      title: 'Toyota Vios',
      dailyRate: 1800,
    );
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: TextButton(
              onPressed: () =>
                  openChat(context, 'vendor-1', vehicleContext: inquiry),
              child: const Text('Message Vendor'),
            ),
          ),
        ),
        GoRoute(
          path: '/messages/:id',
          builder: (_, state) => ChatRoomScreen(
            state.pathParameters['id']!,
            null,
            vehicleContext: state.extra as ChatVehicleContext?,
          ),
        ),
        GoRoute(
          path: '/vehicles/:id',
          builder: (_, state) =>
              Scaffold(body: Text('Car ${state.pathParameters['id']}')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<SupabaseService>.value(value: _Db()),
          ...headerActionProviders(chat: chat),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.tap(find.text('Message Vendor'));
    await tester.pumpAndSettle();
    expect(find.byType(VehiclePhoto), findsOneWidget);
    expect(find.text('Inquiring about this vehicle'), findsOneWidget);
    expect(find.text('Toyota Vios'), findsOneWidget);
    expect(find.text('₱1,800/day'), findsOneWidget);
    expect(find.text('Booked vehicle'), findsNothing);
    final composer = find.byType(TextField);
    expect(tester.widget<TextField>(composer).maxLines, 1);
    expect(
      tester.widget<TextField>(composer).textInputAction,
      TextInputAction.send,
    );
    await tester.enterText(composer, 'Is this car available?');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();
    expect(chat.sent, ['Is this car available?']);
    await tester.tap(find.text('View car'));
    await tester.pumpAndSettle();
    expect(find.text('Car car-1'), findsOneWidget);
  });

  for (final linked in [true, false]) {
    testWidgets('opens vendor profile from chat (linked booking: $linked)', (
      tester,
    ) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<SupabaseService>.value(value: _Db()),
            ...headerActionProviders(chat: _Chat(linked)),
          ],
          child: const MaterialApp(home: ChatRoomScreen('room-1', 'Chat')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Vendor Profile'), findsNothing);
      if (!linked) {
        expect(
          find.text(
            'Direct chat with Cebu Rentals · Ask about Cebu car availability, pickup, or bookings.',
          ),
          findsOneWidget,
        );
      }
      await tester.tap(find.byTooltip('Vendor profile'));
      await tester.pumpAndSettle();
      for (final value in [
        'Vendor Profile',
        'Cebu Rentals',
        'Verified Vendor',
        'Owner · Alex Cruz',
        'office@example.com',
        linked ? '+63 (917) 555-0123' : 'Not provided',
        'Lahug, Cebu',
        'Family-run car rentals',
        'Mar 11, 2025',
      ]) {
        expect(find.text(value), findsOneWidget);
      }
      for (final value in [
        'Linked Booking',
        'RCP-42',
        'Confirmed',
        'Toyota Vios',
        'Plate · ABC 123',
      ]) {
        expect(
          find.descendant(
            of: find.byType(BottomSheet),
            matching: find.text(value),
          ),
          linked ? findsOneWidget : findsNothing,
        );
      }
      final phone = find.widgetWithText(ListTile, 'Business phone');
      if (linked) {
        const channel = MethodChannel('plugins.flutter.io/url_launcher');
        String? dialed;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          (call) async {
            dialed = call.arguments['url'] as String;
            return true;
          },
        );
        await tester.ensureVisible(phone);
        await tester.pumpAndSettle();
        await tester.tap(phone);
        await tester.pumpAndSettle();
        expect(dialed, 'tel:+639175550123');
        final confirmed = find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Confirmed'),
        );
        await tester.ensureVisible(confirmed);
        expect(confirmed.hitTestable(), findsOneWidget);
      } else {
        expect(tester.widget<ListTile>(phone).onTap, isNull);
      }
    });
  }
}
