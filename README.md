# pipe_it

**Composable pipelines for clean Dart workflows.**

`pipe_it` is a lightweight, pure-Dart package that helps you break feature logic into small, focused, reusable units called **pipes**. Each pipe does one thing, passes a context value to the next, and can continue, stop, or fail the pipeline.

[![pub.dev](https://img.shields.io/pub/v/pipe_it.svg)](https://pub.dev/packages/pipe_it)
[![Dart SDK](https://img.shields.io/badge/dart-%3E%3D3.0.0-blue)](https://dart.dev)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

---

## Why pipe_it?

Most Dart feature code looks like one of two things:

**Option A — a giant method**
```dart
Future<void> checkout(CheckoutContext ctx) async {
  // validate cart...
  // apply discount...
  // check inventory...
  // charge payment...
  // send confirmation...
}
```

Every concern lives in one place. Adding, reordering, or testing a single step requires understanding the whole method.

**Option B — hand-rolled sequential calls**
```dart
await validateCart(ctx);
await applyDiscount(ctx);
await processPayment(ctx);
```

Better, but early-exit logic, error handling, and observability are glued together in ad-hoc ways and are hard to reuse across features.

**pipe_it gives you Option C** — a composable, observable pipeline where every step is an independent, testable unit:

```dart
final result = await PipeFlow<CheckoutContext>()
    .pipe(ValidateCartPipe())
    .pipe(ApplyDiscountPipe())
    .pipe(CheckInventoryPipe())
    .pipe(ProcessPaymentPipe())
    .run(context);
```

Each pipe:
- receives the current context value
- optionally transforms it
- tells the pipeline to continue, stop, or fail

---

## Installation

Add `pipe_it` to your `pubspec.yaml`:

```yaml
dependencies:
  pipe_it: ^0.1.0
```

Then run:

```bash
dart pub get
# or, inside a Flutter project:
flutter pub get
```

Import it:

```dart
import 'package:pipe_it/pipe_it.dart';
```

---

## Quick start

```dart
import 'package:pipe_it/pipe_it.dart';

// 1. Define your context.
class OrderContext {
  final String orderId;
  final double total;
  final bool paid;

  const OrderContext({
    required this.orderId,
    required this.total,
    this.paid = false,
  });

  OrderContext copyWith({String? orderId, double? total, bool? paid}) =>
      OrderContext(
        orderId: orderId ?? this.orderId,
        total: total ?? this.total,
        paid: paid ?? this.paid,
      );
}

// 2. Define a pipe.
class ChargeOrderPipe implements Pipe<OrderContext> {
  @override
  Future<PipeResult<OrderContext>> handle(OrderContext context) async {
    // ... charge the customer ...
    return PipeResult.next(context.copyWith(paid: true));
  }
}

// 3. Build and run.
void main() async {
  final result = await PipeFlow<OrderContext>()
      .pipe(ChargeOrderPipe())
      .pipeFn((ctx) {
        print('Order ${ctx.orderId} processed. Paid: ${ctx.paid}');
        return PipeResult.next(ctx);
      })
      .run(const OrderContext(orderId: 'ord-1', total: 49.99));

  if (result.isSuccess) {
    print('Done: ${result.context}');
  } else {
    print('Failed: ${result.error}');
  }
}
```

---

## The context object

> **This is the most important concept to understand before using `pipe_it`.**

### What is the context?

The **context** is a plain Dart class that you define. It carries the business or process data that flows through your pipeline. `pipe_it` does not provide a base class for it, does not require it to implement any interface, and has no opinion on its structure.

`T` in `Pipe<T>`, `PipeFlow<T>`, and `PipeResult<T>` is always your context type.

### Defining a context

```dart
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
  }) {
    return CheckoutContext(
      userId: userId ?? this.userId,
      items: items ?? this.items,
      total: total ?? this.total,
      paymentAuthorized: paymentAuthorized ?? this.paymentAuthorized,
      couponCode: couponCode ?? this.couponCode,
    );
  }
}
```

- `CheckoutContext` is **user-defined** — it has nothing to do with `pipe_it`.
- `context` is an **instance** of that class, passed into the pipeline at runtime.
- Each pipe receives the **current** context and returns a `PipeResult<CheckoutContext>` that may carry an **updated copy**.

### Running a pipeline against the context

```dart
final context = CheckoutContext(
  userId: 'user_123',
  items: ['book', 'pen'],
  total: 120.00,
  couponCode: 'SAVE10',
);

final result = await PipeFlow<CheckoutContext>()
    .pipe(ValidateCartPipe())
    .pipe(ApplyDiscountPipe())
    .pipe(CheckInventoryPipe())
    .pipe(ProcessPaymentPipe())
    .run(context);
```

### Context vs. dependencies

| | Context | Dependencies |
|---|---|---|
| **What it is** | Business/process data | Collaborators (services, repos, validators) |
| **Who defines it** | You | You |
| **How pipes receive it** | Passed in automatically by the pipeline | Constructor injection or closure capture |
| **Should they be mixed?** | No — keep them separate | — |

Do **not** stuff services, repositories, or loggers into the context object. The context is data; dependencies are collaborators.

---

## Class-based pipes

Implement `Pipe<T>` for reusable, testable pipe classes. Inject all dependencies through the constructor.

```dart
abstract class Pipe<T> {
  FutureOr<PipeResult<T>> handle(T context);
}
```

### Example

```dart
class CartValidator {
  void validate(CheckoutContext ctx) {
    if (ctx.items.isEmpty) {
      throw ArgumentError('Cart cannot be empty.');
    }
  }
}

class Logger {
  void info(String message) => print('[INFO] $message');
}

class ValidateCartPipe implements Pipe<CheckoutContext> {
  final CartValidator validator;
  final Logger logger;

  const ValidateCartPipe({
    required this.validator,
    required this.logger,
  });

  @override
  FutureOr<PipeResult<CheckoutContext>> handle(CheckoutContext context) {
    logger.info('Validating cart for ${context.userId}');
    validator.validate(context);
    return PipeResult.next(context);
  }
}
```

Compose it with full control over its dependencies:

```dart
final validator = CartValidator();
final logger = Logger();

final result = await PipeFlow<CheckoutContext>()
    .pipe(
      ValidateCartPipe(
        validator: validator,
        logger: logger,
      ),
    )
    .run(context);
```

---

## Function-based pipes

Use `PipeFlow.pipeFn()` for lightweight inline pipes. Capture dependencies from the enclosing scope — no class needed.

```dart
final validator = CartValidator();
final logger = Logger();

final result = await PipeFlow<CheckoutContext>()
    .pipeFn((context) {
      logger.info('Validating cart for ${context.userId}');
      validator.validate(context);
      return PipeResult.next(context);
    })
    .run(context);
```

Mix both styles freely in the same pipeline:

```dart
final result = await PipeFlow<CheckoutContext>()
    .pipe(ValidateCartPipe(validator: validator, logger: logger))
    .pipeFn((ctx) {
      // Inline transformation — closure captures logger from outer scope.
      final normalised = ctx.couponCode?.toUpperCase();
      logger.info('Coupon normalised: $normalised');
      return PipeResult.next(ctx.copyWith(couponCode: normalised));
    })
    .pipe(ApplyDiscountPipe())
    .pipe(ProcessPaymentPipe())
    .run(context);
```

---

## Dependency handling

`pipe_it` does **not** include a dependency injection container. This is intentional.

### For class-based pipes — constructor injection

```dart
// Collaborators are constructed once and injected where needed.
final validator = CartValidator();
final logger    = Logger();
final repo      = UserRepository();

final result = await PipeFlow<CheckoutContext>()
    .pipe(ValidateCartPipe(validator: validator, logger: logger))
    .pipe(CheckInventoryPipe(repo: repo, logger: logger))
    .pipe(ProcessPaymentPipe(gateway: paymentGateway))
    .run(context);
```

### For function-based pipes — closure capture

```dart
final logger = Logger();

final result = await PipeFlow<CheckoutContext>()
    .pipeFn((ctx) {
      logger.info('Step 1');
      return PipeResult.next(ctx);
    })
    .pipeFn((ctx) {
      logger.info('Step 2');
      return PipeResult.next(ctx);
    })
    .run(context);
```

### Why this approach?

- **Idiomatic Dart** — constructor injection is the standard Dart pattern.
- **Easy to test** — swap any collaborator with a mock or stub at the call site. No framework magic.
- **No hidden state** — dependencies are visible in the code that builds the pipeline.
- **No global registries** — `pipe_it` stays lightweight and publishable.
- **DI-library friendly** — works naturally with `get_it`, `riverpod`, `injectable`, or any other DI solution. Just resolve your services before building the pipeline.

---

## PipeResult

Every pipe must return a `PipeResult<T>`. There are three variants:

### `PipeResult.next(context)`

Continue to the next pipe with an updated (or unchanged) context.

```dart
return PipeResult.next(context.copyWith(discount: 10.0));
```

### `PipeResult.stop(context)`

Halt the pipeline early — no further pipes run. Still considered a **success**.

```dart
if (ctx.total == 0.0) {
  return PipeResult.stop(ctx); // free item, skip payment
}
```

### `PipeResult.fail(context, error, [stackTrace])`

Halt the pipeline with a **failure**. No further pipes run.

```dart
return PipeResult.fail(
  context,
  StateError('Payment declined'),
);
```

### Inspecting results

```dart
final result = await PipeFlow<MyContext>()...run(ctx);

result.context;       // the context at the point the pipeline ended
result.isSuccess;     // true for next (all ran) and stop (halted early)
result.isFailure;     // true for fail (explicit or thrown exception)
result.isStopped;     // true when stop() was returned
result.error;         // non-null only when isFailure
result.stackTrace;    // preserved from the original throw or explicit fail
```

---

## Async pipes

`pipe_it` uses `FutureOr<PipeResult<T>>` throughout, so synchronous and asynchronous pipes are treated identically. Mix them freely.

```dart
// Synchronous pipe
class ValidateCartPipe implements Pipe<CheckoutContext> {
  @override
  FutureOr<PipeResult<CheckoutContext>> handle(CheckoutContext ctx) {
    if (ctx.items.isEmpty) return PipeResult.fail(ctx, ArgumentError('Empty cart'));
    return PipeResult.next(ctx);
  }
}

// Asynchronous pipe
class CheckInventoryPipe implements Pipe<CheckoutContext> {
  final InventoryService inventory;
  const CheckInventoryPipe({required this.inventory});

  @override
  Future<PipeResult<CheckoutContext>> handle(CheckoutContext ctx) async {
    final available = await inventory.checkAll(ctx.items);
    if (!available) return PipeResult.fail(ctx, StateError('Items out of stock'));
    return PipeResult.next(ctx);
  }
}

// Mixed pipeline — pipe_it handles both transparently.
final result = await PipeFlow<CheckoutContext>()
    .pipe(ValidateCartPipe())    // sync
    .pipe(CheckInventoryPipe(inventory: inventoryService)) // async
    .pipe(ProcessPaymentPipe())  // async
    .run(context);
```

---

## Error handling

Any exception thrown inside a pipe is caught by `PipeFlow.run` and automatically wrapped in `PipeResult.fail`. The pipeline never crashes — you always receive a result.

```dart
class RiskyPipe implements Pipe<MyContext> {
  @override
  FutureOr<PipeResult<MyContext>> handle(MyContext ctx) {
    throw Exception('Something went wrong'); // caught automatically
  }
}

final result = await PipeFlow<MyContext>().pipe(RiskyPipe()).run(ctx);

result.isFailure;  // true
result.error;      // Exception('Something went wrong')
result.stackTrace; // preserved
```

You can also signal a failure explicitly — useful when the error is an expected business outcome:

```dart
return PipeResult.fail(context, StateError('Email already registered'));
```

---

## Lifecycle hooks

`PipeFlow` accepts optional callback hooks for observability — logging, metrics, tracing — without modifying pipe logic.

```dart
final result = await PipeFlow<CheckoutContext>(
  onStart: (ctx) => log.info('Pipeline started for ${ctx.userId}'),
  onPipe: (index, pipe, ctx) =>
      log.info('Running pipe $index: ${pipe.runtimeType}'),
  onComplete: (result) =>
      log.info('Pipeline finished. Success: ${result.isSuccess}'),
  onError: (error, stackTrace, ctx) =>
      log.error('Pipe threw: $error', stackTrace),
)
    .pipe(ValidateCartPipe())
    .pipe(ProcessPaymentPipe())
    .run(context);
```

| Hook | Called when |
|---|---|
| `onStart` | Once, before the first pipe runs — receives the initial context |
| `onPipe` | Before each pipe runs — receives the index, the pipe, and the current context |
| `onComplete` | Once, after the pipeline finishes — receives the final `PipeResult` |
| `onError` | When a pipe throws an unhandled exception, before it is wrapped in `PipeResult.fail` |

---

## `addAll` and `clone`

### `addAll(pipes)`

Add a list of pipes in one call — useful for composing pre-built groups:

```dart
final validationPipes = [
  ValidateCartPipe(validator: validator),
  ValidateUserPipe(repo: userRepo),
];

final result = await PipeFlow<CheckoutContext>()
    .addAll(validationPipes)
    .pipe(ProcessPaymentPipe())
    .run(context);
```

### `clone()`

Create an independent copy of a pipeline — mutations to the clone do not affect the original:

```dart
final basePipeline = PipeFlow<CheckoutContext>()
    .pipe(ValidateCartPipe());

// Extend for a specific scenario without changing the base.
final premiumPipeline = basePipeline.clone()
    .pipe(ApplyPremiumDiscountPipe())
    .pipe(ProcessPaymentPipe());
```

---

## Conditional pipes

Use `pipeIf()` and `pipeFnIf()` to run a pipe only when a predicate is true.
The predicate is evaluated **lazily at runtime** with the live context at that
point in the pipeline — not at construction time — so it can react to values
set by earlier pipes.

### `pipeIf(predicate, pipe)`

```dart
final result = await PipeFlow<CheckoutContext>()
    .pipe(ValidateCartPipe())
    .pipeIf(
      (ctx) => ctx.couponCode != null,
      ApplyDiscountPipe(),            // skipped when no coupon
    )
    .pipeIf(
      (ctx) => ctx.isVipUser,
      ApplyVipBonusPipe(),            // skipped for non-VIP users
    )
    .pipe(ProcessPaymentPipe())
    .run(context);
```

### `pipeFnIf(predicate, fn)`

Combines the inline convenience of `pipeFn` with conditional execution:

```dart
final logger = Logger();

final result = await PipeFlow<CheckoutContext>()
    .pipeFnIf(
      (ctx) => ctx.couponCode != null,
      (ctx) {
        logger.info('Applying discount…');
        return PipeResult.next(ctx.copyWith(total: ctx.total * 0.9));
      },
    )
    .run(context);
```

**Key behaviours:**

- When the predicate returns `false` the pipe is silently skipped — `isSuccess`
  remains `true` and `isStopped` stays `false`.
- A conditional pipe that _does_ run can still return `stop` or `fail`,
  halting the rest of the pipeline normally.
- Conditional pipes survive `clone()` — the cloned pipeline carries the same
  predicates and delegates.

---

## Testing

Because pipes are small, isolated classes with injected dependencies, they are easy to unit-test independently:

```dart
// Test a single pipe in isolation.
test('ValidateCartPipe fails for empty cart', () async {
  final pipe = ValidateCartPipe(
    validator: CartValidator(),
    logger: Logger(),
  );

  final result = await pipe.handle(
    CheckoutContext(userId: 'u1', items: [], total: 0),
  );

  expect(result.isFailure, isTrue);
  expect(result.error, isA<ArgumentError>());
});

// Swap in stubs for fast, dependency-free tests.
test('CheckInventoryPipe stops when out of stock', () async {
  final pipe = CheckInventoryPipe(inventory: AlwaysOutOfStockStub());

  final result = await pipe.handle(
    CheckoutContext(userId: 'u2', items: ['laptop'], total: 999),
  );

  expect(result.isFailure, isTrue);
});

// Test the full pipeline integration.
test('Full checkout pipeline succeeds', () async {
  final result = await PipeFlow<CheckoutContext>()
      .pipe(ValidateCartPipe(validator: CartValidator(), logger: Logger()))
      .pipe(ProcessPaymentPipe(gateway: FakePaymentGateway()))
      .run(CheckoutContext(userId: 'u3', items: ['pen'], total: 5.0));

  expect(result.isSuccess, isTrue);
  expect(result.context.paymentAuthorized, isTrue);
});
```

**Testing benefits:**

- Each pipe has a single `handle` method — easy to invoke in isolation.
- Dependencies are injected — swap in fakes or mocks at the test call site.
- No global state to set up or tear down.
- Pipeline result flags (`isSuccess`, `isFailure`, `isStopped`) are expressive assertions.

---

## Full example

A complete user-registration pipeline with all concepts applied lives in the
[`example/`](example/) directory:

```
example/
├── example.dart                  ← Self-contained CheckoutContext demo (start here)
├── bin/main.dart                 ← Full registration pipeline with 4 scenarios
└── lib/
    ├── registration_context.dart ← User-defined context
    ├── pipes/                    ← Class-based pipes with injected deps
    └── services/                 ← Plain Dart collaborators (no pipe_it dep)
```

Run the quick-start example:

```bash
cd example
dart run example.dart
```

Run the full registration pipeline:

```bash
cd example
dart run bin/main.dart
```

---

## API reference

| Type | Description |
|---|---|
| `Pipe<T>` | Abstract class — implement `handle(T context)` |
| `FunctionPipe<T>` | Adapter wrapping an inline function — created by `pipeFn()` |
| `PipeFlow<T>` | Pipeline builder and executor |
| `PipeResult<T>` | Outcome of a pipe — `next`, `stop`, or `fail` |

Full API documentation: [pub.dev/documentation/pipe_it](https://pub.dev/documentation/pipe_it/latest/)

---

## Package constraints

- Pure Dart — no Flutter dependency
- Null-safe (`sdk: ">=3.0.0"`)
- No transitive dependencies
- Fully usable inside Flutter apps

---

## Roadmap

The MVP is intentionally small and focused. Possible future additions, in rough priority order:

- **Conditional branching** — route context to different sub-pipelines based on a predicate
- **Retry policies** — automatically retry a failing pipe with configurable back-off
- **Parallel execution** — run independent pipes concurrently and merge results
- **Named pipes / pipeline registry** — store and retrieve pipelines by name
- **Result mapping helpers** — ergonomic `when(success:, failure:, stopped:)` pattern
- **Flutter DevTools extension** — visualise pipeline execution in the Flutter inspector

Contributions and feature requests are welcome.

---

## License

MIT — see [LICENSE](LICENSE).
