import 'package:flickloft/search/models/search_results.dart';
import 'package:flickloft/search/models/search_sort_by.dart';
import 'package:flickloft/search/models/search_type.dart';
import 'package:flickloft/utils/extensions/list_unique.dart';
import 'package:flickloft/utils/models/item_with_continuation.dart';
import 'package:flickloft/videos/models/db/history_video_cache.dart';
import 'package:flickloft/videos/models/user_feed.dart';
import 'package:flickloft/videos/models/video.dart';

import '../../globals.dart';

const _done = "NO_MORE_VIDEOS";

abstract class PaginatedList<T> {
  Future<List<T>> getItems();

  Future<List<T>> getMoreItems();

  Future<List<T>> refresh();

  bool hasRefresh();

  bool getHasMore();
}

abstract class PaginatedVideoList extends PaginatedList<Video> {}

class HistoryVideoList extends PageBasedPaginatedList<Video> {
  HistoryVideoList()
    : super(
        maxResults: 20,
        getItemsFunc: (page, maxResults) async {
          final ids = await service.getUserHistory(page, maxResults);
          return Future.wait(
            ids.map(
              (id) async =>
                  (await HistoryVideoCache.fromVideoIdToVideo(id)).toVideo(),
            ),
          );
        },
      );
}

/// Paginated video list that uses the continuation concept
class ContinuationList<T> extends PaginatedList<T> {
  String? continuation;
  Future<ItemtWithContinuation<T>> Function(String? continuation) serviceCall;

  ContinuationList(this.serviceCall);

  @override
  bool getHasMore() {
    return continuation != null;
  }

  @override
  Future<List<T>> getMoreItems() async {
    return getItems();
  }

  @override
  Future<List<T>> getItems() async {
    ItemtWithContinuation<T> videos = await serviceCall(continuation);

    continuation = videos.continuation;
    return videos.getItems();
  }

  @override
  bool hasRefresh() {
    return true;
  }

  @override
  Future<List<T>> refresh() {
    continuation = null;
    return getItems();
  }
}

/// Video list with one endpoint call, no pagination or continuation
class SingleEndpointList<T> extends PaginatedList<T> {
  Future<List<T>> Function() serviceCall;

  SingleEndpointList(this.serviceCall);

  @override
  bool getHasMore() {
    return false;
  }

  @override
  Future<List<T>> getMoreItems() async {
    return [];
  }

  @override
  Future<List<T>> getItems() async {
    return serviceCall();
  }

  @override
  Future<List<T>> refresh() async {
    return getItems();
  }

  @override
  bool hasRefresh() {
    return true;
  }
}

/// List of videos with no service calls, just a plain list
/// sounds too simple to use this but it is to have a standard component to handle item lists
class FixedItemList<T> extends PaginatedList<T> {
  List<T> items;

  FixedItemList(this.items);

  @override
  bool getHasMore() {
    return false;
  }

  @override
  Future<List<T>> getMoreItems() async {
    return [];
  }

  @override
  Future<List<T>> getItems() async {
    return items;
  }

  @override
  Future<List<T>> refresh() async {
    return items;
  }

  @override
  bool hasRefresh() {
    return false;
  }
}

/// User subscription_management
class SubscriptionVideoList extends PaginatedVideoList {
  final bool _suggestions;
  final maxResults = 50;
  int page = 1;
  bool hasMoreOnline = true;
  Map<String, String> continuations = {};
  final _seenOnlineSuggestions = <String>{};

  SubscriptionVideoList() : _suggestions = false;

  SubscriptionVideoList.suggestions() : _suggestions = true;

  @override
  Future<List<Video>> getItems() => _getItems();

  Future<List<Video>> _getItems({bool more = false}) async {
    while (true) {
      final videos = await _getPage(more: more);
      if (!_suggestions || videos.isNotEmpty || !getHasMore()) return videos;
      more = true;
    }
  }

