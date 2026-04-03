import 'dart:async';

import 'package:pipe_it/pipe_it.dart';

import '../registration_context.dart';
import '../services/app_logger.dart';
import '../services/user_repository.dart';

/// Persists the new user to the repository using the data accumulated by
/// previous pipes and sets [RegistrationContext.createdUserId] on the context.
///
/// **Class-based pipe** — [UserRepository] and [AppLogger] are injected
/// through the constructor.
///
/// Returns [PipeResult.stop] on success — no further pipes need to run after
/// the user is created.
class CreateUserPipe implements Pipe<RegistrationContext> {
  final UserRepository repository;
  final AppLogger logger;

  const CreateUserPipe({
    required this.repository,
    required this.logger,
  });

  @override
  FutureOr<PipeResult<RegistrationContext>> handle(
    RegistrationContext context,
  ) {
    logger.info('Creating user record for "${context.username}"…');
    try {
      final userId = repository.createUser(
        normalizedEmail: context.normalizedEmail!,
        username: context.username,
        hashedPassword: context.hashedPassword!,
      );
      final updated = context.copyWith(createdUserId: userId);
      logger.info('User created with ID "$userId".');
      // stop() signals that the pipeline is fully done — no further pipes.
      return PipeResult.stop(updated);
    } catch (e) {
      logger.error('Failed to create user: $e');
      return PipeResult.fail(context, e);
    }
  }
}
