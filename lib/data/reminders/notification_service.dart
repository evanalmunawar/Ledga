import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../core/utils/reminder_planner.dart';

/// Pembungkus plugin notifikasi lokal. Semua jadwal dibuat di perangkat
/// (tanpa server). Setiap kegagalan platform (mis. desktop yang belum
/// didukung) ditelan supaya tidak pernah menjatuhkan aplikasi.
class NotificationService {
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  void Function(String taxReminderId)? _onTaxDone;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  Future<void> init({required void Function(String taxReminderId) onTaxDone}) async {
    if (_ready) return;
    _onTaxDone = onTaxDone;
    try {
      await _plugin.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_notify'),
        ),
        onDidReceiveNotificationResponse: _onResponse,
      );
      _ready = true;

      // Tombol "Selesai" ditekan saat aplikasi tertutup: aplikasi dibuka
      // oleh notifikasi itu, dan responsnya diambil di sini.
      final launch = await _plugin.getNotificationAppLaunchDetails();
      final response = launch?.notificationResponse;
      if (launch != null && launch.didNotificationLaunchApp && response != null) {
        _onResponse(response);
      }
    } catch (_) {
      _ready = false;
    }
  }

  void _onResponse(NotificationResponse response) {
    final payload = response.payload;
    if (response.actionId == 'done' &&
        payload != null &&
        payload.startsWith('tax:')) {
      _onTaxDone?.call(payload.substring(4));
    }
  }

  /// Android 13+ butuh izin runtime; platform lain dianggap diizinkan.
  Future<bool> notificationsAllowed() async {
    try {
      final android = _android;
      if (android == null) return true;
      return await android.areNotificationsEnabled() ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestPermission() async {
    try {
      final android = _android;
      if (android == null) return true;
      return await android.requestNotificationsPermission() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Mengganti seluruh jadwal dengan [plans]. Waktu dikonversi sebagai
  /// instan absolut (UTC), jadi tidak perlu database zona waktu.
  Future<void> replaceAll(List<PlannedNotification> plans) async {
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
      for (final p in plans) {
        await _plugin.zonedSchedule(
          p.id,
          p.title,
          p.body,
          tz.TZDateTime.from(p.when, tz.UTC),
          _details(p),
          // "Inexact" cukup untuk pengingat dan tidak butuh izin alarm presisi.
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: p.payload,
        );
      }
    } catch (_) {
      // Abaikan: pengingat hanya fitur bantu.
    }
  }

  /// Menampilkan notifikasi sekarang juga (mis. peringatan anggaran).
  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    String channel = 'budget',
  }) async {
    if (!_ready) return;
    try {
      await _plugin.show(
        id,
        title,
        body,
        _details(PlannedNotification(
          id: id,
          when: DateTime.now(),
          title: title,
          body: body,
          payload: channel,
          channel: channel,
        )),
      );
    } catch (_) {}
  }

  static const _channels = <String, List<String>>{
    'tax': ['tax_reminder', 'Pengingat pajak', 'Pengingat jatuh tempo pajak dan kewajiban lain'],
    'backup': ['backup_reminder', 'Pengingat backup', 'Pengingat untuk membackup data Ledga'],
    'debt': ['debt_reminder', 'Pengingat cicilan & utang', 'Pengingat jatuh tempo cicilan, utang, dan piutang'],
    'budget': ['budget_alert', 'Peringatan anggaran', 'Peringatan saat pengeluaran mendekati atau melewati anggaran'],
  };

  NotificationDetails _details(PlannedNotification p) {
    final channel = _channels[p.channel] ?? _channels['backup']!;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channel[0],
        channel[1],
        channelDescription: channel[2],
        importance: Importance.high,
        priority: Priority.high,
        icon: 'ic_stat_notify',
        actions: p.canMarkDone
            ? const <AndroidNotificationAction>[
                AndroidNotificationAction(
                  'done',
                  'Selesai',
                  showsUserInterface: true,
                ),
              ]
            : null,
      ),
    );
  }
}
