import 'dart:async';

import 'pipe_result.dart';

/// The base contract for a class-based pipe.
///
/// Implement this class to create a reusable, testable unit of work that
/// participates in a [PipeFlow] pipeline.
///
/// `T` is the **user-defined context type** — a plain Dart class you define
/// that carries the business data being processed through the pipeline.
/// `pipe_it` places no constraints on what `T` looks like; it does not need to
/// extend or implement any base class.
///
/// ## Dependency handling
///
/// Dependencies (services, validators, repositories, loggers, etc.) must be
/// provided through **constructor injection**. Do not put collaborators inside
/// the context object — keep context for business/process data only.
///
/// ```dart
/// class ValidateCartPipe implements Pipe<CheckoutContext> {
///   final CartValidator validator;
///   final Logger logger;
///
///   const ValidateCartPipe({
///     required this.validator,
///     required this.logger,
///   });
///
///   @override
///   FutureOr<PipeResult<CheckoutContext>> handle(CheckoutContext context) {
///     logger.info('Validating cart for ${context.userId}');
///     validator.validate(context);
///     return PipeResult.next(context);
///   }
/// }
/// ```
///
/// Then compose it with full control over its dependencies:
///
/// ```dart
/// final result = await PipeFlow<CheckoutContext>()
///     .pipe(ValidateCartPipe(validator: validator, logger: logger))
///     .run(context);
/// ```
abstract class Pipe<T> {
  /// Processes the [context] and returns a [PipeResult] that tells the
  /// pipeline how to proceed.
  ///
  /// Return [PipeResult.next] to continue, [PipeResult.stop] to halt
  /// successfully, or [PipeResult.fail] to halt with an error.
  ///
  /// Both synchronous and asynchronous implementations are supported via
  /// [FutureOr].
  FutureOr<PipeResult<T>> handle(T context);
}
