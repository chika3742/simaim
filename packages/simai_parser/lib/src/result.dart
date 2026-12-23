sealed class Result<T, E> {
  const Result();
  const factory Result.ok(T value) = Ok<T, E>;
  const factory Result.err(E error) = Err<T, E>;

  Result<U, E> map<U>(U Function(T value) convert) => switch (this) {
    Ok(:final value) => .ok(convert(value)),
    Err(:final error) => Err<U, E>(error),
  };

  Result<U, E> flatMap<U>(Result<U, E> Function(T value) convert) => switch (this) {
    Ok(:final value) => convert(value),
    Err(:final error) => Err<U, E>(error),
  };

  Result<(T, U), E> zip<U>(Result<U, E> other) {
    switch ((this, other)) {
      case (Ok(value: final a), Ok(value: final b)):
        return .ok((a, b));
      case (Err(:final error), _) || (_, Err(:final error)):
        return .err(error);
    }
  }
}

final class Ok<T, E> extends Result<T, E> {
  final T value;

  const Ok(this.value);
}

final class Err<T, E> extends Result<T, E> {
  final E error;

  const Err(this.error);
}
