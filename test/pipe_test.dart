import 'dart:async';

import 'package:pipe_it/pipe_it.dart';
import 'package:test/test.dart';

void main() {
  group('Pipe (class-based)', () {
    test('synchronous pipe returns PipeResult.next', () async {
      final pipe = _DoubleValuePipe();
      final result = await pipe.handle(5);
      expect(result.context, 10);
      expect(result.isSuccess, isTrue);
      expect(result.shouldContinue, isTrue);
    });

    test('synchronous pipe can return PipeResult.stop', () async {
      final pipe = _StopIfZeroPipe();
      final stopResult = await pipe.handle(0);
      expect(stopResult.isStopped, isTrue);
      expect(stopResult.isSuccess, isTrue);

      final nextResult = await pipe.handle(1);
      expect(nextResult.shouldContinue, isTrue);
    });

    test('synchronous pipe can return PipeResult.fail', () async {
      final pipe = _FailIfNegativePipe();
      final result = await pipe.handle(-1);
      expect(result.isFailure, isTrue);
      expect(result.error, isA<ArgumentError>());
    });

    test('asynchronous pipe returns PipeResult correctly', () async {
      final pipe = _AsyncAddOnePipe();
      final result = await pipe.handle(41);
      expect(result.context, 42);
      expect(result.shouldContinue, isTrue);
    });

    test('pipe receives and forwards context unchanged when appropriate',
        () async {
      final pipe = _PassThroughPipe();
      const ctx = 'unchanged';
      final result = await pipe.handle(ctx);
      expect(result.context, ctx);
    });
  });

  // ---------------------------------------------------------------------------
  // FunctionPipe
  // ---------------------------------------------------------------------------
  group('FunctionPipe', () {
    test('wraps a synchronous function', () async {
      final pipe = FunctionPipe<int>((ctx) => PipeResult.next(ctx + 1));
      final result = await pipe.handle(10);
      expect(result.context, 11);
      expect(result.shouldContinue, isTrue);
    });

    test('wraps an asynchronous function', () async {
      final pipe = FunctionPipe<int>((ctx) async {
        await Future<void>.delayed(Duration.zero);
        return PipeResult.next(ctx * 2);
      });
      final result = await pipe.handle(6);
      expect(result.context, 12);
    });

    test('wraps a function that returns stop', () async {
      final pipe = FunctionPipe<String>((_) => PipeResult.stop('done'));
      final result = await pipe.handle('anything');
      expect(result.isStopped, isTrue);
      expect(result.context, 'done');
    });

    test('wraps a function that returns fail', () async {
      final err = Exception('fn error');
      final pipe = FunctionPipe<int>((ctx) => PipeResult.fail(ctx, err));
      final result = await pipe.handle(0);
      expect(result.isFailure, isTrue);
      expect(result.error, same(err));
    });

    test('captures variables from enclosing scope (closure)', () async {
      var sideEffect = 0;
      final pipe = FunctionPipe<int>((ctx) {
        sideEffect = ctx;
        return PipeResult.next(ctx);
      });
      await pipe.handle(77);
      expect(sideEffect, 77);
    });
  });
}

// ---------------------------------------------------------------------------
// Concrete pipe implementations used in tests
// ---------------------------------------------------------------------------

class _DoubleValuePipe implements Pipe<int> {
  @override
  FutureOr<PipeResult<int>> handle(int context) =>
      PipeResult.next(context * 2);
}

class _StopIfZeroPipe implements Pipe<int> {
  @override
  FutureOr<PipeResult<int>> handle(int context) =>
      context == 0 ? PipeResult.stop(context) : PipeResult.next(context);
}

class _FailIfNegativePipe implements Pipe<int> {
  @override
  FutureOr<PipeResult<int>> handle(int context) => context < 0
      ? PipeResult.fail(context, ArgumentError('Value must be non-negative'))
      : PipeResult.next(context);
}

class _AsyncAddOnePipe implements Pipe<int> {
  @override
  Future<PipeResult<int>> handle(int context) async {
    await Future<void>.delayed(Duration.zero);
    return PipeResult.next(context + 1);
  }
}

class _PassThroughPipe implements Pipe<String> {
  @override
  FutureOr<PipeResult<String>> handle(String context) =>
      PipeResult.next(context);
}
