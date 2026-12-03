import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';

class SignupProgress extends StatelessWidget {
  final int step;
  final String label;

  const SignupProgress({
    super.key,
    required this.step,
    required this.label,
  }) : assert(step >= 1 && step <= 5);

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (var index = 0; index < 5; index++) ...[
              if (index > 0) const SizedBox(width: 6),
              Expanded(
                child: Container(
                  key: ValueKey('signup-progress-segment-${index + 1}'),
                  height: 6,
                  decoration: BoxDecoration(
                    color: index < step
                        ? colors.primary
                        : colors.signupProgressInactive,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Step $step of 5 - $label',
          style: GoogleFonts.inter(
            color: colors.signupProgressLabel,
            fontSize: 14,
          ),
        ),
      ],
    );
  }
}
