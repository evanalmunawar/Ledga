import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Kata kunci pencarian di layar Transaksi (catatan, kategori, akun, jumlah).
final txSearchQueryProvider = StateProvider<String>((ref) => '');

/// null = semua tipe; selain itu 'income' | 'expense' | 'transfer'.
final txTypeFilterProvider = StateProvider<String?>((ref) => null);

final txAccountFilterProvider = StateProvider<String?>((ref) => null);

final txCategoryFilterProvider = StateProvider<String?>((ref) => null);
