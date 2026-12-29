/// Form checks for a friendly user experience.
/// The PHP API must repeat every one of them: the app cannot be trusted.
abstract final class Validators {
  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  static String? fullName(String? value) {
    final text = value?.trim() ?? '';
    if (text.length < 3) return 'Enter your full name';
    if (text.length > 100) return 'Name is too long';
    return null;
  }

  static String? email(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Enter your email address';
    if (text.length > 190 || !_email.hasMatch(text)) {
      return 'Enter a valid email address';
    }
    return null;
  }

  /// Used at login, where only presence matters.
  static String? requiredPassword(String? value) =>
      (value == null || value.isEmpty) ? 'Enter your password' : null;

  /// Used when choosing a new password.
  static String? newPassword(String? value) {
    final text = value ?? '';
    if (text.length < 8) return 'Use at least 8 characters';
    if (text.length > 72) return 'Use at most 72 characters';
    if (!text.contains(RegExp('[A-Za-z]')) || !text.contains(RegExp('[0-9]'))) {
      return 'Include at least one letter and one number';
    }
    return null;
  }

  static String? confirmPassword(String? value, String original) =>
      value == original ? null : 'Passwords do not match';

  static String? captcha(String? value) =>
      (value?.trim().length == 5) ? null : 'Enter the 5 characters shown';

  static String? emailCode(String? value) =>
      RegExp(r'^[0-9]{6}$').hasMatch(value?.trim() ?? '')
      ? null
      : 'Enter the 6-digit code';
}
