import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_icons.dart';
import '../../widgets/destructive_confirm_dialog.dart';
import '../../widgets/shell_tab_controller.dart';
import '../../widgets/widgets.dart';

/// FR-23 — Admin controls who receives an allowance by activating or
/// deactivating scholar accounts, and can delete accounts one at a time.
/// Deactivated scholars are excluded from the Disburse Allowance recipient list.
class ManageScholarsScreen extends StatefulWidget {
  final bool embedded;

  const ManageScholarsScreen({super.key, this.embedded = false});

  @override
  State<ManageScholarsScreen> createState() => _ManageScholarsScreenState();
}

class _ManageScholarsScreenState extends State<ManageScholarsScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<Scholar> _scholars = [];
  final Set<String> _updatingIds = {};
  bool _hasLoaded = false;
  String _query = '';
  String? _error;
  bool _offline = false;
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
    if (_tabController?.selectedIndex == 2) _load();
  }

  @override
  void dispose() {
    _tabController?.removeListener(_onTabChanged);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      _scholars = (await context.read<AppState>().wallet.getScholars())
          .where(
            (scholar) =>
                scholar.verificationStatus != VerificationStatus.rejected,
          )
          .toList();
      _error = null;
      _offline = false;
    } catch (e) {
      _error = 'Could not load scholars. Please try again.';
      _offline = isOfflineLoadError(e);
    }
    if (mounted) {
      setState(() {
        _hasLoaded = true;
      });
    }
  }

  List<Scholar> get _visibleScholars {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return _scholars;
    return _scholars
        .where((scholar) =>
            scholar.name.toLowerCase().contains(query) ||
            scholar.studentId.toLowerCase().contains(query))
        .toList();
  }

  Future<void> _toggle(Scholar scholar, bool active) async {
    setState(() => _updatingIds.add(scholar.id));
    try {
      await context
          .read<AppState>()
          .wallet
          .setScholarActive(scholar.id, active);
      if (!mounted) return;
      setState(() => scholar.active = active);
      showMsg(
        context,
        active ? '${scholar.name} activated.' : '${scholar.name} deactivated.',
      );
    } catch (_) {
      if (mounted) {
        showMsg(
          context,
          'Could not update the scholar account. Please try again.',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _updatingIds.remove(scholar.id));
    }
  }

  Future<void> _delete(Scholar scholar) async {
    final result = await DestructiveConfirmDialog.show(
      context,
      title: 'Delete ${scholar.name}?',
      message: 'This will permanently remove ${scholar.name} and all of their '
          'transaction, payout, linked-account, and registration-review records. '
          'Accounts with a balance cannot be deleted. This cannot be undone.',
      dismissLabel: 'Cancel',
      confirmLabel: 'Delete',
      semanticsLabel: 'Delete scholar confirmation',
      icon: AppIcons.delete,
      dismissButtonKey: const ValueKey('manage-scholar-delete-cancel'),
      confirmButtonKey: const ValueKey('manage-scholar-delete-confirm'),
    );
    final ok = result == true;
    if (!ok || !mounted) return;
    try {
      await context.read<AppState>().wallet.deleteScholar(scholar.id);
      if (!mounted) return;
      setState(() => _scholars.removeWhere((item) => item.id == scholar.id));
      showMsg(context, '${scholar.name} deleted.');
    } catch (_) {
      if (mounted) {
        showMsg(context, 'Could not delete the scholar. Please try again.',
            error: true);
      }
    }
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      body: SafeArea(
        top: true,
        bottom: false,
        child: AppInitialLoadView(
          firstLoadPending: !_hasLoaded,
          skeleton: _loadingBody(),
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 92),
              children: [
                const TabTitle(title: 'Manage Scholars'),
                const SizedBox(height: 14),
                if (_error != null) ...[
                  ErrorCard(
                    message: _offline
                        ? 'Check your connection and try again. Your balance and payouts are not changed.'
                        : 'Could not load scholars.\n$_error',
                    onRetry: _load,
                    prominent: _scholars.isEmpty,
                    offline: _offline,
                  ),
                  if (_scholars.isNotEmpty) const SizedBox(height: 12),
                ],
                SearchField(
                  controller: _searchController,
                  hintText: 'Search scholar name',
                  radius: 16,
                  minHeight: 48,
                  hintColor: context.colors.hintContrast,
                  iconColor: context.colors.hintContrast,
                  borderColor: context.colors.border,
                  onChanged: (value) => setState(() => _query = value),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: _clearSearch,
                          icon: Icon(
                            AppIcons.close,
                            color: context.colors.textBody,
                          ),
                        ),
                ),
                const SizedBox(height: 10),
                Text(
                  '${_visibleScholars.length} SCHOLARS',
                  style: TextStyle(
                    color: context.colors.textBody,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.06,
                  ),
                ),
                const SizedBox(height: 8),
                if (_scholars.isEmpty && _error == null)
                  AppCard(
                    radius: 22,
                    shadow: false,
                    borderColor: context.colors.border,
                    child: EmptyState(
                      icon: AppIcons.users,
                      iconContainerSize: 72,
                      iconSize: 28,
                      iconColor: context.colors.brand,
                      titleFontSize: 20,
                      messageFontSize: 14,
                      title: 'No scholars found',
                      message: 'Registered scholar accounts will appear here.',
                    ),
                  )
                else if (_scholars.isNotEmpty && _visibleScholars.isEmpty)
                  AppCard(
                    radius: 22,
                    shadow: false,
                    borderColor: context.colors.border,
                    child: EmptyState(
                      icon: AppIcons.search,
                      iconContainerSize: 72,
                      iconSize: 28,
                      iconColor: context.colors.brand,
                      titleFontSize: 20,
                      messageFontSize: 14,
                      title: 'No matching scholars',
                      message: 'Try another name or student ID.',
                      action: TextButton(
                        onPressed: _clearSearch,
                        child: const Text('Clear filters'),
                      ),
                    ),
                  )
                else if (_visibleScholars.isNotEmpty)
                  AppCard(
                    radius: 22,
                    shadow: false,
                    padding: const EdgeInsets.symmetric(
                      vertical: 2,
                      horizontal: 16,
                    ),
                    backgroundColor: context.colors.surface,
                    borderColor: context.colors.border,
                    child: Column(
                      children: [
                        for (var index = 0;
                            index < _visibleScholars.length;
                            index++) ...[
                          if (index > 0)
                            Divider(
                              height: 1,
                              color: context.colors.borderSoft,
                            ),
                          _scholarCard(_visibleScholars[index]),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _loadingBody() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 92),
      children: [
        const TabTitle(title: 'Manage Scholars'),
        const SizedBox(height: 14),
        const SkeletonBox(height: 48, radius: 16),
        const SizedBox(height: 10),
        const SkeletonLine(width: 100, height: 12),
        const SizedBox(height: 8),
        SkeletonCard(
          radius: 22,
          child: Column(
            children: [
              for (var index = 0; index < 4; index++) ...[
                if (index > 0) ...[
                  const SizedBox(height: 12),
                  const SkeletonLine(height: 1),
                  const SizedBox(height: 12),
                ],
                const Row(
                  children: [
                    SkeletonCircle(diameter: 44),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SkeletonLine(width: 150, height: 15),
                          SizedBox(height: 6),
                          SkeletonLine(width: 100, height: 12),
                          SizedBox(height: 8),
                          SkeletonBox(width: 92, height: 24, radius: 12),
                        ],
                      ),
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

  Widget _scholarCard(Scholar scholar) {
    final verified = scholar.verificationStatus == VerificationStatus.approved;
    final updating = _updatingIds.contains(scholar.id);
    final program = scholar.program?.trim();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: context.colors.avatarTint,
            child: Text(
              scholar.name.isNotEmpty ? scholar.name[0].toUpperCase() : '?',
              style: TextStyle(
                color: context.colors.avatarText,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  scholar.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (program != null && program.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    program,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.colors.textBody,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _verificationChip(scholar.verificationStatus),
                    if (scholar.scholarshipName.trim().isNotEmpty)
                      _scholarshipChip(
                        scholar.scholarshipName.trim(),
                        scholar.id,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (updating)
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: context.colors.brand,
                  ),
                )
              else
                Switch.adaptive(
                  value: scholar.active,
                  onChanged:
                      verified ? (value) => _toggle(scholar, value) : null,
                ),
              const SizedBox(height: 3),
              SizedBox(
                width: 120,
                child: Text(
                  updating
                      ? 'Updating'
                      : scholar.active
                          ? 'Receives allowance'
                          : 'Inactive',
                  maxLines: 2,
                  softWrap: true,
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.clip,
                  style: TextStyle(
                    color: context.colors.textBody,
                    fontSize: 11,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _deleteButton(scholar),
            ],
          ),
        ],
      ),
    );
  }

  Widget _verificationChip(VerificationStatus status) {
    final (label, color, background) = switch (status) {
      VerificationStatus.approved => (
          'Verified',
          context.colors.successText,
          context.colors.successBg
        ),
      VerificationStatus.rejected => (
          status.label,
          context.colors.dangerText,
          context.colors.dangerBg
        ),
      VerificationStatus.underReview => (
          status.label,
          context.colors.brand,
          context.colors.brandTint
        ),
      VerificationStatus.pending || VerificationStatus.needsInfo => (
          status.label,
          context.colors.warningText,
          context.colors.warningBg
        ),
    };
    return StatusChip(
      label,
      color: color,
      bg: background,
      borderRadius: 12,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      fontSize: 12,
      letterSpacing: 0,
    );
  }

  Widget _scholarshipChip(String name, String scholarId) {
    return Container(
      key: ValueKey('scholarship-chip-$scholarId'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: context.colors.brandTint,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        name,
        maxLines: 2,
        softWrap: true,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: context.colors.brandTintText,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _deleteButton(Scholar scholar) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _delete(scholar),
        borderRadius: BorderRadius.circular(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Align(
            alignment: Alignment.center,
            widthFactor: 1,
            heightFactor: 1,
            child: Ink(
              width: 96,
              height: 40,
              decoration: BoxDecoration(
                color: context.colors.dangerBg,
                borderRadius: BorderRadius.circular(16),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    AppIcons.delete,
                    size: 18,
                    color: context.colors.dangerText,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Delete',
                        maxLines: 1,
                        style: TextStyle(
                          color: context.colors.dangerText,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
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

class ManageScholarsHeroCard extends StatelessWidget {
  final int scholarCount;
  final int verifiedCount;
  final int activeCount;

  const ManageScholarsHeroCard({
    super.key,
    required this.scholarCount,
    required this.verifiedCount,
    required this.activeCount,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [context.colors.header, context.colors.heroGradientEnd],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'TOTAL SCHOLARS',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.colors.onHeader.withValues(alpha: .88),
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.4,
              ),
            ),
            const SizedBox(height: 8),
            HeroAmountText(
              amount: '$scholarCount',
              color: context.colors.onHeader,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _heroPill(context, '$verifiedCount verified', showDot: true),
                _heroPill(context, '$activeCount allowance on'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroPill(
    BuildContext context,
    String label, {
    bool showDot = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: context.colors.onHeader.withValues(alpha: .18),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: context.colors.success,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 7),
          ],
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: context.colors.onHeader,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