  Future<List<Video>> _getPage({required bool more}) async {
    List<Video> videos = [];

    if ((!more || hasMoreOnline) && await service.isLoggedIn()) {
      UserFeed feed = await service.getUserFeed(
        page: more ? ++page : page,
        maxResults: maxResults,
        saveLastSeen: !_suggestions,
      );
      videos.addAll(feed.notifications ?? []);
      videos.addAll(feed.videos ?? []);
      hasMoreOnline = videos.length >= maxResults;
      if (_suggestions) {
        if (more) {
          videos.removeWhere((v) => _seenOnlineSuggestions.contains(v.videoId));
          hasMoreOnline = hasMoreOnline && videos.isNotEmpty;
        }
        _seenOnlineSuggestions.addAll(videos.map((v) => v.videoId));
      }
    } else {
      hasMoreOnline = false;
    }

    final offlineSubs = await db.getOfflineSubscriptions();
    final offlineSubVideos = await Future.wait(
      offlineSubs
          .map((sub) => sub.channelId)
          .where((id) => continuations[id] != _done)
          .map((id) async {
            final continuation = continuations[id];
            final result = await service.getChannelVideos(
              id,
              continuation,
              saveLastSeen: !_suggestions,
            );
            continuations[id] = result.continuation == continuation
                ? _done
                : result.continuation ?? _done;
            return result.videos;
          }),
    );
    videos.addAll(offlineSubVideos.expand((videos) => videos));

    videos = videos
        .unique((element) => element.videoId)
        .where((v) => db.getVideoProgress(v.videoId) < 1)
        .toList();
    if (_suggestions) {
      // shortcut: duration can exclude short regular uploads, replace when the feed exposes a Shorts flag.
      videos.removeWhere((v) => (v.lengthSeconds ?? 0) <= 180);
      videos.shuffle();
    } else {
      videos.sort((a, b) => (b.published ?? 0).compareTo(a.published ?? 0));
    }

    return videos;
  }

  @override
  Future<List<Video>> getMoreItems() => _getItems(more: true);

  @override
  Future<List<Video>> refresh() async {
    page = 1;
    continuations = {};
    _seenOnlineSuggestions.clear();
    return getItems();
  }

  @override
  bool getHasMore() {
    return hasMoreOnline || continuations.values.any((v) => v != _done);
  }

  @override
  bool hasRefresh() {
    return true;
  }
}

class SearchPaginatedList<T> extends PaginatedList<T> {
  final SearchType type;
  final String query;
  final SearchSortBy sortBy;
  List<T> items;
  int page = 1;

  List<T> Function(SearchResults res) getFromResults;

  SearchPaginatedList({
    required this.query,
    required this.items,
    required this.type,
    required this.getFromResults,
    required this.sortBy,
  });

  @override
  bool getHasMore() {
    return true;
  }

  @override
  Future<List<T>> getItems() async {
    SearchResults results = await service.search(
      query,
      type: type,
      page: page,
      sortBy: sortBy,
    );
    return getFromResults(results);
  }

  @override
  Future<List<T>> getMoreItems() async {
    page++;
    return getItems();
  }

  @override
  bool hasRefresh() {
    return false;
  }

  @override
  Future<List<T>> refresh() async {
    return [];
  }
}

// Force refresh to fetch all videos as search endpoint only returns 2 videos for each playlist
class PlaylistSearchPaginatedList<T> extends SearchPaginatedList<T> {
  PlaylistSearchPaginatedList({
    required super.query,
    required super.items,
    required super.type,
    required super.getFromResults,
    required super.sortBy,
  });

  @override
  bool getHasMore() {
    return false;
  }

  @override
  bool hasRefresh() {
    return true;
  }

  @override
  Future<List<T>> refresh() async {
    return (await service.getPublicPlaylists(super.query)).videos as List<T>;
  }
}

class PageBasedPaginatedList<T> extends PaginatedList<T> {
  final int maxResults;
  int page = 1;
  bool hasMore = true;
  final Future<List<T>> Function(int page, int maxResults) getItemsFunc;

  PageBasedPaginatedList({
    required this.maxResults,
    required this.getItemsFunc,
  });

  @override
  bool getHasMore() {
    return hasMore;
  }

  @override
  Future<List<T>> getItems() async {
    var list = await getItemsFunc(page, maxResults);
    hasMore = list.length == maxResults;
    return list;
  }

  @override
  Future<List<T>> getMoreItems() async {
    try {
      page++;
      return await getItems();
    } catch (err) {
      page--;
      rethrow;
    }
  }

  @override
  bool hasRefresh() {
    return true;
  }

  @override
  Future<List<T>> refresh() async {
    return await getItemsFunc(1, maxResults * page);
  }
}
