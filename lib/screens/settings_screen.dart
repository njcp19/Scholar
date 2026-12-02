import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/app_icons.dart';
import '../widgets/shell_tab_controller.dart';
import '../widgets/widgets.dart';
import 'admin/admin_dashboard_screen.dart';
import 'admin/activity_log_screen.dart';
import 'admin/claims_monitor_screen.dart';
import 'admin/funding_account_screen.dart';
import 'admin/manage_scholars_screen.dart';
import 'admin/scholarship_programs_screen.dart';
import 'claims_screen.dart';
import 'fingerprint_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'linked_accounts_screen.dart';

class SettingsScreen extends StatefulWidget {
  final bool embedded;

  const SettingsScreen({super.key, this.embedded = false});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Future<String?> _askPassword() {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
        ),
        title: const Text('Confirm password'),
        content: TextField(
          controller: controller,
          obscureText: true,
          maxLines: 1,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Enter your password'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            style: TextButton.styleFrom(
              minimumSize: const Size(64, 52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            style: TextButton.styleFrom(
              minimumSize: const Size(64, 52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }

  Future<bool> _enableBiometricLogin() async {
    final state = context.read<AppState>();
    if (!state.fingerprintRegistered) {
      showMsg(context, 'Enable device biometrics first.', error: true);
      return false;
    }
    final password = await _askPassword();
    if (password == null || password.isEmpty) return false;
    try {
      await state.auth.signIn(email: state.user!.email, password: password);
      await state.enableBiometric(state.user!.email, password);
      if (mounted) showMsg(context, 'Biometric login enabled.');
      return true;
    } catch (_) {
      if (mounted) showMsg(context, 'Incorrect password.', error: true);
      return false;
    }
  }

  Future<void> _openScreen(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  Future<void> _navigate(int index, bool isAdmin) async {
    if (widget.embedded) {
      context.read<ShellTabController>().select(index);
      return;
    }
    if (isAdmin) {
      switch (index) {
        case 0:
          await _openScreen(const AdminDashboardScreen());
        case 1:
          await _openScreen(const ClaimsMonitorScreen());
        case 2:
          await _openScreen(const ManageScholarsScreen());
      }
    } else {
      switch (index) {
        case 0:
          await _openScreen(const HomeScreen());
        case 1:
          await _openScreen(const HistoryScreen());
        case 2:
          await _openScreen(const ClaimsScreen());
      }
    }
  }

  Widget _navigation(bool isAdmin) {
    return AppBottomNav(
      currentIndex: 3,
      items: isAdmin ? AppBottomNavItems.admin : AppBottomNavItems.scholar,
      onTap: (index) => _navigate(index, isAdmin),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final user = state.user;
    final isAdmin = user?.role == UserRole.admin;
    final isVerifiedScholar =
        user?.verificationStatus == VerificationStatus.approved;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final roleRows = isAdmin
        ? <Widget>[
            ProfileRow(
              icon: AppIcons.bankAccount,
              iconBackground: const Color(0xFFFFF3D6),
              iconForeground: const Color(0xFF8A5A00),
              label: 'Funding account',
              subtitle: 'Account used to allocate funds',
              trailing: _profileChevron(),
              onTap: () => _openScreen(const FundingAccountScreen()),
              showDivider: true,
            ),
            ProfileRow(
              icon: AppIcons.award,
              iconBackground: const Color(0xFFE8F0FB),
              iconForeground: const Color(0xFF1E5AA8),
              label: 'Scholarship Programs',
              subtitle: 'Manage options shown during Sign up',
              trailing: _profileChevron(),
              onTap: () => _openScreen(const ScholarshipProgramsScreen()),
              showDivider: true,
            ),
            ProfileRow(
              icon: AppIcons.clock,
              iconBackground: const Color(0xFFEEF1F6),
              iconForeground: const Color(0xFF4A5568),
              label: 'Activity log',
              subtitle: 'Review what happened in the system',
              trailing: _profileChevron(),
              onTap: () => _openScreen(const ActivityLogScreen()),
            ),
          ]
        : <Widget>[
            ProfileRow(
              icon: AppIcons.link,
              iconBackground: const Color(0xFFFFF3D6),
              iconForeground: const Color(0xFF8A5A00),
              label: 'Linked accounts',
              subtitle: 'Accounts you withdraw your allowance to',
              trailing: _profileChevron(),
              onTap: () => _openScreen(const LinkedAccountsScreen()),
            ),
          ];

    return Scaffold(
      backgroundColor: context.colors.background,
      body: SafeArea(
        bottom: false,
        child: ScrollConfiguration(
          behavior: const _ProfileScrollBehavior(),
          child: ListView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 92),
            children: [
              const TabTitle(title: 'Profile'),
              const SizedBox(height: 14),
              ProfileIdentityCard(
                user: user,
                isAdmin: isAdmin,
                verified: isVerifiedScholar,
              ),
              const SizedBox(height: 14),
              ProfileSectionLabel(isAdmin ? 'ADMINISTRATION' : 'WALLET'),
              const SizedBox(height: 8),
              ProfileListCard(children: roleRows),
              const SizedBox(height: 14),
              const ProfileSectionLabel('ACCOUNT'),
              const SizedBox(height: 8),
              ProfileListCard(
                children: [
                  ProfileRow(
                    icon: AppIcons.fingerprint,
                    iconBackground: const Color(0xFFE8F0FB),
                    iconForeground: const Color(0xFF1E5AA8),
                    label: 'Biometric confirmation',
                    subtitle: isAdmin
                        ? 'Used to confirm disbursing and cancelling payouts'
                        : 'Used to confirm allowance payouts',
                    trailing: _OnOffValue(
                      value: state.fingerprintRegistered,
                    ),
                    onTap: () => _openScreen(const FingerprintScreen()),
                    showDivider: true,
                  ),
                  ProfileRow(
                    icon: AppIcons.lock,
                    iconBackground: const Color(0xFFEEF1F6),
                    iconForeground: const Color(0xFF4A5568),
                    label: 'Biometric login',
                    subtitle: 'Sign in with device biometrics',
                    trailing: Switch(
                      value: state.biometricEnabled,
                      activeTrackColor: const Color(0xFF1E5AA8),
                      activeThumbColor: Colors.white,
                      onChanged: (enabled) async {
                        if (enabled) {
                          final ok = await _enableBiometricLogin();
                          if (!ok && mounted) setState(() {});
                        } else {
                          await state.disableBiometric();
                          if (!context.mounted) return;
                          showMsg(context, 'Biometric login turned off.');
                        }
                      },
                    ),
                    showDivider: true,
                  ),
                  ProfileRow(
                    icon: AppIcons.moon,
                    iconBackground: const Color(0xFFEEF1F6),
                    iconForeground: const Color(0xFF4A5568),
                    label: 'Dark mode',
                    trailing: Switch(
                      value: isDark,
                      activeTrackColor: const Color(0xFF1E5AA8),
                      activeThumbColor: Colors.white,
                      onChanged: (enabled) => state.setThemeMode(
                        enabled ? ThemeMode.dark : ThemeMode.light,
                      ),
                    ),
                  ),
                ],
              ),
              if (!isAdmin) ...[
                const SizedBox(height: 10),
                const Text(
                  'To retake your selfie, ask the administrator.',
                  style: TextStyle(
                    color: Color(0xFF5B6678),
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                height: 52,
                child: OutlinedButton(
                  onPressed: () => confirmLogout(context),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFFA32117),
                    side: const BorderSide(color: Color(0xFFF0B8B2)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: const Text(
                    'Log out',
                    style: TextStyle(
                      color: Color(0xFFA32117),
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
      bottomNavigationBar: widget.embedded ? null : _navigation(isAdmin),
    );
  }

  Widget _profileChevron() => const Icon(
        AppIcons.chevronRight,
        color: Color(0xFF5B6678),
        size: 20,
      );
}

class ProfileIdentityCard extends StatelessWidget {
  final AppUser? user;
  final bool isAdmin;
  final bool verified;

  const ProfileIdentityCard({
    super.key,
    required this.user,
    required this.isAdmin,
    required this.verified,
  });

  @override
  Widget build(BuildContext context) {
    final programName = user?.scholarshipName.trim() ?? '';
    final initials = isAdmin
        ? (user?.fullName.trim().isNotEmpty == true
            ? user!.fullName.trim()[0].toUpperCase()
            : '?')
        : user?.initials ?? '?';

    return AppCard(
      radius: 28,
      shadow: false,
      backgroundColor: context.colors.surface,
      borderColor: const Color(0xFFE3E8EF),
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          ProfileAvatar(
            key: const ValueKey('profile_hero_avatar'),
            user: user,
            size: 88,
            backgroundColor:
                isAdmin ? const Color(0xFFFFF3D6) : const Color(0xFFE8F0FB),
            initialsColor:
                isAdmin ? const Color(0xFF7A4E00) : const Color(0xFF174A8C),
            initialsFontSize: 32,
            initialsFontWeight: FontWeight.w700,
            initialsOverride: initials,
            borderColor: const Color(0xFFDDA33B),
            borderWidth: 3,
          ),
          const SizedBox(height: 12),
          Text(
            user?.fullName ?? 'Scholar',
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: context.colors.textPrimary,
              fontSize: 19,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            user?.email ?? '',
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: context.colors.textBody,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              if (isAdmin)
                const StatusChip(
                  'Administrator',
                  color: Color(0xFF174A8C),
                  bg: Color(0xFFE8F0FB),
                  borderRadius: 10,
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  fontSize: 12,
                  letterSpacing: 0,
                )
              else ...[
                if (verified)
                  const StatusChip(
                    'Verified',
                    color: Color(0xFF0F6B45),
                    bg: Color(0xFFE3F6EC),
                    borderRadius: 10,
                    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    fontSize: 12,
                    letterSpacing: 0,
                  ),
                if (programName.isNotEmpty) _ProfileProgramChip(programName),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _ProfileProgramChip extends StatelessWidget {
  final String label;

  const _ProfileProgramChip(this.label);

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width - 100,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F0FB),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Color(0xFF174A8C),
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class ProfileSectionLabel extends StatelessWidget {
  final String label;

  const ProfileSectionLabel(this.label, {super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: TextStyle(
        color: Theme.of(context).brightness == Brightness.dark
            ? context.colors.textBody
            : const Color(0xFF5B6678),
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.72,
      ),
    );
  }
}

class ProfileListCard extends StatelessWidget {
  final List<Widget> children;

  const ProfileListCard({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      radius: 22,
      shadow: false,
      backgroundColor: context.colors.surface,
      borderColor: const Color(0xFFE3E8EF),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: Column(children: children),
    );
  }
}

class ProfileRow extends StatelessWidget {
  final IconData icon;
  final Color iconBackground;
  final Color iconForeground;
  final String label;
  final String? subtitle;
  final Widget trailing;
  final VoidCallback? onTap;
  final bool showDivider;

  const ProfileRow({
    super.key,
    required this.icon,
    required this.iconBackground,
    required this.iconForeground,
    required this.label,
    this.subtitle,
    required this.trailing,
    this.onTap,
    this.showDivider = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: iconBackground,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Icon(icon, color: iconForeground, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.colors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.colors.textBody,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  trailing,
                ],
              ),
            ),
          ),
        ),
        if (showDivider)
          const SizedBox(
            height: 1,
            child: ColoredBox(color: Color(0xFFEEF1F6)),
          ),
      ],
    );
  }
}

class _OnOffValue extends StatelessWidget {
  final bool value;

  const _OnOffValue({required this.value});

  @override
  Widget build(BuildContext context) {
    return Text(
      value ? 'On' : 'Off',
      style: TextStyle(
        color: value
            ? const Color(0xFF0F6B45)
            : Theme.of(context).brightness == Brightness.dark
                ? context.colors.textBody
                : const Color(0xFF5B6678),
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _ProfileScrollBehavior extends MaterialScrollBehavior {
  const _ProfileScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      child;
}
