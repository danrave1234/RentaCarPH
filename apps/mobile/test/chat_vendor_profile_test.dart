import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rentacarph_mobile/data/models/chat_model.dart';
import 'package:rentacarph_mobile/data/repositories/chat_notification_repository.dart';
import 'package:rentacarph_mobile/data/services/supabase_service.dart';
import 'package:rentacarph_mobile/ui/features/chat/chat_room_screen.dart';

class _Db extends Fake implements SupabaseService {
  @override
  String get uid => 'renter';
}

class _Chat extends Fake implements ChatNotificationRepository {
  final bool linked;
  _Chat(this.linked);

  @override
  Stream<List<ChatMessage>> messages(String room) => Stream.value([]);

  @override
  Future<ChatVendorProfile> conversationProfile(String conversationId) async {
    expect(conversationId, 'room-1');
    return ChatVendorProfile.fromJson({
      'vendors': {
        'id': 'vendor-1',
        'business_name': 'Cebu Rentals',
        'verification_status': 'verified',
        'owner': {'full_name': 'Alex Cruz'},
        'business_email': 'office@example.com',
        'business_phone': '555-0123',
        'business_address': 'Lahug, Cebu',
        'registered_at': '2025-03-10T18:00:00Z',
        'description': 'Family-run car rentals',
      },
      'bookings': linked
          ? {
              'booking_ref': 'RENT-42',
              'status': 'confirmed',
              'vehicles': {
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

void main() {
  for (final linked in [true, false]) {
    testWidgets('opens vendor profile from chat (linked booking: $linked)', (
      tester,
    ) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<SupabaseService>.value(value: _Db()),
            Provider<ChatNotificationRepository>.value(value: _Chat(linked)),
          ],
          child: const MaterialApp(home: ChatRoomScreen('room-1', 'Chat')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Vendor Profile'), findsNothing);
      await tester.tap(find.byTooltip('Vendor profile'));
      await tester.pumpAndSettle();
      for (final value in [
        'Vendor Profile',
        'Cebu Rentals',
        'Verified Vendor',
        'Owner · Alex Cruz',
        'office@example.com',
        '555-0123',
        'Lahug, Cebu',
        'Family-run car rentals',
        'Mar 11, 2025',
      ]) {
        expect(find.text(value), findsOneWidget);
      }
      for (final value in [
        'Linked Booking',
        'RENT-42',
        'Confirmed',
        'Toyota Vios',
        'Plate · ABC 123',
      ]) {
        expect(find.text(value), linked ? findsOneWidget : findsNothing);
      }
      if (linked) {
        await tester.ensureVisible(find.text('Confirmed'));
        expect(find.text('Confirmed').hitTestable(), findsOneWidget);
      }
    });
  }
}
