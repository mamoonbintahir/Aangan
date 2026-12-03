// DEMO breeding records and community feed (USE_MOCKS=true only).
import '../catalog.dart';
import '../models/breeding.dart';
import '../models/listing.dart';
import '../models/post.dart';
import '../reproduction.dart';
import '../repositories/repositories.dart';
import 'mock_data.dart';

DateTime _ago(int days) => DateTime.now().subtract(Duration(days: days));

class MockBreedingRepository implements BreedingRepository {
  // a1 = goat "Rani" (Beetal), a2 = budgie hen "Pari"
  late final List<BreedingRecord> _items = [
    BreedingRecord(id: 'b1', animalId: 'a1', kind: BreedingKind.birth, startDate: _ago(110), method: BreedingMethod.ai, sireBreed: 'Beetal', semenCode: 'BT-2231')
        .withExpected(reproDefaults['goats']),
    BreedingRecord(id: 'b2', animalId: 'a1', kind: BreedingKind.birth, startDate: _ago(420), sireName: 'Sultan', sireBreed: 'Beetal',
            status: BreedingStatus.done, outcomeDate: _ago(270), youngCount: 2, males: 1, females: 1)
        .withExpected(reproDefaults['goats']),
    BreedingRecord(id: 'b3', animalId: 'a1', kind: BreedingKind.birth, startDate: _ago(760), sireBreed: 'Beetal',
            status: BreedingStatus.done, outcomeDate: _ago(611), youngCount: 1, females: 1)
        .withExpected(reproDefaults['goats']),
    BreedingRecord(id: 'b4', animalId: 'a2', kind: BreedingKind.clutch, startDate: _ago(6), eggs: 5)
        .withExpected(reproDefaults['parrots']!.forBreed('Budgerigar')),
    BreedingRecord(id: 'b5', animalId: 'a2', kind: BreedingKind.clutch, startDate: _ago(95), eggs: 6,
            status: BreedingStatus.done, outcomeDate: _ago(77), youngCount: 5)
        .withExpected(reproDefaults['parrots']!.forBreed('Budgerigar')),
  ];

  // Animal id → category/breed for computing expected dates of new records.
  static const _animalRepro = {'a1': ('goats', 'Beetal'), 'a2': ('parrots', 'Budgerigar'), 'a3': ('lovebirds', null)};

  Repro? _reproFor(String animalId) {
    final a = _animalRepro[animalId];
    if (a == null) return null;
    return Catalog.byId(a.$1).repro?.forBreed(a.$2);
  }

  @override
  Future<BreedingSummary> summary(String animalId) async {
    await mockLatency(300);
    final list = _items.where((r) => r.animalId == animalId).toList()..sort((a, b) => b.startDate.compareTo(a.startDate));
    final repro = _reproFor(animalId);
    return BreedingSummary(kind: repro?.kind ?? BreedingKind.birth, repro: repro, stats: BreedingStats.compute(list), records: list);
  }

  @override
  Future<BreedingRecord> save(BreedingRecord record) async {
    await mockLatency(400);
    final saved = (record.isNew ? record.copyWith(id: MockIds.next('b').replaceFirst('new_', '')) : record)
        .withExpected(_reproFor(record.animalId));
    _items.removeWhere((r) => r.id == record.id);
    _items.add(saved);
    return saved;
  }

  @override
  Future<void> delete(String id) async {
    await mockLatency(200);
    _items.removeWhere((r) => r.id == id);
  }

  @override
  Future<List<BreedingRecord>> upcoming() async {
    await mockLatency(250);
    return _items.where((r) => r.status == BreedingStatus.expecting && r.expectedDate != null).toList()
      ..sort((a, b) => a.expectedDate!.compareTo(b.expectedDate!));
  }
}

