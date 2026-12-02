import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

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
                        ? const Color(0xFF1E5AA8)
                        : const Color(0xFFD5DCE7),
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
            color: const Color(0xFF5B6678),
            fontSize: 14,
          ),
        ),
      ],
    );
  }
}
