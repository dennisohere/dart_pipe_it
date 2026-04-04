import 'dart:async';

import 'package:pipe_it/pipe_it.dart';
import 'package:test/test.dart';

void main() {
  // ---------------------------------------------------------------------------
  // pipeIf
  // ---------------------------------------------------------------------------
  group('PipeFlow.pipeIf()', () {
    test('runs the pipe when predicate returns true', () async {
      final result = await PipeFlow<int>()
          .pipeIf((ctx) => ctx > 0, const _AddPipe(10))
          .run(5);

      expect(result.context, 15);
      expect(result.isSuccess, isTrue);
    });

    test('skips the pipe when predicate returns false', () async {
      final result = await PipeFlow<int>()
          .pipeIf((ctx) => ctx > 100, const _AddPipe(10))
          .run(5);

      expect(result.context, 5); // unchanged
      expect(result.isSuccess, isTrue);
    });

    test('predicate receives the context at that point in the pipeline',
        () async {
      // The predicate for the second pipe sees the context after the first
      // pipe has already added 10.
      final result = await PipeFlow<int>()
          .pipe(const _AddPipe(10))
          .pipeIf((ctx) => ctx >= 15, const _AddPipe(100))
          .run(5);

      // ctx after first pipe = 15, predicate (15 >= 15) = true → +100.
      expect(result.context, 115);
    });

    test('predicate evaluates the live context, not the initial context',
        () async {
      // Start with 0 — predicate would be false on the initial context,
      // but the first pipe sets it to 50, making the predicate true.
      final result = await PipeFlow<int>()
          .pipeFn((ctx) => PipeResult.next(ctx + 50))
          .pipeIf((ctx) => ctx > 0, const _AddPipe(1))
          .run(0);

      expect(result.context, 51);
    });

    test('multiple pipeIf calls — only matching pipes run', () async {
      final ran = <String>[];

      final result = await PipeFlow<int>()
          .pipeIf((ctx) => ctx > 0, _SideEffectPipe('a', ran))
          .pipeIf((ctx) => ctx > 100, _SideEffectPipe('b', ran))
          .pipeIf((ctx) => ctx > 0, _SideEffectPipe('c', ran))
          .run(5);

      expect(ran, ['a', 'c']); // 'b' skipped because 5 > 100 is false
      expect(result.isSuccess, isTrue);
    });

    test('pipe skipped by pipeIf does not count as stop or failure', () async {
      final result = await PipeFlow<int>()
          .pipeIf((ctx) => false, const _AddPipe(999))
          .run(1);

      expect(result.isStopped, isFalse);
      expect(result.isFailure, isFalse);
      expect(result.shouldContinue, isTrue);
    });

    test('pipeIf pipe can return stop to halt the pipeline', () async {
      var lastRan = false;

      await PipeFlow<int>()
          .pipeIf((ctx) => true, const _StopPipe())
          .pipeFn((ctx) {
            lastRan = true;
            return PipeResult.next(ctx);
          })
          .run(0);

      expect(lastRan, isFalse);
    });

    test('pipeIf pipe can return fail to halt the pipeline', () async {
      final result = await PipeFlow<int>()
          .pipeIf((ctx) => true, const _FailPipe())
          .run(0);

      expect(result.isFailure, isTrue);
    });

    test('pipeIf works with an async pipe', () async {
      final result = await PipeFlow<int>()
          .pipeIf((ctx) => ctx == 0, const _AsyncAddPipe(42))
          .run(0);

      expect(result.context, 42);
    });

    test('pipeIf integrates with pipe and pipeFn in the same flow', () async {
      final result = await PipeFlow<int>()
          .pipe(const _AddPipe(1)) // 0 + 1 = 1
          .pipeIf((ctx) => ctx > 0, const _AddPipe(9)) // 1 + 9 = 10
          .pipeFn((ctx) => PipeResult.next(ctx * 2)) // 10 * 2 = 20
          .pipeIf((ctx) => ctx < 0, const _AddPipe(999)) // skipped
          .run(0);

      expect(result.context, 20);
    });

    test('pipeIf is included in clone', () async {
      final base = PipeFlow<int>()
          .pipeIf((ctx) => ctx > 0, const _AddPipe(10));

      final cloned = base.clone();
      final result = await cloned.run(5);

      expect(result.context, 15);
    });
  });

  // ---------------------------------------------------------------------------
  // pipeFnIf
  // ---------------------------------------------------------------------------
  group('PipeFlow.pipeFnIf()', () {
    test('runs the function when predicate returns true', () async {
      final result = await PipeFlow<int>()
          .pipeFnIf(
            (ctx) => ctx.isEven,
            (ctx) => PipeResult.next(ctx + 100),
          )
          .run(4);

      expect(result.context, 104);
    });

    test('skips the function when predicate returns false', () async {
      final result = await PipeFlow<int>()
          .pipeFnIf(
            (ctx) => ctx.isEven,
            (ctx) => PipeResult.next(ctx + 100),
          )
          .run(3); // odd — predicate false

      expect(result.context, 3);
    });

    test('closure-captured dependencies are used when predicate is true',
        () async {
      var called = false;
      final multiplier = 5;

      final result = await PipeFlow<int>()
          .pipeFnIf(
            (ctx) => ctx > 0,
            (ctx) {
              called = true;
              return PipeResult.next(ctx * multiplier);
            },
          )
          .run(3);

      expect(called, isTrue);
      expect(result.context, 15);
    });

    test('closure-captured dependencies are NOT accessed when predicate is false',
        () async {
      var called = false;

      await PipeFlow<int>()
          .pipeFnIf(
            (ctx) => false,
            (ctx) {
              called = true;
              return PipeResult.next(ctx);
            },
          )
          .run(0);

      expect(called, isFalse);
    });

    test('async pipeFnIf works', () async {
      final result = await PipeFlow<int>()
          .pipeFnIf(
            (ctx) => ctx == 1,
            (ctx) async {
              await Future<void>.delayed(Duration.zero);
              return PipeResult.next(ctx + 99);
            },
          )
          .run(1);

      expect(result.context, 100);
    });

    test('pipeFnIf and pipeIf can be combined in the same flow', () async {
      final result = await PipeFlow<String>()
          .pipeIf((ctx) => ctx.isEmpty, const _SetStringPipe('hello'))
          .pipeFnIf(
            (ctx) => ctx == 'hello',
            (ctx) => PipeResult.next('$ctx world'),
          )
          .run('');

      expect(result.context, 'hello world');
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

class _SideEffectPipe implements Pipe<int> {
  final String label;
  final List<String> log;
  const _SideEffectPipe(this.label, this.log);

  @override
  FutureOr<PipeResult<int>> handle(int context) {
    log.add(label);
    return PipeResult.next(context);
  }
}

class _StopPipe implements Pipe<int> {
  const _StopPipe();

  @override
  FutureOr<PipeResult<int>> handle(int context) => PipeResult.stop(context);
}

class _FailPipe implements Pipe<int> {
  const _FailPipe();

  @override
  FutureOr<PipeResult<int>> handle(int context) =>
      PipeResult.fail(context, Exception('deliberate fail'));
}

class _SetStringPipe implements Pipe<String> {
  final String value;
  const _SetStringPipe(this.value);

  @override
  FutureOr<PipeResult<String>> handle(String context) =>
      PipeResult.next(value);
}
