import 'package:flutter/material.dart';

class AppColors {
  // BLUE
  static const Color blue0 = Color(0xFFF5F9FF);
  static const Color blue100 = Color(0xFFC5DCFD);
  static const Color blue200 = Color(0xFF98C0F9);
  static const Color blue300 = Color(0xFF70A6F2);
  static const Color blue400 = Color(0xFF5090E9);
  static const Color blue500 = Color(0xFF387DDD);
  static const Color blue600 = Color(0xFF276CCD);
  static const Color blue700 = Color(0xFF1B5CB8);
  static const Color blue800 = Color(0xFF134EA0);
  static const Color blue900 = Color(0xFF0E4087);

  // BLUE_VIOLET
  static const Color blueViolet0 = Color(0xFFF5F5FF);
  static const Color blueViolet100 = Color(0xFFC5C5FD);
  static const Color blueViolet200 = Color(0xFF9898F9);
  static const Color blueViolet300 = Color(0xFF7070F2);
  static const Color blueViolet400 = Color(0xFF5050E3);
  static const Color blueViolet500 = Color(0xFF3838DD);
  static const Color blueViolet600 = Color(0xFF2727CD);
  static const Color blueViolet700 = Color(0xFF1B1BB8);
  static const Color blueViolet800 = Color(0xFF1313A0);
  static const Color blueViolet900 = Color(0xFF0E0E87);

  // BLUE_CYAN
  static const Color blueCyan0 = Color(0xFFF5FDFF);
  static const Color blueCyan100 = Color(0xFFC5F2FD);
  static const Color blueCyan200 = Color(0xFF98E5F9);
  static const Color blueCyan300 = Color(0xFF70D8F2);
  static const Color blueCyan400 = Color(0xFF50CBE9);
  static const Color blueCyan500 = Color(0xFF38BCDD);
  static const Color blueCyan600 = Color(0xFF27ABCD);
  static const Color blueCyan700 = Color(0xFF1B99B8);
  static const Color blueCyan800 = Color(0xFF1384A0);
  static const Color blueCyan900 = Color(0xFF0E6F87);

  // GRAY
  static const Color gray0 = Color(0xFFFFFFFF);
  static const Color gray100 = Color(0xFFFBFBFD);
  static const Color gray200 = Color(0xFFF5F5F9);
  static const Color gray300 = Color(0xFFEDEEF2);
  static const Color gray400 = Color(0xFFE3E4E9);
  static const Color gray500 = Color(0xFFD6D7DD);
  static const Color gray600 = Color(0xFFC5C6CD);
  static const Color gray700 = Color(0xFFB1B2B8);
  static const Color gray800 = Color(0xFF9A9BA0);
  static const Color gray900 = Color(0xFF828387);

  // Gradient helper for background from ref.md
  static const LinearGradient welcomeGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xFFFFFFFF),
      Color(0xFFC5F2FD), // blueCyan100
    ],
  );
}
