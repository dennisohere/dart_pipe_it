/// Tests that confirm the two recommended dependency patterns work correctly:
///
/// 1. **Constructor injection** for class-based pipes.
/// 2. **Closure capture** for function-based pipes.
///
/// Neither pattern requires any special framework support from `pipe_it`.
library;
import 'dart:async';

import 'package:pipe_it/pipe_it.dart';
import 'package:test/test.dart';

void main() {
  group('Dependency injection — constructor injection (class-based pipes)', () {
    test('pipe receives its collaborators through the constructor', () async {
      final validator = _CartValidator();
      final logger = _Logger();

      final result = await PipeFlow<_CheckoutContext>()
          .pipe(_ValidateCartPipe(validator: validator, logger: logger))
          .run(
            const _CheckoutContext(
              userId: 'user_1',
              items: ['book', 'pen'],
              total: 50.0,
            ),
          );

      expect(result.isSuccess, isTrue);
      expect(result.shouldContinue, isTrue);
      expect(logger.messages, contains('Validating cart for user_1'));
    });

    test('pipe uses its injected validator to fail for an empty cart',
        () async {
      final validator = _CartValidator();
      final logger = _Logger();

      final result = await PipeFlow<_CheckoutContext>()
          .pipe(_ValidateCartPipe(validator: validator, logger: logger))
          .run(
            const _CheckoutContext(
              userId: 'user_2',
              items: [],
              total: 0.0,
            ),
          );

      expect(result.isFailure, isTrue);
      expect(result.error, isA<ArgumentError>());
    });

    test('multiple pipes each have independent injected dependencies',
        () async {
      final validator = _CartValidator();
      final discountService = const _DiscountService(discountRate: 0.1);
      final logger = _Logger();

      final ctx = const _CheckoutContext(
        userId: 'user_3',
        items: ['laptop'],
        total: 1000.0,
      );

      final result = await PipeFlow<_CheckoutContext>()
          .pipe(_ValidateCartPipe(validator: validator, logger: logger))
          .pipe(
            _ApplyDiscountPipe(discountService: discountService, logger: logger),
          )
          .run(ctx);

      expect(result.isSuccess, isTrue);
      expect(result.context.total, closeTo(900.0, 0.001));
      expect(logger.messages.length, 2);
    });

    test('injected dependency can be a mock/stub for easy testing', () async {
      final alwaysFailValidator = _AlwaysFailValidator();
      final logger = _Logger();

      final result = await PipeFlow<_CheckoutContext>()
          .pipe(
            _ValidateCartPipe(
              validator: alwaysFailValidator,
              logger: logger,
            ),
          )
          .run(
            const _CheckoutContext(
              userId: 'user_4',
              items: ['item'],
              total: 10.0,
            ),
          );

      expect(result.isFailure, isTrue);
      expect(result.error, isA<StateError>());
    });
  });

  // ---------------------------------------------------------------------------
  // Closure capture
  // ---------------------------------------------------------------------------
  group('Dependency injection — closure capture (function-based pipes)', () {
    test('captured validator and logger are used inside pipeFn', () async {
      final validator = _CartValidator();
      final logger = _Logger();

      final result = await PipeFlow<_CheckoutContext>()
          .pipeFn((ctx) {
            logger.log('Validating via closure for ${ctx.userId}');
            validator.validate(ctx);
            return PipeResult.next(ctx);
          })
          .run(
            const _CheckoutContext(
              userId: 'user_5',
              items: ['pen'],
              total: 5.0,
            ),
          );

      expect(result.isSuccess, isTrue);
      expect(logger.messages, contains('Validating via closure for user_5'));
    });

    test('closure captures mutable state changes outside the pipeline',
        () async {
      var callCount = 0;

      await PipeFlow<int>()
          .pipeFn((ctx) {
            callCount++;
            return PipeResult.next(ctx);
          })
          .pipeFn((ctx) {
            callCount++;
            return PipeResult.next(ctx);
          })
          .run(0);

      expect(callCount, 2);
    });

    test('closure can fail the pipeline using a captured dependency', () async {
      final validator = _AlwaysFailValidator();

      final result = await PipeFlow<_CheckoutContext>()
          .pipeFn((ctx) {
            try {
              validator.validate(ctx);
              return PipeResult.next(ctx);
            } catch (e) {
              return PipeResult.fail(ctx, e);
            }
          })
          .run(
            const _CheckoutContext(
              userId: 'user_6',
              items: ['item'],
              total: 1.0,
            ),
          );

      expect(result.isFailure, isTrue);
    });

    test('mixing class-based and function-based pipes in one flow', () async {
      final validator = _CartValidator();
      final discountService = const _DiscountService(discountRate: 0.2);
      final logger = _Logger();

      final ctx = const _CheckoutContext(
        userId: 'user_7',
        items: ['shoes'],
        total: 200.0,
      );

      final result = await PipeFlow<_CheckoutContext>()
          .pipe(_ValidateCartPipe(validator: validator, logger: logger))
          .pipeFn((context) {
            final discounted = discountService.apply(context.total);
            logger.log('Discount applied: $discounted');
            return PipeResult.next(context.copyWith(total: discounted));
          })
          .run(ctx);

      expect(result.isSuccess, isTrue);
      expect(result.context.total, closeTo(160.0, 0.001));
      expect(logger.messages.length, 2);
    });
  });
}

