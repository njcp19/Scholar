import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/app_state.dart';
import '../../services/wallet_service.dart';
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

  Widget _statusChip(AllowanceClaim claim) {
    if (claim.isReceived) {
      return const StatusChip(
        'Received',
        color: Color(0xFF0F6B45),
        bg: Color(0xFFE3F6EC),
        borderRadius: 99,
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        fontSize: 12,
        letterSpacing: 0,
      );
    }
    if (claim.isVoided) {
      return const StatusChip(
        'Cancelled',
        color: Color(0xFFA32117),
        bg: Color(0xFFFDE8E6),
        borderRadius: 99,
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        fontSize: 12,
        letterSpacing: 0,
      );
    }
    return const StatusChip(
      'Waiting for scan',
      color: Color(0xFF7A4E00),
      bg: Color(0xFFFFF1D0),
      borderRadius: 99,
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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

  Widget _summaryCard() {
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
      backgroundColor: Colors.white,
      borderColor: const Color(0xFFE3E8EF),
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
                      style: const TextStyle(
                        color: Color(0xFF1B2433),
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${event.programName} - $date',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF5B6678),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusChip(
                _statusLabel,
                color: _allReceived
                    ? const Color(0xFF0F6B45)
                    : const Color(0xFF7A4E00),
                bg: _allReceived
                    ? const Color(0xFFE3F6EC)
                    : const Color(0xFFFFF1D0),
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
                background: const Color(0xFFFFF3D6),
                labelColor: const Color(0xFF7A4E00),
                valueColor: const Color(0xFF4A2F00),
              ),
              const SizedBox(width: 10),
              _moneyTile(
                label: 'TOTAL',
                value: 'PHP ${fmtPhp(total)}',
                background: const Color(0xFFE8F0FB),
                labelColor: const Color(0xFF174A8C),
                valueColor: const Color(0xFF123F86),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: const Color(0xFFE3E8EF),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(Color(0xFF0F7B4F)),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$_receivedCount of ${event.recipientCount} received',
            style: const TextStyle(
              color: Color(0xFF5B6678),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _roster() {
    return AppCard(
      radius: 24,
      shadow: false,
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 16),
      backgroundColor: Colors.white,
      borderColor: const Color(0xFFE3E8EF),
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
                          style: const TextStyle(
                            color: Color(0xFF1B2433),
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        _statusChip(_claims[index]),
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
                        style: const TextStyle(
                          color: Color(0xFF1B2433),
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
                        foregroundColor: const Color(0xFFA32117),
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
              const Divider(
                height: 1,
                thickness: 1,
                color: Color(0xFFEEF1F6),
              ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (context.watch<AppState>().user?.role != UserRole.admin) {
      return const Scaffold(
        backgroundColor: Color(0xFFF5F7FA),
        body: Center(child: Text('This page is available to admins only.')),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 20),
          child: Material(
            color: Colors.white,
            shape: const CircleBorder(
              side: BorderSide(color: Color(0xFFE3E8EF)),
            ),
            child: IconButton(
              onPressed: () => Navigator.maybePop(context),
              tooltip: 'Back',
              constraints: const BoxConstraints.tightFor(width: 44, height: 44),
              padding: EdgeInsets.zero,
              icon: const Icon(
                AppIcons.back,
                color: Color(0xFF1B2433),
                size: 20,
              ),
            ),
          ),
        ),
        title: const Text(
          'Payout event',
          style: TextStyle(
            color: Color(0xFF1B2433),
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: const [SizedBox(width: 44)],
        centerTitle: true,
        backgroundColor: const Color(0xFFF5F7FA),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: _loadClaims,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            _summaryCard(),
            if (_hasWaitingClaims) ...[
              const SizedBox(height: 12),
              PrimaryButton(
                label: 'Show event QR',
                onPressed: _showEventQr,
                minHeight: 52,
                borderRadius: 16,
                fontSize: 15,
                backgroundColor: const Color(0xFF1E5AA8),
                foregroundColor: Colors.white,
              ),
            ],
            const SizedBox(height: 14),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'ROSTER',
                style: TextStyle(
                  color: Color(0xFF5B6678),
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
              _roster()
            else if (_error == null)
              const AppCard(
                radius: 24,
                shadow: false,
                padding: EdgeInsets.all(20),
                backgroundColor: Colors.white,
                borderColor: Color(0xFFE3E8EF),
                child: Text(
                  'No scholars in this payout event.',
                  style: TextStyle(color: Color(0xFF5B6678), fontSize: 14),
                ),
              ),
            const SizedBox(height: 8),
            const Text(
              'Cancelling returns the amount to the fund and the program budget.',
              style: TextStyle(
                color: Color(0xFF5B6678),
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
