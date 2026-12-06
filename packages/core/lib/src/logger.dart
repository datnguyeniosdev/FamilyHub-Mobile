/// Logging port. Never log health data or message bodies (privacy, spec section 11).
abstract interface class AppLogger {
  void info(String message);
  void warn(String message, [Object? error]);
  void error(String message, Object error, [StackTrace? stack]);
}

final class ConsoleLogger implements AppLogger {
  const ConsoleLogger();
  // ignore: avoid_print
  void _p(String s) => print(s);
  @override
  void info(String message) => _p('[i] $message');
  @override
  void warn(String message, [Object? error]) =>
      _p('[w] $message ${error ?? ''}');
  @override
  void error(String message, Object error, [StackTrace? stack]) =>
      _p('[e] $message $error');
}
