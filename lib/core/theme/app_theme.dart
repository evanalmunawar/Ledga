import 'package:flutter/material.dart';

import 'page_transitions.dart';

/// Palet warna inti Ledga: teal laut sebagai identitas, kuning mentega dan
/// jeruk sebagai aksen. Ungu hanya dipakai secuil (ubin lilac).
///
/// Konstanta di sini adalah nada tengah yang cukup terbaca di tema terang
/// maupun gelap. Untuk warna yang menyesuaikan tema, pakai
/// `context.ledga` (lihat [LedgaColors]).
class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF0A7F78);
  static const Color primaryLight = Color(0xFF4FE0CF);

  static const Color income = Color(0xFF0F9488);
  static const Color expense = Color(0xFFE5573C);

  static const Color lightBackground = Color(0xFFF2F5F1);
  static const Color lightSurface = Color(0xFFFFFFFF);

  static const Color darkBackground = Color(0xFF0C1F21);
  static const Color darkSurface = Color(0xFF153235);

  static const Color ink = Color(0xFF10282B);
  static const Color sun = Color(0xFFFFD84D);
  static const Color tangerine = Color(0xFFFF8A3D);
}

/// Warna tambahan Ledga yang berganti sesuai tema terang/gelap.
@immutable
class LedgaColors extends ThemeExtension<LedgaColors> {
  final Color income;
  final Color incomeSoft;
  final Color expense;
  final Color expenseSoft;
  final Color sun;
  final Color sunSoft;
  final Color onSunSoft;
  final Color tangerine;
  final Color lilac;
  final Color lilacSoft;
  final Color hero;
  final Color stub;
  final Color nav;
  final Color navMuted;

  const LedgaColors({
    required this.income,
    required this.incomeSoft,
    required this.expense,
    required this.expenseSoft,
    required this.sun,
    required this.sunSoft,
    required this.onSunSoft,
    required this.tangerine,
    required this.lilac,
    required this.lilacSoft,
    required this.hero,
    required this.stub,
    required this.nav,
    required this.navMuted,
  });

  static const light = LedgaColors(
    income: Color(0xFF07716B),
    incomeSoft: Color(0xFFD2F1EC),
    expense: Color(0xFFB83A22),
    expenseSoft: Color(0xFFFFE3DC),
    sun: Color(0xFFFFD84D),
    sunSoft: Color(0xFFFFF0B3),
    onSunSoft: Color(0xFF6B5200),
    tangerine: Color(0xFFFF8A3D),
    lilac: Color(0xFF4B3BE0),
    lilacSoft: Color(0xFFE6E0FF),
    hero: Color(0xFF0A7F78),
    stub: Color(0xFF08615C),
    nav: Color(0xFF10282B),
    navMuted: Color(0xFF9DB8B6),
  );

  static const dark = LedgaColors(
    income: Color(0xFF4FE0CF),
    incomeSoft: Color(0xFF0F3F3C),
    expense: Color(0xFFFF9A86),
    expenseSoft: Color(0xFF4A2A24),
    sun: Color(0xFFFFD84D),
    sunSoft: Color(0xFF4A4017),
    onSunSoft: Color(0xFFFFD84D),
    tangerine: Color(0xFFFF8A3D),
    lilac: Color(0xFFC5B8FF),
    lilacSoft: Color(0xFF2E2A55),
    hero: Color(0xFF0B6F69),
    stub: Color(0xFF084F4A),
    nav: Color(0xFF1B3E42),
    navMuted: Color(0xFF9DB8B6),
  );

  @override
  LedgaColors copyWith({
    Color? income,
    Color? incomeSoft,
    Color? expense,
    Color? expenseSoft,
    Color? sun,
    Color? sunSoft,
    Color? onSunSoft,
    Color? tangerine,
    Color? lilac,
    Color? lilacSoft,
    Color? hero,
    Color? stub,
    Color? nav,
    Color? navMuted,
  }) {
    return LedgaColors(
      income: income ?? this.income,
      incomeSoft: incomeSoft ?? this.incomeSoft,
      expense: expense ?? this.expense,
      expenseSoft: expenseSoft ?? this.expenseSoft,
      sun: sun ?? this.sun,
      sunSoft: sunSoft ?? this.sunSoft,
      onSunSoft: onSunSoft ?? this.onSunSoft,
      tangerine: tangerine ?? this.tangerine,
      lilac: lilac ?? this.lilac,
      lilacSoft: lilacSoft ?? this.lilacSoft,
      hero: hero ?? this.hero,
      stub: stub ?? this.stub,
      nav: nav ?? this.nav,
      navMuted: navMuted ?? this.navMuted,
    );
  }

