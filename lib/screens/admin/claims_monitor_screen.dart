import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/app_state.dart';
import '../../services/wallet_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_icons.dart';
import '../../widgets/destructive_confirm_dialog.dart';
import '../../widgets/shell_tab_controller.dart';
import '../../widgets/widgets.dart';
import '../fingerprint_screen.dart';
import 'program_payout_qr_screen.dart';

/// Admin: every payout QR ever issued, with its live status.
class ClaimsMonitorScreen extends StatefulWidget {
  final bool embedded;

  const ClaimsMonitorScreen({super.key, this.embedded = false});

  @override
  State<ClaimsMonitorScreen> createState() => _ClaimsMonitorScreenState();
}

class _ClaimsMonitorScreenState extends State<ClaimsMonitorScreen> {
  List<AllowanceClaim> _claims = [];
  Map<String, String> _programNames = {};
  bool _hasLoaded = false;
  String? _error;
  bool _offline = false;
  String _filter = 'all';
  String _query = '';
  final _searchController = TextEditingController();
  ShellTabController? _tabController;

  @override
  void initState() {
    super.initState();
    _load();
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
    if (_tabController?.selectedIndex == 1) _load();
  }

  @override
  void dispose() {
    _tabController?.removeListener(_onTabChanged);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final wallet = context.read<AppState>().wallet;
      final results = await Future.wait<dynamic>([
        wallet.getAllClaims(),
        wallet.getDisbursements(),
      ]);
      final claims = results[0] as List<AllowanceClaim>;
      final events = results[1] as List<Map<String, dynamic>>;
      if (!mounted) return;
      setState(() {
        _claims = claims;
        _programNames = {
          for (final event in events)
            if (event['program_name'] is String &&
                (event['program_name'] as String).trim().isNotEmpty)
              event['id'].toString(): event['program_name'] as String,
        };
        _error = null;
        _offline = false;
        _hasLoaded = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load Payouts. Please try again.';
        _offline = isOfflineLoadError(error);
        _hasLoaded = true;
      });
    }
  }

  Future<void> _retry() async {
    setState(() {
      _error = null;
      _offline = false;
    });
    await _load();
  }

  List<AllowanceClaim> get _visible {
    final query = _query.trim().toLowerCase();
    return _claims.where((claim) {
      final matchesFilter = switch (_filter) {
        'all' => !claim.isVoided,
        'waiting' => claim.isPending,
        'received' => claim.isReceived,
        _ => !claim.isVoided,
      };
      return matchesFilter &&
          (query.isEmpty || claim.scholarName.toLowerCase().contains(query));
    }).toList()
      ..sort((a, b) => _dateFor(b).compareTo(_dateFor(a)));
  }

  DateTime _dateFor(AllowanceClaim claim) =>
      (claim.isReceived ? claim.claimedAt : claim.issuedAt) ??
      claim.issuedAt ??
      claim.distributionDate ??
      DateTime.fromMillisecondsSinceEpoch(0);

  Future<void> _void(AllowanceClaim claim) async {
    await DestructiveConfirmDialog.showPayoutCancellation(
      context,
      title: 'Cancel this payout?',
      message: 'PHP ${fmtPhp(claim.amount)} for ${claim.scholarName} will be '
          'cancelled. The amount returns to the fund and to the program budget. '
          'This cannot be undone. Their QR code will stop working.',
      semanticsLabel: 'Cancel payout confirmation',
      onConfirm: () => _confirmVoid(claim),
    );
  }

  Future<bool> _confirmVoid(AllowanceClaim claim) async {
    if (!mounted) return false;

    // Cancelling a waiting payout requires device biometric confirmation.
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
      _load();
      return true;
    } on ClaimNotPendingException {
      if (!mounted) return false;
      showMsg(
        context,
        'This Payout is no longer waiting. Refresh the list and try again.',
        error: true,
      );
      await _load();
      return false;
    } catch (_) {
      if (mounted) {
        showMsg(context, 'Could not cancel this Payout. Please try again.',
            error: true);
      }
      return false;
    }
  }

  void _showQr(AllowanceClaim claim) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => AppBottomSheet(
        title: 'Payout QR',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              claim.scholarName,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.colors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'PHP ${fmtPhp(claim.amount)}',
              style: TextStyle(
                color: context.colors.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            StatusChip(
              _statusLabel(claim),
              color: _statusColor(claim),
              bg: _statusBackground(claim),
            ),
            const SizedBox(height: 14),
            ClaimQrPanel(claim: claim, size: 210),
            const SizedBox(height: 16),
            if (claim.isPending)
              SecondaryButton(
                label: 'Cancel payout',
                icon: AppIcons.cancel,
                danger: true,
                minHeight: 52,
                borderRadius: 18,
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _void(claim);
                },
              )
            else
              PrimaryButton(
                label: 'Close',
                minHeight: 52,
                borderRadius: 18,
                onPressed: () => Navigator.pop(sheetContext),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _showProgramEventQr(AllowanceClaim claim) async {
    final programName = _programNames[claim.batchId];
    if (programName == null) return;
    try {
      final wallet = context.read<AppState>().wallet;
      final token = await wallet.getPayoutEventToken(claim.batchId);
      if (!mounted) return;
      final recipients =
          _claims.where((item) => item.batchId == claim.batchId).toList();
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ProgramPayoutQrScreen(
            batchId: claim.batchId,
            programName: programName,
            title: claim.batchTitle,
            amountPerScholar: claim.amount,
            recipientNames:
                recipients.map((recipient) => recipient.scholarName).toList(),
            eventToken: token,
          ),
        ),
      );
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

  String _statusLabel(AllowanceClaim claim) => claim.isReceived
      ? 'Received'
      : claim.isVoided
          ? 'Cancelled'
          : 'Waiting for scan';

  Color _statusColor(AllowanceClaim claim) => claim.isReceived
      ? context.colors.successText
      : claim.isVoided
          ? context.colors.dangerText
          : context.colors.warningText;

  Color _statusBackground(AllowanceClaim claim) => claim.isReceived
      ? context.colors.successBg
      : claim.isVoided
          ? context.colors.dangerBg
          : context.colors.warningBg;

  Widget _hero(int receivedCount, double totalPaid) {
    return AppCard(
      radius: 24,
      shadow: false,
      borderColor: Colors.transparent,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [context.colors.header, context.colors.heroGradientEnd],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'TOTAL PAID OUT',
            style: TextStyle(
              color: context.colors.onHeader.withValues(alpha: .9),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: .96,
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Semantics(
                container: true,
                label: 'PHP ${fmtPhp(totalPaid)}',
                excludeSemantics: true,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      'PHP',
                      style: TextStyle(
                        color: context.colors.onHeader,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      fmtPhp(totalPaid),
                      style: TextStyle(
                        color: context.colors.onHeader,
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (receivedCount > 0) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: context.colors.onHeader.withValues(alpha: .14),
                borderRadius: BorderRadius.circular(20),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: context.colors.successAccent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$receivedCount '
                      '${receivedCount == 1 ? 'payout' : 'payouts'} verified by QR',
                      style: TextStyle(
                        color: context.colors.onHeader,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statCard({
    required String label,
    required String value,
    required Color labelColor,
    bool reserved = false,
  }) {
    final hasCurrencyPrefix = value.startsWith('PHP ');
    final amount = hasCurrencyPrefix ? value.substring(4) : value;
    return AppCard(
      radius: 18,
      shadow: false,
      backgroundColor: context.colors.surface,
      borderColor: context.colors.border,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: labelColor,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Semantics(
                container: true,
                label: value,
                excludeSemantics: true,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    if (hasCurrencyPrefix)
                      Text(
                        'PHP',
                        style: TextStyle(
                          color: context.colors.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    if (hasCurrencyPrefix) const SizedBox(width: 4),
                    Text(
                      amount,
                      style: TextStyle(
                        color: context.colors.textPrimary,
                        fontSize: reserved ? 15 : 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String value, String label) {
    final selected = _filter == value;
    return SizedBox(
      height: 40,
      child: ChoiceChip(
        label: Text(
          label,
          style: TextStyle(
            color: selected
                ? context.colors.onPrimary
                : context.colors.textPrimary,
            fontSize: 13,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
        selected: selected,
        showCheckmark: false,
        onSelected: (_) => setState(() => _filter = value),
        padding: EdgeInsets.zero,
        labelPadding: const EdgeInsets.symmetric(horizontal: 18),
        shape: const StadiumBorder(),
        side: BorderSide(
          color: selected ? context.colors.brand : context.colors.border,
        ),
        backgroundColor: context.colors.surface,
        selectedColor: context.colors.brand,
      ),
    );
  }

  DateTime _eventDate(AllowanceClaim claim) =>
      claim.issuedAt ?? claim.distributionDate ?? _dateFor(claim);

  List<_PayoutMonitorSection> _groupedClaims(
    List<AllowanceClaim> claims,
  ) {
    final sections = <String, _PayoutMonitorSection>{};
    final programClaims = <String, List<AllowanceClaim>>{};

    _PayoutMonitorSection sectionFor(DateTime date) {
      final key = DateFormat('MMMM yyyy').format(date.toLocal());
      final section = sections.putIfAbsent(
        key,
        () => _PayoutMonitorSection(date),
      );
      if (date.isAfter(section.date)) section.date = date;
      return section;
    }

    for (final claim in claims) {
      if (_programNames.containsKey(claim.batchId)) {
        programClaims.putIfAbsent(claim.batchId, () => []).add(claim);
      } else {
        sectionFor(_dateFor(claim)).legacyClaims.add(claim);
      }
    }

    for (final entry in programClaims.entries) {
      final eventClaims = _claims
          .where((claim) => claim.batchId == entry.key)
          .toList()
        ..sort((a, b) => _eventDate(a).compareTo(_eventDate(b)));
      final date = eventClaims.isEmpty
          ? _eventDate(entry.value.first)
          : _eventDate(eventClaims.first);
      sectionFor(date).events.add(
            _ProgramPayoutGroup(
              batchId: entry.key,
              date: date,
              claims: entry.value
                ..sort((a, b) => _dateFor(b).compareTo(_dateFor(a))),
            ),
          );
    }

    final result = sections.values.toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    for (final section in result) {
      section.events.sort((a, b) => b.date.compareTo(a.date));
      section.legacyClaims.sort(
        (a, b) => _dateFor(b).compareTo(_dateFor(a)),
      );
    }
    return result;
  }

  Widget _legacyClaimsCard(List<AllowanceClaim> claims) {
    return AppCard(
      radius: 22,
      shadow: false,
      backgroundColor: context.colors.surface,
      borderColor: context.colors.border,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          for (var index = 0; index < claims.length; index++) ...[
            if (index > 0) Divider(height: 1, color: context.colors.borderSoft),
            _claimRow(claims[index], programEvent: false),
          ],
        ],
      ),
    );
  }

  Widget _programEventCard(_ProgramPayoutGroup event) {
    final programName = _programNames[event.batchId]!;
    final recipients = _claims
        .where(
          (claim) => claim.batchId == event.batchId && !claim.isVoided,
        )
        .length;
    final showQr = _claims.any(
      (claim) => claim.batchId == event.batchId && claim.isPending,
    );

    return AppCard(
      radius: 22,
      shadow: false,
      backgroundColor: context.colors.surface,
      borderColor: context.colors.border,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      programName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.colors.brandTintText,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${DateFormat('MMM d').format(event.date.toLocal())} - '
                      '$recipients ${recipients == 1 ? 'recipient' : 'recipients'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.colors.textBody,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (showQr) ...[
                const SizedBox(width: 8),
                SizedBox(
                  height: 40,
                  child: TextButton.icon(
                    onPressed: () => _showProgramEventQr(event.claims.first),
                    icon: const Icon(AppIcons.qrCode, size: 18),
                    label: const Text('Show event QR'),
                    style: TextButton.styleFrom(
                      foregroundColor: context.colors.brandTintText,
                      backgroundColor: context.colors.brandTint,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      minimumSize: const Size(0, 40),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Divider(height: 1, color: context.colors.borderSoft),
          for (var index = 0; index < event.claims.length; index++) ...[
            if (index > 0) Divider(height: 1, color: context.colors.borderSoft),
            _claimRow(event.claims[index], programEvent: true),
          ],
        ],
      ),
    );
  }

  Widget _claimRow(AllowanceClaim claim, {required bool programEvent}) {
    final cancelled = claim.isVoided;
    final displayDate = _dateFor(claim).millisecondsSinceEpoch == 0
        ? null
        : DateFormat('MMM d, h:mm a').format(_dateFor(claim).toLocal());

    return Padding(
      key: ValueKey('payout-row-${claim.id}'),
      padding: EdgeInsets.symmetric(vertical: programEvent ? 10 : 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  claim.scholarName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  softWrap: true,
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (!programEvent && displayDate != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    displayDate,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.colors.textBody,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                Wrap(
                  children: [
                    StatusChip(
                      _statusLabel(claim),
                      color: claim.isVoided
                          ? context.colors.dangerText
                          : _statusColor(claim),
                      bg: claim.isVoided
                          ? context.colors.dangerBg
                          : _statusBackground(claim),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 126,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      'PHP ${fmtPhp(claim.amount)}',
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        color: cancelled
                            ? context.colors.textBody
                            : context.colors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        decoration: cancelled
                            ? TextDecoration.lineThrough
                            : TextDecoration.none,
                      ),
                    ),
                  ),
                ),
                if (programEvent && claim.isPending)
                  TextButton(
                    onPressed: () => _void(claim),
                    style: TextButton.styleFrom(
                      foregroundColor: context.colors.dangerText,
                      minimumSize: const Size(0, 40),
                      padding: EdgeInsets.zero,
                    ),
                    child: const Text('Void'),
                  )
                else if (!programEvent && claim.isPending) ...[
                  const SizedBox(height: 6),
                  Material(
                    color: context.colors.brandTint,
                    borderRadius: BorderRadius.circular(14),
                    child: IconButton(
                      onPressed: () => _showQr(claim),
                      tooltip: 'View QR',
                      constraints: const BoxConstraints.tightFor(
                        width: 44,
                        height: 44,
                      ),
                      padding: EdgeInsets.zero,
                      icon: Icon(
                        AppIcons.qrCode,
                        color: context.colors.brand,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _loadingSkeleton() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 92),
      children: [
        const TabTitle(title: 'Payout Monitor'),
        const SizedBox(height: 14),
        const SkeletonCard(
          radius: 24,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonLine(width: 140, height: 14),
              SizedBox(height: 12),
              SkeletonLine(width: 230, height: 42),
            ],
          ),
        ),
        const SizedBox(height: 10),
        const Row(
          children: [
            Expanded(child: SkeletonBox(height: 72, radius: 22)),
            SizedBox(width: 10),
            Expanded(child: SkeletonBox(height: 72, radius: 22)),
            SizedBox(width: 10),
            Expanded(child: SkeletonBox(height: 72, radius: 22)),
          ],
        ),
        const SizedBox(height: 10),
        const SkeletonBox(height: 48, radius: 16),
        const SizedBox(height: 12),
        const Row(
          children: [
            SkeletonBox(width: 56, height: 34, radius: 17),
            SizedBox(width: 8),
            SkeletonBox(width: 82, height: 34, radius: 17),
            SizedBox(width: 8),
            SkeletonBox(width: 90, height: 34, radius: 17),
          ],
        ),
        const SizedBox(height: 10),
        SkeletonCard(
          child: Column(
            children: [
              for (var index = 0; index < 4; index++) ...[
                if (index > 0) const SizedBox(height: 18),
                const Row(
                  children: [
                    SkeletonCircle(diameter: 42),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SkeletonLine(width: 142, height: 13),
                          SizedBox(height: 8),
                          SkeletonLine(width: 92, height: 11),
                        ],
                      ),
                    ),
                    SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        SkeletonLine(width: 72, height: 13),
                        SizedBox(height: 8),
                        SkeletonBox(width: 58, height: 20, radius: 8),
                      ],
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _emptyCard({
    required String title,
    bool showClear = false,
  }) {
    return AppCard(
      radius: 22,
      shadow: false,
      backgroundColor: context.colors.surface,
      borderColor: context.colors.border,
      padding: const EdgeInsets.all(28),
      child: EmptyState(
        icon: AppIcons.qrCode,
        title: title,
        message: showClear
            ? 'Try another filter to find payouts.'
            : 'Payouts will appear here after they are issued.',
        action: showClear
            ? SecondaryButton(
                label: 'Clear filters',
                onPressed: () {
                  setState(() {
                    _filter = 'all';
                    _query = '';
                    _searchController.clear();
                  });
                },
              )
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final waiting = _claims.where((claim) => claim.isPending).length;
    final receivedClaims = _claims.where((claim) => claim.isReceived).toList();
    final totalPaid = receivedClaims.fold<double>(
      0,
      (sum, claim) => sum + claim.amount,
    );
    final reserved = _claims
        .where((claim) => claim.isPending)
        .fold<double>(0, (sum, claim) => sum + claim.amount);
    final visible = _visible;
    final sections = _groupedClaims(visible);
    final filterOptions = [
      ('all', 'All'),
      ('waiting', 'Waiting'),
      ('received', 'Received'),
    ];

    return Scaffold(
      backgroundColor: context.colors.background,
      body: SafeArea(
        top: true,
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _load,
          child: ScrollConfiguration(
            behavior: const _ClaimsMonitorScrollBehavior(),
            child: AppInitialLoadView(
              firstLoadPending: !_hasLoaded,
              skeleton: _loadingSkeleton(),
              child: ListView(
                physics: const ClampingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 92),
                children: [
                  const TabTitle(title: 'Payout Monitor'),
                  const SizedBox(height: 14),
                  if (_error != null && _claims.isEmpty)
                    ErrorCard(
                      message: _offline
                          ? 'Check your connection and try again. Your balance and payouts are not changed.'
                          : 'Could not load payouts. $_error',
                      onRetry: _retry,
                      prominent: true,
                      offline: _offline,
                    )
                  else ...[
                    if (_error != null) ...[
                      ErrorCard(
                        message: _offline
                            ? 'Check your connection and try again. Your balance and payouts are not changed.'
                            : 'Could not load payouts. $_error',
                        onRetry: _retry,
                        offline: _offline,
                      ),
                      const SizedBox(height: 12),
                    ],
                    _hero(receivedClaims.length, totalPaid),
                    const SizedBox(height: 10),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            flex: 10,
                            child: _statCard(
                              label: 'Waiting',
                              value: '$waiting',
                              labelColor: context.colors.warningText,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 10,
                            child: _statCard(
                              label: 'Received',
                              value: '${receivedClaims.length}',
                              labelColor: context.colors.successText,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 12,
                            child: _statCard(
                              label: 'Reserved',
                              value: 'PHP ${fmtPhp(reserved)}',
                              labelColor: context.colors.brandTintText,
                              reserved: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    SearchField(
                      controller: _searchController,
                      hintText: 'Search scholar name',
                      radius: 16,
                      minHeight: 48,
                      onChanged: (value) => setState(() => _query = value),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                              icon: Icon(
                                AppIcons.close,
                                color: context.colors.textBody,
                              ),
                            ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final option in filterOptions)
                            _filterChip(option.$1, option.$2),
                        ],
                      ),
                    ),
                    if (visible.isEmpty) ...[
                      const SizedBox(height: 10),
                      _emptyCard(
                        title: _claims.isEmpty
                            ? 'No payouts yet'
                            : 'No matching payouts',
                        showClear: _claims.isNotEmpty,
                      ),
                    ] else
                      for (final section in sections) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 10, bottom: 8),
                          child: Text(
                            '${DateFormat('MMMM yyyy').format(section.date.toLocal()).toUpperCase()} - '
                            '${section.count} ${section.count == 1 ? 'PAYOUT' : 'PAYOUTS'}',
                            style: TextStyle(
                              color: context.colors.textBody,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: .72,
                            ),
                          ),
                        ),
                        for (final event in section.events) ...[
                          _programEventCard(event),
                          const SizedBox(height: 10),
                        ],
                        if (section.legacyClaims.isNotEmpty)
                          _legacyClaimsCard(section.legacyClaims),
                      ],
                  ],
                  const SizedBox(height: 8),
                  Text(
                    'Cancelled payouts are listed in the Activity Log.',
                    style: TextStyle(
                      color: context.colors.textBody,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProgramPayoutGroup {
  final String batchId;
  final DateTime date;
  final List<AllowanceClaim> claims;

  const _ProgramPayoutGroup({
    required this.batchId,
    required this.date,
    required this.claims,
  });
}

class _PayoutMonitorSection {
  DateTime date;
  final List<_ProgramPayoutGroup> events = [];
  final List<AllowanceClaim> legacyClaims = [];

  _PayoutMonitorSection(this.date);

  int get count =>
      legacyClaims.length +
      events.fold(0, (total, event) => total + event.claims.length);
}

class _ClaimsMonitorScrollBehavior extends MaterialScrollBehavior {
  const _ClaimsMonitorScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      child;
}
