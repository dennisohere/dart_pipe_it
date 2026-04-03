import 'dart:async';

import 'package:pipe_it/pipe_it.dart';

import '../registration_context.dart';
import '../services/app_logger.dart';
import '../services/input_validator.dart';

/// Validates that the raw registration inputs meet basic requirements.
///
/// **Class-based pipe** — dependencies ([InputValidator] and [AppLogger]) are
/// provided through the constructor. The [RegistrationContext] carries only
/// business data; collaborators live here in the pipe.
///
/// Returns [PipeResult.fail] if any field is invalid so the pipeline stops
/// immediately and the caller receives a descriptive error.
class ValidateInputPipe implements Pipe<RegistrationContext> {
  final InputValidator validator;
  final AppLogger logger;

  const ValidateInputPipe({
    required this.validator,
    required this.logger,
  });

  @override
  FutureOr<PipeResult<RegistrationContext>> handle(
    RegistrationContext context,
  ) {
    logger.info('Validating registration input for "${context.username}"…');
    try {
      validator.validateEmail(context.email);
      validator.validatePassword(context.password);
      validator.validateUsername(context.username);
    } catch (e) {
      logger.error('Validation failed: $e');
      return PipeResult.fail(context, e);
    }
    logger.info('Input validation passed.');
    return PipeResult.next(context);
  }
}
