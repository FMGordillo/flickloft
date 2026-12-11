import 'package:auto_route/auto_route.dart';
import 'package:flickloft/app/states/app.dart';
import 'package:flickloft/app/views/components/browse_keyboard_shortcuts.dart';
import 'package:flickloft/globals.dart';
import 'package:flickloft/home/models/db/home_layout.dart';
import 'package:flickloft/l10n/generated/app_localizations.dart';
import 'package:flickloft/player/models/media_command.dart';
import 'package:flickloft/player/states/interfaces/media_player.dart';
import 'package:flickloft/player/states/player.dart';
import 'package:flickloft/player/views/components/player_keyboard_shortcuts.dart';
import 'package:flickloft/router.dart';
import 'package:flickloft/search/models/search_suggestion.dart';
import 'package:flickloft/search/states/search.dart';
import 'package:flickloft/service.dart';
import 'package:flickloft/settings/states/settings.dart';
import 'package:flickloft/utils/sembast_sqflite_database.dart';
import 'package:flickloft/videos/models/video.dart';
import 'package:flickloft/videos/views/components/video_in_list.dart';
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

class _SearchService extends Service {
  @override
  Future<SearchSuggestion> getSearchSuggestion(String query) async =>
      SearchSuggestion(query, ['Suggestion for $query']);
}

