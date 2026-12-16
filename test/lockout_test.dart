import 'package:flutter_test/flutter_test.dart';
import 'package:ledga/core/utils/lockout.dart';

void main() {
  test('lockout bertahap setelah 5 kali salah', () {
    expect(lockoutDuration(0), Duration.zero);
    expect(lockoutDuration(4), Duration.zero);
    expect(lockoutDuration(5), const Duration(seconds: 30));
    expect(lockoutDuration(6), const Duration(minutes: 1));
    expect(lockoutDuration(7), const Duration(minutes: 5));
    expect(lockoutDuration(8), const Duration(minutes: 15));
    expect(lockoutDuration(20), const Duration(minutes: 15));
  });

  test('PIN lemah terdeteksi', () {
    expect(isWeakPin('000000'), true);
    expect(isWeakPin('123456'), true);
    expect(isWeakPin('654321'), true);
    expect(isWeakPin('482915'), false);
    expect(isWeakPin('121212'), false);
  });
}
