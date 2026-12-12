import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_icons.dart';
import '../../widgets/widgets.dart';

class ProgramPayoutQrScreen extends StatefulWidget {
  final String batchId;
  final String programName;
  final String title;
  final double amountPerScholar;
  final List<String> recipientNames;
  final String eventToken;

  const ProgramPayoutQrScreen({
    super.key,
    required this.batchId,
    required this.programName,
    required this.title,
    required this.amountPerScholar,
    required this.recipientNames,
    required this.eventToken,
  });

  @override
  State<ProgramPayoutQrScreen> createState() => _ProgramPayoutQrScreenState();
}

class _ProgramPayoutQrScreenState extends State<ProgramPayoutQrScreen> {
  List<AllowanceClaim> _claims = const [];
  Timer? _statusRefresh;
  bool _loadingStatuses = true;
  bool _refreshInProgress = false;
  String? _statusError;

  @override
  void initState() {
    super.initState();
    _loadStatuses();
    _statusRefresh = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _loadStatuses(),
    );
  }

  @override
  void dispose() {
    _statusRefresh?.cancel();
    super.dispose();
  }

  Future<void> _loadStatuses() async {
    if (_refreshInProgress) return;
    _refreshInProgress = true;
    try {
      final claims = await context
          .read<AppState>()
          .wallet
          .getClaimsForBatch(widget.batchId);
      if (!mounted) return;
      setState(() {
        _claims = claims;
        _statusError = null;
        _loadingStatuses = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _statusError =
            'Could not refresh recipient statuses. Pull down to try again.';
        _loadingStatuses = false;
      });
    } finally {
      _refreshInProgress = false;
    }
  }

  Map<String, List<AllowanceClaim>> _claimsByName() {
    final claimsByName = <String, List<AllowanceClaim>>{};
    for (final claim in _claims) {
      claimsByName.putIfAbsent(claim.scholarName, () => []).add(claim);
    }
    return claimsByName;
  }

  Widget _statusChip(BuildContext context, AllowanceClaim? claim) {
    final colors = context.colors;
    if (claim == null) {
      return StatusChip(
        'Status unavailable',
        color: colors.textBody,
        bg: colors.borderSoft,
        borderRadius: 99,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        fontSize: 11,
        letterSpacing: 0,
      );
    }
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

  Widget _recipientRows(BuildContext context) {
    final colors = context.colors;
    final claimsByName = _claimsByName();
    return Column(
      children: [
        for (var index = 0; index < widget.recipientNames.length; index++) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.recipientNames[index],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                _statusChip(
                  context,
                  claimsByName[widget.recipientNames[index]]?.isNotEmpty == true
                      ? claimsByName[widget.recipientNames[index]]!.removeAt(0)
                      : null,
                ),
              ],
            ),
          ),
          if (index < widget.recipientNames.length - 1)
            Divider(
              height: 1,
              thickness: 1,
              color: colors.borderSoft,
            ),
        ],
      ],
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

    final eventQr = AllowanceClaim(
      id: widget.batchId,
      batchId: widget.batchId,
      batchTitle: widget.title,
      scholarId: '',
      scholarName: widget.programName,
      amount: widget.amountPerScholar,
      token: widget.eventToken,
    );
    final receivedCount = _claims.where((claim) => claim.isReceived).length;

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
          'Payout QR',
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
        onRefresh: _loadStatuses,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            AppCard(
              radius: 28,
              shadow: false,
              padding: const EdgeInsets.all(20),
              backgroundColor: colors.surface,
              borderColor: colors.border,
              child: Column(
                children: [
                  Text(
                    widget.programName,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.brandTintText,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'PHP ${fmtPhp(widget.amountPerScholar)} per scholar - '
                    '${widget.recipientNames.length} recipients',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: colors.receiptTextSecondary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ClaimQrPanel(
                    claim: eventQr,
                    size: 212,
                    showToken: false,
                    frameRadius: 18,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Show this QR at the office',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Scholars scan it with the app. Only the administrator '
                    'can see this QR.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: colors.textBody,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(
                  'ROSTER',
                  style: TextStyle(
                    color: colors.receiptTextSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .78,
                  ),
                ),
                const Spacer(),
                Text(
                  _loadingStatuses && _claims.isEmpty
                      ? 'Loading…'
                      : '$receivedCount of ${widget.recipientNames.length} '
                          'received',
                  style: TextStyle(
                    color: colors.successText,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_statusError != null) ...[
              ErrorCard(
                message: _statusError!,
                onRetry: _loadStatuses,
              ),
              const SizedBox(height: 8),
            ],
            AppCard(
              radius: 22,
              shadow: false,
              padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 16),
              backgroundColor: colors.surface,
              borderColor: colors.border,
              child: _loadingStatuses && _claims.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : _recipientRows(context),
            ),
          ],
        ),
      ),
    );
  }
}
