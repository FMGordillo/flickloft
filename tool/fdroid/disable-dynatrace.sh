#!/bin/sh
set -eu

cd "$(dirname "$0")/../.."
sed -i '/^  dynatrace_flutter_plugin:/d' pubspec.yaml
sed -i '/^  dynatrace_flutter_plugin:/,/^  [^ ]/{ /^  dynatrace_flutter_plugin:/d; /^    /d; }' pubspec.lock
sed -i '/apply from: "\.\/dynatrace.gradle"/d; /apply from: "\.\/plugin.gradle", to: buildscript/d' android/build.gradle
rm -f android/dynatrace.gradle android/plugin.gradle
cp tool/fdroid/dynatrace_usage.dart lib/utils/dynatrace_usage.dart
