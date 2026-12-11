import 'json_utils.dart';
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

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        id: (j['id'] as String?) ?? '',
        role: j['role'] == 'user' ? ChatRole.user : ChatRole.assistant,
        text: (j['text'] as String?) ?? '',
        imagePath: str(j['imageUrl']),
        viaVoice: j['viaVoice'] == true,
        urgent: j['urgent'] == true,
        createdAt: parseDate(j['createdAt']) ?? DateTime.now(),
      );
}

class Conversation {
  const Conversation({
    required this.id,
    required this.title,
    required this.messages,
    required this.updatedAt,
    this.animalId,
    String? preview,
  }) : _preview = preview;

  final String id;
  final String title;
  final List<ChatMessage> messages;
  final DateTime updatedAt;
  final String? animalId;

  String get preview => _preview ?? (messages.isEmpty ? '' : messages.last.text);
  final String? _preview;

  factory Conversation.fromJson(Map<String, dynamic> j) => Conversation(
        id: j['id'] as String,
        title: (j['title'] as String?) ?? '',
        messages: ((j['messages'] as List?) ?? const [])
            .map((m) => ChatMessage.fromJson(asMap(m)))
            .toList(),
        updatedAt: parseDate(j['updatedAt']) ?? DateTime.now(),
        animalId: str(j['animalId']),
        preview: str(j['preview']),
      );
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
