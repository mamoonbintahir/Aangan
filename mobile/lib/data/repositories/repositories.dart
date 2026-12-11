/// Data-access contracts. Phase 2 ships mock implementations
/// (`lib/data/mock/`); Phase 4 adds API implementations against
/// `/api/v1` without changing any screen.
library;

import '../catalog.dart';
import '../models/animal.dart';
import '../models/app_user.dart';
import '../models/breeding.dart';
import '../models/post.dart';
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
  /// Sends an OTP. Returns a verification id (also kept internally).
  /// [onAutoVerified] fires if Android verifies the SMS automatically.
  Future<String> sendOtp(String phoneE164, {bool resend = false, void Function(AppUser user)? onAutoVerified});

  /// Free sign-in with a Google account (production). Returns the user.
  Future<AppUser> signInWithGoogle();

  /// Verifies the code for the last [sendOtp] call.
  Future<AppUser> verifyOtp({required String verificationId, required String code});
  Future<AppUser> updateProfile(AppUser user);

  /// Latest profile from the server (null in demo mode).
  Future<AppUser?> fetchCurrentUser();
  Future<void> updateNotificationPrefs(Map<String, bool> prefs);
  Future<void> logout();
  Future<void> deleteAccount();

  /// Bearer token for API calls (null when signed out or in demo mode).
  Future<String?> idToken();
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

  /// Text-to-speech. Returns a local audio file path, or null in demo mode.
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

abstract class BreedingRepository {
  Future<BreedingSummary> summary(String animalId);
  Future<BreedingRecord> save(BreedingRecord record);
  Future<void> delete(String id);

  /// Expected births/hatches across all animals.
  Future<List<BreedingRecord>> upcoming();
}

abstract class FeedRepository {
  Future<PagedResult<Post>> feed({int page = 0, int pageSize = 15});
  Future<Post?> post(String id);
  Future<Post> create({String text = '', List<String> photos = const [], String? animalId});
  Future<void> delete(String id);

  /// Returns the new like count.
  Future<int> setLiked(String id, bool liked);
  Future<List<PostComment>> comments(String postId);
  Future<PostComment> addComment(String postId, String text);
  Future<void> deleteComment(String id);
  Future<void> reportPost(String id, String reason);
  Future<void> blockUser(String userId);
}

abstract class CatalogRepository {
  /// Server-managed categories (empty in demo mode).
  Future<List<AnimalCategory>> categories();
}
