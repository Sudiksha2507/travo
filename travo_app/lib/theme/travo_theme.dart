import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class TravoColors {
  static const Color primaryIndigo = Color(0xFF4F46E5);
  static const Color primaryIndigoLight = Color(0xFF818CF8);
  static const Color deepInk = Color(0xFF1E1B4B);
  static const Color accentCoral = Color(0xFFFB7185);
  static const Color softBackground = Color(0xFFF5F3FF);
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color mutedText = Color(0xFF5E5C85);

  static const Color darkBackground = Color(0xFF0F0D2B);
  static const Color darkSurface = Color(0xFF1B1847);
  static const Color darkSurfaceAlt = Color(0xFF25215B);
  static const Color darkMutedText = Color(0xFFB4B0D8);

  // Status chip colors only
  static const Color success = Color(0xFF16A34A);
  static const Color warning = Color(0xFFF59E0B);
}

class TravoTheme {
  static ThemeData build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final bg = isDark ? TravoColors.darkBackground : TravoColors.softBackground;
    final surface = isDark ? TravoColors.darkSurface : TravoColors.surfaceWhite;
    final ink = isDark ? Colors.white : TravoColors.deepInk;
    final muted = isDark ? TravoColors.darkMutedText : TravoColors.mutedText;
    final surfaceVariant =
        isDark ? TravoColors.darkSurfaceAlt : const Color(0xFFEDE9FE);

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: TravoColors.primaryIndigo,
      onPrimary: Colors.white,
      primaryContainer:
          isDark ? const Color(0xFF312E81) : const Color(0xFFE0E7FF),
      onPrimaryContainer: isDark ? Colors.white : TravoColors.deepInk,
      secondary: TravoColors.accentCoral,
      onSecondary: isDark ? TravoColors.deepInk : Colors.white,
      secondaryContainer:
          isDark ? const Color(0xFF4C1D35) : const Color(0xFFFFE4E6),
      onSecondaryContainer: isDark ? const Color(0xFFFFE4E6) : TravoColors.deepInk,
      tertiary: TravoColors.primaryIndigoLight,
      onTertiary: TravoColors.deepInk,
      tertiaryContainer:
          isDark ? const Color(0xFF2E296B) : const Color(0xFFEDE9FE),
      onTertiaryContainer: ink,
      error: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626),
      onError: isDark ? TravoColors.deepInk : Colors.white,
      errorContainer:
          isDark ? const Color(0xFF5B1A26) : const Color(0xFFFEE2E2),
      onErrorContainer: isDark ? const Color(0xFFFEE2E2) : const Color(0xFF7F1D1D),
      surface: surface,
      onSurface: ink,
      surfaceContainerLowest: surface,
      surfaceContainerLow:
          isDark ? const Color(0xFF151238) : const Color(0xFFFAF8FF),
      surfaceContainer: surface,
      surfaceContainerHigh: surfaceVariant,
      surfaceContainerHighest:
          isDark ? const Color(0xFF2E2969) : const Color(0xFFE5E1FC),
      onSurfaceVariant: muted,
      outline: isDark ? const Color(0xFF4A458A) : const Color(0xFFC7C2E8),
      outlineVariant:
          isDark ? const Color(0xFF35306B) : const Color(0xFFDDD8F8),
      shadow: TravoColors.deepInk.withValues(alpha: isDark ? 0.45 : 0.10),
    );

    final baseTheme = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: bg,
    );

    final jakarta = GoogleFonts.plusJakartaSansTextTheme(baseTheme.textTheme);
    final textTheme = jakarta.copyWith(
      headlineMedium: jakarta.headlineMedium?.copyWith(
        color: ink,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
      ),
      headlineSmall: jakarta.headlineSmall?.copyWith(
        color: ink,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
      ),
      titleLarge: jakarta.titleLarge?.copyWith(
        color: ink,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: jakarta.titleMedium?.copyWith(
        color: ink,
        fontWeight: FontWeight.w700,
        fontSize: 18,
      ),
      titleSmall: jakarta.titleSmall?.copyWith(
        color: ink,
        fontWeight: FontWeight.w700,
        fontSize: 16,
      ),
      bodyLarge: jakarta.bodyLarge?.copyWith(
        color: ink,
        fontSize: 17,
        height: 1.45,
      ),
      bodyMedium: jakarta.bodyMedium?.copyWith(
        color: ink,
        fontSize: 16,
        height: 1.45,
      ),
      bodySmall: jakarta.bodySmall?.copyWith(
        color: muted,
        fontSize: 14,
        height: 1.4,
      ),
      labelLarge: jakarta.labelLarge?.copyWith(
        color: ink,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
    );

    final rounded16 = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );

    return baseTheme.copyWith(
      textTheme: textTheme,
      splashFactory: InkRipple.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 2,
        shadowColor: colorScheme.shadow,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: ink,
          fontWeight: FontWeight.w800,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 2,
        shadowColor: colorScheme.shadow,
        surfaceTintColor: Colors.transparent,
        shape: rounded16,
        margin: EdgeInsets.zero,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: rounded16,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: rounded16,
          side: BorderSide(color: colorScheme.outline),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: rounded16,
          textStyle: textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark
            ? TravoColors.darkSurfaceAlt.withValues(alpha: 0.55)
            : const Color(0xFFFAF9FF),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(
            color: TravoColors.primaryIndigo,
            width: 2,
          ),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        elevation: 4,
        shadowColor: colorScheme.shadow,
        indicatorColor: colorScheme.primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelMedium?.copyWith(
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? TravoColors.primaryIndigo : muted,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: surface,
        indicatorColor: colorScheme.primaryContainer,
        selectedIconTheme: IconThemeData(
          color: isDark ? TravoColors.primaryIndigoLight : TravoColors.primaryIndigo,
        ),
        unselectedIconTheme: IconThemeData(color: muted),
        selectedLabelTextStyle: textTheme.labelLarge?.copyWith(
          color: isDark ? TravoColors.primaryIndigoLight : TravoColors.primaryIndigo,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelTextStyle: textTheme.labelMedium?.copyWith(color: muted),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: rounded16,
        backgroundColor: TravoColors.deepInk,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: Colors.white),
      ),
    );
  }
}
