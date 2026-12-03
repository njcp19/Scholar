import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/app_state.dart';
import '../../services/wallet_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_icons.dart';
import '../../widgets/destructive_confirm_dialog.dart';
import '../../widgets/widgets.dart';
import '../fingerprint_screen.dart';
import 'program_payout_qr_screen.dart';

class PayoutEventSummary {
  final String batchId;
  final String programName;
  final String title;
  final DateTime? distributionDate;
  final double amountPerScholar;
  final int recipientCount;

  const PayoutEventSummary({
    required this.batchId,
    required this.programName,
    required this.title,
    required this.distributionDate,
    required this.amountPerScholar,
    required this.recipientCount,
  });

  factory PayoutEventSummary.fromMap(Map<String, dynamic> row) {
    final rawDate = row['distribution_date'];
    return PayoutEventSummary(
      batchId: row['id'].toString(),
      programName:
          (row['program_name'] ?? row['program'] ?? 'Program').toString(),
      title: (row['title'] ?? 'Allowance batch').toString(),
      distributionDate: rawDate is DateTime
          ? rawDate.toLocal()
          : rawDate == null
              ? null
              : DateTime.tryParse(rawDate.toString())?.toLocal(),
      amountPerScholar: ((row['amount_per_scholar'] ?? 0) as num).toDouble(),
      recipientCount: ((row['recipient_count'] ?? 0) as num).toInt(),
    );
  }
}

class PayoutEventDetailScreen extends StatefulWidget {
  final PayoutEventSummary event;

  const PayoutEventDetailScreen({super.key, required this.event});

  @override
  State<PayoutEventDetailScreen> createState() =>
      _PayoutEventDetailScreenState();
}

