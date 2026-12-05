import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/app_icons.dart';
import '../widgets/shell_tab_controller.dart';
import '../widgets/widgets.dart';
import 'payout_receipt_screen.dart';
import 'scan_claim_screen.dart';

/// Scholar: every allowance payout issued to them — waiting to be received,
/// received, or cancelled. Tapping a waiting payout opens the scanner.
class ClaimsScreen extends StatefulWidget {
  final bool embedded;

  const ClaimsScreen({super.key, this.embedded = false});

  @override
  State<ClaimsScreen> createState() => _ClaimsScreenState();
}

class _ClaimsNoStretchScrollBehavior extends MaterialScrollBehavior {
  const _ClaimsNoStretchScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      child;
}

class _ClaimsScreenState extends State<ClaimsScreen> {
  List<AllowanceClaim> _claims = [];
  bool _hasLoaded = false;
  String? _loadError;
  bool _offline = false;
  ShellTabController? _tabController;
  String _selectedFilter = 'All';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _tabController?.removeListener(_onTabChanged);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.embedded) return;
    final controller = context.read<ShellTabController>();
    if (_tabController != controller) {
      _tabController?.removeListener(_onTabChanged);
      _tabController = controller..addListener(_onTabChanged);
    }
  }

  void _onTabChanged() {
    if (_tabController?.selectedIndex == 2) _load();
  }

  Future<void> _load() async {
    try {
      final state = context.read<AppState>();
      final claims = await state.wallet.getMyClaims(state.user!.id);
      if (!mounted) return;
      setState(() {
        _claims = claims;
        _loadError = null;
        _offline = false;
        _hasLoaded = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError =
            'Could not load payouts. Check your connection and try again.';
        _offline = isOfflineLoadError(error);
        _hasLoaded = true;
      });
    }
  }

  Future<void> _retry() async {
    setState(() {
      _loadError = null;
      _offline = false;
    });
    await _load();
  }

  Future<void> _openScanner() async {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ScanClaimScreen(
          shellController:
              widget.embedded ? context.read<ShellTabController>() : null,
        ),
      ),
    );
    if (ok == true) _load();
  }

  Widget _topBar() {
    return const Padding(
      padding: EdgeInsets.fromLTRB(20, 28, 20, 0),
      child: TabTitle(title: 'My Payouts'),
    );
  }

  Widget _filterChip(String label) {
    final selected = _selectedFilter == label;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? context.colors.brand : context.colors.surface,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? context.colors.brand : context.colors.border,
          ),
        ),
        child: InkWell(
          onTap: () => setState(() => _selectedFilter = label),
          customBorder: const StadiumBorder(),
          child: SizedBox(
            height: 40,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      color: selected
                          ? context.colors.onPrimary
                          : context.colors.tabTitleText,
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _filterBar() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Expanded(child: _filterChip('All')),
          const SizedBox(width: 8),
          Expanded(child: _filterChip('Waiting')),
          const SizedBox(width: 8),
          Expanded(child: _filterChip('Received')),
        ],
      ),
    );
  }

  Widget _skeleton() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 92),
      children: [
        const SkeletonCard(
          radius: 22,
          padding: EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBox(width: 150, height: 28, radius: 14),
              SizedBox(height: 10),
              SkeletonLine(width: 190, height: 26),
              SizedBox(height: 6),
              SkeletonLine(width: 160, height: 13),
              SizedBox(height: 10),
              SkeletonLine(width: 250, height: 13),
              SizedBox(height: 12),
              SkeletonBox(height: 52, radius: 16),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const SkeletonLine(width: 90, height: 12),
        const SizedBox(height: 8),
        SkeletonCard(
          radius: 22,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          child: Column(
            children: [
              for (var index = 0; index < 2; index++) ...[
                if (index > 0)
                  Divider(height: 1, color: context.colors.borderSoft),
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SkeletonLine(width: 138, height: 14),
                          SizedBox(height: 6),
                          SkeletonLine(width: 180, height: 12),
                          SizedBox(height: 8),
                          SkeletonBox(width: 84, height: 24, radius: 12),
                        ],
                      ),
                    ),
                    SizedBox(width: 12),
                    SkeletonLine(width: 110, height: 14),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _emptyState() {
    return AppCard(
      radius: 22,
      shadow: false,
      backgroundColor: context.colors.surface,
      borderColor: context.colors.border,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: context.colors.receiptBrandBg,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              AppIcons.qrScan,
              color: context.colors.brand,
              size: 32,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'No payouts yet',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.colors.tabTitleText,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'The admin will generate a QR code when the allowance is released.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.colors.receiptTextSecondary,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _waitingCard(AllowanceClaim claim, String? programName) {
    final date = claim.distributionDate ?? claim.issuedAt;
    final amount = fmtPhp(claim.amount);
    return AppCard(
      key: ValueKey('payout-card-${claim.id}'),
      radius: 22,
      shadow: false,
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFFF6DD), Color(0xFFFBE7B0)],
      ),
      borderColor: context.colors.goldTintBorder,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: StatusChip(
                  'Waiting for scan',
                  color: context.colors.warningText,
                  bg: context.colors.warningBg,
                  borderColor: context.colors.warningBorder,
                  borderRadius: 12,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  fontSize: 12,
                  letterSpacing: 0,
                ),
              ),
              const Spacer(),
              if (date != null)
                Text(
                  DateFormat('MMM d').format(date.toLocal()),
                  style: TextStyle(
                    color: context.colors.onGold,
                    fontSize: 12,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            claim.batchTitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: context.colors.tabTitleText,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Semantics(
                container: true,
                label: 'PHP $amount',
                excludeSemantics: true,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      'PHP',
                      style: TextStyle(
                        color: context.colors.tabTitleText,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      amount,
                      style: TextStyle(
                        color: context.colors.tabTitleText,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (programName != null && programName.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              programName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.colors.onGold,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            "Go to the office and scan the administrator's QR code to receive this allowance.",
            style: TextStyle(
              color: context.colors.onGold,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _openScanner,
              style: ElevatedButton.styleFrom(
                backgroundColor: context.colors.receiptHeroEnd,
                foregroundColor: context.colors.onHeader,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 0,
              ),
              child: const Text(
                'Scan QR',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _historyRow(AllowanceClaim claim, String? programName) {
    final received = claim.isReceived;
    final cancelled = claim.isVoided;
    final when = claim.distributionDate ?? claim.claimedAt ?? claim.issuedAt;
    final captionParts = <String>[
      if (programName != null && programName.isNotEmpty) programName,
      if (when != null) DateFormat('MMM d').format(when.toLocal()),
    ];
    final amountLabel = cancelled
        ? 'PHP ${fmtPhp(claim.amount)}'
        : '+ PHP ${fmtPhp(claim.amount)}';
    final statusLabel = received ? 'Received' : 'Cancelled';
    final statusColor =
        received ? context.colors.successText : context.colors.dangerText;
    final statusBackground =
        received ? context.colors.receiptSuccessBg : context.colors.dangerBg;

    return KeyedSubtree(
      key: ValueKey('payout-card-${claim.id}'),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: received
              ? () => Navigator.push<void>(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => PayoutReceiptScreen(claim: claim),
                    ),
                  )
              : null,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        claim.batchTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.colors.tabTitleText,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (captionParts.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          captionParts.join(' - '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.colors.receiptTextSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      StatusChip(
                        statusLabel,
                        color: statusColor,
                        bg: statusBackground,
                        borderRadius: 12,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        fontSize: 12,
                        letterSpacing: 0,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 150),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.topRight,
                    child: Semantics(
                      container: true,
                      label: 'PHP ${fmtPhp(claim.amount)}',
                      excludeSemantics: true,
                      child: Text(
                        amountLabel,
                        maxLines: 1,
                        style: TextStyle(
                          color: received
                              ? context.colors.receiptSuccessText
                              : context.colors.textDisabled,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          decoration: cancelled
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _historyCard(
    List<AllowanceClaim> historyClaims,
    String? programName,
  ) {
    return AppCard(
      radius: 22,
      shadow: false,
      backgroundColor: context.colors.surface,
      borderColor: context.colors.border,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: Column(
        children: [
          for (var index = 0; index < historyClaims.length; index++) ...[
            if (index > 0) Divider(height: 1, color: context.colors.borderSoft),
            _historyRow(historyClaims[index], programName),
          ],
        ],
      ),
    );
  }

  Widget _filteredEmptyState() {
    final label = _selectedFilter == 'Waiting'
        ? 'No waiting payouts'
        : 'No received payouts';
    return AppCard(
      radius: 22,
      shadow: false,
      backgroundColor: context.colors.surface,
      borderColor: context.colors.border,
      padding: const EdgeInsets.all(24),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: context.colors.receiptTextSecondary,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final programName = context.watch<AppState>().user?.scholarshipName.trim();
    final waitingClaims = _claims.where((claim) => claim.isPending).toList();
    final historyClaims = _claims.where((claim) => !claim.isPending).toList();
    final showWaiting =
        _selectedFilter == 'All' || _selectedFilter == 'Waiting';
    final showHistory =
        _selectedFilter == 'All' || _selectedFilter == 'Received';
    final visibleWaitingClaims =
        showWaiting ? waitingClaims : const <AllowanceClaim>[];
    final visibleHistoryClaims =
        showHistory ? historyClaims : const <AllowanceClaim>[];

    return Scaffold(
      backgroundColor: context.colors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _topBar(),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _load,
                child: ScrollConfiguration(
                  behavior: const _ClaimsNoStretchScrollBehavior(),
                  child: AppInitialLoadView(
                    firstLoadPending: !_hasLoaded,
                    skeleton: _skeleton(),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: ClampingScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 92),
                      children: [
                        _filterBar(),
                        if (_loadError != null && _claims.isEmpty)
                          ErrorCard(
                            message: _offline
                                ? 'Check your connection and try again. Your balance and payouts are not changed.'
                                : _loadError!,
                            onRetry: _retry,
                            prominent: true,
                            offline: _offline,
                          )
                        else ...[
                          if (_loadError != null) ...[
                            ErrorCard(
                              message: _offline
                                  ? 'Check your connection and try again. Your balance and payouts are not changed.'
                                  : _loadError!,
                              onRetry: _retry,
                              offline: _offline,
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (_claims.isEmpty)
                            _emptyState()
                          else if (visibleWaitingClaims.isEmpty &&
                              visibleHistoryClaims.isEmpty)
                            _filteredEmptyState()
                          else ...[
                            for (var index = 0;
                                index < visibleWaitingClaims.length;
                                index++) ...[
                              _waitingCard(
                                  visibleWaitingClaims[index], programName),
                              if (index < visibleWaitingClaims.length - 1)
                                const SizedBox(height: 14),
                            ],
                            if (visibleHistoryClaims.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              Text(
                                'EARLIER',
                                style: TextStyle(
                                  color: context.colors.receiptTextSecondary,
                                  fontFamily: 'InterTitle',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: .72,
                                ),
                              ),
                              const SizedBox(height: 8),
                              _historyCard(visibleHistoryClaims, programName),
                              const SizedBox(height: 10),
                              Text(
                                'You only see events for your own program.',
                                style: TextStyle(
                                  color: context.colors.receiptTextSecondary,
                                  fontSize: 12,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
