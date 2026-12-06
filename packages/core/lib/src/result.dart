import 'failure.dart';

/// Explicit success/failure value. Use cases return this instead of throwing.
sealed class Result<T> {
  const Result();

  R fold<R>(R Function(Failure f) onErr, R Function(T v) onOk) =>
      switch (this) {
        Ok<T>(:final value) => onOk(value),
        Err<T>(:final failure) => onErr(failure),
      };

  Result<R> map<R>(R Function(T v) f) => switch (this) {
    Ok<T>(:final value) => Ok(f(value)),
    Err<T>(:final failure) => Err(failure),
  };

  bool get isOk => this is Ok<T>;
  T? get valueOrNull => switch (this) {
    Ok<T>(:final value) => value,
    Err<T>() => null,
  };
  Failure? get failureOrNull => switch (this) {
    Ok<T>() => null,
    Err<T>(:final failure) => failure,
  };
}

final class Ok<T> extends Result<T> {
  const Ok(this.value);
  final T value;
}

final class Err<T> extends Result<T> {
  const Err(this.failure);
  final Failure failure;
}
