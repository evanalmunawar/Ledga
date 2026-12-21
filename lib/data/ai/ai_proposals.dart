/// Model dan fungsi murni untuk "draf" yang disiapkan asisten AI.
///
/// Asisten tidak pernah menulis ke database sendiri. Ia hanya menyiapkan draf
/// (transaksi, anggaran, atau target); pengguna meninjau dan menekan Simpan.
/// Berkas ini sengaja tidak bergantung pada Flutter atau database supaya
/// mudah diuji.
library;

/// Pasangan id dan nama (dompet atau kategori) untuk pencocokan nama.
class AiRef {
  final String id;
  final String name;

  const AiRef(this.id, this.name);
}

class AiMatch {
  final AiRef? item;

  /// True bila nama cocok dengan lebih dari satu pilihan.
  final bool ambiguous;

  const AiMatch(this.item, {this.ambiguous = false});
}

/// Cocokkan [query] ke salah satu [items]. Sama persis menang; kalau tidak,
/// dipakai kecocokan sebagian asalkan hanya satu yang cocok.
AiMatch aiMatchByName(Iterable<AiRef> items, String? query) {
  final q = (query ?? '').trim().toLowerCase();
  if (q.isEmpty) return const AiMatch(null);
  final list = items.toList();
  for (final i in list) {
    if (i.name.trim().toLowerCase() == q) return AiMatch(i);
  }
  final partial = list.where((i) {
    final n = i.name.trim().toLowerCase();
    return n.isNotEmpty && (n.contains(q) || q.contains(n));
  }).toList();
  if (partial.length == 1) return AiMatch(partial.first);
  if (partial.length > 1) return const AiMatch(null, ambiguous: true);
  return const AiMatch(null);
}

/// Baca tanggal YYYY-MM-DD (boleh diikuti jam). Null bila tidak valid.
/// Hasilnya pukul 12.00 supaya aman dari pergeseran zona waktu.
DateTime? parseAiDate(Object? raw) {
  if (raw == null) return null;
  final m = RegExp(r'^\s*(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch('$raw');
  if (m == null) return null;
  final y = int.parse(m.group(1)!);
  final mo = int.parse(m.group(2)!);
  final d = int.parse(m.group(3)!);
  final date = DateTime(y, mo, d, 12);
  if (date.year != y || date.month != mo || date.day != d) return null;
  return date;
}

/// Baca nominal dari angka atau teks seperti "1.250.000", "1,250,000.50",
/// "Rp 38.000", atau "12.5". Null bila tidak bisa dibaca.
double? parseAiAmount(Object? raw) {
  if (raw == null) return null;
  if (raw is num) return raw.toDouble();
  var s = '$raw'.replaceAll(RegExp(r'[^0-9.,\-]'), '');
  if (s.isEmpty || s == '-') return null;
  final hasDot = s.contains('.');
  final hasComma = s.contains(',');
  if (hasDot && hasComma) {
    // Yang muncul terakhir adalah pemisah desimal.
    if (s.lastIndexOf(',') > s.lastIndexOf('.')) {
      s = s.replaceAll('.', '').replaceAll(',', '.');
    } else {
      s = s.replaceAll(',', '');
    }
  } else if (hasComma) {
    s = RegExp(r'^-?\d{1,3}(,\d{3})+$').hasMatch(s)
        ? s.replaceAll(',', '')
        : s.replaceAll(',', '.');
  } else if (hasDot) {
    if (RegExp(r'^-?\d{1,3}(\.\d{3})+$').hasMatch(s)) s = s.replaceAll('.', '');
  }
  return double.tryParse(s);
}

/// Kunci untuk mendeteksi transaksi yang kemungkinan sudah tercatat.
String aiDuplicateKey(
  DateTime date,
  String type,
  double amount,
  String accountId,
) {
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '${date.year}-$m-$d|$type|${amount.toStringAsFixed(2)}|$accountId';
}

enum AiProposalKind { transactions, budget, goal }

enum AiProposalStatus { pending, saved, undone, dismissed }

/// Satu baris transaksi dalam draf.
class AiTxDraft {
  final String key;
  final DateTime date;

  /// expense, income, atau transfer.
  final String type;
  final double amount;
  final String? accountId;
  final String? toAccountId;
  final String? categoryId;
  final String note;

  /// Ikut disimpan atau tidak.
  final bool include;

  /// Kemungkinan sudah ada di catatan.
  final bool duplicate;

  const AiTxDraft({
    required this.key,
    required this.date,
    required this.type,
    required this.amount,
    this.accountId,
    this.toAccountId,
    this.categoryId,
    this.note = '',
    this.include = true,
    this.duplicate = false,
  });

  /// Cukup lengkap untuk disimpan.
  bool get valid {
    if (accountId == null || amount <= 0) return false;
    if (type == 'transfer') {
      return toAccountId != null && toAccountId != accountId;
    }
    return type == 'expense' || type == 'income';
  }

  bool get willSave => include && valid;

  AiTxDraft copyWith({
    DateTime? date,
    String? type,
    double? amount,
    String? accountId,
    String? toAccountId,
    bool clearToAccount = false,
    String? categoryId,
    bool clearCategory = false,
    String? note,
    bool? include,
    bool? duplicate,
  }) {
    return AiTxDraft(
      key: key,
      date: date ?? this.date,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      accountId: accountId ?? this.accountId,
      toAccountId: clearToAccount ? null : (toAccountId ?? this.toAccountId),
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      note: note ?? this.note,
      include: include ?? this.include,
      duplicate: duplicate ?? this.duplicate,
    );
  }
}

/// Draf yang menunggu persetujuan pengguna.
class AiProposal {
  final String id;
  final AiProposalKind kind;
  final AiProposalStatus status;

  // Transaksi.
  final List<AiTxDraft> drafts;
  final List<String> savedTxIds;

  // Anggaran (categoryId + amount) dan target (name, amount, deadline, note).
  final String? categoryId;
  final double? amount;
  final double? previousAmount;
  final String? name;
  final DateTime? deadline;
  final String note;
  final String? goalId;

  const AiProposal({
    required this.id,
    required this.kind,
    this.status = AiProposalStatus.pending,
    this.drafts = const [],
    this.savedTxIds = const [],
    this.categoryId,
    this.amount,
    this.previousAmount,
    this.name,
    this.deadline,
    this.note = '',
    this.goalId,
  });

  int get saveCount => drafts.where((d) => d.willSave).length;

  AiProposal copyWith({
    AiProposalStatus? status,
    List<AiTxDraft>? drafts,
    List<String>? savedTxIds,
    double? amount,
    double? previousAmount,
    bool clearPreviousAmount = false,
    String? name,
    String? goalId,
  }) {
    return AiProposal(
      id: id,
      kind: kind,
      status: status ?? this.status,
      drafts: drafts ?? this.drafts,
      savedTxIds: savedTxIds ?? this.savedTxIds,
      categoryId: categoryId,
      amount: amount ?? this.amount,
      previousAmount:
          clearPreviousAmount ? null : (previousAmount ?? this.previousAmount),
      name: name ?? this.name,
      deadline: deadline,
      note: note,
      goalId: goalId ?? this.goalId,
    );
  }
}
