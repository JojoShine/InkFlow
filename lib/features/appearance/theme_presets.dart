import 'package:flutter/material.dart';
import '../../core/typography.dart';
import 'appearance_settings.dart';
import 'readability.dart';
import '../../app/ink_icons.dart';

class InkPalette extends ThemeExtension<InkPalette> {
  static final _cache = Expando<InkPalette>();
  const InkPalette({
    required this.background,
    required this.paper,
    required this.ink,
    required this.muted,
    required this.line,
    required this.selection,
    required this.accent,
  });
  final Color background, paper, ink, muted, line, selection, accent;

  factory InkPalette.from(AppearanceSettings settings) {
    return _cache[settings] ??= InkPalette._resolve(settings);
  }

  factory InkPalette._resolve(AppearanceSettings settings) {
    final preset = settings.preset;
    final surfaces = readingSurfaces(settings);
    final ink = readableColor(
      Color(preset.ink),
      settings.isNight ? Colors.white : Colors.black,
      surfaces,
    );
    return InkPalette(
      background: Color(preset.background),
      paper: Color(preset.paper),
      ink: ink,
      muted: readableColor(Color(preset.muted), ink, surfaces),
      line: Color(preset.line),
      selection: Color(preset.selection),
      accent: readableColor(
        Color(settings.current.accentColor ?? preset.accent),
        ink,
        surfaces,
      ),
    );
  }

  static InkPalette of(BuildContext context) =>
      Theme.of(context).extension<InkPalette>()!;
  @override
  InkPalette copyWith({
    Color? background,
    Color? paper,
    Color? ink,
    Color? muted,
    Color? line,
    Color? selection,
    Color? accent,
  }) => InkPalette(
    background: background ?? this.background,
    paper: paper ?? this.paper,
    ink: ink ?? this.ink,
    muted: muted ?? this.muted,
    line: line ?? this.line,
    selection: selection ?? this.selection,
    accent: accent ?? this.accent,
  );
  @override
  InkPalette lerp(covariant InkPalette? other, double t) => other == null
      ? this
      : InkPalette(
          background: Color.lerp(background, other.background, t)!,
          paper: Color.lerp(paper, other.paper, t)!,
          ink: Color.lerp(ink, other.ink, t)!,
          muted: Color.lerp(muted, other.muted, t)!,
          line: Color.lerp(line, other.line, t)!,
          selection: Color.lerp(selection, other.selection, t)!,
          accent: Color.lerp(accent, other.accent, t)!,
        );
}

