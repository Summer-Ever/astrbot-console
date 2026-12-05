import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const kBrandCyan = Color(0xFF38BDF8);
const kBrandIndigo = Color(0xFF818CF8);
const kBrandPurple = Color(0xFFC084FC);

class AppTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF4F7DFF),
      brightness: brightness,
    ).copyWith(
      primary: isDark ? const Color(0xFF7FA8FF) : const Color(0xFF3B6FE0),
      onPrimary: isDark ? const Color(0xFF081226) : Colors.white,
      primaryContainer: isDark ? const Color(0xFF1E3A6E) : const Color(0xFFDCE8FF),
      onPrimaryContainer:
          isDark ? const Color(0xFFD9E6FF) : const Color(0xFF0B2A66),
      secondary: isDark ? kBrandCyan : const Color(0xFF0284C7),
      onSecondary: isDark ? const Color(0xFF04121F) : Colors.white,
      surface: isDark ? const Color(0xFF0B1020) : const Color(0xFFF7F9FF),
      onSurface: isDark ? const Color(0xFFE8EDF9) : const Color(0xFF0F172A),
      onSurfaceVariant:
          isDark ? const Color(0xFF9AA7C7) : const Color(0xFF5B6B8C),
      surfaceContainerLowest:
          isDark ? const Color(0xFF070B16) : const Color(0xFFFFFFFF),
      surfaceContainerLow:
          isDark ? const Color(0xFF101830) : const Color(0xFFFFFFFF),
      surfaceContainer:
          isDark ? const Color(0xFF141D38) : const Color(0xFFEFF3FC),
      surfaceContainerHigh:
          isDark ? const Color(0xFF1A2444) : const Color(0xFFE7ECF9),
      surfaceContainerHighest:
          isDark ? const Color(0xFF202C50) : const Color(0xFFDFE6F5),
      outline: isDark ? const Color(0xFF5A6785) : const Color(0xFF8896B5),
      outlineVariant:
          isDark ? const Color(0xFF26314F) : const Color(0xFFDDE5F4),
      error: isDark ? const Color(0xFFFF7A8A) : const Color(0xFFD92D45),
    );

    final radius16 = BorderRadius.circular(16);
    const noSide = BorderSide.none;

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle:
            isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        titleTextStyle: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
          color: scheme.onSurface,
        ),
        iconTheme: IconThemeData(color: scheme.onSurface),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? scheme.surfaceContainer : Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: OutlineInputBorder(borderRadius: radius16, borderSide: noSide),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius16,
          borderSide: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: isDark ? 0.55 : 1),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius16,
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
        hintStyle: TextStyle(
          color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
          fontSize: 14,
        ),
        labelStyle: TextStyle(color: scheme.onSurfaceVariant),
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: radius16),
          textStyle: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor:
            isDark ? scheme.surfaceContainerHigh : const Color(0xFF1B2436),
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        showDragHandle: true,
        dragHandleColor: scheme.outlineVariant,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.white
              : scheme.outline,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.surfaceContainerHighest,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: 0.5),
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: scheme.primary,
        selectionColor: scheme.primary.withValues(alpha: 0.25),
        selectionHandleColor: scheme.primary,
      ),
    );
  }
}
