import '../catalog.dart';

enum ListingStatus { draft, active, sold }

/// V1 listing types: an animal offered for sale, or a buyer's "wanted" post.
enum ListingType { sale, wanted }

enum ListingSort { newest, priceLow, priceHigh }

class Listing {
  const Listing({
    required this.id,
    required this.title,
    required this.categoryId,
    required this.price,
    required this.city,
    required this.sellerId,
    required this.sellerName,
    required this.sellerPhone,
    required this.createdAt,
    this.breed,
    this.age,
    this.quantity = 1,
    this.description = '',
    this.photos = const [],
    this.status = ListingStatus.active,
    this.type = ListingType.sale,
    this.sellerSince,
  });

  final String id;
  final String title;
  final String categoryId;
  final String? breed;
  final String? age; // seller-provided free text, e.g. "8 months"
  final int quantity;
  final int price; // PKR
  final String city;
  final String description;
  final List<String> photos;
  final ListingStatus status;
  final ListingType type;
  final String sellerId;
  final String sellerName;
  final String sellerPhone;
  final DateTime? sellerSince;
  final DateTime createdAt;

  AnimalCategory get category => Catalog.byId(categoryId);

  /// No seller verification exists in V1 — never show a "verified" badge.
  bool get sellerVerified => false;

  Listing copyWith({
    String? title,
    String? categoryId,
    String? breed,
    String? age,
    int? quantity,
    int? price,
    String? city,
    String? description,
    List<String>? photos,
    ListingStatus? status,
    ListingType? type,
  }) {
    return Listing(
      id: id,
      title: title ?? this.title,
      categoryId: categoryId ?? this.categoryId,
      breed: breed ?? this.breed,
      age: age ?? this.age,
      quantity: quantity ?? this.quantity,
      price: price ?? this.price,
      city: city ?? this.city,
      description: description ?? this.description,
      photos: photos ?? this.photos,
      status: status ?? this.status,
      type: type ?? this.type,
      sellerId: sellerId,
      sellerName: sellerName,
      sellerPhone: sellerPhone,
      sellerSince: sellerSince,
      createdAt: createdAt,
    );
  }
}

class ListingQuery {
  const ListingQuery({
    this.text = '',
    this.group,
    this.categoryId,
    this.city,
    this.minPrice,
    this.maxPrice,
    this.type,
    this.sort = ListingSort.newest,
  });

  final String text;
  final AnimalGroup? group;
  final String? categoryId;
  final String? city;
  final int? minPrice;
  final int? maxPrice;
  final ListingType? type;
  final ListingSort sort;

  int get activeFilterCount => [
        group != null || categoryId != null,
        city != null,
        minPrice != null || maxPrice != null,
        type != null,
      ].where((b) => b).length;

  ListingQuery withText(String value) => ListingQuery(
        text: value,
        group: group,
        categoryId: categoryId,
        city: city,
        minPrice: minPrice,
        maxPrice: maxPrice,
        type: type,
        sort: sort,
      );

  ListingQuery withSort(ListingSort value) => ListingQuery(
        text: text,
        group: group,
        categoryId: categoryId,
        city: city,
        minPrice: minPrice,
        maxPrice: maxPrice,
        type: type,
        sort: value,
      );

  /// Same text + sort, filters cleared.
  ListingQuery cleared() => ListingQuery(text: text, sort: sort);
}

class PagedResult<T> {
  const PagedResult({required this.items, required this.hasMore});
  final List<T> items;
  final bool hasMore;
}
