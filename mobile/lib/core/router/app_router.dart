import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/models/breeding.dart';
import '../../features/ai/ai_home_screen.dart';
import '../../features/ai/chat_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/otp_screen.dart';
import '../../features/auth/session_controller.dart';
import '../../features/breeding/breeding_form_screen.dart';
import '../../features/community/compose_post_screen.dart';
import '../../features/community/feed_screen.dart';
import '../../features/community/post_detail_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/home/weather_screen.dart';
import '../../features/market/listing_detail_screen.dart';
import '../../features/market/market_screen.dart';
import '../../features/market/my_listings_screen.dart';
import '../../features/market/post_listing_screen.dart';
import '../../features/market/saved_listings_screen.dart';
import '../../features/my_animals/animal_detail_screen.dart';
import '../../features/my_animals/animal_form_screen.dart';
import '../../features/my_animals/animals_screen.dart';
import '../../features/onboarding/interest_screen.dart';
import '../../features/onboarding/language_screen.dart';
import '../../features/onboarding/location_screen.dart';
import '../../features/onboarding/profile_setup_screen.dart';
import '../../features/onboarding/splash_screen.dart';
import '../../features/onboarding/welcome_screen.dart';
import '../../features/planner/planner_result_screen.dart';
import '../../features/planner/planner_screen.dart';
import '../../features/planner/saved_designs_screen.dart';
import '../../features/profile/edit_profile_screen.dart';
import '../../features/profile/info_screens.dart';
import '../../features/profile/notification_settings_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/reminders/reminders_screen.dart';
import '../../features/shell/main_shell.dart';
import 'routes.dart';

final _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

final routerProvider = Provider<GoRouter>((ref) {
  // Re-run redirects whenever login/onboarding state changes.
  final refresh = ValueNotifier<int>(0);
  ref.listen(sessionProvider, (prev, next) {
    if (prev?.isLoggedIn != next.isLoggedIn ||
        prev?.onboardingDone != next.onboardingDone) {
      refresh.value++;
    }
  });
  ref.onDispose(refresh.dispose);

  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: Routes.splash,
    refreshListenable: refresh,
    redirect: (context, state) {
      final s = ref.read(sessionProvider);
      final loc = state.matchedLocation;
      if (loc == Routes.splash) return null;
      final inOnboarding = Routes.onboardingPaths.contains(loc);
      final inSetup = Routes.setupPaths.contains(loc);
      if (!s.isLoggedIn) return inOnboarding ? null : Routes.welcome;
      if (!s.onboardingDone) return inSetup ? null : Routes.profileSetup;
      if (inOnboarding || inSetup) return Routes.home;
      return null;
    },
    routes: [
      GoRoute(path: Routes.splash, builder: (_, __) => const SplashScreen()),
      GoRoute(path: Routes.welcome, builder: (_, __) => const WelcomeScreen()),
      GoRoute(path: Routes.language, builder: (_, __) => const LanguageScreen()),
      GoRoute(path: Routes.login, builder: (_, __) => const LoginScreen()),
      GoRoute(
        path: Routes.otp,
        builder: (_, state) => OtpScreen(phone: state.extra as String?),
      ),
      GoRoute(path: Routes.profileSetup, builder: (_, __) => const ProfileSetupScreen()),
      GoRoute(path: Routes.interests, builder: (_, __) => const InterestScreen()),
      GoRoute(path: Routes.location, builder: (_, __) => const LocationScreen()),

      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => MainShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.home, builder: (_, __) => const HomeScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.market, builder: (_, __) => const MarketScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.animals, builder: (_, __) => const AnimalsScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.community, builder: (_, __) => const FeedScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.profile, builder: (_, __) => const ProfileScreen()),
          ]),
        ],
      ),

      // Full-screen routes (cover the bottom bar).
      GoRoute(
        path: '/listing/:id',
        builder: (_, s) => ListingDetailScreen(listingId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: Routes.postListing,
        builder: (_, s) => PostListingScreen(editId: s.uri.queryParameters['edit']),
      ),
      GoRoute(path: Routes.myListings, builder: (_, __) => const MyListingsScreen()),
      GoRoute(path: Routes.saved, builder: (_, __) => const SavedListingsScreen()),

      GoRoute(path: Routes.addAnimal, builder: (_, __) => const AnimalFormScreen()),
      GoRoute(
        path: '/animal/:id',
        builder: (_, s) => AnimalDetailScreen(animalId: s.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'edit',
            builder: (_, s) => AnimalFormScreen(animalId: s.pathParameters['id']),
          ),
          GoRoute(
            path: 'breeding',
            builder: (_, s) => BreedingFormScreen(
              animalId: s.pathParameters['id']!,
              record: s.extra is BreedingRecord ? s.extra as BreedingRecord : null,
            ),
          ),
        ],
      ),

      GoRoute(
        path: Routes.ai,
        builder: (_, __) => const AiHomeScreen(),
        routes: [
          GoRoute(
            path: 'chat/:id',
            builder: (_, s) {
              final id = s.pathParameters['id']!;
              return ChatScreen(
                conversationId: id == 'new' ? null : id,
                animalId: s.uri.queryParameters['animal'],
                startWithVoice: s.uri.queryParameters['voice'] == '1',
              );
            },
          ),
        ],
      ),

      GoRoute(
        path: '/planner',
        builder: (_, s) => PlannerScreen(initialCategoryId: s.uri.queryParameters['category']),
        routes: [
          GoRoute(path: 'result', builder: (_, __) => const PlannerResultScreen()),
          GoRoute(path: 'saved', builder: (_, __) => const SavedDesignsScreen()),
          GoRoute(
            path: 'design/:id',
            builder: (_, s) => PlannerResultScreen(designId: s.pathParameters['id']),
          ),
        ],
      ),

      GoRoute(
        path: '/reminders',
        builder: (_, s) => RemindersScreen(animalId: s.uri.queryParameters['animal']),
      ),
      GoRoute(path: '/post/:id', builder: (_, s) => PostDetailScreen(postId: s.pathParameters['id']!)),
      GoRoute(
        path: '/compose',
        builder: (_, s) => ComposePostScreen(animalId: s.uri.queryParameters['animal']),
      ),
      GoRoute(path: Routes.weather, builder: (_, __) => const WeatherScreen()),
      GoRoute(path: Routes.editProfile, builder: (_, __) => const EditProfileScreen()),
      GoRoute(
        path: Routes.languageSettings,
        builder: (_, __) => const LanguageScreen(fromSettings: true),
      ),
      GoRoute(path: Routes.notifications, builder: (_, __) => const NotificationSettingsScreen()),
      GoRoute(path: Routes.privacy, builder: (_, __) => const PrivacyScreen()),
      GoRoute(path: Routes.help, builder: (_, __) => const HelpScreen()),
      GoRoute(path: Routes.about, builder: (_, __) => const AboutScreen()),
    ],
  );
});
