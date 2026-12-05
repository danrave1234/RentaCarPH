import 'profile_model.dart';

class Conversation {
  final String id, name, lastMessage;
  Conversation.fromJson(Json row)
    : id = row['id'],
      name = row['vendors']?['business_name'] ?? 'Rental partner',
      lastMessage = row['last_message_text'] ?? 'Start a conversation';
}

class ChatMessage {
  final String id, sender, body;
  final DateTime time;
  ChatMessage.fromJson(Json row)
    : id = row['id'],
      sender = row['sender_id'],
      body = row['body'],
      time = DateTime.parse(row['created_at']).toLocal();
}
