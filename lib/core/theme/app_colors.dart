import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Brand accent — warm amber/coral. Primary actions, active icons, links.
  static const Color primary0 = Color(0xFFFFF3E8);
  static const Color primary25 = Color(0xFFFFE4CC);
  static const Color primary50 = Color(0xFFFFCB99);
  static const Color primary100 = Color(0xFFFFAD66);
  static const Color primary200 = Color(0xFFFF8F3D);
  static const Color primary300 = Color(0xFFE8622A);

  // Brand gradient — deep teal to indigo. Hero banners, nav bar, dark surfaces.
  static const Color secondary0 = Color(0xFFE3F2F3);
  static const Color secondary25 = Color(0xFFC3E4E6);
  static const Color secondary50 = Color(0xFF8FC9CD);
  static const Color secondary100 = Color(0xFF4FA3AA);
  static const Color secondary200 = Color(0xFF1C7D85);
  static const Color secondary300 = Color(0xFF0B2A33);

  static const Color heroGradientStart = Color(0xFF0B1F3A);
  static const Color heroGradientEnd = Color(0xFF0F8B9E);

  static const Color grey0 = Color(0xFFFFFFFF);
  static const Color grey50 = Color(0xFFF6F8FA);
  static const Color grey100 = Color(0xFFEDEFF2);
  static const Color grey200 = Color(0xFFDADFE3);
  static const Color grey400 = Color(0xFF99A1AC);
  static const Color grey600 = Color(0xFF56606E);
  static const Color grey800 = Color(0xFF202833);
  static const Color grey900 = Color(0xFF0B1324);

  static const Color successBg = Color(0xFFDCFCE8);
  static const Color successText = Color(0xFF16A34A);
  static const Color warningBg = Color(0xFFFEF3C7);
  static const Color warningText = Color(0xFFCA8A04);
  static const Color warningBorder = Color(0xFFF3D08A);
  static const Color errorBg = Color(0xFFFDE8E8);
  static const Color errorText = Color(0xFFDC2626);
  static const Color infoBg = Color(0xFFE6F0FF);
  static const Color infoText = Color(0xFF2563EB);

  static const Color pressedPrimary = Color(0xFFC9501E);

  static const Gradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [heroGradientStart, heroGradientEnd],
  );
}

class AppColorsLight {
  static const Color background = AppColors.grey50;
  static const Color surface = AppColors.grey0;
  static const Color border = AppColors.secondary25;
  static const Color primaryText = AppColors.grey800;
  static const Color secondaryText = AppColors.grey600;
  static const Color headingText = AppColors.grey900;
  static const Color brandGreen = AppColors.primary300;
}

class AppColorsDark {
  static const Color background = Color(0xFF0B1220);
  static const Color surface = Color(0xFF141B2E);
  static const Color border = Color(0xFF28334A);
  static const Color primaryText = Color(0xFFFFFFFF);
  static const Color secondaryText = Color(0xFFA8B3C4);
  static const Color headingText = Color(0xFFFFFFFF);
  static const Color brandGreen = AppColors.primary200;
}
