// DEMO DATA ONLY — used while USE_MOCKS=true. Never shipped as real content.
import '../models/listing.dart';

class MockIds {
  MockIds._();
  static const currentUser = 'u_demo';
  static int _counter = 0;
  /// Temporary id for records not yet saved. The `new_` prefix tells API
  /// repositories to create (POST) instead of update (PATCH).
  static String next(String prefix) =>
      'new_${prefix}_${DateTime.now().microsecondsSinceEpoch}_${_counter++}';
}

Future<void> mockLatency([int ms = 450]) =>
    Future<void>.delayed(Duration(milliseconds: ms));

List<Listing> seedListings() {
  final now = DateTime.now();
  Listing l(
    String id,
    String title,
    String cat,
    int price,
    String city,
    String seller, {
    String? breed,
    String? age,
    int qty = 1,
    int hoursAgo = 2,
    ListingType type = ListingType.sale,
    String desc = '',
  }) =>
      Listing(
        id: id,
        title: title,
        categoryId: cat,
        breed: breed,
        age: age,
        quantity: qty,
        price: price,
        city: city,
        sellerId: 'u_$seller',
        sellerName: seller,
        sellerPhone: '+9230012345${(id.hashCode % 90 + 10).abs()}',
        sellerSince: DateTime(2025, 3, 1),
        createdAt: now.subtract(Duration(hours: hoursAgo)),
        type: type,
        description: desc,
      );

  return [
    l('l1', 'Beetal goat, healthy and active', 'goats', 85000, 'Lahore', 'Ahmed Raza',
        breed: 'Beetal', age: '14 months', hoursAgo: 1,
        desc: 'Home-raised Beetal goat. Eats well. Can be seen in Johar Town.'),
    l('l2', 'Cockatiel pair, hand-tamed', 'parrots', 18000, 'Karachi', 'Sana Malik',
        breed: 'Cockatiel', age: '1 year', qty: 2, hoursAgo: 3,
        desc: 'Friendly pair, used to people. Cage not included.'),
    l('l3', 'Fischer lovebirds breeder pair', 'lovebirds', 9500, 'Islamabad', 'Bilal Khan',
        breed: "Fischer's", qty: 2, hoursAgo: 5),
    l('l4', 'Sahiwal cow, 2nd lactation', 'cows', 320000, 'Multan', 'Haji Aslam',
        breed: 'Sahiwal', age: '5 years', hoursAgo: 8,
        desc: 'Seller states 2nd lactation. Visit the farm near Multan bypass.'),
    l('l5', 'Aseel chicks (6)', 'poultry', 7200, 'Faisalabad', 'Usman Ali',
        breed: 'Aseel', age: '6 weeks', qty: 6, hoursAgo: 10),
    l('l6', 'Teddy goat pair for Eid', 'goats', 110000, 'Rawalpindi', 'Kamran Shah',
        breed: 'Teddy', qty: 2, hoursAgo: 12),
    l('l7', 'Nili-Ravi buffalo', 'buffaloes', 450000, 'Sahiwal', 'Chaudhry Farm',
        breed: 'Nili-Ravi', age: '4 years', hoursAgo: 20),
    l('l8', 'Zebra finches, 10 birds', 'finches', 6000, 'Lahore', 'Hira Noor',
        breed: 'Zebra Finch', qty: 10, hoursAgo: 26),
    l('l9', 'Lakha pigeons pair', 'pigeons', 4500, 'Gujranwala', 'Imran Butt',
        breed: 'Lakha', qty: 2, hoursAgo: 30),
    l('l10', 'Wanted: Kamori goat in Hyderabad', 'goats', 90000, 'Hyderabad', 'Zubair Memon',
        breed: 'Kamori', hoursAgo: 34, type: ListingType.wanted,
        desc: 'Looking for a Kamori goat within this budget.'),
    l('l11', 'Diamond doves', 'doves', 3500, 'Peshawar', 'Faheem Afridi',
        breed: 'Diamond Dove', qty: 2, hoursAgo: 40),
    l('l12', 'Cholistani bull', 'bulls', 380000, 'Bahawalpur', 'Malik Livestock',
        breed: 'Cholistani', age: '3 years', hoursAgo: 48),
    l('l13', 'Budgies, mixed colours', 'parrots', 2400, 'Karachi', 'Ayesha Siddiqui',
        breed: 'Budgerigar', qty: 4, hoursAgo: 55),
    l('l14', 'Golden Misri hens', 'poultry', 12000, 'Sialkot', 'Naveed Iqbal',
        breed: 'Golden Misri', qty: 5, hoursAgo: 60),
    l('l15', 'Kajli sheep', 'sheep', 95000, 'Sargodha', 'Rana Farms',
        breed: 'Kajli', age: '1.5 years', hoursAgo: 70),
    l('l16', 'Sun conure, talking', 'parrots', 65000, 'Lahore', 'Omer Farooq',
        breed: 'Sun Conure', age: '2 years', hoursAgo: 80),
    l('l17', 'Barbari goats (3)', 'goats', 150000, 'Karachi', 'Sohail Baloch',
        breed: 'Barbari', qty: 3, hoursAgo: 90),
    l('l18', 'Red Sindhi cow', 'cows', 280000, 'Hyderabad', 'Ghulam Rasool',
        breed: 'Red Sindhi', hoursAgo: 100),
  ];
}
