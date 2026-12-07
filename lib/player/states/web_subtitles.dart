import 'dart:convert';
import 'dart:js_interop';

import 'package:media_kit/media_kit.dart';

@JS('document.createElement')
external _Track _createTrack(String tag);

extension type _VideoElement(JSObject _) implements JSObject {
  external _Track? querySelector(String selector);
  external void appendChild(_Track track);
}

extension type _Track(JSObject _) implements JSObject {
  external set src(String value);
  external set kind(String value);
  external set label(String value);
  external set srclang(String value);
  external void setAttribute(String name, String value);
  external _TextTrack get track;
  external void remove();
}

extension type _TextTrack(JSObject _) implements JSObject {
  external set mode(String value);
}

void setWebSubtitles(
  Player player,
  String? cues, {
  String? label,
  String? language,
}) {
  final platform = player.platform;
  if (platform is! WebPlayer) return;
  final video = _VideoElement((platform as dynamic).element as JSObject);
  const attribute = 'data-flickloft-captions';
  final previous = video.querySelector('track[$attribute]');
  if (previous != null) {
    previous.track.mode = 'disabled';
    previous.remove();
  }
  if (cues == null) return;
  // media_kit does not detach its previous browser text track when turned off.
  final track = _createTrack('track')
    ..setAttribute(attribute, '')
    ..kind = 'subtitles'
    ..label = label ?? ''
    ..srclang = language ?? ''
    ..src = Uri.dataFromString(
      cues,
      mimeType: 'text/vtt',
      encoding: utf8,
    ).toString();
  video.appendChild(track);
  track.track.mode = 'showing';
}
