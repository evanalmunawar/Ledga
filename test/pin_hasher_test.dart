import 'package:flutter_test/flutter_test.dart';
import 'package:ledga/data/security/pin_hasher.dart';

void main() {
  test('hash PIN deterministik per salt dan beda antar salt', () async {
    final hasher = PinHasher();
    final salt = hasher.newSalt();
    final a = await hasher.hash('482915', salt);
    final b = await hasher.hash('482915', salt);
    final c = await hasher.hash('482915', hasher.newSalt());
    final d = await hasher.hash('482916', salt);
    expect(a, b);
    expect(a == c, false);
    expect(a == d, false);
    expect(hasher.equals(a, b), true);
    expect(hasher.equals(a, d), false);
  });
}