void main() {
  testWidgets(
    'Browse Back keys pop the nested route',
    (tester) async {
      db = await SembastSqfDb.createInMemory();
      final app = TestAppCubit(AppState(0, null, HomeLayout()));
      final settings = TestSettingsCubit(SettingsState.init(), app);
      final player = _Player(PlayerState.init([]), settings);
      addTearDown(app.close);
      addTearDown(settings.close);
      addTearDown(player.close);
      final router = RootStackRouter.build(
        routes: [
          AutoRoute(
            page: PageInfo(MainRoute.name, builder: (_) => const AutoRouter()),
            initial: true,
            children: [
              AutoRoute(
                page: PageInfo(
                  HomeRoute.name,
                  builder: (_) => const Text('Home'),
                ),
                initial: true,
              ),
              AutoRoute(
                page: PageInfo(
                  SettingsRoute.name,
                  builder: (_) => const Text('Settings'),
                ),
              ),
            ],
          ),
        ],
      );
      await tester.pumpWidget(
        BlocProvider<PlayerCubit>.value(
          value: player,
          child: MaterialApp.router(
            routerConfig: router.config(),
            builder: (_, child) =>
                BrowseKeyboardShortcuts(onSearch: () {}, child: child!),
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final key in [
        LogicalKeyboardKey.escape,
        LogicalKeyboardKey.backspace,
      ]) {
        router
            .innerRouterOf<StackRouter>(MainRoute.name)!
            .push(const SettingsRoute());
        await tester.pumpAndSettle();
        expect(find.text('Settings'), findsOneWidget);
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        expect(find.text('Settings'), findsNothing);
        expect(find.text('Home'), findsOneWidget);
      }
    },
    variant: TargetPlatformVariant.only(
      kIsWeb ? TargetPlatform.android : TargetPlatform.linux,
    ),
  );

  testWidgets(
    'Search Escape discards drafts and Vim navigation skips the query field',
    (tester) async {
      db = await SembastSqfDb.createInMemory();
      final originalService = service;
      service = _SearchService();
      addTearDown(() => service = originalService);
      final app = TestAppCubit(AppState(0, null, HomeLayout()));
      final settings = TestSettingsCubit(SettingsState.init(), app);
      final player = _Player(PlayerState.init([]), settings);
      addTearDown(app.close);
      addTearDown(settings.close);
      addTearDown(player.close);
      final resultFocus = FocusNode();
      addTearDown(resultFocus.dispose);
      final router = RootStackRouter.build(
        routes: [
          AutoRoute(
            page: SearchRoute.page,
            initial: true,
            children: [
              for (final name in [
                SearchVideoRoute.name,
                SearchChannelRoute.name,
                SearchPlaylistRoute.name,
              ])
                AutoRoute(
                  page: PageInfo(
                    name,
                    builder: (_) => Align(
                      alignment: Alignment.topLeft,
                      child: TextButton(
                        focusNode: name == SearchVideoRoute.name
                            ? resultFocus
                            : null,
                        onPressed: () {},
                        child: Builder(
                          builder: (context) => Text(
                            'Results for ${context.watch<SearchCubit>().state.queryController.text}',
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      );
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<PlayerCubit>.value(value: player),
            BlocProvider<SettingsCubit>.value(value: settings),
          ],
          child: MaterialApp.router(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            routerConfig: router.config(),
            builder: (_, child) => BrowseKeyboardShortcuts(
              onSearch: () => fail('Slash should focus the existing field'),
              child: child!,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(find.byType(TextField));
      final queryFocus = field.focusNode!;
      expect(queryFocus.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyJ, character: 'j');
      await tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '/');
      await tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '?');
      await tester.pump();
      expect(queryFocus.hasPrimaryFocus, isTrue);
      expect(find.byType(AlertDialog), findsNothing);
      await tester.enterText(find.byType(TextField), 'ab');
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      expect(field.controller!.text, 'a');
      expect(queryFocus.hasPrimaryFocus, isTrue);
      await tester.enterText(find.byType(TextField), 'jkl/?');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(find.text('Suggestion for jkl/?'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(queryFocus.hasFocus, isFalse);
      expect(field.controller!.text, isEmpty);
      expect(find.text('Suggestion for jkl/?'), findsNothing);
      expect(find.textContaining('Results for'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '/');
      await tester.pump();
      expect(queryFocus.hasPrimaryFocus, isTrue);
      await tester.enterText(find.byType(TextField), 'original');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(queryFocus.hasFocus, isFalse);
      expect(find.text('Results for original'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '/');
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'draft');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(find.text('Suggestion for draft'), findsOneWidget);
      expect(find.text('Results for original'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(queryFocus.hasFocus, isFalse);
      expect(field.controller!.text, 'original');
      expect(find.text('Suggestion for draft'), findsNothing);
      expect(find.text('Results for original'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
      await tester.pumpAndSettle();
      if (!resultFocus.hasFocus) {
        await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
        await tester.pumpAndSettle();
      }
      expect(resultFocus.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.pump();
      expect(queryFocus.hasFocus, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyL, character: 'l');
      await tester.sendKeyEvent(LogicalKeyboardKey.keyH, character: 'h');
      await tester.pump();
      expect(queryFocus.hasFocus, isFalse);
      expect(field.controller!.text, 'original');
    },
    variant: TargetPlatformVariant.only(
      kIsWeb ? TargetPlatform.android : TargetPlatform.linux,
    ),
  );

  testWidgets(
    'Root dialogs support Vim navigation and shortcut help',
    (tester) async {
      db = await SembastSqfDb.createInMemory();
      final app = TestAppCubit(AppState(0, null, HomeLayout()));
      final settings = TestSettingsCubit(SettingsState.init(), app);
      final player = _Player(PlayerState.init([]), settings);
      addTearDown(app.close);
      addTearDown(settings.close);
      addTearDown(player.close);
      var accepted = false;

      await tester.pumpWidget(
        BlocProvider<PlayerCubit>.value(
          value: player,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            builder: (_, child) => BrowseKeyboardShortcuts(
              onSearch: () => fail('Slash should not leave a dialog'),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  autofocus: true,
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => AlertDialog(
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton(
                            autofocus: true,
                            onPressed: () {},
                            child: const Text('First option'),
                          ),
                          TextButton(
                            onPressed: () => accepted = true,
                            child: const Text('Second option'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  child: const Text('Open dialog'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      Future<void> question() async {
        await tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '?');
        await tester.pumpAndSettle();
      }

      await tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '/');
      await question();
      expect(find.text('Keyboard shortcuts'), findsOneWidget);
      expect(find.text('Browsing'), findsOneWidget);
      expect(find.textContaining('Esc / Backspace: Go back'), findsOneWidget);
      expect(find.text('Search'), findsOneWidget);
      expect(find.text('Video player'), findsOneWidget);
      await question();
      expect(find.text('Keyboard shortcuts'), findsNothing);
      await question();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Keyboard shortcuts'), findsNothing);
      expect(find.text('First option'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(accepted, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pumpAndSettle();
      expect(find.text('First option'), findsNothing);
    },
    variant: TargetPlatformVariant.only(
      kIsWeb ? TargetPlatform.android : TargetPlatform.linux,
    ),
  );

  testWidgets(
    'Vim focus follows video cards, not their nested actions',
    (tester) async {
      db = await SembastSqfDb.createInMemory();
      final app = TestAppCubit(AppState(0, null, HomeLayout()));
      final settings = TestSettingsCubit(SettingsState.init(), app);
      final player = _Player(PlayerState.init([]), settings);
      addTearDown(app.close);
      addTearDown(settings.close);
      addTearDown(player.close);
      final opened = <String>[];

      await tester.pumpWidget(
        BlocProvider<PlayerCubit>.value(
          value: player,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: BrowseKeyboardShortcuts(
              onSearch: () {},
              child: Navigator(
                onGenerateRoute: (_) => MaterialPageRoute<void>(
                  builder: (_) => Scaffold(
                    body: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextButton(
                          autofocus: true,
                          onPressed: () {},
                          child: const Text('Refresh'),
                        ),
                        Expanded(
                          child: GridView.count(
                            crossAxisCount: 2,
                            crossAxisSpacing: 5,
                            childAspectRatio: 16 / 15,
                            children: [
                              for (final id in ['first', 'second'])
                                VideoListItem(
                                  key: ValueKey(id),
                                  video: Video(videoId: id, author: 'Channel'),
                                  openVideoOverride: (_, video) =>
                                      opened.add(video.videoId),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Finder highlight(String id) => find.descendant(
        of: find.byKey(ValueKey(id)),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is DecoratedBox &&
              widget.position == DecorationPosition.foreground &&
              (widget.decoration as BoxDecoration).border != null,
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
      await tester.pumpAndSettle();
      expect(highlight('first'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
      await tester.pumpAndSettle();
      expect(highlight('first'), findsNothing);
      expect(highlight('second'), findsOneWidget);

      final target = FocusManager.instance.primaryFocus!;
      expect(
        target.context
            ?.findAncestorWidgetOfExactType<VideoListItem>()
            ?.video
            ?.videoId,
        'second',
      );
      expect(
        target.rect.width,
        greaterThan(300),
        reason: 'focus the full card',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(opened, ['second']);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyH);
      await tester.pumpAndSettle();
      expect(highlight('first'), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(
      kIsWeb ? TargetPlatform.android : TargetPlatform.linux,
    ),
  );

  testWidgets(
    'Vim keys navigate a nested route without intercepting text or the player',
    (tester) async {
      db = await SembastSqfDb.createInMemory();
      final app = TestAppCubit(AppState(0, null, HomeLayout()));
      final settings = TestSettingsCubit(SettingsState.init(), app);
      final player = _Player(
        PlayerState.init(
          [],
        ).copyWith(currentlyPlaying: const Video(videoId: 'video')),
        settings,
      );
      addTearDown(app.close);
      addTearDown(settings.close);
      addTearDown(player.close);
      player.showMiniPlayer();

      final top = FocusNode();
      final bottom = FocusNode();
      final right = FocusNode();
      final input = FocusNode();
      for (final node in [top, bottom, right, input]) {
        addTearDown(node.dispose);
      }
      var searches = 0;
      var activations = 0;
      await tester.pumpWidget(
        BlocProvider<PlayerCubit>.value(
          value: player,
          child: MaterialApp(
            home: BrowseKeyboardShortcuts(
              onSearch: () => searches++,
              child: Navigator(
                onGenerateRoute: (_) => MaterialPageRoute<void>(
                  builder: (_) => Scaffold(
                    body: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextButton(
                          focusNode: top,
                          onPressed: () {},
                          child: const Text('Top'),
                        ),
                        FocusScope(child: TextField(focusNode: input)),
                        Row(
                          children: [
                            TextButton(
                              focusNode: bottom,
                              onPressed: () => activations++,
                              child: const Text('Bottom'),
                            ),
                            TextButton(
                              focusNode: right,
                              onPressed: () {},
                              child: const Text('Right'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> press(LogicalKeyboardKey key, {String? character}) async {
        await tester.sendKeyEvent(key, character: character);
        await tester.pump();
      }

      await press(LogicalKeyboardKey.keyJ);
      expect(top.hasPrimaryFocus, isTrue);
      await press(LogicalKeyboardKey.keyJ);
      expect(bottom.hasPrimaryFocus, isTrue);
      await press(LogicalKeyboardKey.enter);
      expect(activations, 1);
      await press(LogicalKeyboardKey.keyL);
      expect(right.hasPrimaryFocus, isTrue);
      await press(LogicalKeyboardKey.keyH);
      expect(bottom.hasPrimaryFocus, isTrue);
      await press(LogicalKeyboardKey.keyK);
      expect(top.hasPrimaryFocus, isTrue);
      await press(LogicalKeyboardKey.slash, character: '/');
      expect(searches, 1);

      await press(LogicalKeyboardKey.tab);
      expect(input.hasPrimaryFocus, isTrue);
      expect(
        await tester.sendKeyEvent(LogicalKeyboardKey.keyK, character: 'k'),
        isFalse,
      );
      expect(
        await tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '/'),
        isFalse,
      );
      expect(input.hasPrimaryFocus, isTrue);
      expect(searches, 1);

      top.requestFocus();
      await tester.pump();
      await press(LogicalKeyboardKey.keyJ);
      expect(bottom.hasPrimaryFocus, isTrue);

      top.requestFocus();
      player.showBigPlayer();
      await tester.pump();
      await press(LogicalKeyboardKey.keyJ);
      await press(LogicalKeyboardKey.slash, character: '/');
      expect(top.hasPrimaryFocus, isTrue);
      expect(searches, 1);
    },
    variant: TargetPlatformVariant.only(
      kIsWeb ? TargetPlatform.android : TargetPlatform.linux,
    ),
  );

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
