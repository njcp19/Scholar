import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/models.dart';
import '../../services/id_photo_service.dart';
import '../../services/selfie_service.dart';
import '../../services/verification_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/widgets.dart';
import '../../widgets/app_icons.dart';
import '../selfie_flow_screen.dart';

Future<bool?> showRegistrationDecisionDialog(
  BuildContext context, {
  required VerificationStatus status,
  required String scholarName,
  bool askForNewSelfie = false,
  TextEditingController? noteController,
  bool noteRequired = false,
}) {
  final (
    title,
    message,
    confirmLabel,
    icon,
    iconBackground,
    iconForeground,
    iconHalo,
    confirmColor,
  ) = switch (status) {
    VerificationStatus.approved => (
        'Approve this scholar?',
        'They will be able to receive allowances once their account is active.',
        'Approve',
        AppIcons.check,
        context.colors.successBg,
        context.colors.successText,
        context.colors.successBg,
        context.colors.brand,
      ),
    VerificationStatus.underReview => (
        'Mark as under review?',
        'The scholar stays pending while you check the details.',
        'Mark under review',
        AppIcons.eye,
        context.colors.brandTint,
        context.colors.brand,
        context.colors.brandTint,
        context.colors.brand,
      ),
    VerificationStatus.needsInfo => (
        'Request more information?',
        'Your review note will be shown to the scholar.',
        'Send request',
        AppIcons.error,
        context.colors.warningBg,
        context.colors.warningText,
        context.colors.warningBg,
        context.colors.brand,
      ),
    VerificationStatus.rejected => (
        'Reject this registration?',
        'Your review note will be shown to the scholar.',
        'Reject',
        AppIcons.cancel,
        context.colors.dangerBg,
        context.colors.dangerText,
        context.colors.dangerBg,
        context.colors.dangerButtonFill,
      ),
    VerificationStatus.pending => throw ArgumentError.value(
        status,
        'status',
        'A review decision is required.',
      ),
  };

  final noteDecision = status == VerificationStatus.needsInfo ||
      status == VerificationStatus.rejected;
  return showDialog<bool>(
    context: context,
    barrierColor: noteDecision
        ? context.colors.dialogBarrier.withValues(
            alpha: Theme.of(context).brightness == Brightness.dark ? .6 : .55,
          )
        : null,
    builder: (_) => _RegistrationDecisionDialog(
      title: title,
      scholarName: scholarName,
      message: message,
      confirmLabel: confirmLabel,
      icon: icon,
      iconBackground: iconBackground,
      iconForeground: iconForeground,
      iconHalo: iconHalo,
      confirmColor: confirmColor,
      showSelfieInfo: status == VerificationStatus.needsInfo && askForNewSelfie,
      noteDecision: noteDecision,
      noteController: noteController,
      noteRequired: noteRequired,
    ),
  );
}

class _RegistrationDecisionDialog extends StatelessWidget {
  final String title;
  final String scholarName;
  final String message;
  final String confirmLabel;
  final IconData icon;
  final Color iconBackground;
  final Color iconForeground;
  final Color iconHalo;
  final Color confirmColor;
  final bool showSelfieInfo;
  final bool noteDecision;
  final TextEditingController? noteController;
  final bool noteRequired;

  const _RegistrationDecisionDialog({
    required this.title,
    required this.scholarName,
    required this.message,
    required this.confirmLabel,
    required this.icon,
    required this.iconBackground,
    required this.iconForeground,
    required this.iconHalo,
    required this.confirmColor,
    required this.showSelfieInfo,
    required this.noteDecision,
    required this.noteController,
    required this.noteRequired,
  });

  @override
  Widget build(BuildContext context) {
    if (noteDecision) return _buildNoteDialog(context);

    return _buildConfirmationDialog(context);
  }