// ---------------------------------------------------------------------------
// Domain models & collaborators (no pipe_it dependency)
// ---------------------------------------------------------------------------

class _CheckoutContext {
  final String userId;
  final List<String> items;
  final double total;

  const _CheckoutContext({
    required this.userId,
    required this.items,
    required this.total,
  });

  _CheckoutContext copyWith({
    String? userId,
    List<String>? items,
    double? total,
  }) =>
      _CheckoutContext(
        userId: userId ?? this.userId,
        items: items ?? this.items,
        total: total ?? this.total,
      );
}

// Shared interface for cart validators.
abstract class _Validator {
  void validate(_CheckoutContext ctx);
}

// Collaborator — a real validator.
class _CartValidator implements _Validator {
  @override
  void validate(_CheckoutContext ctx) {
    if (ctx.items.isEmpty) throw ArgumentError('Cart cannot be empty.');
  }
}

// Collaborator — a stub that always fails.
class _AlwaysFailValidator implements _Validator {
  @override
  void validate(_CheckoutContext ctx) {
    throw StateError('Validation always fails (test stub).');
  }
}

// Collaborator — a discount calculator.
class _DiscountService {
  final double discountRate;
  const _DiscountService({required this.discountRate});

  double apply(double total) => total * (1 - discountRate);
}

// Collaborator — a simple in-memory logger.
class _Logger {
  final List<String> messages = [];

  void log(String msg) => messages.add(msg);
}

// ---------------------------------------------------------------------------
// Class-based pipes
// ---------------------------------------------------------------------------

class _ValidateCartPipe implements Pipe<_CheckoutContext> {
  final _Validator validator;
  final _Logger logger;

  const _ValidateCartPipe({
    required this.validator,
    required this.logger,
  });

  @override
  FutureOr<PipeResult<_CheckoutContext>> handle(_CheckoutContext context) {
    logger.log('Validating cart for ${context.userId}');
    try {
      validator.validate(context);
      return PipeResult.next(context);
    } catch (e) {
      return PipeResult.fail(context, e);
    }
  }
}

class _ApplyDiscountPipe implements Pipe<_CheckoutContext> {
  final _DiscountService discountService;
  final _Logger logger;

  const _ApplyDiscountPipe({
    required this.discountService,
    required this.logger,
  });

  @override
  FutureOr<PipeResult<_CheckoutContext>> handle(_CheckoutContext context) {
    final discounted = discountService.apply(context.total);
    logger.log('Applied discount: $discounted');
    return PipeResult.next(context.copyWith(total: discounted));
  }
}
