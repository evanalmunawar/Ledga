import 'package:flutter_test/flutter_test.dart';
import 'package:ledga/data/ai/ai_proposals.dart';

void main() {
  group('parseAiAmount', () {
    test('format Indonesia dan Inggris', () {
      expect(parseAiAmount('1.250.000'), 1250000.0);
      expect(parseAiAmount('Rp 38.000'), 38000.0);
      expect(parseAiAmount('1,250,000.50'), 1250000.5);
      expect(parseAiAmount('1.250.000,75'), 1250000.75);
      expect(parseAiAmount('1,250'), 1250.0);
    });

    test('desimal, angka, dan masukan rusak', () {
      expect(parseAiAmount('12.5'), 12.5);
      expect(parseAiAmount('12,5'), 12.5);
      expect(parseAiAmount(45000), 45000.0);
      expect(parseAiAmount('abc'), isNull);
      expect(parseAiAmount(null), isNull);
    });
  });

  group('parseAiDate', () {
    test('tanggal valid dan tidak valid', () {
      expect(parseAiDate('2026-12-05')?.day, 5);
      expect(parseAiDate('2026-12-05T10:00:00')?.month, 12);
      expect(parseAiDate('2026-02-30'), isNull);
      expect(parseAiDate('05/12/2026'), isNull);
      expect(parseAiDate(null), isNull);
    });
  });

  group('aiMatchByName', () {
    const items = [AiRef('1', 'BCA'), AiRef('2', 'BCA Tabungan'), AiRef('3', 'Dompet')];

    test('cocok persis menang atas cocok sebagian', () {
      expect(aiMatchByName(items, 'bca').item?.id, '1');
    });

    test('cocok sebagian yang tunggal', () {
      expect(aiMatchByName(items, 'tabungan').item?.id, '2');
    });

    test('ambigu dan tidak ada', () {
      expect(
        aiMatchByName(
                const [AiRef('1', 'BCA Utama'), AiRef('2', 'BCA Tabungan')], 'bca')
            .ambiguous,
        isTrue,
      );
      expect(aiMatchByName(items, 'cash').item, isNull);
      expect(aiMatchByName(items, '').item, isNull);
    });
  });

  group('AiTxDraft', () {
    final base = DateTime(2026, 1, 1);

    test('transfer harus punya dompet tujuan yang berbeda', () {
      final d = AiTxDraft(
          key: 'a',
          date: base,
          type: 'transfer',
          amount: 5,
          accountId: 'x',
          toAccountId: 'x');
      expect(d.valid, isFalse);
      expect(d.copyWith(toAccountId: 'y').valid, isTrue);
    });

    test('nominal nol atau tanpa dompet tidak valid', () {
      expect(
          AiTxDraft(key: 'b', date: base, type: 'expense', amount: 0, accountId: 'x')
              .valid,
          isFalse);
      expect(AiTxDraft(key: 'c', date: base, type: 'expense', amount: 5).valid,
          isFalse);
    });

    test('hanya yang disertakan dan lengkap yang disimpan', () {
      final d = AiTxDraft(
          key: 'd', date: base, type: 'income', amount: 5, accountId: 'x');
      expect(d.willSave, isTrue);
      expect(d.copyWith(include: false).willSave, isFalse);
    });

    test('kunci duplikat memakai tanggal, jenis, nominal, dan dompet', () {
      expect(aiDuplicateKey(DateTime(2026, 1, 5, 12), 'expense', 38000, 'a'),
          '2026-01-05|expense|38000.00|a');
    });
  });
}
