/// Pure validation helpers shared by the auth UI and unit tests.
/// These mirror the backend rules exactly.

final RegExp _mobileRe = RegExp(r'^[6-9]\d{9}$');
final RegExp _emailRe =
    RegExp(r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$');

/// Indian mobile: 10 digits starting with 6-9. Accepts an optional
/// leading `+91` / `91` / `0` prefix and ignores spaces and dashes.
bool isValidIndianMobile(String input) {
  var digits = input.replaceAll(RegExp(r'[\s-]'), '');
  if (digits.startsWith('+91')) digits = digits.substring(3);
  if (digits.length == 12 && digits.startsWith('91')) {
    digits = digits.substring(2);
  }
  if (digits.length == 11 && digits.startsWith('0')) {
    digits = digits.substring(1);
  }
  return _mobileRe.hasMatch(digits);
}

/// Normalises a mobile number to the bare 10-digit form the backend expects.
String normalizeIndianMobile(String input) {
  var digits = input.replaceAll(RegExp(r'[\s-]'), '');
  if (digits.startsWith('+91')) digits = digits.substring(3);
  if (digits.length == 12 && digits.startsWith('91')) {
    digits = digits.substring(2);
  }
  if (digits.length == 11 && digits.startsWith('0')) {
    digits = digits.substring(1);
  }
  return digits;
}

bool isValidEmail(String input) => _emailRe.hasMatch(input.trim());

/// Age must be a whole number between 5 and 120 inclusive.
bool isValidAge(Object? value) {
  final int? age = value is int ? value : int.tryParse('${value ?? ''}'.trim());
  if (age == null) return false;
  return age >= 5 && age <= 120;
}

/// Password must be at least 8 characters.
bool passwordOk(String password) => password.length >= 8;

/// Display name must be 2-60 characters after trimming.
bool isValidName(String name) {
  final trimmed = name.trim();
  return trimmed.length >= 2 && trimmed.length <= 60;
}
