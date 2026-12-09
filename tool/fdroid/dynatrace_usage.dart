import 'package:flutter/widgets.dart';

bool get usageMonitoringAvailable => false;

Future<void> runWithUsageMonitoring(Widget app, {required bool optedIn}) async {
  runApp(app);
}

void setUsageMonitoringConsent(bool enabled) {}

List<NavigatorObserver> usageMonitoringObservers() => [];
