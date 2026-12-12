import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/app_state.dart';
import '../services/verification_service.dart';
import '../widgets/widgets.dart';
import '../widgets/app_icons.dart';
import '../theme/app_theme.dart';
import 'selfie_flow_screen.dart';

class VerificationScreen extends StatefulWidget {
  final bool gate;
  const VerificationScreen({super.key, this.gate = false});
  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _refresh() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AppState>().refreshProfile();
    } catch (_) {
      if (mounted) {
        setState(() =>
            _error = 'Could not refresh. Check your connection and try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openSelfieFlow() async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => SelfieIntroScreen(onSubmitted: _refresh),
      ),
    );
  }

  Widget _requestedInformationField(
    BuildContext context,
    String label,
    TextEditingController controller,
    IconData icon, {
    TextCapitalization capitalization = TextCapitalization.none,
  }) {
    final colors = context.colors;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: colors.border),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: colors.textLabel,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        AppTextField(
          controller: controller,
          textCapitalization: capitalization,
          style: TextStyle(fontSize: 14, color: colors.textPrimary),
          decoration: InputDecoration(
            filled: true,
            fillColor: colors.background,
            hintText: 'Enter $label',
            hintStyle: TextStyle(fontSize: 14, color: colors.hint),
            prefixIcon: Icon(icon, size: 20, color: colors.textBody),
            prefixIconConstraints: const BoxConstraints(minWidth: 48),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            border: border,
            enabledBorder: border,
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: colors.brand, width: 2),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _correct(AppUser user) async {
    bool declared = user.declaredScholar;
    final studentNumber = TextEditingController(text: user.studentNumber ?? '');
    final university = TextEditingController(text: user.university ?? '');
    final program = TextEditingController(text: user.program ?? '');
    final yearLevel = TextEditingController(text: user.yearLevel ?? '');
    final submit = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (ctx, update) => AlertDialog(
                  backgroundColor: context.colors.surface,
                  surfaceTintColor: context.colors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                    side: BorderSide(color: context.colors.borderSoft),
                  ),
                  title: Text(
                    'Update verification details',
                    style: TextStyle(
                      color: context.colors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  content: SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                    SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeThumbColor: context.colors.brand,
                        title: Text(
                          'I am already a scholar',
                          style: TextStyle(color: context.colors.textPrimary),
                        ),
                        value: declared,
                        onChanged: (v) => update(() => declared = v)),
                    const SizedBox(height: 12),
                    Text(
                      'These details return to the administrator for verification. No new scholarship application is created.',
                      style: TextStyle(
                        color: context.colors.textBody,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _requestedInformationField(
                      context,
                      'Student number',
                      studentNumber,
                      AppIcons.idCard,
                    ),
                    const SizedBox(height: 12),
                    _requestedInformationField(
                      context,
                      'University',
                      university,
                      AppIcons.school,
                      capitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: 12),
                    _requestedInformationField(
                      context,
                      'Program',
                      program,
                      AppIcons.book,
                      capitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: 12),
                    _requestedInformationField(
                      context,
                      'Year level',
                      yearLevel,
                      AppIcons.award,
                      capitalization: TextCapitalization.words,
                    ),
                  ])),
                  actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                  actionsAlignment: MainAxisAlignment.center,
                  actions: [
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(64, 52),
                        foregroundColor: context.colors.textBody,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: BorderSide(color: context.colors.border),
                        ),
                      ),
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(64, 52),
                        backgroundColor: context.colors.brand,
                        foregroundColor: context.colors.onPrimary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx, true);
                      },
                      child: const Text('Resubmit details'),
                    ),
                  ],
                )));
    // Dialog routes animate out before their text controllers are disposed.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final studentNumberValue = studentNumber.text;
    final universityValue = university.text;
    final programValue = program.text;
    final yearLevelValue = yearLevel.text;
    studentNumber.dispose();
    university.dispose();
    program.dispose();
    yearLevel.dispose();
    if (submit != true || !mounted) return;
    String? changedValue(String value, String? original) {
      final trimmed = value.trim();
      return trimmed == (original ?? '').trim() ? null : trimmed;
    }

    setState(() => _busy = true);
    try {
      await VerificationService().resubmit(
          declaredScholar: declared,
          scholarshipName: user.scholarshipName.isEmpty
              ? 'Existing scholarship'
              : user.scholarshipName,
          studentNumber: changedValue(studentNumberValue, user.studentNumber),
          university: changedValue(universityValue, user.university),
          program: changedValue(programValue, user.program),
          yearLevel: changedValue(yearLevelValue, user.yearLevel));
      if (!mounted) return;
      await _refresh();
    } on VerificationServiceException {
      if (mounted) {
        showMsg(
          context,
          'Could not resubmit your verification. Refresh the status and try again.',
          error: true,
        );
      }
    } catch (_) {
      if (mounted) {
        showMsg(
            context, 'Could not resubmit. Refresh the status and try again.',
            error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _explanation(AppUser u) => switch (u.verificationStatus) {
        VerificationStatus.pending =>
          'Your registration is waiting for admin verification against the official scholarship roster. You do not need to apply for a scholarship again.',
        VerificationStatus.underReview =>
          'An administrator is checking your existing scholar status and registration details.',
        VerificationStatus.needsInfo =>
          'The administrator needs the information below. Update the same registration; do not submit a new scholarship application.',
        VerificationStatus.rejected =>
          'The administrator could not verify your existing scholarship. Contact the scholarship office about the reason below. Payout access is disabled.',
        VerificationStatus.approved => u.isActive
            ? 'Your existing scholar status has been verified. No separate scholarship application is required.'
            : 'Your scholar status is verified, but payout access is currently inactive. Contact the administrator.',
      };

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final u = state.user;
    if (u == null) {
      return const Scaffold(body: Center(child: Text('Please sign in again.')));
    }
    final status = u.verificationStatus;
    final adminVerificationDone = status == VerificationStatus.rejected ||
        status == VerificationStatus.approved;
    final approvedScholarCurrent = status == VerificationStatus.approved;
    final selfieRequired = u.selfiePath == null || u.selfieRetakeAllowed;
    final registrationRows = <MapEntry<String, String>>[
      MapEntry('Name', u.fullName),
      MapEntry('Student number', u.studentNumber ?? 'Not provided'),
      MapEntry('School', u.university ?? 'Not provided'),
      MapEntry('Program', u.program ?? 'Not provided'),
      MapEntry('Year', u.yearLevel ?? 'Not provided'),
      MapEntry('Declared scholar', u.declaredScholar ? 'Yes' : 'No'),
      MapEntry(
        'Existing scholarship',
        u.scholarshipName.isEmpty ? 'Not provided' : u.scholarshipName,
      ),
    ];

    if (status == VerificationStatus.pending && !selfieRequired) {
      return _pendingVerificationPage(u);
    }
    if (!selfieRequired &&
        (status == VerificationStatus.rejected ||
            status == VerificationStatus.needsInfo)) {
      return _verificationOutcomePage(u, status);
    }

    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: context.colors.background,
        foregroundColor: context.colors.textPrimary,
        surfaceTintColor: context.colors.background,
        elevation: 0,
        centerTitle: true,
        titleSpacing: 0,
        leadingWidth: 70,
        leading: widget.gate || Navigator.of(context).canPop()
            ? Padding(
                padding: const EdgeInsets.only(left: 26),
                child: IconButton(
                  tooltip: widget.gate ? 'Back to login' : 'Back',
                  style: IconButton.styleFrom(
                    fixedSize: const Size.square(44),
                    padding: EdgeInsets.zero,
                    backgroundColor: context.colors.surface,
                    side: BorderSide(color: context.colors.borderSoft),
                    shape: const CircleBorder(),
                  ),
                  icon: const Icon(AppIcons.back),
                  onPressed: widget.gate
                      ? () => confirmLogout(context)
                      : () => Navigator.maybePop(context),
                ),
              )
            : null,
        title: const Text(
          'Scholar verification',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ),
      body: ContentWidth(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              if (selfieRequired)
                _SelfieRequiredCard(
                  retakeRequested: u.selfieRetakeAllowed,
                )
              else
                AppCard(
                  radius: 28,
                  shadow: true,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          color: _statusTint(context, status),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          _statusIcon(status),
                          size: 36,
                          color: _statusColor(context, status),
                        ),
                      ),
                      const SizedBox(height: 16),
                      StatusChip(
                        status.label,
                        color: _statusColor(context, status),
                        bg: _statusTint(context, status),
                        borderRadius: 12,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        fontSize: 14,
                        letterSpacing: 0,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _explanation(u),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: context.colors.textBody,
                          fontSize: 13.5,
                          height: 1.55,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              AppCard(
                radius: 22,
                shadow: true,
                padding: const EdgeInsets.fromLTRB(12, 20, 12, 16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: _VerificationProgressStep(
                            number: 1,
                            label: 'Registration',
                            done: true,
                            current: false,
                          ),
                        ),
                        Expanded(
                          child: _VerificationProgressStep(
                            number: 2,
                            label: 'Admin verification',
                            done: adminVerificationDone,
                            current: !adminVerificationDone,
                          ),
                        ),
                        Expanded(
                          child: _VerificationProgressStep(
                            number: 3,
                            label: 'Approved scholar',
                            done: false,
                            current: approvedScholarCurrent,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (u.reviewNotes.trim().isNotEmpty) ...[
                const SizedBox(height: 16),
                _AdministratorFeedback(
                  status: status,
                  message: u.reviewNotes,
                ),
              ],
              if (selfieRequired) ...[
                const SizedBox(height: 24),
                SectionLabel(
                  'YOUR SELFIE',
                  labelColor: context.colors.textBody,
                  fontSize: 11.5,
                  letterSpacing: 1.2,
                ),
                const SizedBox(height: 8),
                AppCard(
                  radius: 22,
                  shadow: true,
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 60,
                        height: 94,
                        child: SelfiePlaceholder(),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'No selfie yet',
                              style: TextStyle(
                                color: context.colors.textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Required before an administrator can approve your registration.',
                              style: TextStyle(
                                color: context.colors.textBody,
                                fontSize: 13.5,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              SectionLabel(
                'YOUR REGISTRATION',
                labelColor: context.colors.textBody,
                fontSize: 11.5,
                letterSpacing: 1.2,
              ),
              const SizedBox(height: 8),
              AppCard(
                radius: 22,
                shadow: true,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    for (var index = 0;
                        index < registrationRows.length;
                        index++)
                      _VerificationDetailRow(
                        label: registrationRows[index].key,
                        value: registrationRows[index].value,
                        divider: index > 0,
                      ),
                  ],
                ),
              ),
              if (status == VerificationStatus.needsInfo) ...[
                const SizedBox(height: 16),
                PrimaryButton(
                  label: 'Update requested information',
                  onPressed: _busy ? null : () => _correct(u),
                  minHeight: 56,
                  borderRadius: 18,
                  shadow: true,
                ),
              ],
              if (selfieRequired) ...[
                const SizedBox(height: 16),
                PrimaryButton(
                  label: 'Take selfie',
                  icon: Icons.camera_alt_outlined,
                  minHeight: 56,
                  borderRadius: 18,
                  shadow: true,
                  onPressed: _busy ? null : _openSelfieFlow,
                ),
              ],
              const SizedBox(height: 10),
              SecondaryButton(
                label: 'Refresh verification status',
                loadingLabel: 'Checking…',
                icon: AppIcons.refresh,
                foregroundColor: context.colors.brand,
                iconColor: context.colors.brand,
                minHeight: 52,
                borderRadius: 18,
                loading: _busy,
                onPressed: _busy ? null : _refresh,
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                ErrorCard(
                  message: _error!,
                  onRetry: _refresh,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _pendingVerificationPage(AppUser user) {
    final colors = context.colors;
    final scholarshipName = user.scholarshipName.trim();
    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        top: true,
        child: Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
                  children: [
                    const TabTitle(title: 'Verification'),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        border: Border.all(color: colors.border),
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              color: colors.warningBg,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              AppIcons.clock,
                              color: colors.warningText,
                              size: 34,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: colors.warningBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'Pending review',
                              style: TextStyle(
                                color: colors.warningText,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'We are reviewing your registration',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: colors.textPrimary,
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'You can use your wallet once the administrator '
                            'approves it. We will notify you.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: context.colors.textBody,
                              fontSize: 14,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        border: Border.all(color: colors.border),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'PROGRESS',
                            style: TextStyle(
                              color: colors.receiptTextSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.72,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _pendingProgressStep(
                            number: 1,
                            title: 'Registration submitted',
                            caption: 'Details and selfie received',
                            done: true,
                          ),
                          _progressConnector(context),
                          _pendingProgressStep(
                            number: 2,
                            title: 'Administrator review',
                            caption: 'In progress',
                            current: true,
                          ),
                          _progressConnector(context),
                          _pendingProgressStep(
                            number: 3,
                            title: 'Decision',
                            caption: 'Approved, or we ask for more information',
                          ),
                        ],
                      ),
                    ),
                    if (scholarshipName.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: colors.receiptBrandBg,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'YOUR SCHOLARSHIP',
                              style: TextStyle(
                                color: colors.brandTintText,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.72,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              scholarshipName,
                              style: TextStyle(
                                color: colors.brandTintText,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      ErrorCard(message: _error!, onRetry: _refresh),
                    ],
                  ],
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: OutlinedButton(
                    onPressed: () => confirmLogout(context),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: colors.surface,
                      foregroundColor: colors.brand,
                      side: BorderSide(color: colors.receiptSecondaryBorder),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    child: const Text(
                      'Log out',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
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

  Widget _pendingProgressStep({
    required int number,
    required String title,
    required String caption,
    bool done = false,
    bool current = false,
  }) {
    final colors = context.colors;
    final circleColor = done
        ? colors.successText
        : current
            ? colors.brand
            : colors.border;
    final numberColor =
        done || current ? colors.onPrimary : colors.receiptTextSecondary;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: circleColor,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: done
              ? Icon(AppIcons.check, color: colors.onPrimary, size: 16)
              : Text(
                  '$number',
                  style: TextStyle(
                    color: numberColor,
                    fontSize: 13,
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
                title,
                style: TextStyle(
                  color: done || current ? colors.textPrimary : colors.textBody,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                caption,
                style: TextStyle(
                  color: colors.receiptTextSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _progressConnector(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 11),
      width: 2,
      height: 16,
      color: context.colors.receiptSeparator,
    );
  }

  Widget _verificationOutcomePage(
    AppUser user,
    VerificationStatus status,
  ) {
    final rejected = status == VerificationStatus.rejected;
    final colors = context.colors;
    final note = user.reviewNotes.trim();
    final circleColor = rejected ? colors.dangerBg : colors.warningBg;
    final iconColor = rejected ? colors.dangerText : colors.warningText;
    final statusLabel = rejected ? 'Not approved' : 'Action needed';
    final title = rejected
        ? 'Your application was not approved'
        : 'We need a little more from you';
    final body = rejected
        ? 'The administrator reviewed your details and could not approve them this time.'
        : 'Please update your details and send them again.';
    final noteLabel = rejected ? 'NOTE FROM ADMINISTRATOR' : 'WHAT TO FIX';

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        top: true,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
                children: [
                  const TabTitle(title: 'Verification'),
                  const SizedBox(height: 16),
                  Column(
                    children: [
                      Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(
                          color: circleColor,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          rejected ? AppIcons.cancel : AppIcons.error,
                          color: iconColor,
                          size: 40,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: circleColor,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          statusLabel,
                          style: TextStyle(
                            color: rejected
                                ? colors.errorBannerText
                                : colors.warningText,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        body,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: context.colors.textBody,
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                  if (note.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        border: Border.all(color: colors.border),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            noteLabel,
                            style: TextStyle(
                              color: colors.receiptTextSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.08,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            note,
                            style: TextStyle(
                              color: colors.receiptTextPrimary,
                              fontSize: 14,
                              height: 1.55,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!rejected)
                      PrimaryButton(
                        label: 'Update my details',
                        onPressed: _busy ? null : () => _correct(user),
                        minHeight: 56,
                        borderRadius: 18,
                        fontSize: 16,
                      ),
                    if (!rejected) const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: OutlinedButton(
                        onPressed: () => confirmLogout(context),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: colors.surface,
                          foregroundColor: colors.brand,
                          side:
                              BorderSide(color: colors.receiptSecondaryBorder),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        child: const Text(
                          'Sign out',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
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
}

IconData _statusIcon(VerificationStatus status) => switch (status) {
      VerificationStatus.pending => AppIcons.clock,
      VerificationStatus.underReview => AppIcons.eye,
      VerificationStatus.needsInfo => AppIcons.error,
      VerificationStatus.rejected => AppIcons.cancel,
      VerificationStatus.approved => AppIcons.shieldCheck,
    };

Color _statusColor(BuildContext context, VerificationStatus status) =>
    switch (status) {
      VerificationStatus.pending => context.colors.warningText,
      VerificationStatus.underReview => context.colors.brand,
      VerificationStatus.needsInfo => context.colors.infoRequiredText,
      VerificationStatus.rejected => context.colors.dangerText,
      VerificationStatus.approved => context.colors.successText,
    };

Color _statusTint(BuildContext context, VerificationStatus status) =>
    switch (status) {
      VerificationStatus.pending => context.colors.warningBg,
      VerificationStatus.underReview => context.colors.brandTint,
      VerificationStatus.needsInfo => context.colors.infoRequiredBg,
      VerificationStatus.rejected => context.colors.dangerBg,
      VerificationStatus.approved => context.colors.successBg,
    };

class _SelfieRequiredCard extends StatelessWidget {
  final bool retakeRequested;

  const _SelfieRequiredCard({required this.retakeRequested});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AppCard(
      radius: 28,
      shadow: true,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: colors.avatarTint,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.camera_alt_outlined,
              size: 36,
              color: colors.warningText,
            ),
          ),
          const SizedBox(height: 16),
          StatusChip(
            'Selfie required',
            color: colors.warningText,
            bg: colors.warningBg,
            borderRadius: 12,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            fontSize: 14,
            letterSpacing: 0,
          ),
          const SizedBox(height: 14),
          Text(
            retakeRequested
                ? 'An administrator asked for a new selfie.'
                : 'Take a selfie so the administrator can confirm that you are the registered student. You can submit it once.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.textBody,
              fontSize: 13.5,
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }
}

class _VerificationProgressStep extends StatelessWidget {
  final int number;
  final String label;
  final bool done;
  final bool current;

  const _VerificationProgressStep({
    required this.number,
    required this.label,
    required this.done,
    required this.current,
  });

  @override
  Widget build(BuildContext context) {
    final circleColor = done
        ? context.colors.successAccent
        : current
            ? context.colors.brand
            : context.colors.brandTint;
    final numberColor =
        done || current ? context.colors.onHeader : context.colors.brand;
    return Column(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: circleColor,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: done
              ? Icon(AppIcons.check, size: 18, color: numberColor)
              : Text(
                  '$number',
                  style: TextStyle(
                    color: numberColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: current || done
                ? context.colors.textPrimary
                : context.colors.textBody,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _AdministratorFeedback extends StatelessWidget {
  final VerificationStatus status;
  final String message;

  const _AdministratorFeedback({
    required this.status,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isInformationRequired = status == VerificationStatus.needsInfo;
    final isRejected = status == VerificationStatus.rejected;
    final backgroundColor = isInformationRequired
        ? colors.warningBg
        : isRejected
            ? colors.dangerBg
            : colors.surface;
    final borderColor = isInformationRequired
        ? colors.goldTintBorder
        : isRejected
            ? colors.dangerOutline
            : colors.borderSoft;
    final textColor = isInformationRequired
        ? colors.goldTintText
        : isRejected
            ? colors.dangerFeedbackText
            : colors.textBody;

    return AppCard(
      radius: 22,
      padding: const EdgeInsets.all(16),
      backgroundColor: backgroundColor,
      borderColor: borderColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Administrator feedback',
            style: TextStyle(
              color: textColor,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            style: TextStyle(
              color: textColor,
              fontSize: 14,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _VerificationDetailRow extends StatelessWidget {
  final String label;
  final String value;
  final bool divider;

  const _VerificationDetailRow({
    required this.label,
    required this.value,
    required this.divider,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (divider)
          Divider(
            height: 1,
            thickness: 1,
            color: context.colors.borderSoft,
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 4,
                child: Text(
                  label,
                  style: TextStyle(
                    color: context.colors.textBody,
                    fontSize: 13.5,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 6,
                child: Text(
                  value,
                  textAlign: TextAlign.right,
                  softWrap: true,
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
