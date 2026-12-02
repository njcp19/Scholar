import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/app_state.dart';
import '../services/wallet_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_icons.dart';
import 'cashout_receipt_screen.dart';
import '../widgets/widgets.dart';
import 'fingerprint_screen.dart';
import 'linked_accounts_screen.dart';

/// Scholar: Cash Out.
class CashoutScreen extends StatefulWidget {
  const CashoutScreen({super.key});

  @override
  State<CashoutScreen> createState() => _CashoutScreenState();
}

class _CashoutScreenState extends State<CashoutScreen> {
  final _amount = TextEditingController();
  List<LinkedAccount> _accounts = [];
  List<Withdrawal> _history = [];
  int? _selected;
  bool _loading = true;
  bool _busy = false;
  String? _cashoutIdempotencyKey;
  int? _cashoutKeyAccountId;
  double? _cashoutKeyAmount;

  @override
  void initState() {
    super.initState();
    _amount.addListener(_invalidateCashoutKey);
    _load();
  }

  @override
  void dispose() {
    _amount.removeListener(_invalidateCashoutKey);
    _amount.dispose();
    super.dispose();
  }

  void _invalidateCashoutKey() {
    _cashoutIdempotencyKey = null;
    _cashoutKeyAccountId = null;
    _cashoutKeyAmount = null;
  }

