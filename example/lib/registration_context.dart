/// The user-defined context type that flows through the registration pipeline.
///
/// This class is entirely defined by the application — `pipe_it` has no
/// knowledge of it and places no requirements on it. Each pipe receives the
/// current [RegistrationContext] and returns a [PipeResult<RegistrationContext>]
/// that may carry an updated copy of this object.
///
/// Mutable fields (`normalizedEmail`, `hashedPassword`, `createdUserId`) start
/// as `null` and are filled in progressively by pipes further down the
/// pipeline.
class RegistrationContext {
  /// The raw email address supplied by the user.
  final String email;

  /// The raw plain-text password supplied by the user.
  final String password;

  /// The desired display name supplied by the user.
  final String username;

  /// Set by [NormalizeEmailPipe] — trimmed and lowercased version of [email].
  final String? normalizedEmail;

  /// Set by [HashPasswordPipe] — the hashed representation of [password].
  final String? hashedPassword;

  /// Set by [CreateUserPipe] — the identifier assigned to the new user record.
  final String? createdUserId;

  const RegistrationContext({
    required this.email,
    required this.password,
    required this.username,
    this.normalizedEmail,
    this.hashedPassword,
    this.createdUserId,
  });

  /// Returns a copy of this context with the specified fields replaced.
  RegistrationContext copyWith({
    String? email,
    String? password,
    String? username,
    String? normalizedEmail,
    String? hashedPassword,
    String? createdUserId,
  }) =>
      RegistrationContext(
        email: email ?? this.email,
        password: password ?? this.password,
        username: username ?? this.username,
        normalizedEmail: normalizedEmail ?? this.normalizedEmail,
        hashedPassword: hashedPassword ?? this.hashedPassword,
        createdUserId: createdUserId ?? this.createdUserId,
      );

  @override
  String toString() => 'RegistrationContext('
      'email: $email, '
      'username: $username, '
      'normalizedEmail: $normalizedEmail, '
      'hashedPassword: ${hashedPassword != null ? "[hashed]" : null}, '
      'createdUserId: $createdUserId'
      ')';
}
