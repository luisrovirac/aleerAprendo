import 'package:flutter/material.dart';

/// Paleta semántica (clara y oscura), la misma que usa SaxChess: neutros
/// puros, bordes finos y un acento índigo. Se lee con `context.colors`.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.bg,
    required this.surface,
    required this.surfaceElevated,
    required this.input,
    required this.border,
    required this.borderStrong,
    required this.borderHover,
    required this.text,
    required this.textSecondary,
    required this.textMuted,
    required this.primary,
    required this.onPrimary,
    required this.primarySoft,
    required this.violet,
    required this.info,
    required this.success,
    required this.warning,
    required this.error,
  });

  /// Fondo de la página.
  final Color bg;

  /// Tarjetas, paneles y diálogos.
  final Color surface;

  /// Hover, elemento activo del menú y superficies sobre una tarjeta.
  final Color surfaceElevated;

  /// Relleno de los campos de texto.
  final Color input;

  /// Bordes finos y separadores.
  final Color border;
  final Color borderStrong;
  final Color borderHover;

  /// Texto principal, secundario y apagado.
  final Color text;
  final Color textSecondary;
  final Color textMuted;

  /// Acento índigo y su texto encima.
  final Color primary;
  final Color onPrimary;

  /// Fondo suave del acento (etiquetas, ítem activo, iconos teñidos).
  final Color primarySoft;

  /// Destacados ("Pro", insignias).
  final Color violet;

  /// Estados.
  final Color info;
  final Color success;
  final Color warning;
  final Color error;

  static const dark = AppColors(
    bg: Color(0xFF000000),
    surface: Color(0xFF0A0A0A),
    surfaceElevated: Color(0xFF111111),
    input: Color(0xFF0D0D0D),
    border: Color(0xFF1F1F1F),
    borderStrong: Color(0xFF2A2A2A),
    borderHover: Color(0xFF333333),
    text: Color(0xFFEDEDED),
    textSecondary: Color(0xFFA1A1A1),
    textMuted: Color(0xFF666666),
    primary: Color(0xFF5F63F2),
    onPrimary: Color(0xFFFFFFFF),
    primarySoft: Color(0x1F5F63F2),
    violet: Color(0xFFA78BFA),
    info: Color(0xFF3B82F6),
    success: Color(0xFF4CC38A),
    warning: Color(0xFFFFB224),
    error: Color(0xFFFF6369),
  );

  static const light = AppColors(
    bg: Color(0xFFFFFFFF),
    surface: Color(0xFFFAFAFA),
    surfaceElevated: Color(0xFFF0F0F0),
    input: Color(0xFFF5F5F5),
    border: Color(0xFFE4E4E4),
    borderStrong: Color(0xFFD4D4D4),
    borderHover: Color(0xFFCCCCCC),
    text: Color(0xFF171717),
    textSecondary: Color(0xFF5A5A5A),
    textMuted: Color(0xFF999999),
    primary: Color(0xFF4F46E5),
    onPrimary: Color(0xFFFFFFFF),
    primarySoft: Color(0x144F46E5),
    violet: Color(0xFF7C3AED),
    info: Color(0xFF2563EB),
    success: Color(0xFF30A46C),
    warning: Color(0xFFF5A623),
    error: Color(0xFFE5484D),
  );

  @override
  AppColors copyWith({
    Color? bg,
    Color? surface,
    Color? surfaceElevated,
    Color? input,
    Color? border,
    Color? borderStrong,
    Color? borderHover,
    Color? text,
    Color? textSecondary,
    Color? textMuted,
    Color? primary,
    Color? onPrimary,
    Color? primarySoft,
    Color? violet,
    Color? info,
    Color? success,
    Color? warning,
    Color? error,
  }) {
    return AppColors(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      input: input ?? this.input,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      borderHover: borderHover ?? this.borderHover,
      text: text ?? this.text,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      primarySoft: primarySoft ?? this.primarySoft,
      violet: violet ?? this.violet,
      info: info ?? this.info,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      error: error ?? this.error,
    );
  }

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      bg: l(bg, other.bg),
      surface: l(surface, other.surface),
      surfaceElevated: l(surfaceElevated, other.surfaceElevated),
      input: l(input, other.input),
      border: l(border, other.border),
      borderStrong: l(borderStrong, other.borderStrong),
      borderHover: l(borderHover, other.borderHover),
      text: l(text, other.text),
      textSecondary: l(textSecondary, other.textSecondary),
      textMuted: l(textMuted, other.textMuted),
      primary: l(primary, other.primary),
      onPrimary: l(onPrimary, other.onPrimary),
      primarySoft: l(primarySoft, other.primarySoft),
      violet: l(violet, other.violet),
      info: l(info, other.info),
      success: l(success, other.success),
      warning: l(warning, other.warning),
      error: l(error, other.error),
    );
  }
}

/// `context.colors.text`, `context.colors.primary`…
///
/// Si el tema no trae la extensión (p. ej. un test que monta un
/// `MaterialApp` sin [AppTheme]), usa la paleta según el brillo del tema.
extension AppColorsContext on BuildContext {
  AppColors get colors {
    final theme = Theme.of(this);
    return theme.extension<AppColors>() ??
        (theme.brightness == Brightness.dark
            ? AppColors.dark
            : AppColors.light);
  }
}
