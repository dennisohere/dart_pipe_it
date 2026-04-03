/// pipe_it example — User Registration Pipeline
///
/// This example demonstrates:
///
/// 1. A **user-defined context** ([RegistrationContext]) — a plain Dart class
///    that carries business data through the pipeline. It is not provided by
///    `pipe_it`; you define it.
///
/// 2. **Class-based pipes** with **constructor-injected dependencies** —
///    [ValidateInputPipe], [CheckDuplicateEmailPipe], [HashPasswordPipe], and
///    [CreateUserPipe] each receive their collaborators (services) through
///    their constructors. The pipeline never touches those collaborators.
///
/// 3. A **function-based pipe** using **closure capture** — the email
///    normalisation step is an inline `pipeFn` that captures [logger] from the
///    surrounding scope.
///
/// 4. **Three realistic scenarios**: success, validation failure, and
///    duplicate-email failure.
library;

import 'package:pipe_it/pipe_it.dart';
import 'package:pipe_it_example/pipes/check_duplicate_email_pipe.dart';
import 'package:pipe_it_example/pipes/create_user_pipe.dart';
import 'package:pipe_it_example/pipes/hash_password_pipe.dart';
import 'package:pipe_it_example/pipes/validate_input_pipe.dart';
import 'package:pipe_it_example/registration_context.dart';
import 'package:pipe_it_example/services/app_logger.dart';
import 'package:pipe_it_example/services/input_validator.dart';
import 'package:pipe_it_example/services/password_hasher.dart';
import 'package:pipe_it_example/services/user_repository.dart';

// ---------------------------------------------------------------------------
// Shared collaborators — constructed once and injected where needed.
// In a real app these would come from your DI setup or service locator.
// ---------------------------------------------------------------------------
final logger = AppLogger(prefix: 'registration');
final validator = InputValidator();
final repository = UserRepository();
final hasher = PasswordHasher();

// ---------------------------------------------------------------------------
// Pipeline factory
//
// Returns a fresh PipeFlow<RegistrationContext> each time it is called so
// each run starts with a clean pipeline state.
//
// Dependency injection happens here — every pipe receives its collaborators
// via its constructor. The pipeline itself knows nothing about them.
// ---------------------------------------------------------------------------
PipeFlow<RegistrationContext> buildRegistrationPipeline() {
  return PipeFlow<RegistrationContext>(
    // Lifecycle hooks — optional, purely for observability.
    onStart: (ctx) => _divider('Pipeline started for "${ctx.username}"'),
    onComplete: (result) {
      if (result.isFailure) {
        logger.error('Pipeline finished with failure: ${result.error}');
      } else if (result.isStopped) {
        logger.info(
          'Pipeline finished (stopped early) — '
          'user ID: ${result.context.createdUserId}',
        );
      } else {
        logger.info('Pipeline finished successfully.');
      }
    },
  )
      // ── Pipe 1: Class-based — validates raw input via injected validator ──
      .pipe(ValidateInputPipe(validator: validator, logger: logger))

      // ── Pipe 2: Function-based — normalises email via closure capture ──
      //
      // [logger] is captured from the enclosing scope. This is the idiomatic
      // way to handle dependencies for inline function pipes.
      .pipeFn((context) {
        final normalizedEmail = context.email.trim().toLowerCase();
        logger.info('Email normalised to "$normalizedEmail".');
        return PipeResult.next(
          context.copyWith(normalizedEmail: normalizedEmail),
        );
      })

      // ── Pipe 3: Class-based — checks for duplicate email ──
      .pipe(CheckDuplicateEmailPipe(repository: repository, logger: logger))

      // ── Pipe 4: Class-based — hashes the password ──
      .pipe(HashPasswordPipe(hasher: hasher, logger: logger))

      // ── Pipe 5: Class-based — persists the user, returns PipeResult.stop ──
      .pipe(CreateUserPipe(repository: repository, logger: logger));
}

// ---------------------------------------------------------------------------
// Entry point
// ---------------------------------------------------------------------------
Future<void> main() async {
  // ── Scenario 1: Successful registration ───────────────────────────────────
  _header('Scenario 1 — Successful registration');
  final successCtx = RegistrationContext(
    email: '  Alice@Example.com  ', // deliberately has whitespace
    password: 'super_secure_pw',
    username: 'alice',
  );

  final successResult = await buildRegistrationPipeline().run(successCtx);
  _printResult(successResult);

  // ── Scenario 2: Validation failure (empty email) ──────────────────────────
  _header('Scenario 2 — Validation failure (empty email)');
  final invalidCtx = RegistrationContext(
    email: '',
    password: 'password123',
    username: 'bob',
  );

  final invalidResult = await buildRegistrationPipeline().run(invalidCtx);
  _printResult(invalidResult);

  // ── Scenario 3: Duplicate email ───────────────────────────────────────────
  // Register Alice a second time — the first registration above stored her
  // normalised email ("alice@example.com") in the repository.
  _header('Scenario 3 — Duplicate email failure');
  final duplicateCtx = RegistrationContext(
    email: 'alice@example.com',
    password: 'another_password',
    username: 'alice_again',
  );

  final duplicateResult = await buildRegistrationPipeline().run(duplicateCtx);
  _printResult(duplicateResult);

  // ── Scenario 4: Validation failure (short password) ──────────────────────
  _header('Scenario 4 — Validation failure (password too short)');
  final weakPasswordCtx = RegistrationContext(
    email: 'charlie@example.com',
    password: 'abc',
    username: 'charlie',
  );

  final weakResult = await buildRegistrationPipeline().run(weakPasswordCtx);
  _printResult(weakResult);

  // ── Inspect stored users ──────────────────────────────────────────────────
  _header('Users in repository after all scenarios');
  for (final user in repository.all) {
    print('  $user');
  }
  print('');
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

void _header(String title) {
  print('\n${'═' * 60}');
  print('  $title');
  print('═' * 60);
}

void _divider(String msg) {
  print('┄' * 60);
  print('  $msg');
}

void _printResult(PipeResult<RegistrationContext> result) {
  print('');
  if (result.isSuccess && result.isStopped) {
    print('✓ SUCCESS  — User ID: ${result.context.createdUserId}');
  } else if (result.isSuccess) {
    print('✓ SUCCESS  — All pipes ran. Context: ${result.context}');
  } else {
    print('✗ FAILURE  — ${result.error}');
  }
}
