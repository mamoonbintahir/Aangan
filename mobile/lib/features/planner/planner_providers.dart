import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/space_design.dart';
import '../../data/providers.dart';

/// The most recently generated (possibly unsaved) design.
final currentDesignProvider = StateProvider<SpaceDesign?>((ref) => null);

final savedDesignsProvider = FutureProvider.autoDispose<List<SpaceDesign>>((ref) {
  return ref.watch(plannerRepositoryProvider).savedDesigns();
});

final designProvider = FutureProvider.autoDispose.family<SpaceDesign?, String>((ref, id) {
  return ref.watch(plannerRepositoryProvider).design(id);
});
