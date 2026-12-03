import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'scholarship_program_details_screen.dart';
import '../../services/scholarship_catalog_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/scholarship_formatters.dart';
import '../../widgets/app_icons.dart';
import '../../widgets/widgets.dart';

class ScholarshipProgramsScreen extends StatefulWidget {
  final ScholarshipCatalogService? catalogService;

  const ScholarshipProgramsScreen({
    super.key,
    this.catalogService,
  });

  @override
  State<ScholarshipProgramsScreen> createState() =>
      _ScholarshipProgramsScreenState();
}

class _ScholarshipProgramsScreenState extends State<ScholarshipProgramsScreen> {
  late final ScholarshipCatalogService _catalogService =
      widget.catalogService ?? ScholarshipCatalogService();

  List<ScholarshipCatalogItem> _programs = [];
  Map<String, ScholarshipProgramBudget> _programBudgets = {};
  final Set<int> _savingIds = {};
  bool _loading = true;
  bool _hasLoaded = false;
  String? _loadError;

  static const _genericError = 'Something went wrong. Please try again.';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait<dynamic>([
        _catalogService.list(includeInactive: true),
        _catalogService.getProgramBudgets(),
      ]);
      if (!mounted) return;
      setState(() {
        _programs = results[0] as List<ScholarshipCatalogItem>;
        _programBudgets = {
          for (final budget in results[1] as List<ScholarshipProgramBudget>)
            budget.programName: budget,
        };
        _loadError = null;
        _loading = false;
        _hasLoaded = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadError = _genericError;
        _loading = false;
        _hasLoaded = true;
      });
      showMsg(context, _genericError, error: true);
    }
  }

  String _friendlyError(Object error) {
    final message = error is PostgrestException ? error.message : '';
    if (message.contains('NAME_ALREADY_EXISTS')) {
      return 'That scholarship is already on the list.';
    }
    if (message.contains('INVALID_NAME')) {
      return 'Enter a name between 2 and 80 characters.';
    }
    if (message.contains('ADMIN_ONLY')) {
      return 'Only an administrator can change this list.';
    }
    if (message.contains('NOT_FOUND')) {
      return 'That scholarship no longer exists.';
    }
    return _genericError;
  }

  Future<String?> _saveProgram(int? id, String name) async {
    try {
      if (id == null) {
        await _catalogService.add(name: name);
      } else {
        await _catalogService.rename(id: id, name: name);
      }
      return null;
    } catch (error) {
      return _friendlyError(error);
    }
  }

  Future<void> _showEditor({ScholarshipCatalogItem? program}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ScholarshipProgramEditorSheet(
        initialName: program?.name,
        onSave: (name) => _saveProgram(program?.id, name),
      ),
    );
    if (saved == true && mounted) await _load();
  }

  Future<void> _openDetails(ScholarshipCatalogItem program) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ScholarshipProgramDetailsScreen(
          program: program,
          catalogService: _catalogService,
        ),
      ),
    );
    if (saved == true && mounted) await _load();
  }

  Future<void> _setProgramActive(
    ScholarshipCatalogItem program,
    bool active,
  ) async {
    if (!_savingIds.add(program.id)) return;
    setState(() {});
    try {
      await _catalogService.setActive(id: program.id, active: active);
      await _load();
    } catch (error) {
      if (mounted) showMsg(context, _friendlyError(error), error: true);
    } finally {
      if (mounted) {
        setState(() => _savingIds.remove(program.id));
      }
    }
  }

  Widget _programCard(ScholarshipCatalogItem program) {
    final saving = _savingIds.contains(program.id);
    final budget = _programBudgets[program.name];
    final hasBudget = budget?.programBudget != null;
    final allowance = program.allowanceAmount;
    final frequency = switch (program.payoutFrequency) {
      'monthly' => ' / month',
      'semester' => ' / semester',
      _ => '',
    };
    final slotParts = <String>[];
    if (program.slots != null) {
      slotParts.add('${program.slotsTaken} of ${program.slots} slots');
    }
    if (program.supportFromYear != null && program.supportToYear != null) {
      slotParts.add(
        '${ordinalNumber(program.supportFromYear!)} to '
        '${ordinalNumber(program.supportToYear!)} year',
      );
    }

    return AppCard(
      radius: 22,
      shadow: false,
      padding: const EdgeInsets.all(16),
      backgroundColor: context.colors.surface,
      borderColor: context.colors.border,
      onTap: () => _openDetails(program),
      child: Opacity(
        opacity: program.isActive ? 1 : .9,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    program.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.colors.tabTitleText,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                StatusChip(
                  program.isActive ? 'Active' : 'Inactive',
                  color: program.isActive
                      ? context.colors.successText
                      : context.colors.textBody,
                  bg: program.isActive
                      ? context.colors.receiptSuccessBg
                      : context.colors.borderSoft,
                  borderRadius: 99,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  fontSize: 12,
                  letterSpacing: 0,
                ),
              ],
            ),
            if (program.isActive) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _moneyTile(
                      label: 'ALLOWANCE',
                      value: allowance == null
                          ? 'Not set'
                          : 'PHP ${fmtPhp(allowance)}$frequency',
                      background: context.colors.goldTint,
                      labelColor: context.colors.warningText,
                      valueColor: context.colors.goldTintText,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _moneyTile(
                      label: hasBudget ? 'BUDGET LEFT' : 'BUDGET',
                      value: !hasBudget
                          ? 'No budget'
                          : budget!.budgetRemaining == null
                              ? 'Unavailable'
                              : 'PHP ${fmtPhp(budget.budgetRemaining!)}',
                      background: hasBudget
                          ? context.colors.receiptBrandBg
                          : context.colors.borderSoft,
                      labelColor: hasBudget
                          ? context.colors.brandTintText
                          : context.colors.navInactive,
                      valueColor: hasBudget
                          ? context.colors.brandTintText
                          : context.colors.textBody,
                    ),
                  ),
                ],
              ),
              if (slotParts.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  slotParts.join(' - '),
                  style: TextStyle(
                    color: context.colors.navInactive,
                    fontSize: 12,
                  ),
                ),
                if (program.slots != null) ...[
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: program.slots! <= 0
                          ? 0
                          : (program.slotsTaken / program.slots!)
                              .clamp(0, 1)
                              .toDouble(),
                      minHeight: 6,
                      backgroundColor: context.colors.border,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        context.colors.brand,
                      ),
                    ),
                  ),
                ],
              ],
            ] else ...[
              const SizedBox(height: 6),
              Text(
                'Not shown in sign-up. Existing scholars keep their record.',
                style: TextStyle(
                  color: context.colors.navInactive,
                  fontSize: 12,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Tooltip(
                  message: 'Rename scholarship',
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap:
                            saving ? null : () => _showEditor(program: program),
                        customBorder: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Center(
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: context.colors.surface,
                              border: Border.all(color: context.colors.border),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              AppIcons.edit,
                              size: 20,
                              color: context.colors.brand,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Semantics(
                  label:
                      '${program.isActive ? 'Hide' : 'Show'} ${program.name} in Sign up',
                  child: Switch.adaptive(
                    value: program.isActive,
                    onChanged: saving
                        ? null
                        : (active) => _setProgramActive(program, active),
                  ),
                ),
              ],
            ),
          ],
        ),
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(18),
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
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: .6,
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
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: context.colors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 20),
          child: Material(
            color: context.colors.surface,
            shape: CircleBorder(
              side: BorderSide(color: context.colors.border),
            ),
            child: IconButton(
              onPressed: () => Navigator.maybePop(context),
              tooltip: 'Back',
              constraints: const BoxConstraints.tightFor(width: 44, height: 44),
              padding: EdgeInsets.zero,
              icon: Icon(
                AppIcons.back,
                color: context.colors.tabTitleText,
                size: 20,
              ),
            ),
          ),
        ),
        title: Text(
          'Scholarship Programs',
          style: TextStyle(
            color: context.colors.tabTitleText,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: const [SizedBox(width: 44)],
      ),
      body: Column(
        children: [
          Expanded(
            child: _loading || !_hasLoaded
                ? const Center(child: CircularProgressIndicator())
                : _loadError != null
                    ? ListView(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
                        children: [
                          ErrorCard(
                            message: _loadError!,
                            onRetry: _load,
                          ),
                        ],
                      )
                    : _programs.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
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
                                    AppIcons.award,
                                    size: 30,
                                    color: context.colors.brand,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  'No programs yet',
                                  style: TextStyle(
                                    color: context.colors.tabTitleText,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Add a program for students to choose from.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: context.colors.textBody,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ListView(
                            padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
                            children: [
                              for (var index = 0;
                                  index < _programs.length;
                                  index++) ...[
                                _programCard(_programs[index]),
                                if (index < _programs.length - 1)
                                  const SizedBox(height: 12),
                              ],
                            ],
                          ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
              child: PrimaryButton(
                label: 'Add program',
                onPressed: () => _showEditor(),
                backgroundColor: context.colors.brand,
                foregroundColor: context.colors.onPrimary,
                minHeight: 56,
                borderRadius: 18,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScholarshipProgramEditorSheet extends StatefulWidget {
  final String? initialName;
  final Future<String?> Function(String name) onSave;

  const _ScholarshipProgramEditorSheet({
    required this.initialName,
    required this.onSave,
  });

  @override
  State<_ScholarshipProgramEditorSheet> createState() =>
      _ScholarshipProgramEditorSheetState();
}

class _ScholarshipProgramEditorSheetState
    extends State<_ScholarshipProgramEditorSheet> {
  late final TextEditingController _name =
      TextEditingController(text: widget.initialName ?? '');
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.length < 2 || name.length > 80) {
      showMsg(
        context,
        'Enter a name between 2 and 80 characters.',
        error: true,
      );
      return;
    }
    setState(() => _saving = true);
    final error = await widget.onSave(name);
    if (!mounted) return;
    if (error != null) {
      setState(() => _saving = false);
      showMsg(context, error, error: true);
      return;
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final editing = widget.initialName != null;
    if (!editing) {
      return PopScope(
        canPop: !_saving,
        child: FractionallySizedBox(
          heightFactor: 1,
          child: Scaffold(
            backgroundColor: colors.background,
            appBar: AppBar(
              automaticallyImplyLeading: false,
              leadingWidth: 64,
              backgroundColor: colors.background,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              centerTitle: true,
              leading: Padding(
                padding: const EdgeInsets.only(left: 20),
                child: Material(
                  color: colors.surface,
                  shape: CircleBorder(
                    side: BorderSide(color: colors.border),
                  ),
                  child: IconButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    tooltip: 'Back',
                    constraints: const BoxConstraints.tightFor(
                      width: 44,
                      height: 44,
                    ),
                    padding: EdgeInsets.zero,
                    icon: Icon(
                      AppIcons.back,
                      size: 20,
                      color: colors.tabTitleText,
                    ),
                  ),
                ),
              ),
              title: Text(
                'Add program',
                style: TextStyle(
                  color: colors.tabTitleText,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              actions: const [SizedBox(width: 44)],
            ),
            body: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 100),
              children: [
                Text(
                  'Use the official name, as students know it.',
                  style: TextStyle(
                    color: colors.textBody,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'PROGRAM NAME',
                  style: TextStyle(
                    color: colors.navInactive,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .72,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _name,
                  autofocus: true,
                  enabled: !_saving,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _save(),
                  style: TextStyle(
                    color: colors.tabTitleText,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Program name',
                    hintStyle: TextStyle(
                      color: colors.hintContrast,
                      fontSize: 16,
                      fontWeight: FontWeight.w400,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 18,
                    ),
                    filled: true,
                    fillColor: colors.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide:
                          BorderSide(color: colors.signupProgressInactive),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide:
                          BorderSide(color: colors.signupProgressInactive),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(
                        color: colors.brand,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '2 to 80 characters. Each name can be listed once.',
                  style: TextStyle(
                    color: colors.textBody,
                    fontSize: 12,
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
                      label: 'Save program',
                      onPressed: _saving ? null : _save,
                      loading: _saving,
                      backgroundColor: colors.brand,
                      foregroundColor: colors.onPrimary,
                      minHeight: 56,
                      borderRadius: 18,
                      fontSize: 16,
                    ),
                    const SizedBox(height: 10),
                    SecondaryButton(
                      label: 'Cancel',
                      onPressed: _saving ? null : () => Navigator.pop(context),
                      foregroundColor: colors.brand,
                      borderColor: colors.receiptSecondaryBorder,
                      minHeight: 52,
                      borderRadius: 18,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return PopScope(
      canPop: !_saving,
      child: AppBottomSheet(
        title: editing ? 'Rename scholarship' : 'Add scholarship',
        showDragHandle: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Use the official name, as students know it.',
              style: TextStyle(
                color: colors.textBody,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Scholarship name',
              style: TextStyle(
                color: colors.textLabel,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _name,
              autofocus: true,
              enabled: !_saving,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 14,
              ),
              decoration: InputDecoration(
                hintText: 'e.g. the official program name',
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                filled: true,
                fillColor: colors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: colors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: colors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: colors.brand, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '2 to 80 characters. Each name can be listed once.',
              style: TextStyle(
                color: colors.textBody,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: SecondaryButton(
                    label: 'Cancel',
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    minHeight: 52,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PrimaryButton(
                    label: 'Save',
                    onPressed: _saving ? null : _save,
                    loading: _saving,
                    minHeight: 52,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
