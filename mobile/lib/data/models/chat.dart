import 'weather.dart';

enum ChatRole { user, assistant }

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.createdAt,
    this.imagePath,
    this.viaVoice = false,
    this.urgent = false,
    this.audioUrl,
  });

  final String id;
  final ChatRole role;
  final String text;
  final String? imagePath;
  final bool viaVoice;

  /// Assistant flagged possible emergency → UI shows the vet banner.
  final bool urgent;

  /// TTS audio for assistant replies (null when not generated).
  final String? audioUrl;
  final DateTime createdAt;
}

class Conversation {
  const Conversation({
    required this.id,
    required this.title,
    required this.messages,
    required this.updatedAt,
    this.animalId,
  });

  final String id;
  final String title;
  final List<ChatMessage> messages;
  final DateTime updatedAt;
  final String? animalId;

  String get preview => messages.isEmpty ? '' : messages.last.text;
}

/// Context sent with a question. Only relevant parts are filled.
class AiContext {
  const AiContext({
    required this.lang,
    this.city,
    this.animalSummary,
    this.weather,
  });

  final String lang;
  final String? city;
  final String? animalSummary;
  final WeatherInfo? weather;
}
