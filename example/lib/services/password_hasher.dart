import 'dart:convert';

/// Produces a deterministic hash of a plain-text password.
///
/// This uses a simple Base64 encoding as a stand-in for a real hashing
/// algorithm (e.g., bcrypt or Argon2). It is injected into pipes via
/// constructor injection and has no knowledge of `pipe_it`.
///
/// Do **not** use this in production.
class PasswordHasher {
  final String _pepper;

  const PasswordHasher({String pepper = 'pipe_it_demo_pepper'})
      : _pepper = pepper;

  /// Returns a Base64-encoded hash of [plaintext] combined with the pepper.
  String hash(String plaintext) {
    final combined = '$_pepper:$plaintext';
    return base64Encode(utf8.encode(combined));
  }
}
