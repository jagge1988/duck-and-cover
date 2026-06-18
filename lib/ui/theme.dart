import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class GameTheme {
  static const Color primaryTeal = Color(0xFF00ADB5);
  static const Color secondaryBlue = Color(0xFF00D1FF);
  static const Color darkBlueBg = Color(0xFF0B151A);
  static const Color surfaceTeal = Color(0xFF16252C);
  static const Color cardGlass = Color(0x13FFFFFF);
  static const Color accentAmber = Color(0xFFFFC045);
  static const Color textLight = Color(0xFFECEFF1);
  static const Color errorRed = Color(0xFFFF5252);

  static ThemeData get themeData {
    return ThemeData.dark().copyWith(
      scaffoldBackgroundColor: darkBlueBg,
      primaryColor: primaryTeal,
      colorScheme: const ColorScheme.dark(
        primary: primaryTeal,
        secondary: secondaryBlue,
        surface: surfaceTeal,
        error: errorRed,
      ),
      textTheme: GoogleFonts.outfitTextTheme(ThemeData.dark().textTheme).copyWith(
        bodyMedium: GoogleFonts.outfit(color: textLight),
        titleLarge: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: textLight),
      ),
      cardTheme: CardThemeData(
        color: surfaceTeal,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0x2200ADB5)),
        ),
      ),
    );
  }

  static BoxDecoration get glassDecoration {
    return BoxDecoration(
      color: cardGlass,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.white.withOpacity(0.12), width: 1.5),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.2),
          blurRadius: 12,
          offset: const Offset(0, 4),
        )
      ],
    );
  }

  static BoxDecoration get activeGlassDecoration {
    return BoxDecoration(
      color: primaryTeal.withOpacity(0.15),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: primaryTeal, width: 2),
      boxShadow: [
        BoxShadow(
          color: primaryTeal.withOpacity(0.3),
          blurRadius: 16,
          offset: const Offset(0, 4),
        )
      ],
    );
  }

  static BoxDecoration get emptySlotDecoration {
    return BoxDecoration(
      color: Colors.black.withOpacity(0.3),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.white.withOpacity(0.05), width: 1.5),
    );
  }

  static BoxDecoration get highlightSlotDecoration {
    return BoxDecoration(
      color: secondaryBlue.withOpacity(0.08),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: secondaryBlue.withOpacity(0.5), width: 2, style: BorderStyle.solid),
    );
  }
}
