import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Semantic colors used by shared widgets and screens in both themes.
///
/// Read them with `context.colors.surface`, `context.colors.textPrimary`, etc.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  static const goldHeroText = Color(0xFF2B1D00);
  static const authHeroShadow = Color(0xFF08172F);
  static const scannerBackground = Color(0xFF0E1A2E);
  static const scannerFrameStart = Color(0xFF1B2B45);
  static const scannerFrameEnd = Color(0xFF13203A);
  static const scannerFrameOverlay = Color(0x2113203A);
  static const scannerGold = Color(0xFFEFC45F);
  static const scannerGoldLine = Color(0xD9EFC45F);
  static const scannerGoldWash = Color(0x33EFC45F);
  static const scannerText = Color(0xFFFFFFFF);
  static const scannerLoadingOverlay = Color(0x940E1A2E);
  static const scannerMutedText = Color(0xFFC5D0E2);
  static const scannerErrorBackground = Color(0xFF3B2630);
  static const scannerErrorText = Color(0xFFFFB4AB);
  static const mediaViewerBackground = Color(0xFF000000);
  static const mediaViewerControls = Color(0xFFFFFFFF);

  final Color canvas; // full-screen background (login)
  final Color background; // scaffold background
  final Color surface; // cards, inputs, app bars
  final Color border; // input / outline borders
  final Color borderSoft; // subtle card borders
  final Color skeletonBase;
  final Color skeletonHighlight;
  final Color textPrimary; // headings & body text
  final Color textBody; // secondary paragraph text
  final Color textLabel; // form labels
  final Color textDisabled;
  final Color hint; // input hints
  final Color hintContrast; // accessible hint and muted icon color
  final Color brand; // blue used for text / icons / links
  final Color heroGradientEnd;
  final Color receiptHeroEnd;
  final Color balanceHeroStart;
  final Color balanceHeroEnd;
  final Color balanceHeroText;
  final Color successText;
  final Color successBannerText;
  final Color warningText;
  final Color dangerText;
  final Color brandTint; // tinted backgrounds for brand icon tiles
  final Color brandTintText;
  final Color filterCountBackground;
  final Color infoRequiredBg;
  final Color infoRequiredText;
  final Color dangerOutline;
  final Color dangerFeedbackText;
  final Color header; // home header bar
  final Color authHeroStart;
  final Color authHeroEnd;
  final Color onHeader; // content displayed on the header
  final Color scanGradientStart; // scan screen background
  final Color onGold; // content displayed on gold surfaces
  final Color avatarBackground; // cream avatar background
  final Color avatarTint;
  final Color avatarText;
  final Color goldTint; // pale gold panel
  final Color goldTintBorder;
  final Color goldTintText;
  final Color accentGold; // gold icons and accents
  final Color successBg;
  final Color dangerBg;
  final Color dangerBorder;
  final Color warningBg;
  final Color warningBorder;
  final Color success;
  final Color successAccent;
  final Color danger;
  final Color warning;
  final Color cardShadow;
  final Color modalScrim;
  final Color dialogBarrier;
  final Color sheetHandle;
  final Color qrFrame;
  final Color onPrimary;
  final Color tabTitleText;
  final Color navPill;
  final Color navInactive;
  final Color secondaryButtonText;
  final Color receiptTextPrimary;
  final Color receiptTextSecondary;
  final Color receiptSuccessText;
  final Color receiptSuccessBg;
  final Color receiptBrandBg;
  final Color receiptSecondaryFill;
  final Color receiptSecondaryBorder;
  final Color signupProgressInactive;
  final Color signupProgressLabel;
  final Color errorBannerBg;
  final Color errorBannerBorder;
  final Color errorBannerText;
  final Color qrModule;
  final Color receiptSeparator;
  final Color navShadow;
  final Color dangerButtonFill;
  final Color payoutCancelFill;
  final Color dangerActionText;
  final Color dialogShadow;
  final Color scholarshipSupportText;
  final Color scholarshipAllowanceBg;
  final Color scholarshipAllowanceLabel;
  final Color scholarshipAllowanceValue;
  final Color scholarshipDetailBody;

  const AppColors({
    required this.canvas,
    required this.background,
    required this.surface,
    required this.border,
    required this.borderSoft,
    required this.skeletonBase,
    required this.skeletonHighlight,
    required this.textPrimary,
    required this.textBody,
    required this.textLabel,
    required this.textDisabled,
    required this.hint,
    required this.hintContrast,
    required this.brand,
    required this.heroGradientEnd,
    required this.receiptHeroEnd,
    required this.balanceHeroStart,
    required this.balanceHeroEnd,
    required this.balanceHeroText,
    required this.successText,
    required this.successBannerText,
    required this.warningText,
    required this.dangerText,
    required this.brandTint,
    required this.brandTintText,
    required this.filterCountBackground,
    required this.infoRequiredBg,
    required this.infoRequiredText,
    required this.dangerOutline,
    required this.dangerFeedbackText,
    required this.header,
    required this.authHeroStart,
    required this.authHeroEnd,
    required this.onHeader,
    required this.scanGradientStart,
    required this.onGold,
    required this.avatarBackground,
    required this.avatarTint,
    required this.avatarText,
    required this.goldTint,
    required this.goldTintBorder,
    required this.goldTintText,
    required this.accentGold,
    required this.successBg,
    required this.dangerBg,
    required this.dangerBorder,
    required this.warningBg,
    required this.warningBorder,
    required this.success,
    required this.successAccent,
    required this.danger,
    required this.warning,
    required this.cardShadow,
    required this.modalScrim,
    required this.dialogBarrier,
    required this.sheetHandle,
    required this.qrFrame,
    required this.onPrimary,
    required this.tabTitleText,
    required this.navPill,
    required this.navInactive,
    required this.secondaryButtonText,
    required this.receiptTextPrimary,
    required this.receiptTextSecondary,
    required this.receiptSuccessText,
    required this.receiptSuccessBg,
    required this.receiptBrandBg,
    required this.receiptSecondaryFill,
    required this.receiptSecondaryBorder,
    required this.signupProgressInactive,
    required this.signupProgressLabel,
    required this.errorBannerBg,
    required this.errorBannerBorder,
    required this.errorBannerText,
    required this.qrModule,
    required this.receiptSeparator,
    required this.navShadow,
    required this.dangerButtonFill,
    required this.payoutCancelFill,
    required this.dangerActionText,
    required this.dialogShadow,
    required this.scholarshipSupportText,
    required this.scholarshipAllowanceBg,
    required this.scholarshipAllowanceLabel,
    required this.scholarshipAllowanceValue,
    required this.scholarshipDetailBody,
  });

  Color get divider => borderSoft;
  Color get textSecondary => textBody;
  Color get textHint => hint;
  Color get primary => brand;
  Color get chipReceivedBg => successBg;
  Color get chipReceivedText => successText;
  Color get chipWaitingBg => warningBg;
  Color get chipWaitingText => warningText;
  Color get chipCancelledBg => dangerBg;
  Color get chipCancelledText => dangerText;
  Color get chipProgramBg => brandTint;
  Color get chipProgramText => brandTintText;
  Color get chipNeutralBg => filterCountBackground;
  Color get chipNeutralText => textBody;
  Color get errorText => dangerText;
  Color get navFill => surface;
  Color get navBorder => border;
  Color get navActive => brand;
  Color get skeleton => skeletonBase;

  static const light = AppColors(
    canvas: Color(0xFFF5F7FA),
    background: Color(0xFFF5F7FA),
    surface: Color(0xFFFFFFFF),
    border: Color(0xFFE3E8EF),
    borderSoft: Color(0xFFEEF1F6),
    skeletonBase: Color(0xFFE9EDF3),
    skeletonHighlight: Color(0xFFF5F7FA),
    textPrimary: Color(0xFF1A2530),
    textBody: Color(0xFF4A5568),
    textLabel: Color(0xFF3A4556),
    textDisabled: Color(0xFF6B7280),
    hint: Color(0xFF6B7686),
    hintContrast: Color(0xFF6B7686),
    brand: Color(0xFF1E5AA8),
    heroGradientEnd: Color(0xFF174B89),
    receiptHeroEnd: Color(0xFF123F86),
    balanceHeroStart: Color(0xFFEFC45F),
    balanceHeroEnd: Color(0xFFDDA33B),
    balanceHeroText: Color(0xFF342507),
    successText: Color(0xFF08734D),
    successBannerText: Color(0xFF0F6B45),
    warningText: Color(0xFF765000),
    dangerText: Color(0xFFA52A2A),
    brandTint: Color(0xFFEAF2FE),
    brandTintText: Color(0xFF123F86),
    filterCountBackground: Color(0xFFF0F2F6),
    infoRequiredBg: Color(0xFFFDEFD2),
    infoRequiredText: Color(0xFF9A5B00),
    dangerOutline: Color(0xFFF0B8B8),
    dangerFeedbackText: Color(0xFFA52A2A),
    header: Color(0xFF1E5AA8),
    authHeroStart: Color(0xFF2A6FC9),
    authHeroEnd: Color(0xFF164786),
    onHeader: Color(0xFFFFFFFF),
    scanGradientStart: Color(0xFF0B1D3A),
    onGold: Color(0xFF342507),
    avatarBackground: Color(0xFFFFF4D8),
    avatarTint: Color(0xFFFFF1CC),
    avatarText: Color(0xFF4A3300),
    goldTint: Color(0xFFFCF7EA),
    goldTintBorder: Color(0xFFF3D9A0),
    goldTintText: Color(0xFF4A3200),
    accentGold: Color(0xFFD9A441),
    successBg: Color(0xFFE5F8F0),
    dangerBg: Color(0xFFFDECEC),
    dangerBorder: Color(0xFFF0B8B8),
    warningBg: Color(0xFFFFF6E3),
    warningBorder: Color(0xFFF3D9A0),
    success: Color(0xFF1FB886),
    successAccent: Color(0xFF1FB886),
    danger: Color(0xFFE15A5A),
    warning: Color(0xFFF0A020),
    cardShadow: Color(0x140E2946),
    modalScrim: Color(0xFF0F1B2D),
    dialogBarrier: Color(0xFF0E1A2E),
    sheetHandle: Color(0xFFD5DCE8),
    qrFrame: Color(0xFFFFFFFF),
    onPrimary: Color(0xFFFFFFFF),
    tabTitleText: Color(0xFF1B2433),
    navPill: Color(0xFFE8F0FB),
    navInactive: Color(0xFF5B6678),
    secondaryButtonText: Color(0xFF1A2530),
    receiptTextPrimary: Color(0xFF1B2433),
    receiptTextSecondary: Color(0xFF5B6678),
    receiptSuccessText: Color(0xFF0F7B4F),
    receiptSuccessBg: Color(0xFFE3F6EC),
    receiptBrandBg: Color(0xFFE8F0FB),
    receiptSecondaryFill: Color(0xFFFFFFFF),
    receiptSecondaryBorder: Color(0xFFC9D3E3),
    signupProgressInactive: Color(0xFFD5DCE7),
    signupProgressLabel: Color(0xFF5B6678),
    errorBannerBg: Color(0xFFFDE8E6),
    errorBannerBorder: Color(0xFFF2B8B2),
    errorBannerText: Color(0xFFA32117),
    qrModule: Color(0xFF1A2530),
    receiptSeparator: Color(0xFFD5DCE7),
    navShadow: Color(0x0F123F86),
    dangerButtonFill: Color(0xFFC41E1E),
    payoutCancelFill: Color(0xFFB42318),
    dangerActionText: Color(0xFFFFFFFF),
    dialogShadow: Color(0x1F000000),
    scholarshipSupportText: Color(0xFF174A8C),
    scholarshipAllowanceBg: Color(0xFFFFF3D6),
    scholarshipAllowanceLabel: Color(0xFF7A4E00),
    scholarshipAllowanceValue: Color(0xFF4A2F00),
    scholarshipDetailBody: Color(0xFF2B3544),
  );

  static const dark = AppColors(
    canvas: Color(0xFF0E1A2E),
    background: Color(0xFF0E1A2E),
    surface: Color(0xFF16233A),
    border: Color(0xFF243654),
    borderSoft: Color(0xFF243654),
    skeletonBase: Color(0xFF243654),
    skeletonHighlight: Color(0x8C243654),
    textPrimary: Color(0xFFEAF0FA),
    textBody: Color(0xFF9AA8BF),
    textLabel: Color(0xFF9AA8BF),
    textDisabled: Color(0xFF9AA8BF),
    hint: Color(0xFF7F8FA8),
    hintContrast: Color(0xFF9AA8BF),
    brand: Color(0xFF5C9BEA),
    heroGradientEnd: Color(0xFF123F86),
    receiptHeroEnd: Color(0xFF123F86),
    balanceHeroStart: Color(0xFFEFC45F),
    balanceHeroEnd: Color(0xFFDDA33B),
    balanceHeroText: Color(0xFF2B1D00),
    successText: Color(0xFF7BE0AE),
    successBannerText: Color(0xFF7BE0AE),
    warningText: Color(0xFFF2CC6B),
    dangerText: Color(0xFFF4A59D),
    brandTint: Color(0xFF1B2F52),
    brandTintText: Color(0xFF9CC2F5),
    filterCountBackground: Color(0xFF1E2C45),
    infoRequiredBg: Color(0xFF3A2C0F),
    infoRequiredText: Color(0xFFF2CC6B),
    dangerOutline: Color(0xFF6B2B25),
    dangerFeedbackText: Color(0xFFF4A59D),
    header: Color(0xFF1E5AA8),
    authHeroStart: Color(0xFF1E579B),
    authHeroEnd: Color(0xFF103763),
    onHeader: Color(0xFFFFFFFF),
    scanGradientStart: Color(0xFF08162D),
    onGold: Color(0xFF2B1D00),
    avatarBackground: Color(0xFF453719),
    avatarTint: Color(0xFF3A301D),
    avatarText: Color(0xFFF1DDA8),
    goldTint: Color(0xFF2A2415),
    goldTintBorder: Color(0xFF5C4A28),
    goldTintText: Color(0xFFF3E4BD),
    accentGold: Color(0xFFE6B85D),
    successBg: Color(0xFF173B2C),
    dangerBg: Color(0xFF3C1B18),
    dangerBorder: Color(0xFF6B2B25),
    warningBg: Color(0xFF3A2C0F),
    warningBorder: Color(0xFF3A2C0F),
    success: Color(0xFF1FB886),
    successAccent: Color(0xFF7BE0AE),
    danger: Color(0xFFF07575),
    warning: Color(0xFFF4B942),
    cardShadow: Color(0x33000000),
    modalScrim: Color(0xFF000000),
    dialogBarrier: Color(0xFF000000),
    sheetHandle: Color(0xFF3A4658),
    qrFrame: Color(0xFFFFFFFF),
    onPrimary: Color(0xFF08172F),
    tabTitleText: Color(0xFFEAF0FA),
    navPill: Color(0xFF1B2F52),
    navInactive: Color(0xFF9AA8BF),
    secondaryButtonText: Color(0xFF5C9BEA),
    receiptTextPrimary: Color(0xFFEAF0FA),
    receiptTextSecondary: Color(0xFF9AA8BF),
    receiptSuccessText: Color(0xFF7BE0AE),
    receiptSuccessBg: Color(0xFF173B2C),
    receiptBrandBg: Color(0xFF1B2F52),
    receiptSecondaryFill: Color(0x00000000),
    receiptSecondaryBorder: Color(0xFF243654),
    signupProgressInactive: Color(0xFF243654),
    signupProgressLabel: Color(0xFF9AA8BF),
    errorBannerBg: Color(0xFF3C1B18),
    errorBannerBorder: Color(0xFF6B2B25),
    errorBannerText: Color(0xFFF4A59D),
    qrModule: Color(0xFF1A2530),
    receiptSeparator: Color(0xFF243654),
    navShadow: Color(0x33000000),
    dangerButtonFill: Color(0xFF6B2B25),
    payoutCancelFill: Color(0xFF6B2B25),
    dangerActionText: Color(0xFFF4A59D),
    dialogShadow: Color(0x33000000),
    scholarshipSupportText: Color(0xFF9CC2F5),
    scholarshipAllowanceBg: Color(0xFF2A2415),
    scholarshipAllowanceLabel: Color(0xFFF3E4BD),
    scholarshipAllowanceValue: Color(0xFFF3E4BD),
    scholarshipDetailBody: Color(0xFFEAF0FA),
  );

  @override
  AppColors copyWith({
    Color? canvas,
    Color? background,
    Color? surface,
    Color? border,
    Color? borderSoft,
    Color? skeletonBase,
    Color? skeletonHighlight,
    Color? textPrimary,
    Color? textBody,
    Color? textLabel,
    Color? textDisabled,
    Color? hint,
    Color? hintContrast,
    Color? brand,
    Color? heroGradientEnd,
    Color? receiptHeroEnd,
    Color? balanceHeroStart,
    Color? balanceHeroEnd,
    Color? balanceHeroText,
    Color? successText,
    Color? successBannerText,
    Color? warningText,
    Color? dangerText,
    Color? brandTint,
    Color? brandTintText,
    Color? filterCountBackground,
    Color? infoRequiredBg,
    Color? infoRequiredText,
    Color? dangerOutline,
    Color? dangerFeedbackText,
    Color? header,
    Color? authHeroStart,
    Color? authHeroEnd,
    Color? onHeader,
    Color? scanGradientStart,
    Color? onGold,
    Color? avatarBackground,
    Color? avatarTint,
    Color? avatarText,
    Color? goldTint,
    Color? goldTintBorder,
    Color? goldTintText,
    Color? accentGold,
    Color? successBg,
    Color? dangerBg,
    Color? dangerBorder,
    Color? warningBg,
    Color? warningBorder,
    Color? success,
    Color? successAccent,
    Color? danger,
    Color? warning,
    Color? cardShadow,
    Color? modalScrim,
    Color? dialogBarrier,
    Color? sheetHandle,
    Color? qrFrame,
    Color? onPrimary,
    Color? tabTitleText,
    Color? navPill,
    Color? navInactive,
    Color? secondaryButtonText,
    Color? receiptTextPrimary,
    Color? receiptTextSecondary,
    Color? receiptSuccessText,
    Color? receiptSuccessBg,
    Color? receiptBrandBg,
    Color? receiptSecondaryFill,
    Color? receiptSecondaryBorder,
    Color? signupProgressInactive,
    Color? signupProgressLabel,
    Color? errorBannerBg,
    Color? errorBannerBorder,
    Color? errorBannerText,
    Color? qrModule,
    Color? receiptSeparator,
    Color? navShadow,
    Color? dangerButtonFill,
    Color? payoutCancelFill,
    Color? dangerActionText,
    Color? dialogShadow,
    Color? scholarshipSupportText,
    Color? scholarshipAllowanceBg,
    Color? scholarshipAllowanceLabel,
    Color? scholarshipAllowanceValue,
    Color? scholarshipDetailBody,
  }) =>
      AppColors(
        canvas: canvas ?? this.canvas,
        background: background ?? this.background,
        surface: surface ?? this.surface,
        border: border ?? this.border,
        borderSoft: borderSoft ?? this.borderSoft,
        skeletonBase: skeletonBase ?? this.skeletonBase,
        skeletonHighlight: skeletonHighlight ?? this.skeletonHighlight,
        textPrimary: textPrimary ?? this.textPrimary,
        textBody: textBody ?? this.textBody,
        textLabel: textLabel ?? this.textLabel,
        textDisabled: textDisabled ?? this.textDisabled,
        hint: hint ?? this.hint,
        hintContrast: hintContrast ?? this.hintContrast,
        brand: brand ?? this.brand,
        heroGradientEnd: heroGradientEnd ?? this.heroGradientEnd,
        receiptHeroEnd: receiptHeroEnd ?? this.receiptHeroEnd,
        balanceHeroStart: balanceHeroStart ?? this.balanceHeroStart,
        balanceHeroEnd: balanceHeroEnd ?? this.balanceHeroEnd,
        balanceHeroText: balanceHeroText ?? this.balanceHeroText,
        successText: successText ?? this.successText,
        successBannerText: successBannerText ?? this.successBannerText,
        warningText: warningText ?? this.warningText,
        dangerText: dangerText ?? this.dangerText,
        brandTint: brandTint ?? this.brandTint,
        brandTintText: brandTintText ?? this.brandTintText,
        filterCountBackground:
            filterCountBackground ?? this.filterCountBackground,
        infoRequiredBg: infoRequiredBg ?? this.infoRequiredBg,
        infoRequiredText: infoRequiredText ?? this.infoRequiredText,
        dangerOutline: dangerOutline ?? this.dangerOutline,
        dangerFeedbackText: dangerFeedbackText ?? this.dangerFeedbackText,
        header: header ?? this.header,
        authHeroStart: authHeroStart ?? this.authHeroStart,
        authHeroEnd: authHeroEnd ?? this.authHeroEnd,
        onHeader: onHeader ?? this.onHeader,
        scanGradientStart: scanGradientStart ?? this.scanGradientStart,
        onGold: onGold ?? this.onGold,
        avatarBackground: avatarBackground ?? this.avatarBackground,
        avatarTint: avatarTint ?? this.avatarTint,
        avatarText: avatarText ?? this.avatarText,
        goldTint: goldTint ?? this.goldTint,
        goldTintBorder: goldTintBorder ?? this.goldTintBorder,
        goldTintText: goldTintText ?? this.goldTintText,
        accentGold: accentGold ?? this.accentGold,
        successBg: successBg ?? this.successBg,
        dangerBg: dangerBg ?? this.dangerBg,
        dangerBorder: dangerBorder ?? this.dangerBorder,
        warningBg: warningBg ?? this.warningBg,
        warningBorder: warningBorder ?? this.warningBorder,
        success: success ?? this.success,
        successAccent: successAccent ?? this.successAccent,
        danger: danger ?? this.danger,
        warning: warning ?? this.warning,
        cardShadow: cardShadow ?? this.cardShadow,
        modalScrim: modalScrim ?? this.modalScrim,
        dialogBarrier: dialogBarrier ?? this.dialogBarrier,
        sheetHandle: sheetHandle ?? this.sheetHandle,
        qrFrame: qrFrame ?? this.qrFrame,
        onPrimary: onPrimary ?? this.onPrimary,
        tabTitleText: tabTitleText ?? this.tabTitleText,
        navPill: navPill ?? this.navPill,
        navInactive: navInactive ?? this.navInactive,
        secondaryButtonText: secondaryButtonText ?? this.secondaryButtonText,
        receiptTextPrimary: receiptTextPrimary ?? this.receiptTextPrimary,
        receiptTextSecondary: receiptTextSecondary ?? this.receiptTextSecondary,
        receiptSuccessText: receiptSuccessText ?? this.receiptSuccessText,
        receiptSuccessBg: receiptSuccessBg ?? this.receiptSuccessBg,
        receiptBrandBg: receiptBrandBg ?? this.receiptBrandBg,
        receiptSecondaryFill: receiptSecondaryFill ?? this.receiptSecondaryFill,
        receiptSecondaryBorder:
            receiptSecondaryBorder ?? this.receiptSecondaryBorder,
        signupProgressInactive:
            signupProgressInactive ?? this.signupProgressInactive,
        signupProgressLabel: signupProgressLabel ?? this.signupProgressLabel,
        errorBannerBg: errorBannerBg ?? this.errorBannerBg,
        errorBannerBorder: errorBannerBorder ?? this.errorBannerBorder,
        errorBannerText: errorBannerText ?? this.errorBannerText,
        qrModule: qrModule ?? this.qrModule,
        receiptSeparator: receiptSeparator ?? this.receiptSeparator,
        navShadow: navShadow ?? this.navShadow,
        dangerButtonFill: dangerButtonFill ?? this.dangerButtonFill,
        payoutCancelFill: payoutCancelFill ?? this.payoutCancelFill,
        dangerActionText: dangerActionText ?? this.dangerActionText,
        dialogShadow: dialogShadow ?? this.dialogShadow,
        scholarshipSupportText:
            scholarshipSupportText ?? this.scholarshipSupportText,
        scholarshipAllowanceBg:
            scholarshipAllowanceBg ?? this.scholarshipAllowanceBg,
        scholarshipAllowanceLabel:
            scholarshipAllowanceLabel ?? this.scholarshipAllowanceLabel,
        scholarshipAllowanceValue:
            scholarshipAllowanceValue ?? this.scholarshipAllowanceValue,
        scholarshipDetailBody:
            scholarshipDetailBody ?? this.scholarshipDetailBody,
      );

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      canvas: l(canvas, other.canvas),
      background: l(background, other.background),
      surface: l(surface, other.surface),
      border: l(border, other.border),
      borderSoft: l(borderSoft, other.borderSoft),
      skeletonBase: l(skeletonBase, other.skeletonBase),
      skeletonHighlight: l(skeletonHighlight, other.skeletonHighlight),
      textPrimary: l(textPrimary, other.textPrimary),
      textBody: l(textBody, other.textBody),
      textLabel: l(textLabel, other.textLabel),
      textDisabled: l(textDisabled, other.textDisabled),
      hint: l(hint, other.hint),
      hintContrast: l(hintContrast, other.hintContrast),
      brand: l(brand, other.brand),
      heroGradientEnd: l(heroGradientEnd, other.heroGradientEnd),
      receiptHeroEnd: l(receiptHeroEnd, other.receiptHeroEnd),
      balanceHeroStart: l(balanceHeroStart, other.balanceHeroStart),
      balanceHeroEnd: l(balanceHeroEnd, other.balanceHeroEnd),
      balanceHeroText: l(balanceHeroText, other.balanceHeroText),
      successText: l(successText, other.successText),
      successBannerText: l(successBannerText, other.successBannerText),
      warningText: l(warningText, other.warningText),
      dangerText: l(dangerText, other.dangerText),
      brandTint: l(brandTint, other.brandTint),
      brandTintText: l(brandTintText, other.brandTintText),
      filterCountBackground:
          l(filterCountBackground, other.filterCountBackground),
      infoRequiredBg: l(infoRequiredBg, other.infoRequiredBg),
      infoRequiredText: l(infoRequiredText, other.infoRequiredText),
      dangerOutline: l(dangerOutline, other.dangerOutline),
      dangerFeedbackText: l(dangerFeedbackText, other.dangerFeedbackText),
      header: l(header, other.header),
      authHeroStart: l(authHeroStart, other.authHeroStart),
      authHeroEnd: l(authHeroEnd, other.authHeroEnd),
      onHeader: l(onHeader, other.onHeader),
      scanGradientStart: l(scanGradientStart, other.scanGradientStart),
      onGold: l(onGold, other.onGold),
      avatarBackground: l(avatarBackground, other.avatarBackground),
      avatarTint: l(avatarTint, other.avatarTint),
      avatarText: l(avatarText, other.avatarText),
      goldTint: l(goldTint, other.goldTint),
      goldTintBorder: l(goldTintBorder, other.goldTintBorder),
      goldTintText: l(goldTintText, other.goldTintText),
      accentGold: l(accentGold, other.accentGold),
      successBg: l(successBg, other.successBg),
      dangerBg: l(dangerBg, other.dangerBg),
      dangerBorder: l(dangerBorder, other.dangerBorder),
      warningBg: l(warningBg, other.warningBg),
      warningBorder: l(warningBorder, other.warningBorder),
      success: l(success, other.success),
      successAccent: l(successAccent, other.successAccent),
      danger: l(danger, other.danger),
      warning: l(warning, other.warning),
      cardShadow: l(cardShadow, other.cardShadow),
      modalScrim: l(modalScrim, other.modalScrim),
      dialogBarrier: l(dialogBarrier, other.dialogBarrier),
      sheetHandle: l(sheetHandle, other.sheetHandle),
      qrFrame: l(qrFrame, other.qrFrame),
      onPrimary: l(onPrimary, other.onPrimary),
      tabTitleText: l(tabTitleText, other.tabTitleText),
      navPill: l(navPill, other.navPill),
      navInactive: l(navInactive, other.navInactive),
      secondaryButtonText: l(secondaryButtonText, other.secondaryButtonText),
      receiptTextPrimary: l(receiptTextPrimary, other.receiptTextPrimary),
      receiptTextSecondary: l(receiptTextSecondary, other.receiptTextSecondary),
      receiptSuccessText: l(receiptSuccessText, other.receiptSuccessText),
      receiptSuccessBg: l(receiptSuccessBg, other.receiptSuccessBg),
      receiptBrandBg: l(receiptBrandBg, other.receiptBrandBg),
      receiptSecondaryFill: l(receiptSecondaryFill, other.receiptSecondaryFill),
      receiptSecondaryBorder:
          l(receiptSecondaryBorder, other.receiptSecondaryBorder),
      signupProgressInactive:
          l(signupProgressInactive, other.signupProgressInactive),
      signupProgressLabel: l(signupProgressLabel, other.signupProgressLabel),
      errorBannerBg: l(errorBannerBg, other.errorBannerBg),
      errorBannerBorder: l(errorBannerBorder, other.errorBannerBorder),
      errorBannerText: l(errorBannerText, other.errorBannerText),
      qrModule: l(qrModule, other.qrModule),
      receiptSeparator: l(receiptSeparator, other.receiptSeparator),
      navShadow: l(navShadow, other.navShadow),
      dangerButtonFill: l(dangerButtonFill, other.dangerButtonFill),
      payoutCancelFill: l(payoutCancelFill, other.payoutCancelFill),
      dangerActionText: l(dangerActionText, other.dangerActionText),
      dialogShadow: l(dialogShadow, other.dialogShadow),
      scholarshipSupportText:
          l(scholarshipSupportText, other.scholarshipSupportText),
      scholarshipAllowanceBg:
          l(scholarshipAllowanceBg, other.scholarshipAllowanceBg),
      scholarshipAllowanceLabel:
          l(scholarshipAllowanceLabel, other.scholarshipAllowanceLabel),
      scholarshipAllowanceValue:
          l(scholarshipAllowanceValue, other.scholarshipAllowanceValue),
      scholarshipDetailBody:
          l(scholarshipDetailBody, other.scholarshipDetailBody),
    );
  }
}