  @override
  LedgaColors lerp(ThemeExtension<LedgaColors>? other, double t) {
    if (other is! LedgaColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return LedgaColors(
      income: l(income, other.income),
      incomeSoft: l(incomeSoft, other.incomeSoft),
      expense: l(expense, other.expense),
      expenseSoft: l(expenseSoft, other.expenseSoft),
      sun: l(sun, other.sun),
      sunSoft: l(sunSoft, other.sunSoft),
      onSunSoft: l(onSunSoft, other.onSunSoft),
      tangerine: l(tangerine, other.tangerine),
      lilac: l(lilac, other.lilac),
      lilacSoft: l(lilacSoft, other.lilacSoft),
      hero: l(hero, other.hero),
      stub: l(stub, other.stub),
      nav: l(nav, other.nav),
      navMuted: l(navMuted, other.navMuted),
    );
  }
}

extension LedgaColorsContext on BuildContext {
  /// Warna tambahan Ledga untuk tema yang sedang aktif.
  LedgaColors get ledga =>
      Theme.of(this).extension<LedgaColors>() ?? LedgaColors.light;

  // Warna aksen versi gelap lebih terang, jadi teks tombolnya memakai tinta.
  Color get _onAccent =>
      Theme.of(this).brightness == Brightness.dark ? AppColors.ink : Colors.white;

  /// Tombol isi berwarna koral untuk aksi berisiko (hapus, timpa, jual).
  ButtonStyle get dangerButtonStyle => FilledButton.styleFrom(
      backgroundColor: ledga.expense, foregroundColor: _onAccent);

  /// Tombol isi berwarna teal untuk aksi pemasukan/penambahan.
  ButtonStyle get positiveButtonStyle => FilledButton.styleFrom(
      backgroundColor: ledga.income, foregroundColor: _onAccent);
}

/// Definisi tema terang dan gelap untuk seluruh aplikasi.
class AppTheme {
  AppTheme._();

  static const String _body = 'PlusJakartaSans';
  static const String _display = 'BricolageGrotesque';