class MockFeedRepository implements FeedRepository {
  final List<Post> _posts = [
    Post(
      id: 'p1', authorId: 'u_hira', authorName: 'Hira Noor', authorCity: 'Lahore', createdAt: _ago(0).subtract(const Duration(hours: 2)),
      text: 'My Gouldian finches started their second clutch this season. Keeping the room around 25°C with a small heater at night.',
      likeCount: 12, commentCount: 3,
      animal: SharedAnimal(categoryId: 'finches', name: 'Gouldian pair', breed: 'Gouldian Finch', sex: 'mixed', quantity: 2, birthDate: _ago(500), births: 2, avgYoung: 4.5, kind: 'clutch'),
    ),
    Post(
      id: 'p2', authorId: 'u_aslam', authorName: 'Haji Aslam', authorCity: 'Multan', createdAt: _ago(1),
      text: 'Winter tip: our Sahiwal cows get dry bedding and the shed is closed on the north side at night. Milk stayed steady.',
      likeCount: 31, commentCount: 8,
    ),
    Post(
      id: 'p3', authorId: 'u_kamran', authorName: 'Kamran Shah', authorCity: 'Rawalpindi', createdAt: _ago(2),
      text: 'Teddy goat kids, 3 weeks old. Mother is doing well.',
      likeCount: 24, commentCount: 5,
      animal: SharedAnimal(categoryId: 'goats', name: 'Laali', breed: 'Teddy', sex: 'female', birthDate: _ago(1200), births: 3, avgYoung: 2.3, kind: 'birth'),
    ),
  ];
  final Map<String, List<PostComment>> _comments = {
    'p1': [PostComment(id: 'c1', text: 'Beautiful birds! What feed do you use?', authorName: 'Bilal Khan', createdAt: _ago(0))],
  };

  @override
  Future<PagedResult<Post>> feed({int page = 0, int pageSize = 15}) async {
    await mockLatency(400);
    final sorted = [..._posts]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final start = page * pageSize;
    if (start >= sorted.length) return const PagedResult(items: [], hasMore: false);
    final end = (start + pageSize).clamp(0, sorted.length);
    return PagedResult(items: sorted.sublist(start, end), hasMore: end < sorted.length);
  }

  @override
  Future<Post?> post(String id) async => _posts.where((p) => p.id == id).firstOrNull;

  @override
  Future<Post> create({String text = '', List<String> photos = const [], String? animalId}) async {
    await mockLatency(500);
    if (Catalog.isRestricted(text)) throw const AppException('restricted_species');
    final p = Post(id: MockIds.next('p'), authorId: MockIds.currentUser, authorName: 'You', text: text, photos: photos, mine: true, createdAt: DateTime.now(),
        animal: animalId == null ? null : const SharedAnimal(categoryId: 'goats', name: 'Rani', breed: 'Beetal', sex: 'female', births: 2, avgYoung: 1.5, kind: 'birth'));
    _posts.insert(0, p);
    return p;
  }

  @override
  Future<void> delete(String id) async => _posts.removeWhere((p) => p.id == id);

  @override
  Future<int> setLiked(String id, bool liked) async {
    final i = _posts.indexWhere((p) => p.id == id);
    if (i < 0) throw const AppException('not_found');
    final p = _posts[i];
    final count = p.likedByMe == liked ? p.likeCount : p.likeCount + (liked ? 1 : -1);
    _posts[i] = p.copyWith(likedByMe: liked, likeCount: count);
    return count;
  }

  @override
  Future<List<PostComment>> comments(String postId) async {
    await mockLatency(250);
    return [...?_comments[postId]];
  }

  @override
  Future<PostComment> addComment(String postId, String text) async {
    final c = PostComment(id: MockIds.next('c'), text: text, authorName: 'You', mine: true, createdAt: DateTime.now());
    _comments.putIfAbsent(postId, () => []).add(c);
    final i = _posts.indexWhere((p) => p.id == postId);
    if (i >= 0) _posts[i] = _posts[i].copyWith(commentCount: _posts[i].commentCount + 1);
    return c;
  }

  @override
  Future<void> deleteComment(String id) async {
    for (final e in _comments.entries) {
      if (e.value.any((c) => c.id == id)) {
        e.value.removeWhere((c) => c.id == id);
        final i = _posts.indexWhere((p) => p.id == e.key);
        if (i >= 0) _posts[i] = _posts[i].copyWith(commentCount: _posts[i].commentCount - 1);
      }
    }
  }

  @override
  Future<void> reportPost(String id, String reason) => mockLatency(300);

  @override
  Future<void> blockUser(String userId) async => _posts.removeWhere((p) => p.authorId == userId);
}
