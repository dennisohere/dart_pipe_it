# Changelog

All notable changes to `pipe_it` are documented here.

This project adheres to [Semantic Versioning](https://semver.org/).

---

## 0.2.0

### Added

- **`PipeFlow.pipeIf(predicate, pipe)`** — appends a class-based pipe that
  only executes when `predicate(context)` returns `true` at runtime. When the
  predicate returns `false` the pipe is skipped and the context is forwarded
  unchanged. The predicate is evaluated lazily with the live context at that
  point in the pipeline, not at construction time.

- **`PipeFlow.pipeFnIf(predicate, fn)`** — same conditional behaviour as
  `pipeIf` but accepts an inline function instead of a `Pipe<T>` instance,
  consistent with the `pipeFn` pattern.

- 17 new unit tests covering: predicate true/false, live-context evaluation,
  multiple conditional pipes, skip-is-not-stop, stop/fail through a conditional
  pipe, async conditional pipes, clone preservation, and combined usage.

---

## 0.1.0

_Initial MVP release._

### Added

- **`Pipe<T>`** — abstract class contract for class-based pipes with a single
  `FutureOr<PipeResult<T>> handle(T context)` method.

- **`FunctionPipe<T>`** — adapter that wraps an inline function, created
  automatically by `PipeFlow.pipeFn()`. Enables closure-based pipes without
  requiring a dedicated class.

- **`PipeResult<T>`** — immutable value that controls pipeline flow:
  - `PipeResult.next(context)` — continue to the next pipe.
  - `PipeResult.stop(context)` — halt the pipeline successfully (early exit).
  - `PipeResult.fail(context, error, [stackTrace])` — halt with a failure.
  - Status flags: `isSuccess`, `isFailure`, `isStopped`, `shouldContinue`.
  - `toString()` for readable debug output.

- **`PipeFlow<T>`** — fluent pipeline builder and executor:
  - `.pipe(Pipe<T>)` — append a class-based pipe.
  - `.pipeFn(fn)` — append an inline function pipe.
  - `.addAll(Iterable<Pipe<T>>)` — append multiple pipes at once.
  - `.clone()` — create an independent copy of the pipeline.
  - `.run(T context)` — execute all pipes in order and return a `PipeResult<T>`.
  - Optional lifecycle hooks: `onStart`, `onPipe`, `onComplete`, `onError`.
  - Automatic exception-to-failure conversion — thrown exceptions are caught and
    wrapped in `PipeResult.fail`; the pipeline never crashes.

- **Sync + async support** — `FutureOr` is used throughout so synchronous and
  asynchronous pipes work identically and can be mixed freely.

- **Example project** — user registration pipeline demonstrating:
  - A user-defined context (`RegistrationContext`).
  - Class-based pipes with constructor-injected dependencies.
  - A function-based pipe using closure capture.
  - Four realistic scenarios: success, validation failure, duplicate email,
    and weak password.

- **Quick-start example** (`example/example.dart`) — self-contained
  `CheckoutContext` demo showing all three `PipeResult` outcomes.

- **77 unit tests** covering continuation, early stop, explicit failure,
  exception conversion, async, mixed sync/async, lifecycle hooks, `addAll`,
  `clone`, constructor injection, and closure capture.
