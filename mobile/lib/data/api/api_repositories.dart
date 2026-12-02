import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../catalog.dart';
import '../models/animal.dart';
import '../models/breeding.dart';
import '../models/post.dart';
import '../reproduction.dart';
import '../models/chat.dart';
import '../models/json_utils.dart';
import '../models/listing.dart';
import '../models/reminder.dart';
import '../models/space_design.dart';
import '../models/weather.dart';
import '../repositories/repositories.dart';
import 'api_client.dart';

List<Map<String, dynamic>> _list(Object? data) =>
    data is List ? data.map((e) => asMap(e)).toList() : const [];

/// Uploads local files (camera/gallery paths); keeps URLs as they are.
Future<String> _ensureUploaded(ApiClient api, String pathOrUrl, String folder) async {
  if (pathOrUrl.startsWith('http')) return pathOrUrl;
  final data = await api.upload('/uploads/image', pathOrUrl, query: {'folder': folder});
  return asMap(data)['url'] as String;
}

class ApiListingRepository implements ListingRepository {
  ApiListingRepository(this.api);
  final ApiClient api;
  Set<String> _saved = {};

  @override
  Future<PagedResult<Listing>> search(ListingQuery q, {int page = 0, int pageSize = 10}) async {
    final res = await api.getPage('/listings', query: {
      'q': q.text.trim(),
      'group': q.group?.name,
      'category': q.categoryId,
      'city': q.city,
      'minPrice': q.minPrice,
      'maxPrice': q.maxPrice,
      'type': q.type?.name,
      'sort': switch (q.sort) {
        ListingSort.newest => 'newest',
        ListingSort.priceLow => 'price_asc',
        ListingSort.priceHigh => 'price_desc',
      },
      'page': page + 1,
      'limit': pageSize,
    });
    return PagedResult(items: _list(res.data).map(Listing.fromJson).toList(), hasMore: res.hasMore);
  }

  @override
  Future<Listing?> getById(String id) async {
    try {
      return Listing.fromJson(asMap(await api.get('/listings/$id')));
    } on AppException catch (e) {
      if (e.code == 'not_found') return null;
      rethrow;
    }
  }

  @override
  Future<List<Listing>> recommended({AnimalGroup? group, String? city}) async =>
      _list(await api.get('/listings/recommended')).map(Listing.fromJson).toList();

  @override
  Future<List<Listing>> myListings() async => _list(await api.get('/listings/mine')).map(Listing.fromJson).toList();

  @override
  Future<Listing> save(Listing listing) async {
    final photos = <String>[];
    for (final p in listing.photos) {
      photos.add(await _ensureUploaded(api, p, 'listings'));
    }
    final body = listing.copyWith(photos: photos).toApi();
    final data = listing.isNew ? await api.post('/listings', body) : await api.patch('/listings/${listing.id}', body);
    return Listing.fromJson(asMap(data));
  }

  @override
  Future<void> delete(String id) => api.delete('/listings/$id');

  @override
  Future<Listing> markSold(String id) async => Listing.fromJson(asMap(await api.post('/listings/$id/sold')));

  @override
  Future<Set<String>> savedIds() async {
    final data = await api.get('/saved/ids');
    _saved = (data as List).cast<String>().toSet();
    return {..._saved};
  }

  @override
  Future<bool> toggleSaved(String id) async {
    if (_saved.contains(id)) {
      await api.delete('/saved/$id');
      _saved.remove(id);
      return false;
    }
    await api.put('/saved/$id');
    _saved.add(id);
    return true;
  }

  @override
  Future<List<Listing>> savedListings() async => _list(await api.get('/saved')).map(Listing.fromJson).toList();

  @override
  Future<void> report({required String listingId, required String reason, String? details}) =>
      api.post('/listings/$listingId/report', compact({'reason': reason, 'details': details}));

  @override
  Future<void> blockSeller(String sellerId) => api.post('/users/$sellerId/block');
}

class ApiAnimalRepository implements AnimalRepository {
  ApiAnimalRepository(this.api);
  final ApiClient api;

  @override
  Future<List<Animal>> list() async => _list(await api.get('/animals')).map(Animal.fromJson).toList();

  @override
  Future<Animal?> get(String id) async {
    try {
      return Animal.fromJson(asMap(await api.get('/animals/$id')));
    } on AppException catch (e) {
      if (e.code == 'not_found') return null;
      rethrow;
    }
  }

