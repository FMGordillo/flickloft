# Dynatrace usage monitoring

The Dynatrace Flutter SDK supports Android (including Android TV) and iOS.
**Share usage statistics** is shared with Grafana and is off by default.
Opting in enables Dynatrace screen visits,
masked app interactions, performance data, and crash diagnostics. The app does
not enable session replay, account tagging, or request URL instrumentation.
Turning the setting off stops collection.

The app ID and beacon URL are in `dynatrace.config.yaml`. After changing native
settings, run `dart run dynatrace_flutter_plugin` from the project root and
commit the updated native files (iOS generation requires macOS). Session Replay
is disabled because its Flutter dependency requires JNI 0.14, while Flickloft
uses JNI 1.x.

Web monitoring would require a separate Dynatrace RUM application and its
JavaScript snippet, loaded only after opt-in. Desktop platforms, including
Linux, are unsupported by the Dynatrace Flutter SDK. Neither web nor desktop
currently sends Dynatrace telemetry.

## F-Droid

In `metadata/io.github.fmgordillo.flickloft.yml`, add
`sh tool/fdroid/disable-dynatrace.sh` to `prebuild` immediately **before**
`flutter pub get --enforce-lockfile`. The script removes the Dynatrace Dart
dependency and Gradle instrumentation and replaces the app integration with a
stub. The shared setting is still shown if Grafana is configured. Keep the
existing `--no-pub` APK build. Update the recipe before it builds any tag
containing this integration.
