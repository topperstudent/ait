import 'dart:ui';
import 'package:flutter/material.dart';
import '../../ux/app_state.dart';

class AppTheme {
  // Core Surfaces
  static const Color darkCharcoal = Color(0xFF0D0D12);
  static const Color darkSurface = Color(0xFF15141D);
  static const Color darkSurfaceVariant = Color(0xFF1E1C2A);

  static const Color darkMauve = Color(0xFF241C30);
  static const Color darkMauveSurface = Color(0xFF302440);
  static const Color darkMauveBorder = Color(0xFF45365B);

  // Warm Cream User Bubbles
  static const Color warmCream = Color(0xFFF5EFE6);
  static const Color warmCreamDark = Color(0xFFE7DEC9);
  static const Color warmCreamText = Color(0xFF18151F);

  // Logo-Inspired Emerald & Cyan Highlights
  static const Color cyanAccent = Color(0xFF00F5D4);
  static const Color cyanGlow = Color(0xFF00E5FF);
  static const Color greenHighlight = Color(0xFF10B981);
  static const Color emeraldDeep = Color(0xFF059669);
  static const Color purpleGlow = Color(0xFFA855F7);
  static const Color warningOrange = Color(0xFFF59E0B);
  static const Color errorRed = Color(0xFFEF4444);

  static const Color textPrimary = Color(0xFFF4F5F7);
  static const Color textSecondary = Color(0xFFA1A7B5);
  static const Color textMuted = Color(0xFF6E7485);

  static Color accentFor(AccentPreset preset) {
    switch (preset) {
      case AccentPreset.emeraldCyan:
        return cyanAccent;
      case AccentPreset.mauveViolet:
        return purpleGlow;
      case AccentPreset.warmAmber:
        return warningOrange;
    }
  }

  static Color secondaryAccentFor(AccentPreset preset) {
    switch (preset) {
      case AccentPreset.emeraldCyan:
        return greenHighlight;
      case AccentPreset.mauveViolet:
        return cyanAccent;
      case AccentPreset.warmAmber:
        return warmCream;
    }
  }

  static ThemeData buildTheme(AccentPreset preset) {
    final primary = accentFor(preset);
    final secondary = secondaryAccentFor(preset);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: darkCharcoal,
      colorScheme: ColorScheme.dark(
        surface: darkSurface,
        primary: primary,
        secondary: secondary,
        tertiary: warmCream,
        onSurface: textPrimary,
      ),
      fontFamily: 'Segoe UI',
      cardTheme: CardThemeData(
        color: darkSurfaceVariant,
        elevation: 6,
        shadowColor: Colors.black54,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: darkMauveBorder, width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: darkMauve,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: primary, width: 1.2),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: darkMauveSurface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: primary.withValues(alpha: 0.7)),
        ),
        textStyle: const TextStyle(color: textPrimary, fontSize: 12),
      ),
    );
  }
}

class AitBrandMark extends StatelessWidget {
  final double size;
  final Color glowColor;

  const AitBrandMark({
    super.key,
    this.size = 40,
    this.glowColor = AppTheme.greenHighlight,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.1),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.3),
        border: Border.all(
          color: glowColor.withValues(alpha: 0.8),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: glowColor.withValues(alpha: 0.35),
            blurRadius: 14,
            spreadRadius: 1,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.22),
        child: Image.asset(
          'assets/images/ait_logo.png',
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => Icon(
            Icons.auto_awesome,
            color: AppTheme.emeraldDeep,
            size: size * 0.55,
          ),
        ),
      ),
    );
  }
}

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final BorderRadius? borderRadius;
  final Color? borderColor;
  final Color? backgroundColor;
  final double blurSigma;

  const GlassCard({
    super.key,
    required this.child,
    this.padding,
    this.borderRadius,
    this.borderColor,
    this.backgroundColor,
    this.blurSigma = 10.0,
  });

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? BorderRadius.circular(18);
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: backgroundColor ?? AppTheme.darkMauve.withValues(alpha: 0.78),
            borderRadius: radius,
            border: Border.all(
              color: borderColor ?? AppTheme.darkMauveBorder,
              width: 1,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
