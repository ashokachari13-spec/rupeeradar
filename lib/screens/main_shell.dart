import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../services/app_install_service.dart';
import '../models/transaction.dart';
import '../services/backup_service.dart';
import '../services/category_threshold_service.dart';
import '../widgets/receipt_review_sheet.dart';
import '../services/filter_preferences_service.dart';
import '../services/notification_service.dart';
import '../services/profile_service.dart';
import '../services/receipt_ingest_guard.dart';
import '../services/reminder_notification_service.dart';
import '../services/share_intent_service.dart';
import '../services/sms_service.dart';
import '../services/locale_service.dart';
import '../services/theme_service.dart';
import '../l10n/app_strings.dart';
import '../services/transaction_repository.dart';
import '../widgets/rupeeradar_logo.dart';
import 'add_transaction_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'statistics_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  final _repository = TransactionRepository.instance;
  final _notificationService = NotificationService.instance;
  final _smsService = SmsService.instance;
  final _themeService = ThemeService.instance;
  final _localeService = LocaleService.instance;
  final _shareService = ShareIntentService.instance;

  int _currentIndex = 0;
  int _homeAnimationKey = 0;
  bool _loading = true;
  bool _notificationAccessEnabled = false;
  StreamSubscription<ShareParseResult>? _shareSub;
  StreamSubscription<Transaction>? _smsSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _repository.addListener(_onDataChanged);
    _themeService.addListener(_onThemeChanged);
    _localeService.addListener(_onLocaleChanged);
    _initialize();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _repository.removeListener(_onDataChanged);
    _themeService.removeListener(_onThemeChanged);
    _localeService.removeListener(_onLocaleChanged);
    _shareSub?.cancel();
    _smsSub?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_loadSms());
      unawaited(_notificationService.processPendingQueue());
    }
  }

  void _onThemeChanged() {
    if (mounted) setState(() {});
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _initialize() async {
    await AppInstallService.instance.initialize();
    await FilterPreferencesService.instance.load();
    await CategoryThresholdService.instance.load();
    await ProfileService.instance.load();
    await BackupService.instance.loadMeta();
    await _repository.load();
    unawaited(_rescheduleReminders());
    _notificationAccessEnabled =
        await _notificationService.isNotificationAccessEnabled();
    _notificationService.onNotificationProcessed.listen(_onIncomingNotification);
    await _notificationService.processPendingQueue();
    _notificationService.startListening();
    _smsService.startListening();
    _smsSub = _smsService.onTransaction.listen(_onIncomingSms);
    _shareService.initialize();
    _shareSub = _shareService.onShareReceived.listen(_onShareReceived);
    await _loadSms();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _rescheduleReminders() async {
    for (final txn in _repository.transactions) {
      if (txn.reminderAt != null && txn.reminderAt!.isAfter(DateTime.now())) {
        await ReminderNotificationService.instance.scheduleForTransaction(txn);
      }
    }
  }

  Future<void> _onIncomingSms(Transaction transaction) async {
    final result = await _repository.addFromIncomingSms(transaction);
    if (result.isAdded && result.transaction != null) {
      await CategoryThresholdService.instance.checkThresholds();
      if (mounted) setState(() {});
    }
  }

  Future<void> _onIncomingNotification(NotificationProcessResult result) async {
    final transaction = result.transaction;
    if (transaction == null) return;

    if (ReceiptIngestGuard.instance.shouldSuppressNotification(transaction)) {
      return;
    }

    final addResult = await _repository.add(transaction);
    if (addResult.isAdded && addResult.transaction != null) {
      await CategoryThresholdService.instance.checkThresholds();
    }
  }

  Future<void> _onShareReceived(ShareParseResult result) async {
    if (!mounted) return;

    if (result.needsReview && result.receiptParseResult != null) {
      final savedTxn = await ReceiptReviewSheet.show(context, result.receiptParseResult!);
      ShareIntentService.instance.completeImageShare();
      if (!mounted) return;
      if (savedTxn != null) {
        await FilterPreferencesService.instance.ensureTransactionVisible(savedTxn);
        await CategoryThresholdService.instance.checkThresholds();
        if (mounted) {
          setState(() => _homeAnimationKey++);
          final filters = FilterPreferencesService.instance;
          final msg = filters.hasCustomPeriodReference
              ? 'Transaction saved — showing ${savedTxn.timestamp.year}'
              : 'Transaction added from receipt';
          _showSnack(msg);
        }
      }
      return;
    }

    if (result.isSuccess && result.transaction != null) {
      final addResult = await _repository.addFromReceipt(result.transaction!);
      ReceiptIngestGuard.instance.endShareProcessing();
      if (addResult.isAdded && addResult.transaction != null) {
        await FilterPreferencesService.instance.ensureTransactionVisible(addResult.transaction!);
        await CategoryThresholdService.instance.checkThresholds();
        if (mounted) {
          setState(() => _homeAnimationKey++);
          _showSnack(addResult.message);
        }
      } else if (addResult.isDuplicate) {
        _showSnack(addResult.message);
      }
    } else if (result.error != null) {
      ReceiptIngestGuard.instance.endShareProcessing();
      _showSnack(result.error!);
    }
  }

  void _showSnack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _onDataChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadSms() async {
    final permission = await Permission.sms.request();
    if (!permission.isGranted) return;

    final allSms = await _smsService.getInboxSms();
    final results = await _repository.ingestFromSms(allSms);

    if (results.any((r) => r.isAdded)) {
      await CategoryThresholdService.instance.checkThresholds();
      if (mounted) setState(() {});
    }
  }

  Future<void> _refresh() async {
    _notificationAccessEnabled =
        await _notificationService.isNotificationAccessEnabled();
    await _loadSms();
    if (mounted) setState(() {});
  }

  Future<void> _openNotificationSettings() async {
    await _notificationService.openNotificationSettings();
    await Future<void>.delayed(const Duration(seconds: 1));
    _notificationAccessEnabled =
        await _notificationService.isNotificationAccessEnabled();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = S(_localeService.language);
    final screens = [
      HomeScreen(
        loading: _loading,
        animationKey: _homeAnimationKey,
        notificationAccessEnabled: _notificationAccessEnabled,
        onRefresh: _refresh,
        onOpenNotificationSettings: _openNotificationSettings,
      ),
      const AddTransactionScreen(),
      HistoryScreen(loading: _loading, onRefresh: _refresh),
      StatisticsScreen(loading: _loading, onRefresh: _refresh),
      ProfileScreen(
        notificationAccessEnabled: _notificationAccessEnabled,
        onOpenNotificationSettings: _openNotificationSettings,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const RupeeRadarLogo(size: 32, light: true, compact: true),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _titleForIndex(_currentIndex, s),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          if (_currentIndex == 0) ...[
            IconButton(
              tooltip: 'How it works',
              icon: const Icon(Icons.info_outline),
              onPressed: () => HomeScreen.showHowItWorksSheet(context),
            ),
            IconButton(
              tooltip: 'Privacy & security',
              icon: const Icon(Icons.shield_outlined),
              onPressed: () => HomeScreen.showPrivacySecuritySheet(context),
            ),
          ],
          if (_currentIndex != 1 && _currentIndex != 3)
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _refresh,
            ),
          PopupMenuButton<ThemeMode>(
            tooltip: s.appearance,
            icon: Icon(_themeService.themeIcon),
            onSelected: _themeService.setThemeMode,
            itemBuilder: (context) => [
              CheckedPopupMenuItem(
                value: ThemeMode.light,
                checked: _themeService.themeMode == ThemeMode.light,
                child: Text(s.light),
              ),
              CheckedPopupMenuItem(
                value: ThemeMode.dark,
                checked: _themeService.themeMode == ThemeMode.dark,
                child: Text(s.dark),
              ),
              CheckedPopupMenuItem(
                value: ThemeMode.system,
                checked: _themeService.themeMode == ThemeMode.system,
                child: Text(s.system),
              ),
            ],
          ),
        ],
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        height: 68,
        onDestinationSelected: (index) {
          setState(() {
            if (index == 0 && _currentIndex != 0) {
              _homeAnimationKey++;
            }
            _currentIndex = index;
          });
        },
        destinations: [
          NavigationDestination(
            icon: Icon(Icons.home_outlined, size: 22, color: _navHome.withValues(alpha: 0.75)),
            selectedIcon: const Icon(Icons.home_rounded, size: 24, color: _navHome),
            label: s.navHome,
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle_outline, size: 22, color: _navAdd.withValues(alpha: 0.75)),
            selectedIcon: const Icon(Icons.add_circle_rounded, size: 24, color: _navAdd),
            label: s.navAdd,
          ),
          NavigationDestination(
            icon: Icon(Icons.history, size: 22, color: _navHistory.withValues(alpha: 0.75)),
            selectedIcon: const Icon(Icons.history_rounded, size: 24, color: _navHistory),
            label: s.navHistory,
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined, size: 22, color: _navStats.withValues(alpha: 0.75)),
            selectedIcon: const Icon(Icons.bar_chart_rounded, size: 24, color: _navStats),
            label: s.navStatistics,
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline, size: 22, color: _navProfile.withValues(alpha: 0.75)),
            selectedIcon: const Icon(Icons.person_rounded, size: 24, color: _navProfile),
            label: s.navProfile,
          ),
        ],
      ),
    );
  }

  static const _navHome = Color(0xFF0A66C2);
  static const _navAdd = Color(0xFF4CAF50);
  static const _navHistory = Color(0xFFFF9800);
  static const _navStats = Color(0xFF7E57C2);
  static const _navProfile = Color(0xFF00897B);
  String _titleForIndex(int index, S s) {
    return switch (index) {
      0 => s.navHome,
      1 => s.navAdd,
      2 => s.navHistory,
      3 => s.navStatistics,
      4 => s.navProfile,
      _ => 'RupeeRadar',
    };
  }
}
