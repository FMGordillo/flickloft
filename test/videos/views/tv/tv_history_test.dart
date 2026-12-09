import 'dart:async';

import 'package:flickloft/app/states/app.dart';
import 'package:flickloft/globals.dart';
import 'package:flickloft/home/models/db/home_layout.dart';
import 'package:flickloft/l10n/generated/app_localizations.dart';
import 'package:flickloft/main.dart';
import 'package:flickloft/router.dart';
import 'package:flickloft/service.dart';
import 'package:flickloft/settings/models/db/server.dart';
import 'package:flickloft/settings/states/settings.dart';
import 'package:flickloft/utils/sembast_sqflite_database.dart';
import 'package:flickloft/utils/views/tv/components/tv_button.dart';
import 'package:flickloft/videos/models/db/history_video_cache.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../test_app_cubit.dart';
import '../../../test_settings_cubit.dart';

class _HistoryService extends Service {
  final requests = <(int, int)>[];

  @override
  Future<List<String>> getUserHistory(int page, int maxResults) async {
    requests.add((page, maxResults));
    return ['watched-id'];
  }
}

void main() {
  const server = Server(url: 'https://example.test');
  late AppCubit app;
  late SettingsCubit settings;
  late _HistoryService historyService;

  setUp(() async {
    final previousService = service;
    final previousIsTv = isTv;
    isTv = true;
    service = historyService = _HistoryService();
    db = await SembastSqfDb.createInMemory();
    await db.upsertServer(server);
    await db.useServer(server);
    await db.upsertHistoryVideo(
      HistoryVideoCache('watched-id', 'Watched video', 'Channel', ''),
    );
    app = TestAppCubit(AppState(0, server, HomeLayout()));
    await app.initState();
    settings = TestSettingsCubit(SettingsState.init(), app);
    addTearDown(() async {
      await settings.close();
      await app.close();
      await db.close();
      service = previousService;
      isTv = previousIsTv;
    });
  });

  testWidgets('TV History opens the watched videos grid only when signed in', (
    tester,
  ) async {
    expect(settings.state.appLayout, contains(HomeDataSource.history));
    await tester.runAsync(
      () => settings.setAppLayout([HomeDataSource.history]),
    );
    final router = AppRouter(hasServer: true);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: app),
          BlocProvider.value(value: settings),
        ],
        child: MaterialApp.router(
          routerConfig: router.config(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final history = find.byIcon(Icons.history);
    expect(history, findsNothing);
    expect(historyService.requests, isEmpty);

    app.setServer(server.copyWith(authToken: 'test-token'));
    await tester.pumpAndSettle();
    expect(history, findsOneWidget);

    final button = find.ancestor(of: history, matching: find.byType(TvButton));
    await tester.runAsync(() async {
      final opened = Completer<void>();
      void onRouteChanged() {
        if (router.topRoute.name == TvGridRoute.name && !opened.isCompleted) {
          opened.complete();
        }
      }

      router.addListener(onRouteChanged);
      try {
        tester.widget<TvButton>(button).onPressed!(tester.element(button));
        await opened.future.timeout(const Duration(seconds: 2));
      } finally {
        router.removeListener(onRouteChanged);
      }
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(find.text('History'), findsOneWidget);
    expect(find.text('Watched video'), findsOneWidget);
    expect(historyService.requests, [(1, 20)]);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
