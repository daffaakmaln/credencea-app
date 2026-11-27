import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTextStyles {
  static TextStyle title({Color color = AppColors.gray900}) => GoogleFonts.inter(
        fontSize: 64,
        fontWeight: FontWeight.bold,
        color: color,
      );

  static TextStyle h1Bold({Color color = AppColors.gray900}) => GoogleFonts.inter(
        fontSize: 39,
        fontWeight: FontWeight.bold,
        color: color,
      );

  static TextStyle h2SemiBold({Color color = AppColors.gray900}) =>
      GoogleFonts.inter(
        fontSize: 25,
        fontWeight: FontWeight.w600,
        color: color,
      );

  static TextStyle h3SemiBold({Color color = AppColors.gray900}) =>
      GoogleFonts.inter(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: color,
      );

  static TextStyle h4Medium({Color color = AppColors.gray900}) =>
      GoogleFonts.inter(
        fontSize: 16,
        fontWeight: FontWeight.w500,
        height: 1.5,
        color: color,
      );

  static TextStyle h5Medium({Color color = AppColors.gray900}) =>
      GoogleFonts.inter(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: color,
      );

  static TextStyle h6Regular({Color color = AppColors.gray900}) =>
      GoogleFonts.inter(
        fontSize: 10,
        fontWeight: FontWeight.w400,
        color: color,
      );
}
