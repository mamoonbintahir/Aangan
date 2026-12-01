import 'json_utils.dart';

enum WeatherCondition { sunny, partlyCloudy, cloudy, rain, storm, fog, cold }

extension WeatherConditionX on WeatherCondition {
  String get emoji => switch (this) {
        WeatherCondition.sunny => '☀️',
        WeatherCondition.partlyCloudy => '⛅',
        WeatherCondition.cloudy => '☁️',
        WeatherCondition.rain => '🌧️',
        WeatherCondition.storm => '⛈️',
        WeatherCondition.fog => '🌫️',
        WeatherCondition.cold => '❄️',
      };

  String get l10nKey => 'wc_$name';

  bool get isWet => this == WeatherCondition.rain || this == WeatherCondition.storm;
}

class WeatherDay {
  const WeatherDay({
    required this.date,
    required this.minC,
    required this.maxC,
    required this.condition,
  });

  final DateTime date;
  final int minC;
  final int maxC;
  final WeatherCondition condition;
}

enum WeatherTip { heat, cold, rain }

class WeatherInfo {
  const WeatherInfo({
    required this.city,
    required this.tempC,
    required this.condition,
    required this.humidity,
    required this.days,
    required this.updatedAt,
    this.isDemo = false,
  });

  final String city;
  final int tempC;
  final WeatherCondition condition;
  final int humidity;
  final List<WeatherDay> days;
  final DateTime updatedAt;

  /// True while served by the mock provider — UI labels it.
  final bool isDemo;

  factory WeatherInfo.fromJson(Map<String, dynamic> j) {
    WeatherCondition cond(Object? v) =>
        WeatherCondition.values.firstWhere((c) => c.name == v, orElse: () => WeatherCondition.partlyCloudy);
    return WeatherInfo(
      city: (j['city'] as String?) ?? '',
      tempC: toInt(j['tempC']),
      condition: cond(j['condition']),
      humidity: toInt(j['humidity']),
      updatedAt: parseDate(j['updatedAt']) ?? DateTime.now(),
      days: ((j['days'] as List?) ?? const []).map((d) {
        final m = asMap(d);
        return WeatherDay(
          date: DateTime.tryParse('${m['date']}') ?? DateTime.now(),
          minC: toInt(m['minC']),
          maxC: toInt(m['maxC']),
          condition: cond(m['condition']),
        );
      }).toList(),
    );
  }

  /// Most relevant animal-care tip for the next 3 days, if any.
  WeatherTip? get tip {
    final next = days.take(3).toList();
    if (next.any((d) => d.maxC >= 38) || tempC >= 38) return WeatherTip.heat;
    if (next.any((d) => d.condition.isWet) || condition.isWet) return WeatherTip.rain;
    if (next.any((d) => d.minC <= 5)) return WeatherTip.cold;
    return null;
  }
}
