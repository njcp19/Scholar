import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class SignupErrorBanner extends StatelessWidget {
  final String message;

  const SignupErrorBanner(this.message, {super.key});

  @override
  Widget build(BuildContext context) {
    const color = Color(0xFFA32117);
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFFDE8E6),
          border: Border.all(color: const Color(0xFFF2B8B2)),
          borderRadius: BorderRadius.circular(16),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline, color: color, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                maxLines: 3,
                overflow: TextOverflow.clip,
                style: GoogleFonts.inter(
                  color: color,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
