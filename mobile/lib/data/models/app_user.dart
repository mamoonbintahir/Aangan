enum Interest { birds, livestock, both }

class AppUser {
  const AppUser({
    required this.id,
    required this.phone,
    this.name = '',
    this.city,
    this.interest,
    this.onboardingDone = false,
    this.locationAllowed = false,
    this.createdAt,
    this.language,
  });

  final String id;
  final String phone; // E.164, e.g. +923001234567
  final String name;
  final String? city;
  final Interest? interest;
  final bool onboardingDone;
  final bool locationAllowed;
  final DateTime? createdAt;
  final String? language; // 'en' | 'ur'

  String get firstName => name.trim().split(' ').first;

  AppUser copyWith({
    String? phone,
    String? name,
    String? city,
    Interest? interest,
    bool? onboardingDone,
    bool? locationAllowed,
    String? language,
  }) {
    return AppUser(
      id: id,
      phone: phone ?? this.phone,
      name: name ?? this.name,
      city: city ?? this.city,
      interest: interest ?? this.interest,
      onboardingDone: onboardingDone ?? this.onboardingDone,
      locationAllowed: locationAllowed ?? this.locationAllowed,
      createdAt: createdAt,
      language: language ?? this.language,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'phone': phone,
        'name': name,
        'city': city,
        'interest': interest?.name,
        'onboardingDone': onboardingDone,
        'locationAllowed': locationAllowed,
        'createdAt': createdAt?.toIso8601String(),
        'language': language,
      };

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'] as String,
        phone: (j['phone'] as String?) ?? '',
        name: (j['name'] as String?) ?? '',
        city: j['city'] as String?,
        interest: Interest.values
            .where((i) => i.name == j['interest'])
            .firstOrNull,
        onboardingDone: (j['onboardingDone'] as bool?) ?? false,
        locationAllowed: (j['locationAllowed'] as bool?) ?? false,
        createdAt: j['createdAt'] == null
            ? null
            : DateTime.tryParse(j['createdAt'] as String),
        language: j['language'] as String?,
      );
}
