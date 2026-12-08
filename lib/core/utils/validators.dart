/// Form validators. Each returns an l10n key, or null when the value is fine.
abstract final class Validators {
  static final _email = RegExp(r"^[\w.!#$%&'*+/=?^`{|}~-]+@[\w-]+(\.[\w-]+)+$");

  static String? required(String? v) => (v == null || v.trim().isEmpty) ? 'v_required' : null;

  static String? name(String? v) {
    if (v == null || v.trim().isEmpty) return 'v_required';
    if (v.trim().length < 2) return 'v_name_short';
    if (v.trim().length > 80) return 'v_too_long';
    return null;
  }

  static String? email(String? v) {
    if (v == null || v.trim().isEmpty) return 'v_required';
    return _email.hasMatch(v.trim()) ? null : 'v_email';
  }

  static String? password(String? v) {
    if (v == null || v.isEmpty) return 'v_required';
    if (v.length < 8) return 'v_password_short';
    return null;
  }

  static String? Function(String?) confirm(String Function() original) =>
      (v) => (v == null || v.isEmpty) ? 'v_required' : (v != original() ? 'v_password_match' : null);

  /// Algerian mobile (05/06/07 + 8 digits, or +213 5/6/7...) or any 8-15 digit
  /// international number with a leading +.
  static String? phone(String? v, {bool required = false}) {
    final s = (v ?? '').replaceAll(RegExp(r'[\s\-\.\(\)]'), '');
    if (s.isEmpty) return required ? 'v_required' : null;
    if (RegExp(r'^0[567]\d{8}$').hasMatch(s)) return null;
    if (RegExp(r'^\+213[567]\d{8}$').hasMatch(s)) return null;
    if (RegExp(r'^\+\d{8,15}$').hasMatch(s) && !s.startsWith('+213')) return null;
    return 'v_phone';
  }

  static String? otp(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return 'v_required';
    return RegExp(r'^\d{6,10}$').hasMatch(s) ? null : 'v_code';
  }

  static String? intInRange(String? v, int min, int max) {
    final n = int.tryParse((v ?? '').trim());
    if (n == null) return 'v_number';
    if (n < min || n > max) return 'v_range';
    return null;
  }
}
