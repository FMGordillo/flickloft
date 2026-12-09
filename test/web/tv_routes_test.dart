@TestOn('browser')
library;

import 'package:flickloft/main.dart';
import 'package:flickloft/router.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('TV mode resolves a stale Appearance URL to its initial route', () {
    isTv = true;
    addTearDown(() => isTv = false);

    const appearancePath = '/appearance-settings-route';
    final configuredRouter = AppRouter(hasServer: true);
    final firstRunRouter = AppRouter(hasServer: false);

    expect(
      configuredRouter.matcher.match(appearancePath)?.single.name,
      TvHomeRoute.name,
    );
    expect(
      firstRunRouter.matcher.match(appearancePath)?.single.name,
      TvWelcomeWizardRoute.name,
    );
  });
}
