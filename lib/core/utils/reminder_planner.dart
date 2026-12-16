/// Perencana notifikasi pengingat. Murni logika (tanpa plugin/DB) supaya
/// bisa dites: menerima kondisi sekarang, mengembalikan daftar notifikasi
/// satu-kali yang perlu dijadwalkan.
library;

/// Jarak antar notifikasi susulan pengingat pajak yang belum selesai.
const nagIntervalHours = 3;

/// Notifikasi susulan tidak dikirim pada/sesudah jam ini (supaya tidak
/// membangunkan tengah malam). Slot pertama hari itu selalu dikirim.
const nagWindowEndHour = 22;

class PlannedNotification {
  final int id;
  final DateTime when;
  final String title;
  final String body;
  final String payload;

  /// 'backup' atau 'tax' (menentukan channel notifikasi).
  final String channel;

  /// Tampilkan tombol "Selesai" pada notifikasi.
  final bool canMarkDone;

  const PlannedNotification({
    required this.id,
    required this.when,
    required this.title,
    required this.body,
    required this.payload,
    required this.channel,
    this.canMarkDone = false,
  });
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

String formatReminderDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

DateTime _at(DateTime day, int hour, int minute) =>
    DateTime(day.year, day.month, day.day, hour, minute);

/// Pengingat backup: pertama pada [intervalDays] hari setelah backup
/// terakhir (atau setelah pengingat diaktifkan), jam [hour]:[minute].
/// Jika sudah lewat dan belum backup, diulang setiap hari pada jam itu.
/// Dijadwalkan [days] hari ke depan; dijadwal ulang tiap aplikasi dibuka
/// dan setiap selesai backup.
List<PlannedNotification> planBackupReminders({
  required DateTime now,
  required DateTime? lastBackup,
  required DateTime enabledAt,
  required int intervalDays,
  required int hour,
  required int minute,
  int days = 7,
}) {
  final base = lastBackup ?? enabledAt;
  var first = _at(DateTime(base.year, base.month, base.day + intervalDays), hour, minute);
  while (!first.isAfter(now)) {
    first = _at(DateTime(first.year, first.month, first.day + 1), hour, minute);
  }

  final out = <PlannedNotification>[];
  for (var i = 0; i < days; i++) {
    final when = _at(DateTime(first.year, first.month, first.day + i), hour, minute);
    final String body;
    if (lastBackup == null) {
      body = 'Kamu belum pernah backup. Simpan cadangan data keuanganmu sekarang.';
    } else {
      final ago = when.difference(lastBackup).inDays;
      body = 'Backup terakhir $ago hari lalu. Simpan cadangan data keuanganmu.';
    }
    out.add(PlannedNotification(
      id: 1 + i,
      when: when,
      title: 'Saatnya backup data Ledga',
      body: body,
      payload: 'backup',
      channel: 'backup',
    ));
  }
  return out;
}

/// Pengingat satu urusan pajak.
///
/// - [daysBefore] > 0: satu notifikasi pada H-[daysBefore] jam [hour]:[minute].
/// - Pada hari H dan seterusnya selama belum selesai: notifikasi setiap
///   [nagIntervalHours] jam mulai jam [hour]:[minute], sampai sebelum
///   [nagWindowEndHour] tiap harinya. Dijadwalkan maksimal [maxSlots]
///   notifikasi ke depan, dijadwal ulang tiap aplikasi dibuka.
///
/// ID notifikasi = [notifKey] * 100 + nomor urut (0 = H-n, 1.. = susulan),
/// jadi [notifKey] harus unik per pengingat dan >= 10.
List<PlannedNotification> planTaxReminder({
  required DateTime now,
  required String reminderId,
  required int notifKey,
  required String title,
  required DateTime dueDate,
  required int daysBefore,
  required int hour,
  required int minute,
  int maxSlots = 24,
}) {
  final due = DateTime(dueDate.year, dueDate.month, dueDate.day);
  final payload = 'tax:$reminderId';
  final out = <PlannedNotification>[];

  if (daysBefore > 0) {
    final pre = _at(DateTime(due.year, due.month, due.day - daysBefore), hour, minute);
    if (pre.isAfter(now) && pre.isBefore(_at(due, hour, minute))) {
      out.add(PlannedNotification(
        id: notifKey * 100,
        when: pre,
        title: 'Pengingat: $title',
        body: 'Jatuh tempo $daysBefore hari lagi (${formatReminderDate(due)}).',
        payload: payload,
        channel: 'tax',
        canMarkDone: true,
      ));
    }
  }

  var count = 0;
  for (var offset = 0; offset < 60 && count < maxSlots; offset++) {
    final day = DateTime(due.year, due.month, due.day + offset);
    for (var k = 0; count < maxSlots; k++) {
      final when = DateTime(day.year, day.month, day.day,
          hour + nagIntervalHours * k, minute);
      if (when.day != day.day) break;
      if (k > 0 && when.hour >= nagWindowEndHour) break;
      if (!when.isAfter(now)) continue;
      count++;
      out.add(PlannedNotification(
        id: notifKey * 100 + count,
        when: when,
        title: offset == 0 ? 'Jatuh tempo hari ini' : 'Terlambat $offset hari',
        body: offset == 0
            ? '$title. Tandai selesai jika sudah diurus.'
            : '$title (jatuh tempo ${formatReminderDate(due)}). Belum ditandai selesai.',
        payload: payload,
        channel: 'tax',
        canMarkDone: true,
      ));
    }
  }
  return out;
}


/// Format rupiah sederhana tanpa intl: 1500000 -> "Rp1.500.000".
String formatRupiahPlain(double value) {
  final negative = value < 0;
  final digits = value.abs().round().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
    buffer.write(digits[i]);
  }
  return '${negative ? '-' : ''}Rp$buffer';
}

