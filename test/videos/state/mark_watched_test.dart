import 'package:flutter_test/flutter_test.dart';
import 'package:flickloft/globals.dart';
import 'package:flickloft/service.dart';
import 'package:flickloft/settings/models/db/server.dart';
import 'package:flickloft/utils/models/paginated_list.dart';
import 'package:flickloft/utils/sembast_sqflite_database.dart';
import 'package:flickloft/utils/states/item_list.dart';
import 'package:flickloft/videos/models/db/progress.dart';
import 'package:flickloft/videos/models/user_feed.dart';
import 'package:flickloft/videos/models/video.dart';
import 'package:flickloft/videos/states/video_in_list.dart';

import '../../globals.dart';

class _FakeFeedService extends Service {
  final List<Video> feedVideos;
  final bool ignoresPage;

  _FakeFeedService(this.feedVideos, {this.ignoresPage = false});

  @override
  Future<bool> isLoggedIn() async => true;

  @override
  Future<void> addToUserHistory(String videoId) async {}

  @override
  Future<UserFeed> getUserFeed({
    int? maxResults,
    int? page,
    bool saveLastSeen = true,
  }) async {
    if (ignoresPage) {
      expect(page, lessThanOrEqualTo(2));
      return UserFeed([], feedVideos);
    }
    final pageSize = maxResults ?? feedVideos.length;
    return UserFeed(
      [],
      feedVideos.skip(((page ?? 1) - 1) * pageSize).take(pageSize).toList(),
    );
  }
}

void main() {
  late Service originalService;

  setUp(() async {
    originalService = service;
    db = await SembastSqfDb.createInMemory();
    // logged out: markVideoWatched must skip the server call and still save local progress
    var server = Server(url: localInvidiousServer);
    await db.upsertServer(server);
    await db.useServer(server);
  });

  tearDown(() {
    service = originalService;
  });

  test(
    'markVideoWatched sets local progress to watched when logged out',
    () async {
      const videoId = 'dQw4w9WgXcQ';
      expect(db.getVideoProgress(videoId), 0);

      await service.markVideoWatched(videoId);

      expect(db.getVideoProgress(videoId), 1);
    },
  );

  test(
    'SubscriptionVideoList filters watched videos and keeps partial/unwatched',
    () async {
      service = _FakeFeedService(const [
        Video(videoId: 'watched', published: 3),
        Video(videoId: 'partial', published: 2),
        Video(videoId: 'unwatched', published: 1),
      ]);
      await db.saveProgress(Progress.named(progress: 1, videoId: 'watched'));
      await db.saveProgress(Progress.named(progress: 0.5, videoId: 'partial'));

      final items = await SubscriptionVideoList().getItems();

      expect(items.map((v) => v.videoId), ['partial', 'unwatched']);
    },
  );

  test(
    'Suggestions skip Shorts and watched videos, including on an empty first page',
    () async {
      service = _FakeFeedService([
        for (var i = 0; i < 50; i++)
          Video(videoId: 'short-$i', lengthSeconds: 180),
        const Video(videoId: 'watched', lengthSeconds: 600),
        const Video(videoId: 'partial', lengthSeconds: 181),
        const Video(videoId: 'unwatched', lengthSeconds: 600),
      ]);
      await db.saveProgress(Progress.named(progress: 1, videoId: 'watched'));
      await db.saveProgress(Progress.named(progress: 0.5, videoId: 'partial'));

      final items = await SubscriptionVideoList.suggestions().getItems();

      expect(
        items.map((v) => v.videoId),
        unorderedEquals(['partial', 'unwatched']),
      );
    },
  );

  test(
    'Suggestions stop when a server returns the same filtered page again',
    () async {
      service = _FakeFeedService([
        for (var i = 0; i < 50; i++)
          Video(videoId: 'short-$i', lengthSeconds: 180),
      ], ignoresPage: true);

      final list = SubscriptionVideoList.suggestions();
      expect(await list.getItems(), isEmpty);
      expect(list.getHasMore(), isFalse);
    },
  );

  test(
    'ItemListCubit removes video from Subscriptions immediately when marked watched',
    () async {
      service = _FakeFeedService(const [
        Video(videoId: 'v1', published: 2),
        Video(videoId: 'v2', published: 1),
      ]);
      final cubit = ItemListCubit<Video>(
        ItemListState<Video>(itemList: SubscriptionVideoList()),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(cubit.state.items.map((v) => v.videoId), ['v1', 'v2']);

      await service.markVideoWatched('v1');
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.items.map((v) => v.videoId), ['v2']);
      await cubit.close();
    },
  );

  test('ItemListCubit keeps watched video in non-subscription lists', () async {
    final cubit = ItemListCubit<Video>(
      ItemListState<Video>(
        itemList: FixedItemList(const [
          Video(videoId: 'v1'),
          Video(videoId: 'v2'),
        ]),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));

    await service.markVideoWatched('v1');
    await Future<void>.delayed(Duration.zero);

    expect(cubit.state.items.map((v) => v.videoId), ['v1', 'v2']);
    await cubit.close();
  });

  test('VideoInListCubit.setProgress is a no-op after close', () async {
    final cubit = VideoInListCubit(
      const VideoInListState(video: Video(videoId: 'v1')),
    );
    await cubit.close();

    expect(() => cubit.setProgress(1), returnsNormally);
  });
}
