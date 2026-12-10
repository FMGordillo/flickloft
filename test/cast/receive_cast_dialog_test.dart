import 'dart:io';

import 'package:flickloft/cast/cast_dialogs.dart';
import 'package:flickloft/cast/lan_cast.dart';
import 'package:flickloft/l10n/generated/app_localizations.dart';
import 'package:flickloft/utils/views/tv/components/tv_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'TV remote cancels receiving without reopening the dialog',
    (tester) async {
      var opened = 0;
      var closed = 0;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: TvButton(
              autofocus: true,
              onPressed: (context) async {
                opened++;
                await showDialog<CastRequest>(
                  context: context,
                  builder: (_) => const ReceiveCastDialog(),
                );
                closed++;
              },
              child: const Text('Open receiver'),
            ),
          ),
        ),
      );
      await tester.pump();

      Future<List<Uri>> discover() => discoverCastReceivers(
        address: InternetAddress.loopbackIPv4,
        timeout: const Duration(milliseconds: 250),
      );

      final endpoint = await tester.runAsync(() async {
        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pump();
        var endpoints = await discover();
        if (endpoints.isEmpty) endpoints = await discover();
        return endpoints.single;
      });
      expect(endpoint, isNotNull);
      await tester.pumpAndSettle();
      expect(find.byType(ReceiveCastDialog), findsOneWidget);

      final closedOnKeyDown = await tester.runAsync(() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
        await tester.pump(const Duration(milliseconds: 250));
        final count = closed;
        await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
        return count;
      });
      expect((closedOnKeyDown, opened, closed), (0, 1, 1));
      await tester.pumpAndSettle();
      expect(find.byType(ReceiveCastDialog), findsNothing);

      await tester.runAsync(() async {
        expect(await discover(), isEmpty);
        await expectLater(
          Socket.connect(endpoint!.host, endpoint.port).then((socket) {
            socket.destroy();
          }),
          throwsA(isA<SocketException>()),
        );
      });
    },
    variant: const TargetPlatformVariant({TargetPlatform.android}),
  );
}
