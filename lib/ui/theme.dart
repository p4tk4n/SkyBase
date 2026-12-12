import 'package:flutter/material.dart';

/// App colours. Lives in the ThemeData as an extension so light and dark mode can differ.
/// Read it with `context.pal`.
@immutable
class Palette extends ThemeExtension<Palette> {
  final Color bg;
  final Color surface;
  final Color surface2;
  final Color outline;
  final Color text;
  final Color textDim;
  final Color accent;
  final Color onAccent;
  const Palette({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.outline,
    required this.text,
    required this.textDim,
    required this.accent,
    required this.onAccent,
  });

  static const dark = Palette(
    bg: Color(0xFF0E1016),
    surface: Color(0xFF171A23),
    surface2: Color(0xFF1F2330),
    outline: Color(0xFF2C3242),
    text: Color(0xFFE8EAF0),
    textDim: Color(0xFF9AA1B2),
    accent: Color(0xFF55D6A3),
    onAccent: Color(0xFF05271B),
  );

  static const light = Palette(
    bg: Color(0xFFF3F5F9),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFE9ECF3),
    outline: Color(0xFFD3D8E3),
    text: Color(0xFF161A23),
    textDim: Color(0xFF5A6273),
    accent: Color(0xFF0E9E6C),
    onAccent: Color(0xFFFFFFFF),
  );

  @override
  Palette copyWith({
    Color? bg,
    Color? surface,
    Color? surface2,
    Color? outline,
    Color? text,
    Color? textDim,
    Color? accent,
    Color? onAccent,
  }) => Palette(
    bg: bg ?? this.bg,
    surface: surface ?? this.surface,
    surface2: surface2 ?? this.surface2,
    outline: outline ?? this.outline,
    text: text ?? this.text,
    textDim: textDim ?? this.textDim,
    accent: accent ?? this.accent,
    onAccent: onAccent ?? this.onAccent,
  );

  @override
  Palette lerp(ThemeExtension<Palette>? other, double t) {
    if (other is! Palette) return this;
    return Palette(
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surface2: Color.lerp(surface2, other.surface2, t)!,
      outline: Color.lerp(outline, other.outline, t)!,
      text: Color.lerp(text, other.text, t)!,
      textDim: Color.lerp(textDim, other.textDim, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
    );
  }
}

extension PaletteContext on BuildContext {
  Palette get pal => Theme.of(this).extension<Palette>() ?? Palette.dark;
}

/// In-game rarity colours. Light mode uses deeper shades so they stay readable on white.
Color rarityColor(BuildContext context, String rarity) {
  final isLight = Theme.of(context).brightness == Brightness.light;
  switch (rarity) {
    case 'UNCOMMON':
      return isLight ? const Color(0xFF1E9E2A) : const Color(0xFF55FF55);
    case 'RARE':
      return isLight ? const Color(0xFF3F4FD6) : const Color(0xFF6B7BFF);
    case 'EPIC':
      return isLight ? const Color(0xFF9A2DBE) : const Color(0xFFC04BE0);
    case 'LEGENDARY':
      return isLight ? const Color(0xFFD98200) : const Color(0xFFFFAA00);
    case 'MYTHIC':
      return isLight ? const Color(0xFFD33DD3) : const Color(0xFFFF66FF);
    case 'DIVINE':
    case 'SUPREME':
      return isLight ? const Color(0xFF0F9CA8) : const Color(0xFF55FFFF);
    case 'SPECIAL':
      return isLight ? const Color(0xFFD63232) : const Color(0xFFFF5555);
    case 'VERY SPECIAL':
    case 'ULTIMATE':
      return isLight ? const Color(0xFFC42020) : const Color(0xFFE03535);
    default:
      return isLight
          ? const Color(0xFF3C4350)
          : const Color(0xFFE6E6E6); // COMMON
  }
}

ThemeData buildTheme(Brightness brightness) {
  final pal = brightness == Brightness.dark ? Palette.dark : Palette.light;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: Palette.dark.accent,
        brightness: brightness,
      ).copyWith(
        surface: pal.surface,
        primary: pal.accent,
        onPrimary: pal.onAccent,
        secondary: pal.accent,
        outline: pal.outline,
      );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    extensions: [pal],
    scaffoldBackgroundColor: pal.bg,
    canvasColor: pal.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: pal.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: pal.surface,
      indicatorColor: pal.accent.withAlpha(50),
      surfaceTintColor: Colors.transparent,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: pal.surface,
      surfaceTintColor: Colors.transparent,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: pal.surface,
      surfaceTintColor: Colors.transparent,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: pal.surface2,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: pal.surface2,
      selectedColor: pal.accent.withAlpha(60),
      side: BorderSide(color: pal.outline),
      labelStyle: TextStyle(color: pal.text, fontSize: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    dividerColor: pal.outline,
  );
}

/// A rounded panel used instead of Card, so styling is identical across Flutter versions.
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color? borderColor;
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.margin = const EdgeInsets.only(bottom: 12),
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) => Container(
    margin: margin,
    padding: padding,
    decoration: BoxDecoration(
      color: context.pal.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: borderColor ?? context.pal.outline),
    ),
    child: child,
  );
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text.toUpperCase(),
            style: TextStyle(
              color: context.pal.textDim,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    ),
  );
}
