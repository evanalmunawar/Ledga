import 'package:flutter_test/flutter_test.dart';
import 'package:ledga/data/repositories/transaction_detail_repository.dart';

void main() {
  test('detail kosong dianggap kosong', () {
    expect(const TransactionDetailInput().isEmpty, true);
    expect(const TransactionDetailInput(title: 'Kopi').isEmpty, false);
    expect(const TransactionDetailInput(fee: 0).isEmpty, false);
  });

  test('field bebas bisa di-encode lalu di-decode', () {
    final json = TransactionDetailRepository.encodeExtra(
        [const MapEntry('Poin', '12'), const MapEntry('Voucher', 'HEMAT')]);
    final back = TransactionDetailRepository.decodeExtra(json);
    expect(back.map((e) => '${e.key}=${e.value}').toList(),
        ['Poin=12', 'Voucher=HEMAT']);
    expect(TransactionDetailRepository.decodeExtra(null), isEmpty);
    expect(TransactionDetailRepository.decodeExtra('bukan json'), isEmpty);
  });
}
