// End-to-end contract test: the app's real API repositories against a
// running backend (AUTH_MODE=dev). Run by CI job "e2e":
//
//   flutter test integration_api/api_contract_test.dart \
//     --dart-define=USE_MOCKS=false --dart-define=API_BASE_URL=http://localhost:4000/api/v1
import 'dart:convert';
import 'dart:io';

import 'package:aangan/core/config/app_config.dart';
import 'package:aangan/data/api/api_auth_repository.dart';
import 'package:aangan/data/api/api_client.dart';
import 'package:aangan/data/api/api_repositories.dart';
import 'package:aangan/data/catalog.dart';
import 'package:aangan/data/mock/mock_data.dart';
import 'package:aangan/data/models/animal.dart';
import 'package:aangan/data/models/app_user.dart';
import 'package:aangan/data/models/chat.dart';
import 'package:aangan/data/models/listing.dart';
import 'package:aangan/data/models/reminder.dart';
import 'package:aangan/data/models/space_design.dart';
import 'package:aangan/data/repositories/repositories.dart';
import 'package:flutter_test/flutter_test.dart';

// 1×1 PNG
final _png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=');

void main() {
  late ApiAuthRepository seller;
  late ApiAuthRepository buyer;
  late ApiClient sellerApi;
  late ApiClient buyerApi;
  late String photoPath;

  setUpAll(() async {
    expect(AppConfig.useMocks, isFalse, reason: 'run with --dart-define=USE_MOCKS=false');
    expect(AppConfig.useDevAuth, isTrue);
    seller = ApiAuthRepository(baseUrl: AppConfig.apiBaseUrl);
    buyer = ApiAuthRepository(baseUrl: AppConfig.apiBaseUrl);
    sellerApi = ApiClient(baseUrl: AppConfig.apiBaseUrl, tokenProvider: seller.idToken);
    buyerApi = ApiClient(baseUrl: AppConfig.apiBaseUrl, tokenProvider: buyer.idToken);
    final f = File('${Directory.systemTemp.path}/aangan_contract.png')..writeAsBytesSync(_png);
    photoPath = f.path;
  });

  Future<AppUser> signIn(ApiAuthRepository repo, String phone, String name, String city) async {
    final vid = await repo.sendOtp(phone);
    final user = await repo.verifyOtp(verificationId: vid, code: '123456');
    expect(user.phone, phone);
    return repo.updateProfile(user.copyWith(name: name, city: city, interest: Interest.both, onboardingDone: true, language: 'en'));
  }

  test('auth: wrong OTP rejected, sign-in and profile', () async {
    await seller.sendOtp('+923001112223');
    await expectLater(seller.verifyOtp(verificationId: '', code: '000000'), throwsA(isA<AppException>()));
    final s = await signIn(seller, '+923001112223', 'Ahmed Seller', 'Lahore');
    expect(s.onboardingDone, isTrue);
    expect(s.city, 'Lahore');
    final b = await signIn(buyer, '+923004445556', 'Bilal Buyer', 'Karachi');
    expect(b.name, 'Bilal Buyer');
    final me = await seller.fetchCurrentUser();
    expect(me!.id, s.id);
    await seller.updateNotificationPrefs({'weather': true});
  });

  test('catalog from server', () async {
    final cats = await ApiCatalogRepository(sellerApi).categories();
    expect(cats.map((c) => c.id), containsAll(['parrots', 'goats', 'buffaloes']));
    Catalog.updateFromServer(cats);
  });

  late Listing published;

  test('marketplace: publish with photo upload, search, save, report, sold', () async {
    final listings = ApiListingRepository(sellerApi);
    final me = await seller.fetchCurrentUser();
    published = await listings.save(Listing(
      id: MockIds.next('l'),
      title: 'Beetal goat contract test',
      categoryId: 'goats',
      breed: 'Beetal',
      age: '1 year',
      quantity: 2,
      price: 85000,
      city: 'Lahore',
      description: 'Home raised',
      photos: [photoPath],
      sellerId: me!.id,
      sellerName: me.name,
      sellerPhone: me.phone,
      createdAt: DateTime.now(),
    ));
    expect(published.isNew, isFalse);
    expect(published.photos.single, startsWith('http'));
    expect(published.sellerId, me.id);
    expect(published.category.id, 'goats');

    // restricted species blocked by the server
    await expectLater(
      listings.save(published.copyWith(title: 'Falcon for sale').copyWithNewId()),
      throwsA(isA<AppException>().having((e) => e.code, 'code', 'restricted_species')),
    );

    final market = ApiListingRepository(buyerApi);
    final res = await market.search(const ListingQuery(text: 'beetal', city: 'Lahore', sort: ListingSort.priceLow));
    expect(res.items.map((l) => l.id), contains(published.id));
    final page = await market.search(const ListingQuery(), pageSize: 1);
    expect(page.items.length, 1);

    final detail = await market.getById(published.id);
    expect(detail!.sellerPhone, me.phone);

    expect(await market.savedIds(), isEmpty);
    expect(await market.toggleSaved(published.id), isTrue);
    expect((await market.savedListings()).single.id, published.id);
    expect(await market.toggleSaved(published.id), isFalse);

    await market.report(listingId: published.id, reason: 'wrong_info', details: 'contract test');
    final recommended = await market.recommended();
    expect(recommended, isNotEmpty);

    final edited = await listings.save(published.copyWith(price: 90000));
    expect(edited.price, 90000);
    final sold = await listings.markSold(published.id);
    expect(sold.status, ListingStatus.sold);
    expect((await listings.myListings()).map((l) => l.id), contains(published.id));

    // drafts may be incomplete
    final draft = await listings.save(Listing(
      id: MockIds.next('l'), title: '', categoryId: 'parrots', price: 0, city: '',
      sellerId: me.id, sellerName: me.name, sellerPhone: me.phone, createdAt: DateTime.now(),
      status: ListingStatus.draft,
    ));
    expect(draft.status, ListingStatus.draft);
    await listings.delete(draft.id);
  });

  test('my animals and reminders (private)', () async {
    final animals = ApiAnimalRepository(sellerApi);
    final a = await animals.save(Animal(
      id: MockIds.next('a'), categoryId: 'lovebirds', name: 'Mitthu', quantity: 2, photo: photoPath,
      acquiredOn: DateTime(2026, 1, 10), createdAt: DateTime.now(),
    ));
    expect(a.photo, startsWith('http'));
    final updated = await animals.save(Animal(
      id: a.id, categoryId: a.categoryId, name: a.name, quantity: 2, photo: a.photo, notes: 'Likes apples', createdAt: a.createdAt,
    ));
    expect(updated.notes, 'Likes apples');
    expect(updated.quantity, 2);
    expect(await ApiAnimalRepository(buyerApi).get(a.id), isNull); // private

    final reminders = ApiReminderRepository(sellerApi);
    final r = await reminders.save(Reminder(
      id: MockIds.next('r'), title: 'Clean water', at: DateTime.now().add(const Duration(hours: 2)),
      repeat: ReminderRepeat.daily, animalId: a.id,
    ));
    expect(r.animalId, a.id);
    final off = await reminders.save(r.copyWith(enabled: false));
    expect(off.enabled, isFalse);
    expect(off.repeat, ReminderRepeat.daily);
    expect((await reminders.list()).single.id, r.id);
    await reminders.delete(r.id);
  });

  test('AI conversation, listing assistant and voice availability', () async {
    final ai = ApiAiRepository(sellerApi);
    final conv = await ai.create();
    final updated = await ai.send(conv.id,
        text: 'My goat is bleeding', context: const AiContext(lang: 'en', city: 'Lahore'), imagePath: photoPath);
    expect(updated.messages.length, 2);
    expect(updated.messages.first.imagePath, startsWith('http'));
    expect(updated.messages.last.role, ChatRole.assistant);
    expect(updated.messages.last.urgent, isTrue);
    expect((await ai.conversations()).first.id, conv.id);
    final text = await ai.improveListingDescription(categoryId: 'goats', title: 'Beetal goat', breed: 'Beetal', lang: 'en');
    expect(text.toLowerCase(), isNot(contains('vaccinated')));
    // No OpenAI key in CI: voice reports unavailable with a clear code.
    await expectLater(ai.synthesize('hello', lang: 'en'),
        throwsA(isA<AppException>().having((e) => e.code, 'code', 'voice_unavailable')));
    await ai.delete(conv.id);
    expect(await ai.conversation(conv.id), isNull);
  });

  test('space planner and weather', () async {
    final planner = ApiPlannerRepository(sellerApi);
    const input = SpaceInput(categoryId: 'goats', lengthFt: 12, widthFt: 10, indoor: false, city: 'Multan');
    final plan = await planner.generate(input, lang: 'en');
    expect(plan.zones, isNotEmpty);
    expect(plan.welfare, isNotEmpty);
    final saved = await planner.save(SpaceDesign(id: MockIds.next('d'), input: input, plan: plan, createdAt: DateTime.now()));
    expect(saved.isNew, isFalse);
    expect((await planner.savedDesigns()).single.id, saved.id);
    expect((await planner.design(saved.id))!.input.city, 'Multan');
    await planner.delete(saved.id);

    try {
      final w = await ApiWeatherRepository(sellerApi).forCity('Lahore');
      expect(w.days, isNotEmpty);
    } on AppException catch (e) {
      // Provider unreachable from CI is acceptable; must be a clean error.
      expect(e.code, 'weather_unavailable');
    }
  });

  test('account deletion', () async {
    await buyer.deleteAccount();
    await seller.deleteAccount();
    expect(await seller.idToken(), isNull);
  });
}

extension on Listing {
  Listing copyWithNewId() => Listing(
        id: MockIds.next('l'), title: title, categoryId: categoryId, price: price, city: city,
        sellerId: sellerId, sellerName: sellerName, sellerPhone: sellerPhone, createdAt: createdAt, photos: photos,
      );
}
