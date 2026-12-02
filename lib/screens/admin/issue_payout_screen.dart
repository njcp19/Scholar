import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../data/demo_allowance_repository.dart';
import '../../models/models.dart';
import '../../providers/app_state.dart';
import '../../services/scholarship_catalog_service.dart';
import '../../services/wallet_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/widgets.dart';
import '../../widgets/app_icons.dart';
import '../fingerprint_screen.dart';
import 'funding_account_screen.dart';
import 'program_payout_qr_screen.dart';

/// Admin: issue a payout batch for a selected scholarship program.
class IssuePayoutScreen extends StatefulWidget {
  const IssuePayoutScreen({super.key});
  @override
  State<IssuePayoutScreen> createState() => _IssuePayoutScreenState();
}

class _IssuePayoutScreenState extends State<IssuePayoutScreen> {
  final _catalogService = ScholarshipCatalogService();
  final _batchTitle = TextEditingController();
  final _academicPeriod = TextEditingController();
  final _distributionDate = TextEditingController();
  DateTime? _selectedDistributionDate;
  List<ScholarshipCatalogItem> _programs = [];
  List<ProgramRosterScholar> _roster = [];
  List<ProgramRosterScholar> _unassignedScholars = [];
  Map<String, ScholarshipProgramBudget> _programBudgets = {};
  ScholarshipCatalogItem? _selectedProgram;
  final Set<String> _selectedScholarIds = {};
  FundingAccount? _fundingAccount;
  FundSummary? _fundSummary;
  bool _fundingAccountLoaded = false;
  bool _loading = true;
  bool _rosterLoading = false;
  bool _fundingAccountLoadFailed = false;
  bool _showUnassigned = false;
  bool _busy = false;
  bool _generating = false;
  String? _loadError;
  String? _rosterError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _batchTitle.dispose();
    _academicPeriod.dispose();
    _distributionDate.dispose();
    super.dispose();
  }

  Future<void> _pickDistributionDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _selectedDistributionDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (selected == null || !mounted) return;
    setState(() {
      _selectedDistributionDate =
          DateTime(selected.year, selected.month, selected.day);
      _distributionDate.text =
          DateFormat('MMM d, yyyy').format(_selectedDistributionDate!);
    });
  }

  Future<void> _load() async {
    _fundingAccount = null;
    _fundSummary = null;
    _fundingAccountLoaded = false;
    _fundingAccountLoadFailed = false;
    _loadError = null;
    try {
      final state = context.read<AppState>();
      final results = await Future.wait<dynamic>([
        _catalogService.list(includeInactive: false),
        _catalogService.getProgramBudgets(),
        state.wallet.listUnassignedScholars(),
      ]);
      _programs = results[0] as List<ScholarshipCatalogItem>;
      final budgets = results[1] as List<ScholarshipProgramBudget>;
      _programBudgets = {
        for (final budget in budgets) budget.programName: budget,
      };
      _unassignedScholars = results[2] as List<ProgramRosterScholar>;
      _batchTitle.text = 'Scholarship payout • ${DateTime.now().year}';

      try {
        _fundingAccount = await state.wallet.getFundingAccount();
        _fundingAccountLoaded = true;
      } catch (error) {
        _fundingAccount = null;
        _fundingAccountLoaded = true;
        _fundingAccountLoadFailed = true;
        _loadError = error is WalletException
            ? error.message
            : 'Could not load the funding account. Please try again.';
      }

      try {
        _fundSummary = await state.wallet.getFundSummary();
      } catch (error) {
        _fundSummary = null;
        _loadError ??= error is WalletException
            ? error.message
            : 'Could not load available funds. Please try again.';
      }
    } catch (error) {
      _loadError = error is WalletException
          ? error.message
          : error is ScholarshipCatalogException
              ? error.message
              : 'Could not load scholarship programs. Please try again.';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _selectProgram(ScholarshipCatalogItem? program) async {
    if (program == null) return;
    setState(() {
      _selectedProgram = program;
      _roster = [];
      _selectedScholarIds.clear();
      _rosterLoading = true;
      _rosterError = null;
    });
    if (_batchTitle.text.trim().isEmpty ||
        _batchTitle.text.startsWith('Scholarship payout')) {
      _batchTitle.text = '${program.name} • ${DateTime.now().year}';
    }
    try {
      final roster =
          await context.read<AppState>().wallet.listProgramRoster(program.name);
      if (!mounted || _selectedProgram?.name != program.name) return;
      setState(() {
        _roster = roster;
        _selectedScholarIds.addAll(roster.map((scholar) => scholar.id));
      });
    } catch (error) {
      if (mounted) {
        final message = error is WalletException
            ? error.message
            : 'Could not load this program roster.';
        setState(() => _rosterError = message);
        showAppSnackBar(
          context,
          message,
          type: AppSnackBarType.error,
        );
      }
    } finally {
      if (mounted && _selectedProgram?.name == program.name) {
        setState(() => _rosterLoading = false);
      }
    }
  }

  Future<void> _openFundingAccount() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const FundingAccountScreen()),
    );
    if (mounted) await _load();
  }

  Future<void> _generate() async {
    if (_generating) return;
    final state = context.read<AppState>();
    final program = _selectedProgram;
    final allowance = program?.allowanceAmount;
    final selected = _roster
        .where((scholar) => _selectedScholarIds.contains(scholar.id))
        .toList(growable: false);
    if (selected.isEmpty) {
      showMsg(context, 'Select at least one scholar.', error: true);
      return;
    }
    if (program == null || allowance == null || allowance <= 0) {
      showMsg(context, 'Set an allowance for this program first.', error: true);
      return;
    }
    final distributionDate = _selectedDistributionDate;
    if (distributionDate == null) {
      showMsg(context, 'Select a distribution date.', error: true);
      return;
    }
    setState(() => _generating = true);
    try {
      // FR-29: the admin confirms the disbursement with the device biometric
      // prompt before any QR is generated or any amount is reserved.
      if (!state.fingerprintRegistered) {
        await Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => const FingerprintScreen(required: true)));
        if (!mounted || !state.fingerprintRegistered) return;
      }
      final selectedCount = selected.length;
      final total = selectedCount * allowance;
      final scholarWord = selectedCount == 1 ? 'scholar' : 'scholars';
      final confirmationMessage =
          'Disburse PHP ${fmtPhp(total)} to $selectedCount $scholarWord?';
      final confirmed = await _confirmDisbursement(
        selectedCount: selectedCount,
        total: total,
        amountPerScholar: allowance,
        confirmationMessage: confirmationMessage,
        programName: program.name,
        programBudgetLeft: _programBudgets[program.name]?.programBudget == null
            ? null
            : _programBudgets[program.name]?.budgetRemaining,
        fundAfter:
            _fundSummary == null ? null : _fundSummary!.available - total,
      );
      if (!mounted || confirmed == null) return;
      if (!confirmed) {
        showMsg(context, 'Biometrics not verified. No payout was issued.',
            error: true);
        return;
      }
      setState(() => _busy = true);
      final result = await state.wallet.issueProgramPayout(
        program: program.name,
        title: _batchTitle.text.trim(),
        recipients: selected.map((scholar) => scholar.id).toList(),
        distributionDate: distributionDate,
      );
      DemoAllowanceRepository.instance.setAcademicPeriod(
        _batchTitle.text.trim(),
        _academicPeriod.text,
      );
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ProgramPayoutQrScreen(
            batchId: result.batchId,
            programName: result.program,
            title: result.title,
            amountPerScholar: result.amountPerScholar,
            recipientNames: result.recipients
                .map((recipient) => recipient.scholarName)
                .toList(),
            eventToken: result.eventToken,
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        showMsg(
          context,
          error is WalletException
              ? error.message
              : 'Could not issue this payout. Please try again.',
          error: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _generating = false;
        });
      }
    }
  }

  Future<bool?> _confirmDisbursement({
    required int selectedCount,
    required double total,
    required double amountPerScholar,
    required String confirmationMessage,
    required String programName,
    required double? programBudgetLeft,
    required double? fundAfter,
  }) async {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    Object? confirmationError;
    StackTrace? confirmationStackTrace;
    var hasConfirmationError = false;
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x8C0E1A2E),
      sheetAnimationStyle: AnimationStyle(
        duration:
            reduceMotion ? Duration.zero : const Duration(milliseconds: 250),
        reverseDuration:
            reduceMotion ? Duration.zero : const Duration(milliseconds: 200),
      ),
      builder: (sheetContext) => FractionallySizedBox(
        heightFactor: 1,
        child: ProgramPayoutConfirmationView(
          programName: programName,
          selectedCount: selectedCount,
          amountPerScholar: amountPerScholar,
          total: total,
          programBudgetLeft: programBudgetLeft,
          fundAfter: fundAfter,
          onBack: () => Navigator.pop(sheetContext),
          onConfirm: () async {
            try {
              return await context.read<AppState>().verifyFingerprint(
                    confirmationMessage,
                  );
            } catch (error, stackTrace) {
              hasConfirmationError = true;
              confirmationError = error;
              confirmationStackTrace = stackTrace;
              return false;
            }
          },
        ),
      ),
    );
    if (hasConfirmationError) {
      Error.throwWithStackTrace(
        confirmationError!,
        confirmationStackTrace!,
      );
    }
    return confirmed;
  }

  InputDecoration _fieldDecoration(
    BuildContext context, {
    String? hintText,
    Widget? suffixIcon,
    bool focused = false,
  }) {
    final colors = context.colors;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(
        color: focused ? colors.brand : colors.border,
        width: focused ? 2 : 1,
      ),
    );
    return InputDecoration(
      hintText: hintText,
      hintStyle: TextStyle(color: colors.hint, fontSize: 15),
      filled: true,
      fillColor: colors.surface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: border,
      enabledBorder: border,
      focusedBorder: border,
      suffixIcon: suffixIcon,
    );
  }

  Widget _periodChips() {
    final colors = context.colors;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final period in ['1st Semester', '2nd Semester', 'Summer'])
          ActionChip(
            label: Text(
              period,
              style: TextStyle(
                color: colors.textBody,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            onPressed: () => setState(() => _academicPeriod.text = period),
            backgroundColor: colors.surface,
            side: BorderSide(color: colors.border),
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            labelPadding: const EdgeInsets.symmetric(horizontal: 6),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
          ),
      ],
    );
  }

  Widget _fundingAccountCard(FundingAccount account) {
    final colors = context.colors;
    return AppCard(
      radius: 22,
      shadow: true,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: colors.warningBg,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: Icon(
              AppIcons.bankAccount,
              color: colors.warningText,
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
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${account.accountName} · •••• ${account.last4}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textBody,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          TextButton(
            onPressed: _openFundingAccount,
            style: TextButton.styleFrom(
              foregroundColor: colors.brand,
              minimumSize: const Size(48, 44),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: const Text(
              'Manage',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fundCheckCard({
    required int selectedCount,
    required double amountPerScholar,
    required double total,
    required FundSummary summary,
    required ScholarshipProgramBudget? budget,
    required bool overBudget,
  }) {
    final enoughFunds = summary.available >= total;
    final allowanceSet = _selectedProgram?.allowanceAmount != null &&
        _selectedProgram!.allowanceAmount! > 0;
    final budgetAfter = (budget?.budgetRemaining ?? 0) - total;
    final fundAfter = summary.available - total;
    final blockingMessage = overBudget
        ? "This payout is over the program's remaining budget."
        : !enoughFunds
            ? 'Not enough bank funds are available for this payout.'
            : _selectedProgram != null && !allowanceSet
                ? 'Set an allowance for this program first.'
                : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          radius: 22,
          shadow: false,
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
          backgroundColor: Colors.white,
          borderColor: const Color(0xFFE3E8EF),
          child: Column(
            children: [
              _fundCheckRow(
                'This payout',
                '$selectedCount x PHP ${fmtPhp(amountPerScholar)} = '
                    'PHP ${fmtPhp(total)}',
                valueWeight: FontWeight.w600,
              ),
              if (budget?.programBudget != null) ...[
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: Color(0xFFEEF1F6),
                ),
                _fundCheckRow(
                  'Program budget after',
                  'PHP ${fmtPhp(budgetAfter)}',
                  valueColor: overBudget
                      ? const Color(0xFFA32117)
                      : const Color(0xFF1B2433),
                  valueWeight: FontWeight.w700,
                ),
              ],
              const Divider(
                height: 1,
                thickness: 1,
                color: Color(0xFFEEF1F6),
              ),
              _fundCheckRow(
                'Fund after',
                'PHP ${fmtPhp(fundAfter)}',
                valueColor: enoughFunds
                    ? const Color(0xFF0F7B4F)
                    : const Color(0xFFA32117),
                valueWeight: FontWeight.w700,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _fundStatusBanner(
          enoughFunds: enoughFunds,
          enoughBudget: !overBudget,
          shortfall: total > summary.available ? total - summary.available : 0,
          message: blockingMessage,
        ),
      ],
    );
  }

  Widget _fundCheckRow(
    String label,
    String value, {
    Color? valueColor,
    FontWeight valueWeight = FontWeight.w600,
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
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: valueColor ?? const Color(0xFF1B2433),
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

  Widget _fundStatusBanner({
    required bool enoughFunds,
    required double shortfall,
    bool enoughBudget = true,
    String? message,
  }) =>
      IssuePayoutFundStatusBanner(
        enoughFunds: enoughFunds,
        shortfall: shortfall,
        enoughBudget: enoughBudget,
        message: message,
      );

  Widget _loadingSkeleton() {
    Widget block(double height, {double radius = 16}) => Container(
          width: double.infinity,
          height: height,
          decoration: BoxDecoration(
            color: context.colors.surface,
            borderRadius: BorderRadius.circular(radius),
          ),
        );

    return AppSkeletonizer(
      enabled: true,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          block(206, radius: 28),
          const SizedBox(height: 20),
          block(72),
          const SizedBox(height: 16),
          block(72),
          const SizedBox(height: 10),
          block(36, radius: 18),
          const SizedBox(height: 16),
          block(72),
          const SizedBox(height: 30),
          block(18),
          const SizedBox(height: 12),
          for (var index = 0; index < 3; index++) ...[
            block(68, radius: 18),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 4),
          block(56, radius: 18),
          const SizedBox(height: 18),
          block(56, radius: 18),
          const SizedBox(height: 12),
          block(52),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedCount = _selectedScholarIds.length;
    final amountPerScholar = _selectedProgram?.allowanceAmount ?? 0;
    final total = selectedCount * amountPerScholar;
    final fundingAccountMissing =
        _fundingAccountLoaded && _fundingAccount == null;
    final budget = _selectedProgram == null
        ? null
        : _programBudgets[_selectedProgram!.name];
    final budgetRemaining = budget?.budgetRemaining;
    final overBudget = budget?.programBudget != null &&
        budgetRemaining != null &&
        total > budgetRemaining;
    final insufficientFunds =
        _fundSummary != null && total > _fundSummary!.available;
    final canIssue = !_generating &&
        _selectedProgram != null &&
        amountPerScholar > 0 &&
        _roster.isNotEmpty &&
        selectedCount > 0 &&
        !_rosterLoading &&
        _fundingAccount != null &&
        !_fundingAccountLoadFailed &&
        _fundSummary != null &&
        !overBudget &&
        !insufficientFunds;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leadingWidth: 64,
        backgroundColor: const Color(0xFFF5F7FA),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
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
          'Issue payout event',
          style: TextStyle(
            color: Color(0xFF1B2433),
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: _loading
                ? _loadingSkeleton()
                : ListView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
                    children: [
                      if (_loadError != null) ...[
                        ErrorCard(
                          message: _loadError!,
                          onRetry: _load,
                          prominent: true,
                        ),
                        const SizedBox(height: 14),
                      ],
                      _programPicker(),
                      if (fundingAccountMissing) ...[
                        const SizedBox(height: 12),
                        const InfoBanner(
                          icon: AppIcons.warning,
                          message:
                              'Link a funding account before issuing a payout.',
                          backgroundColor: Color(0xFFFDE8E6),
                          iconColor: Color(0xFFA32117),
                          textColor: Color(0xFFA32117),
                          borderRadius: 16,
                          padding: EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                        ),
                        const SizedBox(height: 10),
                        PrimaryButton(
                          label: 'Link bank account',
                          icon: AppIcons.link,
                          minHeight: 56,
                          borderRadius: 18,
                          onPressed: _openFundingAccount,
                        ),
                      ],
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          const Text(
                            'ROSTER',
                            style: TextStyle(
                              color: Color(0xFF5B6678),
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              letterSpacing: .78,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '$selectedCount of ${_roster.length} selected',
                            key: const ValueKey(
                              'program-roster-selection-count',
                            ),
                            style: const TextStyle(
                              color: Color(0xFF1E5AA8),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 4),
                          TextButton(
                            onPressed: _roster.isEmpty
                                ? null
                                : () => setState(() {
                                      if (selectedCount == _roster.length) {
                                        _selectedScholarIds.clear();
                                      } else {
                                        _selectedScholarIds
                                          ..clear()
                                          ..addAll(_roster
                                              .map((scholar) => scholar.id));
                                      }
                                    }),
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFF1E5AA8),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 6),
                              minimumSize: const Size(0, 40),
                            ),
                            child: Text(
                              selectedCount == _roster.length &&
                                      _roster.isNotEmpty
                                  ? 'Clear all'
                                  : 'Select all',
                              style: const TextStyle(
                                color: Color(0xFF1E5AA8),
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (_rosterError != null)
                        ErrorCard(
                          message: _rosterError!,
                          onRetry: () => _selectProgram(_selectedProgram),
                        )
                      else
                        AppCard(
                          radius: 22,
                          padding: const EdgeInsets.symmetric(
                            vertical: 2,
                            horizontal: 16,
                          ),
                          shadow: false,
                          backgroundColor: Colors.white,
                          borderColor: const Color(0xFFE3E8EF),
                          child: ProgramRosterChecklist(
                            roster:
                                _selectedProgram == null ? const [] : _roster,
                            selectedIds: _selectedScholarIds,
                            loading: _rosterLoading,
                            hasProgram: _selectedProgram != null,
                            amountPerScholar: amountPerScholar,
                            showSelectionCount: false,
                            onToggle: (id) => setState(() {
                              if (!_selectedScholarIds.add(id)) {
                                _selectedScholarIds.remove(id);
                              }
                            }),
                          ),
                        ),
                      if (_unassignedScholars.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _unassignedSection(),
                      ],
                      if (_fundingAccount != null && _fundSummary != null) ...[
                        const SizedBox(height: 14),
                        _fundCheckCard(
                          selectedCount: selectedCount,
                          amountPerScholar: amountPerScholar,
                          total: total,
                          summary: _fundSummary!,
                          budget: budget,
                          overBudget: overBudget,
                        ),
                      ],
                      if (_fundingAccount != null) ...[
                        const SizedBox(height: 14),
                        const SectionLabel(
                          'FUNDING ACCOUNT',
                          labelColor: Color(0xFF5B6678),
                          fontSize: 12,
                          letterSpacing: .72,
                        ),
                        const SizedBox(height: 8),
                        _fundingAccountCard(_fundingAccount!),
                      ],
                      if (insufficientFunds && _fundingAccount != null) ...[
                        const SizedBox(height: 12),
                        SecondaryButton(
                          label: 'Allocate Funds',
                          onPressed: _openFundingAccount,
                          minHeight: 52,
                          borderRadius: 18,
                        ),
                      ],
                      const SizedBox(height: 14),
                      AppCard(
                        radius: 22,
                        padding: const EdgeInsets.all(16),
                        shadow: false,
                        backgroundColor: Colors.white,
                        borderColor: const Color(0xFFE3E8EF),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SectionLabel(
                              'PAYOUT DETAILS',
                              labelColor: Color(0xFF5B6678),
                              fontSize: 12,
                              letterSpacing: .72,
                            ),
                            const SizedBox(height: 12),
                            _label('Batch title'),
                            AppTextField(
                              controller: _batchTitle,
                              style: TextStyle(
                                color: context.colors.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                              decoration: _fieldDecoration(context),
                            ),
                            const SizedBox(height: 14),
                            _label('Academic period (optional)'),
                            AppTextField(
                              controller: _academicPeriod,
                              hintText: '1st Semester AY 2026-2027',
                              style: TextStyle(
                                color: context.colors.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                              decoration: _fieldDecoration(
                                context,
                                hintText: '1st Semester AY 2026-2027',
                              ),
                            ),
                            const SizedBox(height: 10),
                            _periodChips(),
                            const SizedBox(height: 14),
                            _label('Distribution date (required)'),
                            AppTextField(
                              controller: _distributionDate,
                              readOnly: true,
                              onTap: _pickDistributionDate,
                              style: TextStyle(
                                color: context.colors.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                              decoration: _fieldDecoration(
                                context,
                                hintText: 'Select a date',
                                focused: _distributionDate.text.isNotEmpty,
                                suffixIcon: const Icon(
                                  AppIcons.calendar,
                                  size: 19,
                                  color: Color(0xFF5B6678),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'This date is saved with the payout event. Its '
                              'event QR can be scanned immediately.',
                              style: TextStyle(
                                color: context.colors.textBody,
                                fontSize: 12,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Issuing reserves the program allowance for each '
                        'selected scholar. Receipt is confirmed when a '
                        'scholar scans the event QR.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: context.colors.textBody,
                          fontSize: 11.5,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
          ),
          if (!_loading)
            Positioned(
              left: 20,
              right: 20,
              bottom: 28 + MediaQuery.paddingOf(context).bottom,
              child: ProgramPayoutIssueAction(
                canIssue: canIssue,
                overBudget: overBudget,
                insufficientFunds: insufficientFunds,
                loading: _busy,
                onPressed: _generate,
                showWarning: false,
              ),
            ),
        ],
      ),
    );
  }

  Widget _programPicker() {
    return ProgramPayoutPicker(
      programs: _programs,
      selectedProgram: _selectedProgram,
      allowanceAmount: _selectedProgram?.allowanceAmount,
      budget: _selectedProgram == null
          ? null
          : _programBudgets[_selectedProgram!.name],
      onChanged: _generating ? null : _selectProgram,
    );
  }

  Widget _unassignedSection() {
    final colors = context.colors;
    return AppCard(
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextButton(
            onPressed: () => setState(() => _showUnassigned = !_showUnassigned),
            style: TextButton.styleFrom(
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(vertical: 8),
            ),
            child: Text(
              'Scholars without a matching program · '
              '${_unassignedScholars.length}',
              style: TextStyle(
                color: colors.brand,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (_showUnassigned)
            ..._unassignedScholars.map(
              (scholar) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  scholar.fullName,
                  style: TextStyle(
                    color: colors.textBody,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(t,
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: context.colors.textLabel)),
      );
}

class ProgramPayoutConfirmationView extends StatefulWidget {
  final String programName;
  final int selectedCount;
  final double amountPerScholar;
  final double total;
  final double? programBudgetLeft;
  final double? fundAfter;
  final VoidCallback onBack;
  final Future<bool> Function() onConfirm;

  const ProgramPayoutConfirmationView({
    super.key,
    required this.programName,
    required this.selectedCount,
    required this.amountPerScholar,
    required this.total,
    required this.programBudgetLeft,
    required this.fundAfter,
    required this.onBack,
    required this.onConfirm,
  });

  @override
  State<ProgramPayoutConfirmationView> createState() =>
      _ProgramPayoutConfirmationViewState();
}

class _ProgramPayoutConfirmationViewState
    extends State<ProgramPayoutConfirmationView> {
  bool _loading = false;

  Future<void> _confirm() async {
    if (_loading) return;
    setState(() => _loading = true);
    final confirmed = await widget.onConfirm();
    if (!mounted) return;
    Navigator.of(context).pop(confirmed);
  }

  Widget _detailRow(String label, String value, {bool last = false}) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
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
              const SizedBox(width: 16),
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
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
        ),
        if (!last)
          const Divider(
            height: 1,
            thickness: 1,
            color: Color(0xFFEEF1F6),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<bool>(
      canPop: !_loading,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F7FA),
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leadingWidth: 64,
          backgroundColor: const Color(0xFFF5F7FA),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          leading: Padding(
            padding: const EdgeInsets.only(left: 20),
            child: Material(
              color: Colors.white,
              shape: const CircleBorder(
                side: BorderSide(color: Color(0xFFE3E8EF)),
              ),
              child: IconButton(
                onPressed: _loading ? null : widget.onBack,
                tooltip: 'Back',
                constraints:
                    const BoxConstraints.tightFor(width: 44, height: 44),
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
            'Confirm payout',
            style: TextStyle(
              color: Color(0xFF1B2433),
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          actions: const [SizedBox(width: 44)],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          children: [
            AppCard(
              radius: 28,
              padding: const EdgeInsets.all(22),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFEFC45F), Color(0xFFDDA33B)],
              ),
              borderColor: Colors.transparent,
              child: Column(
                children: [
                  const Text(
                    'TOTAL TO RESERVE',
                    style: TextStyle(
                      color: Color(0xFF2B1D00),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.96,
                    ),
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        const Text(
                          'PHP',
                          style: TextStyle(
                            color: Color(0xFF2B1D00),
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          fmtPhp(widget.total),
                          style: const TextStyle(
                            color: Color(0xFF2B1D00),
                            fontSize: 38,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.38,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${widget.selectedCount} '
                    '${widget.selectedCount == 1 ? 'scholar' : 'scholars'} '
                    'x PHP ${fmtPhp(widget.amountPerScholar)}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF2B1D00),
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            AppCard(
              radius: 22,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              backgroundColor: Colors.white,
              borderColor: const Color(0xFFE3E8EF),
              child: Column(
                children: [
                  _detailRow(
                    'Program',
                    widget.programName,
                    last: widget.programBudgetLeft == null &&
                        widget.fundAfter == null,
                  ),
                  if (widget.programBudgetLeft != null)
                    _detailRow(
                      'Program budget left',
                      'PHP ${fmtPhp(widget.programBudgetLeft!)}',
                      last: widget.fundAfter == null,
                    ),
                  if (widget.fundAfter != null)
                    _detailRow(
                      'Bank fund after',
                      'PHP ${fmtPhp(widget.fundAfter!)}',
                      last: true,
                    ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 14, 4, 0),
              child: Text(
                'One QR will be created for this payout. Scholars on the list '
                'scan it at the office.',
                style: TextStyle(
                  color: Color(0xFF4A5568),
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PrimaryButton(
                  label: 'Confirm and create QR',
                  onPressed: _loading ? null : _confirm,
                  loading: _loading,
                  backgroundColor: const Color(0xFF1E5AA8),
                  foregroundColor: Colors.white,
                  minHeight: 56,
                  borderRadius: 18,
                  fontSize: 16,
                ),
                const SizedBox(height: 10),
                SecondaryButton(
                  label: 'Back to edit',
                  onPressed: _loading ? null : widget.onBack,
                  foregroundColor: const Color(0xFF1E5AA8),
                  borderColor: const Color(0xFFC9D3E3),
                  minHeight: 52,
                  borderRadius: 18,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ProgramPayoutPicker extends StatelessWidget {
  final List<ScholarshipCatalogItem> programs;
  final ScholarshipCatalogItem? selectedProgram;
  final double? allowanceAmount;
  final ScholarshipProgramBudget? budget;
  final ValueChanged<ScholarshipCatalogItem?>? onChanged;

  const ProgramPayoutPicker({
    super.key,
    required this.programs,
    required this.selectedProgram,
    this.allowanceAmount,
    this.budget,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final allowanceSet = allowanceAmount != null && allowanceAmount! > 0;
    final budgetSet =
        budget?.programBudget != null && budget?.budgetRemaining != null;
    return AppCard(
      radius: 22,
      shadow: false,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
      backgroundColor: Colors.white,
      borderColor: const Color(0xFFE3E8EF),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'PROGRAM',
            style: TextStyle(
              color: Color(0xFF5B6678),
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: .96,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 52,
            child: DropdownButtonFormField<ScholarshipCatalogItem>(
              key: const ValueKey('program-payout-picker'),
              initialValue: selectedProgram,
              isExpanded: true,
              icon: const Icon(
                AppIcons.chevronDown,
                color: Color(0xFF1E5AA8),
                size: 20,
              ),
              style: const TextStyle(
                color: Color(0xFF1B2433),
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                hintText: 'Choose a program',
                hintStyle: const TextStyle(
                  color: Color(0xFF5B6678),
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
                filled: true,
                fillColor: Colors.white,
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(
                    color: Color(0xFF1E5AA8),
                    width: 1.5,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(
                    color: Color(0xFF1E5AA8),
                    width: 1.5,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(
                    color: Color(0xFF1E5AA8),
                    width: 1.5,
                  ),
                ),
              ),
              items: programs
                  .map(
                    (program) => DropdownMenuItem(
                      value: program,
                      child: Text(
                        program.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: onChanged,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _moneyTile(
                label: 'PER SCHOLAR',
                value: allowanceSet
                    ? 'PHP ${fmtPhp(allowanceAmount!)}'
                    : 'Not set',
                background: allowanceSet
                    ? const Color(0xFFFFF3D6)
                    : const Color(0xFFEEF1F6),
                labelColor: allowanceSet
                    ? const Color(0xFF7A4E00)
                    : const Color(0xFF5B6678),
                valueColor: allowanceSet
                    ? const Color(0xFF2B1D00)
                    : const Color(0xFF4A5568),
              ),
              const SizedBox(width: 10),
              _moneyTile(
                label: budgetSet ? 'BUDGET LEFT' : 'BUDGET',
                value: budgetSet
                    ? 'PHP ${fmtPhp(budget!.budgetRemaining!)}'
                    : 'No budget',
                background: budgetSet
                    ? const Color(0xFFE8F0FB)
                    : const Color(0xFFEEF1F6),
                labelColor: budgetSet
                    ? const Color(0xFF174A8C)
                    : const Color(0xFF5B6678),
                valueColor: budgetSet
                    ? const Color(0xFF123F86)
                    : const Color(0xFF4A5568),
              ),
            ],
          ),
        ],
      ),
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
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: labelColor,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: .66,
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  color: valueColor,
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
}

class ProgramRosterChecklist extends StatelessWidget {
  final List<ProgramRosterScholar> roster;
  final Set<String> selectedIds;
  final bool loading;
  final bool hasProgram;
  final double? amountPerScholar;
  final bool showSelectionCount;
  final ValueChanged<String> onToggle;

  const ProgramRosterChecklist({
    super.key,
    required this.roster,
    required this.selectedIds,
    required this.loading,
    required this.hasProgram,
    this.amountPerScholar,
    this.showSelectionCount = true,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final selectedCount =
        roster.where((scholar) => selectedIds.contains(scholar.id)).length;
    if (loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: CircularProgressIndicator(),
        ),
      );
    }
    if (roster.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
        child: Column(
          children: [
            Text(
              hasProgram
                  ? 'No verified scholars in this program'
                  : 'Choose a program',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF1B2433),
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              hasProgram
                  ? 'There are no recipients available for this program.'
                  : 'Select a program to load its verified roster.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF5B6678),
                fontSize: 14,
              ),
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showSelectionCount) ...[
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '$selectedCount of ${roster.length} selected',
              key: const ValueKey('program-roster-selection-count'),
              style: const TextStyle(
                color: Color(0xFF1E5AA8),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        for (var index = 0; index < roster.length; index++) ...[
          InkWell(
            onTap: () => onToggle(roster[index].id),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    Semantics(
                      checked: selectedIds.contains(roster[index].id),
                      label: roster[index].fullName,
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: selectedIds.contains(roster[index].id)
                              ? const Color(0xFF1E5AA8)
                              : Colors.white,
                          border: selectedIds.contains(roster[index].id)
                              ? null
                              : Border.all(color: const Color(0xFFD5DCE7)),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        alignment: Alignment.center,
                        child: selectedIds.contains(roster[index].id)
                            ? const Icon(
                                AppIcons.check,
                                size: 16,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        roster[index].fullName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF1B2433),
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          amountPerScholar != null && amountPerScholar! > 0
                              ? 'PHP ${fmtPhp(amountPerScholar!)}'
                              : 'Not set',
                          maxLines: 1,
                          softWrap: false,
                          style: const TextStyle(
                            color: Color(0xFF5B6678),
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (index < roster.length - 1)
            const Divider(
              height: 1,
              thickness: 1,
              color: Color(0xFFEEF1F6),
            ),
        ],
      ],
    );
  }
}

class ProgramPayoutIssueAction extends StatelessWidget {
  final bool canIssue;
  final bool overBudget;
  final bool insufficientFunds;
  final bool loading;
  final bool showWarning;
  final VoidCallback onPressed;

  const ProgramPayoutIssueAction({
    super.key,
    required this.canIssue,
    required this.overBudget,
    required this.insufficientFunds,
    required this.loading,
    this.showWarning = true,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final warning = overBudget
        ? "This payout is over the program's remaining budget."
        : insufficientFunds
            ? 'Not enough bank funds are available for this payout.'
            : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showWarning && warning != null) ...[
          InfoBanner(
            icon: AppIcons.warning,
            message: warning,
            backgroundColor: colors.dangerBg,
            iconColor: colors.dangerText,
            textColor: colors.dangerText,
            borderRadius: 18,
            padding: const EdgeInsets.all(14),
          ),
          const SizedBox(height: 18),
        ],
        PrimaryButton(
          key: const ValueKey('issue-program-payout'),
          label: 'Issue payout and show QR',
          onPressed: canIssue ? onPressed : null,
          loading: loading,
          loadingLabel: 'Issuing payout',
          minHeight: 56,
          borderRadius: 18,
          fontSize: 16,
          backgroundColor: const Color(0xFF1E5AA8),
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFF9DB8DD),
          disabledForegroundColor: Colors.white,
          shadow: false,
        ),
      ],
    );
  }
}

class IssuePayoutFundStatusBanner extends StatelessWidget {
  final bool enoughFunds;
  final double shortfall;
  final bool enoughBudget;
  final String? message;

  const IssuePayoutFundStatusBanner({
    super.key,
    required this.enoughFunds,
    required this.shortfall,
    this.enoughBudget = true,
    this.message,
  });

  @override
  Widget build(BuildContext context) {
    final okay = enoughFunds && enoughBudget && message == null;
    final statusMessage = message ??
        (okay
            ? 'Enough budget and funds for this payout.'
            : !enoughBudget
                ? "This payout is over the program's remaining budget."
                : 'Not enough funds. Allocate at least PHP '
                    '${fmtPhp(shortfall)} to continue.');
    return InfoBanner(
      icon: okay ? AppIcons.check : AppIcons.warning,
      message: statusMessage,
      maxLines: 2,
      backgroundColor: okay ? const Color(0xFFE3F6EC) : const Color(0xFFFDE8E6),
      iconColor: okay ? const Color(0xFF0F6B45) : const Color(0xFFA32117),
      textColor: okay ? const Color(0xFF0F6B45) : const Color(0xFFA32117),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderRadius: 16,
      fontSize: 14,
      textWeight: FontWeight.w600,
      textHeight: 1.4,
      overflow: TextOverflow.clip,
    );
  }
}

/// Legacy QR display retained for existing external references.
class LegacyPayoutQrSheetScreen extends StatelessWidget {
  final List<AllowanceClaim> claims;
  final double amount;
  final DateTime distributionDate;
  const LegacyPayoutQrSheetScreen({
    super.key,
    required this.claims,
    required this.amount,
    required this.distributionDate,
  });

  Widget _claimCard(BuildContext context, AllowanceClaim claim) {
    final colors = context.colors;
    return AppCard(
      padding: const EdgeInsets.all(16),
      radius: 22,
      shadow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      claim.scholarName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      claim.batchTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textBody,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    'PHP ${fmtPhp(claim.amount)}',
                    maxLines: 1,
                    style: TextStyle(
                      color: colors.brand,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 214),
              child: AspectRatio(
                aspectRatio: 1,
                child: AppCard(
                  padding: EdgeInsets.zero,
                  radius: 22,
                  backgroundColor: colors.qrFrame,
                  borderColor: colors.border,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: ClaimQrPanel(claim: claim, size: 190),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Single use • the scholar scans this in their app to confirm receipt',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.textBody,
              fontSize: 11.5,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final qrCodeLabel = claims.length == 1 ? 'QR code' : 'QR codes';
    final successMessage = '${claims.length} $qrCodeLabel generated for PHP '
        '${fmtPhp(amount)} each. Distribution date: '
        '${DateFormat('MMM d, yyyy').format(distributionDate)}. '
        'Show a scholar their code. It can only be scanned once.';

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        leadingWidth: 70,
        leading: Padding(
          padding: const EdgeInsets.only(left: 26),
          child: IconButton(
            onPressed: () => Navigator.maybePop(context),
            style: IconButton.styleFrom(
              fixedSize: const Size(42, 42),
              padding: EdgeInsets.zero,
              backgroundColor: colors.surface,
              foregroundColor: colors.textPrimary,
              shape: const CircleBorder(),
              side: BorderSide(color: colors.borderSoft),
            ),
            icon: const Icon(AppIcons.back, size: 20),
          ),
        ),
        title: Text(
          'Payout QR codes',
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        centerTitle: true,
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          InfoBanner(
            icon: AppIcons.check,
            message: successMessage,
            maxLines: 6,
            backgroundColor: colors.successBg,
            iconColor: colors.onHeader,
            textColor: colors.successText,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            borderRadius: 20,
            fontSize: 12.5,
            textHeight: 1.5,
            leading: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: colors.success,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                AppIcons.check,
                color: colors.onHeader,
                size: 19,
              ),
            ),
          ),
          const SizedBox(height: 16),
          ...claims.map(
            (claim) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _claimCard(context, claim),
            ),
          ),
        ],
      ),
    );
  }
}
