import 'package:pipe_it/pipe_it.dart';
import 'package:test/test.dart';

void main() {
  group('PipeResult', () {
    // -------------------------------------------------------------------------
    // PipeResult.next
    // -------------------------------------------------------------------------
    group('.next()', () {
      test('carries the provided context', () {
        final result = PipeResult<int>.next(42);
        expect(result.context, 42);
      });

      test('shouldContinue is true', () {
        final result = PipeResult<int>.next(1);
        expect(result.shouldContinue, isTrue);
      });

      test('error is null', () {
        final result = PipeResult<String>.next('hello');
        expect(result.error, isNull);
      });

      test('stackTrace is null', () {
        final result = PipeResult<String>.next('hello');
        expect(result.stackTrace, isNull);
      });

      test('isSuccess is true', () {
        final result = PipeResult<int>.next(0);
        expect(result.isSuccess, isTrue);
      });

      test('isFailure is false', () {
        final result = PipeResult<int>.next(0);
        expect(result.isFailure, isFalse);
      });

      test('isStopped is false', () {
        final result = PipeResult<int>.next(0);
        expect(result.isStopped, isFalse);
      });

      test('toString contains "next"', () {
        final result = PipeResult<int>.next(7);
        expect(result.toString(), contains('next'));
      });
    });

    // -------------------------------------------------------------------------
    // PipeResult.stop
    // -------------------------------------------------------------------------
    group('.stop()', () {
      test('carries the provided context', () {
        final result = PipeResult<int>.stop(99);
        expect(result.context, 99);
      });

      test('shouldContinue is false', () {
        final result = PipeResult<int>.stop(1);
        expect(result.shouldContinue, isFalse);
      });

      test('error is null', () {
        final result = PipeResult<String>.stop('done');
        expect(result.error, isNull);
      });

      test('isSuccess is true', () {
        final result = PipeResult<int>.stop(0);
        expect(result.isSuccess, isTrue);
      });

      test('isFailure is false', () {
        final result = PipeResult<int>.stop(0);
        expect(result.isFailure, isFalse);
      });

      test('isStopped is true', () {
        final result = PipeResult<int>.stop(0);
        expect(result.isStopped, isTrue);
      });

      test('toString contains "stop"', () {
        final result = PipeResult<int>.stop(5);
        expect(result.toString(), contains('stop'));
      });
    });

    // -------------------------------------------------------------------------
    // PipeResult.fail
    // -------------------------------------------------------------------------
    group('.fail()', () {
      test('carries the provided context', () {
        final err = Exception('boom');
        final result = PipeResult<int>.fail(3, err);
        expect(result.context, 3);
      });

      test('shouldContinue is false', () {
        final result = PipeResult<int>.fail(0, Exception());
        expect(result.shouldContinue, isFalse);
      });

      test('error is set', () {
        final err = Exception('oops');
        final result = PipeResult<int>.fail(0, err);
        expect(result.error, same(err));
      });

      test('stackTrace is null when not provided', () {
        final result = PipeResult<int>.fail(0, Exception());
        expect(result.stackTrace, isNull);
      });

      test('stackTrace is preserved when provided', () {
        final trace = StackTrace.current;
        final result = PipeResult<int>.fail(0, Exception(), trace);
        expect(result.stackTrace, same(trace));
      });

      test('isSuccess is false', () {
        final result = PipeResult<int>.fail(0, Exception());
        expect(result.isSuccess, isFalse);
      });

      test('isFailure is true', () {
        final result = PipeResult<int>.fail(0, Exception());
        expect(result.isFailure, isTrue);
      });

      test('isStopped is false', () {
        final result = PipeResult<int>.fail(0, Exception());
        expect(result.isStopped, isFalse);
      });

      test('toString contains "fail"', () {
        final result = PipeResult<int>.fail(0, Exception('x'));
        expect(result.toString(), contains('fail'));
      });
    });

    // -------------------------------------------------------------------------
    // Generic context types
    // -------------------------------------------------------------------------
    group('works with arbitrary user-defined context types', () {
      test('with a custom class as T', () {
        final ctx = _OrderContext(orderId: 'ord-1', amount: 50.0);
        final result = PipeResult<_OrderContext>.next(ctx);
        expect(result.context.orderId, 'ord-1');
        expect(result.isSuccess, isTrue);
      });

      test('context is preserved through stop', () {
        final ctx = _OrderContext(orderId: 'ord-2', amount: 0.0);
        final result = PipeResult<_OrderContext>.stop(ctx);
        expect(result.context.orderId, 'ord-2');
        expect(result.isStopped, isTrue);
      });

      test('context is preserved through fail', () {
        final ctx = _OrderContext(orderId: 'ord-3', amount: 99.0);
        final result =
            PipeResult<_OrderContext>.fail(ctx, Exception('bad order'));
        expect(result.context.orderId, 'ord-3');
        expect(result.isFailure, isTrue);
      });
    });
  });
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

class _OrderContext {
  final String orderId;
  final double amount;

  _OrderContext({required this.orderId, required this.amount});
}
