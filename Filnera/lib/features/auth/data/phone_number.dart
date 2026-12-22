String normalizePhoneNumber(String input) {
  final value = input.trim();
  final digits = value.replaceAll(RegExp(r'\D'), '');

  if (value.startsWith('+')) {
    final normalized = '+$digits';
    if (RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(normalized)) {
      return '+$digits';
    }
  } else if (RegExp(r'^[6-9]\d{9}$').hasMatch(digits)) {
    return '+91$digits';
  } else if (RegExp(r'^91[6-9]\d{9}$').hasMatch(digits)) {
    return '+$digits';
  }

  throw const FormatException(
    'Enter a valid phone number. Indian mobile numbers can use 10 digits or +91.',
  );
}