ThemeData inkTheme(AppearanceSettings appearance) {
  final colors = InkPalette.from(appearance);
  final uiFont = inkUiFontFamily;
  final uiFallback = inkUiFontFallback;
  final shadowColor = Colors.black.withValues(
    alpha: appearance.isNight ? .42 : .12,
  );
  final buttonStyle = ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(56, 34)),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 14, vertical: 0),
    ),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    textStyle: WidgetStatePropertyAll(
      TextStyle(
        fontFamily: uiFont,
        fontFamilyFallback: uiFallback,
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        height: 1.2,
      ),
    ),
    iconSize: const WidgetStatePropertyAll(16),
    visualDensity: VisualDensity.standard,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: appearance.isNight ? Brightness.dark : Brightness.light,
    scaffoldBackgroundColor: colors.background,
    canvasColor: colors.paper,
    fontFamily: uiFont,
    fontFamilyFallback: uiFallback,
    colorScheme: ColorScheme.fromSeed(
      seedColor: colors.accent,
      brightness: appearance.isNight ? Brightness.dark : Brightness.light,
      surface: colors.paper,
      onSurface: colors.ink,
      primary: colors.accent,
      onPrimary: foregroundOn(colors.accent, colors.ink, colors.paper),
      onSurfaceVariant: colors.muted,
      surfaceContainerLowest: colors.paper,
      surfaceContainerLow: colors.paper,
      surfaceContainer: colors.paper,
      surfaceContainerHigh: colors.paper,
      surfaceContainerHighest: colors.selection,
      surfaceTint: Colors.transparent,
      outline: colors.line,
      outlineVariant: colors.line,
    ),
    dividerColor: colors.line.withValues(alpha: .78),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: colors.accent,
      selectionColor: colors.selection,
      selectionHandleColor: colors.accent,
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? colors.accent : colors.line,
      ),
      thumbColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? colors.paper : colors.muted,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: colors.paper,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shadowColor: shadowColor,
      menuPadding: const EdgeInsets.symmetric(vertical: 5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: colors.line.withValues(alpha: .85)),
      ),
      textStyle: TextStyle(
        fontFamily: uiFont,
        fontFamilyFallback: uiFallback,
        fontSize: 13,
        fontWeight: FontWeight.w400,
        color: colors.ink,
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: uiFont,
          fontFamilyFallback: uiFallback,
          fontSize: 13,
          fontWeight: FontWeight.w400,
          color: states.contains(WidgetState.disabled)
              ? colors.muted.withValues(alpha: .55)
              : colors.ink,
        ),
      ),
      position: PopupMenuPosition.under,
    ),
    menuTheme: MenuThemeData(
      submenuIcon: const WidgetStatePropertyAll(
        Icon(InkIcons.chevronRight, size: 12),
      ),
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(colors.paper),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(6),
        shadowColor: WidgetStatePropertyAll(shadowColor),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: colors.line.withValues(alpha: .85)),
          ),
        ),
      ),
    ),
    extensions: [colors],
    textTheme: TextTheme(
      titleLarge: TextStyle(
        fontFamily: uiFont,
        fontFamilyFallback: uiFallback,
        fontSize: 17,
        fontWeight: FontWeight.w500,
        color: colors.ink,
        letterSpacing: -0.15,
      ),
      titleMedium: TextStyle(
        fontFamily: uiFont,
        fontFamilyFallback: uiFallback,
        fontSize: 14.5,
        fontWeight: FontWeight.w500,
        color: colors.ink,
      ),
      bodyMedium: TextStyle(
        fontFamily: uiFont,
        fontFamilyFallback: uiFallback,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: colors.ink,
      ),
      bodySmall: TextStyle(
        fontFamily: uiFont,
        fontFamilyFallback: uiFallback,
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        color: colors.muted,
      ),
      labelLarge: TextStyle(
        fontFamily: uiFont,
        fontFamilyFallback: uiFallback,
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        color: colors.ink,
      ),
      headlineSmall: TextStyle(
        fontFamily: uiFont,
        fontFamilyFallback: uiFallback,
        fontSize: 19,
        fontWeight: FontWeight.w500,
        color: colors.ink,
      ),
    ),
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 450),
      decoration: BoxDecoration(
        color: colors.ink.withValues(alpha: .92),
        borderRadius: BorderRadius.circular(7),
      ),
      textStyle: TextStyle(
        fontFamily: uiFont,
        fontFamilyFallback: uiFallback,
        fontSize: 12,
        color: colors.paper,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      hintStyle: TextStyle(color: colors.muted, fontSize: 13),
      labelStyle: TextStyle(color: colors.muted, fontSize: 13),
      floatingLabelStyle: TextStyle(color: colors.accent, fontSize: 13),
      isDense: true,
      filled: true,
      fillColor: colors.background.withValues(alpha: .55),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: colors.line.withValues(alpha: .85)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: colors.line.withValues(alpha: .85)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: colors.accent, width: 1.4),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: colors.muted,
        iconSize: 17,
        minimumSize: const Size(32, 32),
        padding: const EdgeInsets.all(6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: buttonStyle.copyWith(elevation: const WidgetStatePropertyAll(0)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: buttonStyle.copyWith(
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? colors.muted.withValues(alpha: .5)
              : colors.ink,
        ),
        side: WidgetStatePropertyAll(
          BorderSide(color: colors.line.withValues(alpha: .9)),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: buttonStyle.copyWith(
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? colors.muted.withValues(alpha: .5)
              : colors.ink,
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.paper,
      surfaceTintColor: Colors.transparent,
      elevation: 12,
      shadowColor: shadowColor,
      titleTextStyle: TextStyle(
        fontFamily: uiFont,
        fontFamilyFallback: uiFallback,
        fontSize: 16.5,
        fontWeight: FontWeight.w500,
        color: colors.ink,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.line.withValues(alpha: .8)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: colors.ink,
      contentTextStyle: TextStyle(
        fontFamily: uiFont,
        fontFamilyFallback: uiFallback,
        fontSize: 13,
        color: colors.paper,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  );
}
