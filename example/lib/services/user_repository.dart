import 'dart:math';

/// A simple in-memory user store used for demonstration purposes.
///
/// In a real application this would be backed by a database. It is injected
/// into pipes via constructor injection and has no knowledge of `pipe_it`.
class UserRepository {
  final Map<String, UserRecord> _users = {};
  final Random _random = Random();

  /// Returns `true` if [normalizedEmail] is already registered.
  bool emailExists(String normalizedEmail) =>
      _users.containsKey(normalizedEmail);

  /// Persists a new user and returns the generated user ID.
  ///
  /// Throws [StateError] if [normalizedEmail] is already taken.
  String createUser({
    required String normalizedEmail,
    required String username,
    required String hashedPassword,
  }) {
    if (emailExists(normalizedEmail)) {
      throw StateError('Email "$normalizedEmail" is already registered.');
    }
    final id = 'usr_${_random.nextInt(900000) + 100000}';
    _users[normalizedEmail] = UserRecord(
      id: id,
      email: normalizedEmail,
      username: username,
      hashedPassword: hashedPassword,
    );
    return id;
  }

  /// Returns all stored users (useful for inspecting results in the demo).
  Iterable<UserRecord> get all => _users.values;
}

class UserRecord {
  final String id;
  final String email;
  final String username;
  final String hashedPassword;

  const UserRecord({
    required this.id,
    required this.email,
    required this.username,
    required this.hashedPassword,
  });

  @override
  String toString() =>
      'UserRecord(id: $id, email: $email, username: $username)';
}
