import 'dart:async';

import 'package:pipe_it/pipe_it.dart';

import '../registration_context.dart';
import '../services/app_logger.dart';
import '../services/user_repository.dart';

/// Checks whether the normalized email address is already registered.
///
/// **Class-based pipe** — [UserRepository] and [AppLogger] are injected
/// through the constructor. This pipe reads [RegistrationContext.normalizedEmail]
/// which is guaranteed to be set by [NormalizeEmailPipe] earlier in the
/// pipeline.
///
/// Returns [PipeResult.fail] if the email is a duplicate so no user record is
/// created and the caller receives a clear error.
class CheckDuplicateEmailPipe implements Pipe<RegistrationContext> {
  final UserRepository repository;
  final AppLogger logger;

  const CheckDuplicateEmailPipe({
    required this.repository,
    required this.logger,
  });

  @override
  FutureOr<PipeResult<RegistrationContext>> handle(
    RegistrationContext context,
  ) {
    final email = context.normalizedEmail!;
    logger.info('Checking for duplicate email "$email"…');

    if (repository.emailExists(email)) {
      final error = StateError('Email "$email" is already registered.');
      logger.error('Duplicate email detected.');
      return PipeResult.fail(context, error);
    }

    logger.info('Email is available.');
    return PipeResult.next(context);
  }
}
