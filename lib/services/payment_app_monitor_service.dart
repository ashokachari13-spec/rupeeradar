import 'dart:async';

import 'package:flutter/services.dart';

class PaymentAppMonitorService {
  PaymentAppMonitorService._();
  static final PaymentAppMonitorService instance = PaymentAppMonitorService._();

  static const _channel =
      MethodChannel('com.example.expense_intelligence/usage_monitor');

  final _controller = StreamController<void>.broadcast();

  Stream<void> get onPaymentAppReminder => _controller.stream;

  void initialize() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onPaymentAppReminder') {
        _controller.add(null);
      }
    });
  }

  Future<bool> isUsageAccessGranted() async {
    try {
      final result = await _channel.invokeMethod<bool>('isUsageAccessGranted');
      return result ?? false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> openUsageAccessSettings() async {
    await _channel.invokeMethod<void>('openUsageAccessSettings');
  }

  Future<void> startMonitoring() async {
    await _channel.invokeMethod<void>('startMonitoring');
  }

  Future<void> stopMonitoring() async {
    await _channel.invokeMethod<void>('stopMonitoring');
  }

  void dispose() {
    _controller.close();
  }
}
