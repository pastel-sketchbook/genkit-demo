import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// ---------------------------------------------------------------------------
// Pastel sketchbook palette
// ---------------------------------------------------------------------------

/// Color constants for the "nostalgia memorable pastel sketchbook" theme.
abstract final class Palette {
  // Paper tones
  static const cream = Color(0xFFFFF8F0);
  static const parchment = Color(0xFFFEF0E2);
  static const linen = Color(0xFFF8EDE0);
  static const warmWhite = Color(0xFFFFFCF7);

  // Pastel accents
  static const lavender = Color(0xFFB8A0D0);
  static const rose = Color(0xFFD4A0B0);
  static const sage = Color(0xFFA0C4B0);
  static const peach = Color(0xFFE8C0A0);
  static const sky = Color(0xFFA0C0D8);

  // Light containers (tinted surfaces)
  static const lavenderLight = Color(0xFFECE4F4);
  static const roseLight = Color(0xFFF8E4EC);
  static const sageLight = Color(0xFFDCEEE4);
  static const peachLight = Color(0xFFF8E8D8);

  // Ink tones
  static const inkDark = Color(0xFF3C2E22);
  static const inkMedium = Color(0xFF6B5744);
  static const inkLight = Color(0xFF9A8570);
  static const inkFaint = Color(0xFFC4B4A0);

  // Dark-mode paper (aged parchment under lamplight)
  static const darkPaper = Color(0xFF2A2218);
  static const darkSurface = Color(0xFF342A1E);
  static const darkSurfaceHigh = Color(0xFF3E3228);
  static const darkInk = Color(0xFFE8DCD0);
}

// ---------------------------------------------------------------------------
// Background gradients
// ---------------------------------------------------------------------------

/// Multi-stop warm gradient for light mode (creamy paper feel).
const paperGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [
    Palette.cream, // top-left: plain cream
    Color(0xFFFFF2E8), // peach cream
    Color(0xFFF4EEF8), // lavender tint
    Color(0xFFFFF6EC), // warm ivory
    Color(0xFFFFF0E0), // golden cream
  ],
  stops: [0.0, 0.25, 0.5, 0.75, 1.0],
);

/// Dark variant — warm dark browns with subtle colour shifts.
const paperGradientDark = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [
    Palette.darkPaper, // base
    Color(0xFF2E2420), // warm brown
    Color(0xFF28222E), // hint of plum
    Color(0xFF2C2418), // amber shadow
    Palette.darkPaper, // back to base
  ],
  stops: [0.0, 0.25, 0.5, 0.75, 1.0],
);

// ---------------------------------------------------------------------------
// PaperBackground widget
// ---------------------------------------------------------------------------

/// Wraps its [child] in a full-screen gradient matching the current
/// brightness, giving every screen the paper-tinted look.
class PaperBackground extends StatelessWidget {
  const PaperBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: brightness == Brightness.light
            ? paperGradient
            : paperGradientDark,
      ),
      child: child,
    );
  }
}

// ---------------------------------------------------------------------------
// Theme builder
// ---------------------------------------------------------------------------

