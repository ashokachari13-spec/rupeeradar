import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/app_install_service.dart';
import '../services/app_lock_service.dart';
import '../services/backup_service.dart';
import '../services/google_drive_backup_service.dart';
import '../services/locale_service.dart';
import '../services/payment_app_monitor_service.dart';
import '../services/profile_service.dart';
import '../services/transaction_repository.dart';
import '../l10n/app_strings_scope.dart';
import '../models/app_language.dart';
import '../widgets/rupeeradar_logo.dart';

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
  final _lockService = AppLockService.instance;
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
    _editing = !_profileService.isSetupComplete;
    _profileService.addListener(_onProfileChanged);
    _localeService.addListener(_onLocaleChanged);
    _lockService.addListener(_onLockChanged);
    _loadInstallDate();
    _checkBiometric();
    _checkUsageAccess();
  }

  void _onLocaleChanged() {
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
    _lockService.removeListener(_onLockChanged);
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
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
          ? 'Save a copy to your Drive (data stays yours)'
          : 'Connected as $account — not backed up yet';
    }
    final when = DateFormat('dd MMM yyyy, hh:mm a').format(last);
    if (account == null || account.isEmpty) return 'Last backup: $when';
    return 'Last backup: $when\n$account';
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final count = TransactionRepository.instance.transactionCount();
    final installLabel = _installDate == null
        ? s.loading
        : DateFormat('dd MMM yyyy').format(_installDate!);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const RupeeRadarLogo(size: 80, showLabel: true, light: false),
                const SizedBox(height: 16),
                if (_editing) ...[
                  TextField(
                    controller: _nameController,
                    textAlign: TextAlign.center,
                    decoration: InputDecoration(
                      labelText: s.yourName,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    textAlign: TextAlign.center,
                    decoration: InputDecoration(
                      labelText: s.email,
                      hintText: 'you@example.com',
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.email_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.cake_outlined),
                    title: Text(s.dateOfBirth),
                    subtitle: Text(
                      _selectedDob == null
                          ? s.notSet
                          : DateFormat('dd MMM yyyy').format(_selectedDob!),
                    ),
                    trailing: _selectedDob != null
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 20),
                            onPressed: () => setState(() => _selectedDob = null),
                          )
                        : const Icon(Icons.chevron_right),
                    onTap: _pickDateOfBirth,
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _saveProfile,
                    style: FilledButton.styleFrom(
                      backgroundColor: RupeeRadarLogo.brandBlue,
                      foregroundColor: Colors.white,
                    ),
                    child: Text(s.saveProfile),
                  ),
                ] else ...[
                  Text(
                    _profileService.name,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                    textAlign: TextAlign.center,
                  ),
                  if (_profileService.email.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      _profileService.email,
                      style: TextStyle(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.7),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  if (_profileService.dateOfBirth != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      s.bornOn(DateFormat('dd MMM yyyy').format(_profileService.dateOfBirth!)),
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.6),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_profileService.email.isNotEmpty)
          _InfoTile(
            icon: Icons.email_outlined,
            title: s.email,
            subtitle: _profileService.email,
          ),
        if (_profileService.dateOfBirth != null)
          _InfoTile(
            icon: Icons.cake_outlined,
            title: s.dateOfBirth,
            subtitle: DateFormat('dd MMM yyyy').format(_profileService.dateOfBirth!),
          ),
        _InfoTile(
          icon: Icons.calendar_month,
          title: s.trackingSince,
          subtitle: installLabel,
        ),
        _InfoTile(
          icon: Icons.receipt_long,
          title: s.totalTransactions,
          subtitle: s.trackedCount(count),
        ),
        _InfoTile(
          icon: Icons.notifications_active,
          title: s.notificationAccess,
          subtitle: widget.notificationAccessEnabled ? s.enabled : s.notEnabled,
          onTap: widget.onOpenNotificationSettings,
        ),
        _InfoTile(
          icon: Icons.timer_outlined,
          title: s.paymentAppReminder,
          subtitle: _usageAccessEnabled
              ? s.paymentAppReminderEnabled
              : s.paymentAppReminderDisabled,
          onTap: _openUsageSettings,
        ),
        _InfoTile(
          icon: Icons.language_outlined,
          title: s.language,
          subtitle: _localeService.language.label,
          onTap: _pickLanguage,
        ),
        const SizedBox(height: 8),
        Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                leading: Icon(Icons.cloud_outlined, color: RupeeRadarLogo.brandBlue),
                title: const Text('Google Drive backup'),
                subtitle: Text(_backupStatusSubtitle()),
                isThreeLine: BackupService.instance.lastBackupAt != null,
              ),
              const Divider(height: 1),
              ListTile(
                leading: _backupBusy
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.cloud_upload_outlined),
                title: const Text('Backup now'),
                subtitle: const Text('Sign in with Google and save to your Drive'),
                enabled: !_backupBusy,
                onTap: _backupToDrive,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.cloud_download_outlined),
                title: const Text('Restore from Drive'),
                subtitle: const Text('Sign in and replace data from your backup'),
                enabled: !_backupBusy,
                onTap: _restoreFromDrive,
              ),
              if (GoogleDriveBackupService.instance.isSignedIn) ...[
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.logout),
                  title: const Text('Disconnect Google'),
                  enabled: !_backupBusy,
                  onTap: _disconnectDrive,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.lock_outline),
                title: Text(s.appLock),
                subtitle: Text(s.appLockSubtitle),
                value: _lockService.enabled,
                onChanged: _toggleAppLock,
              ),
              if (_lockService.enabled) ...[
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.pin),
                  title: Text(s.changePin),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _changePin,
                ),
                if (_biometricAvailable)
                  SwitchListTile(
                    secondary: const Icon(Icons.fingerprint),
                    title: Text(s.useFingerprint),
                    subtitle: Text(s.fingerprintSubtitle),
                    value: _lockService.useBiometric,
                    onChanged: (value) => _lockService.setUseBiometric(value),
                  ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_profileService.isSetupComplete && !_editing)
          Card(
            child: ListTile(
              leading: Icon(Icons.edit_outlined, color: RupeeRadarLogo.brandBlue),
              title: Text(s.editProfile),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => setState(() => _editing = true),
            ),
          ),
        if (_profileService.isSetupComplete && !_editing) const SizedBox(height: 12),
        Text(
          s.profileFooter,
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: onTap != null ? const Icon(Icons.chevron_right) : null,
        onTap: onTap,
      ),
    );
  }
}
