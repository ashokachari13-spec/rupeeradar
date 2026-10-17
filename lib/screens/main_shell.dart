import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../services/app_install_service.dart';
import '../models/transaction.dart';
import '../services/assistant/assistant_chat_session.dart';
import '../services/backup_service.dart';
import '../services/category_threshold_service.dart';
import '../widgets/receipt_review_sheet.dart';
import '../services/filter_preferences_service.dart';
import '../services/notification_service.dart';
import '../services/profile_service.dart';
import '../services/receipt_ingest_guard.dart';
import '../services/reminder_notification_service.dart';
import '../services/report_notification_service.dart';
import '../services/share_intent_service.dart';
import '../services/sms_service.dart';
import '../services/locale_service.dart';
import '../l10n/app_strings.dart';
import '../services/transaction_repository.dart';
import '../services/user_guide_service.dart';
import '../widgets/app_bottom_nav.dart';
import 'add_transaction_screen.dart';
import 'assistant_chat_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'statistics_screen.dart';
import 'user_guide_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  final _repository = TransactionRepository.instance;
  final _notificationService = NotificationService.instance;
  final _smsService = SmsService.instance;
  final _localeService = LocaleService.instance;
  final _shareService = ShareIntentService.instance;

  int _currentIndex = 0;
  int _homeAnimationKey = 0;
  int _statsAnimationKey = 0;
  bool _loading = true;
  bool _notificationAccessEnabled = false;
  bool _userGuidePrompted = false;
  bool _assistantIntroVisible = false;
  StreamSubscription<ShareParseResult>? _shareSub;
  StreamSubscription<Transaction>? _smsSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _repository.addListener(_onDataChanged);
    _localeService.addListener(_onLocaleChanged);
    _initialize();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _repository.removeListener(_onDataChanged);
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
      // Drop chat if the 24h window expired while backgrounded.
      unawaited(AssistantChatSession.instance.load());
    }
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
    await AssistantChatSession.instance.load();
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
    _maybeShowUserGuide();
    _maybeShowAssistantIntro();
  }

  void _maybeShowAssistantIntro() {
    if (!mounted || _assistantIntroVisible) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Future<void>.delayed(const Duration(milliseconds: 600), () {
        if (!mounted || _assistantIntroVisible) return;
        setState(() => _assistantIntroVisible = true);
        // Auto-remove after 5 seconds.
        Future<void>.delayed(const Duration(seconds: 5), () {
          if (!mounted) return;
          _dismissAssistantIntro();
        });
      });
    });
  }

  void _dismissAssistantIntro() {
    if (!_assistantIntroVisible) return;
    setState(() => _assistantIntroVisible = false);
  }

  void _maybeShowUserGuide() {
    if (_userGuidePrompted || !mounted) return;
    if (UserGuideService.instance.hasSeen) return;
    _userGuidePrompted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || UserGuideService.instance.hasSeen) return;
      UserGuideScreen.open(context, firstRun: true);
    });
  }

  Future<void> _rescheduleReminders() async {
    for (final txn in _repository.transactions) {
      if (txn.reminderAt != null && txn.reminderAt!.isAfter(DateTime.now())) {
        await ReminderNotificationService.instance.scheduleForTransaction(txn);
      }
    }
    await ReportNotificationService.instance.syncSchedules();
  }

  Future<void> _onIncomingSms(Transaction transaction) async {
    final result = await _repository.addFromIncomingSms(transaction);
    if (result.isAdded && result.transaction != null) {
      await CategoryThresholdService.instance.checkThresholds();
      unawaited(
        ReminderNotificationService.instance.showCaptureAck(result.transaction!),
      );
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
      unawaited(
        ReminderNotificationService.instance
            .showCaptureAck(addResult.transaction!),
      );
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
      StatisticsScreen(
        loading: _loading,
        onRefresh: _refresh,
        animationKey: _statsAnimationKey,
      ),
      ProfileScreen(
        notificationAccessEnabled: _notificationAccessEnabled,
        onOpenNotificationSettings: _openNotificationSettings,
      ),
    ];

    return Stack(
      children: [
        Scaffold(
          extendBody: true,
          appBar: AppBar(
            title: Text(
              _titleForIndex(_currentIndex, s),
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              if (_currentIndex == 0) ...[
                IconButton(
                  tooltip: 'How it works',
                  icon: const Icon(Icons.info_outline),
                  onPressed: () => UserGuideScreen.open(context),
                ),
                IconButton(
                  tooltip: 'Privacy & security',
                  icon: const Icon(Icons.shield_outlined),
                  onPressed: () => HomeScreen.showPrivacySecuritySheet(context),
                ),
              ],
              if (_currentIndex == 4)
                IconButton(
                  tooltip: 'User guide',
                  icon: const Icon(Icons.menu_book_outlined),
                  onPressed: () => UserGuideScreen.open(context),
                ),
              if (_currentIndex == 0 || _currentIndex == 2)
                IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: _refresh,
                ),
            ],
          ),
          body: Padding(
            padding: const EdgeInsets.only(bottom: 86),
            child: IndexedStack(
              index: _currentIndex,
              children: screens,
            ),
          ),
          bottomNavigationBar: AppBottomNav(
            selectedIndex: _currentIndex,
            onDestinationSelected: (index) {
              setState(() {
                if (index == 0 && _currentIndex != 0) {
                  _homeAnimationKey++;
                }
                if (index == 3 && _currentIndex != 3) {
                  _statsAnimationKey++;
                }
                _currentIndex = index;
              });
            },
            items: [
              AppBottomNavItem(
                icon: Icons.home_outlined,
                selectedIcon: Icons.home_rounded,
                label: s.navHome,
                color: _navHome,
              ),
              AppBottomNavItem(
                icon: Icons.add_circle_outline,
                selectedIcon: Icons.add_circle_rounded,
                label: s.navAdd,
                color: _navAdd,
              ),
              AppBottomNavItem(
                icon: Icons.history,
                selectedIcon: Icons.history_rounded,
                label: s.navHistory,
                color: _navHistory,
              ),
              AppBottomNavItem(
                icon: Icons.bar_chart_outlined,
                selectedIcon: Icons.bar_chart_rounded,
                label: s.navStatistics,
                color: _navStats,
              ),
              AppBottomNavItem(
                icon: Icons.person_outline,
                selectedIcon: Icons.person_rounded,
                label: s.navProfile,
                color: _navProfile,
              ),
            ],
          ),
        ),
        // Offline chat assistant — bottom-right, above the floating nav pill.
        Positioned(
          right: 16,
          bottom: 100 + MediaQuery.paddingOf(context).bottom * 0.35,
          child: const AssistantFab(),
        ),
        if (_assistantIntroVisible)
          Positioned(
            right: 16,
            bottom: 168 + MediaQuery.paddingOf(context).bottom * 0.35,
            child: AssistantIntroPopup(
              onDismiss: _dismissAssistantIntro,
              onOpenChat: () {
                _dismissAssistantIntro();
                AssistantChatScreen.open(context);
              },
            ),
          ),
      ],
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
