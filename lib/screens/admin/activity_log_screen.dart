import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_icons.dart';
import '../../widgets/widgets.dart';

class ActivityLogScreen extends StatefulWidget {
  const ActivityLogScreen({super.key});

  @override
  State<ActivityLogScreen> createState() => _ActivityLogScreenState();
}

class _ActivityLogScreenState extends State<ActivityLogScreen> {
  static const _recordLimit = 200;
  static const _allFilter = 'all';
  static const _cancelledFilter = 'cancelled';

  List<AllowanceClaim> _claims = [];
  bool _loading = true;
  String? _error;
  String _selectedFilter = _allFilter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final claims = await context
          .read<AppState>()
          .wallet
          .getAllClaims(limit: _recordLimit);
      if (!mounted) return;
      setState(() {
        _claims = claims;
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _claims = [];
        _error = 'Could not load activity. Please try again.';
        _loading = false;
      });
    }
  }

  Future<void> _retry() async {
    setState(() => _loading = true);
    await _load();
  }

  List<_ActivityEvent> get _events {
    final events = <_ActivityEvent>[];
    for (final claim in _claims) {
      events.add(
        _ActivityEvent(
          claim: claim,
          kind: _ActivityKind.issued,
          timestamp: claim.issuedAt?.toLocal(),
        ),
      );
      if (claim.isReceived) {
        events.add(
          _ActivityEvent(
            claim: claim,
            kind: _ActivityKind.received,
            timestamp: claim.claimedAt?.toLocal(),
          ),
        );
      }
      if (claim.isVoided) {
        events.add(
          _ActivityEvent(
            claim: claim,
            kind: _ActivityKind.cancelled,
            timestamp: claim.issuedAt?.toLocal(),
          ),
        );
      }
    }
    events.sort((a, b) {
      final aTime = a.timestamp;
      final bTime = b.timestamp;
      if (aTime == null) return bTime == null ? 0 : 1;
      if (bTime == null) return -1;
      final timeOrder = bTime.compareTo(aTime);
      if (timeOrder != 0) return timeOrder;
      return a.kind.index.compareTo(b.kind.index);
    });
    return events;
  }

  Map<String, _ActivityMonth> _groupEvents(List<_ActivityEvent> events) {
    final groups = <String, _ActivityMonth>{};
    for (final event in events) {
      final date = event.timestamp;
      final key =
          date == null ? 'unavailable' : DateFormat('yyyy-MM').format(date);
      groups.putIfAbsent(
        key,
        () => _ActivityMonth(
          label: date == null
              ? 'DATE UNAVAILABLE'
              : DateFormat('MMMM yyyy').format(date).toUpperCase(),
          events: [],
        ),
      );
      groups[key]!.events.add(event);
    }
    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final allEvents = _events;
    final events = _selectedFilter == _cancelledFilter
        ? allEvents
            .where((event) => event.kind == _ActivityKind.cancelled)
            .toList()
        : allEvents;
    final groups = _groupEvents(events);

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
                color: context.colors.textPrimary,
                size: 21,
              ),
            ),
          ),
        ),
        actions: const [SizedBox(width: 64)],
        title: Text(
          'Activity Log',
          style: TextStyle(
            color: context.colors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
            child: Text(
              'Read-only record of payouts',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.colors.textBody,
                fontSize: 13,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Row(
              children: [
                _filterChip(_allFilter, 'All'),
                const SizedBox(width: 8),
                _filterChip(_cancelledFilter, 'Cancelled'),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? _loadingContent(context)
                : _error != null
                    ? _errorContent()
                    : events.isEmpty
                        ? _emptyContent(
                            caption: _selectedFilter == _cancelledFilter
                                ? 'No cancelled payouts.'
                                : 'Payout activity will appear here.',
                          )
                        : _activityContent(groups),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String value, String label) {
    final selected = _selectedFilter == value;
    return Material(
      color: selected ? context.colors.brand : context.colors.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: () => setState(() => _selectedFilter = value),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? context.colors.brand : context.colors.border,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: selected
                  ? context.colors.onPrimary
                  : context.colors.textPrimary,
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _loadingContent(BuildContext context) {
    final colors = context.colors;
    return AppSkeletonizer(
      enabled: true,
      reduceMotion: MediaQuery.disableAnimationsOf(context),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        children: [
          Container(
            width: 130,
            height: 14,
            color: colors.borderSoft,
          ),
          const SizedBox(height: 10),
          Divider(height: 1, thickness: 1, color: colors.borderSoft),
          for (var index = 0; index < 3; index++) ...[
            _skeletonRow(context),
            if (index < 2)
              Divider(height: 1, thickness: 1, color: colors.borderSoft),
          ],
        ],
      ),
    );
  }

  Widget _skeletonRow(BuildContext context) {
    final color = context.colors.borderSoft;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(width: 150, height: 16, color: color),
                const SizedBox(height: 8),
                Container(width: 220, height: 13, color: color),
                const SizedBox(height: 5),
                Container(width: 120, height: 13, color: color),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorContent() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      children: [
        ErrorCard(
          message: 'Could not load activity.\n$_error',
          onRetry: _retry,
        ),
      ],
    );
  }

  Widget _emptyContent({required String caption}) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: context.colors.brandTint,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                AppIcons.receipt,
                color: context.colors.brand,
                size: 28,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No activity yet',
              style: TextStyle(
                color: context.colors.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              caption,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.colors.textBody,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 10),
            _footer(),
          ],
        ),
      ),
    );
  }

  Widget _activityContent(Map<String, _ActivityMonth> groups) {
    final cancelledOnly = _selectedFilter == _cancelledFilter;
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        if (_claims.length == _recordLimit)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: Text(
              'Showing the latest 200 records.',
              style: TextStyle(
                color: context.colors.textBody,
                fontSize: 12,
              ),
            ),
          ),
        for (final month in groups.values) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Text(
              '${month.label} - ${month.events.length} '
              '${cancelledOnly ? 'CANCELLED' : month.events.length == 1 ? 'ACTIVITY' : 'ACTIVITIES'}',
              style: TextStyle(
                color: context.colors.textBody,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: .72,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: AppCard(
              radius: 22,
              shadow: false,
              backgroundColor: context.colors.surface,
              borderColor: context.colors.border,
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 4,
              ),
              child: Column(
                children: [
                  for (var index = 0; index < month.events.length; index++) ...[
                    if (index > 0)
                      Divider(height: 1, color: context.colors.borderSoft),
                    _eventRow(context, month.events[index]),
                  ],
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: _footer(),
        ),
      ],
    );
  }

  Widget _footer() {
    return Text(
      'Cancelled payouts return to the fund and the program budget. '
      'They stay here as a record and cannot be changed.',
      style: TextStyle(
        color: context.colors.textBody,
        fontSize: 12,
        height: 1.5,
      ),
    );
  }

  Widget _eventRow(BuildContext context, _ActivityEvent event) {
    final colors = context.colors;
    final details = event.details;
    final payoutDate = event.timestamp == null
        ? null
        : '${event.kind == _ActivityKind.received ? 'Received' : 'Payout date'}: '
            '${DateFormat('MMM d, h:mm a').format(event.timestamp!)}';
    final isCancelled = event.kind == _ActivityKind.cancelled;
    final statusColor = isCancelled
        ? colors.errorBannerText
        : details.foregroundColor(colors);
    final statusBackground =
        isCancelled ? colors.dangerBg : details.backgroundColor(colors);

    return Padding(
      key:
          isCancelled ? ValueKey('activity-cancelled-${event.claim.id}') : null,
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: statusBackground,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: Icon(
              isCancelled ? AppIcons.cancel : details.icon,
              color: statusColor,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        event.claim.scholarName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 108,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          'PHP ${fmtPhp(event.claim.amount)}',
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            color: isCancelled
                                ? colors.textDisabled
                                : colors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            decoration: isCancelled
                                ? TextDecoration.lineThrough
                                : TextDecoration.none,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (payoutDate != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    payoutDate,
                    style: TextStyle(
                      color: colors.textBody,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                StatusChip(
                  isCancelled ? 'Cancelled' : details.title,
                  color: statusColor,
                  bg: statusBackground,
                ),
                if (event.kind == _ActivityKind.received) ...[
                  const SizedBox(height: 6),
                  Text(
                    details.subtitle(event.claim),
                    style: TextStyle(
                      color: colors.textBody,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum _ActivityKind { issued, received, cancelled }

class _ActivityEvent {
  const _ActivityEvent({
    required this.claim,
    required this.kind,
    required this.timestamp,
  });

  final AllowanceClaim claim;
  final _ActivityKind kind;
  final DateTime? timestamp;

  _ActivityDetails get details => switch (kind) {
        _ActivityKind.issued => const _ActivityDetails(
            title: 'Payout issued',
            icon: AppIcons.qrCode,
            colorKind: _ActivityColorKind.brand,
          ),
        _ActivityKind.received => const _ActivityDetails(
            title: 'Payout received',
            icon: AppIcons.checkCircle,
            colorKind: _ActivityColorKind.success,
          ),
        _ActivityKind.cancelled => const _ActivityDetails(
            title: 'Payout cancelled',
            icon: AppIcons.cancel,
            colorKind: _ActivityColorKind.danger,
          ),
      };
}

enum _ActivityColorKind { brand, success, danger }

class _ActivityDetails {
  const _ActivityDetails({
    required this.title,
    required this.icon,
    required this.colorKind,
  });

  final String title;
  final IconData icon;
  final _ActivityColorKind colorKind;

  String subtitle(AllowanceClaim claim) => switch (colorKind) {
        _ActivityColorKind.brand =>
          '${claim.batchTitle} · ${claim.scholarName}',
        _ActivityColorKind.success =>
          '${claim.scholarName} · confirmed with device biometrics',
        _ActivityColorKind.danger =>
          '${claim.scholarName} · ${claim.batchTitle}',
      };

  Color backgroundColor(AppColors colors) => switch (colorKind) {
        _ActivityColorKind.brand => colors.brandTint,
        _ActivityColorKind.success => colors.successBg,
        _ActivityColorKind.danger => colors.dangerBg,
      };

  Color foregroundColor(AppColors colors) => switch (colorKind) {
        _ActivityColorKind.brand => colors.brand,
        _ActivityColorKind.success => colors.successText,
        _ActivityColorKind.danger => colors.errorBannerText,
      };
}

class _ActivityMonth {
  const _ActivityMonth({required this.label, required this.events});

  final String label;
  final List<_ActivityEvent> events;
}
