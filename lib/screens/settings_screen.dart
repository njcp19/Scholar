import 'package:firebase_auth/firebase_auth.dart';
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
  Future<bool?> _askPassword(
    Future<void> Function(String password) onConfirm,
  ) {
    return showDialog<bool>(
      context: context,
      barrierColor: context.colors.dialogBarrier.withValues(alpha: .5),
      builder: (_) => _ConfirmPasswordDialog(onConfirm: onConfirm),
    );
  }

  Future<bool> _enableBiometricLogin() async {
    final state = context.read<AppState>();
    if (!state.fingerprintRegistered) {
      showMsg(context, 'Enable device biometrics first.', error: true);
      return false;
    }
    final confirmed = await _askPassword((password) async {
      await state.auth.signIn(email: state.user!.email, password: password);
      await state.enableBiometric(state.user!.email, password);
    });
    if (confirmed != true) return false;
    if (mounted) showMsg(context, 'Biometric login enabled.');
    return true;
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
                  _ThemeModeSetting(
                    themeMode: state.themeMode,
                    onChanged: state.setThemeMode,
                  ),
                ],
              ),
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

class _ConfirmPasswordDialog extends StatefulWidget {
  const _ConfirmPasswordDialog({required this.onConfirm});

  final Future<void> Function(String password) onConfirm;

  @override
  State<_ConfirmPasswordDialog> createState() => _ConfirmPasswordDialogState();
}

class _ConfirmPasswordDialogState extends State<_ConfirmPasswordDialog> {
  final _controller = TextEditingController();
  bool _obscurePassword = true;
  bool _checking = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_controller.text.isEmpty || _checking) return;
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      await widget.onConfirm(_controller.text);
      if (mounted) Navigator.pop(context, true);
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _error = switch (error.code) {
          'wrong-password' || 'invalid-credential' => 'Incorrect password.',
          _ => 'Could not confirm. Please try again.',
        };
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _error = 'Could not confirm. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ConfirmationDialogShell(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: colors.brandTint,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              AppIcons.lock,
              color: colors.brandTintText,
              size: 26,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Confirm your password',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'For your security, enter your password to continue.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.textBody,
              fontSize: 14,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 52,
            child: TextField(
              controller: _controller,
              autofocus: true,
              obscureText: _obscurePassword,
              maxLines: 1,
              enabled: !_checking,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _confirm(),
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 15,
              ),
              decoration: InputDecoration(
                hintText: 'Enter your password',
                hintStyle: TextStyle(
                  color: colors.hint,
                  fontSize: 15,
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                filled: true,
                fillColor: colors.surface,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: colors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: colors.brand, width: 1.5),
                ),
                disabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: colors.border),
                ),
                suffixIcon: IconButton(
                  onPressed: _checking
                      ? null
                      : () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                  tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                  icon: Icon(
                    _obscurePassword ? AppIcons.eye : AppIcons.eyeOff,
                    color: colors.textBody,
                    size: 20,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 16,
            width: double.infinity,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _error ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.errorBannerText,
                  fontSize: 12,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed:
                        _checking ? null : () => Navigator.pop(context, false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.primary,
                      side: BorderSide(color: colors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: const Text('Cancel'),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed:
                        _controller.text.isEmpty || _checking ? null : _confirm,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: _checking
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colors.onPrimary,
                            ),
                          )
                        : const Text('Confirm'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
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
        fontFamily: 'InterTitle',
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

class _ThemeModeSetting extends StatelessWidget {
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onChanged;

  const _ThemeModeSetting({
    required this.themeMode,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: colors.borderSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Icon(AppIcons.moon, color: colors.textBody, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Appearance',
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Follow your phone or choose a theme',
                      style: TextStyle(color: colors.textBody, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: ThemeMode.system, label: Text('System')),
              ButtonSegment(value: ThemeMode.light, label: Text('Light')),
              ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
            ],
            selected: {themeMode},
            onSelectionChanged: (selection) => onChanged(selection.first),
          ),
        ],
      ),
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
