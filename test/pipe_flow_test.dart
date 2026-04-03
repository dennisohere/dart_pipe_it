import 'dart:async';

import 'package:pipe_it/pipe_it.dart';
import 'package:test/test.dart';

void main() {
  // ---------------------------------------------------------------------------
  // Continuation
  // ---------------------------------------------------------------------------
  group('PipeFlow — continuation', () {
    test('runs a single pipe and returns its result', () async {
      final result = await PipeFlow<int>().pipe(const _AddPipe(10)).run(5);
      expect(result.context, 15);
      expect(result.isSuccess, isTrue);
      expect(result.shouldContinue, isTrue);
    });

    test('chains multiple pipes in order', () async {
      final result = await PipeFlow<int>()
          .pipe(const _AddPipe(1))
          .pipe(const _AddPipe(2))
          .pipe(const _AddPipe(3))
          .run(0);
      expect(result.context, 6);
      expect(result.isSuccess, isTrue);
    });

    test('each pipe receives the context returned by the previous pipe',
        () async {
      final log = <int>[];
      final result = await PipeFlow<int>()
          .pipeFn((ctx) {
            log.add(ctx);
            return PipeResult.next(ctx + 10);
          })
          .pipeFn((ctx) {
            log.add(ctx);
            return PipeResult.next(ctx + 5);
          })
          .run(0);

      expect(log, [0, 10]);
      expect(result.context, 15);
    });

    test('empty pipeline returns PipeResult.next with the initial context',
        () async {
      final result = await PipeFlow<String>().run('initial');
      expect(result.context, 'initial');
      expect(result.isSuccess, isTrue);
      expect(result.shouldContinue, isTrue);
    });
  });

  // ---------------------------------------------------------------------------
  // Early stop
  // ---------------------------------------------------------------------------
  group('PipeFlow — early stop', () {
    test('stops at the pipe that returns PipeResult.stop', () async {
      final visited = <String>[];

      final result = await PipeFlow<String>()
          .pipeFn((ctx) {
            visited.add('first');
            return PipeResult.next(ctx);
          })
          .pipeFn((ctx) {
            visited.add('second');
            return PipeResult.stop(ctx);
          })
          .pipeFn((ctx) {
            visited.add('third');
            return PipeResult.next(ctx);
          })
          .run('ctx');

      expect(visited, ['first', 'second']);
      expect(result.isStopped, isTrue);
      expect(result.isSuccess, isTrue);
    });

    test('stopped result carries the context at the point of stopping',
        () async {
      final result = await PipeFlow<int>()
          .pipe(const _AddPipe(5))
          .pipeFn((_) => PipeResult.stop(999))
          .pipe(const _AddPipe(1))
          .run(0);

      expect(result.context, 999);
      expect(result.isStopped, isTrue);
    });
  });

  // ---------------------------------------------------------------------------
  // Explicit failure
  // ---------------------------------------------------------------------------
  group('PipeFlow — explicit failure', () {
    test('halts on PipeResult.fail and returns the failure', () async {
      final visited = <String>[];
      final err = Exception('deliberate failure');

      final result = await PipeFlow<String>()
          .pipeFn((ctx) {
            visited.add('first');
            return PipeResult.next(ctx);
          })
          .pipeFn((ctx) {
            visited.add('second');
            return PipeResult.fail(ctx, err);
          })
          .pipeFn((ctx) {
            visited.add('third');
            return PipeResult.next(ctx);
          })
          .run('ctx');

      expect(visited, ['first', 'second']);
      expect(result.isFailure, isTrue);
      expect(result.error, same(err));
    });

    test('failure result carries the context at the point of failure',
        () async {
      final result = await PipeFlow<int>()
          .pipe(const _AddPipe(3))
          .pipeFn((ctx) => PipeResult.fail(ctx, Exception()))
          .run(10);

      expect(result.context, 13);
      expect(result.isFailure, isTrue);
    });

    test('failure result preserves stack trace when provided', () async {
      final trace = StackTrace.current;
      final result = await PipeFlow<int>()
          .pipeFn((ctx) => PipeResult.fail(ctx, Exception(), trace))
          .run(0);

      expect(result.stackTrace, same(trace));
    });
  });

  // ---------------------------------------------------------------------------
  // Unhandled exception conversion
  // ---------------------------------------------------------------------------
  group('PipeFlow — thrown exception conversion', () {
    test('converts a synchronous throw into PipeResult.fail', () async {
      final result = await PipeFlow<int>()
          .pipeFn((_) => throw StateError('sync throw'))
          .run(0);

      expect(result.isFailure, isTrue);
      expect(result.error, isA<StateError>());
    });

    test('converts an asynchronous throw into PipeResult.fail', () async {
      final result = await PipeFlow<int>()
          .pipeFn((_) async {
            await Future<void>.delayed(Duration.zero);
            throw const FormatException('async throw');
          })
          .run(0);

      expect(result.isFailure, isTrue);
      expect(result.error, isA<FormatException>());
    });

    test('preserves the stack trace of a thrown exception', () async {
      final result = await PipeFlow<int>()
          .pipeFn((_) => throw Exception('with trace'))
          .run(0);

      expect(result.stackTrace, isNotNull);
    });

    test('preserves context value at the point of the throw', () async {
      final result = await PipeFlow<int>()
          .pipe(const _AddPipe(7))
          .pipeFn((_) => throw Exception())
          .run(3);

      expect(result.context, 10);
    });

    test('stops executing subsequent pipes after a throw', () async {
      var thirdRan = false;
      await PipeFlow<int>()
          .pipeFn((_) => throw Exception())
          .pipeFn((ctx) {
            thirdRan = true;
            return PipeResult.next(ctx);
          })
          .run(0);

      expect(thirdRan, isFalse);
    });
  });

  // ---------------------------------------------------------------------------
  // Async pipes
  // ---------------------------------------------------------------------------
  group('PipeFlow — async pipes', () {
    test('awaits an async pipe before continuing', () async {
      final log = <String>[];

      final result = await PipeFlow<String>()
          .pipeFn((ctx) async {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            log.add('async');
            return PipeResult.next(ctx);
          })
          .pipeFn((ctx) {
            log.add('sync');
            return PipeResult.next(ctx);
          })
          .run('x');

      expect(log, ['async', 'sync']);
      expect(result.isSuccess, isTrue);
    });

    test('fully async pipeline completes correctly', () async {
      final result = await PipeFlow<int>()
          .pipe(const _AsyncAddPipe(1))
          .pipe(const _AsyncAddPipe(2))
          .pipe(const _AsyncAddPipe(3))
          .run(0);

      expect(result.context, 6);
      expect(result.isSuccess, isTrue);
    });
  });

  // ---------------------------------------------------------------------------
  // Mixed sync/async pipelines
  // ---------------------------------------------------------------------------
  group('PipeFlow — mixed sync/async', () {
    test('sync and async pipes interleave correctly', () async {
      final result = await PipeFlow<int>()
          .pipe(const _AddPipe(1))
          .pipe(const _AsyncAddPipe(2))
          .pipe(const _AddPipe(3))
          .pipe(const _AsyncAddPipe(4))
          .run(0);

      expect(result.context, 10);
    });

    test('async stop halts the pipeline', () async {
      var lastRan = false;
      await PipeFlow<int>()
          .pipe(const _AsyncAddPipe(5))
          .pipeFn((ctx) async {
            await Future<void>.delayed(Duration.zero);
            return PipeResult.stop(ctx);
          })
          .pipeFn((ctx) {
            lastRan = true;
            return PipeResult.next(ctx);
          })
          .run(0);

      expect(lastRan, isFalse);
    });
  });

  // ---------------------------------------------------------------------------
  // pipeFn
  // ---------------------------------------------------------------------------
  group('PipeFlow.pipeFn()', () {
    test('adds an inline function as a pipe', () async {
      final result = await PipeFlow<int>()
          .pipeFn((ctx) => PipeResult.next(ctx + 100))
          .run(0);
      expect(result.context, 100);
    });

    test('async pipeFn works', () async {
      final result = await PipeFlow<int>()
          .pipeFn((ctx) async => PipeResult.next(ctx + 1))
          .run(41);
      expect(result.context, 42);
    });
  });

  // ---------------------------------------------------------------------------
  // addAll
  // ---------------------------------------------------------------------------
  group('PipeFlow.addAll()', () {
    test('adds multiple pipes in order', () async {
      final pipes = [const _AddPipe(1), const _AddPipe(2), const _AddPipe(3)];
      final result = await PipeFlow<int>().addAll(pipes).run(0);
      expect(result.context, 6);
    });

    test('addAll can be combined with pipe and pipeFn', () async {
      final result = await PipeFlow<int>()
          .pipe(const _AddPipe(10))
          .addAll([const _AddPipe(1), const _AddPipe(2)])
          .pipeFn((ctx) => PipeResult.next(ctx + 100))
          .run(0);
      expect(result.context, 113);
    });
  });

  // ---------------------------------------------------------------------------
  // clone
  // ---------------------------------------------------------------------------
  group('PipeFlow.clone()', () {
    test('clone produces an independent copy', () async {
      final base = PipeFlow<int>().pipe(const _AddPipe(5));
      final extended = base.clone().pipe(const _AddPipe(10));

      final baseResult = await base.run(0);
      final extResult = await extended.run(0);

      expect(baseResult.context, 5);
      expect(extResult.context, 15);
    });

    test('mutations to the clone do not affect the original', () async {
      final original = PipeFlow<int>().pipe(const _AddPipe(1));
      final clone = original.clone()
        ..pipe(const _AddPipe(99))
        ..pipe(const _AddPipe(99));

      final originalResult = await original.run(0);
      final cloneResult = await clone.run(0);

      expect(originalResult.context, 1);
      expect(cloneResult.context, 199);
    });
  });

  // ---------------------------------------------------------------------------
  // Lifecycle hooks
  // ---------------------------------------------------------------------------
  group('PipeFlow — lifecycle hooks', () {
    test('onStart is called with the initial context', () async {
      int? startCtx;
      await PipeFlow<int>(
        onStart: (ctx) => startCtx = ctx,
      ).pipe(const _AddPipe(1)).run(42);

      expect(startCtx, 42);
    });

    test('onPipe is called for each pipe with correct index', () async {
      final indices = <int>[];
      await PipeFlow<int>(
        onPipe: (i, _, __) => indices.add(i),
      ).pipe(const _AddPipe(1)).pipe(const _AddPipe(2)).pipe(const _AddPipe(3)).run(0);

      expect(indices, [0, 1, 2]);
    });

    test('onPipe receives the context value at that point in the pipeline',
        () async {
      final contexts = <int>[];
      await PipeFlow<int>(
        onPipe: (_, __, ctx) => contexts.add(ctx),
      ).pipe(const _AddPipe(5)).pipe(const _AddPipe(5)).run(0);

      expect(contexts, [0, 5]);
    });

    test('onPipe is not called for pipes skipped after stop', () async {
      final indices = <int>[];
      await PipeFlow<int>(
        onPipe: (i, _, __) => indices.add(i),
      )
          .pipeFn((ctx) => PipeResult.stop(ctx))
          .pipe(const _AddPipe(1))
          .pipe(const _AddPipe(2))
          .run(0);

      expect(indices, [0]);
    });

    test('onComplete is called with the final result', () async {
      PipeResult<int>? finalResult;
      await PipeFlow<int>(
        onComplete: (r) => finalResult = r,
      ).pipe(const _AddPipe(7)).run(3);

      expect(finalResult, isNotNull);
      expect(finalResult!.context, 10);
    });

    test('onError is called when a pipe throws', () async {
      Object? capturedError;
      StackTrace? capturedTrace;
      await PipeFlow<int>(
        onError: (err, st, _) {
          capturedError = err;
          capturedTrace = st;
        },
      ).pipeFn((_) => throw Exception('hook test')).run(0);

      expect(capturedError, isA<Exception>());
      expect(capturedTrace, isNotNull);
    });

    test('onError receives the context at the point of failure', () async {
      int? ctxAtFailure;
      await PipeFlow<int>(
        onError: (_, __, ctx) => ctxAtFailure = ctx,
      ).pipe(const _AddPipe(10)).pipeFn((_) => throw Exception()).run(5);

      expect(ctxAtFailure, 15);
    });

    test('all hooks fire in correct order', () async {
      final events = <String>[];

      await PipeFlow<int>(
        onStart: (_) => events.add('start'),
        onPipe: (i, _, __) => events.add('pipe:$i'),
        onComplete: (_) => events.add('complete'),
      ).pipe(const _AddPipe(1)).pipe(const _AddPipe(2)).run(0);

      expect(events, ['start', 'pipe:0', 'pipe:1', 'complete']);
    });
  });
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

class _AddPipe implements Pipe<int> {
  final int amount;
  const _AddPipe(this.amount);

  @override
  FutureOr<PipeResult<int>> handle(int context) =>
      PipeResult.next(context + amount);
}

class _AsyncAddPipe implements Pipe<int> {
  final int amount;
  const _AsyncAddPipe(this.amount);

  @override
  Future<PipeResult<int>> handle(int context) async {
    await Future<void>.delayed(Duration.zero);
    return PipeResult.next(context + amount);
  }
}
