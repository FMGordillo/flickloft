import 'package:dynatrace_flutter_plugin/dynatrace_flutter_plugin.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

bool get usageMonitoringAvailable =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

Future<void> runWithUsageMonitoring(Widget app, {required bool optedIn}) async {
  if (!usageMonitoringAvailable) {
    runApp(app);
    return;
  }
  await Dynatrace().start(UserInteractionWidget(masked: true, child: app));
  setUsageMonitoringConsent(optedIn);
}

void setUsageMonitoringConsent(bool enabled) {
  if (!usageMonitoringAvailable) return;
  Dynatrace().applyUserPrivacyOptions(
    UserPrivacyOptions(
      enabled ? DataCollectionLevel.UserBehavior : DataCollectionLevel.Off,
      enabled,
    ),
  );
}

List<NavigatorObserver> usageMonitoringObservers() =>
    usageMonitoringAvailable ? [DynatraceNavigationObserver()] : [];
