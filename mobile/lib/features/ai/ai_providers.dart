import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/chat.dart';
import '../../data/providers.dart';

final conversationsProvider = FutureProvider.autoDispose<List<Conversation>>((ref) {
  return ref.watch(aiRepositoryProvider).conversations();
});

/// Whether assistant replies are read aloud automatically.
final autoSpeakProvider = StateProvider<bool>((ref) => true);