extension AppColorsContext on BuildContext {
  /// Theme-aware colors: `context.colors.surface`.
  AppColors get colors {
    final theme = Theme.of(this);
    return theme.extension<AppColors>() ??
        (theme.brightness == Brightness.dark
            ? AppColors.dark
            : AppColors.light);
  }
}

/// Central design tokens matching the Figma mockups.
class AppTheme {
  // Brand colors (identical in light & dark)
  static const Color primaryBlue = Color(0xFF1E5AA8);
  static const Color primaryBlueDark = Color(0xFF14467F);
  static const Color accentGold = Color(0xFFD9A441);
  static const Color accentGoldLight = Color(0xFFEFD9A7);
  static const Color textMuted = Color(0xFF6B7686);
  static const Color successGreen = Color(0xFF1FB886);
  static const Color dangerRed = Color(0xFFE15A5A);
  static const Color warningAmber = Color(0xFFF0A020);

  // Light-theme values kept for backwards compatibility. For anything that
  // must adapt to dark mode use `context.colors` instead.
  static const Color background = Color(0xFFF5F7FA);
  static const Color cardWhite = Color(0xFFFFFFFF);
  static const Color textDark = Color(0xFF1A2530);
  static const Color successGreenBg = Color(0xFFE5F8F0);
  static const Color dangerRedBg = Color(0xFFFDECEC);
  static const Color warningAmberBg = Color(0xFFFFF6E3);

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  /// Kept so existing references to `AppTheme.theme` still work.
  static ThemeData get theme => light;

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final c = isDark ? AppColors.dark : AppColors.light;

