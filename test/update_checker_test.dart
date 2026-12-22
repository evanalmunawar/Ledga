import 'package:flutter_test/flutter_test.dart';
import 'package:ledga/data/update/update_checker.dart';

void main() {
  test('perbandingan versi per angka', () {
    expect(UpdateChecker.isNewer('0.2.1', '0.2.0'), isTrue);
    expect(UpdateChecker.isNewer('0.10.0', '0.9.0'), isTrue);
    expect(UpdateChecker.isNewer('1.0.0', '0.9.9'), isTrue);
    expect(UpdateChecker.isNewer('0.2.0', '0.2.0'), isFalse);
    expect(UpdateChecker.isNewer('0.1.9', '0.2.0'), isFalse);
  });
}
