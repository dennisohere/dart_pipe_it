import 'dart:async';

import 'function_pipe.dart';
import 'pipe.dart';
import 'pipe_result.dart';

/// Builds and executes an ordered pipeline of [Pipe]s against a user-defined
/// context value.
///
/// `T` is the **user-defined context type** that flows through every pipe.
/// You define this type; `pipe_it` places no constraints on it.
///
/// ## Basic usage
///
/// ```dart
/// final result = await PipeFlow<CheckoutContext>()
///     .pipe(ValidateCartPipe(validator: validator, logger: logger))
///     .pipe(ApplyDiscountPipe())
///     .pipe(ProcessPaymentPipe())
///     .run(context);
/// ```
///
/// ## Execution rules
///
/// 1. Pipes execute in the order they were added.
/// 2. If a pipe returns [PipeResult.next], the updated context is forwarded to
///    the next pipe.
/// 3. If a pipe returns [PipeResult.stop], execution halts and that result is
///    returned — still considered a success.
/// 4. If a pipe returns [PipeResult.fail], execution halts and that failure
///    result is returned.
/// 5. If a pipe **throws** an unhandled exception, the pipeline catches it,
///    wraps it in [PipeResult.fail], and returns — the pipeline never crashes.
///
/// ## Lifecycle hooks
///
/// Optional callbacks let you observe pipeline execution without modifying
/// pipe logic:
///
/// ```dart
/// PipeFlow<MyContext>(
///   onStart: (ctx) => log.info('Pipeline started'),
///   onPipe: (index, pipe, ctx) => log.info('Running pipe $index'),
///   onComplete: (result) => log.info('Done: $result'),
///   onError: (err, st, ctx) => log.error('Error: $err', st),
/// )
/// ```
final class PipeFlow<T> {
  final List<Pipe<T>> _pipes;

  /// Called once before any pipe runs, with the initial context.
  final void Function(T context)? onStart;

  /// Called before each individual pipe runs.
  ///
  /// [index] is zero-based. [pipe] is the pipe about to execute. [context] is
  /// the current context value at that point in the pipeline.
  final void Function(int index, Pipe<T> pipe, T context)? onPipe;

  /// Called once after the pipeline finishes — whether it completed, stopped,
  /// or failed.
  final void Function(PipeResult<T> result)? onComplete;

  /// Called when an unhandled exception is caught from a pipe, before the
  /// pipeline wraps it into a [PipeResult.fail].
  final void Function(Object error, StackTrace stackTrace, T context)? onError;

  /// Creates a [PipeFlow] with an optional initial list of [pipes] and
  /// optional lifecycle [hooks].
  ///
  /// Prefer the fluent [pipe] / [pipeFn] / [addAll] methods to add pipes
  /// after construction.
  PipeFlow({
    List<Pipe<T>>? pipes,
    this.onStart,
    this.onPipe,
    this.onComplete,
    this.onError,
  }) : _pipes = List<Pipe<T>>.from(pipes ?? const []);

  // ---------------------------------------------------------------------------
  // Builder methods
  // ---------------------------------------------------------------------------

  /// Appends a class-based [pipe] to the pipeline and returns `this` for
  /// chaining.
  ///
  /// ```dart
  /// PipeFlow<MyContext>()
  ///     .pipe(StepOnePipe())
  ///     .pipe(StepTwoPipe())
  /// ```
  PipeFlow<T> pipe(Pipe<T> pipe) {
    _pipes.add(pipe);
    return this;
  }

  /// Appends an inline function as a pipe and returns `this` for chaining.
  ///
  /// The function may capture dependencies from its enclosing scope (closure
  /// capture), which is the idiomatic way to handle dependencies for
  /// function-based pipes.
  ///
  /// ```dart
  /// final logger = Logger();
  ///
  /// PipeFlow<MyContext>()
  ///     .pipeFn((context) {
  ///       logger.info('Processing...');
  ///       return PipeResult.next(context);
  ///     })
  /// ```
  PipeFlow<T> pipeFn(FutureOr<PipeResult<T>> Function(T context) fn) {
    _pipes.add(FunctionPipe<T>(fn));
    return this;
  }

