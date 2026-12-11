import 'package:flutter/widgets.dart';

import '../l10n/app_strings.dart';

/// "8 months", "2 years", "2 years 3 months".
String ageLabel(BuildContext context, int months) {
  if (months < 24) return context.trf('age_months', {'n': '$months'});
  final y = months ~/ 12, m = months % 12;
  return m == 0
      ? context.trf('age_years', {'n': '$y'})
      : context.trf('age_years_months', {'y': '$y', 'm': '$m'});
}
