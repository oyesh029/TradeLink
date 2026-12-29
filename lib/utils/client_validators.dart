import '../core/security/security_service.dart';

/// Input validators and normalization helpers for the Clients & Partners
/// Cloud Firestore CRUD module.
class ClientValidators {
  ClientValidators._();

  static final RegExp _emailRegex = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
  );

  static final RegExp _phoneAllowedChars = RegExp(r'^\+?[0-9\s\-()]+$');

  /// Normalizes a company name for case-insensitive duplicate checks.
  static String normalizeCompanyName(String raw) {
    return raw.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
  }

  /// Extracts digits from a phone number for consistent duplicate checks.
  static String normalizePhone(String raw) {
    return raw.replaceAll(RegExp(r'[^0-9]'), '');
  }

  static String? validateCompanyName(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Company name is required.';
    }
    if (SecurityService.hasUnsafeControlChars(trimmed)) {
      return 'Company name contains unsupported control characters.';
    }
    if (trimmed.length < 2) {
      return 'Company name must be at least 2 characters.';
    }
    if (trimmed.length > 50) {
      return 'Company name must not exceed 50 characters.';
    }
    return null;
  }

  static String? validateContactPerson(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Contact person name is required.';
    }
    if (SecurityService.hasUnsafeControlChars(trimmed)) {
      return 'Contact person contains unsupported control characters.';
    }
    if (trimmed.length < 2) {
      return 'Contact person must be at least 2 characters.';
    }
    if (trimmed.length > 50) {
      return 'Contact person must not exceed 50 characters.';
    }
    return null;
  }

  static String? validateCountry(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Country & city is required.';
    }
    if (SecurityService.hasUnsafeControlChars(trimmed)) {
      return 'Country & city contains unsupported control characters.';
    }
    if (trimmed.length < 2) {
      return 'Country & city must be at least 2 characters.';
    }
    if (trimmed.length > 40) {
      return 'Country & city must not exceed 40 characters.';
    }
    return null;
  }

  static String? validateEmail(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Email address is required.';
    }
    if (trimmed.length > 100 || !_emailRegex.hasMatch(trimmed)) {
      return 'Enter a valid email address (e.g. trader@company.com).';
    }
    return null;
  }

  static String? validatePhone(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Phone number is required.';
    }
    if (!_phoneAllowedChars.hasMatch(trimmed)) {
      return 'Phone number may only contain digits, +, spaces, or hyphens.';
    }
    final digitsOnly = normalizePhone(trimmed);
    if (digitsOnly.length < 10 || digitsOnly.length > 15) {
      return 'Phone number must contain between 10 and 15 digits.';
    }
    if (trimmed.length > 20) {
      return 'Phone number must not exceed 20 characters.';
    }
    return null;
  }

  static String? validateTradeVolume(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Trade volume (USD) is required.';
    }
    final parsed = double.tryParse(trimmed);
    if (parsed == null) {
      return 'Enter a valid numeric amount (numbers only).';
    }
    if (parsed <= 0) {
      return 'Trade volume must be greater than 0.';
    }
    if (parsed > 100000000) {
      return 'Trade volume cannot exceed \$100,000,000.';
    }
    return null;
  }

  static String? validateTotalDeals(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Total deals count is required.';
    }
    final parsed = int.tryParse(trimmed);
    if (parsed == null) {
      return 'Enter a whole number only (no decimals).';
    }
    if (parsed < 1 || parsed > 10000) {
      return 'Total deals must be between 1 and 10,000.';
    }
    return null;
  }

  static String? validateRating(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Partner rating is required.';
    }
    final parsed = double.tryParse(trimmed);
    if (parsed == null) {
      return 'Enter a valid numeric rating (e.g. 4.5).';
    }
    if (parsed < 1.0 || parsed > 5.0) {
      return 'Rating must be between 1.0 and 5.0.';
    }
    return null;
  }

  static String? validatePaymentTerms(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Payment terms are required.';
    }
    if (SecurityService.hasUnsafeControlChars(trimmed)) {
      return 'Payment terms contain unsupported control characters.';
    }
    if (trimmed.length < 2) {
      return 'Payment terms must be at least 2 characters.';
    }
    if (trimmed.length > 40) {
      return 'Payment terms must not exceed 40 characters.';
    }
    return null;
  }

  static String? validatePassword(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Password is required.';
    }
    if (trimmed.length < 6) {
      return 'Password must be at least 6 characters.';
    }
    return null;
  }
}