  /// Appends [pipe] only when [predicate] returns `true` for the current
  /// context at runtime.
  ///
  /// The [predicate] is evaluated lazily — it runs at execution time with the
  /// context value that has been produced by all preceding pipes, not at
  /// pipeline construction time. When [predicate] returns `false` the pipe is
  /// silently skipped and the context is forwarded unchanged.
  ///
  /// ```dart
  /// PipeFlow<CheckoutContext>()
  ///     .pipe(ValidateCartPipe())
  ///     .pipeIf(
  ///       (ctx) => ctx.couponCode != null,
  ///       ApplyDiscountPipe(),
  ///     )
  ///     .pipeIf(
  ///       (ctx) => ctx.isVipUser,
  ///       ApplyVipBonusPipe(),
  ///     )
  ///     .pipe(ProcessPaymentPipe())
  /// ```
  PipeFlow<T> pipeIf(
    bool Function(T context) predicate,
    Pipe<T> pipe,
  ) {
    _pipes.add(_ConditionalPipe<T>(predicate, pipe));
    return this;
  }

  /// Appends an inline function as a pipe only when [predicate] returns `true`
  /// for the current context at runtime.
  ///
  /// Combines the convenience of [pipeFn] with the conditional logic of
  /// [pipeIf]. The [predicate] is evaluated lazily at execution time.
  ///
  /// ```dart
  /// final logger = Logger();
  ///
  /// PipeFlow<CheckoutContext>()
  ///     .pipeFnIf(
  ///       (ctx) => ctx.couponCode != null,
  ///       (ctx) {
  ///         logger.info('Applying discount…');
  ///         return PipeResult.next(ctx.copyWith(total: ctx.total * 0.9));
  ///       },
  ///     )
  /// ```
  PipeFlow<T> pipeFnIf(
    bool Function(T context) predicate,
    FutureOr<PipeResult<T>> Function(T context) fn,
  ) {
    _pipes.add(_ConditionalPipe<T>(predicate, FunctionPipe<T>(fn)));
    return this;
  }

  /// Appends all pipes from [others] in order and returns `this` for chaining.
  ///
  /// Useful for composing pre-built groups of pipes:
  ///
  /// ```dart
  /// final validationPipes = [ValidateCartPipe(), ValidateUserPipe()];
  ///
  /// PipeFlow<CheckoutContext>()
  ///     .addAll(validationPipes)
  ///     .pipe(ProcessPaymentPipe())
  /// ```
  PipeFlow<T> addAll(Iterable<Pipe<T>> others) {
    _pipes.addAll(others);
    return this;
  }

  /// Returns a new [PipeFlow] with the same pipes and hooks as this one.
  ///
  /// Mutations to the clone do not affect the original pipeline, and vice
  /// versa. Useful for creating template pipelines that are customised at
  /// runtime.
  ///
  /// ```dart
  /// final base = PipeFlow<MyContext>().pipe(AuthPipe());
  /// final extended = base.clone().pipe(AuditPipe());
  /// ```
  PipeFlow<T> clone() => PipeFlow<T>(
        pipes: List<Pipe<T>>.from(_pipes),
        onStart: onStart,
        onPipe: onPipe,
        onComplete: onComplete,
        onError: onError,
      );

  // ---------------------------------------------------------------------------
  // Execution
  // ---------------------------------------------------------------------------

  /// Runs all registered pipes in order against [context] and returns the
  /// final [PipeResult].
  ///
  /// The pipeline respects each pipe's [PipeResult]: it continues on
  /// [PipeResult.next], halts on [PipeResult.stop], and halts with a failure
  /// on [PipeResult.fail]. Uncaught exceptions are converted to
  /// [PipeResult.fail] so the pipeline never terminates abruptly.
  Future<PipeResult<T>> run(T context) async {
    onStart?.call(context);

    PipeResult<T> result = PipeResult.next(context);

    for (var i = 0; i < _pipes.length; i++) {
      final currentPipe = _pipes[i];
      final currentContext = result.context;

      onPipe?.call(i, currentPipe, currentContext);

      try {
        result = await currentPipe.handle(currentContext);
      } catch (error, stackTrace) {
        onError?.call(error, stackTrace, currentContext);
        result = PipeResult.fail(currentContext, error, stackTrace);
      }

      if (!result.shouldContinue) break;
    }

    onComplete?.call(result);
    return result;
  }
}

// ---------------------------------------------------------------------------
// Internal helpers
// ---------------------------------------------------------------------------

/// Wraps a [Pipe] with a runtime predicate. When the predicate returns `false`
/// the delegate pipe is skipped and [PipeResult.next] is returned immediately.
final class _ConditionalPipe<T> implements Pipe<T> {
  final bool Function(T context) _predicate;
  final Pipe<T> _delegate;

  const _ConditionalPipe(this._predicate, this._delegate);

  @override
  FutureOr<PipeResult<T>> handle(T context) {
    if (!_predicate(context)) return PipeResult.next(context);
    return _delegate.handle(context);
  }
}
