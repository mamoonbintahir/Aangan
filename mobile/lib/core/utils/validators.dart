import 'formatters.dart';

/// Pakistani mobile number helpers. Stored format is E.164: +923XXXXXXXXX.
class PkPhone {
  PkPhone._();

  /// Accepts 03001234567, 3001234567, +923001234567, 00923001234567,
  /// 923001234567 (spaces/dashes allowed). Returns +92… or null.
  static String? normalize(String input) {
    var d = input.replaceAll(RegExp(r'[\s\-()]'), '');
    if (d.startsWith('+92')) {
      d = d.substring(3);
    } else if (d.startsWith('0092')) {
      d = d.substring(4);
    } else if (d.startsWith('92') && d.length == 12) {
      d = d.substring(2);
    } else if (d.startsWith('0')) {
      d = d.substring(1);
    }
    if (!RegExp(r'^3\d{9}$').hasMatch(d)) return null;
    return '+92$d';
  }

  /// +923001234567 → "+92 300 1234567"
  static String display(String e164) {
    if (e164.length != 13) return e164;
    return '+92 ${e164.substring(3, 6)} ${e164.substring(6)}';
  }

  /// Digits only, as WhatsApp's wa.me links expect.
  static String whatsappDigits(String e164) => e164.replaceAll('+', '');
}

/// Validators return an l10n KEY (translated by the field) or null if valid.
class Validators {
  Validators._();

  static String? required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'v_required' : null;

  static String? name(String? v) {
    final t = v?.trim() ?? '';
    if (t.length < 2 || t.length > 40) return 'v_name';
    return null;
  }

  static String? phone(String? v) =>
      PkPhone.normalize(v ?? '') == null ? 'v_phone' : null;

  static String? otp(String? v) =>
      RegExp(r'^\d{6}$').hasMatch(v?.trim() ?? '') ? null : 'v_otp';

  /// Required, at least 2 characters (reminder titles etc.).
  static String? shortText(String? v) =>
      (v?.trim().length ?? 0) < 2 ? 'v_required' : null;

  static String? listingTitle(String? v) {
    final t = v?.trim() ?? '';
    if (t.length < 5 || t.length > 70) return 'v_title';
    return null;
  }

  static String? price(String? v) {
    final p = Fmt.parsePrice(v ?? '');
    if (p == null || p < 1 || p > 100000000) return 'v_price';
    return null;
  }

  static String? quantity(String? v) {
    final q = int.tryParse(v?.trim() ?? '');
    if (q == null || q < 1 || q > 10000) return 'v_quantity';
    return null;
  }

  static String? dimension(String? v) {
    final d = double.tryParse(v?.trim() ?? '');
    if (d == null || d <= 0 || d > 1000) return 'v_dimension';
    return null;
  }

  static String? optionalDimension(String? v) =>
      (v == null || v.trim().isEmpty) ? null : dimension(v);

  static String? maxLength(String? v, int max) =>
      (v ?? '').length > max ? 'v_too_long' : null;
}
