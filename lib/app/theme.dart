import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';

/// Cores de marca do ZVault.
class AppColors {
  AppColors._();

  static const Color brand = Color(0xFF6366F1); // Índigo
  static const Color accent = Color(0xFFF97316); // Laranja para CTAs
  static const Color onAccent = Colors.white;

  // Superfícies do tema escuro, do fundo para os elementos elevados.
  static const Color darkBackground = Color(0xFF0B0B12);
  static const Color darkSurface = Color(0xFF13131D);
  static const Color darkSurfaceHigh = Color(0xFF1C1C29);
  static const Color darkSurfaceHighest = Color(0xFF262636);
  static const Color darkOutline = Color(0xFF2E2E42);
}

/// Temas claro e escuro. O escuro é o padrão do app.
class AppTheme {
  AppTheme._();

  static const String _displayFont = 'Poppins';
  static const String _bodyFont = 'Inter';

  static ThemeData get dark {
    final base = ColorScheme.fromSeed(
      seedColor: AppColors.brand,
      brightness: Brightness.dark,
    );
    final scheme = base.copyWith(
      primary: const Color(0xFF8B8FF7),
      onPrimary: const Color(0xFF0B0B12),
      tertiary: AppColors.accent,
      onTertiary: AppColors.onAccent,
      surface: AppColors.darkBackground,
      surfaceContainerLowest: AppColors.darkBackground,
      surfaceContainerLow: AppColors.darkSurface,
      surfaceContainer: AppColors.darkSurface,
      surfaceContainerHigh: AppColors.darkSurfaceHigh,
      surfaceContainerHighest: AppColors.darkSurfaceHighest,
      onSurface: const Color(0xFFF1F1F6),
      onSurfaceVariant: const Color(0xFFA9A9BE),
      outlineVariant: AppColors.darkOutline,
    );
    return _build(scheme);
  }

  static ThemeData get light {
    final base = ColorScheme.fromSeed(
      seedColor: AppColors.brand,
      brightness: Brightness.light,
    );
    final scheme = base.copyWith(
      tertiary: AppColors.accent,
      onTertiary: AppColors.onAccent,
      onSurfaceVariant: const Color(0xFF475569),
    );
    return _build(scheme);
  }

  static ThemeData _build(ColorScheme scheme) {
    final baseText = ThemeData(
      brightness: scheme.brightness,
      fontFamily: _bodyFont,
    ).textTheme;
    TextStyle? display(TextStyle? style, FontWeight weight) =>
        style?.copyWith(fontFamily: _displayFont, fontWeight: weight);

    final textTheme = baseText.copyWith(
      displaySmall: display(baseText.displaySmall, FontWeight.w700),
      headlineLarge: display(baseText.headlineLarge, FontWeight.w700),
      headlineMedium: display(baseText.headlineMedium, FontWeight.w700),
      headlineSmall: display(baseText.headlineSmall, FontWeight.w700),
      titleLarge: display(baseText.titleLarge, FontWeight.w600),
      titleMedium: display(baseText.titleMedium, FontWeight.w600),
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: _bodyFont,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      textTheme: textTheme,
      // Toolbar com fundo próprio e borda inferior, para se destacar do conteúdo.
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 2,
        backgroundColor: scheme.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        shadowColor: Colors.black,
        shape: Border(bottom: BorderSide(color: scheme.outlineVariant)),
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: scheme.onSurface,
          fontSize: 20,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainer,
        indicatorColor: scheme.primary.withAlpha(46),
        surfaceTintColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.onSurfaceVariant,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? scheme.onSurface
                : scheme.onSurfaceVariant,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant),
    );
  }
}

/// Permite arrastar carrosséis horizontais com o mouse no Flutter Web.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };
}