  @override
  Future<Animal> save(Animal animal) async {
    final photo = animal.photo == null ? null : await _ensureUploaded(api, animal.photo!, 'animals');
    final body = Map<String, dynamic>.of(animal.toApi())..['photo'] = photo;
    final data = animal.isNew ? await api.post('/animals', compact(body)) : await api.patch('/animals/${animal.id}', body);
    return Animal.fromJson(asMap(data));
  }

  @override
  Future<void> delete(String id) => api.delete('/animals/$id');
}

class ApiReminderRepository implements ReminderRepository {
  ApiReminderRepository(this.api);
  final ApiClient api;

  @override
  Future<List<Reminder>> list() async => _list(await api.get('/reminders')).map(Reminder.fromJson).toList();

  @override
  Future<Reminder> save(Reminder r) async {
    final data = r.isNew ? await api.post('/reminders', r.toApi()) : await api.patch('/reminders/${r.id}', r.toApi());
    return Reminder.fromJson(asMap(data));
  }

  @override
  Future<void> delete(String id) => api.delete('/reminders/$id');
}

class ApiAiRepository implements AiRepository {
  ApiAiRepository(this.api);
  final ApiClient api;

  @override
  Future<List<Conversation>> conversations() async =>
      _list(await api.get('/ai/conversations')).map(Conversation.fromJson).toList();

  @override
  Future<Conversation?> conversation(String id) async {
    try {
      return Conversation.fromJson(asMap(await api.get('/ai/conversations/$id')));
    } on AppException catch (e) {
      if (e.code == 'not_found') return null;
      rethrow;
    }
  }

  @override
  Future<Conversation> create({String? animalId}) async =>
      Conversation.fromJson(asMap(await api.post('/ai/conversations', compact({'animalId': animalId}))));

  @override
  Future<Conversation> send(String conversationId,
      {required String text, required AiContext context, String? imagePath, bool viaVoice = false}) async {
    final imageUrl = imagePath == null ? null : await _ensureUploaded(api, imagePath, 'ai');
    final data = await api.post(
      '/ai/conversations/$conversationId/messages',
      compact({'text': text, 'imageUrl': imageUrl, 'viaVoice': viaVoice, 'lang': context.lang}),
      true,
    );
    return Conversation.fromJson(asMap(asMap(data)['conversation']));
  }

  @override
  Future<void> delete(String id) => api.delete('/ai/conversations/$id');

  @override
  Future<String> transcribe(String audioPath, {required String lang}) async {
    final data = await api.upload('/ai/transcribe', audioPath, query: {'lang': lang});
    return asMap(data)['text'] as String;
  }

  @override
  Future<String?> synthesize(String text, {required String lang}) async {
    final bytes = await api.postForBytes('/ai/speech', {'text': text, 'lang': lang});
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/aangan_tts_${text.hashCode}_$lang.mp3');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  @override
  Future<String> improveListingDescription({
    required String categoryId,
    required String title,
    required String lang,
    String? breed,
    String? age,
    int quantity = 1,
    String description = '',
  }) async {
    final data = await api.post(
      '/ai/listing-assistant',
      compact({
        'title': title,
        'categoryKey': categoryId,
        'breed': str(breed),
        'age': str(age),
        'quantity': quantity,
        'description': description,
        'lang': lang,
      }),
      true,
    );
    return asMap(data)['text'] as String;
  }
}

class ApiPlannerRepository implements PlannerRepository {
  ApiPlannerRepository(this.api);
  final ApiClient api;

  @override
  Future<SpacePlan> generate(SpaceInput input, {required String lang, WeatherInfo? weather}) async {
    final data = await api.post('/planner/generate', input.toApi(lang: lang), true);
    return SpacePlan.fromJson(asMap(asMap(data)['plan']));
  }

  @override
  Future<List<SpaceDesign>> savedDesigns() async =>
      _list(await api.get('/planner/designs')).map(SpaceDesign.fromJson).toList();

  @override
  Future<SpaceDesign?> design(String id) async {
    try {
      return SpaceDesign.fromJson(asMap(await api.get('/planner/designs/$id')));
    } on AppException catch (e) {
      if (e.code == 'not_found') return null;
      rethrow;
    }
  }

