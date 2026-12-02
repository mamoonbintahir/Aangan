import 'json_utils.dart';

/// Snapshot of an animal shared on the feed.
class SharedAnimal {
  const SharedAnimal({
    required this.categoryId,
    this.name,
    this.breed,
    this.sex,
    this.birthDate,
    this.quantity = 1,
    this.photo,
    this.births = 0,
    this.avgYoung,
    this.kind,
  });

  final String categoryId;
  final String? name;
  final String? breed;
  final String? sex;
  final DateTime? birthDate;
  final int quantity;
  final String? photo;
  final int births;
  final double? avgYoung;
  final String? kind; // 'birth' | 'clutch'

  factory SharedAnimal.fromJson(Map<String, dynamic> j) => SharedAnimal(
        categoryId: (j['categoryKey'] as String?) ?? '',
        name: str(j['name']),
        breed: str(j['breed']),
        sex: str(j['sex']),
        birthDate: parseDate(j['birthDate']),
        quantity: toInt(j['quantity'], 1),
        photo: str(j['photo']),
        births: toInt(j['births']),
        avgYoung: toDouble(j['avgYoung']),
        kind: str(j['kind']),
      );
}

class Post {
  const Post({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.createdAt,
    this.authorCity,
    this.text = '',
    this.photos = const [],
    this.animal,
    this.likeCount = 0,
    this.commentCount = 0,
    this.likedByMe = false,
    this.mine = false,
  });

  final String id;
  final String authorId;
  final String authorName;
  final String? authorCity;
  final String text;
  final List<String> photos;
  final SharedAnimal? animal;
  final int likeCount;
  final int commentCount;
  final bool likedByMe;
  final bool mine;
  final DateTime createdAt;

  Post copyWith({int? likeCount, int? commentCount, bool? likedByMe}) => Post(
        id: id,
        authorId: authorId,
        authorName: authorName,
        authorCity: authorCity,
        text: text,
        photos: photos,
        animal: animal,
        likeCount: likeCount ?? this.likeCount,
        commentCount: commentCount ?? this.commentCount,
        likedByMe: likedByMe ?? this.likedByMe,
        mine: mine,
        createdAt: createdAt,
      );

  factory Post.fromJson(Map<String, dynamic> j) {
    final a = asMap(j['author']);
    return Post(
      id: j['id'] as String,
      authorId: (a['id'] as String?) ?? '',
      authorName: (a['name'] as String?) ?? '',
      authorCity: str(a['city']),
      text: (j['text'] as String?) ?? '',
      photos: strList(j['photos']),
      animal: j['animal'] is Map ? SharedAnimal.fromJson(asMap(j['animal'])) : null,
      likeCount: toInt(j['likeCount']),
      commentCount: toInt(j['commentCount']),
      likedByMe: j['likedByMe'] == true,
      mine: j['mine'] == true,
      createdAt: parseDate(j['createdAt']) ?? DateTime.now(),
    );
  }
}

class PostComment {
  const PostComment({required this.id, required this.text, required this.authorName, required this.createdAt, this.mine = false, this.authorId = ''});
  final String id;
  final String text;
  final String authorId;
  final String authorName;
  final bool mine;
  final DateTime createdAt;

  factory PostComment.fromJson(Map<String, dynamic> j) {
    final a = asMap(j['author']);
    return PostComment(
      id: j['id'] as String,
      text: (j['text'] as String?) ?? '',
      authorId: (a['id'] as String?) ?? '',
      authorName: (a['name'] as String?) ?? '',
      mine: j['mine'] == true,
      createdAt: parseDate(j['createdAt']) ?? DateTime.now(),
    );
  }
}