/// Builds the full sketchbook [ThemeData] for the given [brightness].
ThemeData buildSketchbookTheme(Brightness brightness) {
  final isLight = brightness == Brightness.light;

  // -- Colour scheme -------------------------------------------------------

  final colorScheme = isLight
      ? const ColorScheme.light(
          primary: Palette.lavender,
          onPrimary: Colors.white,
          primaryContainer: Palette.lavenderLight,
          onPrimaryContainer: Palette.inkDark,
          secondary: Palette.rose,
          onSecondary: Colors.white,
          secondaryContainer: Palette.roseLight,
          onSecondaryContainer: Palette.inkDark,
          tertiary: Palette.sage,
          onTertiary: Colors.white,
          tertiaryContainer: Palette.sageLight,
          onTertiaryContainer: Palette.inkDark,
          error: Color(0xFFBA1A1A),
          onError: Colors.white,
          errorContainer: Color(0xFFFFDAD6),
          onErrorContainer: Color(0xFF410002),
          surface: Palette.cream,
          onSurface: Palette.inkDark,
          onSurfaceVariant: Palette.inkMedium,
          surfaceContainerLowest: Palette.warmWhite,
          surfaceContainerLow: Palette.cream,
          surfaceContainer: Palette.parchment,
          surfaceContainerHigh: Palette.linen,
          surfaceContainerHighest: Color(0xFFF0E4D8),
          outline: Palette.inkFaint,
          outlineVariant: Color(0xFFDED0C0),
          shadow: Palette.inkDark,
        )
      : ColorScheme.dark(
          primary: Palette.lavender,
          onPrimary: Palette.darkPaper,
          primaryContainer: const Color(0xFF4A3E5C),
          onPrimaryContainer: Palette.lavenderLight,
          secondary: Palette.rose,
          onSecondary: Palette.darkPaper,
          secondaryContainer: const Color(0xFF5C3E4A),
          onSecondaryContainer: Palette.roseLight,
          tertiary: Palette.sage,
          onTertiary: Palette.darkPaper,
          tertiaryContainer: const Color(0xFF3E5C4A),
          onTertiaryContainer: Palette.sageLight,
          error: const Color(0xFFFFB4AB),
          onError: const Color(0xFF690005),
          errorContainer: const Color(0xFF93000A),
          onErrorContainer: const Color(0xFFFFDAD6),
          surface: Palette.darkPaper,
          onSurface: Palette.darkInk,
          onSurfaceVariant: const Color(0xFFC4B4A0),
          surfaceContainerLowest: const Color(0xFF1E1812),
          surfaceContainerLow: Palette.darkPaper,
          surfaceContainer: Palette.darkSurface,
          surfaceContainerHigh: Palette.darkSurfaceHigh,
          surfaceContainerHighest: const Color(0xFF483C30),
          outline: const Color(0xFF8A7A68),
          outlineVariant: const Color(0xFF5A4C3C),
          shadow: Colors.black,
        );

  // -- Text theme (Nunito base) --------------------------------------------

  final baseTextTheme = GoogleFonts.nunitoTextTheme(
    isLight ? ThemeData.light().textTheme : ThemeData.dark().textTheme,
  );

  // -- Assemble ThemeData --------------------------------------------------

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: colorScheme,
    textTheme: baseTextTheme,
    scaffoldBackgroundColor: Colors.transparent,

    // AppBar — transparent, no elevation shadow on scroll
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      scrolledUnderElevation: 0,
      titleTextStyle: GoogleFonts.dmSerifDisplay(
        fontWeight: FontWeight.w400,
        fontSize: 22,
        color: colorScheme.onSurface,
      ),
    ),

    // NavigationBar — frosted paper
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colorScheme.surface.withValues(alpha: 0.92),
      indicatorColor: colorScheme.primaryContainer,
      labelTextStyle: WidgetStatePropertyAll(
        GoogleFonts.nunito(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          height: 1.2,
          color: colorScheme.onSurface,
        ),
      ),
    ),

    // Chips
    chipTheme: ChipThemeData(
      backgroundColor: colorScheme.surfaceContainerHigh.withValues(alpha: 0.6),
      selectedColor: colorScheme.primaryContainer,
      labelStyle: GoogleFonts.nunito(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        height: 1.2,
        color: colorScheme.onSurface,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
      side: BorderSide(color: colorScheme.outlineVariant),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),

    // Input fields
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colorScheme.surfaceContainerLowest.withValues(alpha: 0.7),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: colorScheme.outlineVariant, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: colorScheme.outlineVariant, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
      ),
    ),

    // Filled buttons
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        textStyle: GoogleFonts.nunito(
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),

    // Outlined buttons
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: colorScheme.primary,
        side: BorderSide(color: colorScheme.outlineVariant),
        textStyle: GoogleFonts.nunito(
          fontSize: 17,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
  );
}
