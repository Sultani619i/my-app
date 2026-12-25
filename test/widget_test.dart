import 'package:flutter_test/flutter_test.dart';
import 'package:ipms/store.dart';

void main() {
  test('every module has fields', () {
    expect(defaultModules.values.every((f) => f.isNotEmpty), true);
  });
}
