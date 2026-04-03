/// Represents the outcome of a single pipe's execution and controls how the
/// pipeline proceeds.
///
/// A [PipeResult] carries the current [context] value and one of three
/// dispositions:
///
/// - **next** – the pipe completed successfully; the pipeline should continue
///   to the next pipe with the (possibly updated) [context].
/// - **stop** – the pipe intentionally halted the pipeline early; no further
///   pipes run, but the result is still considered a success.
/// - **fail** – the pipe encountered an error; no further pipes run and
///   [error] (and optionally [stackTrace]) describe the failure.
///
/// `T` is the **user-defined context type** that flows through the pipeline.
/// It is defined entirely by the developer using `pipe_it` and is not
/// constrained by the package in any way.
///
/// Example:
/// ```dart
/// // Continue with an updated context.
/// return PipeResult.next(context.copyWith(discount: 10));
///
/// // Stop the pipeline early (success).
/// return PipeResult.stop(context);
///
/// // Fail the pipeline.
/// return PipeResult.fail(context, Exception('Payment declined'));
/// ```
final class PipeResult<T> {
  /// The context value at the point this result was produced.
  ///
  /// Even on failure the context is preserved so callers can inspect the
  /// last known good state.
  final T context;

  /// Whether this pipe is requesting the pipeline to continue to the next pipe.
  ///
  /// `true` only for results created with [PipeResult.next].
  final bool shouldContinue;

  /// The error that caused the pipeline to fail, if any.
  ///
  /// Non-null only when [isFailure] is `true`.
  final Object? error;

  /// The stack trace associated with [error], if one was captured.
  final StackTrace? stackTrace;

  const PipeResult._({
    required this.context,
    required this.shouldContinue,
    this.error,
    this.stackTrace,
  });

  // ---------------------------------------------------------------------------
  // Factories
  // ---------------------------------------------------------------------------

  /// Creates a result that tells the pipeline to continue to the next pipe.
  ///
  /// Pass the current (or updated) [context] so downstream pipes receive the
  /// latest state.
  factory PipeResult.next(T context) => PipeResult._(
        context: context,
        shouldContinue: true,
      );

  /// Creates a result that stops the pipeline early without failure.
  ///
  /// Useful when a pipe determines that no further processing is needed — for
  /// example, a cache hit that already resolved the request.
  factory PipeResult.stop(T context) => PipeResult._(
        context: context,
        shouldContinue: false,
      );

  /// Creates a result that terminates the pipeline with a failure.
  ///
  /// [error] must be non-null. Providing a [stackTrace] is strongly encouraged
  /// so callers can diagnose the failure origin.
  factory PipeResult.fail(
    T context,
    Object error, [
    StackTrace? stackTrace,
  ]) =>
      PipeResult._(
        context: context,
        shouldContinue: false,
        error: error,
        stackTrace: stackTrace,
      );

  // ---------------------------------------------------------------------------
  // Status helpers
  // ---------------------------------------------------------------------------

  /// `true` when the pipeline completed successfully — either all pipes ran
  /// ([shouldContinue] exhausted) or a pipe called [PipeResult.stop].
  bool get isSuccess => !isFailure;

  /// `true` when a pipe returned [PipeResult.fail] or an unhandled exception
  /// was caught by the pipeline runner.
  bool get isFailure => error != null;

  /// `true` when a pipe returned [PipeResult.stop], halting the pipeline
  /// before all pipes were executed.
  ///
  /// A stopped result is always a success — [isSuccess] is also `true`.
  bool get isStopped => !shouldContinue && !isFailure;

  // ---------------------------------------------------------------------------
  // Debugging
  // ---------------------------------------------------------------------------

  @override
  String toString() {
    if (isFailure) {
      return 'PipeResult<$T>.fail(error: $error)';
    }
    if (isStopped) {
      return 'PipeResult<$T>.stop(context: $context)';
    }
    return 'PipeResult<$T>.next(context: $context)';
  }
}
