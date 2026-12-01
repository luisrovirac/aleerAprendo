import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Radios del sistema de diseño (vuesax: cards 12, controles 8, inputs 6).
abstract final class AppRadius {
  static const double card = 12;
  static const double control = 8;
  static const double input = 6;
  static const double pill = 999;
}

/// Duración y curva de las micro-interacciones (hover, foco).
abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 150);
  static const Curve curve = Curves.easeOut;
}

/// Temas claro y oscuro de la app. Los neutros son puros (sin tinte), por
/// eso el [ColorScheme] se arma a mano en vez de con `fromSeed`.
abstract final class AppTheme {
  static const fontFamily = 'Outfit';

  static ThemeData light() => _build(AppColors.light, Brightness.light);
  static ThemeData dark() => _build(AppColors.dark, Brightness.dark);

  static final _games = <int, ThemeData>{};

  /// Tema de los juegos: siempre claro (van sobre un fondo pastel) y con el
  /// color del tema del niño como acento.
  static ThemeData game(int accent) => _games.putIfAbsent(
    accent,
    () => _build(
      AppColors.light.copyWith(
        primary: Color(accent),
        primarySoft: Color(accent).withValues(alpha: 0.12),
      ),
      Brightness.light,
    ),
  );

  static ThemeData _build(AppColors c, Brightness brightness) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: c.primary,
      onPrimary: c.onPrimary,
      primaryContainer: c.primarySoft,
      onPrimaryContainer: c.primary,
      secondary: c.primary,
      onSecondary: c.onPrimary,
      secondaryContainer: c.surfaceElevated,
      onSecondaryContainer: c.text,
      tertiary: c.violet,
      onTertiary: c.onPrimary,
      error: c.error,
      onError: Colors.white,
      errorContainer: c.error.withValues(alpha: 0.12),
      onErrorContainer: c.error,
      surface: c.surface,
      onSurface: c.text,
      onSurfaceVariant: c.textSecondary,
      surfaceDim: c.bg,
      surfaceBright: c.surfaceElevated,
      surfaceContainerLowest: c.bg,
      surfaceContainerLow: c.surface,
      surfaceContainer: c.surface,
      surfaceContainerHigh: c.surfaceElevated,
      surfaceContainerHighest: c.surfaceElevated,
      outline: c.borderStrong,
      outlineVariant: c.border,
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: c.text,
      onInverseSurface: c.bg,
      inversePrimary: c.primary,
      surfaceTint: Colors.transparent,
    );

    final base = brightness == Brightness.dark
        ? Typography.material2021().white
        : Typography.material2021().black;
    final text = base
        .apply(fontFamily: fontFamily, bodyColor: c.text, displayColor: c.text)
        .copyWith(
          headlineLarge: base.headlineLarge?.copyWith(
            fontFamily: fontFamily,
            color: c.text,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.5,
          ),
          headlineMedium: base.headlineMedium?.copyWith(
            fontFamily: fontFamily,
            color: c.text,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.4,
          ),
          headlineSmall: base.headlineSmall?.copyWith(
            fontFamily: fontFamily,
            color: c.text,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.3,
          ),
          titleLarge: base.titleLarge?.copyWith(
            fontFamily: fontFamily,
            color: c.text,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
          ),
          titleMedium: base.titleMedium?.copyWith(
            fontFamily: fontFamily,
            color: c.text,
            fontWeight: FontWeight.w500,
          ),
          titleSmall: base.titleSmall?.copyWith(
            fontFamily: fontFamily,
            color: c.text,
            fontWeight: FontWeight.w500,
          ),
          bodyMedium: base.bodyMedium?.copyWith(
            fontFamily: fontFamily,
            color: c.text,
          ),
          bodySmall: base.bodySmall?.copyWith(
            fontFamily: fontFamily,
            color: c.textSecondary,
          ),
          labelSmall: base.labelSmall?.copyWith(
            fontFamily: fontFamily,
            color: c.textMuted,
            letterSpacing: 0.4,
          ),
        );

    final controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.control),
    );
    const controlPadding = EdgeInsets.symmetric(horizontal: 16, vertical: 10);
    const controlMinSize = Size(64, 40);
    final labelStyle = TextStyle(
      fontFamily: fontFamily,
      fontWeight: FontWeight.w500,
      fontSize: 14,
    );

    /// Velo de hover/foco/pulsado sobre un color de texto.
    WidgetStateProperty<Color?> overlay(Color on) =>
        WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return on.withValues(alpha: 0.14);
          }
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.focused)) {
            return on.withValues(alpha: 0.08);
          }
          return null;
        });

    OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: fontFamily,
      textTheme: text,
      primaryTextTheme: text,
      scaffoldBackgroundColor: c.bg,
      canvasColor: c.bg,
      cardColor: c.surface,
      dividerColor: c.border,
      hoverColor: c.text.withValues(alpha: 0.04),
      focusColor: c.primary.withValues(alpha: 0.12),
      highlightColor: Colors.transparent,
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
      extensions: [c],
      iconTheme: IconThemeData(color: c.textSecondary, size: 20),
      primaryIconTheme: IconThemeData(color: c.text, size: 20),
      appBarTheme: AppBarTheme(
        backgroundColor: c.bg,
        foregroundColor: c.text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 16,
        iconTheme: IconThemeData(color: c.text, size: 20),
        actionsIconTheme: IconThemeData(color: c.textSecondary, size: 20),
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: c.text,
          fontSize: 17,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
        shape: Border(bottom: BorderSide(color: c.border)),
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: c.border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled)
                ? c.surfaceElevated
                : c.primary,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled) ? c.textMuted : c.onPrimary,
          ),
          overlayColor: overlay(c.onPrimary),
          shape: WidgetStatePropertyAll(controlShape),
          padding: const WidgetStatePropertyAll(controlPadding),
          minimumSize: const WidgetStatePropertyAll(controlMinSize),
          textStyle: WidgetStatePropertyAll(labelStyle),
          elevation: const WidgetStatePropertyAll(0),
        ),
      ),
      // ElevatedButton se usa por toda la app como botón principal: se ve
      // igual que FilledButton (plano, acento) para no tocar cada pantalla.
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled)
                ? c.surfaceElevated
                : c.primary,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled) ? c.textMuted : c.onPrimary,
          ),
          overlayColor: overlay(c.onPrimary),
          shadowColor: const WidgetStatePropertyAll(Colors.transparent),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          elevation: const WidgetStatePropertyAll(0),
          shape: WidgetStatePropertyAll(controlShape),
          padding: const WidgetStatePropertyAll(controlPadding),
          minimumSize: const WidgetStatePropertyAll(controlMinSize),
          textStyle: WidgetStatePropertyAll(labelStyle),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled) ? c.textMuted : c.text,
          ),
          overlayColor: overlay(c.text),
          side: WidgetStateProperty.resolveWith(
            (s) => BorderSide(
              color: s.contains(WidgetState.hovered)
                  ? c.borderHover
                  : c.borderStrong,
            ),
          ),
          shape: WidgetStatePropertyAll(controlShape),
          padding: const WidgetStatePropertyAll(controlPadding),
          minimumSize: const WidgetStatePropertyAll(controlMinSize),
          textStyle: WidgetStatePropertyAll(labelStyle),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled) ? c.textMuted : c.primary,
          ),
          overlayColor: overlay(c.primary),
          shape: WidgetStatePropertyAll(controlShape),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          ),
          textStyle: WidgetStatePropertyAll(labelStyle),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled) ? c.textMuted : null,
          ),
          overlayColor: overlay(c.text),
          shape: WidgetStatePropertyAll(controlShape),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: c.primary,
        foregroundColor: c.onPrimary,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.input,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        hintStyle: TextStyle(color: c.textMuted),
        labelStyle: TextStyle(color: c.textSecondary),
        floatingLabelStyle: TextStyle(color: c.primary),
        helperStyle: TextStyle(color: c.textMuted),
        prefixIconColor: c.textMuted,
        suffixIconColor: c.textMuted,
        border: inputBorder(c.border),
        enabledBorder: inputBorder(c.border),
        disabledBorder: inputBorder(c.border),
        focusedBorder: inputBorder(c.primary, 1.5),
        errorBorder: inputBorder(c.error),
        focusedErrorBorder: inputBorder(c.error, 1.5),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: c.primary,
        selectionColor: c.primary.withValues(alpha: 0.25),
        selectionHandleColor: c.primary,
      ),
      switchTheme: SwitchThemeData(
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        thumbIcon: const WidgetStatePropertyAll(null),
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.onPrimary : c.textMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.primary : c.input,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? Colors.transparent
              : c.borderStrong,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        side: BorderSide(color: c.borderHover, width: 1.5),
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.primary : null,
        ),
        checkColor: WidgetStatePropertyAll(c.onPrimary),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.primary : c.borderHover,
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: c.primary,
        inactiveTrackColor: c.borderStrong,
        thumbColor: c.primary,
        overlayColor: c.primary.withValues(alpha: 0.12),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: c.primary,
        linearTrackColor: c.border,
        circularTrackColor: Colors.transparent,
      ),
      dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
      listTileTheme: ListTileThemeData(
        iconColor: c.textSecondary,
        textColor: c.text,
        selectedColor: c.text,
        selectedTileColor: c.surfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
      ),
      dataTableTheme: DataTableThemeData(
        headingTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: c.textMuted,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
        dataTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: c.text,
          fontSize: 14,
        ),
        headingRowHeight: 40,
        dataRowMinHeight: 44,
        dataRowMaxHeight: 52,
        dividerThickness: 1,
        horizontalMargin: 16,
        columnSpacing: 24,
        dataRowColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.hovered) ? c.surfaceElevated : null,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: c.border),
        ),
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: c.text,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: c.textSecondary,
          fontSize: 14,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadius.card),
          ),
          side: BorderSide(color: c.border),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 4,
        shadowColor: Colors.black.withValues(alpha: 0.3),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          side: BorderSide(color: c.border),
        ),
        textStyle: TextStyle(fontFamily: fontFamily, color: c.text),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(c.surface),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.control),
              side: BorderSide(color: c.border),
            ),
          ),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(c.surface),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.text,
        contentTextStyle: TextStyle(fontFamily: fontFamily, color: c.bg),
        actionTextColor: c.primary,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.surface,
        selectedColor: c.primarySoft,
        disabledColor: c.surfaceElevated,
        side: BorderSide(color: c.border),
        labelStyle: TextStyle(fontFamily: fontFamily, color: c.text),
        secondaryLabelStyle: TextStyle(
          fontFamily: fontFamily,
          color: c.primary,
        ),
        checkmarkColor: c.primary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: c.text,
        unselectedLabelColor: c.textMuted,
        indicatorColor: c.primary,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: c.border,
        overlayColor: overlay(c.text),
        labelStyle: labelStyle,
        unselectedLabelStyle: labelStyle,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: c.text,
          borderRadius: BorderRadius.circular(AppRadius.input),
        ),
        textStyle: TextStyle(fontFamily: fontFamily, color: c.bg, fontSize: 12),
        waitDuration: const Duration(milliseconds: 400),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(c.borderHover),
        radius: const Radius.circular(AppRadius.pill),
        thickness: const WidgetStatePropertyAll(6),
      ),
      expansionTileTheme: ExpansionTileThemeData(
        iconColor: c.textSecondary,
        collapsedIconColor: c.textMuted,
        textColor: c.text,
        collapsedTextColor: c.text,
        shape: const Border(),
        collapsedShape: const Border(),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: c.bg,
        indicatorColor: c.surfaceElevated,
        selectedIconTheme: IconThemeData(color: c.text),
        unselectedIconTheme: IconThemeData(color: c.textMuted),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? c.surfaceElevated : null,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? c.text : c.textMuted,
          ),
          side: WidgetStatePropertyAll(BorderSide(color: c.border)),
          shape: WidgetStatePropertyAll(controlShape),
          visualDensity: VisualDensity.compact,
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
}
