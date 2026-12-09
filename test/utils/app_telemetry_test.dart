import 'dart:convert';

import 'package:flickloft/utils/app_telemetry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final endpoint = Uri.parse('https://flickloft.example/_flickloft/telemetry');

  test('sends only a fixed event name and only with consent', () async {
    final requests = <http.Request>[];
    final telemetry = AppTelemetry(
      endpoint: endpoint,
      createClient: () => MockClient((request) async {
        requests.add(request);
        return http.Response('', 202);
      }),
    );

    await telemetry.record(TelemetryEvent.search);
    expect(requests, isEmpty);

    telemetry.enabled = true;
    await telemetry.record(TelemetryEvent.search);
    final request = requests.single;
    expect(request.method, 'POST');
    expect(request.url, endpoint);
    expect(request.followRedirects, isFalse);
    expect(jsonDecode(request.body), {
      'events': [
        {'name': 'search'},
      ],
    });

    telemetry.enabled = false;
    await telemetry.record(TelemetryEvent.uncaughtError);
    expect(requests, hasLength(1));
  });

  test(
    'disabled builds do not create a client even with stored consent',
    () async {
      final telemetry = AppTelemetry(
        endpoint: null,
        createClient: () => throw StateError('unexpected client'),
      )..enabled = true;
      await telemetry.record(TelemetryEvent.home);
    },
  );

  test('requires HTTPS and a same-origin path on web', () {
    final origin = Uri.parse('https://flickloft.example/private/page');
    expect(telemetryEndpoint(endpoint.path, webOrigin: origin), endpoint);
    expect(telemetryEndpoint(endpoint.toString()), endpoint);
    for (final invalid in [
      '',
      endpoint.toString(),
      '//other.example/collect',
      '/collect?q=id',
    ]) {
      expect(telemetryEndpoint(invalid, webOrigin: origin), isNull);
    }
    expect(telemetryEndpoint('http://flickloft.example/collect'), isNull);
  });
}
