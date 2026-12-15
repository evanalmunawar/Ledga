import 'package:flutter_test/flutter_test.dart';
import 'package:ledga/data/repositories/recurring_repository.dart';

void main() {
  test('jadwal tanggal 31 dijepit lalu kembali ke 31', () {
    final feb = nextOccurrence(DateTime(2027, 1, 31), 'monthly', 31);
    expect(feb, DateTime(2027, 2, 28));
    expect(nextOccurrence(feb, 'monthly', 31), DateTime(2027, 3, 31));
  });
}