/// Pengingat satu utang/piutang/cicilan.
///
/// [kind]: 'formal' (cicilan bank/pinjol) atau 'personal'. [owedByMe] true
/// jika kamu yang berutang. Notifikasi: H-1 (jika masih di depan), hari H,
/// lalu harian selama [overdueDays] hari jika belum lunas. Dijadwal ulang
/// tiap aplikasi dibuka.
///
/// ID = [baseId] + 0 (H-1), 1 (hari H), 2.. (terlambat hari ke-n).
/// [baseId] harus berjarak minimal 10 antar utang.
List<PlannedNotification> planDebtReminders({
  required DateTime now,
  required int baseId,
  required String debtId,
  required String name,
  required bool owedByMe,
  required String kind,
  required DateTime dueDate,
  required double amount,
  required int hour,
  required int minute,
  int overdueDays = 5,
}) {
  final due = DateTime(dueDate.year, dueDate.month, dueDate.day);
  final amountText = formatRupiahPlain(amount);
  final dateText = formatReminderDate(due);

  String titleFor(String phase) {
    if (!owedByMe) {
      return phase == 'pre' ? 'Besok saatnya menagih' : (phase == 'due' ? 'Saatnya menagih' : 'Piutang belum dibayar');
    }
    final what = kind == 'formal' ? 'Cicilan' : 'Utang';
    return phase == 'pre' ? '$what jatuh tempo besok' : (phase == 'due' ? '$what jatuh tempo hari ini' : '$what terlambat');
  }

  String bodyFor() {
    if (!owedByMe) return '$name berutang $amountText (batas $dateText).';
    return kind == 'formal'
        ? '$name: $amountText (jatuh tempo $dateText).'
        : 'Bayar utang ke $name: $amountText (batas $dateText).';
  }

  final out = <PlannedNotification>[];
  void add(int slot, DateTime when, String phase) {
    if (!when.isAfter(now)) return;
    out.add(PlannedNotification(
      id: baseId + slot,
      when: when,
      title: titleFor(phase),
      body: bodyFor(),
      payload: 'debt:$debtId',
      channel: 'debt',
    ));
  }

  add(0, _at(DateTime(due.year, due.month, due.day - 1), hour, minute), 'pre');
  add(1, _at(due, hour, minute), 'due');
  for (var i = 1; i <= overdueDays; i++) {
    add(1 + i, _at(DateTime(due.year, due.month, due.day + i), hour, minute), 'late');
  }
  return out;
}

/// Tingkat peringatan anggaran yang baru terlewati oleh pengeluaran baru:
/// 100 (anggaran habis/terlampaui), 80 (hampir habis), atau 0 (tidak ada).
/// Hanya melaporkan saat ambang BARU saja terlewati ([before] belum, [after] sudah).
int budgetAlertLevel({
  required double limit,
  required double before,
  required double after,
}) {
  if (limit <= 0) return 0;
  if (before < limit && after >= limit) return 100;
  if (before < limit * 0.8 && after >= limit * 0.8) return 80;
  return 0;
}
