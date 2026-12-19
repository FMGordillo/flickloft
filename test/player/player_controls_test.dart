import 'package:easy_debounce/easy_debounce.dart';
import 'package:flickloft/app/states/app.dart';
import 'package:flickloft/globals.dart';
import 'package:flickloft/home/models/db/home_layout.dart';
import 'package:flickloft/l10n/generated/app_localizations.dart';
import 'package:flickloft/main.dart';
import 'package:flickloft/player/states/interfaces/media_player.dart';
import 'package:flickloft/player/states/player.dart';
import 'package:flickloft/player/states/video_player.dart';
import 'package:flickloft/player/views/components/player_controls.dart';
import 'package:flickloft/settings/states/settings.dart';
import 'package:flickloft/utils/sembast_sqflite_database.dart';
import 'package:flickloft/videos/models/video.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test_app_cubit.dart';
import '../test_player_cubit.dart';
import '../test_settings_cubit.dart';

class _Player extends TestPlayerCubit {
  _Player(super.initialState, super.settings);

  int seeks = 0;

  @override
  void fastForward() => seeks++;

  @override
  void rewind() => seeks++;
}

class _VideoPlayer extends VideoPlayerCubit {
  _VideoPlayer(super.initialState, super.player, super.settings);

  @override
  void onInit() {}
}

void main() {
  testWidgets('mouse double-click toggles fullscreen and touch seeks', (
    tester,
  ) async {
    db = await SembastSqfDb.createInMemory();
    darkColorScheme = const ColorScheme.dark();
    final app = TestAppCubit(AppState(0, null, HomeLayout()));
    final settings = TestSettingsCubit(SettingsState.init(), app);
    final player = _Player(
      PlayerState.init([]).copyWith(
        isMini: false,
        currentlyPlaying: const Video(videoId: 'video', title: 'Video title'),
      ),
      settings,
    );
    final videoPlayer = _VideoPlayer(
      VideoPlayerState(
        colors: const ColorScheme.dark(),
        overFlowTextColor: Colors.white,
        key: GlobalKey(),
      ),
      player,
      settings,
    );
    addTearDown(app.close);
    addTearDown(settings.close);
    addTearDown(player.close);
    addTearDown(videoPlayer.close);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<PlayerCubit>.value(value: player),
          BlocProvider<SettingsCubit>.value(value: settings),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: Center(child: PlayerControls(mediaPlayerCubit: videoPlayer)),
          ),
        ),
      ),
    );
    await tester.pump();

    Future<void> doubleTap(Offset position, PointerDeviceKind kind) async {
      await tester.tapAt(position, kind: kind);
      await tester.pump(kDoubleTapMinTime);
      await tester.tapAt(position, kind: kind);
      await tester.pump(kDoubleTapMinTime);
    }

    final bounds = tester.getRect(find.byType(PlayerControls));
    final left = bounds.centerLeft + const Offset(120, 0);
    final right = bounds.centerRight - const Offset(120, 0);

    expect(find.byIcon(Icons.fullscreen), findsOneWidget);
    await doubleTap(left, PointerDeviceKind.mouse);
    expect(player.state.fullScreenState, FullScreenState.fullScreen);
    expect(player.seeks, 0);

    final menuBounds = tester.getRect(find.byIcon(Icons.more_vert));
    expect(find.text('Video title'), findsOneWidget);
    await doubleTap(
      Offset(bounds.center.dx, menuBounds.center.dy),
      PointerDeviceKind.mouse,
    );
    expect(player.state.fullScreenState, FullScreenState.notFullScreen);
    expect(player.seeks, 0);

    await doubleTap(left, PointerDeviceKind.mouse);
    expect(player.state.fullScreenState, FullScreenState.fullScreen);
    await tester.pump(const Duration(seconds: 3));
    expect(find.byIcon(Icons.fullscreen_exit), findsNothing);
    await doubleTap(right, PointerDeviceKind.touch);
    expect(player.seeks, 1);
    expect(player.state.fullScreenState, FullScreenState.fullScreen);

    await doubleTap(right, PointerDeviceKind.mouse);
    expect(player.state.fullScreenState, FullScreenState.notFullScreen);
    expect(player.seeks, 1);

    EasyDebounce.cancelAll();
  });
}
