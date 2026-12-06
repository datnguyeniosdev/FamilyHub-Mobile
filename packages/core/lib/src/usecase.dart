import 'result.dart';

/// One application action. Single responsibility, depends only on domain ports.
// ignore: one_member_abstracts
abstract interface class UseCase<In, Out> {
  Future<Result<Out>> call(In input);
}

/// Marker for use cases without input.
final class NoParams {
  const NoParams();
}
