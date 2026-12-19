import 'package:flutter/material.dart';
import '../../widgets/ledga_tile.dart';
import '../../../core/theme/ledga_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/icon_mapper.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';

/// Layar untuk melihat, menambah, mengedit, dan menghapus kategori
/// transaksi -- baik kategori bawaan maupun kategori buatan pengguna sendiri.
class ManageCategoriesScreen extends StatefulWidget {
  const ManageCategoriesScreen({super.key});

  @override
  State<ManageCategoriesScreen> createState() => _ManageCategoriesScreenState();
}

class _ManageCategoriesScreenState extends State<ManageCategoriesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this)
      ..addListener(() {
        // indexIsChanging true berarti animasi swipe masih berlangsung;
        // setState baru dipanggil sekali animasi selesai, supaya FAB tidak
        // berkedip berubah tipe di tengah transisi.
        if (!_tabController.indexIsChanging) {
          setState(() {});
        }
      });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelola Kategori'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Pengeluaran'),
            Tab(text: 'Pemasukan'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _CategoryList(type: 'expense'),
          _CategoryList(type: 'income'),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showCategoryEditorSheet(
          context,
          type: _tabController.index == 0 ? 'expense' : 'income',
        ),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _CategoryList extends ConsumerWidget {
  final String type;

  const _CategoryList({required this.type});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(
      type == 'expense' ? expenseCategoriesProvider : incomeCategoriesProvider,
    );

    return categoriesAsync.when(
      data: (categories) {
        if (categories.isEmpty) {
          return const LedgaEmptyState(
            markup: LedgaIcons.category,
            message: 'Belum ada kategori.',
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.only(bottom: 80),
          itemCount: categories.length,
          itemBuilder: (context, index) {
            final category = categories[index];
            return ListTile(
              leading: LedgaTile(
                markup: IconMapper.markup(category.iconName),
                colors: TileColors(Color(category.colorValue),
                    Color(category.colorValue).withOpacity(0.15)),
                size: 42,
                radius: 14,
              ),
              title: Text(category.name,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: category.isDefault ? const Text('Kategori bawaan') : null,
              trailing: PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'edit') {
                    showCategoryEditorSheet(context, type: type, existing: category);
                  } else if (value == 'delete') {
                    _confirmDelete(context, ref, category);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(value: 'edit', child: Text('Edit')),
                  const PopupMenuItem(value: 'delete', child: Text('Hapus')),
                ],
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, st) => Center(child: Text('Gagal memuat kategori: $e')),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Category category,
  ) async {
    final repo = ref.read(categoryRepositoryProvider);
    final usageCount = await repo.countTransactionsUsingCategory(category.id);

    if (!context.mounted) return;

    final message = usageCount > 0
        ? 'Kategori "${category.name}" dipakai di $usageCount transaksi. '
            'Transaksi tersebut akan menjadi tanpa kategori jika dilanjutkan.'
        : 'Hapus kategori "${category.name}"?';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus kategori?'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await repo.deleteCategory(category.id);
    }
  }
}

/// Menampilkan bottom sheet untuk menambah kategori baru atau mengedit
/// kategori yang sudah ada ([existing], jika diisi).
Future<void> showCategoryEditorSheet(
  BuildContext context, {
  required String type,
  Category? existing,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _CategoryEditorSheet(type: type, existing: existing),
  );
}

class _CategoryEditorSheet extends ConsumerStatefulWidget {
  final String type;
  final Category? existing;

  const _CategoryEditorSheet({required this.type, this.existing});

  @override
  ConsumerState<_CategoryEditorSheet> createState() => _CategoryEditorSheetState();
}

class _CategoryEditorSheetState extends ConsumerState<_CategoryEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late String _selectedIcon;
  late Color _selectedColor;
  bool _isSaving = false;

  static const _colorOptions = [
    AppColors.primary,
    AppColors.income,
    AppColors.expense,
    Color(0xFFF5A623),
    Color(0xFF9B59B6),
    Color(0xFF1ABC9C),
    Color(0xFFE91E63),
    Color(0xFF95A5A6),
  ];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existing?.name ?? '');
    _selectedIcon = widget.existing?.iconName ?? IconMapper.availableNames.first;
    _selectedColor = widget.existing != null
        ? Color(widget.existing!.colorValue)
        : AppColors.primary;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final repo = ref.read(categoryRepositoryProvider);
    if (widget.existing != null) {
      await repo.updateCategory(
        id: widget.existing!.id,
        name: _nameController.text.trim(),
        iconName: _selectedIcon,
        colorValue: _selectedColor.value,
      );
    } else {
      await repo.addCategory(
        name: _nameController.text.trim(),
        type: widget.type,
        iconName: _selectedIcon,
        colorValue: _selectedColor.value,
      );
    }

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing != null;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isEditing ? 'Edit Kategori' : 'Tambah Kategori',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Nama kategori',
                    hintText: 'Mis. Hobi, Donasi, Investasi',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Nama kategori wajib diisi';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                Text('Warna', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  children: _colorOptions.map((color) {
                    final isSelected = _selectedColor.value == color.value;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedColor = color),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: isSelected
                              ? Border.all(color: Colors.black87, width: 2)
                              : null,
                        ),
                        child: isSelected
                            ? const Icon(Icons.check, color: Colors.white, size: 18)
                            : null,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                Text('Ikon', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: IconMapper.availableNames.map((name) {
                    final isSelected = _selectedIcon == name;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedIcon = name),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? _selectedColor.withOpacity(0.2)
                              : Theme.of(context).colorScheme.surfaceContainerHighest,
                          shape: BoxShape.circle,
                          border: isSelected
                              ? Border.all(color: _selectedColor, width: 2)
                              : null,
                        ),
                        child: Icon(
                          IconMapper.fromName(name),
                          color: isSelected ? _selectedColor : null,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _isSaving ? null : _save,
                    child: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(isEditing ? 'Simpan Perubahan' : 'Simpan'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
