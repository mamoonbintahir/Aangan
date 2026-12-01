/// Data-access contracts. Phase 2 ships mock implementations
/// (`lib/data/mock/`); Phase 4 adds API implementations against
/// `/api/v1` without changing any screen.
library;

import '../catalog.dart';
import '../models/animal.dart';
import '../models/app_user.dart';
import '../models/chat.dart';
import '../models/listing.dart';
import '../models/reminder.dart';
import '../models/space_design.dart';
import '../models/weather.dart';

class AppException implements Exception {
  const AppException(this.code, [this.message]);

  /// Stable code; UI maps it to an l10n key `err_<code>` where one exists.
  final String code;
  final String? message;

  @override
  String toString() => 'AppException($code${message == null ? '' : ': $message'})';
}

abstract class AuthRepository {
  /// Sends an OTP; returns a verification id used by [verifyOtp].
  Future<String> sendOtp(String phoneE164);
  Future<AppUser> verifyOtp({required String verificationId, required String code});
  Future<AppUser> updateProfile(AppUser user);
  Future<void> logout();
  Future<void> deleteAccount();
}

abstract class ListingRepository {
  Future<PagedResult<Listing>> search(ListingQuery query, {int page = 0, int pageSize = 10});
  Future<Listing?> getById(String id);
  Future<List<Listing>> recommended({AnimalGroup? group, String? city});
  Future<List<Listing>> myListings();
  Future<Listing> save(Listing listing);
  Future<void> delete(String id);
  Future<Listing> markSold(String id);
  Future<Set<String>> savedIds();
  Future<bool> toggleSaved(String id);
  Future<List<Listing>> savedListings();
  Future<void> report({required String listingId, required String reason, String? details});
  Future<void> blockSeller(String sellerId);
}

abstract class AnimalRepository {
  Future<List<Animal>> list();
  Future<Animal?> get(String id);
  Future<Animal> save(Animal animal);
  Future<void> delete(String id);
}

abstract class ReminderRepository {
  Future<List<Reminder>> list();
  Future<Reminder> save(Reminder reminder);
  Future<void> delete(String id);
}

abstract class AiRepository {
  Future<List<Conversation>> conversations();
  Future<Conversation?> conversation(String id);
  Future<Conversation> create({String? animalId});
  Future<Conversation> send(
    String conversationId, {
    required String text,
    required AiContext context,
    String? imagePath,
    bool viaVoice = false,
  });
  Future<void> delete(String id);

  /// Urdu speech-to-text. Returns the transcript.
  Future<String> transcribe(String audioPath, {required String lang});

  /// Text-to-speech. Returns an audio URL/path, or null if unavailable.
  Future<String?> synthesize(String text, {required String lang});

  /// Listing assistant: rewrites ONLY the facts the seller entered.
  Future<String> improveListingDescription({
    required String categoryId,
    required String title,
    required String lang,
    String? breed,
    String? age,
    int quantity = 1,
    String description = '',
  });
}

abstract class PlannerRepository {
  Future<SpacePlan> generate(SpaceInput input, {required String lang, WeatherInfo? weather});
  Future<List<SpaceDesign>> savedDesigns();
  Future<SpaceDesign?> design(String id);
  Future<SpaceDesign> save(SpaceDesign design);
  Future<void> delete(String id);
}

abstract class WeatherRepository {
  Future<WeatherInfo> forCity(String city);
}
