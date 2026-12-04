import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'presentation/providers/repository_providers.dart';
import 'presentation/providers/theme_provider.dart';
import 'presentation/screens/root_screen.dart';

void main() {
  runApp(const ProviderScope(child: LedgaApp()));
}

/// Widget akar aplikasi Ledga.
class LedgaApp extends ConsumerWidget {
  const LedgaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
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
      home: const _AppInitializer(child: RootScreen()),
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

class _AppInitializerState extends ConsumerState<_AppInitializer> {
  late final Future<void> _initFuture;

  @override
  void initState() {
    super.initState();
    _initFuture = _initialize();
  }

  Future<void> _initialize() async {
    await ref.read(categoryRepositoryProvider).seedDefaultCategoriesIfEmpty();
    // Dividen terjadwal yang tanggalnya sudah tiba ditandai cair di sini,
    // setiap kali aplikasi dibuka (bukan lewat background job, karena
    // aplikasi ini 100% offline tanpa server).
    await ref.read(dividendMaturityCheckerProvider).checkAndMarkMaturedDividends();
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
        return widget.child;
      },
    );
  }
}
