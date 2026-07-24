import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:url_launcher/url_launcher.dart';

import '../constants/borrow_lend_reminder.dart';
import '../constants/faq_content.dart';
import '../constants/support_contact.dart';
import '../services/app_install_service.dart';
import '../services/app_lock_service.dart';
import '../services/backup_service.dart';
import '../services/google_drive_backup_service.dart';
import '../services/locale_service.dart';
import '../services/notification_preferences_service.dart';
import '../services/payment_app_monitor_service.dart';
import '../services/profile_service.dart';
import '../services/report_notification_service.dart';
import '../services/theme_service.dart';
import '../services/transaction_repository.dart';
import '../l10n/app_strings_scope.dart';
import '../models/app_language.dart';
import '../widgets/rupeeradar_logo.dart';
import 'feedback_portal_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.notificationAccessEnabled,
    required this.onOpenNotificationSettings,
  });

  final bool notificationAccessEnabled;
  final VoidCallback onOpenNotificationSettings;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _profileService = ProfileService.instance;
  final _localeService = LocaleService.instance;
  final _themeService = ThemeService.instance;
  final _lockService = AppLockService.instance;
  final _notifPrefs = NotificationPreferencesService.instance;
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  DateTime? _installDate;
  DateTime? _selectedDob;

  bool _biometricAvailable = false;
  bool _usageAccessEnabled = false;
  bool _editing = false;
  bool _backupBusy = false;

  @override
  void initState() {
    super.initState();
    _nameController.text = _profileService.name;
    _emailController.text = _profileService.email;
    _selectedDob = _profileService.dateOfBirth;
    _editing = false;
    _profileService.addListener(_onProfileChanged);
    _localeService.addListener(_onLocaleChanged);
    _themeService.addListener(_onThemeChanged);
    _lockService.addListener(_onLockChanged);
    _notifPrefs.addListener(_onNotifPrefsChanged);
    _loadInstallDate();
    _checkBiometric();
    _checkUsageAccess();
  }

  void _onNotifPrefsChanged() {
    if (mounted) setState(() {});
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  void _onThemeChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _checkUsageAccess() async {
    final enabled = await PaymentAppMonitorService.instance.isUsageAccessGranted();
    if (mounted) setState(() => _usageAccessEnabled = enabled);
  }

  Future<void> _openUsageSettings() async {
    await PaymentAppMonitorService.instance.openUsageAccessSettings();
    await Future<void>.delayed(const Duration(seconds: 1));
    await _checkUsageAccess();
    if (_usageAccessEnabled) {
      await PaymentAppMonitorService.instance.startMonitoring();
    }
  }

  Future<void> _checkBiometric() async {
    final available = await _lockService.canUseBiometric();
    if (mounted) setState(() => _biometricAvailable = available);
  }

  Future<void> _loadInstallDate() async {
    final date = await AppInstallService.instance.getInstallTime();
    if (mounted) setState(() => _installDate = date);
  }

  void _onProfileChanged() {
    _nameController.text = _profileService.name;
    _emailController.text = _profileService.email;
    _selectedDob = _profileService.dateOfBirth;
    if (_profileService.isSetupComplete && _editing) {
      _editing = false;
    }
    if (mounted) setState(() {});
  }

  void _onLockChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _pickLanguage() async {
    final picked = await showModalBottomSheet<AppLanguage>(
      context: context,
      showDragHandle: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.45,
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Text(
                  context.s.selectLanguage,
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: AppLanguage.values.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (ctx, index) {
                    final lang = AppLanguage.values[index];
                    final selected = lang == _localeService.language;
                    return ListTile(
                      dense: true,
                      selected: selected,
                      title: Text(lang.label),
                      trailing: selected
                          ? Icon(
                              Icons.check,
                              color: Theme.of(ctx).colorScheme.primary,
                            )
                          : null,
                      onTap: () => Navigator.pop(ctx, lang),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );

    if (picked != null) {
      await _localeService.setLanguage(picked);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.s.languageSetTo(picked.label))),
        );
      }
    }
  }

  @override
  void dispose() {
    _profileService.removeListener(_onProfileChanged);
    _localeService.removeListener(_onLocaleChanged);
    _themeService.removeListener(_onThemeChanged);
    _lockService.removeListener(_onLockChanged);
    _notifPrefs.removeListener(_onNotifPrefsChanged);
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _openHelpCenter() async {
    final uri = Uri.parse(
      'mailto:${SupportContact.email}?subject=${Uri.encodeComponent('RupeeRadar Help')}',
    );
    final ok = await launchUrl(uri);
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Email us at ${SupportContact.email}')),
      );
    }
  }

  Future<void> _updateReportPref(Future<void> Function() update) async {
    await update();
    await ReportNotificationService.instance.syncSchedules();
  }

  Future<void> _pickDateOfBirth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDob ?? DateTime(now.year - 25, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: 'Select date of birth',
    );
    if (picked != null && mounted) {
      setState(() => _selectedDob = picked);
    }
  }

  Future<void> _saveProfile() async {
    await _profileService.saveProfile(
      name: _nameController.text,
      email: _emailController.text,
      dateOfBirth: _selectedDob,
    );
    if (!mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _nameController.text = _profileService.name;
      _emailController.text = _profileService.email;
      _selectedDob = _profileService.dateOfBirth;
      _editing = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.s.profileUpdated)),
    );
  }

  Future<String?> _promptForPin({required String title, bool confirm = false}) async {
    final pinController = TextEditingController();
    final confirmController = TextEditingController();
    String? error;

    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: pinController,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'PIN (4–6 digits)',
                  border: OutlineInputBorder(),
                ),
              ),
              if (confirm) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: confirmController,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Confirm PIN',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(error!, style: TextStyle(color: Theme.of(ctx).colorScheme.error, fontSize: 12)),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final pin = pinController.text.trim();
                if (pin.length < 4 || pin.length > 6 || int.tryParse(pin) == null) {
                  setDialogState(() => error = 'Enter a 4–6 digit PIN');
                  return;
                }
                if (confirm && pin != confirmController.text.trim()) {
                  setDialogState(() => error = 'PINs do not match');
                  return;
                }
                Navigator.pop(ctx, pin);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    pinController.dispose();
    confirmController.dispose();
    return result;
  }

  Future<void> _toggleAppLock(bool value) async {
    if (value) {
      final pin = await _promptForPin(title: 'Set App Lock PIN', confirm: true);
      if (pin == null) return;
      await _lockService.setPin(pin);
      await _lockService.setEnabled(true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('App lock enabled')),
        );
      }
      return;
    }

    if (_lockService.hasPin) {
      final pin = await _promptForPin(title: 'Enter PIN to disable lock');
      if (pin == null || !_lockService.verifyPin(pin)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Incorrect PIN')),
          );
        }
        return;
      }
    }
    await _lockService.setEnabled(false);
  }

  Future<void> _changePin() async {
    final current = await _promptForPin(title: 'Enter current PIN');
    if (current == null || !_lockService.verifyPin(current)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Incorrect PIN')),
        );
      }
      return;
    }
    final newPin = await _promptForPin(title: 'Set new PIN', confirm: true);
    if (newPin == null) return;
    await _lockService.setPin(newPin);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PIN updated')),
      );
    }
  }

  Future<void> _backupToDrive() async {
    if (_backupBusy) return;
    setState(() => _backupBusy = true);
    final result = await GoogleDriveBackupService.instance.backupNow();
    await BackupService.instance.loadMeta();
    if (!mounted) return;
    setState(() => _backupBusy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        duration: Duration(seconds: result.isSuccess ? 3 : 4),
      ),
    );
  }

  Future<void> _restoreFromDrive() async {
    if (_backupBusy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore from Google Drive?'),
        content: const Text(
          'This replaces transactions, profile, budgets, and preferences on this device '
          'with the backup saved in your Google Drive.\n\n'
          'App lock PIN is not restored. Your data stays in your Drive only.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _backupBusy = true);
    final result = await GoogleDriveBackupService.instance.restoreNow();
    await BackupService.instance.loadMeta();
    if (!mounted) return;
    setState(() => _backupBusy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        duration: Duration(seconds: result.isSuccess ? 3 : 4),
      ),
    );
  }

  Future<void> _disconnectDrive() async {
    await GoogleDriveBackupService.instance.signOut();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Disconnected from Google Drive')),
    );
  }

  String _backupStatusSubtitle() {
    final meta = BackupService.instance;
    final account =
        GoogleDriveBackupService.instance.currentAccount?.email ?? meta.lastBackupAccount;
    final last = meta.lastBackupAt;
    if (last == null) {
      return account == null
          ? 'Saves name, email, birthday, and transactions to Drive'
          : 'Connected as $account — not backed up yet';
    }
    final when = DateFormat('dd MMM yyyy, hh:mm a').format(last);
    if (account == null || account.isEmpty) return 'Last backup: $when';
    return 'Last backup: $when\n$account';
  }

  String get _handle {
    // Match profile mock: brand sub-label under the name.
    final email = _profileService.email.trim();
    if (email.isNotEmpty) {
      final local = email.split('@').first;
      if (local.isNotEmpty) return local;
    }
    return 'RupeeRadar';
  }

  String get _appearanceLabel {
    final s = context.s;
    return switch (_themeService.themeMode) {
      ThemeMode.light => s.light,
      ThemeMode.dark => s.dark,
      ThemeMode.system => s.system,
    };
  }

  Future<void> _pickAppearance() async {
    final s = context.s;
    final picked = await showModalBottomSheet<ThemeMode>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.light_mode_outlined),
                title: Text(s.light),
                trailing: _themeService.themeMode == ThemeMode.light
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(ctx, ThemeMode.light),
              ),
              ListTile(
                leading: const Icon(Icons.dark_mode_outlined),
                title: Text(s.dark),
                trailing: _themeService.themeMode == ThemeMode.dark
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(ctx, ThemeMode.dark),
              ),
              ListTile(
                leading: const Icon(Icons.brightness_auto_outlined),
                title: Text(s.system),
                trailing: _themeService.themeMode == ThemeMode.system
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(ctx, ThemeMode.system),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
    if (picked != null) await _themeService.setThemeMode(picked);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final theme = Theme.of(context);
    final brand = RupeeRadarLogo.brandBlue;
    final count = TransactionRepository.instance.transactionCount();
    final installLabel = _installDate == null
        ? s.loading
        : DateFormat('dd MMM yyyy').format(_installDate!);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        const _KnowMeBetterCard(),
        const SizedBox(height: 14),
        if (_editing)
          _EditProfileCard(
            nameController: _nameController,
            emailController: _emailController,
            selectedDob: _selectedDob,
            onPickDob: _pickDateOfBirth,
            onClearDob: () => setState(() => _selectedDob = null),
            onSave: _saveProfile,
            onCancel: () => setState(() {
              _nameController.text = _profileService.name;
              _emailController.text = _profileService.email;
              _selectedDob = _profileService.dateOfBirth;
              _editing = false;
            }),
          )
        else
          _ProfileHeroCard(
            name: _profileService.name.isEmpty ? 'RupeeRadar User' : _profileService.name,
            handle: _handle,
            installLabel: installLabel,
            transactionCount: count,
            trackingSinceLabel: s.trackingSince,
            onEdit: () => setState(() => _editing = true),
          ),
        const SizedBox(height: 18),
        _SectionTitle('NOTIFICATIONS'),
        const SizedBox(height: 8),
        _SettingsGroup(
          children: [
            _SettingsRow(
              icon: Icons.notifications_active_outlined,
              title: s.notificationAccess,
              subtitle: widget.notificationAccessEnabled ? s.enabled : s.notEnabled,
              onTap: widget.onOpenNotificationSettings,
            ),
            _SettingsRow(
              icon: Icons.timer_outlined,
              title: s.paymentAppReminder,
              subtitle: _usageAccessEnabled
                  ? s.paymentAppReminderEnabled
                  : s.paymentAppReminderDisabled,
              onTap: _openUsageSettings,
            ),
            _SettingsRow(
              icon: Icons.handshake_outlined,
              title: 'Borrow & Lend reminders',
              subtitle:
                  'Auto-remind ${BorrowLendReminderConfig.delayLabel} after adding',
              onTap: null,
              showDivider: false,
            ),
          ],
        ),
        const SizedBox(height: 12),
        _ReportPreferencesCard(
          weekly: _notifPrefs.weeklyReport,
          monthly: _notifPrefs.monthlyReport,
          quarterly: _notifPrefs.quarterlyReport,
          delivery: _notifPrefs.delivery,
          onWeekly: (v) => _updateReportPref(() => _notifPrefs.setWeeklyReport(v)),
          onMonthly: (v) =>
              _updateReportPref(() => _notifPrefs.setMonthlyReport(v)),
          onQuarterly: (v) =>
              _updateReportPref(() => _notifPrefs.setQuarterlyReport(v)),
          onDelivery: (v) => _updateReportPref(() => _notifPrefs.setDelivery(v)),
        ),
        const SizedBox(height: 18),
        _SettingsGroup(
          children: [
            _SettingsRow(
              icon: Icons.language_outlined,
              title: s.language,
              subtitle: _localeService.language.label,
              onTap: _pickLanguage,
            ),
            _SettingsRow(
              icon: Icons.dark_mode_outlined,
              title: s.appearance,
              subtitle: _appearanceLabel,
              onTap: _pickAppearance,
              showDivider: false,
            ),
          ],
        ),
        const SizedBox(height: 18),
        _SectionTitle('BACKUP & RESTORE'),
        const SizedBox(height: 8),
        _SettingsGroup(
          children: [
            _SettingsRow(
              icon: Icons.cloud_outlined,
              title: 'Google Drive backup',
              subtitle: _backupStatusSubtitle(),
              onTap: null,
            ),
            _SettingsRow(
              icon: Icons.cloud_upload_outlined,
              title: 'Backup now',
              subtitle: 'Sign in with Google and save',
              trailing: _backupBusy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : null,
              onTap: _backupBusy ? null : _backupToDrive,
            ),
            _SettingsRow(
              icon: Icons.cloud_download_outlined,
              title: 'Restore from Drive',
              subtitle: 'Replace data from your backup',
              onTap: _backupBusy ? null : _restoreFromDrive,
              showDivider: GoogleDriveBackupService.instance.isSignedIn,
            ),
            if (GoogleDriveBackupService.instance.isSignedIn)
              _SettingsRow(
                icon: Icons.logout,
                title: 'Disconnect Google',
                subtitle: 'Sign out of Drive backup',
                onTap: _backupBusy ? null : _disconnectDrive,
                showDivider: false,
              ),
          ],
        ),
        const SizedBox(height: 18),
        _SectionTitle('SECURITY'),
        const SizedBox(height: 8),
        _SettingsGroup(
          children: [
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              secondary: Icon(Icons.lock_outline, color: brand),
              title: Text(s.appLock),
              subtitle: Text(s.appLockSubtitle),
              value: _lockService.enabled,
              onChanged: _toggleAppLock,
            ),
            if (_lockService.enabled) ...[
              const Divider(height: 1),
              _SettingsRow(
                icon: Icons.pin_outlined,
                title: s.changePin,
                subtitle: 'Update your unlock PIN',
                onTap: _changePin,
                showDivider: _biometricAvailable,
              ),
              if (_biometricAvailable)
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  secondary: Icon(Icons.fingerprint, color: brand),
                  title: Text(s.useFingerprint),
                  subtitle: Text(s.fingerprintSubtitle),
                  value: _lockService.useBiometric,
                  onChanged: (value) => _lockService.setUseBiometric(value),
                ),
            ],
            const Divider(height: 1),
            _SettingsRow(
              icon: Icons.help_outline_rounded,
              title: 'Help Center',
              subtitle: SupportContact.email,
              onTap: _openHelpCenter,
              showDivider: false,
            ),
          ],
        ),
        const SizedBox(height: 18),
        _SectionTitle('FEEDBACK'),
        const SizedBox(height: 8),
        _SettingsGroup(
          children: [
            _SettingsRow(
              icon: Icons.feedback_outlined,
              title: 'Feedback Portal',
              subtitle: 'Write feedback & attach screenshots',
              onTap: () => FeedbackPortalScreen.open(context),
              showDivider: false,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          s.profileFooter,
          style: TextStyle(
            fontSize: 12,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _KnowMeBetterCard extends StatelessWidget {
  const _KnowMeBetterCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = RupeeRadarLogo.brandBlue;
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF151A22) : theme.colorScheme.surface;

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.black.withValues(alpha: 0.06),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: false,
          tilePadding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
          childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
          leading: Icon(Icons.auto_awesome_outlined, color: brand),
          title: Text(
            'Know Me Better 😊',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          subtitle: Text(
            'FAQs about security & features',
            style: TextStyle(
              fontSize: 12,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
          children: [
            for (final item in FaqContent.items)
              ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(horizontal: 8),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 12, 12),
                title: Text(
                  item.question,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      item.answer,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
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

class _ProfileHeroCard extends StatelessWidget {
  const _ProfileHeroCard({
    required this.name,
    required this.handle,
    required this.installLabel,
    required this.transactionCount,
    required this.trackingSinceLabel,
    required this.onEdit,
  });

  final String name;
  final String handle;
  final String installLabel;
  final int transactionCount;
  final String trackingSinceLabel;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = RupeeRadarLogo.brandBlue;
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF151A22) : theme.colorScheme.surface;
    final nestedBg = isDark ? const Color(0xFF0E1218) : theme.colorScheme.surfaceContainerHighest;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.55);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 74,
                height: 74,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: RupeeRadarLogo.brandNavy,
                  border: Border.all(color: brand.withValues(alpha: 0.95), width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: brand.withValues(alpha: 0.55),
                      blurRadius: 16,
                      spreadRadius: 1,
                    ),
                    BoxShadow(
                      color: brand.withValues(alpha: 0.25),
                      blurRadius: 28,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: const Text(
                  '₹',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    height: 1,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty ? 'RupeeRadar User' : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      handle.startsWith('@') ? handle.substring(1) : handle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: brand,
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: onEdit,
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.colorScheme.onSurface,
                  side: BorderSide(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.35),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  visualDensity: VisualDensity.compact,
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(Icons.edit_outlined, size: 15),
                label: const Text('Edit', style: TextStyle(fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            decoration: BoxDecoration(
              color: nestedBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _InlineStat(
                    icon: Icons.calendar_month_outlined,
                    value: installLabel,
                    label: trackingSinceLabel,
                    muted: muted,
                  ),
                ),
                Container(
                  width: 1,
                  height: 36,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.12),
                ),
                Expanded(
                  child: _InlineStat(
                    icon: Icons.bar_chart_rounded,
                    value: '$transactionCount',
                    label: 'Transactions',
                    muted: muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineStat extends StatelessWidget {
  const _InlineStat({
    required this.icon,
    required this.value,
    required this.label,
    required this.muted,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    final brand = RupeeRadarLogo.brandBlue;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: brand),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EditProfileCard extends StatelessWidget {
  const _EditProfileCard({
    required this.nameController,
    required this.emailController,
    required this.selectedDob,
    required this.onPickDob,
    required this.onClearDob,
    required this.onSave,
    this.onCancel,
  });

  final TextEditingController nameController;
  final TextEditingController emailController;
  final DateTime? selectedDob;
  final VoidCallback onPickDob;
  final VoidCallback onClearDob;
  final VoidCallback onSave;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: nameController,
              decoration: InputDecoration(
                labelText: s.yourName,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: s.email,
                hintText: 'you@example.com',
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.email_outlined),
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.cake_outlined),
              title: Text(s.dateOfBirth),
              subtitle: Text(
                selectedDob == null
                    ? s.notSet
                    : DateFormat('dd MMM yyyy').format(selectedDob!),
              ),
              trailing: selectedDob != null
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 20),
                      onPressed: onClearDob,
                    )
                  : const Icon(Icons.chevron_right),
              onTap: onPickDob,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                if (onCancel != null)
                  Expanded(
                    child: OutlinedButton(
                      onPressed: onCancel,
                      child: const Text('Cancel'),
                    ),
                  ),
                if (onCancel != null) const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: onSave,
                    style: FilledButton.styleFrom(
                      backgroundColor: RupeeRadarLogo.brandBlue,
                      foregroundColor: Colors.white,
                    ),
                    child: Text(s.saveProfile),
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

class _ReportPreferencesCard extends StatelessWidget {
  const _ReportPreferencesCard({
    required this.weekly,
    required this.monthly,
    required this.quarterly,
    required this.delivery,
    required this.onWeekly,
    required this.onMonthly,
    required this.onQuarterly,
    required this.onDelivery,
  });

  final bool weekly;
  final bool monthly;
  final bool quarterly;
  final ReportDeliveryChannel delivery;
  final ValueChanged<bool> onWeekly;
  final ValueChanged<bool> onMonthly;
  final ValueChanged<bool> onQuarterly;
  final ValueChanged<ReportDeliveryChannel> onDelivery;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = RupeeRadarLogo.brandBlue;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.55);

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.assessment_outlined, color: brand, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Spending reports',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Choose which reports to receive',
              style: TextStyle(fontSize: 12, color: muted),
            ),
            const SizedBox(height: 4),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text('Weekly report'),
              value: weekly,
              onChanged: (v) => onWeekly(v ?? false),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text('Monthly report'),
              value: monthly,
              onChanged: (v) => onMonthly(v ?? false),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text('Quarterly report'),
              value: quarterly,
              onChanged: (v) => onQuarterly(v ?? false),
            ),
            const Divider(height: 16),
            Text(
              'How do you want this report?',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            SegmentedButton<ReportDeliveryChannel>(
              segments: const [
                ButtonSegment(
                  value: ReportDeliveryChannel.inApp,
                  label: Text('In-app'),
                  icon: Icon(Icons.notifications_outlined, size: 16),
                ),
                ButtonSegment(
                  value: ReportDeliveryChannel.email,
                  label: Text('Email'),
                  icon: Icon(Icons.email_outlined, size: 16),
                ),
              ],
              selected: {delivery},
              onSelectionChanged: (set) {
                if (set.isNotEmpty) onDelivery(set.first);
              },
            ),
            const SizedBox(height: 8),
            Text(
              delivery == ReportDeliveryChannel.email
                  ? 'Reports notify with your Profile email tagged'
                  : 'Reports arrive as in-app push notifications',
              style: TextStyle(fontSize: 11, color: muted),
            ),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.8,
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.75),
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.trailing,
    this.showDivider = true,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final brand = RupeeRadarLogo.brandBlue;
    final theme = Theme.of(context);

    return Column(
      children: [
        ListTile(
          leading: Icon(icon, color: brand),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
          trailing: trailing ??
              (onTap != null
                  ? Icon(
                      Icons.chevron_right,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.35),
                    )
                  : null),
          onTap: onTap,
        ),
        if (showDivider) const Divider(height: 1, indent: 56),
      ],
    );
  }
}
