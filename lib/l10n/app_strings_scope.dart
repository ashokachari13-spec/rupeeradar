import 'package:flutter/material.dart';

import '../services/locale_service.dart';
import 'app_strings.dart';

class AppStringsScope extends InheritedWidget {
  const AppStringsScope({
    super.key,
    required this.strings,
    required super.child,
  });

  final S strings;

  static S of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppStringsScope>();
    return scope?.strings ?? S(LocaleService.instance.language);
  }

  @override
  bool updateShouldNotify(AppStringsScope oldWidget) =>
      strings.lang != oldWidget.strings.lang;
}

extension AppStringsContext on BuildContext {
  S get s => AppStringsScope.of(this);
}
