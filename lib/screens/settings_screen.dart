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
              iconBackground: context.colors.avatarBackground,
              iconForeground: context.colors.accentGold,
              label: 'Funding account',
              subtitle: 'Account used to allocate funds',
              trailing: _profileChevron(),
              onTap: () => _openScreen(const FundingAccountScreen()),
              showDivider: true,
            ),
            ProfileRow(
              icon: AppIcons.award,
              iconBackground: context.colors.navPill,
              iconForeground: context.colors.brand,
              label: 'Scholarship Programs',
              subtitle: 'Manage options shown during Sign up',
              trailing: _profileChevron(),
              onTap: () => _openScreen(const ScholarshipProgramsScreen()),
              showDivider: true,
            ),
            ProfileRow(
              icon: AppIcons.clock,
              iconBackground: context.colors.borderSoft,
              iconForeground: context.colors.textBody,
              label: 'Activity log',
              subtitle: 'Review what happened in the system',
              trailing: _profileChevron(),
              onTap: () => _openScreen(const ActivityLogScreen()),
            ),
          ]
        : <Widget>[
            ProfileRow(
              icon: AppIcons.link,
              iconBackground: context.colors.avatarBackground,
              iconForeground: context.colors.accentGold,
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
                    iconBackground: context.colors.navPill,
                    iconForeground: context.colors.brand,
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
                    iconBackground: context.colors.borderSoft,
                    iconForeground: context.colors.textBody,
                    label: 'Biometric login',
                    subtitle: 'Sign in with device biometrics',
                    trailing: Switch(
                      value: state.biometricEnabled,
                      activeTrackColor: context.colors.brand,
                      activeThumbColor: context.colors.onPrimary,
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
                    iconBackground: context.colors.borderSoft,
                    iconForeground: context.colors.textBody,
                    label: 'Dark mode',
                    trailing: Switch(
                      value: isDark,
                      activeTrackColor: context.colors.brand,
                      activeThumbColor: context.colors.onPrimary,
                      onChanged: (enabled) => state.setThemeMode(
                        enabled ? ThemeMode.dark : ThemeMode.light,
                      ),
                    ),
                  ),
                ],
              ),
              if (!isAdmin) ...[
                const SizedBox(height: 10),
                Text(
                  'To retake your selfie, ask the administrator.',
                  style: TextStyle(
                    color: context.colors.receiptTextSecondary,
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
                    backgroundColor: context.colors.surface,
                    foregroundColor: context.colors.errorBannerText,
                    side: BorderSide(color: context.colors.dangerOutline),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: Text(
                    'Log out',
                    style: TextStyle(
                      color: context.colors.errorBannerText,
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

  Widget _profileChevron() => Icon(
        AppIcons.chevronRight,
        color: context.colors.receiptTextSecondary,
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
      borderColor: context.colors.border,
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          ProfileAvatar(
            key: const ValueKey('profile_hero_avatar'),
            user: user,
            size: 88,
            backgroundColor: isAdmin
                ? context.colors.avatarBackground
                : context.colors.navPill,
            initialsColor: isAdmin
                ? context.colors.warningText
                : context.colors.brandTintText,
            initialsFontSize: 32,
            initialsFontWeight: FontWeight.w700,
            initialsOverride: initials,
            borderColor: context.colors.balanceHeroEnd,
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
                StatusChip(
                  'Administrator',
                  color: context.colors.brandTintText,
                  bg: context.colors.navPill,
                  borderRadius: 10,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  fontSize: 12,
                  letterSpacing: 0,
                )
              else ...[
                if (verified)
                  StatusChip(
                    'Verified',
                    color: context.colors.successText,
                    bg: context.colors.receiptSuccessBg,
                    borderRadius: 10,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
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
        color: context.colors.navPill,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: context.colors.brandTintText,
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
        color: context.colors.receiptTextSecondary,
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
      borderColor: context.colors.border,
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
          SizedBox(
            height: 1,
            child: ColoredBox(color: context.colors.borderSoft),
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
            ? context.colors.successText
            : context.colors.receiptTextSecondary,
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