  @override
  Future<SpaceDesign> save(SpaceDesign d) async {
    if (!d.isNew) return d; // designs are immutable once saved
    final data = await api.post('/planner/designs', {'input': d.input.toApi(), 'plan': d.plan.toApi()});
    return SpaceDesign.fromJson(asMap(data));
  }

  @override
  Future<void> delete(String id) => api.delete('/planner/designs/$id');
}

class ApiWeatherRepository implements WeatherRepository {
  ApiWeatherRepository(this.api);
  final ApiClient api;

  @override
  Future<WeatherInfo> forCity(String city) async =>
      WeatherInfo.fromJson(asMap(await api.get('/weather', query: {'city': city})));
}

class ApiCatalogRepository implements CatalogRepository {
  ApiCatalogRepository(this.api);
  final ApiClient api;

  @override
  Future<List<AnimalCategory>> categories() async {
    final data = asMap(await api.get('/catalog'));
    return _list(data['categories']).map(AnimalCategory.fromJson).toList();
  }
}

class ApiBreedingRepository implements BreedingRepository {
  ApiBreedingRepository(this.api);
  final ApiClient api;

  @override
  Future<BreedingSummary> summary(String animalId) async {
    final d = asMap(await api.get('/animals/$animalId/breeding'));
    return BreedingSummary(
      kind: d['kind'] == 'clutch' ? BreedingKind.clutch : BreedingKind.birth,
      repro: d['repro'] is Map ? Repro.fromJson(asMap(d['repro'])) : null,
      stats: BreedingStats.fromJson(asMap(d['stats'])),
      records: _list(d['records']).map(BreedingRecord.fromJson).toList(),
    );
  }

  @override
  Future<BreedingRecord> save(BreedingRecord r) async {
    final photos = <String>[];
    for (final p in r.photos) {
      photos.add(await _ensureUploaded(api, p, 'animals'));
    }
    final body = Map<String, dynamic>.of(r.copyWith(photos: photos).toApi());
    final data = r.isNew
        ? await api.post('/animals/${r.animalId}/breeding', compact(body))
        : await api.patch('/breeding/${r.id}', body);
    return BreedingRecord.fromJson(asMap(data));
  }

  @override
  Future<void> delete(String id) => api.delete('/breeding/$id');

  @override
  Future<List<BreedingRecord>> upcoming() async =>
      _list(await api.get('/breeding/upcoming')).map(BreedingRecord.fromJson).toList();
}

class ApiFeedRepository implements FeedRepository {
  ApiFeedRepository(this.api);
  final ApiClient api;

  @override
  Future<PagedResult<Post>> feed({int page = 0, int pageSize = 15}) async {
    final res = await api.getPage('/feed', query: {'page': page + 1, 'limit': pageSize});
    return PagedResult(items: _list(res.data).map(Post.fromJson).toList(), hasMore: res.hasMore);
  }

  @override
  Future<Post?> post(String id) async {
    try {
      return Post.fromJson(asMap(await api.get('/posts/$id')));
    } on AppException catch (e) {
      if (e.code == 'not_found') return null;
      rethrow;
    }
  }

  @override
  Future<Post> create({String text = '', List<String> photos = const [], String? animalId}) async {
    final urls = <String>[];
    for (final p in photos) {
      urls.add(await _ensureUploaded(api, p, 'posts'));
    }
    return Post.fromJson(asMap(await api.post('/posts', compact({'text': text, 'photos': urls, 'animalId': animalId}))));
  }

  @override
  Future<void> delete(String id) => api.delete('/posts/$id');

  @override
  Future<int> setLiked(String id, bool liked) async {
    final d = asMap(liked ? await api.put('/posts/$id/like') : await api.delete('/posts/$id/like'));
    return toInt(d['likeCount']);
  }

  @override
  Future<List<PostComment>> comments(String postId) async =>
      _list(await api.get('/posts/$postId/comments')).map(PostComment.fromJson).toList();

  @override
  Future<PostComment> addComment(String postId, String text) async =>
      PostComment.fromJson(asMap(await api.post('/posts/$postId/comments', {'text': text})));

  @override
  Future<void> deleteComment(String id) => api.delete('/comments/$id');

  @override
  Future<void> reportPost(String id, String reason) => api.post('/posts/$id/report', {'reason': reason});

  @override
  Future<void> blockUser(String userId) => api.post('/users/$userId/block');
}
