import 'dart:async';

import 'package:pipe_it/pipe_it.dart';

import '../registration_context.dart';
import '../services/app_logger.dart';
import '../services/password_hasher.dart';

/// Hashes the plain-text password and stores the result on the context.
///
/// **Class-based pipe** — [PasswordHasher] and [AppLogger] are injected
/// through the constructor. The plain-text password from [RegistrationContext]
/// is never stored; only the hash is carried forward.
class HashPasswordPipe implements Pipe<RegistrationContext> {
  final PasswordHasher hasher;
  final AppLogger logger;

  const HashPasswordPipe({
    required this.hasher,
    required this.logger,
  });

  @override
  FutureOr<PipeResult<RegistrationContext>> handle(
    RegistrationContext context,
  ) {
    logger.info('Hashing password…');
    final hashed = hasher.hash(context.password);
    logger.info('Password hashed successfully.');
    return PipeResult.next(context.copyWith(hashedPassword: hashed));
  }
}
