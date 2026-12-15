import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/app_database.dart';

const _uuid = Uuid();

/// Daftar kategori bawaan yang otomatis dibuat saat aplikasi pertama kali dijalankan.
const List<Map<String, dynamic>> defaultCategories = [
  // Kategori pengeluaran
  {'name': 'Makanan & Minuman', 'type': 'expense', 'icon': 'restaurant', 'color': 0xFFE5484D},
  {'name': 'Transportasi', 'type': 'expense', 'icon': 'directions_car', 'color': 0xFFF5A623},
  {'name': 'Belanja', 'type': 'expense', 'icon': 'shopping_bag', 'color': 0xFF9B59B6},
  {'name': 'Tagihan', 'type': 'expense', 'icon': 'receipt_long', 'color': 0xFF3498DB},
  {'name': 'Kesehatan', 'type': 'expense', 'icon': 'medical_services', 'color': 0xFF2ECC71},
  {'name': 'Hiburan', 'type': 'expense', 'icon': 'movie', 'color': 0xFFE91E63},
  {'name': 'Pendidikan', 'type': 'expense', 'icon': 'school', 'color': 0xFF1ABC9C},
  {'name': 'Investasi', 'type': 'expense', 'icon': 'trending_up', 'color': 0xFF2047C9},
  {'name': 'Lainnya', 'type': 'expense', 'icon': 'category', 'color': 0xFF95A5A6},
  // Kategori pemasukan
  {'name': 'Gaji', 'type': 'income', 'icon': 'work', 'color': 0xFF1FA971},
  {'name': 'Bonus', 'type': 'income', 'icon': 'card_giftcard', 'color': 0xFFF5A623},
  {'name': 'Usaha', 'type': 'income', 'icon': 'storefront', 'color': 0xFF3498DB},
  {'name': 'Investasi', 'type': 'income', 'icon': 'trending_up', 'color': 0xFF2047C9},
  {'name': 'Lainnya', 'type': 'income', 'icon': 'category', 'color': 0xFF95A5A6},
];

/// Nama kategori khusus yang dipakai otomatis untuk transaksi transfer
/// antara dompet dan akun investasi (lihat [InvestmentTransferService]).
/// Harus selalu sinkron dengan nama "Investasi" di [defaultCategories] di atas.
const String investmentCategoryName = 'Investasi';

/// Lapisan akses data untuk kategori transaksi.
class CategoryRepository {
  final AppDatabase _db;

  CategoryRepository(this._db);

  Stream<List<Category>> watchCategoriesByType(String type) {
    return (_db.select(_db.categories)..where((c) => c.type.equals(type)))
        .watch();
  }

  Future<List<Category>> getCategoriesByType(String type) {
    return (_db.select(_db.categories)..where((c) => c.type.equals(type)))
        .get();
  }

  /// Mencari kategori "Investasi" untuk jenis transaksi tertentu (expense
  /// saat top-up ke akun investasi, income saat tarik dana darinya).
  /// Dipakai oleh [InvestmentTransferService] agar transaksi dompet yang
  /// tercipta dari transfer ke/dari RDN otomatis masuk kategori ini,
  /// bukan tanpa kategori. Mengembalikan null jika kategori ini entah
  /// kenapa sudah dihapus pengguna (transaksi tetap tercatat, hanya saja
  /// tanpa kategori).
  Future<Category?> findInvestmentCategory(String type) {
    return (_db.select(_db.categories)
          ..where((c) => c.type.equals(type) & c.name.equals(investmentCategoryName)))
        .getSingleOrNull();
  }

  /// Membuat kategori bawaan jika tabel kategori masih kosong.
  /// Dipanggil sekali saat aplikasi pertama kali dibuka.
  Future<void> seedDefaultCategoriesIfEmpty() async {
    final existing = await _db.select(_db.categories).get();
    if (existing.isNotEmpty) return;

    for (final cat in defaultCategories) {
      await _db.into(_db.categories).insert(
            CategoriesCompanion.insert(
              id: _uuid.v4(),
              name: cat['name'] as String,
              type: cat['type'] as String,
              iconName: Value(cat['icon'] as String),
              colorValue: Value(cat['color'] as int),
              isDefault: const Value(true),
            ),
          );
    }
  }

  Future<void> addCategory({
    required String name,
    required String type,
    required String iconName,
    required int colorValue,
  }) {
    return _db.into(_db.categories).insert(
          CategoriesCompanion.insert(
            id: _uuid.v4(),
            name: name,
            type: type,
            iconName: Value(iconName),
            colorValue: Value(colorValue),
          ),
        );
  }

  Future<void> updateCategory({
    required String id,
    required String name,
    required String iconName,
    required int colorValue,
  }) {
    return (_db.update(_db.categories)..where((c) => c.id.equals(id))).write(
      CategoriesCompanion(
        name: Value(name),
        iconName: Value(iconName),
        colorValue: Value(colorValue),
      ),
    );
  }

  /// Menghitung berapa banyak transaksi yang memakai kategori ini.
  /// Dipakai untuk memperingatkan pengguna sebelum menghapus kategori.
  Future<int> countTransactionsUsingCategory(String categoryId) async {
    final rows = await (_db.select(_db.transactions)
          ..where((t) => t.categoryId.equals(categoryId)))
        .get();
    return rows.length;
  }

  /// Menghapus kategori. Transaksi yang sebelumnya memakai kategori ini
  /// akan menjadi tanpa kategori (categoryId diset null), bukan ikut terhapus.
  Future<void> deleteCategory(String id) async {
    await _db.transaction(() async {
      await (_db.update(_db.transactions)..where((t) => t.categoryId.equals(id)))
          .write(const TransactionsCompanion(categoryId: Value(null)));
      await (_db.update(_db.recurringRules)..where((r) => r.categoryId.equals(id)))
          .write(const RecurringRulesCompanion(categoryId: Value(null)));
      await (_db.delete(_db.budgets)..where((b) => b.categoryId.equals(id))).go();
      await (_db.delete(_db.categories)..where((c) => c.id.equals(id))).go();
    });
  }
}
