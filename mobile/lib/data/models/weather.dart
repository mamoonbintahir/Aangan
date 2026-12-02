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
    this.rhMean,
  });

  final DateTime date;
  final int minC;
  final int maxC;
  final WeatherCondition condition;
  final int? rhMean;

  /// Livestock heat-stress index for the day's peak.
  double? get thiMax => rhMean == null ? null : thi(maxC.toDouble(), rhMean!.toDouble());
}

enum WeatherTip { heat, cold, rain }

enum Season { summer, monsoon, autumn, winter }

/// Livestock heat stress (cattle/buffalo thresholds).
enum HeatStress { none, mild, moderate, severe, danger }

enum BirdComfort { comfortable, hot, danger, cold }

/// Pakistan seasons by month (plains).
Season seasonFor(DateTime d) => switch (d.month) {
      4 || 5 || 6 => Season.summer,
      7 || 8 || 9 => Season.monsoon,
      10 || 11 => Season.autumn,
      _ => Season.winter,
    };

/// Temperature-Humidity Index (NRC 1971).
double thi(double tempC, double rh) =>
    (((1.8 * tempC + 32) - (0.55 - 0.0055 * rh) * (1.8 * tempC - 26)) * 10).round() / 10;

HeatStress heatStressFor(double v) {
  if (v < 72) return HeatStress.none;
  if (v < 79) return HeatStress.mild;
  if (v < 89) return HeatStress.moderate;
  if (v < 99) return HeatStress.severe;
  return HeatStress.danger;
}

BirdComfort birdComfortFor(int maxC, int minC) {
  if (maxC >= 40) return BirdComfort.danger;
  if (maxC >= 35) return BirdComfort.hot;
  if (minC <= 8) return BirdComfort.cold;
  return BirdComfort.comfortable;
}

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

  Season get season => seasonFor(updatedAt);

  /// Today's peak THI (current conditions or the day's max, whichever is higher).
  double get thiToday {
    final now = thi(tempC.toDouble(), humidity.toDouble());
    final peak = days.isEmpty ? null : days.first.thiMax;
    return peak != null && peak > now ? peak : now;
  }

  HeatStress get heatStress => heatStressFor(thiToday);
  BirdComfort get birdComfort =>
      days.isEmpty ? birdComfortFor(tempC, tempC) : birdComfortFor(days.first.maxC, days.first.minC);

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
          rhMean: m['rhMean'] == null ? null : toInt(m['rhMean']),
        );
      }).toList(),
    );
  }

  /// Most relevant animal-care tip for the next 3 days, if any.
  WeatherTip? get tip {
    final next = days.take(3).toList();
    if (next.any((d) => d.maxC >= 38 || (d.thiMax ?? 0) >= 79) || tempC >= 38) return WeatherTip.heat;
    if (next.any((d) => d.condition.isWet) || condition.isWet) return WeatherTip.rain;
    if (next.any((d) => d.minC <= 5)) return WeatherTip.cold;
    return null;
  }
}
