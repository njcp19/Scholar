import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/app_icons.dart';
import '../widgets/shell_tab_controller.dart';

class NotOnPayoutListScreen extends StatelessWidget {
  final ShellTabController? shellController;

  const NotOnPayoutListScreen({super.key, this.shellController});

  void _scanAgain(BuildContext context) {
    Navigator.maybePop(context);
  }

  void _backToHome(BuildContext context) {
    Navigator.popUntil(context, (route) => route.isFirst);
    shellController?.select(0);
  }

  Widget _topBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
      child: SizedBox(
        height: 44,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 44),
              child: Text(
                'Scan QR',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Material(
                color: context.colors.surface,
                shape: CircleBorder(
                  side: BorderSide(color: context.colors.border),
                ),
                child: IconButton(
                  onPressed: () => _scanAgain(context),
                  tooltip: 'Back',
                  constraints:
                      const BoxConstraints.tightFor(width: 44, height: 44),
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    AppIcons.back,
                    color: context.colors.textPrimary,
                    size: 20,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _instructionStep(
    BuildContext context,
    String number,
    String text,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: context.colors.brandTint,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(
            number,
            style: TextStyle(
              color: context.colors.brand,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: context.colors.textPrimary,
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }

  Widget _content(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(0, 64, 0, 180),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: context.colors.warningBg,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(
                  AppIcons.warning,
                  color: context.colors.warningText,
                  size: 42,
                ),
              ),
              const SizedBox(height: 22),
              Text(
                'You are not on this payout list.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Please check with the office.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.colors.textBody,
                  fontSize: 15,
                  height: 1.55,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: context.colors.surface,
              border: Border.all(color: context.colors.borderSoft),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'WHAT TO DO',
                  style: TextStyle(
                    color: context.colors.textBody,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .96,
                  ),
                ),
                const SizedBox(height: 10),
                _instructionStep(
                  context,
                  '1',
                  'Check that you scanned the QR for your own program.',
                ),
                const SizedBox(height: 10),
                _instructionStep(
                  context,
                  '2',
                  'If it still does not work, ask the office to check your roster.',
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _pinnedActions(BuildContext context) {
    return Positioned(
      left: 20,
      right: 20,
      bottom: 0,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: () => _scanAgain(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.colors.brand,
                    foregroundColor: context.colors.onPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Scan again',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton(
                  onPressed: () => _backToHome(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.colors.brand,
                    backgroundColor: context.colors.surface,
                    side: BorderSide(color: context.colors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: Text(
                    'Back to Home',
                    style: TextStyle(
                      color: context.colors.brand,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Column(
              children: [
                _topBar(context),
                Expanded(child: _content(context)),
              ],
            ),
            _pinnedActions(context),
          ],
        ),
      ),
    );
  }
}