class _PayoutEventDetailScreenState extends State<PayoutEventDetailScreen> {
  List<AllowanceClaim> _claims = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadClaims();
  }

  Future<void> _loadClaims() async {
    try {
      final claims = await context
          .read<AppState>()
          .wallet
          .getClaimsForBatch(widget.event.batchId);
      if (!mounted) return;
      setState(() {
        _claims = claims;
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load this payout roster. Pull down to retry.';
        _loading = false;
      });
    }
  }

  int get _receivedCount => _claims.where((claim) => claim.isReceived).length;

  bool get _hasWaitingClaims => _claims.any((claim) => claim.isPending);

  bool get _allReceived =>
      _claims.isNotEmpty &&
      _claims.length >= widget.event.recipientCount &&
      _claims.every((claim) => claim.isReceived);

  String get _statusLabel => _allReceived ? 'Received' : 'In progress';

  Future<void> _showEventQr() async {
    try {
      final token = await context
          .read<AppState>()
          .wallet
          .getPayoutEventToken(widget.event.batchId);
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ProgramPayoutQrScreen(
            batchId: widget.event.batchId,
            programName: widget.event.programName,
            title: widget.event.title,
            amountPerScholar: widget.event.amountPerScholar,
            recipientNames: _claims.map((claim) => claim.scholarName).toList(),
            eventToken: token,
          ),
        ),
      );
      await _loadClaims();
    } catch (error) {
      if (mounted) {
        showMsg(
          context,
          error is WalletException
              ? error.message
              : 'Could not load this payout event QR.',
          error: true,
        );
      }
    }
  }

  Future<void> _cancelClaim(AllowanceClaim claim) async {
    await DestructiveConfirmDialog.showPayoutCancellation(
      context,
      title: 'Cancel this payout?',
      message: 'PHP ${fmtPhp(claim.amount)} for ${claim.scholarName} will be '
          'cancelled. The amount returns to the fund and to the program budget. '
          'This cannot be undone. Their QR code will stop working.',
      semanticsLabel: 'Cancel payout confirmation',
      onConfirm: () => _confirmCancel(claim),
    );
  }

  Future<bool> _confirmCancel(AllowanceClaim claim) async {
    if (!mounted) return false;
    final state = context.read<AppState>();
    if (!state.fingerprintRegistered) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => const FingerprintScreen(required: true),
        ),
      );
      if (!mounted || !state.fingerprintRegistered) return false;
    }
    final verified = await state.verifyFingerprint(
      'Cancel the PHP ${fmtPhp(claim.amount)} payout for ${claim.scholarName}?',
    );
    if (!mounted) return false;
    if (!verified) {
      showMsg(
        context,
        'Biometrics not verified. Payout not cancelled.',
        error: true,
      );
      return false;
    }
    try {
      await context.read<AppState>().wallet.voidClaim(claim.id);
      if (!mounted) return false;
      showMsg(context, 'Payout cancelled.');
      await _loadClaims();
      return true;
    } on ClaimNotPendingException {
      if (!mounted) return false;
      showMsg(
        context,
        'This Payout is no longer waiting. Refresh the list and try again.',
        error: true,
      );
      await _loadClaims();
      return false;
    } catch (_) {
      if (mounted) {
        showMsg(context, 'Could not cancel this Payout. Please try again.',
            error: true);
      }
      return false;
    }
  }

  Widget _statusChip(BuildContext context, AllowanceClaim claim) {
    final colors = context.colors;
    if (claim.isReceived) {
      return StatusChip(
        'Received',
        color: colors.successText,
        bg: colors.successBg,
        borderRadius: 99,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        fontSize: 12,
        letterSpacing: 0,
      );
    }
    if (claim.isVoided) {
      return StatusChip(
        'Cancelled',
        color: colors.dangerText,
        bg: colors.dangerBg,
        borderRadius: 99,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        fontSize: 12,
        letterSpacing: 0,
      );
    }
    return StatusChip(
      'Waiting for scan',
      color: colors.warningText,
      bg: colors.warningBg,
      borderRadius: 99,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      fontSize: 12,
      letterSpacing: 0,
    );
  }

  Widget _moneyTile({
    required String label,
    required String value,
    required Color background,
    required Color labelColor,
    required Color valueColor,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: labelColor,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                maxLines: 1,
                style: TextStyle(
                  color: valueColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryCard(BuildContext context) {
    final colors = context.colors;
    final event = widget.event;
    final date = event.distributionDate == null
        ? '—'
        : DateFormat('MMM d, yyyy').format(event.distributionDate!);
    final total = event.amountPerScholar * event.recipientCount;
    final progress = event.recipientCount == 0
        ? 0.0
        : (_receivedCount / event.recipientCount).clamp(0.0, 1.0);
    return AppCard(
      radius: 24,
      shadow: false,
      padding: const EdgeInsets.all(16),
      backgroundColor: colors.surface,
      borderColor: colors.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${event.programName} - $date',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.receiptTextSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusChip(
                _statusLabel,
                color: _allReceived ? colors.successText : colors.warningText,
                bg: _allReceived ? colors.successBg : colors.warningBg,
                borderRadius: 99,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                fontSize: 12,
                letterSpacing: 0,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _moneyTile(
                label: 'PER SCHOLAR',
                value: 'PHP ${fmtPhp(event.amountPerScholar)}',
                background: colors.warningBg,
                labelColor: colors.warningText,
                valueColor: colors.textPrimary,
              ),
              const SizedBox(width: 10),
              _moneyTile(
                label: 'TOTAL',
                value: 'PHP ${fmtPhp(total)}',
                background: colors.receiptBrandBg,
                labelColor: colors.brandTintText,
                valueColor: colors.brandTintText,
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: colors.border,
              valueColor: AlwaysStoppedAnimation<Color>(colors.success),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$_receivedCount of ${event.recipientCount} received',
            style: TextStyle(
              color: colors.receiptTextSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _roster(BuildContext context) {
    final colors = context.colors;
    return AppCard(
      radius: 24,
      shadow: false,
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 16),
      backgroundColor: colors.surface,
      borderColor: colors.border,
      child: Column(
        children: [
          for (var index = 0; index < _claims.length; index++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _claims[index].scholarName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        _statusChip(context, _claims[index]),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 104),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        'PHP ${fmtPhp(_claims[index].amount)}',
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  if (_claims[index].isPending) ...[
                    const SizedBox(width: 4),
                    TextButton(
                      onPressed: () => _cancelClaim(_claims[index]),
                      style: TextButton.styleFrom(
                        foregroundColor: colors.dangerText,
                        minimumSize: const Size(48, 48),
                        padding: EdgeInsets.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        textStyle: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ],
                ],
              ),
            ),
            if (index < _claims.length - 1)
              Divider(
                height: 1,
                thickness: 1,
                color: colors.borderSoft,
              ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    if (context.watch<AppState>().user?.role != UserRole.admin) {
      return Scaffold(
        backgroundColor: colors.background,
        body:
            const Center(child: Text('This page is available to admins only.')),
      );
    }

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 20),
          child: Material(
            color: colors.surface,
            shape: CircleBorder(side: BorderSide(color: colors.border)),
            child: IconButton(
              onPressed: () => Navigator.maybePop(context),
              tooltip: 'Back',
              constraints: const BoxConstraints.tightFor(width: 44, height: 44),
              padding: EdgeInsets.zero,
              icon: Icon(
                AppIcons.back,
                color: colors.textPrimary,
                size: 20,
              ),
            ),
          ),
        ),
        title: Text(
          'Payout event',
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: const [SizedBox(width: 44)],
        centerTitle: true,
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: _loadClaims,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            _summaryCard(context),
            if (_hasWaitingClaims) ...[
              const SizedBox(height: 12),
              PrimaryButton(
                label: 'Show event QR',
                onPressed: _showEventQr,
                minHeight: 52,
                borderRadius: 16,
                fontSize: 15,
                backgroundColor: colors.brand,
                foregroundColor: colors.onPrimary,
              ),
            ],
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'ROSTER',
                style: TextStyle(
                  color: colors.receiptTextSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: .72,
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (_error != null) ...[
              ErrorCard(message: _error!, onRetry: _loadClaims),
              const SizedBox(height: 8),
            ],
            if (_loading && _claims.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_claims.isNotEmpty)
              _roster(context)
            else if (_error == null)
              AppCard(
                radius: 24,
                shadow: false,
                padding: const EdgeInsets.all(20),
                backgroundColor: colors.surface,
                borderColor: colors.border,
                child: Text(
                  'No scholars in this payout event.',
                  style: TextStyle(
                    color: colors.receiptTextSecondary,
                    fontSize: 14,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Text(
              'Cancelling returns the amount to the fund and the program budget.',
              style: TextStyle(
                color: colors.receiptTextSecondary,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
