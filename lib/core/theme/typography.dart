import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Typography system defined in design.md section 2.
class AppTypography {
  AppTypography._();

  static const String fontFamily = 'Plus Jakarta Sans';
  static const String headingFontFamily = 'Sora';

  static TextStyle display({Color? color}) => GoogleFonts.sora(
        fontSize: 34,
        height: 1.18,
        fontWeight: FontWeight.w700,
        color: color,
      );

  static TextStyle heading1({Color? color}) => GoogleFonts.sora(
        fontSize: 28,
        height: 1.3,
        fontWeight: FontWeight.w700,
        color: color,
      );

  static TextStyle heading2({Color? color}) => GoogleFonts.sora(
        fontSize: 22,
        height: 1.35,
        fontWeight: FontWeight.w600,
        color: color,
      );

  static TextStyle heading3({Color? color}) => GoogleFonts.sora(
        fontSize: 19,
        height: 1.4,
        fontWeight: FontWeight.w600,
        color: color,
      );

  static TextStyle bodyLarge({Color? color}) => GoogleFonts.plusJakartaSans(
        fontSize: 16,
        height: 1.5,
        fontWeight: FontWeight.w500,
        color: color,
      );

  static TextStyle body({Color? color}) => GoogleFonts.plusJakartaSans(
        fontSize: 15,
        height: 1.5,
        fontWeight: FontWeight.w400,
        color: color,
      );

  static TextStyle caption({Color? color}) => GoogleFonts.plusJakartaSans(
        fontSize: 13,
        height: 1.38,
        fontWeight: FontWeight.w400,
        color: color,
      );

  static TextStyle label({Color? color, FontWeight? weight}) => GoogleFonts.plusJakartaSans(
        fontSize: 15,
        height: 1.5,
        fontWeight: weight ?? FontWeight.w500,
        color: color,
      );

  static TextTheme textTheme({
    required TextTheme base,
    required Color headingText,
    required Color primaryText,
    required Color secondaryText,
  }) {
    return GoogleFonts.plusJakartaSansTextTheme(
      base.copyWith(
        displayLarge: heading1(color: headingText),
        displayMedium: heading1(color: headingText),
        displaySmall: heading2(color: headingText),
        headlineMedium: heading2(color: headingText),
        headlineSmall: heading3(color: headingText),
        titleLarge: heading3(color: headingText),
        bodyLarge: bodyLarge(color: primaryText),
        bodyMedium: body(color: primaryText),
        bodySmall: body(color: secondaryText),
        labelLarge: bodyLarge(color: primaryText),
        labelMedium: body(color: secondaryText),
        labelSmall: caption(color: secondaryText),
      ),
    );
  }
}
