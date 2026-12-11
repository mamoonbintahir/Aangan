/// Small JSON helpers shared by model parsers.
DateTime? parseDate(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
String? str(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
int toInt(Object? v, [int fallback = 0]) => v is num ? v.toInt() : int.tryParse('$v') ?? fallback;
double? toDouble(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
List<String> strList(Object? v) => v is List ? v.whereType<String>().toList() : const [];
Map<String, dynamic> asMap(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

/// Removes null values (keeps the API payload minimal).
Map<String, dynamic> compact(Map<String, dynamic> m) => Map.of(m)..removeWhere((_, v) => v == null);
