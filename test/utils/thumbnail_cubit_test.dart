import 'package:flickloft/utils/states/thumbnail.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('onThumbnailFailed falls back through urls until exhausted', () {
    final cubit = ThumbnailCubit(
      const ThumbnailState(
        urls: ['https://a.test/1.jpg', 'https://a.test/2.jpg'],
      ),
    );
    expect(cubit.state.selected, 'https://a.test/1.jpg');

    cubit.onThumbnailFailed();
    expect(cubit.state.selected, 'https://a.test/2.jpg');

    cubit.onThumbnailFailed();
    expect(cubit.state.selected, isNull);
    expect(cubit.state.urls, isEmpty);

    cubit.close();
  });

  test('onThumbnailFailed does not throw after close', () async {
    final cubit = ThumbnailCubit(
      const ThumbnailState(
        urls: ['https://a.test/1.jpg', 'https://a.test/2.jpg'],
      ),
    );
    await cubit.close();

    expect(() => cubit.onThumbnailFailed(), returnsNormally);
    expect(cubit.state.selected, 'https://a.test/1.jpg');
  });

  testWidgets('exhausted URLs retry with backoff and stop at the limit', (
    tester,
  ) async {
    const urls = ['https://a.test/1.jpg', 'https://a.test/2.jpg'];
    const retryDelay = Duration(seconds: 1);
    const tick = Duration(milliseconds: 1);
    final cubit = ThumbnailCubit(
      const ThumbnailState(urls: urls),
      retryDelay: retryDelay,
      maxRetries: 2,
    );
    addTearDown(cubit.close);

    for (final delay in [retryDelay, retryDelay * 2]) {
      cubit.onThumbnailFailed();
      expect(cubit.state.selected, urls.last);
      cubit.onThumbnailFailed();
      expect(cubit.state.selected, isNull);

      await tester.pump(delay - tick);
      expect(cubit.state.urls, isEmpty);
      await tester.pump(tick);
      expect(cubit.state.urls, urls);
      expect(cubit.state.selected, urls.first);
    }

    cubit.onThumbnailFailed();
    cubit.onThumbnailFailed();
    await tester.pump(retryDelay * 4);
    expect(cubit.state.urls, isEmpty);
    expect(cubit.state.selected, isNull);
  });

  testWidgets('empty URLs do not schedule a retry', (tester) async {
    final cubit = ThumbnailCubit(const ThumbnailState());
    addTearDown(cubit.close);

    cubit.onThumbnailFailed();

    expect(cubit.state.urls, isEmpty);
    expect(cubit.state.selected, isNull);
  });

  testWidgets('closing the cubit cancels a pending retry', (tester) async {
    final cubit = ThumbnailCubit(
      const ThumbnailState(urls: ['https://a.test/1.jpg']),
    );

    cubit.onThumbnailFailed();
    await cubit.close();

    expect(cubit.state.selected, isNull);
  });
}
