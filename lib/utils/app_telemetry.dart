import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

final appTelemetry = AppTelemetry(
  endpoint: telemetryEndpoint(
    const String.fromEnvironment('GRAFANA_TELEMETRY_URL'),
    webOrigin: kIsWeb ? Uri.base : null,
  ),
  createClient: () => kIsWeb
      ? http.Client()
      : HttpOverrides.runWithHttpOverrides(
          http.Client.new,
          _StrictHttpOverrides(),
        ),
);

// Invidious may allow untrusted certificates; the collector never does.
class _StrictHttpOverrides extends HttpOverrides {}

Uri? telemetryEndpoint(String configured, {Uri? webOrigin}) {
  final uri = Uri.tryParse(configured);
  if (uri == null ||
      uri.path.isEmpty ||
      uri.hasQuery ||
      uri.hasFragment ||
      uri.userInfo.isNotEmpty) {
    return null;
  }
  if (webOrigin != null) {
    if (uri.hasScheme || uri.hasAuthority || !uri.path.startsWith('/')) {
      return null;
    }
    return webOrigin.scheme == 'https' ? webOrigin.resolveUri(uri) : null;
  }
  return uri.scheme == 'https' && uri.host.isNotEmpty ? uri : null;
}

enum TelemetryEvent {
  home,
  search,
  videos,
  channels,
  subscriptions,
  suggestions,
  playlists,
  downloads,
  comments,
  playbackError,
  frameworkError,
  uncaughtError,
}

class AppTelemetry {
  AppTelemetry({required this.endpoint, required this.createClient});

  final Uri? endpoint;
  final http.Client Function() createClient;
  bool enabled = false;

  Future<void> record(TelemetryEvent event) async {
    final url = endpoint;
    if (!enabled || url == null) return;

    http.Client? client;
    try {
      client = createClient();
      final request = http.Request('POST', url)
        ..followRedirects = false
        ..headers['content-type'] = 'application/json'
        ..body = jsonEncode({
          'events': [
            {'name': event.name},
          ],
        });
      await client.send(request).timeout(const Duration(seconds: 3));
    } on Exception {
      // Telemetry is best-effort and must not trigger another error report.
    } finally {
      client?.close();
    }
  }
}