  Widget _buildNoteDialog(BuildContext context) {
    final colors = context.colors;
    final isReject = confirmLabel == 'Reject';

    void confirm() {
      if (noteRequired && (noteController?.text.trim().isEmpty ?? true)) {
        showMsg(
          context,
          'Provide a reason or describe the information required.',
          error: true,
        );
        return;
      }
      Navigator.pop(context, true);
    }

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(28),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: colors.tabTitleText,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Tell the scholar what to fix. They will see this note.',
                style: TextStyle(
                  color: colors.textBody,
                  fontSize: 14,
                  height: 1.55,
                ),
              ),
              if (scholarName.isNotEmpty || message.isNotEmpty) ...[
                const SizedBox(height: 8),
                if (scholarName.isNotEmpty)
                  Text(
                    scholarName,
                    style: TextStyle(
                      color: colors.navInactive,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                if (message.isNotEmpty)
                  Text(
                    message,
                    style: TextStyle(
                      color: colors.navInactive,
                      fontSize: 12,
                    ),
                  ),
              ],
              const SizedBox(height: 14),
              SizedBox(
                height: 110,
                child: TextField(
                  key: const ValueKey('decision-note'),
                  controller: noteController,
                  expands: true,
                  maxLines: null,
                  minLines: null,
                  textAlignVertical: TextAlignVertical.top,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 14,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Write a note',
                    hintStyle: TextStyle(
                      color: colors.hintContrast,
                      fontSize: 14,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: colors.receiptSecondaryBorder,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: colors.receiptSecondaryBorder,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: colors.brand,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
              if (showSelfieInfo) ...[
                const SizedBox(height: 8),
                Text(
                  'The scholar will also be asked for a new selfie.',
                  style: TextStyle(
                    color: colors.navInactive,
                    fontSize: 12,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  key: const ValueKey('decision-confirm'),
                  onPressed: confirm,
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        isReject ? colors.payoutCancelFill : colors.brand,
                    foregroundColor:
                        isReject ? colors.dangerActionText : colors.onPrimary,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    confirmLabel,
                    style: TextStyle(
                      color:
                          isReject ? colors.dangerActionText : colors.onPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 52,
                child: OutlinedButton(
                  key: const ValueKey('decision-cancel'),
                  onPressed: () => Navigator.pop(context, false),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: colors.surface,
                    foregroundColor: colors.brand,
                    side: BorderSide(color: colors.receiptSecondaryBorder),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color: colors.brand,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildConfirmationDialog(BuildContext context) {
    final colors = context.colors;
    final innerWidth = MediaQuery.sizeOf(context).width - 24 * 2 - 22 * 2;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(22, 28, 22, 22),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: iconHalo,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: iconBackground,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, color: iconForeground, size: 28),
                ),
              ),
            ),
            const SizedBox(height: 22),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: innerWidth),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: colors.background,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    scholarName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.textBody,
                fontSize: 14,
                height: 1.5,
              ),
            ),
            if (showSelfieInfo) ...[
              const SizedBox(height: 14),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: colors.brandTint,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  'The scholar will also be asked for a new selfie.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.brandTintText,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  flex: 8,
                  child: SizedBox(
                    height: 52,
                    child: OutlinedButton(
                      key: const ValueKey('decision-cancel'),
                      onPressed: () => Navigator.pop(context, false),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: colors.surface,
                        foregroundColor: colors.textPrimary,
                        side: BorderSide(
                          color: colors.border,
                          width: 1,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        'Cancel',
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 14,
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: confirmColor.withValues(alpha: .3),
                          blurRadius: 16,
                          offset: const Offset(0, 7),
                        ),
                      ],
                    ),
                    child: ElevatedButton(
                      key: const ValueKey('decision-confirm'),
                      onPressed: () => Navigator.pop(context, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: confirmColor,
                        foregroundColor: confirmLabel == 'Reject'
                            ? colors.dangerActionText
                            : colors.onPrimary,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        confirmLabel,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          color: confirmLabel == 'Reject'
                              ? colors.dangerActionText
                              : colors.onPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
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

class RegistrationReviewScreen extends StatefulWidget {
  const RegistrationReviewScreen({super.key});
  @override
  State<RegistrationReviewScreen> createState() =>
      _RegistrationReviewScreenState();
}

class _RegistrationReviewScreenState extends State<RegistrationReviewScreen> {
  final _service = VerificationService();
  final _searchController = TextEditingController();
  List<AppUser> _users = [];
  bool _hasLoaded = false;
  bool _initialFilterResolved = false;
  String? _error;
  bool _offline = false;
  VerificationStatus? _filter = VerificationStatus.pending;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final users = await _service.registrations();
      if (mounted) {
        setState(() {
          _users = users;
          _error = null;
          _offline = false;
          if (!_initialFilterResolved) {
            if (!users.any(
                (u) => u.verificationStatus == VerificationStatus.pending)) {
              _filter = null;
            }
            _initialFilterResolved = true;
          }
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error =
              'Could not load registrations. Check your connection, Firebase integration, and database migration.';
          _offline = isOfflineLoadError(error);
        });
      }
    } finally {
      if (mounted) setState(() => _hasLoaded = true);
    }
  }

  Future<void> _open(AppUser user) async {
    final changed = await Navigator.push<bool>(context,
        MaterialPageRoute(builder: (_) => _RegistrationDetail(user: user)));
    if (changed == true) await _load();
  }

  List<AppUser> get _visibleUsers {
    final query = _searchController.text.trim().toLowerCase();
    return _users.where((user) {
      final matchesStatus =
          _filter == null || user.verificationStatus == _filter;
      final matchesSearch = query.isEmpty ||
          user.fullName.toLowerCase().contains(query) ||
          (user.studentNumber ?? '').toLowerCase().contains(query);
      return matchesStatus && matchesSearch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filterItems = [
      FilterChipItem(value: 'all', label: 'All', count: _users.length),
      ...VerificationStatus.values.map(
        (status) => FilterChipItem(
          value: status.databaseValue,
          label: _statusLabel(status),
          count:
              _users.where((user) => user.verificationStatus == status).length,
        ),
      ),
    ];
    final selectedFilter = _filter?.databaseValue ?? 'all';
    final users = _visibleUsers;
    final hasCriteria =
        _filter != null || _searchController.text.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: _registrationAppBar(context),
      body: ScrollConfiguration(
        behavior: const _NoStretchScrollBehavior(),
        child: RefreshIndicator(
          onRefresh: _load,
          child: ContentWidth(
            child: AppInitialLoadView(
              firstLoadPending: !_hasLoaded,
              skeleton: const RegistrationLoadingSkeleton(),
              child: ListView(
                physics: const ClampingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(0, 16, 0, 24),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: SearchField(
                      controller: _searchController,
                      hintText: 'Search name or student number',
                      onChanged: (_) => setState(() {}),
                      minHeight: 50,
                      radius: 16,
                      borderColor: context.colors.border,
                      iconColor: context.colors.hintContrast,
                      iconSize: 19,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilterChipsRow(
                    items: filterItems,
                    selectedValue: selectedFilter,
                    onSelected: (value) => setState(() {
                      _filter = value == 'all'
                          ? null
                          : VerificationStatus.values.firstWhere(
                              (status) => status.databaseValue == value,
                            );
                    }),
                    selectedBackgroundColor: context.colors.brandTint,
                    selectedTextColor: context.colors.brand,
                    unselectedTextColor: context.colors.textBody,
                    selectedBorderWidth: 1.5,
                    countBadge: true,
                    countBackgroundColor: context.colors.filterCountBackground,
                    selectedCountBackgroundColor: context.colors.brand,
                    countTextColor: context.colors.textBody,
                    selectedCountTextColor: context.colors.onHeader,
                    chipRadius: 18,
                    chipFontSize: 14,
                  ),
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: SectionLabel(
                      'REGISTRATIONS (${_users.length})',
                      labelColor: context.colors.textBody,
                      fontSize: 11.5,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_error != null) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: ErrorCard(
                        message: _offline
                            ? 'Check your connection and try again. Your balance and payouts are not changed.'
                            : _error!,
                        onRetry: _load,
                        prominent: _users.isEmpty,
                        offline: _offline,
                      ),
                    ),
                    if (_users.isNotEmpty) const SizedBox(height: 12),
                  ],
                  if (_error == null && _users.isEmpty && !hasCriteria)
                    const EmptyState(
                      icon: AppIcons.userSearch,
                      title: 'No registrations in this status',
                      message: 'New registrations will appear here',
                    )
                  else if (_users.isNotEmpty && users.isEmpty)
                    EmptyState(
                      icon: AppIcons.search,
                      title: 'No matching registrations',
                      message: 'Try a different search or status filter.',
                      action: TextButton(
                        onPressed: () {
                          setState(() {
                            _filter = null;
                            _searchController.clear();
                          });
                        },
                        child: const Text('Clear filters'),
                      ),
                    )
                  else if (users.isNotEmpty)
                    ...users.map(
                      (user) => Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                        child: _RegistrationRow(
                          user: user,
                          onTap: () => _open(user),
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

AppBar _registrationAppBar(
  BuildContext context, {
  String title = 'Registration Verification',
  bool detail = false,
}) =>
    AppBar(
      backgroundColor: context.colors.background,
      foregroundColor: context.colors.tabTitleText,
      surfaceTintColor: detail ? Colors.transparent : context.colors.background,
      elevation: 0,
      centerTitle: true,
      titleSpacing: 0,
      leadingWidth: detail ? 64 : 70,
      leading: Padding(
        padding: EdgeInsets.only(left: detail ? 20 : 26),
        child: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.maybePop(context),
          style: IconButton.styleFrom(
            fixedSize: const Size.square(44),
            padding: EdgeInsets.zero,
            backgroundColor: context.colors.surface,
            foregroundColor: context.colors.tabTitleText,
            side: BorderSide(
              color: detail ? context.colors.border : context.colors.borderSoft,
            ),
            shape: const CircleBorder(),
          ),
          icon: Icon(AppIcons.back, size: detail ? 20 : 24),
        ),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: context.colors.tabTitleText,
          fontSize: detail ? 18 : 17,
          fontWeight: detail ? FontWeight.w700 : FontWeight.w800,
        ),
      ),
      actions: detail ? const [SizedBox(width: 44)] : null,
    );

class _RegistrationRow extends StatelessWidget {
  final AppUser user;
  final VoidCallback onTap;

  const _RegistrationRow({
    required this.user,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final status = user.verificationStatus;
    final studentNumber = user.studentNumber?.trim();

    return ListRowCard(
      onTap: onTap,
      radius: 22,
      padding: const EdgeInsets.all(16),
      shadow: true,
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: context.colors.avatarTint,
            child: Text(
              user.initials,
              style: TextStyle(
                color: context.colors.avatarText,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Student number: ${studentNumber?.isNotEmpty == true ? studentNumber : '—'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.colors.textBody,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 7),
                StatusChip(
                  status.label,
                  color: _statusColor(context, status),
                  bg: _statusBackground(context, status),
                  borderRadius: 9,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  fontSize: 11,
                  letterSpacing: .4,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            AppIcons.chevronRight,
            color: context.colors.hintContrast,
            size: 18,
          ),
        ],
      ),
    );
  }
}

class RegistrationIdPhotoSection extends StatelessWidget {
  final String? path;
  final Future<String>? signedUrl;
  final ValueChanged<String> onOpen;

  const RegistrationIdPhotoSection({
    super.key,
    required this.path,
    required this.signedUrl,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'ID PHOTO',
          style: TextStyle(
            color: context.colors.navInactive,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.96,
          ),
        ),
        const SizedBox(height: 8),
        _card(
          context,
          child: path == null || path!.isEmpty
              ? Center(
                  child: Text(
                    'No ID uploaded',
                    style: TextStyle(
                      color: context.colors.navInactive,
                      fontSize: 14,
                    ),
                  ),
                )
              : FutureBuilder<String>(
                  future: signedUrl,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return Center(
                        child: CircularProgressIndicator(
                          color: context.colors.brand,
                          strokeWidth: 2,
                        ),
                      );
                    }
                    if (snapshot.hasError || snapshot.data == null) {
                      return Center(
                        child: Text(
                          'Could not load this ID photo.',
                          style: TextStyle(color: context.colors.textBody),
                        ),
                      );
                    }
                    final url = snapshot.data!;
                    return GestureDetector(
                      onTap: () => onOpen(url),
                      child: Image.network(
                        url,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => Center(
                          child: Text(
                            'Could not load this ID photo.',
                            style: TextStyle(color: context.colors.textBody),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _card(BuildContext context, {required Widget child}) => ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Container(
          decoration: BoxDecoration(
            color: context.colors.background,
            border: Border.all(color: context.colors.border),
            borderRadius: BorderRadius.circular(18),
          ),
          child: AspectRatio(
            aspectRatio: 1.58,
            child: child,
          ),
        ),
      );
}

class IdPhotoFullScreenViewer extends StatelessWidget {
  final String signedUrl;

  const IdPhotoFullScreenViewer({super.key, required this.signedUrl});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.mediaViewerBackground,
      appBar: AppBar(
        backgroundColor: AppColors.mediaViewerBackground,
        foregroundColor: AppColors.mediaViewerControls,
        leading: IconButton(
          tooltip: 'Close',
          onPressed: () => Navigator.pop(context),
          icon: const Icon(AppIcons.close),
        ),
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: .8,
          maxScale: 4,
          child: Image.network(
            signedUrl,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const Text(
              'Could not load this ID photo.',
              style: TextStyle(color: AppColors.mediaViewerControls),
            ),
          ),
        ),
      ),
    );
  }
}

class _RegistrationDetail extends StatefulWidget {
  final AppUser user;
  const _RegistrationDetail({required this.user});
  @override
  State<_RegistrationDetail> createState() => _RegistrationDetailState();
}

List<MapEntry<String, String>> registrationDetailRows(AppUser user) => [
      MapEntry('Email', user.email),
      MapEntry('Student number', user.studentNumber ?? '—'),
      MapEntry('School', user.university ?? '—'),
      MapEntry('Program', user.program ?? '—'),
      MapEntry('Year', user.yearLevel ?? '—'),
      if (user.birthdate != null)
        MapEntry(
          'Birthdate',
          DateFormat('MMM d, yyyy').format(user.birthdate!),
        ),
      MapEntry('Declared scholar', user.declaredScholar ? 'Yes' : 'No'),
      MapEntry(
        'Scholarship',
        user.scholarshipName.isEmpty ? 'Not provided' : user.scholarshipName,
      ),
    ];

class _RegistrationDetailState extends State<_RegistrationDetail> {
  final _notes = TextEditingController();
  final _service = VerificationService();
  final _selfieService = SelfieService();
  final _idPhotoService = IdPhotoService();
  late Future<List<Map<String, dynamic>>> _history;
  Future<String>? _selfieUrl;
  Future<String>? _idPhotoUrl;
  bool _rosterChecked = false;
  bool _askForNewSelfie = false;
  bool _busy = false;
  VerificationStatus? _busyStatus;

  @override
  void initState() {
    super.initState();
    _history = _service.history(widget.user.id);
    final path = widget.user.selfiePath;
    if (path != null && path.isNotEmpty) {
      _selfieUrl = _selfieService.signedUrl(path);
    }
    final idPhotoPath = widget.user.idPhotoPath;
    if (idPhotoPath != null && idPhotoPath.isNotEmpty) {
      _idPhotoUrl = _idPhotoService.signedUrl(idPhotoPath);
    }
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _decide(VerificationStatus status) async {
    if (status == VerificationStatus.approved && !_rosterChecked) return;
    final confirm = await showRegistrationDecisionDialog(
      context,
      status: status,
      scholarName: widget.user.fullName,
      askForNewSelfie:
          status == VerificationStatus.needsInfo && _askForNewSelfie,
      noteController: _notes,
      noteRequired: status == VerificationStatus.rejected ||
          status == VerificationStatus.needsInfo,
    );
    if (confirm != true || !mounted) return;
    setState(() {
      _busy = true;
      _busyStatus = status;
    });
    try {
      await _service.review(widget.user, status, _notes.text);
      String? selfieRequestError;
      if (status == VerificationStatus.needsInfo && _askForNewSelfie) {
        try {
          await _selfieService.requestRetake(widget.user.id);
        } catch (error) {
          selfieRequestError = selfieFriendlyErrorMessage(error);
        }
      }
      if (mounted) {
        showMsg(
          context,
          selfieRequestError ?? 'Registration verification recorded.',
          error: selfieRequestError != null,
        );
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (mounted) {
        showMsg(context, selfieFriendlyErrorMessage(error), error: true);
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyStatus = null;
        });
      }
    }
  }

  Widget _detailRow(String label, String value, {bool divider = false}) {
    return Column(
      children: [
        if (divider)
          Divider(height: 1, thickness: 1, color: context.colors.borderSoft),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 4,
                child: Text(
                  label,
                  style: TextStyle(
                    color: context.colors.navInactive,
                    fontSize: 14,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 6,
                child: Text(
                  value,
                  textAlign: TextAlign.right,
                  softWrap: true,
                  style: TextStyle(
                    color: context.colors.tabTitleText,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _historyDate(Object? raw) {
    final date = raw is DateTime
        ? raw
        : raw is String
            ? DateTime.tryParse(raw)
            : null;
    return date == null
        ? 'Date unavailable'
        : DateFormat('MMM d, yyyy • h:mm a').format(date.toLocal());
  }

  void _viewSelfie(String signedUrl) {
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => SelfieFullScreenViewer(signedUrl: signedUrl),
      ),
    );
  }

  void _viewIdPhoto(String signedUrl) {
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => IdPhotoFullScreenViewer(signedUrl: signedUrl),
      ),
    );
  }

  bool _canApprove(AppUser user, bool hasSelfie) =>
      !_busy &&
      _rosterChecked &&
      user.declaredScholar &&
      user.scholarshipName.isNotEmpty &&
      hasSelfie;

  Widget _identityAvatar(BuildContext context) {
    final path = widget.user.selfiePath;
    final initials = Container(
      width: 72,
      height: 72,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.fromBorderSide(
          BorderSide(color: context.colors.brand, width: 2),
        ),
      ),
      child: ClipOval(
        child: ColoredBox(
          color: context.colors.receiptBrandBg,
          child: Center(
            child: Text(
              widget.user.initials,
              style: TextStyle(
                color: context.colors.brandTintText,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
    if (path == null || path.isEmpty) return initials;

    return FutureBuilder<String>(
      future: _selfieUrl,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return AppSkeletonizer(
            enabled: true,
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: context.colors.receiptBrandBg,
                shape: BoxShape.circle,
              ),
            ),
          );
        }
        if (snapshot.hasError || snapshot.data == null) {
          return Tooltip(
            message: 'Could not load this selfie.',
            child: initials,
          );
        }
        final signedUrl = snapshot.data!;
        return GestureDetector(
          onTap: () => _viewSelfie(signedUrl),
          child: Container(
            width: 72,
            height: 72,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.fromBorderSide(
                BorderSide(color: context.colors.brand, width: 2),
              ),
            ),
            child: ClipOval(
              child: Image.network(
                signedUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => initials,
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.user;
    final hasSelfie = u.selfiePath?.isNotEmpty == true;
    final status = u.verificationStatus;
    final undecided = status != VerificationStatus.approved &&
        status != VerificationStatus.rejected;
    final details = registrationDetailRows(u);
    if (u.reviewNotes.isNotEmpty) {
      details.add(MapEntry('Previous feedback', u.reviewNotes));
    }
    const prominentDetailLabels = [
      'Scholarship',
      'School',
      'Birthdate',
      'Email',
    ];
    final orderedDetails = [
      for (final label in prominentDetailLabels)
        for (final detail in details)
          if (detail.key == label) detail,
      ...details.where(
        (detail) => !prominentDetailLabels.contains(detail.key),
      ),
    ];

    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: _registrationAppBar(
        context,
        title: 'Registration',
        detail: true,
      ),
      body: ScrollConfiguration(
        behavior: const _NoStretchScrollBehavior(),
        child: ContentWidth(
          child: ListView(
            physics: const ClampingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(20, 16, 20, undecided ? 170 : 24),
            children: [
              AppCard(
                radius: 20,
                backgroundColor: context.colors.surface,
                borderColor: context.colors.border,
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    _identityAvatar(context),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            u.fullName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.colors.tabTitleText,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          StatusChip(
                            status == VerificationStatus.pending
                                ? 'Pending review'
                                : status.label,
                            color: status == VerificationStatus.pending
                                ? context.colors.warningText
                                : _statusColor(context, status),
                            bg: status == VerificationStatus.pending
                                ? context.colors.warningBg
                                : _statusBackground(context, status),
                            borderRadius: 12,
                            fontSize: 12,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              RegistrationIdPhotoSection(
                path: u.idPhotoPath,
                signedUrl: _idPhotoUrl,
                onOpen: _viewIdPhoto,
              ),
              const SizedBox(height: 12),
              AppCard(
                radius: 20,
                backgroundColor: context.colors.surface,
                borderColor: context.colors.border,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                child: Column(
                  children: [
                    for (var index = 0; index < orderedDetails.length; index++)
                      _detailRow(
                        orderedDetails[index].key == 'School'
                            ? 'University'
                            : orderedDetails[index].key,
                        orderedDetails[index].value,
                        divider: index > 0,
                      ),
                  ],
                ),
              ),
              if (undecided) ...[
                const SizedBox(height: 12),
                InfoBanner(
                  icon: AppIcons.warning,
                  message:
                      'Check the official scholarship roster. A declaration alone is not proof.',
                  backgroundColor: context.colors.warningBg,
                  borderColor: context.colors.goldTintBorder,
                  iconColor: context.colors.warningText,
                  textColor: context.colors.goldTintText,
                  leading: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: context.colors.avatarTint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      AppIcons.warning,
                      color: context.colors.warningText,
                      size: 19,
                    ),
                  ),
                  padding: const EdgeInsets.all(12),
                  borderRadius: 16,
                  fontSize: 13,
                ),
                const SizedBox(height: 8),
                Theme(
                  data: Theme.of(context).copyWith(
                    checkboxTheme: CheckboxThemeData(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                      side: BorderSide(
                          color: context.colors.signupProgressInactive),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  child: CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    controlAffinity: ListTileControlAffinity.leading,
                    visualDensity: VisualDensity.compact,
                    activeColor: context.colors.brand,
                    title: Text(
                      'I verified this scholar against the official scholarship roster',
                      style: TextStyle(
                        color: context.colors.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    value: _rosterChecked,
                    onChanged: _busy
                        ? null
                        : (value) =>
                            setState(() => _rosterChecked = value ?? false),
                  ),
                ),
                const SizedBox(height: 4),
                AppCard(
                  radius: 20,
                  backgroundColor: context.colors.surface,
                  borderColor: context.colors.border,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'NOTES (OPTIONAL)',
                        style: TextStyle(
                          color: context.colors.navInactive,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.96,
                        ),
                      ),
                      const SizedBox(height: 8),
                      AppTextField(
                        minLines: 2,
                        maxLines: 4,
                        controller: _notes,
                        style: TextStyle(
                          color: context.colors.tabTitleText,
                          fontSize: 14,
                          height: 1.4,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Add a note for the scholar',
                          hintStyle: TextStyle(
                            color: context.colors.hintContrast,
                            fontSize: 14,
                          ),
                          filled: true,
                          fillColor: context.colors.surface,
                          alignLabelWithHint: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                              color: context.colors.signupProgressInactive,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                              color: context.colors.signupProgressInactive,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                              color: context.colors.brand,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: context.colors.brand,
                  title: Text(
                    'Ask for a new selfie',
                    style: TextStyle(
                      color: context.colors.tabTitleText,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  value: _askForNewSelfie,
                  onChanged: _busy || !hasSelfie
                      ? null
                      : (value) => setState(() => _askForNewSelfie = value),
                ),
                if (!hasSelfie) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'A selfie is required before approval.',
                      style: TextStyle(
                        color: context.colors.navInactive,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
                if (status == VerificationStatus.pending) ...[
                  SecondaryButton(
                    label: 'Mark under review',
                    icon: AppIcons.eye,
                    foregroundColor: context.colors.brand,
                    iconColor: context.colors.brand,
                    minHeight: 52,
                    borderRadius: 18,
                    onPressed: _busy
                        ? null
                        : () => _decide(VerificationStatus.underReview),
                    loading: _busyStatus == VerificationStatus.underReview,
                  ),
                ],
              ],
              const SizedBox(height: 24),
              SectionLabel(
                'REVIEW HISTORY',
                labelColor: context.colors.textBody,
                fontSize: 11.5,
                letterSpacing: 1.2,
              ),
              const SizedBox(height: 8),
              FutureBuilder<List<Map<String, dynamic>>>(
                future: _history,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return AppCard(
                      radius: 22,
                      shadow: true,
                      child: Text(
                        'Review history could not be loaded.',
                        style: TextStyle(color: context.colors.textBody),
                      ),
                    );
                  }
                  if (!snapshot.hasData) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.data!.isEmpty) {
                    return AppCard(
                      radius: 22,
                      shadow: true,
                      child: Text(
                        'No review recorded yet.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: context.colors.textBody),
                      ),
                    );
                  }
                  return Column(
                    children: snapshot.data!.map((review) {
                      final reviewStatus = verificationStatusFrom(
                        review['decision'],
                      );
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: AppCard(
                          radius: 22,
                          shadow: true,
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              StatusChip(
                                reviewStatus.label,
                                color: _statusColor(context, reviewStatus),
                                bg: _statusBackground(context, reviewStatus),
                                borderRadius: 9,
                                fontSize: 11,
                                letterSpacing: .4,
                              ),
                              const SizedBox(height: 8),
                              _detailRow(
                                'Notes',
                                (review['notes'] ?? '').toString().isEmpty
                                    ? '—'
                                    : review['notes'].toString(),
                              ),
                              _detailRow(
                                  'Date', _historyDate(review['created_at'])),
                              _detailRow(
                                'Reviewer',
                                (review['reviewer_id'] ??
                                        'Scholar resubmission')
                                    .toString(),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: undecided
          ? SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PrimaryButton(
                      label: 'Approve',
                      minHeight: 56,
                      borderRadius: 18,
                      shadow: false,
                      backgroundColor: _canApprove(u, hasSelfie)
                          ? context.colors.brand
                          : context.colors.brandTint,
                      disabledBackgroundColor: context.colors.brandTint,
                      foregroundColor: context.colors.onPrimary,
                      disabledForegroundColor: context.colors.brandTintText,
                      fontSize: 16,
                      onPressed: _canApprove(u, hasSelfie)
                          ? () => _decide(VerificationStatus.approved)
                          : null,
                      loading: _busyStatus == VerificationStatus.approved,
                    ),
                    const SizedBox(height: 10),
                    Theme(
                      data: Theme.of(context).copyWith(
                        outlinedButtonTheme: OutlinedButtonThemeData(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: context.colors.surface,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            textStyle: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: SecondaryButton(
                              label: 'Request information',
                              foregroundColor: context.colors.brand,
                              borderColor:
                                  context.colors.receiptSecondaryBorder,
                              minHeight: 52,
                              borderRadius: 18,
                              onPressed: _busy
                                  ? null
                                  : () => _decide(VerificationStatus.needsInfo),
                              loading:
                                  _busyStatus == VerificationStatus.needsInfo,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: SecondaryButton(
                              label: 'Reject',
                              danger: true,
                              dangerTextColor:
                                  context.colors.dangerFeedbackText,
                              borderColor: context.colors.dangerBorder,
                              minHeight: 52,
                              borderRadius: 18,
                              onPressed: _busy
                                  ? null
                                  : () => _decide(VerificationStatus.rejected),
                              loading:
                                  _busyStatus == VerificationStatus.rejected,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            )
          : null,
    );
  }
}

String _statusLabel(VerificationStatus status) => status.label;

Color _statusColor(BuildContext context, VerificationStatus status) =>
    switch (status) {
      VerificationStatus.pending => context.colors.warningText,
      VerificationStatus.needsInfo => context.colors.infoRequiredText,
      VerificationStatus.underReview => context.colors.brand,
      VerificationStatus.approved => context.colors.successText,
      VerificationStatus.rejected => context.colors.dangerText,
    };

Color _statusBackground(BuildContext context, VerificationStatus status) =>
    switch (status) {
      VerificationStatus.pending => context.colors.warningBg,
      VerificationStatus.needsInfo => context.colors.infoRequiredBg,
      VerificationStatus.underReview => context.colors.brandTint,
      VerificationStatus.approved => context.colors.successBg,
      VerificationStatus.rejected => context.colors.dangerBg,
    };

class _NoStretchScrollBehavior extends MaterialScrollBehavior {
  const _NoStretchScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      child;
}
