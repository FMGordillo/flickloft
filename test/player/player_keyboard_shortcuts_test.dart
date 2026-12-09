import 'package:flickloft/app/states/app.dart';
import 'package:flickloft/globals.dart';
import 'package:flickloft/home/models/db/home_layout.dart';
import 'package:flickloft/player/models/media_command.dart';
import 'package:flickloft/player/states/interfaces/media_player.dart';
import 'package:flickloft/player/states/player.dart';
import 'package:flickloft/player/views/components/player_keyboard_shortcuts.dart';
import 'package:flickloft/settings/states/settings.dart';
import 'package:flickloft/utils/sembast_sqflite_database.dart';
import 'package:flickloft/videos/models/video.dart';
import 'package:easy_debounce/easy_debounce.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test_app_cubit.dart';
import '../test_player_cubit.dart';
import '../test_settings_cubit.dart';

class _Player extends TestPlayerCubit {
  _Player(super.initialState, super.settings);

  @override
  void hide() => emit(state.copyWith(isHidden: true, currentlyPlaying: null));
}

void main() {
  testWidgets(
    'takes focus when expanded and limits shortcuts to the player',
    (tester) async {
      db = await SembastSqfDb.createInMemory();
      final app = TestAppCubit(AppState(0, null, HomeLayout()));
      final settings = TestSettingsCubit(SettingsState.init(), app);
      final player = _Player(
        PlayerState.init([]).copyWith(
          isHidden: false,
          currentlyPlaying: const Video(
            videoId: 'video',
            lengthSeconds: 300,
            formatStreams: [],
            adaptiveFormats: [],
          ),
          position: const Duration(seconds: 60),
        ),
        settings,
      );
      addTearDown(app.close);
      addTearDown(settings.close);
      addTearDown(player.close);
      addTearDown(() {
        EasyDebounce.cancel('fast-rewind-step');
        EasyDebounce.cancel('fast-forward-step');
      });
      final backgroundFocus = FocusNode();
      final buttonFocus = FocusNode();
      addTearDown(backgroundFocus.dispose);
      addTearDown(buttonFocus.dispose);
      var activations = 0;
      await tester.pumpWidget(
        BlocProvider<PlayerCubit>.value(
          value: player,
          child: MaterialApp(
            home: Scaffold(
              body: Stack(
                children: [
                  Focus(
                    autofocus: true,
                    focusNode: backgroundFocus,
                    child: Container(),
                  ),
                  PlayerKeyboardShortcuts(
                    child: Positioned(
                      top: 0,
                      left: 0,
                      child: TextButton(
                        focusNode: buttonFocus,
                        onPressed: () => activations++,
                        child: const Text('Player control'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(backgroundFocus.hasPrimaryFocus, isTrue);
      expect(await tester.sendKeyEvent(LogicalKeyboardKey.escape), isFalse);
      player.showBigPlayer();
      await tester.pump();
      expect(backgroundFocus.hasPrimaryFocus, isFalse);

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(player.state.mediaCommand?.type, MediaCommandType.play);
      final position = player.state.position;
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      expect(player.state.position, lessThan(position));
      await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
      expect(player.state.position, position);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
      expect(player.state.mediaCommand?.type, MediaCommandType.mute);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyC);
      final captions = player.state.mediaCommand;
      expect(captions?.type, MediaCommandType.toggleSubtitles);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.keyC);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyC);
      expect(player.state.mediaCommand, same(captions));
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      expect(player.state.mediaCommand?.type, MediaCommandType.toggleSubtitles);
      expect(player.state.mediaCommand, isNot(same(captions)));

      buttonFocus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(activations, 1);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      expect(player.state.mediaCommand?.type, MediaCommandType.play);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(player.state.fullScreenState, FullScreenState.notFullScreen);

      player.showMiniPlayer();
      await tester.pump();
      expect(backgroundFocus.hasPrimaryFocus, isTrue);
      player.showBigPlayer();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      expect(player.state.fullScreenState, FullScreenState.fullScreen);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
      expect(player.state.fullScreenState, FullScreenState.notFullScreen);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
      expect(player.state.hasVideo, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(player.state.hasVideo, isFalse);
      expect(backgroundFocus.hasPrimaryFocus, isTrue);
      await tester.pump(const Duration(seconds: 1));
    },
    variant: TargetPlatformVariant.only(
      kIsWeb ? TargetPlatform.android : TargetPlatform.linux,
    ),
  );
}
