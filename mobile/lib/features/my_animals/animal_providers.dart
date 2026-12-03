import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/animal.dart';
import '../../data/providers.dart';

final animalsProvider = FutureProvider<List<Animal>>((ref) {
  return ref.watch(animalRepositoryProvider).list();
});

final animalProvider = FutureProvider.autoDispose.family<Animal?, String>((ref, id) {
  ref.watch(animalsProvider); // refresh after edits
  return ref.watch(animalRepositoryProvider).get(id);
});
