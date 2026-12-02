import '../reproduction.dart';
import 'json_utils.dart';

enum BreedingStatus { expecting, done, failed }

enum BreedingMethod { natural, ai }

/// One cross/insemination (livestock) or clutch (birds).
class BreedingRecord {
  const BreedingRecord({
    required this.id,
    required this.animalId,
    required this.kind,
    required this.startDate,
    this.method = BreedingMethod.natural,
    this.sireName,
    this.sireBreed,
    this.semenCode,
    this.eggs,
    this.expectedDate,
    this.expectedMin,
    this.expectedMax,
    this.status = BreedingStatus.expecting,
    this.outcomeDate,
    this.youngCount,
    this.males,
    this.females,
    this.photos = const [],
    this.notes,
  });

  final String id;
  final String animalId;
  final BreedingKind kind;

  /// Mating/insemination date, or the date eggs were laid / incubation began.
  final DateTime startDate;
  final BreedingMethod method;
  final String? sireName;
  final String? sireBreed;
  final String? semenCode;
  final int? eggs;
  final DateTime? expectedDate;
  final DateTime? expectedMin;
  final DateTime? expectedMax;
  final BreedingStatus status;
  final DateTime? outcomeDate;
  final int? youngCount;
  final int? males;
  final int? females;
  final List<String> photos;
  final String? notes;

  bool get isNew => id.startsWith('new_');

  /// Days until the expected date (negative = overdue).
  int? daysLeft([DateTime? now]) {
    final e = expectedDate;
    if (e == null) return null;
    final n = now ?? DateTime.now();
    return DateTime(e.year, e.month, e.day).difference(DateTime(n.year, n.month, n.day)).inDays;
  }

  /// Fills expected dates from reproduction figures (demo mode / preview).
  BreedingRecord withExpected(Repro? r) => r == null
      ? this
      : copyWith(expectedDate: r.expected(startDate), expectedMin: r.earliest(startDate), expectedMax: r.latest(startDate));

  BreedingRecord copyWith({
    String? id,
    DateTime? startDate,
    BreedingMethod? method,
    String? sireName,
    String? sireBreed,
    String? semenCode,
    int? eggs,
    DateTime? expectedDate,
    DateTime? expectedMin,
    DateTime? expectedMax,
    BreedingStatus? status,
    DateTime? outcomeDate,
    int? youngCount,
    int? males,
    int? females,
    List<String>? photos,
    String? notes,
  }) =>
      BreedingRecord(
        id: id ?? this.id,
        animalId: animalId,
        kind: kind,
        startDate: startDate ?? this.startDate,
        method: method ?? this.method,
        sireName: sireName ?? this.sireName,
        sireBreed: sireBreed ?? this.sireBreed,
        semenCode: semenCode ?? this.semenCode,
        eggs: eggs ?? this.eggs,
        expectedDate: expectedDate ?? this.expectedDate,
        expectedMin: expectedMin ?? this.expectedMin,
        expectedMax: expectedMax ?? this.expectedMax,
        status: status ?? this.status,
        outcomeDate: outcomeDate ?? this.outcomeDate,
        youngCount: youngCount ?? this.youngCount,
        males: males ?? this.males,
        females: females ?? this.females,
        photos: photos ?? this.photos,
        notes: notes ?? this.notes,
      );

  factory BreedingRecord.fromJson(Map<String, dynamic> j) => BreedingRecord(
        id: j['id'] as String,
        animalId: (j['animalId'] as String?) ?? '',
        kind: j['kind'] == 'clutch' ? BreedingKind.clutch : BreedingKind.birth,
        startDate: parseDate(j['startDate']) ?? DateTime.now(),
        method: j['method'] == 'ai' ? BreedingMethod.ai : BreedingMethod.natural,
        sireName: str(j['sireName']),
        sireBreed: str(j['sireBreed']),
        semenCode: str(j['semenCode']),
        eggs: j['eggs'] == null ? null : toInt(j['eggs']),
        expectedDate: parseDate(j['expectedDate']),
        expectedMin: parseDate(j['expectedMin']),
        expectedMax: parseDate(j['expectedMax']),
        status: BreedingStatus.values.firstWhere((s) => s.name == j['status'], orElse: () => BreedingStatus.expecting),
        outcomeDate: parseDate(j['outcomeDate']),
        youngCount: j['youngCount'] == null ? null : toInt(j['youngCount']),
        males: j['males'] == null ? null : toInt(j['males']),
        females: j['females'] == null ? null : toInt(j['females']),
        photos: strList(j['photos']),
        notes: str(j['notes']),
      );

  Map<String, dynamic> toApi() => {
        'startDate': startDate.toUtc().toIso8601String(),
        'method': method.name,
        'sireName': sireName,
        'sireBreed': sireBreed,
        'semenCode': semenCode,
        'eggs': eggs,
        'status': status.name,
        'outcomeDate': outcomeDate?.toUtc().toIso8601String(),
        'youngCount': youngCount,
        'males': males,
        'females': females,
        'photos': photos,
        'notes': notes,
      };
}

class BreedingStats {
  const BreedingStats({
    required this.completed,
    required this.failed,
    required this.expecting,
    required this.totalYoung,
    this.avgYoung,
    this.avgEggs,
    this.hatchRate,
  });

  /// Births given (livestock) / clutches hatched (birds).
  final int completed;
  final int failed;
  final int expecting;
  final int totalYoung;
  final double? avgYoung;
  final double? avgEggs;
  final int? hatchRate;

  factory BreedingStats.fromJson(Map<String, dynamic> j) => BreedingStats(
        completed: toInt(j['completed']),
        failed: toInt(j['failed']),
        expecting: toInt(j['expecting']),
        totalYoung: toInt(j['totalYoung']),
        avgYoung: toDouble(j['avgYoung']),
        avgEggs: toDouble(j['avgEggs']),
        hatchRate: j['hatchRate'] == null ? null : toInt(j['hatchRate']),
      );

  /// Same rules as the backend (used in demo mode).
  factory BreedingStats.compute(List<BreedingRecord> records) {
    final done = records.where((r) => r.status == BreedingStatus.done).toList();
    double? avg(Iterable<int> xs) => xs.isEmpty ? null : ((xs.reduce((a, b) => a + b) / xs.length) * 10).round() / 10;
    final withEggs = records.where((r) => r.eggs != null);
    final hatchedWithEggs = done.where((r) => (r.eggs ?? 0) > 0).toList();
    final eggs = hatchedWithEggs.fold<int>(0, (a, r) => a + r.eggs!);
    return BreedingStats(
      completed: done.length,
      failed: records.where((r) => r.status == BreedingStatus.failed).length,
      expecting: records.where((r) => r.status == BreedingStatus.expecting).length,
      totalYoung: done.fold<int>(0, (a, r) => a + (r.youngCount ?? 0)),
      avgYoung: avg(done.map((r) => r.youngCount ?? 0)),
      avgEggs: avg(withEggs.map((r) => r.eggs!)),
      hatchRate: eggs == 0 ? null : (hatchedWithEggs.fold<int>(0, (a, r) => a + (r.youngCount ?? 0)) * 100 / eggs).round(),
    );
  }
}

class BreedingSummary {
  const BreedingSummary({required this.kind, required this.stats, required this.records, this.repro});
  final BreedingKind kind;
  final Repro? repro;
  final BreedingStats stats;
  final List<BreedingRecord> records;
}
