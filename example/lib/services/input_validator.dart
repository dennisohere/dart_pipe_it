/// Validates raw registration input fields.
///
/// This is a plain collaborator class — it has no knowledge of `pipe_it`.
/// It is injected into pipes via constructor injection.
class InputValidator {
  static const int _minPasswordLength = 8;

  /// Throws [ArgumentError] if [email] is blank or lacks a basic `@` symbol.
  void validateEmail(String email) {
    if (email.trim().isEmpty) {
      throw ArgumentError('Email address must not be empty.');
    }
    if (!email.contains('@')) {
      throw ArgumentError('Email address is not valid: "$email".');
    }
  }

  /// Throws [ArgumentError] if [password] is too short.
  void validatePassword(String password) {
    if (password.length < _minPasswordLength) {
      throw ArgumentError(
        'Password must be at least $_minPasswordLength characters long.',
      );
    }
  }

  /// Throws [ArgumentError] if [username] is blank.
  void validateUsername(String username) {
    if (username.trim().isEmpty) {
      throw ArgumentError('Username must not be empty.');
    }
  }
}
