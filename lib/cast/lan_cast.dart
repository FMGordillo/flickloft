import 'dart:async';
import 'dart:convert';
import 'dart:io';

const _discoveryPort = 42197;
const _probe = 'flickloft-cast/1';
const _playPath = '/play';
const _maxBodyBytes = 256;
const _timeout = Duration(seconds: 3);

class CastRequest {
  final String videoId;
  final int? startAt;

  const CastRequest(this.videoId, {this.startAt});

  static final _videoIdPattern = RegExp(r'^[A-Za-z0-9_-]{11}$');

  static CastRequest parse(String body) {
    final data = jsonDecode(body);
    if (data is! Map<String, dynamic> ||
        data.keys.any((key) => key != 'videoId' && key != 'startAt')) {
      throw const FormatException();
    }
    final id = data['videoId'];
    final startAt = data['startAt'];
    if (id is! String ||
        id.length != 11 ||
        !_videoIdPattern.hasMatch(id) ||
        (data.containsKey('startAt') &&
            (startAt is! int || startAt < 0 || startAt > 9223372036854))) {
      throw const FormatException();
    }
    return CastRequest(id, startAt: startAt as int?);
  }

  Map<String, Object> toJson() => {'videoId': videoId, 'startAt': ?startAt};
}

Future<List<Uri>> discoverCastReceivers({
  InternetAddress? address,
  int port = _discoveryPort,
  Duration timeout = const Duration(seconds: 2),
}) async {
  final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
  final devices = <Uri>{};
  try {
    socket.broadcastEnabled = true;
    final target = address ?? InternetAddress('255.255.255.255');
    final probe = ascii.encode(_probe);
    final reply = RegExp('^$_probe ([0-9]{1,5})\$');
    socket.listen((event) {
      if (event != RawSocketEvent.read) return;
      final packet = socket.receive();
      if (packet == null || packet.data.length > _probe.length + 6) return;
      final match = reply.firstMatch(String.fromCharCodes(packet.data));
      final port = int.tryParse(match?.group(1) ?? '');
      if (port == null || port == 0 || port > 65535) return;
      devices.add(
        Uri(
          scheme: 'http',
          host: packet.address.address,
          port: port,
          path: _playPath,
        ),
      );
    });
    socket.send(probe, target, port);
    await Future<void>.delayed(timeout);
    return devices.toList();
  } finally {
    socket.close();
  }
}

Future<void> sendCastRequest(Uri receiver, CastRequest command) async {
  final client = HttpClient()..connectionTimeout = _timeout;
  try {
    final request = await client.postUrl(receiver);
    request.followRedirects = false;
    request.headers.contentType = ContentType.json;
    request.write(jsonEncode(command));
    final response = await request.close().timeout(_timeout);
    if (response.statusCode != HttpStatus.noContent) {
      throw HttpException('Receiver rejected the cast request', uri: receiver);
    }
  } finally {
    client.close(force: true);
  }
}

class CastReceiver {
  final HttpServer _server;
  final RawDatagramSocket _discovery;
  bool _accepting = true;

  CastReceiver._(this._server, this._discovery);

  int get discoveryPort => _discovery.port;

  // shortcut: any LAN device can cast while receiving; add pairing for persistent listening.
  static Future<CastReceiver> start(
    void Function(CastRequest) onPlay, {
    int discoveryPort = _discoveryPort,
  }) async {
    final server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    try {
      final discovery = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        discoveryPort,
      );
      final receiver = CastReceiver._(server, discovery);
      final reply = ascii.encode('$_probe ${server.port}');
      discovery.listen((event) {
        if (!receiver._accepting || event != RawSocketEvent.read) return;
        final packet = discovery.receive();
        if (packet != null &&
            packet.data.length == _probe.length &&
            String.fromCharCodes(packet.data) == _probe) {
          discovery.send(reply, packet.address, packet.port);
        }
      });
      server.idleTimeout = _timeout;
      server.listen((request) => receiver._handle(request, onPlay));
      return receiver;
    } catch (_) {
      await server.close(force: true);
      rethrow;
    }
  }

  Future<void> _handle(
    HttpRequest request,
    void Function(CastRequest) onPlay,
  ) async {
    CastRequest? command;
    final response = request.response;
    response.persistentConnection = false;
    if (request.uri.toString() != _playPath) {
      response.statusCode = HttpStatus.notFound;
    } else if (request.method != 'POST') {
      response.statusCode = HttpStatus.methodNotAllowed;
    } else if (request.contentLength > _maxBodyBytes) {
      response.statusCode = HttpStatus.requestEntityTooLarge;
    } else if (request.headers.contentType?.mimeType != 'application/json') {
      response.statusCode = HttpStatus.unsupportedMediaType;
    } else {
      try {
        final bytes = <int>[];
        await for (final chunk in request.timeout(_timeout)) {
          if (bytes.length + chunk.length > _maxBodyBytes) {
            throw const FormatException();
          }
          bytes.addAll(chunk);
        }
        command = CastRequest.parse(utf8.decode(bytes));
        response.statusCode = _accepting
            ? HttpStatus.noContent
            : HttpStatus.serviceUnavailable;
      } on FormatException {
        response.statusCode = HttpStatus.badRequest;
      } on TimeoutException {
        response.statusCode = HttpStatus.requestTimeout;
      } on IOException {
        return;
      }
    }
    final accepted = response.statusCode == HttpStatus.noContent;
    if (accepted) _accepting = false;
    try {
      await response.close();
    } on IOException {
      // A sender disconnect does not cancel a command already accepted.
    }
    if (accepted) onPlay(command!);
  }

  Future<void> close() async {
    _accepting = false;
    _discovery.close();
    await _server.close(force: true);
  }
}
