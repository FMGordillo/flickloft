import 'package:auto_route/auto_route.dart';
import 'package:flickloft/app/states/app.dart';
import 'package:flickloft/globals.dart';
import 'package:flickloft/home/models/db/home_layout.dart';
import 'package:flickloft/l10n/generated/app_localizations.dart';
import 'package:flickloft/player/states/player.dart';
import 'package:flickloft/player/views/components/player.dart';
import 'package:flickloft/router.dart';
import 'package:flickloft/settings/states/settings.dart';
import 'package:flickloft/utils/sembast_sqflite_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test_app_cubit.dart';
import '../test_player_cubit.dart';
import '../test_settings_cubit.dart';

void main() {
  testWidgets('opening a video does not animate an empty player', (
    tester,
  ) async {
    db = await SembastSqfDb.createInMemory();
    final app = TestAppCubit(AppState(0, null, HomeLayout()));
    final settings = TestSettingsCubit(SettingsState.init(), app);
    final player = TestPlayerCubit(PlayerState.init([]), settings);
    addTearDown(app.close);
    addTearDown(settings.close);
    addTearDown(player.close);

    final router = RootStackRouter.build(
      routes: [
        AutoRoute(
          page: MainRoute.page,
          initial: true,
          children: [
            AutoRoute(
              page: PageInfo(
                HomeRoute.name,
                builder: (_) => const Text('Home'),
              ),
              initial: true,
            ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AppCubit>.value(value: app),
          BlocProvider<PlayerCubit>.value(value: player),
        ],
        child: MaterialApp.router(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router.config(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Player), findsNothing);

    player.showBigPlayer();
    await tester.pump();

    expect(player.state.isMini, isFalse);
    expect(find.byType(Player), findsNothing);
  });
}
