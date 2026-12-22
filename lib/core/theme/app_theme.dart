import 'package:flutter/material.dart';

/// Paleta: azul-noite, marfim e um dourado discreto. O dourado marca só o
/// que é ação ou referência bíblica.
class AppColors {
  static const night = Color(0xFF0B1118);
  static const surface = Color(0xFF131C27);
  static const surfaceHigh = Color(0xFF1C2735);
  static const line = Color(0xFF263241);
  static const ink = Color(0xFFF3F0E9);
  static const muted = Color(0xFF9DA9B8);
  static const gold = Color(0xFFE2BB6B);
  static const onGold = Color(0xFF1B160A);
}

class AppTheme {
  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: AppColors.gold,
      onPrimary: AppColors.onGold,
      secondary: AppColors.gold,
      onSecondary: AppColors.onGold,
      secondaryContainer: Color(0xFF3A3220),
      onSecondaryContainer: AppColors.gold,
      surface: AppColors.surface,
      onSurface: AppColors.ink,
      onSurfaceVariant: AppColors.muted,
      surfaceContainerLow: AppColors.surface,
      surfaceContainerHigh: AppColors.surfaceHigh,
      surfaceContainerHighest: AppColors.surfaceHigh,
      outline: Color(0xFF465468),
      outlineVariant: AppColors.line,
      error: Color(0xFFF2A79B),
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: 'Manrope',
      scaffoldBackgroundColor: AppColors.night,
    );
    RoundedRectangleBorder rounded(double r) =>
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));
    const label = TextStyle(
        fontFamily: 'Manrope', fontSize: 16, fontWeight: FontWeight.w700);

    return base.copyWith(
      dividerColor: AppColors.line,
      hintColor: AppColors.muted,
      dividerTheme:
          const DividerThemeData(color: AppColors.line, thickness: 1, space: 1),
      textTheme: base.textTheme.copyWith(
        displayLarge: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 24,
            height: 1.5,
            fontWeight: FontWeight.w500,
            letterSpacing: -.2,
            color: AppColors.ink),
        headlineSmall: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 26,
            height: 1.25,
            fontWeight: FontWeight.w700,
            letterSpacing: -.5,
            color: AppColors.ink),
        bodyLarge: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 17,
            height: 1.5,
            color: AppColors.ink),
        bodyMedium: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 15,
            height: 1.5,
            color: AppColors.ink),
        bodySmall: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 13,
            height: 1.45,
            color: AppColors.muted),
        labelLarge: label,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.night,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.ink,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -.3,
            color: AppColors.ink),
      ),
      cardTheme: CardTheme(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.line),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: AppColors.muted,
        titleTextStyle: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.ink),
        subtitleTextStyle: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 13.5,
            height: 1.4,
            color: AppColors.muted),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surface,
        selectedColor: const Color(0xFF3A3220),
        side: const BorderSide(color: AppColors.line),
        shape: rounded(12),
        labelStyle: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.ink),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: Color(0xFF465468),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.surfaceHigh,
        contentTextStyle: const TextStyle(
            fontFamily: 'Manrope', fontSize: 14.5, color: AppColors.ink),
        shape: rounded(14),
      ),
      tabBarTheme: const TabBarTheme(
        labelColor: AppColors.ink,
        unselectedLabelColor: AppColors.muted,
        indicatorColor: AppColors.gold,
        dividerColor: AppColors.line,
        labelStyle: TextStyle(
            fontFamily: 'Manrope', fontSize: 15, fontWeight: FontWeight.w700),
        unselectedLabelStyle: TextStyle(
            fontFamily: 'Manrope', fontSize: 15, fontWeight: FontWeight.w600),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        elevation: 0,
        backgroundColor: AppColors.night,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            size: 25,
            color: states.contains(WidgetState.selected)
                ? AppColors.gold
                : AppColors.muted)),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
            fontFamily: 'Manrope',
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: states.contains(WidgetState.selected)
                ? AppColors.gold
                : AppColors.muted)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.gold,
          foregroundColor: AppColors.onGold,
          minimumSize: const Size(0, 50),
          shape: rounded(14),
          textStyle: label,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.ink,
          side: const BorderSide(color: Color(0xFF38465A)),
          minimumSize: const Size(0, 48),
          shape: rounded(14),
          textStyle: label.copyWith(fontSize: 15),
        ),
      ),
    );
  }

  /// Cores de fundo/texto de cada tema VISUAL DO WIDGET (seção 20 — isto é
  /// diferente do tema claro/escuro do app; é a paleta que o usuário escolhe
  /// para o widget da tela inicial).
  static (Color bg, Color fg) widgetThemeColors(String widgetThemeName) {
    switch (widgetThemeName) {
      case 'transparente':
        return (Colors.transparent, const Color(0xFFFFFFFF));
      case 'escuro':
        return (const Color(0xFF1B1D22), const Color(0xFFF3EFE4));
      case 'papel':
        return (const Color(0xFFEDE3CC), const Color(0xFF3A3120));
      case 'gradiente':
        return (const Color(0xFF3A2E55), const Color(0xFFFBF3E7));
      case 'elegante':
        return (const Color(0xFF12141A), const Color(0xFFD9A857));
      case 'ceu':
        return (const Color(0xFF2B3A55), const Color(0xFFFBFAF6));
      case 'claro':
      default:
        return (const Color(0xFFF7F4EC), const Color(0xFF20242B));
    }
  }
}
