import 'dart:async';
import 'dart:io';

import 'package:flickloft/cast/lan_cast.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('discovers a LAN receiver and hands off one valid video', () async {
    final received = Completer<CastRequest>();
    final receiver = await CastReceiver.start(
      received.complete,
      discoveryPort: 0,
    );
    addTearDown(receiver.close);
    final devices = await discoverCastReceivers(
      address: InternetAddress.loopbackIPv4,
      port: receiver.discoveryPort,
      timeout: const Duration(milliseconds: 500),
    );
    final device = devices.single;
    final client = HttpClient();
    addTearDown(() => client.close(force: true));

    Future<int> tryCommand(
      String body, {
      bool chunked = false,
      String method = 'POST',
      Uri? uri,
      ContentType? contentType,
    }) async {
      final request = await client.openUrl(method, uri ?? device);
      request.headers.contentType = contentType ?? ContentType.json;
      if (chunked) {
        request.headers.chunkedTransferEncoding = true;
      } else {
        request.contentLength = body.length;
      }
      request.write(body);
      final response = await request.close();
      await response.drain<void>();
      return response.statusCode;
    }

    const validBody = '{"videoId":"aBc-ef_hI01","startAt":42}';
    expect(await tryCommand(validBody, method: 'GET'), 405);
    expect(await tryCommand(validBody, uri: device.replace(path: '/')), 404);
    expect(await tryCommand(validBody, contentType: ContentType.text), 415);
    for (final body in [
      'not json',
      '[]',
      '{}',
      '{"videoId":"bad"}',
      '{"videoId":"aBc-ef_hI01\\n"}',
      '{"videoId":"aBc-ef_hI01","startAt":-1}',
      '{"videoId":"aBc-ef_hI01","startAt":2.5}',
      '{"videoId":"aBc-ef_hI01","startAt":"42"}',
      '{"videoId":"aBc-ef_hI01","startAt":null}',
      '{"videoId":"aBc-ef_hI01","startAt":9223372036855}',
      '{"videoId":"aBc-ef_hI01","url":"https://example.com"}',
    ]) {
      expect(await tryCommand(body), 400, reason: body);
    }
    expect(await tryCommand('$validBody${' ' * 256}'), 413);
    expect(await tryCommand('$validBody${' ' * 256}', chunked: true), 400);
    expect(received.isCompleted, isFalse);

    await sendCastRequest(
      device,
      const CastRequest('aBc-ef_hI01', startAt: 42),
    );
    final command = await received.future.timeout(const Duration(seconds: 3));
    expect(command.videoId, 'aBc-ef_hI01');
    expect(command.startAt, 42);
    expect(await tryCommand(validBody), 503);
  });

  test('cast position is optional and zero is valid', () {
    expect(CastRequest.parse('{"videoId":"aBc-ef_hI01"}').startAt, isNull);
    expect(
      CastRequest.parse('{"videoId":"aBc-ef_hI01","startAt":0}').startAt,
      0,
    );
  });
}
