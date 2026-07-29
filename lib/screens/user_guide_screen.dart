import 'package:flutter/material.dart';

import '../services/notification_service.dart';
import '../services/user_guide_service.dart';
import '../widgets/rupeeradar_logo.dart';

class _GuidePage {
  const _GuidePage({
    required this.asset,
    required this.title,
    required this.body,
  });

  final String asset;
  final String title;
  final String body;
}

/// First-run / Profile walkthrough for how RupeeRadar works.
class UserGuideScreen extends StatefulWidget {
  const UserGuideScreen({
    super.key,
    this.firstRun = false,
  });

  /// When true, completing the guide marks prefs and may prompt notification access.
  final bool firstRun;

  static const pages = <_GuidePage>[
    _GuidePage(
      asset: 'assets/images/guide/welcome.png',
      title: 'Welcome to RupeeRadar',
      body:
          'Track spending from payment apps — privately on your phone. No bank login required.',
    ),
    _GuidePage(
      asset: 'assets/images/guide/capture.png',
      title: 'Auto-capture payments',
      body:
          'Turn on Notification Access so alerts from PhonePe, GPay, banks, and more flow in automatically.',
    ),
    _GuidePage(
      asset: 'assets/images/guide/add.png',
      title: 'Add & review anytime',
      body:
          'Use Add for manual entries, or share a receipt screenshot to review and save.',
    ),
    _GuidePage(
      asset: 'assets/images/guide/home.png',
      title: 'Home, History & filters',
      body:
          'See cash flow and trends. Period filters apply across Home, History, and Statistics.',
    ),
    _GuidePage(
      asset: 'assets/images/guide/insights.png',
      title: 'Budgets, Score & reminders',
      body:
          'Set category budgets, check your RupeeRadar Score on Profile, and get Borrow & Lend reminders.',
    ),
    _GuidePage(
      asset: 'assets/images/guide/privacy.png',
      title: 'Private & backed up by you',
      body:
          'Data stays on your device. Optional Google Drive backup and App Lock live in Profile.',
    ),
  ];

  static Future<void> open(
    BuildContext context, {
    bool firstRun = false,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => UserGuideScreen(firstRun: firstRun),
      ),
    );
  }

  @override
  State<UserGuideScreen> createState() => _UserGuideScreenState();
}

class _UserGuideScreenState extends State<UserGuideScreen> {
  final _controller = PageController();
  int _index = 0;

  bool get _isLast => _index >= UserGuideScreen.pages.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish({bool openNotifications = false}) async {
    await UserGuideService.instance.markSeen();
    if (!mounted) return;
    Navigator.of(context).pop();
    if (openNotifications) {
      await NotificationService.instance.openNotificationSettings();
    }
  }

  void _next() {
    if (_isLast) {
      _finish();
      return;
    }
    _controller.nextPage(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bg = isDark ? RupeeRadarLogo.brandNavy : theme.colorScheme.surface;
    final pages = UserGuideScreen.pages;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
              child: Row(
                children: [
                  if (!widget.firstRun)
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    )
                  else
                    const SizedBox(width: 48),
                  const Spacer(),
                  TextButton(
                    onPressed: () => _finish(),
                    child: Text(
                      widget.firstRun ? 'Skip' : 'Close',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: pages.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (context, i) {
                  final page = pages[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      children: [
                        Expanded(
                          flex: 5,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: Image.asset(
                              page.asset,
                              fit: BoxFit.cover,
                              width: double.infinity,
                              errorBuilder: (_, error, stackTrace) => ColoredBox(
                                color: theme.colorScheme.surfaceContainerHighest,
                                child: const Center(
                                  child: RupeeRadarLogo(size: 72, light: true),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        Expanded(
                          flex: 3,
                          child: Column(
                            children: [
                              Text(
                                page.title,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  height: 1.2,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                page.body,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  height: 1.4,
                                  color: theme.colorScheme.onSurface
                                      .withValues(alpha: 0.7),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < pages.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _index ? 18 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: i == _index
                                ? RupeeRadarLogo.brandBlue
                                : theme.colorScheme.onSurface
                                    .withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (_isLast && widget.firstRun) ...[
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => _finish(openNotifications: true),
                        style: FilledButton.styleFrom(
                          backgroundColor: RupeeRadarLogo.brandBlue,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: const Text(
                          'Enable notifications',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: TextButton(
                        onPressed: () => _finish(),
                        child: const Text(
                          'Maybe later',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ] else
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _next,
                        style: FilledButton.styleFrom(
                          backgroundColor: RupeeRadarLogo.brandBlue,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: Text(
                          _isLast ? 'Done' : 'Next',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
