/// pipe_it — quick-start example
///
/// This file shows the core [PipeFlow] API in one self-contained script.
/// Run it with:
///
///   dart run example/example.dart
///
/// For a realistic, multi-file example with dependency injection see
/// example/bin/main.dart (user registration pipeline).
library;

import 'dart:async';

import 'package:pipe_it/pipe_it.dart';

// ---------------------------------------------------------------------------
// 1. Define your context
//
//    The context is a plain Dart class you create.
//    pipe_it places no requirements on it — no base class, no interface.
// ---------------------------------------------------------------------------
class CheckoutContext {
  final String userId;
  final List<String> items;
  final double total;
  final bool paymentAuthorized;
  final String? couponCode;

  const CheckoutContext({
    required this.userId,
    required this.items,
    required this.total,
    this.paymentAuthorized = false,
    this.couponCode,
  });

  CheckoutContext copyWith({
    String? userId,
    List<String>? items,
    double? total,
    bool? paymentAuthorized,
    String? couponCode,
  }) =>
      CheckoutContext(
        userId: userId ?? this.userId,
        items: items ?? this.items,
        total: total ?? this.total,
        paymentAuthorized: paymentAuthorized ?? this.paymentAuthorized,
        couponCode: couponCode ?? this.couponCode,
      );

  @override
  String toString() => 'CheckoutContext('
      'userId: $userId, '
      'items: $items, '
      'total: $total, '
      'paymentAuthorized: $paymentAuthorized'
      ')';
}

// ---------------------------------------------------------------------------
// 2. Define your pipes
//
//    Class-based pipes receive dependencies through their constructors.
//    The context carries only business data — not collaborators.
// ---------------------------------------------------------------------------

/// Validates that the cart is not empty.
class ValidateCartPipe implements Pipe<CheckoutContext> {
  @override
  FutureOr<PipeResult<CheckoutContext>> handle(CheckoutContext context) {
    if (context.items.isEmpty) {
      return PipeResult.fail(
        context,
        ArgumentError('Cart must contain at least one item.'),
      );
    }
    return PipeResult.next(context);
  }
}

/// Applies a 10 % discount when the coupon code "SAVE10" is present.
class ApplyDiscountPipe implements Pipe<CheckoutContext> {
  @override
  FutureOr<PipeResult<CheckoutContext>> handle(CheckoutContext context) {
    if (context.couponCode == 'SAVE10') {
      final discounted = context.total * 0.9;
      print('  [ApplyDiscountPipe] Coupon applied — new total: $discounted');
      return PipeResult.next(context.copyWith(total: discounted));
    }
    return PipeResult.next(context);
  }
}

/// Simulates a payment authorisation check.
/// Returns PipeResult.fail if the total exceeds the mock credit limit.
class ProcessPaymentPipe implements Pipe<CheckoutContext> {
  static const double _creditLimit = 500.0;

  @override
  Future<PipeResult<CheckoutContext>> handle(CheckoutContext context) async {
    // Simulate an async payment-gateway call.
    await Future<void>.delayed(const Duration(milliseconds: 10));

    if (context.total > _creditLimit) {
      return PipeResult.fail(
        context,
        StateError(
          'Payment declined — total ${context.total} exceeds '
          'credit limit $_creditLimit.',
        ),
      );
    }

    print('  [ProcessPaymentPipe] Payment authorised for ${context.total}.');
    return PipeResult.next(context.copyWith(paymentAuthorized: true));
  }
}

// ---------------------------------------------------------------------------
// 3. Build and run the pipeline with PipeFlow
// ---------------------------------------------------------------------------
Future<void> main() async {
  // ── Scenario A: successful checkout with coupon ───────────────────────────
  print('\n=== Scenario A: Successful checkout with coupon ===');

  final couponContext = const CheckoutContext(
    userId: 'user_123',
    items: ['book', 'pen'],
    total: 120.00,
    couponCode: 'SAVE10',
  );

  // PipeFlow chains pipes in order and runs them against the context.
  // Each pipe receives the (possibly updated) context from the previous pipe.
  final resultA = await PipeFlow<CheckoutContext>()
      .pipe(ValidateCartPipe())
      .pipe(ApplyDiscountPipe()) // updates total to 108.0
      .pipe(ProcessPaymentPipe()) // async — simulates a gateway call
      // pipeFn() accepts an inline function — dependencies are closure-captured.
      .pipeFn((ctx) {
        print('  [pipeFn] Order confirmed for ${ctx.userId}. '
            'Final total: ${ctx.total}');
        return PipeResult.next(ctx);
      })
      .run(couponContext);

  _printResult('A', resultA);

  // ── Scenario B: empty cart — pipeline stops at ValidateCartPipe ───────────
  print('\n=== Scenario B: Empty cart (validation failure) ===');

  final emptyCartContext = const CheckoutContext(
    userId: 'user_456',
    items: [],
    total: 0.0,
  );

  final resultB = await PipeFlow<CheckoutContext>()
      .pipe(ValidateCartPipe())
      .pipe(ApplyDiscountPipe())
      .pipe(ProcessPaymentPipe())
      .run(emptyCartContext);

  _printResult('B', resultB);

  // ── Scenario C: payment declined — total over credit limit ───────────────
  print('\n=== Scenario C: Payment declined (over credit limit) ===');

  final expensiveContext = const CheckoutContext(
    userId: 'user_789',
    items: ['laptop'],
    total: 999.00,
  );

  final resultC = await PipeFlow<CheckoutContext>()
      .pipe(ValidateCartPipe())
      .pipe(ApplyDiscountPipe())
      .pipe(ProcessPaymentPipe())
      .run(expensiveContext);

  _printResult('C', resultC);

  // ── Scenario D: PipeResult.stop — halt the pipeline early on purpose ──────
  print('\n=== Scenario D: Early stop (free item, skip payment) ===');

  const freeItemContext = CheckoutContext(
    userId: 'user_000',
    items: ['freebie'],
    total: 0.0,
  );

  final resultD = await PipeFlow<CheckoutContext>()
      .pipe(ValidateCartPipe())
      .pipeFn((ctx) {
        // Zero-total orders need no payment processing — stop early.
        if (ctx.total == 0.0) {
          print('  [pipeFn] Free item — skipping payment.');
          return PipeResult.stop(ctx);
        }
        return PipeResult.next(ctx);
      })
      .pipe(ProcessPaymentPipe()) // never reached for this scenario
      .run(freeItemContext);

  _printResult('D', resultD);
}

void _printResult(String label, PipeResult<CheckoutContext> result) {
  print('');
  if (result.isFailure) {
    print('[$label] FAILURE  — ${result.error}');
  } else if (result.isStopped) {
    print('[$label] SUCCESS (stopped early) — ${result.context}');
  } else {
    print('[$label] SUCCESS  — ${result.context}');
  }
}
