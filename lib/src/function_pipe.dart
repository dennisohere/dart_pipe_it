import 'dart:async';

import 'pipe.dart';
import 'pipe_result.dart';

/// A [Pipe] adapter that wraps an inline function, enabling function-based
/// pipe definitions without requiring a dedicated class.
///
/// You will rarely construct [FunctionPipe] directly. It is created
/// automatically by [PipeFlow.pipeFn].
///
/// ## Dependency handling with closures
///
/// Dependencies can be captured from the surrounding scope (closure capture).
/// Keep context for business data and capture collaborators from the outer
/// scope:
///
/// ```dart
/// final validator = CartValidator();
/// final logger = Logger();
///
/// final result = await PipeFlow<CheckoutContext>()
///     .pipeFn((context) {
///       logger.info('Validating cart for ${context.userId}');
///       validator.validate(context);
///       return PipeResult.next(context);
///     })
///     .run(context);
/// ```
final class FunctionPipe<T> implements Pipe<T> {
  /// The function that performs the pipe's work.
  final FutureOr<PipeResult<T>> Function(T context) _fn;

  /// Creates a [FunctionPipe] that delegates to [fn].
  const FunctionPipe(FutureOr<PipeResult<T>> Function(T context) fn)
      : _fn = fn;

  @override
  FutureOr<PipeResult<T>> handle(T context) => _fn(context);
}
