@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:flickloft/player/states/web_subtitles.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart';

@JS('document.body.appendChild')
external void _attach(JSObject element);

extension type _Element(JSObject _) {
  external _Element? querySelector(String selector);
  external void remove();
  external String get src;
  external String get srclang;
  external _TextTrack get track;
}

extension type _TextTrack(JSObject _) {
  external String get mode;
}

void main() {
  test('browser captions replace and detach the active text track', () async {
    final player = Player();
    addTearDown(player.dispose);
    final element = (player.platform as dynamic).element as JSObject;
    _attach(element);
    final video = _Element(element);
    addTearDown(() => video.remove());

    const cues = 'WEBVTT\n\n00:00:00.000 --> 00:00:03.000\nÇa va ?';
    setWebSubtitles(player, cues, language: 'en');
    final english = video.querySelector('track')!;
    expect(english.srclang, 'en');
    expect(english.track.mode, 'showing');
    expect(UriData.parse(english.src).contentAsString(), cues);

    setWebSubtitles(player, cues, language: 'fr');
    final french = video.querySelector('track')!;
    expect(english.track.mode, 'disabled');
    expect(french.srclang, 'fr');
    expect(french.track.mode, 'showing');

    setWebSubtitles(player, null);
    expect(french.track.mode, 'disabled');
    expect(video.querySelector('track'), isNull);
  });
}
