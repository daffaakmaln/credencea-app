import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/app_text_styles.dart';

class CustomButton extends StatelessWidget {
  final String text;
  final VoidCallback onPressed;
  final bool isOutlined;
  final double? width;
  final double height;
  final Color? backgroundColor;
  final Color? textColor;
  final double borderRadius;
  final bool showInnerShadow;

  const CustomButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.isOutlined = false,
    this.width,
    this.height = 44,
    this.backgroundColor,
    this.textColor,
    this.borderRadius = 10,
    this.showInnerShadow = true,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);

    if (isOutlined) {
      return Container(
        width: width ?? 322,
        height: height,
        decoration: BoxDecoration(
          color: backgroundColor ?? Colors.white,
          borderRadius: radius,
          border: Border.all(
            color: AppColors.gray900,
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: radius,
            onTap: onPressed,
            child: Center(
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: AppTextStyles.h4Medium(color: textColor ?? AppColors.gray900),
              ),
            ),
          ),
        ),
      );
    }

    // Blue button with optional inner shadow effect (neumorphic inset feel)
    return Container(
      width: width ?? 322,
      height: height,
      decoration: BoxDecoration(
        color: backgroundColor ?? AppColors.blueCyan500, // #38BCDD
        borderRadius: radius,
        boxShadow: showInnerShadow
            ? [
                // Outer subtle drop shadow
                BoxShadow(
                  color: const Color(0xFF1B99B8).withValues(alpha: 0.4),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            if (showInnerShadow) ...[
              // Inner shadow overlay: top shadow
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 10,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.28),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              // Inner shadow overlay: bottom/side subtle glow/shadow
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                height: 6,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.12),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ],
            Positioned.fill(
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: radius,
                  onTap: onPressed,
                  child: Center(
                    child: Text(
                      text,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.h4Medium(color: textColor ?? Colors.white).copyWith(
                        fontWeight: showInnerShadow ? FontWeight.w600 : FontWeight.w500,
                        shadows: showInnerShadow
                            ? [
                                Shadow(
                                  color: Colors.black.withValues(alpha: 0.15),
                                  offset: const Offset(0, 1),
                                  blurRadius: 1,
                                ),
                              ]
                            : null,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
