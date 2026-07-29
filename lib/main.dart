import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'l10n/app_strings.dart';
import 'l10n/app_strings_scope.dart';
import 'models/app_language.dart';
import 'screens/app_lock_screen.dart';
import 'screens/main_shell.dart';
import 'services/app_install_service.dart';
import 'services/app_lock_service.dart';
import 'services/category_threshold_service.dart';
import 'services/filter_preferences_service.dart';
import 'services/locale_service.dart';
import 'services/notification_preferences_service.dart';
import 'services/profile_service.dart';
import 'services/reminder_notification_service.dart';
import 'services/report_notification_service.dart';
import 'services/theme_service.dart';
import 'services/user_guide_service.dart';
import 'widgets/rupeeradar_logo.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppInstallService.instance.initialize();
  await FilterPreferencesService.instance.load();
  await CategoryThresholdService.instance.load();
  await ThemeService.instance.load();
  await LocaleService.instance.load();
  await ProfileService.instance.load();
  await AppLockService.instance.load();
  await NotificationPreferencesService.instance.load();
  await UserGuideService.instance.load();
  await ReminderNotificationService.instance.initialize();
  await ReportNotificationService.instance.initialize();
  runApp(const RupeeRadarApp());
}

class RupeeRadarApp extends StatefulWidget {
  const RupeeRadarApp({super.key});

  @override
  State<RupeeRadarApp> createState() => _RupeeRadarAppState();
}

class _RupeeRadarAppState extends State<RupeeRadarApp> with WidgetsBindingObserver {
  final _themeService = ThemeService.instance;
  final _localeService = LocaleService.instance;
  final _lockService = AppLockService.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _themeService.addListener(_onThemeChanged);
    _localeService.addListener(_onLocaleChanged);
    _lockService.addListener(_onLockChanged);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _themeService.removeListener(_onThemeChanged);
    _localeService.removeListener(_onLocaleChanged);
    _lockService.removeListener(_onLockChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _lockService.lock();
    }
  }

  void _onThemeChanged() => setState(() {});

  void _onLocaleChanged() => setState(() {});

  void _onLockChanged() => setState(() {});

  void _onUnlocked() => setState(() {});

  @override
  Widget build(BuildContext context) {
    // No Flutter splash — Android 12+ already shows one system splash.
    // Going straight to home avoids the "two screens" feel and opens faster.
    final content = (_lockService.enabled && !_lockService.unlocked)
        ? AppLockScreen(onUnlocked: _onUnlocked)
        : const MainShell();

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'RupeeRadar',
      locale: _localeService.locale,
      supportedLocales: AppLanguage.supportedLocales,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      themeMode: _themeService.themeMode,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: RupeeRadarLogo.brandBlue,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          backgroundColor: RupeeRadarLogo.brandBlue,
          foregroundColor: Colors.white,
        ),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: RupeeRadarLogo.brandBlue,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        appBarTheme: AppBarTheme(
          backgroundColor: RupeeRadarLogo.brandBlue.withValues(alpha: 0.92),
          foregroundColor: Colors.white,
        ),
      ),
      home: AppStringsScope(
        strings: S(_localeService.language),
        child: _OpenFadeIn(child: content),
      ),
    );
  }
}

/// Short fade-in when Flutter first paints (motion without a second splash screen).
class _OpenFadeIn extends StatefulWidget {
  const _OpenFadeIn({required this.child});

  final Widget child;

  @override
  State<_OpenFadeIn> createState() => _OpenFadeInState();
}

class _OpenFadeInState extends State<_OpenFadeIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _scale = Tween<double>(begin: 0.985, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: ScaleTransition(
        scale: _scale,
        child: widget.child,
      ),
    );
  }
}
