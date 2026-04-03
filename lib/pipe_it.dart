/// A lightweight Dart pipeline package for composing feature logic into
/// clean, reusable pipes.
///
/// ## Core concepts
///
/// - **[Pipe]** — the abstract contract for a class-based pipe. Implement
///   [Pipe.handle] to process a context and return a [PipeResult].
/// - **[FunctionPipe]** — a [Pipe] adapter that wraps an inline function,
///   used internally by [PipeFlow.pipeFn].
/// - **[PipeResult]** — the outcome of a pipe's execution. Controls whether
///   the pipeline continues ([PipeResult.next]), stops early
///   ([PipeResult.stop]), or fails ([PipeResult.fail]).
/// - **[PipeFlow]** — the pipeline builder and executor. Chain pipes with
///   [PipeFlow.pipe] / [PipeFlow.pipeFn] and execute with [PipeFlow.run].
///
/// ## The context object
///
/// `T` throughout the API refers to a **user-defined context type** — a plain
/// Dart class you create that carries the business data flowing through your
/// pipeline. `pipe_it` places no constraints on this type.
///
/// ```dart
/// import 'package:pipe_it/pipe_it.dart';
///
/// class CheckoutContext { ... }
///
/// final result = await PipeFlow<CheckoutContext>()
///     .pipe(ValidateCartPipe(validator: validator))
///     .pipe(ApplyDiscountPipe())
///     .run(context);
/// ```
library pipe_it;

export 'src/function_pipe.dart';
export 'src/pipe.dart';
export 'src/pipe_flow.dart';
export 'src/pipe_result.dart';
