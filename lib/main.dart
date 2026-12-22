import 'data/backup/auto_backup.dart';
import 'presentation/providers/finance_providers.dart';
import 'presentation/screens/onboarding_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'presentation/providers/database_provider.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/l10n/l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'presentation/providers/exchange_rate_provider.dart';
import 'presentation/providers/net_worth_providers.dart';
import 'presentation/providers/repository_providers.dart';
import 'presentation/providers/theme_provider.dart';
import 'presentation/screens/root_screen.dart';
import 'presentation/screens/security/app_lock_gate.dart';
import 'presentation/screens/splash_screen.dart';
import 'presentation/widgets/update_dialog.dart';
import 'presentation/widgets/window_chrome.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await L10n.load();
  // Desktop: jendela tanpa title bar bawaan (lihat WindowChrome).
  await setupDesktopWindow();
  runApp(const ProviderScope(child: LedgaApp()));
}

/// Widget akar aplikasi Ledga.
class LedgaApp extends ConsumerWidget {
  const LedgaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      locale: Locale(L10n.code, L10n.code == 'id' ? 'ID' : 'US'),
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('id', 'ID'),
        Locale('en', 'US'),
      ],
      // Kunci aplikasi menutupi seluruh Navigator (termasuk dialog/sheet).
      // WindowChrome di paling luar supaya tombol jendela tetap bisa dipakai
      // saat aplikasi terkunci.
      // Mengetuk area kosong di mana saja melepas fokus (menutup keyboard dan
      // kursor isian). Widget yang bisa diketuk tetap menang di arena gestur,
      // jadi tombol dan kolom isian tidak terganggu.
      builder: (context, child) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: WindowChrome(
          child: AppLockGate(child: child ?? const SizedBox.shrink()),
        ),
      ),
      home: const SplashGate(child: _AppInitializer(child: RootScreen())),
    );
  }
}

/// Memastikan data awal (kategori bawaan) sudah ada sebelum menampilkan
/// layar utama aplikasi.
class _AppInitializer extends ConsumerStatefulWidget {
  final Widget child;

  const _AppInitializer({required this.child});

  @override
  ConsumerState<_AppInitializer> createState() => _AppInitializerState();
}

class _AppInitializerState extends ConsumerState<_AppInitializer>
    with WidgetsBindingObserver {
  late final Future<void> _initFuture;
  Timer? _snapshotTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initFuture = _initialize();
    // Tawaran pembaruan: sekali tiap aplikasi dibuka, setelah data siap.
    _initFuture.then((_) {
      if (mounted && !_onboarding) checkForUpdate(context);
    });

    // Mencatat snapshot kekayaan bersih harian (untuk grafik tren). Hanya
    // dicatat saat semua data sudah selesai dimuat, dan ditunda sebentar
    // supaya perubahan beruntun tidak menulis berkali-kali.
    ref.listenManual(netWorthProvider, (previous, next) {
      if (!next.complete) return;
      _snapshotTimer?.cancel();
      _snapshotTimer = Timer(const Duration(seconds: 3), () {
        ref.read(netWorthRepositoryProvider).record(
              DateTime.now(),
              assets: next.assets,
              liabilities: next.debts,
            );
      });
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _snapshotTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Dicek lagi setiap kali aplikasi kembali dibuka dari background
    // (resume) -- bukan hanya sekali saat cold start -- supaya dividen
    // terjadwal yang tanggalnya tiba selagi aplikasi sedang di-background
    // tetap otomatis tercatat cair begitu pengguna kembali membuka aplikasi.
    if (state == AppLifecycleState.resumed) {
      _autoBackup();
      ref.read(dividendMaturityCheckerProvider).checkAndMarkMaturedDividends();
      ref
          .read(recurringRepositoryProvider)
          .runDue()
          .then((_) => ref.read(interestServiceProvider).creditDueInterest());
      // Jadwal pengingat disusun ulang setiap aplikasi dibuka, supaya
      // notifikasi susulan pajak terus bergulir ke depan.
      ref.read(reminderCoordinatorProvider).reschedule();
      // Kurs otomatis juga dicek ulang saat resume, konsisten dengan
      // dividen -- aman karena refreshIfStale tidak melakukan apa pun
      // jika mode manual atau cache masih segar.
      ref.read(exchangeRateProvider.notifier).refreshIfStale();
    }
  }

  bool _onboarding = false;

  Future<void> _autoBackup() async {
    try {
      final done = await AutoBackup.run(ref.read(backupRepositoryProvider));
      if (!done) return;
      await ref.read(reminderSettingsProvider).markBackupDone();
      ref.invalidate(reminderConfigProvider);
      await ref.read(reminderCoordinatorProvider).reschedule();
    } catch (e) {
      debugPrint('Backup otomatis gagal: $e');
    }
  }

  Future<void> _initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final db = ref.read(databaseProvider);
    _onboarding = !(prefs.getBool('onboarding_done') ?? false) &&
        (await db.select(db.accounts).get()).isEmpty;
    await ref.read(categoryRepositoryProvider).seedDefaultCategoriesIfEmpty();
    // Notifikasi pengingat: siapkan plugin lalu susun ulang jadwal dari data
    // terbaru. Tidak memblokir bila gagal (mis. platform belum mendukung).
    await ref.read(reminderCoordinatorProvider).init();
    ref.read(reminderCoordinatorProvider).reschedule();
    // Dividen terjadwal yang tanggalnya sudah tiba ditandai cair di sini,
    // setiap kali aplikasi dibuka (bukan lewat background job, karena
    // aplikasi ini 100% offline tanpa server).
    await ref.read(dividendMaturityCheckerProvider).checkAndMarkMaturedDividends();
    await ref.read(recurringRepositoryProvider).runDue();
    // Bunga dicatat setelah transaksi berulang, karena bunga dihitung dari
    // saldo harian yang sudah termasuk transaksi itu.
    await ref.read(interestServiceProvider).creditDueInterest();
    // Kurs USD->IDR otomatis di-refresh di sini jika mode otomatis aktif
    // dan cache sudah lebih dari 6 jam -- lihat ExchangeRateRepository.staleAfter.
    await ref.read(exchangeRateProvider.notifier).refreshIfStale();
    _autoBackup();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _initFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (_onboarding) {
          return OnboardingScreen(onDone: () async {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setBool('onboarding_done', true);
            if (mounted) setState(() => _onboarding = false);
          });
        }
        return widget.child;
      },
    );
  }
}
