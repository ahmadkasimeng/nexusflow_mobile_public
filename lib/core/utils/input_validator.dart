class InputValidator {
  // Username: English letters and numbers only, no spaces, no accents.
  static String? validateUsername(String? value) {
    if (value == null || value.isEmpty) {
      return 'Username is required';
    }
    // Regex: ^[a-zA-Z0-9]+$
    // ^ start of string
    // [a-zA-Z0-9] allowed characters (English letters and numbers)
    // + one or more
    // $ end of string
    final regex = RegExp(r'^[a-zA-Z0-9]+$');
    if (!regex.hasMatch(value)) {
      return 'Username must contain only English letters and numbers, with no spaces or special characters.';
    }
    return null;
  }

  // Email: Standard email validation + no spaces + no weird characters (covered by standard regex usually, but we'll be strict).
  static String? validateEmail(String? value) {
    if (value == null || value.isEmpty) {
      return 'Email is required';
    }
    if (value.contains(' ')) {
      return 'Email cannot contain spaces.';
    }
    // Check for non-ascii characters to ensure "no weird language"
    if (RegExp(r'[^\x00-\x7F]').hasMatch(value)) {
      return 'Email must contain only English characters.';
    }
    // Basic email regex
    final regex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    if (!regex.hasMatch(value)) {
      return 'Please enter a valid email address.';
    }
    return null;
  }

  // Password: Min 6 characters (Classic thing).
  static String? validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }

    if (value.length < 6) {
      return 'Password must be at least 6 characters long.';
    }

    // Must contain only English characters (no Arabic, Cyrillic, etc.)
    if (!RegExp(r'^[\x00-\x7F]+$').hasMatch(value)) {
      return 'Password must contain only English characters.';
    }

    // Must have at least one uppercase
    if (!RegExp(r'[A-Z]').hasMatch(value)) {
      return 'Password must contain at least one uppercase letter.';
    }

    // Must have at least one number
    if (!RegExp(r'[0-9]').hasMatch(value)) {
      return 'Password must contain at least one number.';
    }

    // Must have at least one special character
    if (!RegExp(r'[!@#\$%^&*(),.?":{}|<>_\-]').hasMatch(value)) {
      return 'Password must contain at least one special character.';
    }

    return null;
  }

  static String? validateIpAddress(String? value) {
    if (value == null || value.isEmpty) {
      return 'IP Address is required';
    }
    // Simple IPv4 regex
    final regex = RegExp(
      r'^(?:(?:25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)\.){3}(?:25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)$',
    );
    if (!regex.hasMatch(value)) {
      return 'Enter a valid IPv4 address (e.g. 192.168.1.15)';
    }
    return null;
  }

  static String? validatePort(String? value) {
    if (value == null || value.isEmpty) {
      return 'Port is required';
    }
    final port = int.tryParse(value);
    if (port == null || port < 1 || port > 65535) {
      return 'Enter a valid port (1-65535)';
    }
    return null;
  }
}
