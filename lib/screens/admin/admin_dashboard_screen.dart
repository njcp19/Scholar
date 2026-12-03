import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../theme/app_theme.dart';
import '../../providers/app_state.dart';
import '../../services/scholarship_catalog_service.dart';
import '../../widgets/widgets.dart';
import '../../widgets/app_icons.dart';
import '../../widgets/shell_tab_controller.dart';
import 'claims_monitor_screen.dart';
import 'manage_scholars_screen.dart';
import 'reports_screen.dart';
import 'activity_log_screen.dart';
import 'funding_account_screen.dart';
import 'registration_review_screen.dart';
import 'scholarship_programs_screen.dart';
import '../../services/verification_service.dart';
import '../../models/models.dart';
import '../payout_events_screen.dart';
import '../settings_screen.dart';
import 'admin_notifications_screen.dart';

/// Admin home for program-based payouts and scholarship management.
class AdminDashboardScreen extends StatefulWidget {
  final ScholarshipCatalogService? catalogService;

  const AdminDashboardScreen({super.key, this.catalogService});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  late final ScholarshipCatalogService _catalogService =
      widget.catalogService ?? ScholarshipCatalogService();
  final ShellTabController _tabs = ShellTabController();
  int _scholars = 0;
  int _waiting = 0;
  int _received = 0;
  double _reserved = 0;
  List<AllowanceClaim> _claims = [];
  Timer? _poll;
  Set<String>? _seenReceived;
  final _verification = VerificationService();
  List<AppUser> _pendingRegs = [];
  Set<String>? _seenRegs;
  bool _announced = false;
  bool _hasLoaded = false;
  String? _loadError;
  bool _offline = false;
  List<ScholarshipCatalogItem> _activePrograms = [];
  Map<String, ScholarshipProgramBudget> _programBudgets = {};
  bool _programSummaryLoading = true;
  String? _programSummaryError;

  @override
  void initState() {
    super.initState();
    _tabs.addListener(_onTabChanged);
    _load();
    _poll =
        Timer.periodic(const Duration(seconds: 15), (_) => _checkReceived());
  }

  void _onTabChanged() {
    if (_tabs.selectedIndex == 0) _load();
  }

  @override
  void dispose() {
    _poll?.cancel();
    _tabs
      ..removeListener(_onTabChanged)
      ..dispose();
    super.dispose();
  }

  Future<void> _loadRegistrations({bool announce = false}) async {
    try {
      final all = await _verification.registrations();
      final pending = all
          .where((u) => u.verificationStatus == VerificationStatus.pending)
          .toList();
      final ids = pending.map((u) => u.id).toSet();
      final seen = _seenRegs;
      _seenRegs = ids;
      if (mounted) setState(() => _pendingRegs = pending);
      if (!mounted) return;
      if (seen == null) {
        // First load: remind the admin once if registrations are waiting.
        if (announce && !_announced && pending.isNotEmpty) {
          _announced = true;
          _notifyRegs(
              '${pending.length} registration(s) waiting for verification.');
        }
      } else {
        for (final u in pending.where((u) => !seen.contains(u.id))) {
          _notifyRegs('New registration: ${u.fullName}'
              '${(u.studentNumber ?? '').isNotEmpty ? ' (${u.studentNumber})' : ''}.');
        }
      }
    } catch (error) {
      _loadError = error.toString();
      _offline = isOfflineLoadError(error);
      if (mounted) setState(() {});
    }
  }

  void _notifyRegs(String msg) {
    showAppSnackBar(
      context,
      msg,
      type: AppSnackBarType.info,
      action: SnackBarAction(label: 'REVIEW', onPressed: _openRegistrations),
    );
  }

