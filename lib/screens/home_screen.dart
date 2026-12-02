import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../providers/app_state.dart';
import '../models/models.dart';
import '../widgets/widgets.dart';
import '../widgets/app_icons.dart';
import '../widgets/shell_tab_controller.dart';
import 'scan_claim_screen.dart';
import 'history_screen.dart';
import 'cashout_screen.dart';
import 'claims_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeNoStretchScrollBehavior extends MaterialScrollBehavior {
  const _HomeNoStretchScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      child;
}

class _HomeScreenState extends State<HomeScreen> {
  final ShellTabController _tabs = ShellTabController();
  List<WalletTransaction> _recent = [];
  List<AllowanceClaim> _pending = [];
  List<AllowanceClaim> _claims = [];
  bool _hasLoaded = false;
  String? _loadError;
  bool _offline = false;
  Timer? _poll;
  Set<String>? _seenPending;
  bool _announced = false;

  @override
  void initState() {
    super.initState();
    _tabs.addListener(_onTabChanged);
    _load();
    _poll = Timer.periodic(const Duration(seconds: 15), (_) => _checkNewQr());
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

  /// In-app notification: a new payout QR was issued to this scholar.
  Future<void> _checkNewQr() async {
    try {
      final state = context.read<AppState>();
      if (state.user?.canReceiveAllowance != true) return;
      final pending = await state.wallet.getPendingClaims(state.user!.id);
      final ids = pending.map((c) => c.id).toSet();
      final seen = _seenPending;
      _seenPending = ids;
      if (seen != null && mounted) {
        final fresh = pending.where((c) => !seen.contains(c.id)).toList();
        if (fresh.isNotEmpty) {
          final total = fresh.fold<double>(0, (s, c) => s + c.amount);
          showAppSnackBar(
            context,
            'New Allowance from admin: PHP ${fmtPhp(total)}. Scan the QR to receive it.',
            type: AppSnackBarType.info,
          );
        }
        if (seen.length != ids.length || fresh.isNotEmpty) _load();
      }
    } catch (_) {}
  }

  Future<void> _load() async {
    final state = context.read<AppState>();
    try {
      await state.refreshProfile();
      if (state.user?.canReceiveAllowance != true) {
        _recent = [];
        _pending = [];
        _claims = [];
        _loadError = null;
        _offline = false;
        return;
      }
      await state.refreshBalance();
      await state.loadAllowanceSettings();
      final uid = state.user!.id;
      final txs = await state.wallet.getTransactions(uid, limit: 20);
      final items = <WalletTransaction>[
        ...txs,
      ];
      items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _recent = items.take(4).toList();
      _pending = await state.wallet.getPendingClaims(uid);
      _claims = await state.wallet.getMyClaims(uid);
      _loadError = null;
      _offline = false;
      _seenPending ??= _pending.map((c) => c.id).toSet();
      if (!_announced && _pending.isNotEmpty && mounted) {
        _announced = true;
        final total = _pending.fold<double>(0, (s, c) => s + c.amount);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          showAppSnackBar(
            context,
            'You have ${_pending.length} Allowance(s) waiting: PHP ${fmtPhp(total)}. Scan the QR from the admin to receive it.',
            type: AppSnackBarType.info,
          );
        });
      }
    } catch (error) {
      _loadError = 'Could not load your Scholar Home. Please try again.';
      _offline = isOfflineLoadError(error);
    } finally {
      if (mounted) setState(() => _hasLoaded = true);
    }
  }

  String _friendlyDate(DateTime? date) => date == null
      ? 'Date unavailable'
      : DateFormat('MMM d, yyyy').format(date.toLocal());

  bool _isSameDay(DateTime first, DateTime second) {
    final firstLocal = first.toLocal();
    final secondLocal = second.toLocal();
    return firstLocal.year == secondLocal.year &&
        firstLocal.month == secondLocal.month &&
        firstLocal.day == secondLocal.day;
  }

  Widget _notificationRow(
    AllowanceClaim claim, {
    required String? scholarshipName,
    required bool isToday,
    required VoidCallback onTap,
  }) {
    final issuedAt = claim.issuedAt?.toLocal();
    final time = issuedAt == null
        ? ''
        : isToday
            ? DateFormat('h:mm a').format(issuedAt)
            : DateFormat('MMM d').format(issuedAt);
    final program = scholarshipName?.trim();
    final programText =
        program == null || program.isEmpty ? '' : ' from $program';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3D6),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  AppIcons.wallet,
                  color: Color(0xFF8A5A00),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Allowance ready',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Color(0xFF1B2433),
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (time.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Text(
                            time,
                            maxLines: 1,
                            softWrap: false,
                            style: const TextStyle(
                              color: Color(0xFF5B6678),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'PHP ${fmtPhp(claim.amount)}$programText is ready. '
                      "Go to the office and scan the administrator's QR code "
                      'in the app.',
                      style: const TextStyle(
                        color: Color(0xFF4A5568),
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _notificationGroup(
    String label,
    List<AllowanceClaim> notifications, {
    required String? scholarshipName,
    required bool isToday,
    required VoidCallback onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF5B6678),
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: .72,
          ),
        ),
        const SizedBox(height: 8),
        AppCard(
          radius: 22,
          shadow: false,
          backgroundColor: Colors.white,
          borderColor: const Color(0xFFE3E8EF),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          child: Column(
            children: [
              for (var index = 0; index < notifications.length; index++) ...[
                if (index > 0)
                  const Divider(height: 1, color: Color(0xFFEEF1F6)),
                _notificationRow(
                  notifications[index],
                  scholarshipName: scholarshipName,
                  isToday: isToday,
                  onTap: onTap,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _emptyNotifications() {
    return const NotificationsEmptyState();
  }

  Widget _notificationFooter() {
    return const Text(
      'Payout history is in My Payouts. Notifications never contain QR codes.',
      style: TextStyle(
        color: Color(0xFF5B6678),
        fontSize: 12,
        height: 1.5,
      ),
    );
  }

  void _showNotifications() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      backgroundColor: Colors.transparent,
      barrierColor: Theme.of(context).colorScheme.scrim.withValues(alpha: .64),
      builder: (sheetContext) {
        final now = DateTime.now();
        final scholarshipName =
            sheetContext.read<AppState>().user?.scholarshipName;
        bool isToday(AllowanceClaim claim) {
          final issuedAt = claim.issuedAt;
          return issuedAt != null && _isSameDay(issuedAt, now);
        }

        final today = _pending.where(isToday).toList();
        final earlier = _pending.where((claim) => !isToday(claim)).toList();
        final mediaSize = MediaQuery.sizeOf(sheetContext);
        final bottomInset = MediaQuery.paddingOf(sheetContext).bottom;
        final contentHeight = (mediaSize.height - bottomInset - 108)
            .clamp(0.0, mediaSize.height)
            .toDouble();

        void openPayout() {
          Navigator.pop(sheetContext);
          _openScanner();
        }

        return AppBottomSheet(
          title: 'Notifications',
          header: SizedBox(
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 44),
                  child: Text(
                    'Notifications',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF1B2433),
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Material(
                    color: const Color(0xFFF5F7FA),
                    shape: const CircleBorder(
                      side: BorderSide(color: Color(0xFFE3E8EF)),
                    ),
                    child: IconButton(
                      tooltip: 'Close notifications',
                      onPressed: () => Navigator.pop(sheetContext),
                      constraints: const BoxConstraints.tightFor(
                        width: 44,
                        height: 44,
                      ),
                      padding: EdgeInsets.zero,
                      icon: const Icon(
                        AppIcons.back,
                        color: Color(0xFF1B2433),
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          maxHeightFactor: 1,
          radius: 0,
          backgroundColor: const Color(0xFFF5F7FA),
          contentPadding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
          showDragHandle: false,
          child: SizedBox(
            height: contentHeight,
            child: _pending.isEmpty
                ? Column(
                    children: [
                      Expanded(
                        child: Center(child: _emptyNotifications()),
                      ),
                      const SizedBox(height: 12),
                      _notificationFooter(),
                    ],
                  )
                : ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      if (today.isNotEmpty)
                        _notificationGroup(
                          'TODAY',
                          today,
                          scholarshipName: scholarshipName,
                          isToday: true,
                          onTap: openPayout,
                        ),
                      if (today.isNotEmpty && earlier.isNotEmpty)
                        const SizedBox(height: 16),
                      if (earlier.isNotEmpty)
                        _notificationGroup(
                          'EARLIER',
                          earlier,
                          scholarshipName: scholarshipName,
                          isToday: false,
                          onTap: openPayout,
                        ),
                      const SizedBox(height: 12),
                      _notificationFooter(),
                    ],
                  ),
          ),
        );
      },
    );
  }

  Future<void> _openScanner() async {
    final state = context.read<AppState>();
    await state.refreshProfile();
    if (!mounted || state.user?.canReceiveAllowance != true) return;

    if (!mounted) return;
    final received = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ScanClaimScreen(shellController: _tabs),
      ),
    );
    if (received == true) _load();
  }

  Future<void> _openCashOut() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CashoutScreen()),
    );
    _load();
  }

  Widget _balanceHero(BuildContext context, double balance) {
    final balanceText = 'PHP ${fmtPhp(balance)}';
    return AppCard(
      padding: EdgeInsets.zero,
      radius: 22,
      borderColor: Colors.transparent,
      borderWidth: 0,
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF1E5AA8), Color(0xFF123F86)],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: InkWell(
                key: const ValueKey('home-balance-copy'),
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: balanceText));
                  if (context.mounted) {
                    showAppSnackBar(context, 'Balance copied.');
                  }
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'WALLET BALANCE',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Color(0xE6FFFFFF),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: .88,
                        ),
                      ),
                      const SizedBox(height: 2),
                      SizedBox(
                        width: double.infinity,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Semantics(
                            container: true,
                            label: balanceText,
                            excludeSemantics: true,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                const Text(
                                  'PHP',
                                  style: TextStyle(
                                    color: Color(0xE6FFFFFF),
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  fmtPhp(balance),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 28,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -.28,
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
              ),
            ),
            if (context.read<AppState>().user?.verificationStatus ==
                VerificationStatus.approved) ...[
              const SizedBox(width: 12),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .16),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: Color(0xFF5BE0A5),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'Verified scholar',
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _homeHeader(BuildContext context, AppUser? user) {
    final notificationCount = _pending.length;
    return Row(
      children: [
        ProfileAvatar(
          user: user,
          size: 44,
          backgroundColor: const Color(0xFFFFF3D6),
          initialsColor: const Color(0xFF7A4E00),
          initialsFontSize: 17,
          borderColor: const Color(0xFFDDA33B),
          borderWidth: 2,
          initialsOverride: user?.fullName.trim().isNotEmpty == true
              ? user!.fullName.trim()[0].toUpperCase()
              : '?',
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Welcome back',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Color(0xFF5B6678),
                  fontSize: 12,
                ),
              ),
              Text(
                user?.fullName ?? 'Scholar',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF1A2530),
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
          child: Tooltip(
            message: 'Notifications',
            child: Material(
              color: Colors.white,
              shape: const CircleBorder(
                side: BorderSide(color: Color(0xFFE3E8EF)),
              ),
              child: InkWell(
                onTap: _showNotifications,
                customBorder: const CircleBorder(),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      const Icon(
                        AppIcons.bell,
                        color: Color(0xFF1E5AA8),
                        size: 22,
                      ),
                      if (notificationCount > 0)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: Color(0xFFA52A2A),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _readyAllowanceCard(
    BuildContext context,
    AllowanceClaim claim,
  ) {
    return AppCard(
      radius: 22,
      padding: EdgeInsets.zero,
      borderColor: Colors.transparent,
      borderWidth: 0,
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFEFC45F), Color(0xFFDDA33B)],
      ),
      onTap: _openScanner,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'ALLOWANCE READY',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Color(0xFF2B1D00),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: .96,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .55),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Waiting for scan',
                          style: TextStyle(
                            color: Color(0xFF2B1D00),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Semantics(
                  container: true,
                  label: 'PHP ${fmtPhp(claim.amount)}',
                  excludeSemantics: true,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      const Text(
                        'PHP',
                        style: TextStyle(
                          color: Color(0xFF2B1D00),
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        fmtPhp(claim.amount),
                        style: const TextStyle(
                          color: Color(0xFF2B1D00),
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              claim.batchTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF2B1D00),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              "Go to the office and scan the administrator's QR code to "
              'receive your allowance.',
              style: TextStyle(
                color: Color(0xFF2B1D00),
                fontSize: 13,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _openScanner,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF123F86),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  elevation: 0,
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(AppIcons.qrScan, size: 22),
                    SizedBox(width: 10),
                    Text(
                      'Scan QR',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _noPayoutAllowanceCard() {
    return AppCard(
      radius: 22,
      padding: EdgeInsets.zero,
      backgroundColor: Colors.white,
      borderColor: const Color(0xFFE3E8EF),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'ALLOWANCE',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Color(0xFF5B6678),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: .96,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEF1F6),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'No payout waiting',
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            color: Color(0xFF4A5568),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'You have no allowance waiting right now. When the office opens '
              "a payout, scan the administrator's QR code here.",
              style: TextStyle(
                color: Color(0xFF4A5568),
                fontSize: 13,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: OutlinedButton(
                onPressed: _openScanner,
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF1E5AA8),
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFFC9D3E3)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      AppIcons.qrScan,
                      color: Color(0xFF1E5AA8),
                      size: 22,
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Scan QR',
                      style: TextStyle(
                        color: Color(0xFF1E5AA8),
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _homeActionButtons(BuildContext context) {
    return Semantics(
      label: 'Withdraw Allowance',
      button: true,
      child: SizedBox(
        width: double.infinity,
        height: 56,
        child: ElevatedButton(
          key: const ValueKey('home-withdraw-allowance'),
          onPressed: _openCashOut,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF1E5AA8),
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 56),
            padding: EdgeInsets.zero,
            elevation: 5,
            shadowColor: const Color(0xFF1E5AA8).withValues(alpha: .24),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          child: MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.noScaling),
            child: const ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    AppIcons.arrowUpRight,
                    color: Colors.white,
                    size: 20,
                  ),
                  SizedBox(width: 10),
                  Text(
                    'Withdraw Allowance',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.clip,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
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
                const HistoryScreen(embedded: true),
                const ClaimsScreen(embedded: true),
                const SettingsScreen(embedded: true),
              ],
            ),
            bottomNavigationBar: AppBottomNav(
              currentIndex: tabs.selectedIndex,
              items: AppBottomNavItems.scholar,
              onTap: tabs.select,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHomeTab(BuildContext context) {
    final state = context.watch<AppState>();
    final user = state.user;
    final activity = _recent.take(3).toList();
    return Scaffold(
      backgroundColor: context.colors.background,
      body: AppInitialLoadView(
        firstLoadPending: !_hasLoaded,
        skeleton: const HomeLoadingSkeleton(),
        child: ClipRect(
          child: ScrollConfiguration(
            behavior: const _HomeNoStretchScrollBehavior(),
            child: RefreshIndicator(
              onRefresh: _load,
              child: SafeArea(
                bottom: false,
                child: ContentWidth(
                  child: ListView(
                    physics: const ClampingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    padding: const EdgeInsets.fromLTRB(20, 28, 20, 92),
                    children: [
                      _homeHeader(context, user),
                      const SizedBox(height: 16),
                      _balanceHero(context, state.balance),
                      if (_loadError != null) ...[
                        const SizedBox(height: 16),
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
                      if (_pending.isNotEmpty)
                        _readyAllowanceCard(context, _pending.first)
                      else
                        _noPayoutAllowanceCard(),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'RECENT ACTIVITY',
                              style: TextStyle(
                                color: Color(0xFF5B6678),
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                letterSpacing: .78,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => _tabs.select(1),
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 32),
                              padding: EdgeInsets.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text(
                              'See all',
                              style: TextStyle(
                                color: Color(0xFF1E5AA8),
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _activityCard(activity),
                      const SizedBox(height: 16),
                      _homeActionButtons(context),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _activityCard(List<WalletTransaction> transactions) {
    if (transactions.isEmpty) {
      return AppCard(
        key: const ValueKey('home-recent-activity-empty'),
        radius: 22,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        backgroundColor: Colors.white,
        borderColor: const Color(0xFFE3E8EF),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: [
              Text(
                _claims.isEmpty ? 'No payouts yet.' : 'No activity yet',
                style: const TextStyle(
                  color: Color(0xFF5B6678),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return AppCard(
      radius: 22,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      backgroundColor: Colors.white,
      borderColor: const Color(0xFFE3E8EF),
      child: Column(
        children: [
          for (var index = 0; index < transactions.length; index++) ...[
            if (index > 0) const Divider(height: 1, color: Color(0xFFEEF1F6)),
            _activityRow(context, transactions[index]),
          ],
        ],
      ),
    );
  }

  Widget _activityRow(
    BuildContext context,
    WalletTransaction transaction,
  ) {
    final received = transaction.type == TxType.credit;
    final amountColor =
        received ? const Color(0xFF0F7B4F) : const Color(0xFF1A2530);
    final subtitle = transaction.subtitle.trim().isNotEmpty
        ? transaction.subtitle
        : _friendlyDate(transaction.createdAt);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color:
                  received ? const Color(0xFFE3F6EC) : const Color(0xFFE8F0FB),
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: Icon(
              received ? AppIcons.arrowDown : AppIcons.arrowUpRight,
              color:
                  received ? const Color(0xFF0F7B4F) : const Color(0xFF1E5AA8),
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  displayWalletTransactionTitle(transaction.title),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF1A2530),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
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
          SizedBox(
            width: 112,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    '${received ? '+' : '-'} PHP '
                    '${fmtPhp(transaction.amount.abs())}',
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      color: amountColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _activityStatus(transaction),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF5B6678),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _activityStatus(WalletTransaction transaction) {
    return switch (transaction.status) {
      TxStatus.completed => 'Completed',
      TxStatus.pending => 'Pending',
      TxStatus.rejected => 'Rejected',
    };
  }
}
