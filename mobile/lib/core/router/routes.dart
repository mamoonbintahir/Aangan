/// All route paths in one place.
class Routes {
  Routes._();

  // Onboarding & auth
  static const splash = '/splash';
  static const welcome = '/welcome';
  static const language = '/language';
  static const login = '/login';
  static const otp = '/otp';
  static const profileSetup = '/setup/profile';
  static const interests = '/setup/interests';
  static const location = '/setup/location';

  // Bottom-nav tabs
  static const home = '/home';
  static const market = '/market';
  static const animals = '/animals';
  static const profile = '/profile';

  // Market
  static String listing(String id) => '/listing/$id';
  static const postListing = '/post';
  static String editListing(String id) => '/post?edit=$id';
  static const myListings = '/my-listings';
  static const saved = '/saved';

  // My Animals
  static const addAnimal = '/animal/new';
  static String animal(String id) => '/animal/$id';
  static String editAnimal(String id) => '/animal/$id/edit';
  static String addBreeding(String animalId) => '/animal/$animalId/breeding';
  /// Pass the record as `extra`.
  static String editBreeding(String animalId) => '/animal/$animalId/breeding';

  // Community, weather
  static const community = '/community';
  static String post(String id) => '/post/$id';
  static String newPost({String? animalId}) => animalId == null ? '/compose' : '/compose?animal=$animalId';
  static const weather = '/weather';

  // AI
  static const ai = '/ai';
  static String chat(String id) => '/ai/chat/$id';
  static String newChat({String? animalId, bool voice = false}) {
    final q = <String>[
      if (animalId != null) 'animal=$animalId',
      if (voice) 'voice=1',
    ];
    return '/ai/chat/new${q.isEmpty ? '' : '?${q.join('&')}'}';
  }

  // Planner
  static String planner({String? categoryId}) =>
      categoryId == null ? '/planner' : '/planner?category=$categoryId';
  static const plannerResult = '/planner/result';
  static String design(String id) => '/planner/design/$id';
  static const savedDesigns = '/planner/saved';

  // Reminders & settings
  static String reminders({String? animalId}) =>
      animalId == null ? '/reminders' : '/reminders?animal=$animalId';
  static const editProfile = '/settings/profile';
  static const languageSettings = '/settings/language';
  static const notifications = '/settings/notifications';
  static const privacy = '/settings/privacy';
  static const help = '/settings/help';
  static const about = '/settings/about';

  static const onboardingPaths = {splash, welcome, language, login, otp};
  static const setupPaths = {profileSetup, interests, location};
}
