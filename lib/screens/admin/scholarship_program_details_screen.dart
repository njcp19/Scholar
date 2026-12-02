import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/scholarship_catalog_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/scholarship_formatters.dart';
import '../../widgets/app_icons.dart';
import '../../widgets/widgets.dart';

class ScholarshipProgramDetailsScreen extends StatefulWidget {
  final ScholarshipCatalogItem program;
  final ScholarshipCatalogService? catalogService;

  const ScholarshipProgramDetailsScreen({
    super.key,
    required this.program,
    this.catalogService,
  });

  @override
  State<ScholarshipProgramDetailsScreen> createState() =>
      _ScholarshipProgramDetailsScreenState();
}

class _ScholarshipProgramDetailsScreenState
    extends State<ScholarshipProgramDetailsScreen> {
  late final ScholarshipCatalogService _catalogService =
      widget.catalogService ?? ScholarshipCatalogService();
  late final TextEditingController _description =
      TextEditingController(text: widget.program.description ?? '');
  late final TextEditingController _allowance = TextEditingController(
    text: widget.program.allowanceAmount?.toStringAsFixed(2) ?? '',
  );
  final TextEditingController _programBudget = TextEditingController();
  late final TextEditingController _slots = TextEditingController(
    text: widget.program.slots?.toString() ?? '',
  );
  late String? _payoutFrequency = widget.program.payoutFrequency;
  late int? _supportFromYear = widget.program.supportFromYear;
  late int? _supportToYear = widget.program.supportToYear;
  bool _saving = false;
  double _budgetUsed = 0;
  double? _budgetRemaining;
  String? _supportError;
  String? _allowanceError;
  String? _programBudgetError;
  String? _slotsError;

  @override
  void initState() {
    super.initState();
    _loadProgramBudget();
  }

  @override
  void dispose() {
    _description.dispose();
    _allowance.dispose();
    _programBudget.dispose();
    _slots.dispose();
    super.dispose();
  }

  Future<void> _loadProgramBudget() async {
    try {
      final budgets = await _catalogService.getProgramBudgets();
      final budget = budgets.where(
        (item) => item.programName == widget.program.name,
      );
      if (budget.isEmpty || !mounted) return;
      final item = budget.first;
      setState(() {
        _programBudget.text = item.programBudget?.toStringAsFixed(2) ?? '';
        _budgetUsed = item.budgetUsed;
        _budgetRemaining = item.budgetRemaining;
      });
    } catch (error) {
      if (mounted) {
        showAppSnackBar(
          context,
          error is ScholarshipCatalogException
              ? error.message
              : 'Could not load program budget.',
          type: AppSnackBarType.error,
        );
      }
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final allowanceText = _allowance.text.trim().replaceAll(',', '');
    final allowanceAmount =
        allowanceText.isEmpty ? null : double.tryParse(allowanceText);
    final budgetText = _programBudget.text.trim().replaceAll(',', '');
    final programBudget =
        budgetText.isEmpty ? null : double.tryParse(budgetText);
    final slotsText = _slots.text.trim();
    final slots = slotsText.isEmpty ? null : int.tryParse(slotsText);
    final supportError = _supportFromYear != null &&
            _supportToYear != null &&
            _supportToYear! < _supportFromYear!
        ? 'End year cannot be before start year.'
        : null;
    final allowanceError = allowanceText.isNotEmpty && allowanceAmount == null
        ? 'Enter a valid allowance amount.'
        : null;
    final programBudgetError =
        budgetText.isNotEmpty && (programBudget == null || programBudget < 0)
            ? 'Enter a valid budget greater than or equal to zero.'
            : null;
    final slotsError = slotsText.isNotEmpty && (slots == null || slots < 0)
        ? 'Enter a whole number of slots greater than or equal to zero.'
        : null;
    setState(() {
      _supportError = supportError;
      _allowanceError = allowanceError;
      _programBudgetError = programBudgetError;
      _slotsError = slotsError;
    });
    final error =
        supportError ?? allowanceError ?? programBudgetError ?? slotsError;
    if (error != null) return;

    setState(() => _saving = true);
    try {
      await _catalogService.setProgramBudget(
        program: widget.program.name,
        budget: programBudget,
      );
      await _catalogService.setDetails(
        id: widget.program.id,
        description:
            _description.text.trim().isEmpty ? null : _description.text.trim(),
        allowanceAmount: allowanceAmount,
        payoutFrequency: _payoutFrequency,
        supportFromYear: _supportFromYear,
        supportToYear: _supportToYear,
        slots: slots,
      );
      if (!mounted) return;
      showAppSnackBar(context, 'Program details saved.');
      Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        showAppSnackBar(
          context,
          error is ScholarshipCatalogException
              ? error.message
              : 'Could not save program details. Please try again.',
          type: AppSnackBarType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return PopScope(
      canPop: !_saving,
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
                onPressed: _saving ? null : () => Navigator.maybePop(context),
                tooltip: 'Back',
                constraints:
                    const BoxConstraints.tightFor(width: 44, height: 44),
                padding: EdgeInsets.zero,
                icon: const Icon(
                  AppIcons.back,
                  size: 20,
                  color: Color(0xFF1B2433),
                ),
              ),
            ),
          ),
          title: const Text(
            'Program details',
            style: TextStyle(
              color: Color(0xFF1B2433),
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          actions: const [SizedBox(width: 44)],
        ),
        body: Column(
          children: [
            Expanded(
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 100),
                children: [
                  Text(
                    widget.program.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF1B2433),
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppCard(
                    radius: 22,
                    shadow: false,
                    padding: const EdgeInsets.all(16),
                    backgroundColor: Colors.white,
                    borderColor: const Color(0xFFE3E8EF),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _fieldLabel('DESCRIPTION', const Color(0xFF5B6678)),
                        TextField(
                          key: const ValueKey('program-description'),
                          controller: _description,
                          enabled: !_saving,
                          maxLength: 600,
                          maxLengthEnforcement: MaxLengthEnforcement.enforced,
                          minLines: 3,
                          maxLines: 3,
                          scrollPadding: const EdgeInsets.only(bottom: 120),
                          onTapOutside: (_) => FocusScope.of(context).unfocus(),
                          textCapitalization: TextCapitalization.sentences,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 14,
                            height: 1.4,
                          ),
                          decoration: _fieldDecoration(
                            context,
                            hintText: 'Describe who this scholarship is for',
                            alignLabelWithHint: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            counterText: '',
                            counterStyle: const TextStyle(
                              color: Color(0xFF5B6678),
                              fontSize: 11,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _fieldLabel(
                                    'ALLOWANCE (PHP)',
                                    const Color(0xFF5B6678),
                                  ),
                                  TextField(
                                    key: const ValueKey('program-allowance'),
                                    controller: _allowance,
                                    enabled: !_saving,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    scrollPadding:
                                        const EdgeInsets.only(bottom: 120),
                                    onTapOutside: (_) =>
                                        FocusScope.of(context).unfocus(),
                                    style: TextStyle(
                                      color: colors.textPrimary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    decoration: _fieldDecoration(
                                      context,
                                      hintText: 'Not set yet',
                                      errorText: _allowanceError,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _fieldLabel(
                                          'PAID',
                                          const Color(0xFF5B6678),
                                        ),
                                      ),
                                      TextButton(
                                        key: const ValueKey(
                                          'program-frequency-clear',
                                        ),
                                        onPressed: _saving
                                            ? null
                                            : () => setState(
                                                  () => _payoutFrequency = null,
                                                ),
                                        style: TextButton.styleFrom(
                                          foregroundColor:
                                              const Color(0xFF1E5AA8),
                                          minimumSize: const Size(0, 32),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                          ),
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                        child: const Text('Clear'),
                                      ),
                                    ],
                                  ),
                                  _frequencyField(context),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _fieldLabel(
                                    'SUPPORT FROM',
                                    const Color(0xFF5B6678),
                                  ),
                                  _yearDropdown(
                                    key: const ValueKey(
                                      'program-support-from',
                                    ),
                                    value: _supportFromYear,
                                    onChanged: _saving
                                        ? null
                                        : (value) => setState(() {
                                              _supportFromYear = value;
                                              _supportError = null;
                                            }),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _fieldLabel(
                                    'SUPPORT TO',
                                    const Color(0xFF5B6678),
                                  ),
                                  _yearDropdown(
                                    key: const ValueKey('program-support-to'),
                                    value: _supportToYear,
                                    errorText: _supportError,
                                    onChanged: _saving
                                        ? null
                                        : (value) => setState(() {
                                              _supportToYear = value;
                                              _supportError = null;
                                            }),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _fieldLabel(
                                    'SLOTS',
                                    const Color(0xFF5B6678),
                                  ),
                                  TextField(
                                    key: const ValueKey('program-slots'),
                                    controller: _slots,
                                    enabled: !_saving,
                                    keyboardType: TextInputType.number,
                                    scrollPadding:
                                        const EdgeInsets.only(bottom: 120),
                                    onTapOutside: (_) =>
                                        FocusScope.of(context).unfocus(),
                                    style: TextStyle(
                                      color: colors.textPrimary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    decoration: _fieldDecoration(
                                      context,
                                      hintText: 'No limit',
                                      errorText: _slotsError,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _fieldLabel(
                                    'PROGRAM BUDGET (PHP)',
                                    const Color(0xFF5B6678),
                                  ),
                                  TextField(
                                    key: const ValueKey('program-budget'),
                                    controller: _programBudget,
                                    enabled: !_saving,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    scrollPadding:
                                        const EdgeInsets.only(bottom: 120),
                                    onTapOutside: (_) =>
                                        FocusScope.of(context).unfocus(),
                                    style: TextStyle(
                                      color: colors.textPrimary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    decoration: _fieldDecoration(
                                      context,
                                      hintText: 'No budget set',
                                      errorText: _programBudgetError,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    'Leave empty for no limit.',
                                    style: TextStyle(
                                      color: Color(0xFF5B6678),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (_supportError != null ||
                            _allowanceError != null ||
                            _slotsError != null)
                          const SizedBox(height: 4),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _budgetUseCard(context),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                child: PrimaryButton(
                  label: 'Save changes',
                  onPressed: _saving ? null : _save,
                  loading: _saving,
                  backgroundColor: const Color(0xFF1E5AA8),
                  foregroundColor: Colors.white,
                  minHeight: 56,
                  borderRadius: 18,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _frequencyField(BuildContext context) {
    return Container(
      key: const ValueKey('program-frequency'),
      height: 56,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD5DCE7)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _frequencyOption(
              context,
              label: 'Monthly',
              value: 'monthly',
            ),
          ),
          Expanded(
            child: _frequencyOption(
              context,
              label: 'Semester',
              value: 'semester',
            ),
          ),
        ],
      ),
    );
  }

  Widget _budgetUseCard(BuildContext context) {
    final hasBudget = _budgetRemaining != null;
    final totalBudget = hasBudget ? _budgetUsed + _budgetRemaining! : null;
    final progress = totalBudget == null || totalBudget == 0
        ? 0.0
        : (_budgetUsed / totalBudget).clamp(0, 1).toDouble();
    return AppCard(
      radius: 22,
      shadow: false,
      padding: const EdgeInsets.all(16),
      backgroundColor: Colors.white,
      borderColor: const Color(0xFFE3E8EF),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'BUDGET USE',
            style: TextStyle(
              color: Color(0xFF5B6678),
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: .96,
            ),
          ),
          if (hasBudget) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                backgroundColor: const Color(0xFFE3E8EF),
                valueColor: const AlwaysStoppedAnimation<Color>(
                  Color(0xFF1E5AA8),
                ),
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            const Text(
              'No budget set',
              style: TextStyle(
                color: Color(0xFF5B6678),
                fontSize: 13,
              ),
            ),
          ],
          const SizedBox(height: 8),
          _budgetUseRow('Used', 'PHP ${fmtPhp(_budgetUsed)}'),
          _budgetUseRow(
            'Remaining',
            hasBudget ? 'PHP ${fmtPhp(_budgetRemaining!)}' : 'No budget set',
          ),
          _budgetUseRow(
            'Slots taken',
            widget.program.slots == null
                ? '${widget.program.slotsTaken}'
                : '${widget.program.slotsTaken} of ${widget.program.slots}',
          ),
        ],
      ),
    );
  }

  Widget _budgetUseRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF5B6678),
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: Color(0xFF1B2433),
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );

  Widget _fieldLabel(String text, Color color) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      );

  Widget _frequencyOption(
    BuildContext context, {
    required String label,
    required String value,
  }) {
    final colors = context.colors;
    final selected = _payoutFrequency == value;
    return Material(
      color: selected ? colors.brand : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: ValueKey('program-frequency-$value'),
        borderRadius: BorderRadius.circular(12),
        onTap: _saving ? null : () => setState(() => _payoutFrequency = value),
        child: SizedBox(
          height: double.infinity,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  color: selected ? colors.onHeader : colors.textBody,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration(
    BuildContext context, {
    required String hintText,
    String? errorText,
    bool alignLabelWithHint = false,
    EdgeInsetsGeometry? contentPadding,
    String? counterText,
    TextStyle? counterStyle,
    Widget? prefixIcon,
    BoxConstraints? prefixIconConstraints,
  }) {
    final colors = context.colors;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: colors.border),
    );
    final focusedBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: colors.brand, width: 2),
    );
    return InputDecoration(
      hintText: hintText,
      hintStyle: TextStyle(color: colors.hintContrast),
      errorText: errorText,
      alignLabelWithHint: alignLabelWithHint,
      prefixIcon: prefixIcon,
      prefixIconConstraints: prefixIconConstraints,
      counterText: counterText,
      isDense: true,
      filled: true,
      fillColor: colors.surface,
      contentPadding: contentPadding ??
          const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      counterStyle: counterStyle,
      border: border,
      enabledBorder: border,
      focusedBorder: focusedBorder,
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: colors.danger),
      ),
      focusedErrorBorder: focusedBorder,
    );
  }

  Widget _yearDropdown({
    required Key key,
    required int? value,
    required ValueChanged<int?>? onChanged,
    String? errorText,
  }) {
    return DropdownButtonFormField<int>(
      key: key,
      initialValue: value ?? 0,
      isExpanded: true,
      decoration: _fieldDecoration(
        context,
        hintText: 'Not set yet',
        errorText: errorText,
      ),
      items: [
        const DropdownMenuItem(
          value: 0,
          child: Text('Not set yet'),
        ),
        for (var year = 1; year <= 6; year++)
          DropdownMenuItem(
            value: year,
            child: Text('${ordinalNumber(year)} year'),
          ),
      ],
      onChanged: onChanged == null
          ? null
          : (selectedYear) => onChanged(
              selectedYear == null || selectedYear == 0 ? null : selectedYear),
    );
  }
}
