import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/app_state.dart';
import '../../services/wallet_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_icons.dart';
import '../../widgets/widgets.dart';
import 'fund_topup_receipt_screen.dart';

class FundingAccountScreen extends StatefulWidget {
  const FundingAccountScreen({super.key});

  @override
  State<FundingAccountScreen> createState() => _FundingAccountScreenState();
}

class _FundingAccountScreenState extends State<FundingAccountScreen> {
  FundingAccount? _account;
  FundSummary? _summary;
  List<FundEntry> _entries = [];
  bool _loading = true;
  bool _refreshingTopUp = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool showLoading = false}) async {
    if (showLoading && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final wallet = context.read<AppState>().wallet;
      final results = await Future.wait<Object?>([
        wallet.getFundingAccount(),
        wallet.getFundSummary(),
        wallet.getFundActivity(),
      ]);
      if (!mounted) return;
      setState(() {
        _account = results[0] as FundingAccount?;
        _summary = results[1] as FundSummary;
        _entries = results[2] as List<FundEntry>;
        _error = null;
        _loading = false;
      });
    } on WalletException catch (error) {
      debugPrint('Funding account load failed: $error');
      _setLoadError('Could not load the funding account. Try again.');
    } on FormatException catch (error) {
      debugPrint('Funding account load failed: $error');
      _setLoadError('Could not load the funding account. Try again.');
    } on TypeError catch (error) {
      debugPrint('Funding account load failed: $error');
      _setLoadError('Could not read the funding account data. Try again.');
    } catch (error) {
      debugPrint('Funding account load failed: $error');
      _setLoadError('Could not load the funding account. Try again.');
    }
  }

  void _setLoadError(String message) {
    if (!mounted) return;
    setState(() {
      _error = message;
      _loading = false;
    });
  }

  Future<void> _openLinkSheet() async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: context.colors.modalScrim.withValues(alpha: .55),
      sheetAnimationStyle: _sheetAnimationStyle(context),
      builder: (_) => _LinkFundingAccountSheet(account: _account),
    );
    if (result == true && mounted) await _load(showLoading: true);
  }

  Future<void> _openTopUpSheet() async {
    final account = _account;
    final summary = _summary;
    if (account == null || summary == null) return;

    final amount = await showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: context.colors.modalScrim.withValues(alpha: .55),
      sheetAnimationStyle: _sheetAnimationStyle(context),
      builder: (_) => _TopUpFundSheet(account: account, summary: summary),
    );
    if (amount == null || !mounted) return;

    setState(() => _refreshingTopUp = true);
    final receiptData = await _refreshTopUpData(amount, account.last4);
    if (mounted) setState(() => _refreshingTopUp = false);
    if (!mounted) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => FundTopUpReceiptScreen(data: receiptData),
      ),
    );
  }

  Future<FundTopUpReceiptData> _refreshTopUpData(
    double amount,
    String accountLast4,
  ) async {
    final wallet = context.read<AppState>().wallet;
    final accountFuture = wallet.getFundingAccount();
    final summaryFuture = wallet.getFundSummary();
    final activityFuture = wallet.getFundActivity();
    FundingAccount? refreshedAccount;
    FundSummary? refreshedSummary;
    List<FundEntry>? refreshedActivity;

    try {
      refreshedAccount = await accountFuture;
    } catch (_) {
      debugPrint('Funding account refresh failed after successful top-up.');
    }

    try {
      refreshedSummary = await summaryFuture;
    } catch (_) {
      debugPrint('Fund summary refresh failed after successful top-up.');
    }

    try {
      refreshedActivity = await activityFuture;
    } catch (_) {
      debugPrint('Fund activity refresh failed after successful top-up.');
    }

    if (mounted) {
      setState(() {
        if (refreshedAccount != null) _account = refreshedAccount;
        if (refreshedSummary != null) _summary = refreshedSummary;
        if (refreshedActivity != null) _entries = refreshedActivity;
      });
    }

    final topUps = refreshedActivity
            ?.where((entry) => entry.kind == FundEntryKind.topup)
            .toList() ??
        [];
    topUps.sort((left, right) => right.createdAt.compareTo(left.createdAt));
    final newestTopUp = topUps.isEmpty ? null : topUps.first;

    return FundTopUpReceiptData(
      amount: amount,
      fundingAccountLast4: refreshedAccount?.last4 ?? accountLast4,
      dateTime: newestTopUp?.createdAt ?? DateTime.now(),
      entryNumber: newestTopUp?.id.toString(),
      newAvailableFund: refreshedSummary?.available,
    );
  }

  AnimationStyle _sheetAnimationStyle(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AnimationStyle(
      duration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 250),
      reverseDuration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 200),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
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
        title: Text(
          'Funding account',
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: _loading
                ? _loadingContent(context)
                : _error != null
                    ? _errorContent()
                    : _account == null
                        ? _notLinkedContent()
                        : _linkedContent(),
          ),
          if (!_loading && _error == null)
            Positioned(
              left: 20,
              right: 20,
              bottom: 28 + MediaQuery.paddingOf(context).bottom,
              child: PrimaryButton(
                label:
                    _account == null ? 'Link bank account' : 'Allocate Funds',
                loading: _refreshingTopUp,
                loadingLabel: 'Updating fund',
                minHeight: 56,
                borderRadius: 18,
                fontSize: 16,
                backgroundColor: const Color(0xFF1E5AA8),
                foregroundColor: Colors.white,
                disabledBackgroundColor: const Color(0xFF9DB8DD),
                disabledForegroundColor: Colors.white,
                onPressed: _refreshingTopUp
                    ? null
                    : _account == null
                        ? _openLinkSheet
                        : _openTopUpSheet,
              ),
            ),
        ],
      ),
    );
  }

  Widget _loadingContent(BuildContext context) {
    final colors = context.colors;
    return AppSkeletonizer(
      enabled: true,
      reduceMotion: MediaQuery.disableAnimationsOf(context),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          AppCard(
            radius: 28,
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(width: 160, height: 14, color: colors.borderSoft),
                const SizedBox(height: 14),
                Container(width: 220, height: 38, color: colors.borderSoft),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 58,
                        color: colors.borderSoft,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        height: 58,
                        color: colors.borderSoft,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _skeletonSection(context),
          const SizedBox(height: 18),
          _skeletonSection(context),
        ],
      ),
    );
  }

  Widget _skeletonSection(BuildContext context) {
    final color = context.colors.borderSoft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(width: 150, height: 12, color: color),
        const SizedBox(height: 10),
        AppCard(
          radius: 22,
          shadow: true,
          child: Column(
            children: [
              for (var index = 0; index < 2; index++) ...[
                if (index > 0) Divider(height: 18, color: color),
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(width: 130, height: 13, color: color),
                          const SizedBox(height: 8),
                          Container(width: 180, height: 11, color: color),
                        ],
                      ),
                    ),
                    Container(width: 70, height: 13, color: color),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _errorContent() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      children: [
        ErrorCard(
          message: _error!,
          onRetry: () => _load(showLoading: true),
          prominent: true,
        ),
      ],
    );
  }

  Widget _notLinkedContent() {
    final colors = context.colors;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 100),
      children: [
        AppCard(
          radius: 22,
          shadow: false,
          backgroundColor: Colors.white,
          borderColor: const Color(0xFFE3E8EF),
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  color: colors.warningBg,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(
                  AppIcons.bankAccount,
                  color: colors.warningText,
                  size: 42,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'No funding account yet',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Link the bank account that holds the money for scholar payouts.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.textBody,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              InfoBanner(
                icon: AppIcons.warning,
                message:
                    "Payout Events can't be issued until a funding account is linked.",
                backgroundColor: colors.warningBg,
                iconColor: colors.warningText,
                textColor: colors.warningText,
                borderRadius: 18,
                padding: const EdgeInsets.all(16),
              ),
              const SizedBox(height: 12),
              PrimaryButton(
                label: 'Link account',
                icon: AppIcons.link,
                onPressed: _openLinkSheet,
                minHeight: 48,
                borderRadius: 16,
                fontSize: 14,
                backgroundColor: const Color(0xFF1E5AA8),
                foregroundColor: Colors.white,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _linkedContent() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 100),
      children: [
        const InfoBanner(
          icon: AppIcons.info,
          leading: SizedBox.shrink(),
          leadingSpacing: 0,
          message: 'Allocate Funds is a simulation. No real money moves.',
          backgroundColor: Color(0xFFE8F0FB),
          textColor: Color(0xFF1E5AA8),
          padding: EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          borderRadius: 22,
          fontSize: 14,
          textWeight: FontWeight.w500,
          textHeight: 1.4,
        ),
        const SizedBox(height: 12),
        _summaryHero(_summary!),
        const SizedBox(height: 12),
        _linkedAccountCard(_account!),
        const SizedBox(height: 14),
        const SectionLabel(
          'ACTIVITY',
          labelColor: Color(0xFF5B6678),
          fontSize: 12,
          letterSpacing: .72,
        ),
        const SizedBox(height: 8),
        _activityCard(_entries),
      ],
    );
  }

  Widget _summaryHero(FundSummary summary) {
    return AppCard(
      radius: 28,
      padding: EdgeInsets.zero,
      shadow: true,
      clipBehavior: Clip.hardEdge,
      borderColor: Colors.transparent,
      borderWidth: 0,
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF1E5AA8), Color(0xFF123F86)],
      ),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'AVAILABLE FUND',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withValues(alpha: .9),
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: .96,
              ),
            ),
            const SizedBox(height: 6),
            Semantics(
              container: true,
              label: 'PHP ${fmtPhp(summary.available)}',
              excludeSemantics: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  const Text(
                    'PHP',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        fmtPhp(summary.available),
                        maxLines: 1,
                        softWrap: false,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 34,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _heroAmountCard(
                    label: 'RESERVED',
                    amount: summary.reserved,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _heroAmountCard(
                    label: 'PAID OUT',
                    amount: summary.disbursed,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroAmountCard({required String label, required double amount}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: .9),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              'PHP ${fmtPhp(amount)}',
              maxLines: 1,
              softWrap: false,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _linkedAccountCard(FundingAccount account) {
    return AppCard(
      radius: 22,
      shadow: false,
      backgroundColor: Colors.white,
      borderColor: const Color(0xFFE3E8EF),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
            child: const Icon(
              AppIcons.bankAccount,
              color: Color(0xFF8A5A00),
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  account.bankName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF1B2433),
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${account.accountName} - ${account.last4}',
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
          const SizedBox(width: 8),
          Tooltip(
            message: 'Funding account options',
            child: TextButton(
              onPressed: _openLinkSheet,
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF1E5AA8),
                padding: EdgeInsets.zero,
                minimumSize: const Size(44, 44),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(
                'Manage',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _activityCard(List<FundEntry> entries) {
    if (entries.isEmpty) {
      return const AppCard(
        radius: 22,
        shadow: false,
        backgroundColor: Colors.white,
        borderColor: Color(0xFFE3E8EF),
        child: EmptyState(
          icon: AppIcons.wallet,
          message: 'No fund activity yet.',
        ),
      );
    }

    final displayable = entries
        .map((entry) =>
            (entry: entry, presentation: _activityPresentation(entry)))
        .where((item) => item.presentation != null)
        .toList(growable: false);
    if (displayable.isEmpty) {
      return const AppCard(
        radius: 22,
        shadow: false,
        backgroundColor: Colors.white,
        borderColor: Color(0xFFE3E8EF),
        child: EmptyState(
          icon: AppIcons.wallet,
          message: 'No fund activity yet.',
        ),
      );
    }

    return AppCard(
      radius: 22,
      shadow: false,
      backgroundColor: Colors.white,
      borderColor: const Color(0xFFE3E8EF),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: Column(
        children: [
          for (var index = 0; index < displayable.length; index++) ...[
            if (index > 0) const Divider(height: 1, color: Color(0xFFEEF1F6)),
            _activityRow(
              displayable[index].entry,
              displayable[index].presentation!,
            ),
          ],
        ],
      ),
    );
  }

  _FundActivityPresentation? _activityPresentation(FundEntry entry) {
    switch (entry.kind) {
      case FundEntryKind.topup:
        return const _FundActivityPresentation(
          title: 'Funds allocated',
          amountColor: Color(0xFF0F7B4F),
          sign: '+ ',
        );
      case FundEntryKind.reserve:
        return const _FundActivityPresentation(
          title: 'Reserved for payout',
          amountColor: Color(0xFF1B2433),
          sign: '- ',
        );
      case FundEntryKind.release:
        return const _FundActivityPresentation(
          title: 'Returned to fund',
          amountColor: Color(0xFF0F7B4F),
          sign: '+ ',
        );
      case FundEntryKind.disburse:
        return const _FundActivityPresentation(
          title: 'Paid out',
          amountColor: Color(0xFF1B2433),
          sign: '- ',
        );
    }
  }

  Widget _activityRow(
    FundEntry entry,
    _FundActivityPresentation presentation,
  ) {
    final note = entry.note?.trim();
    final date =
        DateFormat('MMM d, yyyy · h:mm a').format(entry.createdAt.toLocal());
    final displayNote = note == null || note.isEmpty
        ? null
        : displayWalletTransactionDetails(note);
    final subtitle = displayNote == null ||
            displayNote.toLowerCase() == presentation.title.toLowerCase()
        ? date
        : displayNote;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  presentation.title,
                  style: const TextStyle(
                    color: Color(0xFF1B2433),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Color(0xFF5B6678),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 145,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.topRight,
              child: Text(
                '${presentation.sign}PHP ${fmtPhp(entry.amount)}',
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  color: presentation.amountColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FundActivityPresentation {
  final String title;
  final Color amountColor;
  final String sign;

  const _FundActivityPresentation({
    required this.title,
    required this.amountColor,
    required this.sign,
  });
}

class _LinkFundingAccountSheet extends StatefulWidget {
  final FundingAccount? account;

  const _LinkFundingAccountSheet({this.account});

  @override
  State<_LinkFundingAccountSheet> createState() =>
      _LinkFundingAccountSheetState();
}

class _LinkFundingAccountSheetState extends State<_LinkFundingAccountSheet> {
  late final TextEditingController _bank;
  late final TextEditingController _accountName;
  late final TextEditingController _accountNumber;
  bool _bankTouched = false;
  bool _nameTouched = false;
  bool _numberTouched = false;
  bool _busy = false;
  String? _saveError;

  String get _digits => _accountNumber.text.replaceAll(RegExp(r'[^0-9]'), '');

  String? get _bankError =>
      _bank.text.trim().length < 2 ? 'Enter the bank name.' : null;

  String? get _nameError => _accountName.text.trim().length < 2
      ? 'Enter the name registered on the account.'
      : null;

  String? get _numberError => _digits.length < 8 || _digits.length > 20
      ? 'Enter an account number with 8 to 20 digits.'
      : null;

  bool get _isValid =>
      _bankError == null && _nameError == null && _numberError == null;

  @override
  void initState() {
    super.initState();
    _bank = TextEditingController(text: widget.account?.bankName ?? '');
    _accountName =
        TextEditingController(text: widget.account?.accountName ?? '');
    _accountNumber = TextEditingController();
  }

  @override
  void dispose() {
    _bank.dispose();
    _accountName.dispose();
    _accountNumber.clear();
    _accountNumber.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_isValid) return;
    setState(() {
      _busy = true;
      _saveError = null;
    });

    var linked = false;
    try {
      await context.read<AppState>().wallet.linkFundingAccount(
            bank: _bank.text.trim(),
            accountName: _accountName.text.trim(),
            accountNumber: _digits,
          );
      linked = true;
    } on WalletException {
      if (mounted) {
        setState(() =>
            _saveError = 'Could not link the funding account. Try again.');
      }
    } finally {
      if (mounted) {
        _accountNumber.clear();
        setState(() => _busy = false);
      }
    }

    if (linked && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AppBottomSheet(
      title: 'Link funding account',
      radius: 28,
      showDragHandle: true,
      dragHandleSize: const Size(44, 5),
      dragHandleColor: colors.sheetHandle,
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Link funding account',
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'The bank account that holds the money for payouts',
            style: TextStyle(color: colors.textBody, fontSize: 13),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            controller: _bank,
            labelText: 'Bank name',
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {
              _bankTouched = true;
              _saveError = null;
            }),
            decoration: _formDecoration(
              context,
              label: 'Bank name',
              errorText: _bankTouched ? _bankError : null,
            ),
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: _accountName,
            labelText: 'Account name',
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {
              _nameTouched = true;
              _saveError = null;
            }),
            decoration: _formDecoration(
              context,
              label: 'Account name',
              errorText: _nameTouched ? _nameError : null,
            ),
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: _accountNumber,
            labelText: 'Account number',
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {
              _numberTouched = true;
              _saveError = null;
            }),
            decoration: _formDecoration(
              context,
              label: 'Account number',
              errorText: _numberTouched ? _numberError : null,
            ),
          ),
          const SizedBox(height: 14),
          InfoBanner(
            icon: AppIcons.lock,
            message: 'Your details are used only to fund payouts.',
            backgroundColor: colors.brandTint,
            iconColor: colors.brand,
            textColor: colors.textBody,
            borderRadius: 16,
          ),
          if (_saveError != null) ...[
            const SizedBox(height: 12),
            InfoBanner(
              icon: AppIcons.error,
              message: _saveError!,
              backgroundColor: colors.dangerBg,
              iconColor: colors.dangerText,
              textColor: colors.dangerText,
              borderRadius: 16,
            ),
          ],
          const SizedBox(height: 16),
          PrimaryButton(
            label: 'Save account',
            icon: AppIcons.check,
            loading: _busy,
            loadingLabel: 'Saving account',
            minHeight: 56,
            borderRadius: 18,
            onPressed: _isValid && !_busy ? _save : null,
          ),
        ],
      ),
    );
  }
}

class _TopUpFundSheet extends StatefulWidget {
  final FundingAccount account;
  final FundSummary summary;

  const _TopUpFundSheet({
    required this.account,
    required this.summary,
  });

  @override
  State<_TopUpFundSheet> createState() => _TopUpFundSheetState();
}

class _TopUpFundSheetState extends State<_TopUpFundSheet> {
  final TextEditingController _amountController = TextEditingController();
  bool _busy = false;
  String? _topUpError;

  double? get _amount => double.tryParse(_amountController.text.trim());
  bool get _isValid => (_amount ?? 0) > 0;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  void _setAmount(String value) {
    _amountController.text = value;
    _amountController.selection = TextSelection.collapsed(offset: value.length);
    setState(() => _topUpError = null);
  }

  Future<void> _topUp() async {
    final amount = _amount;
    if (_busy || amount == null || amount <= 0) return;
    setState(() {
      _busy = true;
      _topUpError = null;
    });

    var toppedUp = false;
    try {
      await context.read<AppState>().wallet.topUpFund(amount);
      toppedUp = true;
    } on WalletException {
      if (mounted) {
        setState(() => _topUpError = 'Could not add funds. Please try again.');
      }
    } finally {
      if (mounted && !toppedUp) setState(() => _busy = false);
    }

    if (!toppedUp || !mounted) return;

    if (mounted) Navigator.of(context).pop(amount);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final double amount = _isValid ? (_amount ?? 0.0) : 0.0;
    final presets = <String, String>{
      '5000': '₱5,000',
      '10000': '₱10,000',
      '25000': '₱25,000',
      '50000': '₱50,000',
    };
    final selectedPreset = presets.containsKey(_amountController.text)
        ? _amountController.text
        : '';

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: const Color(0xFFF5F7FA),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 20),
          child: Material(
            color: Colors.white,
            shape: const CircleBorder(
              side: BorderSide(color: Color(0xFFE3E8EF)),
            ),
            child: IconButton(
              onPressed: () => Navigator.of(context).pop(),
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
          'Allocate Funds',
          style: TextStyle(
            color: Color(0xFF1B2433),
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 100),
        children: [
          const InfoBanner(
            icon: AppIcons.info,
            leading: SizedBox.shrink(),
            leadingSpacing: 0,
            message: 'Allocate Funds is a simulation. No real money moves.',
            backgroundColor: Color(0xFFE8F0FB),
            textColor: Color(0xFF123F86),
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            borderRadius: 16,
            fontSize: 13,
            textWeight: FontWeight.w400,
            textHeight: 1.5,
          ),
          const SizedBox(height: 12),
          AppCard(
            radius: 22,
            padding: const EdgeInsets.all(16),
            shadow: false,
            backgroundColor: Colors.white,
            borderColor: const Color(0xFFE3E8EF),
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
                  height: 64,
                  child: AppTextField(
                    controller: _amountController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                    ),
                    onChanged: (_) => setState(() => _topUpError = null),
                    decoration: InputDecoration(
                      hintText: '0.00',
                      hintStyle: const TextStyle(
                        color: Color(0xFF9AA4B2),
                        fontSize: 28,
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: Color(0xFFD5DCE7)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(
                          color: Color(0xFF1E5AA8),
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final preset in presets.entries)
                      SizedBox(
                        height: 40,
                        child: ChoiceChip(
                          label: Text(preset.value),
                          selected: selectedPreset == preset.key,
                          showCheckmark: false,
                          onSelected: (selected) {
                            if (selected) _setAmount(preset.key);
                          },
                          backgroundColor: Colors.white,
                          selectedColor: const Color(0xFFE8F0FB),
                          side: BorderSide(
                            color: selectedPreset == preset.key
                                ? const Color(0xFF1E5AA8)
                                : const Color(0xFFD5DCE7),
                          ),
                          labelStyle: TextStyle(
                            color: selectedPreset == preset.key
                                ? const Color(0xFF123F86)
                                : const Color(0xFF1B2433),
                            fontSize: 13,
                            fontWeight: selectedPreset == preset.key
                                ? FontWeight.w700
                                : FontWeight.w600,
                          ),
                          labelPadding: EdgeInsets.zero,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            radius: 22,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            shadow: false,
            backgroundColor: Colors.white,
            borderColor: const Color(0xFFE3E8EF),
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
                  child: const Icon(
                    AppIcons.bankAccount,
                    color: Color(0xFF8A5A00),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'From funding account',
                        style: TextStyle(
                          color: Color(0xFF5B6678),
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${widget.account.bankName} - ${widget.account.last4}',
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
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            radius: 22,
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
            shadow: false,
            backgroundColor: Colors.white,
            borderColor: const Color(0xFFE3E8EF),
            child: Column(
              children: [
                _summaryRow(
                  label: 'Available fund now',
                  value: 'PHP ${fmtPhp(widget.summary.available)}',
                  valueColor: const Color(0xFF1B2433),
                  valueWeight: FontWeight.w600,
                ),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: Color(0xFFEEF1F6),
                ),
                _summaryRow(
                  label: 'Available fund after',
                  value: 'PHP ${fmtPhp(widget.summary.available + amount)}',
                  valueColor: const Color(0xFF0F7B4F),
                  valueWeight: FontWeight.w700,
                ),
              ],
            ),
          ),
          if (_topUpError != null) ...[
            const SizedBox(height: 12),
            InfoBanner(
              icon: AppIcons.error,
              message: _topUpError!,
              backgroundColor: colors.dangerBg,
              iconColor: colors.dangerText,
              textColor: colors.dangerText,
              borderRadius: 16,
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: PrimaryButton(
            label: 'Allocate PHP ${fmtPhp(amount)}',
            loading: _busy,
            loadingLabel: 'Allocating funds',
            minHeight: 56,
            borderRadius: 18,
            fontSize: 16,
            backgroundColor: const Color(0xFF1E5AA8),
            foregroundColor: Colors.white,
            disabledBackgroundColor: const Color(0xFF9DB8DD),
            disabledForegroundColor: Colors.white,
            onPressed: _isValid && !_busy ? _topUp : null,
          ),
        ),
      ),
    );
  }

  Widget _summaryRow({
    required String label,
    required String value,
    required Color valueColor,
    required FontWeight valueWeight,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF5B6678),
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                value,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  color: valueColor,
                  fontSize: 14,
                  fontWeight: valueWeight,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

InputDecoration _formDecoration(
  BuildContext context, {
  required String label,
  String? errorText,
}) {
  final colors = context.colors;
  return InputDecoration(
    labelText: label,
    errorText: errorText,
    labelStyle: TextStyle(color: colors.textBody),
    hintStyle: TextStyle(color: colors.hint),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: colors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: colors.brand, width: 1.5),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: colors.dangerBorder),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: colors.dangerBorder, width: 1.5),
    ),
  );
}