    final scheme = ColorScheme.fromSeed(
      seedColor: primaryBlue,
      brightness: brightness,
      primary: c.primary,
      secondary: accentGold,
      surface: c.surface,
    ).copyWith(
      onPrimary: c.onPrimary,
    );

    // IMPORTANT: pass the brightness-matching base text theme, otherwise
    // GoogleFonts falls back to the light theme's dark text colors.
    final baseText =
        ThemeData(brightness: brightness, useMaterial3: true).textTheme;

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: c.background,
      dividerColor: c.divider,
      textTheme: GoogleFonts.interTextTheme(baseText),
      extensions: [c],
    );

    return base.copyWith(
      appBarTheme: AppBarTheme(
        backgroundColor: c.surface,
        elevation: 0,
        centerTitle: true,
        toolbarHeight: 56,
        iconTheme: IconThemeData(color: c.textPrimary),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: c.surface,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
          systemNavigationBarColor: c.background,
          systemNavigationBarIconBrightness:
              isDark ? Brightness.light : Brightness.dark,
          systemNavigationBarDividerColor: c.border,
        ),
        titleTextStyle: GoogleFonts.inter(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: c.textPrimary,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        hintStyle: GoogleFonts.inter(color: c.hint, fontSize: 14),
        constraints: const BoxConstraints(minHeight: 50),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: c.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: c.brand, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: c.dangerBorder),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: c.dangerBorder, width: 2),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        modalBarrierColor: isDark ? Colors.black.withValues(alpha: .6) : null,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        barrierColor: isDark ? Colors.black.withValues(alpha: .6) : null,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: c.brand,
          foregroundColor: c.onPrimary,
          minimumSize: const Size.fromHeight(56),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// Section label like "QUICK ACCESS", "RECENT ACTIVITY".
class SectionLabel extends StatelessWidget {
  final String text;
  final Widget? trailing;
  final Color? labelColor;
  final double fontSize;
  final double letterSpacing;
  const SectionLabel(
    this.text, {
    super.key,
    this.trailing,
    this.labelColor,
    this.fontSize = 12,
    this.letterSpacing = 1.1,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              letterSpacing: letterSpacing,
              color: labelColor ?? context.colors.hint,
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}
