import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../theme/app_theme.dart';
import 'logo_mark.dart';

class AnimatedLogo extends StatelessWidget {
  final double size;

  const AnimatedLogo({super.key, required this.size});

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final logo = LogoMark(size: size);

    final animatedLogo = reduceMotion
        ? logo
        : logo
            .animate()
            .fadeIn(
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOut,
            )
            .scale(
              begin: const Offset(.85, .85),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOut,
            );

    const title = Column(
      children: [
        Text(
          'Scholar',
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            color: AppTheme.primaryBlue,
          ),
        ),
        Text(
          'Wallet',
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            color: AppTheme.accentGold,
          ),
        ),
      ],
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (reduceMotion) logo else animatedLogo,
        const SizedBox(height: 18),
        if (reduceMotion)
          title
        else
          title
              .animate()
              .fadeIn(
                delay: const Duration(milliseconds: 950),
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOut,
              )
              .slideY(
                begin: .12,
                end: 0,
                delay: const Duration(milliseconds: 950),
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOut,
              ),
      ],
    );
  }
}
