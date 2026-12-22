import 'package:flickloft/app/states/app.dart';
import 'package:flickloft/globals.dart';
import 'package:flickloft/home/models/db/home_layout.dart';
import 'package:flickloft/l10n/generated/app_localizations.dart';
import 'package:flickloft/search/states/search.dart';
import 'package:flickloft/settings/models/db/server.dart';
import 'package:flickloft/settings/states/settings.dart';
import 'package:flickloft/utils/sembast_sqflite_database.dart';
import 'package:flickloft/utils/views/tv/components/tv_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../globals.dart';
import '../test_app_cubit.dart';
import '../test_settings_cubit.dart';

void main() {
  setUp(() async {
    db = await SembastSqfDb.createInMemory();
    var server = Server(url: localInvidiousServer);
    await db.upsertServer(server);
    await db.useServer(server);
  });

  testWidgets(
    'TvTextFieldScreen submits full incremental text and updates TvTextField display',
    (tester) async {
      final parentController = TextEditingController();

      String? submitted;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Column(
                children: [
                  TvTextField(
                    controller: parentController,
                    onSubmitted: (v) => submitted = v,
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => TvTextFieldScreen(
                            controller: parentController,
                            textInputAction: TextInputAction.search,
                            onSubmitted: (v) => submitted = v,
                          ),
                        ),
                      );
                    },
                    child: const Text('open'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      // Simulate incremental voice/IME updates inside TvTextFieldScreen.
      await tester.enterText(find.byType(TextField), 'flutter');
      await tester.enterText(find.byType(TextField), 'flutter tv voice');
      await tester.enterText(find.byType(TextField), 'flutter tv voice search');
      await tester.pump();

      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(parentController.text, 'flutter tv voice search');
      expect(submitted, 'flutter tv voice search');
      expect(find.text('flutter tv voice search'), findsOneWidget);

      parentController.dispose();
    },
  );

  testWidgets(
    'TvTextFieldScreen keeps edited text on back without submitting',
    (tester) async {
      final parentController = TextEditingController(text: 'initial');
      String? submitted;

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Column(
                children: [
                  TvTextField(
                    controller: parentController,
                    onSubmitted: (v) => submitted = v,
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => TvTextFieldScreen(
                            controller: parentController,
                            onSubmitted: (v) => submitted = v,
                          ),
                        ),
                      );
                    },
                    child: const Text('open'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'edited value');
      await tester.pump();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(submitted, isNull);
      expect(parentController.text, 'edited value');
      expect(find.text('edited value'), findsOneWidget);

      parentController.dispose();
    },
  );

  test(
    'SearchCubit ignores selection/composing updates when text unchanged',
    () async {
      final appCubit = TestAppCubit(AppState(0, null, HomeLayout()));
      final settings = TestSettingsCubit(SettingsState.init(), appCubit);
      final cubit = SearchCubit(SearchState.init(query: 'hello'), settings);
      await cubit.search('hello');
      expect(cubit.state.showResults, isTrue);

      // Selection/composing update with same text must not hide results.
      cubit.state.queryController.value = const TextEditingValue(
        text: 'hello',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 0, end: 5),
      );

      expect(cubit.state.showResults, isTrue);

      await cubit.close();
      await settings.close();
    },
  );

  test(
    'SearchCubit with listenToQueryChanges: false keeps results until submit and bumps revision',
    () async {
      final appCubit = TestAppCubit(AppState(0, null, HomeLayout()));
      final settings = TestSettingsCubit(SettingsState.init(), appCubit);
      final cubit = SearchCubit(
        SearchState.init(),
        settings,
        listenToQueryChanges: false,
      );

      await cubit.search('first query');
      expect(cubit.state.showResults, isTrue);
      expect(cubit.state.submittedQuery, 'first query');
      expect(cubit.state.searchRevision, 1);

      // Editing controller directly does not hide results in TV mode.
      cubit.state.queryController.text = 'typing new query';
      expect(cubit.state.showResults, isTrue);
      expect(cubit.state.submittedQuery, 'first query');

      cubit.setSearchQuery('second query');
      expect(cubit.state.showResults, isTrue);
      expect(cubit.state.submittedQuery, 'second query');
      expect(cubit.state.searchRevision, 2);
      expect(
        cubit.state.queryController.selection,
        const TextSelection.collapsed(offset: 'second query'.length),
      );
      expect(cubit.state.queryController.value.composing, TextRange.empty);

      await cubit.close();
      await settings.close();
    },
  );
}
