@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:flickloft/app/states/app.dart';
import 'package:flickloft/globals.dart';
import 'package:flickloft/home/models/db/home_layout.dart';
import 'package:flickloft/player/states/interfaces/media_player.dart';
import 'package:flickloft/player/states/player.dart';
import 'package:flickloft/settings/states/settings.dart';
import 'package:flickloft/utils/sembast_sqflite_database.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test_app_cubit.dart';
import '../test_player_cubit.dart';
import '../test_settings_cubit.dart';

@JS('eval')
external void _eval(String code);

@JS('document.fullscreenElement')
external JSObject? get _fullscreenElement;

@JS('document.documentElement')
external JSObject get _documentElement;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('player toggles browser fullscreen and follows browser exit', () async {
    db = await SembastSqfDb.createInMemory();
    _eval(r'''
      Object.defineProperties(document, {
        fullscreenEnabled: {value: true, configurable: true},
        fullscreenElement: {value: null, writable: true, configurable: true},
      });
      document.documentElement.requestFullscreen = async function () {
        document.fullscreenElement = this;
        document.dispatchEvent(new Event('fullscreenchange'));
      };
      document.exitFullscreen = async () => {
        document.fullscreenElement = null;
        document.dispatchEvent(new Event('fullscreenchange'));
      };
    ''');
    addTearDown(
      () => _eval(r'''
      delete document.fullscreenEnabled;
      delete document.fullscreenElement;
      delete document.documentElement.requestFullscreen;
      delete document.exitFullscreen;
    '''),
    );
    final app = TestAppCubit(AppState(0, null, HomeLayout()));
    addTearDown(app.close);
    final settings = TestSettingsCubit(SettingsState.init(), app);
    addTearDown(settings.close);
    final player = TestPlayerCubit(PlayerState.init([]), settings);
    addTearDown(player.close);

    player.setFullScreen(FullScreenState.fullScreen);
    expect(_fullscreenElement, _documentElement);
    expect(player.state.fullScreenState, FullScreenState.fullScreen);

    player.setFullScreen(FullScreenState.notFullScreen);
    expect(_fullscreenElement, isNull);
    expect(player.state.fullScreenState, FullScreenState.notFullScreen);

    player.setFullScreen(FullScreenState.fullScreen);
    _eval('document.exitFullscreen()');
    expect(player.state.fullScreenState, FullScreenState.notFullScreen);
  });
}
