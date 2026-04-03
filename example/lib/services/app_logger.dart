/// A lightweight console logger.
///
/// Injected into pipes via constructor injection. Has no knowledge of `pipe_it`.
class AppLogger {
  final String _prefix;

  const AppLogger({String prefix = 'pipe_it'}) : _prefix = prefix;

  void info(String message) => print('[$_prefix] INFO  $message');
  void warn(String message) => print('[$_prefix] WARN  $message');
  void error(String message) => print('[$_prefix] ERROR $message');
}
