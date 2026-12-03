import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scholar_wallet/models/models.dart';
import 'package:scholar_wallet/theme/app_theme.dart';
import 'package:scholar_wallet/widgets/destructive_confirm_dialog.dart';
import 'package:scholar_wallet/widgets/receipt_layout.dart';
import 'package:scholar_wallet/widgets/signup_error_banner.dart';
import 'package:scholar_wallet/widgets/signup_progress.dart';
import 'package:scholar_wallet/widgets/widgets.dart';

void main() {
  testWidgets('shared widgets render under a dark theme without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final theme = ThemeData.dark().copyWith(
      scaffoldBackgroundColor: AppColors.dark.background,
    );
    final searchController = TextEditingController();
    final inputController = TextEditingController();
    addTearDown(searchController.dispose);
    addTearDown(inputController.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(1.3),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const TabTitle(title: 'Dark theme title'),
                const AppCard(child: Text('Dark surface card')),
                const SizedBox(height: 12),
                const Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    StatusChip('Received'),
                    StatusChip('Pending review'),
                    StatusChip('Cancelled'),
                    StatusChip('2026-27'),
                    StatusChip('No budget'),
                  ],
                ),
                const SizedBox(height: 12),
                const SignupProgress(step: 2, label: 'Details'),
                const SizedBox(height: 12),
                const SignupErrorBanner(
                    'Please review the highlighted fields.'),
                const SizedBox(height: 12),
                PrimaryButton(label: 'Continue', onPressed: () {}),
                const SizedBox(height: 8),
                SecondaryButton(label: 'Back', onPressed: () {}),
                const SizedBox(height: 8),
                SearchField(
                  controller: searchController,
                  hintText: 'Search',
                ),
                const SizedBox(height: 8),
                AppTextField(
                  controller: inputController,
                  labelText: 'Name',
                  hintText: 'Enter name',
                ),
                const SizedBox(height: 12),
                const AppBottomSheet(
                  title: 'Options',
                  child: Text('Sheet content'),
                ),
                const SizedBox(height: 12),
                const ConfirmDialog(
                  title: 'Confirm changes',
                  message: 'Review these changes before continuing.',
                  rows: [
                    ConfirmDialogRow(
                      label: 'Current',
                      currentValue: 'One',
                      newValue: 'Two',
                    ),
                  ],
                  onConfirm: _noop,
                ),
                const SizedBox(height: 12),
                const DestructiveConfirmDialog(
                  title: 'Cancel payout?',
                  message: 'This action cannot be undone.',
                  dismissLabel: 'Keep',
                  confirmLabel: 'Cancel',
                  semanticsLabel: 'Cancel payout confirmation',
                  icon: Icons.warning_amber_rounded,
                ),
                const SizedBox(height: 12),
                const AppSkeletonizer(
                  enabled: true,
                  reduceMotion: true,
                  child: Row(
                    children: [
                      SkeletonCircle(diameter: 32),
                      SizedBox(width: 8),
                      Expanded(child: SkeletonLine()),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ClaimQrPanel(
                  claim: AllowanceClaim(
                    id: 'claim-id',
                    batchId: 'batch-id',
                    batchTitle: 'Batch',
                    scholarId: 'scholar-id',
                    scholarName: 'Scholar',
                    amount: 100,
                    token: 'token',
                  ),
                  size: 100,
                  showToken: false,
                ),
              ],
            ),
          ),
          bottomNavigationBar: AppBottomNav(
            items: AppBottomNavItems.scholar,
            currentIndex: 0,
            onTap: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: const ReceiptLayout(
          heading: 'Receipt',
          caption: 'Payout complete',
          allocationReceipt: true,
          amount: 100,
          rows: [ReceiptDetailRow(label: 'Program', value: 'Example')],
          footer: 'Receipt footer',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

void _noop() {}