  String _cashoutKeyFor(double amount, int accountId) {
    if (_cashoutIdempotencyKey == null ||
        _cashoutKeyAccountId != accountId ||
        _cashoutKeyAmount != amount) {
      final random = Random.secure();
      final randomHex = List.generate(
        16,
        (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
      final timestampHex =
          DateTime.now().microsecondsSinceEpoch.toRadixString(16);
      _cashoutIdempotencyKey = '$timestampHex$randomHex';
      _cashoutKeyAccountId = accountId;
      _cashoutKeyAmount = amount;
    }
    return _cashoutIdempotencyKey!;
  }

  Future<bool> _load({bool silent = false}) async {
    final state = context.read<AppState>();
    try {
      final user = state.user ?? await state.auth.currentAppUser();
      if (user == null) {
        if (!mounted) return false;
        setState(() {
          _accounts = [];
          _history = [];
          _selected = null;
        });
        return false;
      }
      state.user = user;
      await state.refreshBalance();
      final accounts = await state.wallet.getLinkedAccounts(user.id);
      final history = await state.wallet.getMyWithdrawals(user.id);
      if (!mounted) return false;
      final selectedAccount = _selected != null &&
              accounts.any((account) => account.id == _selected)
          ? _selected
          : accounts.firstOrNull?.id;
      if (selectedAccount != _selected) _invalidateCashoutKey();
      setState(() {
        _accounts = accounts;
        _history = history;
        _selected = selectedAccount;
      });
      return true;
    } catch (_) {
      if (mounted && !silent) {
        showMsg(context, 'Could not load allowance details.', error: true);
      }
      return false;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _manageAccounts() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const LinkedAccountsScreen()),
    );
    _load();
  }

  Future<void> _selectAccount() async {
    if (_accounts.length < 2) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => AppBottomSheet(
        title: 'Choose an account',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final account in _accounts) ...[
              if (account != _accounts.first) const SizedBox(height: 10),
              _accountCard(
                account,
                selected: account.id == _selected,
                onTap: () {
                  if (_selected != account.id) _invalidateCashoutKey();
                  setState(() => _selected = account.id);
                  Navigator.pop(sheetContext);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    final state = context.read<AppState>();
    final amount = double.tryParse(_amount.text.trim());
    final acc = _accounts.where((a) => a.id == _selected).firstOrNull;
    if (acc == null) {
      showMsg(context, 'Link and select an account first.', error: true);
      return;
    }
    if (amount == null || amount < WalletService.minCashout) {
      showMsg(
        context,
        'Minimum amount to withdraw is PHP ${fmtPhp(WalletService.minCashout)}.',
        error: true,
      );
      return;
    }
    if (amount > state.balance) {
      showMsg(context, 'Amount is more than your balance.', error: true);
      return;
    }

    final idempotencyKey = _cashoutKeyFor(amount, acc.id);
    FocusManager.instance.primaryFocus?.unfocus();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x73121F33),
      builder: (sheetContext) => _CashoutReviewSheet(
        amount: fmtPhp(amount),
        destination: '${acc.providerLabel} ${acc.masked}',
        accountName: acc.accountName,
        balanceAfter: fmtPhp(state.balance - amount),
        onBack: () => Navigator.pop(sheetContext, false),
        onConfirm: () => Navigator.pop(sheetContext, true),
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _busy = true);
    try {
      if (!state.fingerprintRegistered) {
        await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (_) => const FingerprintScreen(required: true),
          ),
        );
        if (!mounted || !state.fingerprintRegistered) return;
      }
      final verified = await state.verifyFingerprint(
          'Confirm Withdraw Allowance: PHP ${fmtPhp(amount)}');
      if (!mounted) return;
      if (!verified) {
        throw WalletException('Biometrics not verified. Nothing was deducted.');
      }
      await state.wallet.requestWithdrawal(
        accountId: acc.id,
        amount: amount,
        idempotencyKey: idempotencyKey,
      );
      _invalidateCashoutKey();
      _amount.clear();
      final historyLoaded = await _load(silent: true);
      if (mounted) {
        showMsg(context, 'Allowance withdrawn.');
      }
      await Future<void>.delayed(const Duration(seconds: 2));
      if (!mounted) return;
      if (historyLoaded && _history.isNotEmpty) {
        await Navigator.push<void>(
          context,
          MaterialPageRoute(
            builder: (_) => CashoutReceiptScreen(withdrawal: _history.first),
          ),
        );
      }
    } on WalletException {
      if (mounted) {
        showMsg(
          context,
          'Could not complete the allowance transfer. Please try again.',
          error: true,
        );
      }
    } catch (_) {
      if (mounted) {
        showMsg(
          context,
          'Could not confirm the result. Check your allowance history, then retry with the same amount and account.',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _roundBackButton() {
    return Padding(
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
    );
  }

  Widget _balanceHero(double balance) {
    return CashoutBalanceHeroCard(balance: balance);
  }

  Widget _accountCard(
    LinkedAccount account, {
    required bool selected,
    required VoidCallback onTap,
  }) {
    final icon = account.provider == PayoutProvider.bank
        ? AppIcons.bankAccount
        : AppIcons.phone;
    final subtitle = '${account.accountName} · ${account.masked}';
    return Material(
      color: context.colors.surface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color:
                  selected ? context.colors.brand : context.colors.borderSoft,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: context.colors.brandTint,
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Icon(icon, color: context.colors.brand, size: 23),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      account.providerLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.colors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.colors.textBody,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (selected)
                Icon(
                  AppIcons.checkCircle,
                  color: context.colors.brand,
                  size: 26,
                )
              else
                Icon(AppIcons.chevronRight, color: context.colors.hint),
            ],
          ),
        ),
      ),
    );
  }

  Widget _linkAccountCard() {
    return Material(
      color: context.colors.surface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: _manageAccounts,
        child: CustomPaint(
          foregroundPainter: _DashedBorderPainter(
            color: context.colors.brand.withValues(alpha: .58),
            radius: 22,
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: context.colors.brandTint,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child: Icon(AppIcons.plus, color: context.colors.brand),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Link an account',
                        style: TextStyle(
                          color: context.colors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'GCash, Maya or bank',
                        style: TextStyle(
                          color: context.colors.textBody,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(AppIcons.chevronRight, color: context.colors.textBody),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _linkedAccountRow(LinkedAccount account) {
    final lastFour = account.accountNumber.length > 4
        ? account.accountNumber.substring(account.accountNumber.length - 4)
        : account.accountNumber;
    final icon = account.provider == PayoutProvider.bank
        ? AppIcons.bankAccount
        : AppIcons.phone;

    return AppCard(
      radius: 22,
      shadow: false,
      backgroundColor: Colors.white,
      borderColor: const Color(0xFFE3E8EF),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      onTap: _accounts.length > 1 ? _selectAccount : null,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3D6),
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: Icon(icon, color: const Color(0xFF8A5A00), size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'To linked account',
                  style: TextStyle(
                    color: Color(0xFF5B6678),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${account.accountName} - $lastFour',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF1B2433),
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: _manageAccounts,
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF1E5AA8),
              padding: EdgeInsets.zero,
              minimumSize: const Size(44, 44),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text(
              'Change',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _amountCard({
    required double? amount,
    required String? error,
    required double balance,
  }) {
    return AppCard(
      radius: 22,
      shadow: false,
      backgroundColor: Colors.white,
      borderColor: const Color(0xFFE3E8EF),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'AMOUNT (PHP)',
            style: TextStyle(
              color: Color(0xFF5B6678),
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: .96,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 60,
            child: TextField(
              controller: _amount,
              onChanged: (_) => setState(() {}),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(
                  RegExp(r'^\d*\.?\d{0,2}'),
                ),
              ],
              textAlign: TextAlign.left,
              style: const TextStyle(
                color: Color(0xFF1B2433),
                fontSize: 26,
                fontWeight: FontWeight.w700,
              ),
              decoration: InputDecoration(
                hintText: '0.00',
                hintStyle: const TextStyle(color: Color(0xFF9AA5B5)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: Color(0xFFD5DCE7)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(
                    color: error == null
                        ? const Color(0xFFD5DCE7)
                        : const Color(0xFFB42318),
                    width: error == null ? 1 : 1.5,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(
                    color: error == null
                        ? const Color(0xFF1E5AA8)
                        : const Color(0xFFB42318),
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: 6),
            Text(
              error,
              style: const TextStyle(
                color: Color(0xFFA32117),
                fontSize: 12,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _amountChip(
                label: '500',
                selected: amount == 500,
                onPressed: () => _setAmount(500),
              ),
              _amountChip(
                label: '1,000',
                selected: amount == 1000,
                onPressed: () => _setAmount(1000),
              ),
              _amountChip(
                label: 'All',
                selected: amount != null && amount == balance,
                onPressed: balance > 0 ? () => _setAmount(balance) : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _setAmount(double value) {
    final text = value.toStringAsFixed(2);
    setState(() {
      _amount.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    });
  }

  Widget _amountChip({
    required String label,
    required bool selected,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      height: 40,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor:
              selected ? const Color(0xFF123F86) : const Color(0xFF1B2433),
          backgroundColor: selected ? const Color(0xFFE8F0FB) : Colors.white,
          side: BorderSide(
            color: selected ? const Color(0xFF1E5AA8) : const Color(0xFFD5DCE7),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          minimumSize: const Size(0, 40),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          textStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        child: Text(label, maxLines: 1),
      ),
    );
  }

  String? _amountError(double? amount, double balance) {
    if (_amount.text.trim().isEmpty) return null;
    if (amount == null || amount < WalletService.minCashout) {
      return 'Minimum amount to withdraw is PHP ${fmtPhp(WalletService.minCashout)}.';
    }
    if (amount > balance) return 'Amount is more than your balance.';
    return null;
  }

  String _disabledHint({
    required double balance,
    required double? amount,
    required String? error,
  }) {
    if (_accounts.isEmpty) {
      return 'Link an account to withdraw your allowance.';
    }
    if (balance < WalletService.minCashout) {
      return 'Receive an allowance of at least PHP ${fmtPhp(WalletService.minCashout)} to withdraw.';
    }
    if (amount == null) {
      return 'Enter an amount of at least PHP ${fmtPhp(WalletService.minCashout)} to continue.';
    }
    if (error != null) return 'Enter an amount within your available balance.';
    return '';
  }

  Widget _emptyHistoryCard() {
    return AppCard(
      radius: 22,
      shadow: true,
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: context.colors.brandTint,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(AppIcons.receipt, color: context.colors.brand),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No allowance activity yet',
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Your allowance activity will show up here',
                  style: TextStyle(
                    color: context.colors.textBody,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color _statusColor(WithdrawalStatus status) => switch (status) {
        WithdrawalStatus.completed => context.colors.successText,
        WithdrawalStatus.pending ||
        WithdrawalStatus.processing =>
          context.colors.warningText,
        _ => context.colors.dangerText,
      };

  Color _statusBackground(WithdrawalStatus status) => switch (status) {
        WithdrawalStatus.completed => context.colors.successBg,
        WithdrawalStatus.pending ||
        WithdrawalStatus.processing =>
          context.colors.warningBg,
        _ => context.colors.dangerBg,
      };

  Widget _withdrawalCard(Withdrawal withdrawal) {
    final statusColor = _statusColor(withdrawal.status);
    final lastFour = withdrawal.accountNumber.length > 4
        ? '•••• ${withdrawal.accountNumber.substring(withdrawal.accountNumber.length - 4)}'
        : withdrawal.accountNumber;
    final date = DateFormat('MMM d, yyyy · h:mm a')
        .format(withdrawal.createdAt.toLocal());
    final statusLabel = switch (withdrawal.status) {
      WithdrawalStatus.pending => 'Pending',
      WithdrawalStatus.processing => 'Processing',
      WithdrawalStatus.completed => 'Completed',
      WithdrawalStatus.failed => 'Failed',
      WithdrawalStatus.cancelled => 'Cancelled',
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ListRowCard(
        minHeight: 86,
        padding: const EdgeInsets.all(16),
        radius: 22,
        shadow: true,
        onTap: () => Navigator.push<void>(
          context,
          MaterialPageRoute(
            builder: (_) => CashoutReceiptScreen(withdrawal: withdrawal),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: context.colors.dangerBg,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                AppIcons.arrowUpRight,
                color: context.colors.dangerText,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'To ${withdrawal.providerLabel}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.colors.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$date · $lastFour',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.colors.textBody,
                      fontSize: 12,
                    ),
                  ),
                  if (withdrawal.reference.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      'Reference: ${withdrawal.reference}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.colors.textBody,
                        fontSize: 11,
                      ),
                    ),
                  ],
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      StatusChip(
                        statusLabel,
                        color: statusColor,
                        bg: _statusBackground(withdrawal.status),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 102,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  '-${fmtPhp(withdrawal.amount)}',
                  maxLines: 1,
                  style: TextStyle(
                    color: context.colors.dangerText,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _loadingSkeleton(BuildContext context) {
    final placeholderColor = context.colors.borderSoft;
    return AppSkeletonizer(
      enabled: true,
      child: Column(
        children: [
          AppCard(
            radius: 28,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(width: 150, height: 14, color: placeholderColor),
                const SizedBox(height: 12),
                Container(width: 230, height: 42, color: placeholderColor),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            radius: 22,
            child: Container(height: 52, color: placeholderColor),
          ),
          const SizedBox(height: 16),
          AppCard(
            radius: 22,
            child: Container(height: 58, color: placeholderColor),
          ),
          const SizedBox(height: 16),
          AppCard(
            radius: 22,
            child: Container(height: 120, color: placeholderColor),
          ),
          const SizedBox(height: 16),
          AppCard(
            radius: 22,
            child: Container(height: 52, color: placeholderColor),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final amount = double.tryParse(_amount.text.trim());
    final amountError = _amountError(amount, state.balance);
    final selectedAccount =
        _accounts.where((account) => account.id == _selected).firstOrNull;
    final accountAvailable = selectedAccount != null;
    final canSubmit = !_loading &&
        !_busy &&
        accountAvailable &&
        state.balance >= WalletService.minCashout &&
        amount != null &&
        amountError == null;
    final disabledHint = _disabledHint(
      balance: state.balance,
      amount: amount,
      error: amountError,
    );

    return Scaffold(
      backgroundColor: context.colors.background,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: context.colors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leadingWidth: 64,
        leading: _roundBackButton(),
        title: Text(
          'Withdraw Allowance',
          style: TextStyle(
            color: context.colors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: ScrollConfiguration(
              behavior: const _CashoutScrollBehavior(),
              child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const ClampingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
                  children: [
                    const InfoBanner(
                      icon: AppIcons.info,
                      leading: SizedBox.shrink(),
                      leadingSpacing: 0,
                      message: 'This is a simulation. No real money is sent.',
                      backgroundColor: Color(0xFFE8F0FB),
                      textColor: Color(0xFF1E5AA8),
                      padding:
                          EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                      borderRadius: 22,
                      fontSize: 14,
                      textWeight: FontWeight.w500,
                      textHeight: 1.4,
                    ),
                    const SizedBox(height: 12),
                    if (_loading)
                      _loadingSkeleton(context)
                    else ...[
                      _balanceHero(state.balance),
                      const SizedBox(height: 12),
                      _amountCard(
                        amount: amount,
                        error: amountError,
                        balance: state.balance,
                      ),
                      if (!canSubmit && disabledHint.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          disabledHint,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: context.colors.textBody,
                            fontSize: 13,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      if (_accounts.isEmpty)
                        _linkAccountCard()
                      else if (selectedAccount != null)
                        _linkedAccountRow(selectedAccount),
                      const SizedBox(height: 22),
                      SectionLabel('ALLOWANCE HISTORY (${_history.length})'),
                      const SizedBox(height: 10),
                      if (_history.isEmpty)
                        _emptyHistoryCard()
                      else
                        ..._history.map(_withdrawalCard),
                    ],
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 28 + MediaQuery.paddingOf(context).bottom,
            child: PrimaryButton(
              label: amount == null
                  ? 'Withdraw Allowance'
                  : 'Withdraw PHP ${fmtPhp(amount)}',
              onPressed: canSubmit ? _submit : null,
              loading: _busy,
              minHeight: 56,
              borderRadius: 18,
              fontSize: 16,
              backgroundColor: const Color(0xFF1E5AA8),
              foregroundColor: Colors.white,
              disabledBackgroundColor: const Color(0xFF9DB8DD),
              disabledForegroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  final Color color;
  final double radius;

  const _DashedBorderPainter({required this.color, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(radius),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = (distance + 7).clamp(0, metric.length).toDouble();
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance = end + 5;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) =>
      color != oldDelegate.color || radius != oldDelegate.radius;
}

class _CashoutScrollBehavior extends MaterialScrollBehavior {
  const _CashoutScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      child;
}

class CashoutBalanceHeroCard extends StatelessWidget {
  final double balance;

  const CashoutBalanceHeroCard({
    super.key,
    required this.balance,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      radius: 22,
      shadow: false,
      backgroundColor: Colors.white,
      borderColor: const Color(0xFFE3E8EF),
      padding: const EdgeInsets.all(18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'AVAILABLE BALANCE',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFF5B6678),
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: .96,
            ),
          ),
          const SizedBox(height: 4),
          Semantics(
            container: true,
            label: 'PHP ${fmtPhp(balance)}',
            excludeSemantics: true,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                const Text(
                  'PHP',
                  style: TextStyle(
                    color: Color(0xFF1B2433),
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      fmtPhp(balance),
                      maxLines: 1,
                      softWrap: false,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFF1B2433),
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CashoutReviewSheet extends StatelessWidget {
  final String amount;
  final String destination;
  final String accountName;
  final String balanceAfter;
  final VoidCallback onBack;
  final VoidCallback onConfirm;

  const _CashoutReviewSheet({
    required this.amount,
    required this.destination,
    required this.accountName,
    required this.balanceAfter,
    required this.onBack,
    required this.onConfirm,
  });

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF5B6678),
              fontSize: 14,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: Color(0xFF1B2433),
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AnimatedPadding(
      duration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: [
            BoxShadow(
              color: Color(0x1F123F86),
              offset: Offset(0, -8),
              blurRadius: 24,
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD5DCE7),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Review withdrawal',
                  style: TextStyle(
                    color: Color(0xFF1B2433),
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'YOU ARE WITHDRAWING',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF5B6678),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .96,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    const Text(
                      'PHP',
                      style: TextStyle(
                        color: Color(0xFF1B2433),
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          amount,
                          maxLines: 1,
                          softWrap: false,
                          style: const TextStyle(
                            color: Color(0xFF1B2433),
                            fontSize: 36,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F7FA),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 2,
                  ),
                  child: Column(
                    children: [
                      _detailRow('To', destination),
                      const Divider(height: 1, color: Color(0xFFEEF1F6)),
                      _detailRow('Account name', accountName),
                      const Divider(height: 1, color: Color(0xFFEEF1F6)),
                      _detailRow('Balance after', 'PHP $balanceAfter'),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'You will confirm with your fingerprint or face.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF5B6678),
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      flex: 10,
                      child: SizedBox(
                        height: 56,
                        child: OutlinedButton(
                          onPressed: onBack,
                          style: OutlinedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: const Color(0xFF1E5AA8),
                            side: const BorderSide(color: Color(0xFFC9D3E3)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          child: const Text('Back'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 14,
                      child: PrimaryButton(
                        label: 'Confirm',
                        icon: AppIcons.fingerprint,
                        onPressed: onConfirm,
                        minHeight: 56,
                        borderRadius: 18,
                        fontSize: 16,
                        iconSize: 22,
                        iconSpacing: 8,
                        backgroundColor: const Color(0xFF1E5AA8),
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
