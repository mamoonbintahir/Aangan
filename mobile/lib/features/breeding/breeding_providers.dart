import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/breeding.dart';
import '../../data/providers.dart';

final breedingSummaryProvider = FutureProvider.autoDispose.family<BreedingSummary, String>((ref, animalId) {
  return ref.watch(breedingRepositoryProvider).summary(animalId);
});

/// Expected births / hatches across all animals, soonest first.
final upcomingBreedingProvider = FutureProvider<List<BreedingRecord>>((ref) {
  return ref.watch(breedingRepositoryProvider).upcoming();
});
