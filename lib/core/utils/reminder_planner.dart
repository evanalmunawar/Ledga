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