  Future<void> _openRegistrations() async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => const RegistrationReviewScreen()));
    _load();
  }

  void _showNotifications() {
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (routeContext) => AdminNotificationsScreen(
          registrations: _pendingRegs,
          onRegistrationTap: () {
            Navigator.pop(routeContext);
            _openRegistrations();
          },
        ),
      ),
    );
  }

  /// In-app notification: tell the admin when a scholar scans + confirms.
  Future<void> _checkReceived() async {
    await _loadRegistrations();
    if (!mounted) return;
    final wallet = context.read<AppState>().wallet;
    try {
      final claims = await wallet.getAllClaims(limit: 300);
      final received = claims.where((c) => c.isReceived).toList();
      final ids = received.map((c) => c.id).toSet();
      final seen = _seenReceived;
      _seenReceived = ids;
      if (seen != null && mounted) {
        for (final c in received.where((c) => !seen.contains(c.id))) {
          showMsg(context,
              '${c.scholarName} received PHP ${fmtPhp(c.amount)} (QR scanned + biometrics verified).');
        }
        _load();
      }
    } catch (error) {
      _loadError = error.toString();
      if (mounted) setState(() {});
    }
  }

  Future<void> _load() async {
    final state = context.read<AppState>();
    String? error;
    bool? offline;
    _loadError = null;
    try {
      _scholars = await state.wallet.getActiveScholarCount();
      final claims = await state.wallet.getAllClaims(limit: 300);
      _claims = claims;
      _waiting = claims.where((c) => c.isPending).length;
      _received = claims.where((c) => c.isReceived).length;
      _seenReceived ??=
          claims.where((c) => c.isReceived).map((c) => c.id).toSet();
      _reserved = claims
          .where((c) => c.isPending)
          .fold<double>(0, (s, c) => s + c.amount);
    } catch (e) {
      error = e.toString();
      offline = isOfflineLoadError(e);
    }
    await _loadProgramSummary();
    await _loadRegistrations(announce: true);
    if (mounted) {
      setState(() {
        _loadError = error ?? _loadError;
        if (error != null) {
          _offline = offline ?? false;
        } else if (_loadError == null) {
          _offline = false;
        }
        _hasLoaded = true;
      });
    }
  }

  Future<void> _loadProgramSummary() async {
    _programSummaryLoading = true;
    try {
      final results = await Future.wait<dynamic>([
        _catalogService.list(includeInactive: false),
        _catalogService.getProgramBudgets(),
      ]);
      if (!mounted) return;
      _activePrograms = (results[0] as List<ScholarshipCatalogItem>)
          .where((program) => program.isActive)
          .toList(growable: false);
      _programBudgets = {
        for (final budget in results[1] as List<ScholarshipProgramBudget>)
          budget.programName: budget,
      };
      _programSummaryError = null;
    } catch (error) {
      _programSummaryError = error is ScholarshipCatalogException
          ? error.message
          : 'Could not load scholarship program budgets. Please try again.';
    } finally {
      _programSummaryLoading = false;
    }
  }

  Future<void> _openScholarshipPrograms() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ScholarshipProgramsScreen(catalogService: _catalogService),
      ),
    );
    _load();
  }

  void _openManageScholars() => _tabs.select(2);

  void _openPayoutMonitor() => _tabs.select(1);

  Future<void> _openPayoutEvents() async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const PayoutEventsScreen()));
    _load();
  }

  Future<void> _openReports() async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const ReportsScreen()));
    _load();
  }

  Future<void> _openActivityLog() async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const ActivityLogScreen()));
    _load();
  }

  Future<void> _openFundingAccount() async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => const FundingAccountScreen()));
    _load();
  }

  List<AllowanceClaim> get _latestBatchClaims {
    if (_claims.isEmpty) return const [];
    final sorted = [..._claims]..sort((a, b) =>
        (b.issuedAt ?? DateTime.fromMillisecondsSinceEpoch(0))
            .compareTo(a.issuedAt ?? DateTime.fromMillisecondsSinceEpoch(0)));
    final latest = sorted.first;
    final batchClaims = latest.batchId.isNotEmpty
        ? _claims.where((claim) => claim.batchId == latest.batchId)
        : _claims.where((claim) => claim.batchTitle == latest.batchTitle);
    return batchClaims.toList()..sort((a, b) => a.id.compareTo(b.id));
  }

  Widget _programsCard(BuildContext context) {
    final colors = context.colors;
    final programs = [..._activePrograms]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final budgetedPrograms = programs
        .map((program) => _programBudgets[program.name])
        .whereType<ScholarshipProgramBudget>()
        .where((budget) => budget.programBudget != null)
        .toList(growable: false);
    final totalBudget = budgetedPrograms.fold<double>(
      0,
      (total, budget) => total + budget.programBudget!,
    );
    final totalUsed = budgetedPrograms.fold<double>(
      0,
      (total, budget) => total + budget.budgetUsed,
    );
    final totalRemaining = budgetedPrograms.fold<double>(
      0,
      (total, budget) => total + (budget.budgetRemaining ?? 0),
    );

    return AppCard(
      key: const ValueKey('admin-program-summary-card'),
      radius: 22,
      shadow: false,
      padding: const EdgeInsets.all(16),
      borderColor: colors.border,
      onTap: _openScholarshipPrograms,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Scholarship programs',
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_activePrograms.length} active '
                      '${_activePrograms.length == 1 ? 'program' : 'programs'}',
                      style: TextStyle(
                        color: colors.textBody,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                AppIcons.chevronRight,
                color: colors.textBody,
                size: 20,
              ),
            ],
          ),
          if (_programSummaryError != null) ...[
            const SizedBox(height: 12),
            Text(
              _programSummaryError!,
              style: TextStyle(color: colors.dangerText, fontSize: 12),
            ),
          ] else if (_programSummaryLoading) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
          ] else ...[
            const SizedBox(height: 12),
            if (budgetedPrograms.isEmpty)
              Text(
                'No budgets set',
                style: TextStyle(color: colors.textBody, fontSize: 13),
              )
            else ...[
              Row(
                children: [
                  _programSummaryMetric(
                    context,
                    label: 'Total budget',
                    value:
                        'PHP ${NumberFormat('#,##0.##').format(totalBudget)}',
                  ),
                  _programSummaryMetric(
                    context,
                    label: 'Used',
                    value: 'PHP ${NumberFormat('#,##0.##').format(totalUsed)}',
                  ),
                  _programSummaryMetric(
                    context,
                    label: 'Remaining',
                    value:
                        'PHP ${NumberFormat('#,##0.##').format(totalRemaining)}',
                  ),
                ],
              ),
            ],
            if (programs.isNotEmpty) ...[
              const SizedBox(height: 12),
              Divider(height: 1, color: colors.borderSoft),
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Column(
                  children: [
                    for (final (index, program)
                        in programs.take(3).indexed) ...[
                      if (index > 0) const SizedBox(height: 10),
                      _programRow(context, program),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: Text(
                  'View all ${programs.length} programs',
                  style: TextStyle(
                    color: colors.brand,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _programRow(
    BuildContext context,
    ScholarshipCatalogItem program,
  ) {
    final budget = _programBudgets[program.name];
    final amount = budget?.programBudget;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                program.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (program.slots != null) ...[
                const SizedBox(height: 2),
                Text(
                  '${program.slotsTaken} of ${program.slots} slots',
                  style: TextStyle(
                    color: context.colors.textBody,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 96,
          child: amount == null
              ? Align(
                  alignment: Alignment.centerRight,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: context.colors.filterCountBackground,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      child: Text(
                        'No budget',
                        style: TextStyle(
                          color: context.colors.textBody,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                )
              : _programBudgetStatus(context, budget!),
        ),
      ],
    );
  }

  Widget _programBudgetStatus(
    BuildContext context,
    ScholarshipProgramBudget budget,
  ) {
    final colors = context.colors;
    final amount = budget.programBudget!;
    final usedRatio = amount > 0
        ? budget.budgetUsed / amount
        : budget.budgetUsed > 0
            ? 1.0
            : 0.0;
    final progress = usedRatio.clamp(0.0, 1.0).toDouble();
    final remaining = budget.budgetRemaining;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            'PHP ${remaining == null ? '—' : NumberFormat('#,##0.##').format(remaining)} left',
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            key: ValueKey('admin-program-progress-${budget.programName}'),
            value: progress,
            minHeight: 6,
            backgroundColor: colors.border,
            valueColor: AlwaysStoppedAnimation<Color>(colors.brand),
          ),
        ),
      ],
    );
  }

  Widget _programSummaryMetric(
    BuildContext context, {
    required String label,
    required String value,
  }) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: context.colors.textBody,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statDivider(BuildContext context) =>
      Container(width: 1, color: context.colors.borderSoft);

  Widget _statsCard(BuildContext context) {
    return AppCard(
      key: const ValueKey('admin-home-stats-card'),
      radius: 22,
      shadow: false,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      borderColor: context.colors.border,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _statColumn(
                context,
                value: '$_scholars',
                label: 'Active scholars',
                onTap: _openManageScholars,
              ),
            ),
            _statDivider(context),
            Expanded(
              child: _statColumn(
                context,
                value: '$_waiting',
                label: 'Waiting for scan',
                detail:
                    'PHP ${NumberFormat('#,##0.##').format(_reserved)} reserved',
                onTap: _openPayoutMonitor,
              ),
            ),
            _statDivider(context),
            Expanded(
              child: _statColumn(
                context,
                value: '$_received',
                label: 'Received',
                onTap: _openPayoutMonitor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statColumn(
    BuildContext context, {
    required String value,
    required String label,
    required VoidCallback onTap,
    String? detail,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(color: context.colors.textBody, fontSize: 12),
              ),
              if (detail != null) ...[
                const SizedBox(height: 2),
                Text(
                  detail,
                  textAlign: TextAlign.center,
                  style:
                      TextStyle(color: context.colors.textBody, fontSize: 11),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _quickActionTiles(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _quickActionTile(
              context,
              icon: AppIcons.calendar,
              tileColor: context.colors.brandTint,
              iconColor: context.colors.brand,
              title: 'Payout events',
              onTap: _openPayoutEvents,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _quickActionTile(
              context,
              icon: AppIcons.chart,
              tileColor: context.colors.successBg,
              iconColor: context.colors.successText,
              title: 'Reports',
              onTap: _openReports,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _quickActionTile(
              context,
              icon: AppIcons.clock,
              tileColor: context.colors.filterCountBackground,
              iconColor: context.colors.textBody,
              title: 'Activity log',
              onTap: _openActivityLog,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _quickActionTile(
              context,
              icon: AppIcons.bankAccount,
              tileColor: context.colors.goldTint,
              iconColor: context.colors.goldTintText,
              title: 'Funding',
              onTap: _openFundingAccount,
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickActionTile(
    BuildContext context, {
    required IconData icon,
    required Color tileColor,
    required Color iconColor,
    required String title,
    required VoidCallback onTap,
  }) {
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      radius: 18,
      backgroundColor: context.colors.surface,
      borderColor: context.colors.border,
      borderWidth: 1,
      shadow: false,
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: tileColor,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.colors.textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _latestPayoutEventCard(BuildContext context) {
    final batchClaims = _latestBatchClaims;
    if (batchClaims.isEmpty) {
      return const SizedBox.shrink();
    }

    final received = batchClaims.where((claim) => claim.isReceived).length;
    final waiting = batchClaims.where((claim) => claim.isPending).length;
    final cancelled = batchClaims.where((claim) => claim.isVoided).length;
    final colors = context.colors;
    String? status;
    Color statusColor = colors.warningText;
    Color statusBackground = colors.warningBg;
    if (received == batchClaims.length) {
      status = 'Completed';
      statusColor = colors.successText;
      statusBackground = colors.successBg;
    } else if (waiting > 0) {
      status = 'In progress';
    } else if (cancelled == batchClaims.length) {
      status = 'Cancelled';
      statusColor = colors.dangerText;
      statusBackground = colors.dangerBg;
    }

    final first = batchClaims.first;
    return AppCard(
      radius: 22,
      shadow: false,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
      borderColor: colors.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Latest payout event',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (status != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(vertical: 4, horizontal: 10),
                  decoration: BoxDecoration(
                    color: statusBackground,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${first.batchTitle} - PHP ${fmtPhp(first.amount)} per scholar - '
            '${batchClaims.length} '
            '${batchClaims.length == 1 ? 'recipient' : 'recipients'}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.textBody,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: received / batchClaims.length,
              minHeight: 8,
              backgroundColor: colors.border,
              valueColor: AlwaysStoppedAnimation<Color>(colors.successText),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$received of ${batchClaims.length} received',
            style: TextStyle(
              color: colors.textBody,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _adminHeader(BuildContext context, AppUser? user) {
    final notificationCount = _pendingRegs.length;
    final name = user?.fullName ?? 'Admin';
    final trimmedName = name.trim();
    final initial = trimmedName.isEmpty ? 'A' : trimmedName[0].toUpperCase();
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: context.colors.avatarTint,
                shape: BoxShape.circle,
                border: Border.all(
                  color: context.colors.accentGold,
                  width: 2,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                initial,
                style: TextStyle(
                  color: context.colors.avatarText,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Welcome back',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.colors.textBody,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.colors.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Semantics(
              label: 'Notifications, $notificationCount unread',
              button: true,
              child: Tooltip(
                message: 'Notifications',
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: context.colors.surface,
                          shape: BoxShape.circle,
                          border: Border.all(color: context.colors.border),
                        ),
                        child: IconButton(
                          onPressed: _showNotifications,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: 44,
                            height: 44,
                          ),
                          icon: Icon(
                            AppIcons.bell,
                            color: context.colors.brand,
                            size: 20,
                          ),
                        ),
                      ),
                      if (notificationCount > 0)
                        Positioned(
                          top: 7,
                          right: 7,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: context.colors.danger,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: context.colors.surface,
                                width: 1,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeTab(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      backgroundColor: context.colors.background,
      body: AppInitialLoadView(
        firstLoadPending: !_hasLoaded,
        skeleton: const HomeLoadingSkeleton(),
        child: Column(
          children: [
            _adminHeader(context, state.user),
            Expanded(
              child: ClipRect(
                child: ScrollConfiguration(
                  behavior: const _AdminNoStretchScrollBehavior(),
                  child: RefreshIndicator(
                    onRefresh: _load,
                    child: ContentWidth(
                      child: ListView(
                        physics: const ClampingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 92),
                        children: [
                          _quickActionTiles(context),
                          if (_loadError != null) ...[
                            const SizedBox(height: 12),
                            ErrorCard(
                              message: _offline
                                  ? 'Check your connection and try again. Your balance and payouts are not changed.'
                                  : _loadError!,
                              onRetry: _load,
                              prominent: true,
                              offline: _offline,
                            ),
                          ],
                          const SizedBox(height: 16),
                          _programsCard(context),
                          const SizedBox(height: 12),
                          _statsCard(context),
                          if (_latestBatchClaims.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            _latestPayoutEventCard(context),
                          ],
                        ],
                      ),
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

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<ShellTabController>.value(
      value: _tabs,
      child: Consumer<ShellTabController>(
        builder: (context, tabs, _) => PopScope<Object?>(
          canPop: tabs.selectedIndex == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && tabs.selectedIndex != 0) tabs.select(0);
          },
          child: Scaffold(
            backgroundColor: context.colors.background,
            body: IndexedStack(
              index: tabs.selectedIndex,
              children: [
                _buildHomeTab(context),
                const ClaimsMonitorScreen(embedded: true),
                const ManageScholarsScreen(embedded: true),
                const SettingsScreen(embedded: true),
              ],
            ),
            bottomNavigationBar: AppBottomNav(
              currentIndex: tabs.selectedIndex,
              items: AppBottomNavItems.admin,
              onTap: tabs.select,
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminNoStretchScrollBehavior extends MaterialScrollBehavior {
  const _AdminNoStretchScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      child;
}
