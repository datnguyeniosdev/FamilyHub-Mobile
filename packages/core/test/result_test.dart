import 'package:core/core.dart';
import 'package:test/test.dart';

void main() {
  test('Ok maps and folds', () {
    const Result<int> r = Ok(2);
    expect(r.map((v) => v * 2).valueOrNull, 4);
    expect(r.fold((f) => -1, (v) => v), 2);
  });
  test('Err keeps failure', () {
    const Result<int> r = Err(NetworkFailure());
    expect(r.failureOrNull, isA<NetworkFailure>());
    expect(r.valueOrNull, isNull);
  });
}