  static const ColorScheme _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF0A7F78),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFD2F1EC),
    onPrimaryContainer: Color(0xFF04403D),
    secondary: Color(0xFF6B5200),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFFFF0B3),
    onSecondaryContainer: Color(0xFF4A3800),
    tertiary: Color(0xFFA84400),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFFFDDC6),
    onTertiaryContainer: Color(0xFF5A2300),
    error: Color(0xFFB83A22),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFFE3DC),
    onErrorContainer: Color(0xFF5C1608),
    surface: Color(0xFFF2F5F1),
    onSurface: Color(0xFF10282B),
    onSurfaceVariant: Color(0xFF51666A),
    outline: Color(0xFF8A9C9E),
    outlineVariant: Color(0xFFD5DFDA),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: Color(0xFF10282B),
    onInverseSurface: Color(0xFFF2F5F1),
    inversePrimary: Color(0xFF4FE0CF),
    surfaceTint: Colors.transparent,
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFF8FAF7),
    surfaceContainer: Color(0xFFFFFFFF),
    surfaceContainerHigh: Color(0xFFFFFFFF),
    surfaceContainerHighest: Color(0xFFE4EBE6),
  );

  static const ColorScheme _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF4FE0CF),
    onPrimary: Color(0xFF003733),
    primaryContainer: Color(0xFF0B6F69),
    onPrimaryContainer: Color(0xFFC9F7F0),
    secondary: Color(0xFFFFD84D),
    onSecondary: Color(0xFF3B2F00),
    secondaryContainer: Color(0xFF4A4017),
    onSecondaryContainer: Color(0xFFFFE9A0),
    tertiary: Color(0xFFFFB27A),
    onTertiary: Color(0xFF4A2000),
    tertiaryContainer: Color(0xFF6B3300),
    onTertiaryContainer: Color(0xFFFFDDC6),
    error: Color(0xFFFF9A86),
    onError: Color(0xFF4A1209),
    errorContainer: Color(0xFF4A2A24),
    onErrorContainer: Color(0xFFFFD9D2),
    surface: Color(0xFF0C1F21),
    onSurface: Color(0xFFEAF4F2),
    onSurfaceVariant: Color(0xFF9DB8B6),
    outline: Color(0xFF6F8D8B),
    outlineVariant: Color(0xFF2B4A4D),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: Color(0xFFEAF4F2),
    onInverseSurface: Color(0xFF10282B),
    inversePrimary: Color(0xFF0A7F78),
    surfaceTint: Colors.transparent,
    surfaceContainerLowest: Color(0xFF091719),
    surfaceContainerLow: Color(0xFF112A2D),
    surfaceContainer: Color(0xFF153235),
    surfaceContainerHigh: Color(0xFF1B3E42),
    surfaceContainerHighest: Color(0xFF234A4F),
  );

  static ThemeData get light => _build(_lightScheme, LedgaColors.light);
  static ThemeData get dark => _build(_darkScheme, LedgaColors.dark);

  static TextTheme _textTheme(TextTheme base, ColorScheme s) {
    TextStyle? d(TextStyle? t, FontWeight w, double spacing) => t?.copyWith(
          fontFamily: _display,
          fontWeight: w,
          letterSpacing: spacing,
        );
    final body = base.apply(
      fontFamily: _body,
      bodyColor: s.onSurface,
      displayColor: s.onSurface,
    );
    return body.copyWith(
      displayLarge: d(body.displayLarge, FontWeight.w800, -2),
      displayMedium: d(body.displayMedium, FontWeight.w800, -1.5),
      displaySmall: d(body.displaySmall, FontWeight.w800, -1),
      headlineLarge: d(body.headlineLarge, FontWeight.w800, -0.5),
      headlineMedium: d(body.headlineMedium, FontWeight.w800, -0.5),
      headlineSmall: d(body.headlineSmall, FontWeight.w800, -0.25),
      titleLarge: d(body.titleLarge, FontWeight.w800, -0.25),
      titleMedium: body.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      titleSmall: body.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      labelLarge: body.labelLarge?.copyWith(fontWeight: FontWeight.w700),
    );
  }

  static UnderlineInputBorder _fieldBorder({Color? color, double width = 0}) =>
      UnderlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: color == null
            ? BorderSide.none
            : BorderSide(color: color, width: width),
      );

  static ThemeData _build(ColorScheme s, LedgaColors ext) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: s.brightness,
      colorScheme: s,
    );
    final text = _textTheme(base.textTheme, s);
    final stadium = const StadiumBorder();

    return base.copyWith(
      pageTransitionsTheme: ledgaPageTransitions,
      // Sorotan dan percikan yang lembut dan bernuansa teal, bukan abu-abu kaku.
      splashFactory: InkRipple.splashFactory,
      hoverColor: s.primary.withOpacity(0.07),
      highlightColor: s.primary.withOpacity(0.08),
      splashColor: s.primary.withOpacity(0.12),
      focusColor: s.primary.withOpacity(0.10),
      scaffoldBackgroundColor: s.surface,
      canvasColor: s.surface,
      textTheme: text,
      primaryTextTheme: text,
      extensions: <ThemeExtension<dynamic>>[ext],
      appBarTheme: AppBarTheme(
        backgroundColor: s.surface,
        foregroundColor: s.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(fontSize: 24),
      ),
      // Sejak Flutter 3.27 ("component theme normalization"), tipe field
      // ThemeData.cardTheme adalah CardThemeData (bukan lagi CardTheme,
      // yang sekarang murni nama widget/builder).
      cardTheme: CardThemeData(
        color: s.surfaceContainer,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: stadium,
          minimumSize: const Size(64, 52),
          textStyle: text.labelLarge,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          shape: stadium,
          elevation: 0,
          minimumSize: const Size(64, 52),
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: stadium,
          minimumSize: const Size(64, 52),
          side: BorderSide(color: s.outlineVariant, width: 1.5),
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: stadium, textStyle: text.labelLarge),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: ext.tangerine,
        foregroundColor: AppColors.ink,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
      // Kolom isian "terisi" dengan label melayang DI DALAM kotak (bukan di
      // garis tepi), supaya label tidak menimpa isi. UnderlineInputBorder
      // dipakai hanya demi posisi label; garisnya dimatikan dan sudutnya
      // dibulatkan.
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: s.surfaceContainerHighest,
        hoverColor: Color.alphaBlend(
            s.primary.withOpacity(0.06), s.surfaceContainerHighest),
        focusColor: Color.alphaBlend(
            s.primary.withOpacity(0.10), s.surfaceContainerHighest),
        contentPadding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
        labelStyle: TextStyle(color: s.onSurfaceVariant),
        floatingLabelStyle:
            TextStyle(color: s.primary, fontWeight: FontWeight.w700),
        helperStyle: TextStyle(color: s.onSurfaceVariant, fontSize: 12),
        border: _fieldBorder(),
        enabledBorder: _fieldBorder(),
        disabledBorder: _fieldBorder(),
        focusedBorder: _fieldBorder(),
        errorBorder: _fieldBorder(color: s.error, width: 2),
        focusedErrorBorder: _fieldBorder(color: s.error, width: 2),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide.none,
        backgroundColor: s.surfaceContainerHighest,
        selectedColor: s.primaryContainer,
        labelStyle: text.labelLarge,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: s.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: s.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: s.inverseSurface,
        contentTextStyle:
            text.bodyMedium?.copyWith(color: s.onInverseSurface),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        linearTrackColor: s.surfaceContainerHighest,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: s.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: s.primaryContainer,
          selectedForegroundColor: s.onPrimaryContainer,
          side: BorderSide(color: s.outlineVariant),
          shape: const StadiumBorder(),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: BoxDecoration(
          color: s.primaryContainer,
          borderRadius: BorderRadius.circular(22),
        ),
        dividerColor: Colors.transparent,
        labelColor: s.onPrimaryContainer,
        unselectedLabelColor: s.onSurfaceVariant,
        labelStyle: text.labelLarge,
        unselectedLabelStyle: text.labelLarge,
        splashBorderRadius: BorderRadius.circular(22),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      ),
      dividerTheme: DividerThemeData(
        color: s.outlineVariant,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
