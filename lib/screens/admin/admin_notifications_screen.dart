import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/models.dart';
import '../../widgets/app_icons.dart';
import '../../widgets/widgets.dart';

class AdminNotificationsScreen extends StatelessWidget {
  final List<AppUser> registrations;
  final VoidCallback onRegistrationTap;

  const AdminNotificationsScreen({
    super.key,
    required this.registrations,
    required this.onRegistrationTap,
  });

  bool _isToday(DateTime first, DateTime second) {
    final firstLocal = first.toLocal();
    final secondLocal = second.toLocal();
    return firstLocal.year == secondLocal.year &&
        firstLocal.month == secondLocal.month &&
        firstLocal.day == secondLocal.day;
  }

  Widget _registrationRow(AppUser registration, {required bool isToday}) {
    final createdAt = registration.createdAt?.toLocal();
    final time = createdAt == null
        ? ''
        : isToday
            ? DateFormat('h:mm a').format(createdAt)
            : DateFormat('MMM d').format(createdAt);
    final studentId = registration.studentNumber?.trim();
    final course = registration.program?.trim();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('admin-notification-${registration.id}'),
        onTap: onRegistrationTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F0FB),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  AppIcons.user,
                  color: Color(0xFF1E5AA8),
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
                            'New registration',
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
                      '${registration.fullName} registered. '
                      '${studentId == null || studentId.isEmpty ? '—' : studentId} - '
                      '${course == null || course.isEmpty ? '—' : course}',
                      style: const TextStyle(
                        color: Color(0xFF4A5568),
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF1D0),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'Waiting for verification',
                        style: TextStyle(
                          color: Color(0xFF7A4E00),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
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

  Widget _registrationGroup(
    String label,
    List<AppUser> items, {
    required bool isToday,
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
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var index = 0; index < items.length; index++) ...[
                if (index > 0)
                  const Divider(height: 1, color: Color(0xFFEEF1F6)),
                _registrationRow(items[index], isToday: isToday),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _header(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
      child: SizedBox(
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
                color: Colors.white,
                shape: const CircleBorder(
                  side: BorderSide(color: Color(0xFFE3E8EF)),
                ),
                child: IconButton(
                  tooltip: 'Close notifications',
                  onPressed: () => Navigator.pop(context),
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
    );
  }

  Widget _footer() {
    return const Text(
      'Tap a registration to open Registration verification. '
      'Notifications never contain QR codes.',
      style: TextStyle(
        color: Color(0xFF5B6678),
        fontSize: 12,
        height: 1.5,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = registrations
        .where(
          (registration) =>
              registration.createdAt != null &&
              _isToday(registration.createdAt!, now),
        )
        .toList();
    final earlier = registrations
        .where(
          (registration) =>
              registration.createdAt == null ||
              !_isToday(registration.createdAt!, now),
        )
        .toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: SafeArea(
        child: Column(
          children: [
            _header(context),
            Expanded(
              child: registrations.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                      child: Column(
                        children: [
                          const Expanded(
                            child: Center(child: NotificationsEmptyState()),
                          ),
                          const SizedBox(height: 12),
                          _footer(),
                        ],
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                      children: [
                        if (today.isNotEmpty)
                          _registrationGroup(
                            'TODAY',
                            today,
                            isToday: true,
                          ),
                        if (today.isNotEmpty && earlier.isNotEmpty)
                          const SizedBox(height: 16),
                        if (earlier.isNotEmpty)
                          _registrationGroup(
                            'EARLIER',
                            earlier,
                            isToday: false,
                          ),
                        const SizedBox(height: 12),
                        _footer(),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
